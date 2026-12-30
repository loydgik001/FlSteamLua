// @name SteamManifestCache (SAI)
// @id steammanifestcache
// @type query
// @provides lua,manifest
// @manifest-types ids
// @description 使用 SAI 接口获取游戏配置、Depot 密钥和清单版本，需要 GitHub Personal Access Token。
// @author FlSteamLua
// @version 1.0.0
// @homepage https://github.com/pjy612/SteamManifestCache
// @param githubToken type=password label="GitHub Token" description="令牌通过 HTTP 发送给 SAI（smd.1024dream.net）；使用无仓库访问权限的专用令牌。 Sent to SAI over HTTP; use a dedicated token without repository access." required=true

var SMA_API = "http://smd.1024dream.net/api/SteamManifest";
var SMA_MESSAGES = {
    zh: {
        appid: "请输入有效的 Steam AppID。",
        capabilities: "此来源提供 Lua 和清单版本。",
        token: "请在来源配置中填写有效的 GitHub Token。",
        invalidToken: "SAI 拒绝了 GitHub Token，请检查令牌是否有效。",
        denied: "SAI 拒绝了访问，请检查此来源的访问状态。",
        quota: "SAI 请求额度已用完，请稍后重试。",
        network: "无法访问 SAI 服务，请检查网络后重试。",
        response: "SAI 返回的内容格式无效。",
        envelope: "SAI 返回的加密数据无法解码。",
        missing: "SAI 没有提供此游戏所需的内容。",
        manifests: "SAI 没有提供所请求的清单版本。",
        ready: "SAI 服务可以访问，当前版本为 ",
        downloading: "正在获取 SAI 游戏配置"
    },
    en: {
        appid: "Enter a valid Steam AppID.",
        capabilities: "This source provides Lua and manifest IDs.",
        token: "Enter a valid GitHub token in the source configuration.",
        invalidToken: "SAI rejected the GitHub token. Check that the token is valid.",
        denied: "SAI denied access. Check the source access status.",
        quota: "The SAI request quota has been reached. Try again later.",
        network: "The SAI service is unavailable. Check the network and try again.",
        response: "SAI returned an invalid response.",
        envelope: "The encrypted SAI response could not be decoded.",
        missing: "SAI did not provide the required content for this game.",
        manifests: "SAI did not provide the requested manifest version.",
        ready: "The SAI service is available. Its current version is ",
        downloading: "Fetching SAI game configuration"
    }
};
var SMA_FAILURE_KEYS = {
    invalid_input: "appid",
    not_configured: "token",
    invalid_key: "invalidToken",
    permission_denied: "denied",
    quota: "quota",
    not_found: "missing",
    invalid_response: "response",
    network: "network"
};

function smaMessage(ctx, key) {
    return SMA_MESSAGES[ctx.locale === "en" ? "en" : "zh"][key];
}

function smaFault(ctx, kind, messageKey, statusCode) {
    var error = new Error(smaMessage(ctx, messageKey));
    error.errorKind = kind;
    error.messageKey = messageKey;
    if (statusCode != null) error.statusCode = statusCode;
    return error;
}

function smaFailure(ctx, error) {
    var kind = error && error.errorKind || "network";
    var messageKey = error && error.messageKey || SMA_FAILURE_KEYS[kind] || "network";
    var result = {error: smaMessage(ctx, messageKey), errorKind: kind};
    if (error && error.statusCode != null) result.statusCode = error.statusCode;
    return result;
}

function smaId(value) {
    return typeof value === "number" && Number.isInteger(value) &&
        value > 0 && value <= 4294967295;
}

function smaGid(value) {
    return typeof value === "string" && /^[1-9]\d*$/.test(value) &&
        (value.length < 20 || value.length === 20 && value <= "18446744073709551615");
}

function smaToken(ctx) {
    var token = typeof ctx.params.githubToken === "string" ? ctx.params.githubToken.trim() : "";
    if (!token || /[\r\n\u0000]/.test(token)) throw smaFault(ctx, "not_configured", "token");
    return token;
}

function smaBytes(ctx, encoded) {
    if (typeof encoded !== "string" || encoded.length % 4 !== 0 ||
        !/^[A-Za-z0-9+/]*={0,2}$/.test(encoded)) {
        throw smaFault(ctx, "invalid_response", "envelope");
    }
    var binary;
    try { binary = atob(encoded); }
    catch (_) { throw smaFault(ctx, "invalid_response", "envelope"); }
    var bytes = new Uint8Array(binary.length);
    for (var index = 0; index < binary.length; index++) bytes[index] = binary.charCodeAt(index);
    return bytes;
}

function smaBase64(bytes) {
    var binary = "";
    for (var offset = 0; offset < bytes.length; offset += 32768) {
        binary += String.fromCharCode.apply(null, bytes.subarray(offset, offset + 32768));
    }
    return btoa(binary);
}

function smaHex(bytes) {
    var result = "";
    for (var value of bytes) result += value.toString(16).padStart(2, "0");
    return result;
}

