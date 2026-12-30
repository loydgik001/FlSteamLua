// Adapted from Fluent-Steam-Lua (zlib); rewritten for async FlSteamLua host.
// @name LuaTools
// @id luatools
// @type query
// @provides lua,manifest
// @manifest-types files
// @description 使用 lua.tools 的网站登录 Cookie 授权，下载 AppID 对应的 Lua 文件或清单压缩包。
// @author Fluent Steam Lua
// @version 3.0.2
// @homepage https://lua.tools
// @param source type=text label="清单源" description="lua.tools 的清单来源，例如 Luie、Ryuu、Sushi" default="Luie"
// @param gameName type=text label="游戏名（可选）" description="仅用于服务端记录，可留空" required=false
// @param appid type=number label="AppID" required=true

var LT_API = "https://lua.tools";
var LT_AUTH_COOKIE = /^sb-db-auth-token(?:\.\d+)?$/;
var LT_MESSAGES = {
    en: {
        authorization: "Open lua.tools and sign in with Discord. In your browser's Developer Tools, open Network and check an AppID on the website. Copy that request's complete Cookie header, including every sb-db-auth-token chunk, and paste it here.",
        missing: "Authorize LuaTools with the Cookie from a signed-in lua.tools request.",
        cookie: "Paste the complete Cookie request header, including sb-db-auth-token and all its chunks.",
        expired: "The lua.tools login Cookie is invalid or expired. Sign in on the website and authorize again with a fresh Cookie.",
        valid: "The lua.tools login Cookie is valid.",
        response: "lua.tools returned an invalid response.",
        denied: "lua.tools denied this request. Check your account's access on the website.",
        blocked: "lua.tools returned a website access check. Complete it in your browser and try again.",
        unavailable: "This AppID has no manifest available from the selected lua.tools source.",
        providerUnavailable: "The lua.tools provider “{source}” has no manifest for this AppID. Check the provider in this source's settings.",
        limited: "lua.tools is limiting requests or downloads. Try again later.",
        network: "lua.tools is temporarily unavailable. Try again later.",
        downloading: "Downloading lua.tools manifest"
    },
    zh: {
        authorization: "打开 lua.tools 并使用 Discord 登录。在浏览器开发者工具的 Network（网络）中，查看网站检查 AppID 的请求，复制完整的 Cookie 请求头，包括所有 sb-db-auth-token 分块，然后粘贴到这里。",
        missing: "请使用已登录 lua.tools 的请求 Cookie 授权此内容源。",
        cookie: "请粘贴完整的 Cookie 请求头，包括 sb-db-auth-token 及其全部分块。",
        expired: "lua.tools 登录 Cookie 无效或已过期，请在网站重新登录并使用新的 Cookie 授权。",
        valid: "lua.tools 登录 Cookie 有效。",
        response: "lua.tools 返回了无效内容。",
        denied: "lua.tools 拒绝了此请求，请在网站检查账户的访问权限。",
        blocked: "lua.tools 返回了网站访问验证，请在浏览器完成验证后重试。",
        unavailable: "此 AppID 在所选 lua.tools 清单源中没有可用清单。",
        providerUnavailable: "lua.tools 清单源「{source}」没有此 AppID 的可用清单，请检查此内容源的清单来源配置。",
        limited: "lua.tools 请求或下载额度受限，请稍后再试。",
        network: "lua.tools 暂时不可用，请稍后再试。",
        downloading: "正在下载 lua.tools 清单"
    }
};

function ltMessages(ctx) {
    return LT_MESSAGES[ctx.locale === "en" ? "en" : "zh"];
}

function ltFault(ctx, kind, message, status) {
    var result = { error: ltMessages(ctx)[message], errorKind: kind };
    if (status != null) result.statusCode = status;
    return result;
}

