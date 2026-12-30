// @name KeySteam
// @id keysteam
// @type query
// @provides lua
// @description 扫码获取验证码后授权一天；验证码有效期为 20 分钟。授权票据由本内容源独立保存。
// @author FlSteamLua
// @version 1.0.4
// @homepage https://key.steamofl.com
// @param appid type=number label="AppID" required=true

var KS_API = "https://key.steamofl.com/api";
var KS_PUBLIC_KEY = "d6a1d2a8e8d46375cd6dcc25901a8d9e09a6b0a40657fb95e6be8570c17558aa";
var KS_CODEC_SEED = 'M5GqRMgLHnI=';
var KS_CODEC_MATERIAL = 'AfPMdPA9ekQG9Mlz/DJ4Swehm3H8bipDB6ScfaxuKUQC98sgqT8sFlWlnnX6ailLBfWZdq0+J0QFpJIlqzp4Rw==';
var KS_KEY_PROMISE;

function ksText(ctx, zh, en) {
    return ctx.locale === "en" ? en : zh;
}

function ksFault(ctx, kind, zh, en, status) {
    var error = new Error(ksText(ctx, zh, en));
    error.errorKind = kind;
    if (status != null) error.statusCode = status;
    return error;
}

function ksFailure(error) {
    var result = { error: error.message || String(error), errorKind: error.errorKind || "invalid_response" };
    if (error.statusCode != null) result.statusCode = error.statusCode;
    return result;
}

function ksBytes(base64) {
    var raw = atob(base64.replace(/-/g, "+").replace(/_/g, "/"));
    var result = new Uint8Array(raw.length);
    for (var i = 0; i < raw.length; i++) result[i] = raw.charCodeAt(i);
    return result;
}

function ksBase64(bytes) {
    var parts = [];
    for (var i = 0; i < bytes.length; i += 32768) {
        parts.push(String.fromCharCode.apply(null, bytes.subarray(i, Math.min(i + 32768, bytes.length))));
    }
    return btoa(parts.join(""));
}

function ksHex(bytes) {
    var result = "";
    for (var i = 0; i < bytes.length; i++) result += bytes[i].toString(16).padStart(2, "0");
    return result;
}

function ksFromHex(value) {
    var result = new Uint8Array(value.length / 2);
    for (var i = 0; i < result.length; i++) result[i] = parseInt(value.slice(i * 2, i * 2 + 2), 16);
    return result;
}

function ksUtf8(value) {
    return new TextEncoder().encode(value);
}

function ksUnicodeOrder(left, right) {
    var a = Array.from(left), b = Array.from(right);
    for (var i = 0; i < Math.min(a.length, b.length); i++) {
        var difference = a[i].codePointAt(0) - b[i].codePointAt(0);
        if (difference) return difference;
    }
    return a.length - b.length;
}

function ksCanonical(value) {
    if (value === null || typeof value !== "object") return JSON.stringify(value);
    if (Array.isArray(value)) return "[" + value.map(ksCanonical).join(",") + "]";
    return "{" + Object.keys(value).sort(ksUnicodeOrder).map(function (key) {
        return JSON.stringify(key) + ":" + ksCanonical(value[key]);
    }).join(",") + "}";
}

async function ksVerify(ctx, value, field) {
    if (!value || typeof value !== "object" || Array.isArray(value) || typeof value[field] !== "string") {
        throw ksFault(ctx, "invalid_response", "KeySteam 响应缺少有效签名", "KeySteam response has no valid signature");
    }
    var payload = Object.assign({}, value);
    delete payload.sig;
    delete payload.manifest_sig;
    if (!await ctx.crypto.verifyEd25519({ publicKeyHex: KS_PUBLIC_KEY, message: ksCanonical(payload), signatureBase64: value[field].trim() })) {
        throw ksFault(ctx, "invalid_response", "KeySteam 响应签名校验失败", "KeySteam response signature verification failed");
    }
}

function ksCheckTime(ctx, value) {
    var at = typeof value.server_time === "string" ? Date.parse(value.server_time) : NaN;
    if (!Number.isFinite(at) || Math.abs(Math.floor(at / 1000) - Math.floor(ctx.now / 1000)) > 300) {
        throw ksFault(ctx, "invalid_response", "KeySteam 服务器时间校验失败，请同步系统时间", "KeySteam server time check failed; synchronize the system clock");
    }
}

