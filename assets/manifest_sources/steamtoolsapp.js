// @name SteamToolsApp
// @id steamtoolsapp
// @type query
// @provides lua
// @description 从 SteamToolsApp 公开接口获取 Lua，无需 API Key；下载可能受网站访问验证限制。
// @author FlSteamLua
// @version 1.0.0
// @homepage https://steamtoolsapp.com/
// @param appid type=number label="AppID" required=true

var STA_HOME = "https://steamtoolsapp.com";
var STA_MESSAGES = {
    en: {
        appid: "Enter a valid Steam AppID.",
        missing: "SteamToolsApp has no indexed Lua for this AppID.",
        limited: "SteamToolsApp is limiting requests. Try again later.",
        blocked: "SteamToolsApp returned a website access check and is blocking direct downloads. Use another source or download on its website.",
        denied: "SteamToolsApp denied this request. Check access on its website.",
        network: "SteamToolsApp is temporarily unavailable. Try again later.",
        response: "SteamToolsApp returned invalid content or a different AppID.",
        available: "The SteamToolsApp public API is reachable.",
        downloading: "Downloading SteamToolsApp Lua"
    },
    zh: {
        appid: "请输入有效的 Steam AppID。",
        missing: "SteamToolsApp 尚未收录此 AppID 的 Lua。",
        limited: "SteamToolsApp 请求受限，请稍后重试。",
        blocked: "SteamToolsApp 的网站验证阻止了程序直连，请使用其他来源或在网站手动下载。",
        denied: "SteamToolsApp 拒绝了请求，请在网站检查访问权限。",
        network: "SteamToolsApp 暂时不可用，请稍后重试。",
        response: "SteamToolsApp 返回的内容无效或 AppID 不匹配。",
        available: "SteamToolsApp 公开接口可以访问。",
        downloading: "正在下载 SteamToolsApp Lua"
    }
};

function staMessages(ctx) {
    return STA_MESSAGES[ctx.locale === "en" ? "en" : "zh"];
}

function staFault(ctx, kind, message, status) {
    var error = new Error(staMessages(ctx)[message]);
    error.errorKind = kind;
    if (status != null) error.statusCode = status;
    return error;
}

function staFailure(ctx, error) {
    var result = {
        error: error.errorKind ? error.message : staMessages(ctx).network,
        errorKind: error.errorKind || "network"
    };
    if (error.statusCode != null) result.statusCode = error.statusCode;
    return result;
}

function staAppId(ctx) {
    var value = String(ctx.params.appid);
    if (!/^[1-9]\d*$/.test(value) || Number(value) > 4294967295) {
        throw staFault(ctx, "invalid_response", "appid");
    }
    return value;
}

async function staGet(ctx, path, accept, timeout) {
    var response = await ctx.http.get(STA_HOME + path, {
        headers: { Accept: accept }, responseType: "text",
        timeout: timeout, maxBytes: 8 * 1024 * 1024, allowNonSuccess: true
    });
    if (response.status === 429) throw staFault(ctx, "quota", "limited", 429);
    if (response.status === 404) throw staFault(ctx, "not_found", "missing", 404);
    if (response.status === 401 || response.status === 403) {
        var html = /html/i.test(response.contentType || "") || /^\s*</.test(response.text || "");
        throw staFault(ctx, html ? "network" : "permission_denied", html ? "blocked" : "denied", response.status);
    }
    if (!response.ok) throw staFault(ctx, response.status >= 500 ? "network" : "invalid_response", response.status >= 500 ? "network" : "response", response.status);
    return response;
}

async function staMetadata(ctx, appid) {
    var response = await staGet(ctx, "/api/generate?appId=" + appid, "application/json", 30);
    if (!/^application\/(?:[\w.+-]+\+)?json(?:\s*;|$)/i.test(response.contentType || "")) {
        throw staFault(ctx, "invalid_response", "response", response.status);
    }
    var payload;
    try { payload = JSON.parse(response.text); }
    catch (_) { throw staFault(ctx, "invalid_response", "response", response.status); }
    var data = payload && payload.data;
    if (!payload || payload.code !== 0 || !data || typeof data !== "object" ||
        Array.isArray(data) || String(data.appId) !== appid || typeof data.manifestFound !== "boolean") {
        throw staFault(ctx, "invalid_response", "response", response.status);
    }
    // The website also serves generic templates for missing entries. They are
    // not an indexed Lua package and must not be reported as a successful import.
    if (!data.manifestFound) throw staFault(ctx, "not_found", "missing");
}

async function download(ctx) {
    try {
        var appid = staAppId(ctx);
        await staMetadata(ctx, appid);
        ctx.log(staMessages(ctx).downloading + " · " + appid);
        var response = await staGet(ctx, "/api/files/" + appid + "/lua", "text/plain, application/octet-stream", 180);
        var content = response.text;
        if (typeof content !== "string" || !content.trim() || /html|json/i.test(response.contentType || "") || /^\s*[<{\[]/.test(content)) {
            throw staFault(ctx, "invalid_response", "response", response.status);
        }
        var declarations = content.replace(/--\[(=*)\[[\s\S]*?\]\1\]/g, "").replace(/--[^\r\n]*/g, "");
        var first = /^\s*addappid\s*\(\s*([1-9]\d*)\s*[,)]/m.exec(declarations);
        if (!first || first[1] !== appid) throw staFault(ctx, "invalid_response", "response", response.status);
        return { filename: appid + ".lua", content: content, encoding: "text", capability: "lua", contentType: "text/plain; charset=utf-8" };
    } catch (error) { return staFailure(ctx, error); }
}

async function test(ctx) {
    try {
        await staMetadata(ctx, "440");
        return { ok: true, message: staMessages(ctx).available };
    } catch (error) {
        var failure = staFailure(ctx, error);
        var result = { ok: false, message: failure.error, errorKind: failure.errorKind };
        if (failure.statusCode != null) result.statusCode = failure.statusCode;
        return result;
    }
}
