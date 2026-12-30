// Adapted from Fluent-Steam-Lua (zlib); rewritten for async FlSteamLua host.
// @name ManifestHub2
// @id manifesthub2
// @type query
// @provides manifest
// @manifest-types files
// @description 在网站生成为期 24 小时的 API Key 后授权，按 Depot ID 和 Manifest ID 下载清单文件。
// @author Fluent Steam Lua
// @version 2.1.0
// @homepage https://manifesthub2.filegear-sg.me
// @param appid type=number label="AppID" required=true

var MH2_API = "https://api.manifesthub2.filegear-sg.me";
var MH2_HOME = "https://manifesthub2.filegear-sg.me";
var MH2_MESSAGES = {
    en: {
        authorization: "Open the website, complete verification and generate an API Key. Free keys are valid for 24 hours from issuance by the website. Paste the key here; generate a new key and authorize again when it expires.",
        missing: "Authorize ManifestHub2 with an API Key generated on its website.",
        expired: "The ManifestHub2 API Key is invalid or expired. Generate a new key on the website and authorize again.",
        targets: "This app has no public Depot ID and Manifest ID targets available for download.",
        metadata: "Steam app metadata could not be read. Try again later.",
        unavailable: "ManifestHub2 does not have the requested Depot/Manifest.",
        limited: "ManifestHub2 is limiting requests. Try again later.",
        blocked: "ManifestHub2 returned a website access check. Complete verification on its website and try again.",
        denied: "ManifestHub2 denied this request. Check the source website for access restrictions.",
        network: "ManifestHub2 is temporarily unavailable. Try again later.",
        response: "ManifestHub2 returned an invalid response.",
        valid: "The ManifestHub2 API Key is valid.",
        downloading: "Downloading ManifestHub2 manifest"
    },
    zh: {
        authorization: "打开网站，完成人机验证并生成 API Key。免费 Key 由网站签发起 24 小时有效；粘贴后即可授权，过期请重新生成并授权。",
        missing: "请使用 ManifestHub2 网站生成的 API Key 授权此内容源。",
        expired: "ManifestHub2 API Key 无效或已过期，请到网站重新生成并授权。",
        targets: "此游戏没有可供下载的公开 Depot ID 和 Manifest ID。",
        metadata: "无法读取 Steam 游戏元数据，请稍后重试。",
        unavailable: "ManifestHub2 没有请求的 Depot/Manifest 清单。",
        limited: "ManifestHub2 请求受限，请稍后再试。",
        blocked: "ManifestHub2 返回了网站访问验证，请在网站完成验证后重试。",
        denied: "ManifestHub2 拒绝了此请求，请在来源网站查看访问限制。",
        network: "ManifestHub2 暂时不可用，请稍后再试。",
        response: "ManifestHub2 返回了无效内容。",
        valid: "ManifestHub2 API Key 有效。",
        downloading: "正在下载 ManifestHub2 清单"
    }
};

function mh2Messages(ctx) {
    return MH2_MESSAGES[ctx.locale === "en" ? "en" : "zh"];
}

function mh2Key(ctx) {
    var value = ctx.session && ctx.session.apikey;
    return typeof value === "string" ? value.trim() : "";
}

function mh2Fault(ctx, kind, message, status) {
    var result = { error: mh2Messages(ctx)[message], errorKind: kind };
    if (status != null) result.statusCode = status;
    return result;
}