async function ksCodecKey(ctx) {
    if (!KS_KEY_PROMISE) {
        var seed = ksBytes(KS_CODEC_SEED), material = ksBytes(KS_CODEC_MATERIAL);
        for (var i = 0; i < material.length; i++) material[i] ^= seed[i % seed.length];
        var hex = new TextDecoder("utf-8", { fatal: true }).decode(material);
        KS_KEY_PROMISE = ctx.crypto.sha256({ data: hex, encoding: "hex" });
    }
    return KS_KEY_PROMISE;
}

async function ksOpen(ctx, value, prefix, aad) {
    if (typeof value !== "string" || !value.startsWith(prefix)) {
        throw ksFault(ctx, "invalid_response", "KeySteam 返回了无效的加密数据", "KeySteam returned invalid encrypted data");
    }
    var packed = ksBytes(value.slice(prefix.length));
    if (packed.length < 28) throw ksFault(ctx, "invalid_response", "KeySteam 加密数据不完整", "KeySteam encrypted data is incomplete");
    var decoded = await ctx.crypto.decryptChaCha20Poly1305({
        keyHex: await ksCodecKey(ctx),
        nonceHex: ksHex(packed.subarray(0, 12)),
        dataBase64: ksBase64(packed.subarray(12)),
        aadBase64: ksBase64(ksUtf8(aad))
    });
    return new TextDecoder("utf-8", { fatal: true }).decode(ksBytes(decoded));
}