function ltCookie(value) {
    if (typeof value !== "string" || value.length > 32 * 1024 ||
        /[\x00-\x1f\x7f]/.test(value)) return null;
    var parts = value.trim().split(";"), cookies = [], authenticated = false;
    for (var part of parts) {
        var pair = part.trim(), index = pair.indexOf("=");
        if (index <= 0) return null;
        var name = pair.slice(0, index), content = pair.slice(index + 1);
        if (!/^[A-Za-z0-9!#$%&'*+\-.^_|~]+$/.test(name) ||
            !/^[\x21\x23-\x2b\x2d-\x3a\x3c-\x5b\x5d-\x7e]*$/.test(content)) return null;
        if (LT_AUTH_COOKIE.test(name) && content) authenticated = true;
        cookies.push(name + "=" + content);
    }
    return authenticated ? cookies.join("; ") : null;
}

function ltRotatedCookie(cookie, headers) {
    var header = headers["set-cookie"];
    if (typeof header !== "string") return cookie;
    var values = new Map();
    for (var pair of cookie.split("; ")) {
        var index = pair.indexOf("=");
        values.set(pair.slice(0, index), pair.slice(index + 1));
    }
    var pattern = /(?:^|,\s*)(sb-db-auth-token(?:\.\d+)?)=([^;,\r\n]*)/g;
    var match;
    while ((match = pattern.exec(header)) !== null) {
        if (match[2]) values.set(match[1], match[2]);
        else values.delete(match[1]);
    }
    return ltCookie(Array.from(values, function (entry) {
        return entry[0] + "=" + entry[1];
    }).join("; "));
}

function ltFailure(ctx, response) {
    if (response.status === 401) {
        return Object.assign(ltFault(ctx, "invalid_key", "expired", response.status), { session: null });
    }
    if (response.status === 403) {
        var html = /html/i.test(response.contentType);
        return ltFault(ctx, html ? "network" : "permission_denied", html ? "blocked" : "denied", response.status);
    }
    if (response.status === 404) return ltFault(ctx, "not_found", "unavailable", response.status);
    if (response.status === 429) return ltFault(ctx, "quota", "limited", response.status);
    if (response.status >= 500) return ltFault(ctx, "network", "network", response.status);
    return ltFault(ctx, "invalid_response", "response", response.status);
}

async function ltVerify(ctx, cookie) {
    // The supporter-status endpoint is public; this check requires a login without downloading.
    var response = await ctx.http.get(LT_API + "/api/manifest/check?appid=440", {
        headers: { Cookie: cookie, Accept: "application/json" },
        responseType: "text", timeout: 30, maxBytes: 1024 * 1024, allowNonSuccess: true
    });
    if (!response.ok) return ltFailure(ctx, response);
    if (!/^application\/(?:[\w.+-]+\+)?json(?:\s*;|$)/i.test(response.contentType)) {
        return ltFault(ctx, "invalid_response", "response", response.status);
    }
    var data;
    try { data = JSON.parse(response.text); }
    catch (_) { return ltFault(ctx, "invalid_response", "response", response.status); }
    if (!data || typeof data !== "object" || Array.isArray(data) || Object.keys(data).length === 0 ||
        Object.prototype.hasOwnProperty.call(data, "error") ||
        !Object.values(data).every(function (source) {
            return typeof source === "string" && source.length > 0;
        })) return ltFault(ctx, "invalid_response", "response", response.status);
    var next = ltRotatedCookie(cookie, response.headers);
    return next ? { cookie: next } : ltFault(ctx, "invalid_response", "response", response.status);
}

async function authorization(ctx) {
    var cookie = ltCookie(ctx.session.cookie);
    var result = { authorized: cookie !== null };
    if (!ctx.input.refresh) return result;
    result.link = LT_API;
    result.description = ltMessages(ctx).authorization;
    result.inputType = "cookie";
    if (cookie) {
        var checked = await ltVerify(ctx, cookie);
        if (checked.error) {
            if (checked.errorKind !== "invalid_key") return checked;
            result.authorized = false;
            result.session = null;
        } else if (checked.cookie !== cookie) {
            result.session = { cookie: checked.cookie };
        }
    }
    return result;
}

async function authorize(ctx) {
    var value = ctx.input.code;
    var cookie = ltCookie(typeof value === "string" ? value.trim() : value);
    if (!cookie) return Object.assign({ authorized: false }, ltFault(ctx, "missing_key", "cookie"));
    var checked = await ltVerify(ctx, cookie);
    if (checked.error) return Object.assign({ authorized: false }, checked);
    return { authorized: true, session: { cookie: checked.cookie } };
}

async function test(ctx) {
    var cookie = ltCookie(ctx.session.cookie);
    var checked = cookie ? await ltVerify(ctx, cookie) : ltFault(ctx, "missing_key", "missing");
    if (!checked.error) {
        var success = { ok: true, message: ltMessages(ctx).valid };
        if (checked.cookie !== cookie) success.session = { cookie: checked.cookie };
        return success;
    }
    var result = { ok: false, message: checked.error, errorKind: checked.errorKind };
    if (checked.statusCode != null) result.statusCode = checked.statusCode;
    if (Object.prototype.hasOwnProperty.call(checked, "session")) result.session = checked.session;
    return result;
}

async function download(ctx) {
    var cookie = ltCookie(ctx.session.cookie);
    if (!cookie) return ltFault(ctx, "missing_key", "missing");
    var appid = ctx.params.appid, source = ctx.params.source || "Luie";
    var url = LT_API + "/api/manifest/download?appid=" + encodeURIComponent(appid) +
        "&source=" + encodeURIComponent(source);
    if (ctx.params.gameName) url += "&game_name=" + encodeURIComponent(ctx.params.gameName);
    ctx.log(ltMessages(ctx).downloading + " · " + appid + " · " + source);
    var response = await ctx.http.get(url, {
        headers: { Cookie: cookie, Accept: "text/plain, application/zip, application/octet-stream" },
        responseType: "base64", timeout: 180, allowNonSuccess: true
    });
    if (!response.ok) {
        var failure = ltFailure(ctx, response);
        if (response.status === 404) failure.error = ltMessages(ctx).providerUnavailable.replace("{source}", source);
        return failure;
    }
    if (!response.base64 || /html|json/i.test(response.contentType)) {
        return ltFault(ctx, "invalid_response", "response", response.status);
    }
    var result = {
        filename: appid + ".zip", content: response.base64, encoding: "base64",
        contentType: response.contentType || "application/zip"
    };
    if (!/^PK(?:\x03\x04|\x05\x06)/.test(atob(response.base64.slice(0, 8)))) {
        if (!/^text\/plain(?:\s*;|$)/i.test(response.contentType)) {
            return ltFault(ctx, "invalid_response", "response", response.status);
        }
        var content;
        try {
            var raw = atob(response.base64), bytes = new Uint8Array(raw.length);
            for (var index = 0; index < raw.length; index++) bytes[index] = raw.charCodeAt(index);
            content = new TextDecoder("utf-8", { fatal: true }).decode(bytes);
        } catch (_) { return ltFault(ctx, "invalid_response", "response", response.status); }
        if (/^\s*</.test(content) || !/^\s*addappid\s*\(/m.test(content)) {
            return ltFault(ctx, "invalid_response", "response", response.status);
        }
        result = {
            filename: appid + ".lua", content: content, encoding: "text",
            contentType: "text/plain; charset=utf-8", capability: "lua"
        };
    }
    var next = ltRotatedCookie(cookie, response.headers);
    if (!next) return ltFault(ctx, "invalid_response", "response", response.status);
    if (next !== cookie) result.session = { cookie: next };
    return result;
}