async function smaDecodeEnvelope(ctx, encoded) {
    var packet = smaBytes(ctx, encoded);
    if (packet.length < 35 || packet[0] !== 83 || packet[1] !== 65 || packet[2] !== 73 ||
        (packet.length - 19) % 16 !== 0) {
        throw smaFault(ctx, "invalid_response", "envelope");
    }
    var iv = packet.slice(-16);
    var key = iv.slice();
    key.set([83, 65, 73]);
    var decoded;
    try {
        decoded = await ctx.crypto.decryptAesCbc({
            keyHex: smaHex(key),
            ivHex: smaHex(iv),
            dataBase64: smaBase64(packet.subarray(3, packet.length - 16))
        });
    } catch (_) {
        throw smaFault(ctx, "invalid_response", "envelope");
    }
    return smaBytes(ctx, decoded);
}

async function smaRequest(ctx, path) {
    var response = await ctx.http.get(SMA_API + path, {
        headers: {Accept: "application/json", token: smaToken(ctx)},
        responseType: "text",
        timeout: 60,
        maxBytes: 8 * 1024 * 1024,
        allowNonSuccess: true
    });
    if (response.status === 401) throw smaFault(ctx, "invalid_key", "invalidToken", 401);
    if (response.status === 403) throw smaFault(ctx, "permission_denied", "denied", 403);
    if (response.status === 404) throw smaFault(ctx, "not_found", "missing", 404);
    if (response.status === 429) throw smaFault(ctx, "quota", "quota", 429);
    if (!response.ok) throw smaFault(ctx, "network", "network", response.status);
    var envelope;
    try { envelope = JSON.parse(response.text); }
    catch (_) { throw smaFault(ctx, "invalid_response", "response", response.status); }
    if (typeof envelope !== "string") throw smaFault(ctx, "invalid_response", "response", response.status);
    var plaintext = await smaDecodeEnvelope(ctx, envelope);
    var data;
    try { data = JSON.parse(new TextDecoder("utf-8", {fatal: true}).decode(plaintext)); }
    catch (_) { throw smaFault(ctx, "invalid_response", "response", response.status); }
    if (!data || typeof data !== "object" || Array.isArray(data)) {
        throw smaFault(ctx, "invalid_response", "response", response.status);
    }
    return data;
}

function smaAppInfo(ctx, data, appId) {
    var config = data.config;
    if (!config || typeof config !== "object" || Array.isArray(config) || config.appId !== appId ||
        !Array.isArray(data.manifests) || typeof data.keys !== "string" || typeof data.tokens !== "string") {
        throw smaFault(ctx, "invalid_response", "response");
    }
    var ids = new Set([appId]);
    var configurations = [config];
    for (var index = 0; index < configurations.length; index++) {
        var current = configurations[index];
        if (!current || typeof current !== "object" || Array.isArray(current) ||
            !smaId(current.appId) || !Array.isArray(current.packagedlcs)) {
            throw smaFault(ctx, "invalid_response", "response");
        }
        ids.add(current.appId);
        for (var name of ["depots", "configs", "dlcs"]) {
            if (!Array.isArray(current[name]) || current[name].some(function (id) { return !smaId(id); })) {
                throw smaFault(ctx, "invalid_response", "response");
            }
            for (var id of current[name]) ids.add(id);
        }
        for (var packaged of current.packagedlcs) configurations.push(packaged);
    }
    var pins = new Map();
    for (var value of data.manifests) {
        var match = typeof value === "string" ? /^([1-9]\d*)_([1-9]\d*)$/.exec(value) : null;
        if (!match || !smaId(Number(match[1])) || !smaGid(match[2])) {
            throw smaFault(ctx, "invalid_response", "response");
        }
        var depotId = Number(match[1]);
        var previous = pins.get(depotId);
        if (previous && previous.manifestId !== match[2]) throw smaFault(ctx, "invalid_response", "response");
        pins.set(depotId, {depotId: depotId, manifestId: match[2]});
    }
    return {
        ids: ids,
        pins: Array.from(pins.values()),
        keysEnvelope: data.keys,
        tokensEnvelope: data.tokens
    };
}

function smaReadKeys(ctx, bytes) {
    var keys = new Map();
    var view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
    var offset = 0;
    while (offset < bytes.length) {
        if (bytes.length - offset < 8) throw smaFault(ctx, "invalid_response", "response");
        var id = view.getUint32(offset, true);
        var length = view.getUint32(offset + 4, true);
        if (!smaId(id) || length !== 32 || bytes.length - offset - 8 < length) {
            throw smaFault(ctx, "invalid_response", "response");
        }
        var key = smaHex(bytes.subarray(offset + 8, offset + 8 + length));
        if (keys.has(id) && keys.get(id) !== key) throw smaFault(ctx, "invalid_response", "response");
        keys.set(id, key);
        offset += 8 + length;
    }
    return keys;
}