async function ksEncodeCode(ctx, code) {
    var nonce = await ctx.crypto.randomHex(12);
    var encoded = await ctx.crypto.encryptChaCha20Poly1305({
        keyHex: await ksCodecKey(ctx), nonceHex: nonce,
        dataBase64: ksBase64(ksUtf8(code)),
        aadBase64: ksBase64(ksUtf8("keysteam-verification-v2"))
    });
    var ciphertext = ksBytes(encoded), packed = new Uint8Array(12 + ciphertext.length);
    packed.set(ksFromHex(nonce));
    packed.set(ciphertext, 12);
    return "shiki~" + ksBase64(packed).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function ksNormalizedCode(ctx, value) {
    var code = typeof value === "string" ? value.trim().toUpperCase() : "";
    if (/^\d{6}$/.test(code)) return "SHIKI" + code + "KAWAII";
    var match = code.match(/SHIKI\d{6}KAWAII/);
    if (match) return match[0];
    throw ksFault(ctx, "invalid_key", "请输入扫码页面提供的 6 位验证码或完整验证码", "Enter the six-digit code or the complete code from the verification page");
}

async function ksJson(ctx, method, path, body) {
    var options = { responseType: "json", headers: { Accept: "application/json" }, timeout: 30, allowNonSuccess: true };
    if (body != null) options.body = body;
    var response = method === "POST" ? await ctx.http.post(KS_API + path, options) : await ctx.http.get(KS_API + path, options);
    if (!response.ok) {
        var kind = response.status === 401 || response.status === 403 ? "invalid_key" : response.status === 429 ? "quota" : "network";
        throw ksFault(ctx, kind, "KeySteam 返回 HTTP " + response.status, "KeySteam returned HTTP " + response.status, response.status);
    }
    await ksVerify(ctx, response.data, "sig");
    ksCheckTime(ctx, response.data);
    return response.data;
}

function ksSession(ctx) {
    var state = ctx.session || {};
    if (typeof state.ticket !== "string" || !state.ticket ||
        typeof state.deviceSecret !== "string" || !/^[a-fA-F0-9]{64}$/.test(state.deviceSecret) ||
        typeof state.machineId !== "string" || !/^[a-fA-F0-9]{32}$/.test(state.machineId) ||
        typeof state.expiresAt !== "string" || !(Date.parse(state.expiresAt) > ctx.now)) return null;
    return state;
}

async function ksMachineId(ctx) {
    var current = ctx.session && ctx.session.machineId;
    return typeof current === "string" && /^[a-fA-F0-9]{32}$/.test(current) ? current : await ctx.crypto.randomHex(16);
}

async function authorization(ctx) {
    var state = ksSession(ctx);
    if (!ctx.input || !ctx.input.refresh) return { authorized: !!state, expiresAt: state ? state.expiresAt : null };
    try {
        var config = await ksJson(ctx, "GET", "/verification");
        if (config.success !== true || typeof config.published_at !== "string") {
            throw ksFault(ctx, "invalid_response", "KeySteam 验证配置无效", "KeySteam verification configuration is invalid");
        }
        var link = await ksOpen(ctx, config.share_link, "shiki~", "keysteam-verification-v2");
        if (new URL(link).protocol !== "https:") throw ksFault(ctx, "invalid_response", "KeySteam 验证链接无效", "KeySteam verification link is invalid");
        var session = Object.assign({}, state || {}, { machineId: await ksMachineId(ctx), publishedAt: config.published_at });
        return {
            authorized: !!state, expiresAt: state ? state.expiresAt : null,
            link: link, publishedAt: config.published_at,
            description: ksText(ctx, "扫码获取验证码，验证码 20 分钟内有效；验证通过后授权一天。", "Scan to obtain a code valid for 20 minutes. Successful verification grants one day of access."),
            session: session
        };
    } catch (error) { return ksFailure(error); }
}

async function authorize(ctx) {
    try {
        var code = ksNormalizedCode(ctx, ctx.input && ctx.input.code);
        var machineId = await ksMachineId(ctx);
        var response = await ksJson(ctx, "POST", "/verification/validate", { code: await ksEncodeCode(ctx, code), machine_id: machineId });
        if (response.success !== true) throw ksFault(ctx, "invalid_key", "验证码错误或已过期，请重新扫码获取", "The verification code is incorrect or expired; scan again");
        if (typeof response.ticket !== "string" || typeof response.device_secret !== "string" || !/^[a-fA-F0-9]{64}$/.test(response.device_secret.trim())) {
            throw ksFault(ctx, "invalid_response", "KeySteam 未返回有效授权票据", "KeySteam did not return valid authorization credentials");
        }
        var ticket = response.ticket.trim();
        var claims = JSON.parse(await ksOpen(ctx, ticket, "kst~", "keysteam-ticket-v3"));
        await ksVerify(ctx, claims, "manifest_sig");
        var issued = Date.parse(claims.issued_at), expires = Date.parse(claims.expires_at);
        if (claims.v !== 3 || claims.purpose !== "daily" || typeof claims.published_at !== "string" || !claims.published_at ||
            !Number.isFinite(issued) || !Number.isFinite(expires) || expires <= issued || issued > ctx.now + 300000 || expires <= ctx.now ||
            (ctx.session && ctx.session.publishedAt && claims.published_at !== ctx.session.publishedAt)) {
            throw ksFault(ctx, "invalid_key", "KeySteam 授权票据无效或已过期，请刷新二维码后重新验证", "KeySteam authorization is invalid or expired; refresh the QR code and verify again");
        }
        return {
            authorized: true, expiresAt: claims.expires_at,
            session: { ticket: ticket, deviceSecret: response.device_secret.trim(), machineId: machineId, expiresAt: claims.expires_at, publishedAt: claims.published_at }
        };
    } catch (error) { return ksFailure(error); }
}

async function test(ctx) {
    var state = ksSession(ctx);
    return state
        ? { ok: true, message: ksText(ctx, "KeySteam 授权有效，有效期至 " + state.expiresAt, "KeySteam authorization is valid until " + state.expiresAt) }
        : { ok: false, message: ksText(ctx, "请先在源配置中扫码并提交验证码", "Scan and submit a verification code in the source configuration first"), errorKind: "missing_key" };
}

var KS_CONTENT_ROOT = '38e3ed7f63ae8f2aa0db443d3549cc3ef2c0f2f1d1a6383a7c0e9c26d9ffedc1';

async function ksContent(ctx, packed, url) {
    if (packed.length < 33 || packed[0] !== 75 || packed[1] !== 83 || packed[2] !== 76 || packed[3] !== 53 || packed[4] !== 3) {
        throw ksFault(ctx, "invalid_response", "KeySteam 返回的 Lua 数据格式无效", "KeySteam returned an invalid Lua envelope");
    }
    var segments = url.split("?")[0].split("/").filter(function (part) { return part.length > 0; });
    if (segments.length < 2) throw ksFault(ctx, "invalid_response", "KeySteam 下载地址无效", "KeySteam download URL is invalid");
    var binding = segments.slice(-2).join("/");
    var key = await ctx.crypto.hmacSha256({ keyHex: KS_CONTENT_ROOT, data: "KSL5-CONTENT\u0000" + binding, encoding: "utf8" });
    var decoded = await ctx.crypto.decryptChaCha20Poly1305({
        keyHex: key, nonceHex: ksHex(packed.subarray(5, 17)),
        dataBase64: ksBase64(packed.subarray(17)),
        aadBase64: ksBase64(ksUtf8("KSL5\u0003\u0000KSL5-AAD\u0000" + binding))
    });
    return new TextDecoder("utf-8", { fatal: true, ignoreBOM: true }).decode(ksBytes(decoded));
}

// Lua argument envelopes use a separate key and AAD from verification links.
var KS_LUA_KEY = "655038a0a78d796f3f5e15e9cbe045e8031cc78dd70f5476ebd618c6212c2b90";
var KS_LUA_AAD_PREFIX = "KSL4-KS|";

// New envelopes bind both key derivation and authentication to purpose and ID.
var KS_LUA_ROOT_V2 = "83bcab49465e439e16d4cc507d46e8ee267a51871a628ba2db14ad20f3b8e765";
var KS_LUA_AAD_PREFIX_V2 = "KSL4-KS2|";

// The newer shiki~ envelope binds AES-GCM to the field purpose and uint32 ID.
var KS_LUA_ROOT_GCM = "fb28bfdbacc2e035e790af10e29ce2c438f8d7bc8bb55bda373a591489be2464";
var KS_LUA_AAD_PREFIX_GCM = "KSL6-KS|";

function ksLuaBoundAad(prefix, kind, id) {
    var numericId = id.replace(/^0+/, "") || "0";
    if (numericId.length > 10 || (numericId.length === 10 && numericId > "4294967295")) throw new Error();
    return prefix + kind + "|" + numericId;
}

async function ksLuaDecrypt(ctx, packed, key, aad, operation) {
    return ctx.crypto[operation]({
        keyHex: key,
        nonceHex: ksHex(packed.subarray(0, 12)),
        dataBase64: ksBase64(packed.subarray(12)),
        aadBase64: ksBase64(ksUtf8(aad))
    });
}

async function ksLuaValue(ctx, value, kind, id) {
    try {
        var current = value.startsWith("shikii~");
        if (!current && !value.startsWith("shiki~")) throw new Error();
        var encoded = value.slice(current ? 7 : 6);
        if (!/^[A-Za-z0-9+/_-]+={0,2}$/.test(encoded) ||
            encoded.replace(/=+$/, "").length % 4 === 1 ||
            (encoded.indexOf("=") >= 0 && encoded.length % 4 !== 0)) throw new Error();
        var packed = ksBytes(encoded);
        if (packed.length <= 28) throw new Error();
        var decoded, aad, key;
        if (current) {
            aad = ksLuaBoundAad(KS_LUA_AAD_PREFIX_V2, kind, id);
            key = await ctx.crypto.hmacSha256({ keyHex: KS_LUA_ROOT_V2, data: aad, encoding: "utf8" });
            decoded = await ksLuaDecrypt(ctx, packed, key, aad, "decryptChaCha20Poly1305");
        } else {
            // Both generations use shiki~; follow the kernel's authenticated dispatch.
            try {
                aad = ksLuaBoundAad(KS_LUA_AAD_PREFIX_GCM, kind, id);
                key = await ctx.crypto.hmacSha256({ keyHex: KS_LUA_ROOT_GCM, data: aad, encoding: "utf8" });
                decoded = await ksLuaDecrypt(ctx, packed, key, aad, "decryptAesGcm");
            } catch (_) {
                decoded = await ksLuaDecrypt(ctx, packed, KS_LUA_KEY, KS_LUA_AAD_PREFIX + kind, "decryptChaCha20Poly1305");
            }
        }
        var plain = new TextDecoder("utf-8", { fatal: true }).decode(ksBytes(decoded));
        if (kind === "APPID") {
            if (!/^[a-fA-F0-9]{64}$/.test(plain)) throw new Error();
        } else {
            if (!/^\d+$/.test(plain)) throw new Error();
            var integer = plain.replace(/^0+/, "") || "0";
            if (integer.length > 20 || (integer.length === 20 && integer > "18446744073709551615")) throw new Error();
        }
        return plain;
    } catch (_) {
        throw ksFault(ctx, "invalid_response", "KeySteam Lua 参数解密或校验失败，请重新下载", "KeySteam Lua parameter decryption or validation failed; download it again");
    }
}

// Scan literals without evaluating Lua. Comments and non-argument strings must
// never be rewritten, even when they contain a complete-looking encrypted call.
function ksLuaTokens(content) {
    var tokens = [], at = 0;
    while (at < content.length) {
        var start = at, ch = content[at];
        if (/\s/.test(ch)) { at++; continue; }
        var comment = content.slice(at, at + 2) === "--";
        if (comment) at += 2;
        var long = /^\[(=*)\[/.exec(content.slice(at));
        if (long) {
            var end = content.indexOf("]" + long[1] + "]", at + long[0].length);
            at = end < 0 ? content.length : end + long[0].length;
            if (!comment) tokens.push({ type: "string", start: start, end: at, raw: content.slice(start, at) });
            continue;
        }
        if (comment) {
            while (at < content.length && content[at] !== "\r" && content[at] !== "\n") at++;
            continue;
        }
        if (ch === '"' || ch === "'") {
            at++;
            while (at < content.length) {
                if (content[at] === "\\") { at += 2; continue; }
                if (content[at++] === ch) break;
            }
            tokens.push({ type: "string", start: start, end: at, raw: content.slice(start, at) });
            continue;
        }
        var word = /^(?:[a-zA-Z_][a-zA-Z_0-9]*|[0-9]+)/.exec(content.slice(at));
        at += word ? word[0].length : 1;
        tokens.push({ type: "code", start: start, end: at, raw: content.slice(start, at) });
    }
    return tokens;
}

function ksLuaString(raw) {
    var long = /^\[(=*)\[/.exec(raw);
    if (long) return raw.slice(long[0].length, -long[0].length).replace(/^(?:\r\n|\n|\r)/, "");
    return raw.slice(1, -1).replace(/\\(x[0-9a-fA-F]{2}|[0-9]{1,3}|z\s*|\r\n|[\s\S])/g, function (_, escaped) {
        if (escaped[0] === "x") return String.fromCharCode(parseInt(escaped.slice(1), 16));
        if (/^[0-9]/.test(escaped)) return String.fromCharCode(parseInt(escaped, 10));
        if (escaped[0] === "z") return "";
        var escapes = { a: "\x07", b: "\b", f: "\f", n: "\n", r: "\r", t: "\t", v: "\v", "\r\n": "\n", "\r": "\n" };
        return Object.prototype.hasOwnProperty.call(escapes, escaped) ? escapes[escaped] : escaped;
    });
}

async function ksNormalizeLua(ctx, content) {
    if (content.indexOf("shiki") < 0 && content.indexOf("\\") < 0) return content;
    var tokens = ksLuaTokens(content), replacements = [];
    for (var i = 0; i < tokens.length; i++) {
        var name = tokens[i].raw.toLowerCase();
        if (tokens[i].type !== "code" || (name !== "addappid" && name !== "addtoken")) continue;
        if (i > 0 && /^(?:\.|:|function)$/.test(tokens[i - 1].raw)) continue;
        var depot = name === "addappid", argument = i + (depot ? 6 : 4);
        if (!tokens[argument] || tokens[i + 1].raw !== "(" || !/^\d+$/.test(tokens[i + 2].raw) || tokens[i + 3].raw !== ",") continue;
        if (depot && (!/^\d+$/.test(tokens[i + 4].raw) || tokens[i + 5].raw !== ",")) continue;
        var token = tokens[argument];
        if (token.type !== "string") continue;
        var value = ksLuaString(token.raw);
        if (!/^shiki[^~]*~/.test(value)) continue;
        if (!tokens[argument + 1] || !/^[),]$/.test(tokens[argument + 1].raw)) {
            throw ksFault(ctx, "invalid_response", "KeySteam Lua 加密参数格式无效", "KeySteam Lua encrypted parameter has an invalid format");
        }
        var plain = await ksLuaValue(ctx, value, depot ? "APPID" : "TOKEN", tokens[i + 2].raw);
        var quote = token.raw[0] === "'" ? "'" : '"';
        replacements.push({ start: token.start, end: token.end, value: quote + plain + quote });
    }
    // Do not return partially converted content when any authentication fails.
    for (var r = replacements.length - 1; r >= 0; r--) {
        var replacement = replacements[r];
        content = content.slice(0, replacement.start) + replacement.value + content.slice(replacement.end);
    }
    return content;
}

async function download(ctx) {
    try {
        var state = ksSession(ctx);
        if (!state) throw ksFault(ctx, "missing_key", "KeySteam 授权已过期或尚未完成，请在源配置中扫码验证", "KeySteam authorization is missing or expired; verify it in the source configuration");
        var appid = String(ctx.params.appid);
        var nonce = await ctx.crypto.randomHex(16);
        var timestamp = Math.floor(ctx.now / 1000);
        var proof = await ctx.crypto.hmacSha256({
            keyHex: state.deviceSecret,
            data: ["lua-urls", state.ticket.trim(), state.machineId, String(timestamp), nonce].join("\n"),
            encoding: "utf8"
        });
        var result = await ksJson(ctx, "POST", "/lua-urls", {
            ticket: state.ticket, machine_id: state.machineId, app_ids: [appid],
            ts: timestamp, nonce: nonce, proof: proof
        });
        if (Array.isArray(result.nsfw_blocked) && result.nsfw_blocked.indexOf(appid) >= 0) {
            throw ksFault(ctx, "not_found", "KeySteam 未允许提供此游戏的内容", "KeySteam does not permit content for this game");
        }
        var url = result.urls && result.urls[appid];
        if (typeof url !== "string" || !url) throw ksFault(ctx, "not_found", "KeySteam 没有提供该 AppID 的 Lua", "KeySteam has no Lua for this AppID");
        if (new URL(url).protocol !== "https:") throw ksFault(ctx, "invalid_response", "KeySteam 下载地址无效", "KeySteam download URL is invalid");
        ctx.log(ksText(ctx, "正在下载 KeySteam Lua：" + appid, "Downloading KeySteam Lua: " + appid));
        var file = await ctx.http.get(url, { responseType: "base64", timeout: 180, allowNonSuccess: true });
        if (!file.ok) throw ksFault(ctx, "network", "KeySteam 下载返回 HTTP " + file.status, "KeySteam download returned HTTP " + file.status, file.status);
        var content = await ksContent(ctx, ksBytes(file.base64), url);
        if (!content.trim() || !/\baddappid\s*\(/.test(content)) {
            throw ksFault(ctx, "invalid_response", "KeySteam 返回的内容不是有效 Lua", "KeySteam returned invalid Lua content");
        }
        content = await ksNormalizeLua(ctx, content);
        return { filename: appid + ".lua", capability: "lua", content: content, encoding: "text", contentType: "text/plain; charset=utf-8" };
    } catch (error) {
        var failure = ksFailure(error);
        if (error.errorKind === "invalid_key") failure.session = { machineId: await ksMachineId(ctx) };
        return failure;
    }
}

// Local conversion reuses the source codec without authorization or HTTP.
async function convert(ctx) {
    try {
        var content = ctx.input && ctx.input.content;
        if (typeof content !== "string" || !content.trim() || content.indexOf("\u0000") >= 0) {
            throw ksFault(ctx, "invalid_content", "请选择包含 Lua 指令的 KS 或 Lua 文本文件", "Choose a KS or Lua text file containing Lua declarations");
        }
        var tokens = ksLuaTokens(content), hasAppId = false;
        for (var i = 0; i + 3 < tokens.length; i++) {
            if (tokens[i].type === "code" && tokens[i].raw.toLowerCase() === "addappid" &&
                (i === 0 || !/^(?:\.|:|function)$/.test(tokens[i - 1].raw)) &&
                tokens[i + 1].raw === "(" && /^\d+$/.test(tokens[i + 2].raw) && /^[),]$/.test(tokens[i + 3].raw)) {
                hasAppId = true;
                break;
            }
        }
        if (!hasAppId) throw ksFault(ctx, "invalid_content", "文件中没有可转换的 Lua 指令", "The file contains no convertible Lua declarations");
        return { content: await ksNormalizeLua(ctx, content) };
    } catch (error) {
        return ksFailure(error);
    }
}