function mh2Json(response) {
    if (!/^application\/(?:[\w.+-]+\+)?json(?:\s*;|$)/i.test(response.contentType || "")) return null;
    try {
        var text = response.text;
        if (!text && response.base64) {
            var raw = atob(response.base64), bytes = new Uint8Array(raw.length);
            for (var i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
            text = new TextDecoder("utf-8", { fatal: true }).decode(bytes);
        }
        var value = JSON.parse(text);
        return value && typeof value === "object" && !Array.isArray(value) ? value : null;
    } catch (_) { return null; }
}

function mh2NotFound(response, data) {
    return response.status === 404 && data && data.success === false && data.error === "Manifest not found";
}

function mh2Failure(ctx, response, data) {
    if (response.status === 401 || response.status === 403) {
        if (data && data.success === false && typeof data.error === "string" &&
            /(?:api\s*key.*(?:invalid|expired)|invalid.*api\s*key)/i.test(data.error)) {
            var failure = mh2Fault(ctx, "invalid_key", "expired", response.status);
            failure.session = null;
            return failure;
        }
        return mh2Fault(ctx, data ? "permission_denied" : "network", data ? "denied" : "blocked", response.status);
    }
    if (response.status === 429) return mh2Fault(ctx, "quota", "limited", response.status);
    if (response.status >= 500) return mh2Fault(ctx, "network", "network", response.status);
    if (mh2NotFound(response, data)) return mh2Fault(ctx, "not_found", "unavailable", response.status);
    if (!response.ok) return mh2Fault(ctx, "invalid_response", "response", response.status);
    return null;
}

async function mh2Probe(ctx, key) {
    var response = await ctx.http.get(MH2_API + "/manifest?apikey=" + encodeURIComponent(key) + "&depotid=1&manifestid=1", {
        headers: { Accept: "application/json" }, responseType: "text",
        timeout: 30, maxBytes: 128 * 1024, allowNonSuccess: true
    });
    var data = mh2Json(response);
    // This exact API response confirms authentication precedes manifest lookup.
    if (mh2NotFound(response, data)) return null;
    return mh2Failure(ctx, response, data) || mh2Fault(ctx, "invalid_response", "response", response.status);
}

async function authorization(ctx) {
    var key = mh2Key(ctx);
    var result = { authorized: !!key };
    if (!ctx.input || !ctx.input.refresh) return result;
    result.link = MH2_HOME;
    result.description = mh2Messages(ctx).authorization;
    result.inputType = "apiKey";
    if (key) {
        var failure = await mh2Probe(ctx, key);
        if (failure) {
            if (failure.errorKind !== "invalid_key") return failure;
            result.authorized = false;
            result.session = null;
        }
    }
    return result;
}

async function authorize(ctx) {
    var value = ctx.input && ctx.input.code;
    var key = typeof value === "string" ? value.trim() : "";
    if (!key) return Object.assign({ authorized: false }, mh2Fault(ctx, "missing_key", "missing"));
    var failure = await mh2Probe(ctx, key);
    if (failure) return Object.assign({ authorized: false }, failure);
    // The key is opaque; pasting it does not reveal its issue or expiry time.
    return { authorized: true, session: { apikey: key } };
}

async function test(ctx) {
    var key = mh2Key(ctx);
    var failure = key ? await mh2Probe(ctx, key) : mh2Fault(ctx, "missing_key", "missing");
    if (!failure) return { ok: true, message: mh2Messages(ctx).valid };
    var result = { ok: false, message: failure.error, errorKind: failure.errorKind };
    if (failure.statusCode != null) result.statusCode = failure.statusCode;
    if (Object.prototype.hasOwnProperty.call(failure, "session")) result.session = failure.session;
    return result;
}

function mh2ManifestId(value) {
    return typeof value === "string" && /^[1-9]\d*$/.test(value) &&
        (value.length < 20 || (value.length === 20 && value <= "18446744073709551615"));
}

async function mh2PublicTargets(ctx) {
    var response = await ctx.http.get("https://api.steamcmd.net/v1/info/" + encodeURIComponent(ctx.params.appid), {
        headers: { Accept: "application/json" }, responseType: "json",
        timeout: 30, maxBytes: 8 * 1024 * 1024, allowNonSuccess: true
    });
    if (!response.ok) return mh2Fault(ctx, "network", "metadata", response.status);
    var data = response.data;
    var app = data && data.data && data.data[String(ctx.params.appid)];
    var depots = app && app.depots;
    if (!data || data.status !== "success" || !depots || typeof depots !== "object" || Array.isArray(depots)) {
        return mh2Fault(ctx, "invalid_response", "metadata", response.status);
    }
    var targets = [];
    for (var depotId of Object.keys(depots)) {
        if (!/^[1-9]\d*$/.test(depotId) || !Number.isSafeInteger(Number(depotId))) continue;
        var depot = depots[depotId];
        if (!depot || typeof depot !== "object" || depot.depotfromapp != null) continue;
        var manifest = depot.manifests && depot.manifests.public;
        if (manifest == null) continue;
        if (typeof manifest !== "object" || !mh2ManifestId(manifest.gid)) return mh2Fault(ctx, "invalid_response", "metadata", response.status);
        targets.push({ depotId: Number(depotId), manifestId: manifest.gid });
    }
    return { targets: targets };
}

async function download(ctx) {
    var key = mh2Key(ctx);
    if (!key) return mh2Fault(ctx, "missing_key", "missing");
    var targets = ctx.params.depotid != null && ctx.params.gid != null
        ? [{ depotId: ctx.params.depotid, manifestId: ctx.params.gid }]
        : ctx.params.manifestPins || [];
    if (targets.length === 0) {
        var metadata = await mh2PublicTargets(ctx);
        if (metadata.error) return metadata;
        targets = metadata.targets;
    }
    if (targets.length === 0) return mh2Fault(ctx, "not_found", "targets");
    var artifacts = [];
    for (var target of targets) {
        ctx.log(mh2Messages(ctx).downloading + " · " + target.depotId + "/" + target.manifestId);
        var response = await ctx.http.get(MH2_API + "/manifest?apikey=" + encodeURIComponent(key) +
            "&depotid=" + encodeURIComponent(target.depotId) + "&manifestid=" + encodeURIComponent(target.manifestId), {
            headers: { Accept: "application/octet-stream, application/json" },
            responseType: "base64", timeout: 180, allowNonSuccess: true
        });
        var data = mh2Json(response);
        var failure = mh2Failure(ctx, response, data);
        if (failure) return failure;
        if (!response.base64 || /html|json/i.test(response.contentType || "")) {
            return mh2Fault(ctx, "invalid_response", "response", response.status);
        }
        var prefix = atob(response.base64.slice(0, 1024));
        if (/^\s*[<{\[]/.test(prefix)) return mh2Fault(ctx, "invalid_response", "response", response.status);
        artifacts.push({
            filename: target.depotId + "_" + target.manifestId + ".manifest",
            content: response.base64, encoding: "base64",
            contentType: response.contentType || "application/octet-stream", capability: "manifestFiles"
        });
    }
    return { artifacts: artifacts };
}