function smaReadTokens(ctx, bytes) {
    if (bytes.length % 12 !== 0) throw smaFault(ctx, "invalid_response", "response");
    var tokens = new Map();
    var view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
    for (var offset = 0; offset < bytes.length; offset += 12) {
        var id = view.getUint32(offset, true);
        if (!smaId(id)) throw smaFault(ctx, "invalid_response", "response");
        var low = BigInt(view.getUint32(offset + 4, true));
        var high = BigInt(view.getUint32(offset + 8, true));
        var token = (high << 32n) | low;
        if (token === 0n) continue;
        var value = token.toString();
        if (tokens.has(id) && tokens.get(id) !== value) throw smaFault(ctx, "invalid_response", "response");
        tokens.set(id, value);
    }
    return tokens;
}

function smaSelectedPins(ctx, available) {
    var params = ctx.params;
    var requested;
    if (params.depotid != null || params.gid != null) {
        if (!smaId(params.depotid) || !smaGid(params.gid)) throw smaFault(ctx, "invalid_input", "manifests");
        requested = [{depotId: params.depotid, manifestId: params.gid}];
    } else if (params.manifestPins && params.manifestPins.length) {
        requested = params.manifestPins;
    } else {
        return available;
    }
    var pins = new Map();
    for (var pin of available) pins.set(pin.depotId + "_" + pin.manifestId, pin);
    var selected = new Map();
    for (var target of requested) {
        var name = target.depotId + "_" + target.manifestId;
        if (!pins.has(name)) throw smaFault(ctx, "not_found", "manifests");
        selected.set(name, pins.get(name));
    }
    return Array.from(selected.values());
}

function smaLua(appId, ids, keys, tokens, pins) {
    var declared = new Set([appId]);
    for (var id of ids) declared.add(id);
    for (var id of keys.keys()) declared.add(id);
    for (var id of tokens.keys()) declared.add(id);
    var lines = [];
    for (var id of declared) {
        var key = keys.get(id);
        lines.push(key ? "addappid(" + id + ", 1, \"" + key + "\")" : "addappid(" + id + ")");
    }
    for (var token of tokens) lines.push("addtoken(" + token[0] + ", \"" + token[1] + "\")");
    for (var pin of pins) lines.push("setManifestid(" + pin.depotId + ", \"" + pin.manifestId + "\", 0)");
    return lines.join("\n") + "\n";
}

async function download(ctx) {
    try {
        var appId = ctx.params.appid;
        if (!smaId(appId)) throw smaFault(ctx, "invalid_input", "appid");
        var requested = ctx.params.requestedCapabilities || [];
        if (requested.some(function (capability) { return capability !== "lua" && capability !== "manifestIds"; })) {
            throw smaFault(ctx, "invalid_input", "capabilities");
        }
        var wantLua = requested.length === 0 || requested.indexOf("lua") >= 0;
        var wantIds = requested.length === 0 || requested.indexOf("manifestIds") >= 0;
        ctx.log(smaMessage(ctx, "downloading") + " · " + appId);
        var data = await smaRequest(ctx, "/GetAppInfo?appId=" + appId);
        var info = smaAppInfo(ctx, data, appId);
        var artifacts = [];
        if (wantLua) {
            var keys = smaReadKeys(ctx, await smaDecodeEnvelope(ctx, info.keysEnvelope));
            var tokens = smaReadTokens(ctx, await smaDecodeEnvelope(ctx, info.tokensEnvelope));
            artifacts.push({
                filename: appId + ".lua",
                content: smaLua(appId, info.ids, keys, tokens, info.pins),
                encoding: "text",
                capability: "lua",
                contentType: "text/plain; charset=utf-8"
            });
        }
        var pins = wantIds ? smaSelectedPins(ctx, info.pins) : [];
        if (wantIds && !wantLua && pins.length === 0) throw smaFault(ctx, "not_found", "manifests");
        return {artifacts: artifacts, manifestPins: pins};
    } catch (error) {
        return smaFailure(ctx, error);
    }
}

async function test(ctx) {
    try {
        var data = await smaRequest(ctx, "/Ver");
        if (typeof data.ver !== "string" || !/^\d+(?:\.\d+){1,3}$/.test(data.ver) ||
            !Number.isSafeInteger(data.ts) || data.ts < 0 ||
            !Number.isSafeInteger(data.used) || data.used < 0 ||
            typeof data.coreUrl !== "string" || !/^https?:\/\//i.test(data.coreUrl) ||
            typeof data.coreMd5 !== "string" || !/^[0-9a-fA-F]{32}$/.test(data.coreMd5)) {
            throw smaFault(ctx, "invalid_response", "response");
        }
        return {ok: true, message: smaMessage(ctx, "ready") + data.ver};
    } catch (error) {
        var failure = smaFailure(ctx, error);
        var result = {ok: false, message: failure.error, errorKind: failure.errorKind};
        if (failure.statusCode != null) result.statusCode = failure.statusCode;
        return result;
    }
}
