// @name ManiLuaHub
// @id maniluahub
// @type query
// @provides lua
// @description 通过 ManiLuaHub 公开接口下载已验证的 Lua，无需 API Key。
// @author FlSteamLua
// @version 1.0.0
// @homepage https://maniluahub.com/zh/docs
// @param appid type=number label="AppID" required=true

var MLH_HOME = "https://maniluahub.com";
var MLH_MESSAGES = {
    en: {
        appid: "Enter a valid Steam AppID.",
        unavailable: "ManiLuaHub has no verified Lua for this AppID.",
        response: "ManiLuaHub returned invalid content.",
        denied: "ManiLuaHub denied this request. Check access on its website.",
        limited: "ManiLuaHub is limiting requests. Try again later.",
        network: "ManiLuaHub is temporarily unavailable. Try again later.",
        valid: "The ManiLuaHub public API is available.",
        downloading: "Downloading ManiLuaHub Lua"
    },
    zh: {
        appid: "请输入有效的 Steam AppID。",
        unavailable: "ManiLuaHub 没有此 AppID 已验证的 Lua。",
        response: "ManiLuaHub 返回了无效内容。",
        denied: "ManiLuaHub 拒绝了请求，请在网站检查访问状态。",
        limited: "ManiLuaHub 请求受限，请稍后再试。",
        network: "ManiLuaHub 暂时不可用，请稍后再试。",
        valid: "ManiLuaHub 公开接口可用。",
        downloading: "正在下载 ManiLuaHub Lua"
    }
};

function mlhMessage(ctx, key) {
    return MLH_MESSAGES[ctx.locale === "en" ? "en" : "zh"][key];
}

function mlhFailure(ctx, kind, message, status) {
    var result = { error: mlhMessage(ctx, message), errorKind: kind };
    if (status != null) result.statusCode = status;
    return result;
}

function mlhAppId(value) {
    var id = String(value == null ? "" : value);
    return /^[1-9]\d*$/.test(id) && Number(id) <= 4294967295 ? id : null;
}

function mlhHttpFailure(ctx, response) {
    if (response.status === 404) return mlhFailure(ctx, "not_found", "unavailable", response.status);
    if (response.status === 429) return mlhFailure(ctx, "quota", "limited", response.status);
    if (response.status === 401 || response.status === 403) return mlhFailure(ctx, "permission_denied", "denied", response.status);
    if (response.status >= 500) return mlhFailure(ctx, "network", "network", response.status);
    if (!response.ok) return mlhFailure(ctx, "invalid_response", "response", response.status);
    return null;
}

async function mlhMetadata(ctx, appid) {
    var response = await ctx.http.get(MLH_HOME + "/api/v1/manifest/" + appid, {
        responseType: "text", headers: { Accept: "application/json" },
        timeout: 30, maxBytes: 256 * 1024, allowNonSuccess: true
    });
    var failure = mlhHttpFailure(ctx, response);
    if (failure) return failure;
    var data;
    try {
        if (!/^application\/json(?:\s*;|$)/i.test(response.contentType || "")) throw new Error();
        data = JSON.parse(response.text);
        if (!data || data.status !== "success" || String(data.appId) !== appid) throw new Error();
    } catch (_) {
        return mlhFailure(ctx, "invalid_response", "response", response.status);
    }
    // The live API returns HTTP 200 and an INDEXED placeholder even for missing
    // apps; its raw endpoint also generates placeholder Lua. Only VERIFIED
    // metadata identifies a file that is actually present in the registry.
    if (data.manifestStatus !== "VERIFIED") return mlhFailure(ctx, "not_found", "unavailable", response.status);
    return { available: true };
}

async function download(ctx) {
    var appid = mlhAppId(ctx.params.appid);
    if (!appid) return mlhFailure(ctx, "invalid_input", "appid");
    var metadata = await mlhMetadata(ctx, appid);
    if (metadata.error) return metadata;
    ctx.log(mlhMessage(ctx, "downloading") + " · " + appid);
    var response = await ctx.http.get(MLH_HOME + "/api/files/" + appid + "/lua", {
        responseType: "text", headers: { Accept: "text/plain" },
        timeout: 90, maxBytes: 8 * 1024 * 1024, allowNonSuccess: true
    });
    var failure = mlhHttpFailure(ctx, response);
    if (failure) return failure;
    var text = response.text;
    var declarations = typeof text === "string" ? text.replace(/--\[(=*)\[[\s\S]*?\]\1\]/g, "").replace(/--[^\r\n]*/g, "") : "";
    var declared = /^\s*addappid\s*\(\s*(\d+)\s*[,)]/im.exec(declarations);
    if (!/^text\/plain(?:\s*;|$)/i.test(response.contentType || "") ||
        !declared || declared[1] !== appid || text.indexOf("\u0000") >= 0) {
        return mlhFailure(ctx, "invalid_response", "response", response.status);
    }
    return {
        filename: appid + ".lua", capability: "lua", content: text,
        encoding: "text", contentType: "text/plain; charset=utf-8"
    };
}

async function test(ctx) {
    var appid = mlhAppId(ctx.params.appid == null ? 480 : ctx.params.appid);
    var result = appid ? await mlhMetadata(ctx, appid) : mlhFailure(ctx, "invalid_input", "appid");
    if (!result.error) return { ok: true, message: mlhMessage(ctx, "valid") };
    var failed = { ok: false, message: result.error, errorKind: result.errorKind };
    if (result.statusCode != null) failed.statusCode = result.statusCode;
    return failed;
}
