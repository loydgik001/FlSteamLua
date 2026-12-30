// @name 听雨的蛙云清单
// @id liushuile
// @type query
// @provides lua
// @description 在浏览器使用 Steam 登录后自动授权，按 AppID 下载 Lua 清单。
// @author FlSteamLua
// @version 1.1.0
// @homepage https://yun.liushuile.dpdns.org/
// @param appid type=number label="AppID" required=true

var LIUSHUILE_API = "https://yun.liushuile.dpdns.org";
var LIUSHUILE_MESSAGES = {
    en: {
        credentials: "Authorize this source by signing in with Steam in your browser.",
        steamid: "The source returned an invalid SteamID64. Sign in with Steam again.",
        expired: "The authorization is invalid or expired. Sign in with Steam again.",
        callback: "The browser returned an invalid authorization callback.",
        browser: "Sign in with Steam in the browser. Authorization will return to the app automatically.",
        denied: "This account cannot download this Lua. Check the source website for account or region restrictions.",
        unavailable: "This AppID has no Lua available on the source.",
        limited: "The source is limiting requests. Try again later.",
        blocked: "The source returned a website access check. Open the source website and try again later.",
        network: "The source is temporarily unavailable. Try again later.",
        response: "The source returned an invalid response.",
        connected: "The access token is valid.",
        downloading: "Downloading Lua from Tingyu Cloud"
    },
    zh: {
        credentials: "请在源配置中通过浏览器使用 Steam 登录授权。",
        steamid: "来源返回的 SteamID64 无效，请重新使用 Steam 登录。",
        expired: "授权无效或已失效，请重新使用 Steam 登录。",
        callback: "浏览器返回了无效的授权回调。",
        browser: "在浏览器中使用 Steam 登录，授权完成后将自动返回应用。",
        denied: "当前账号无法下载此 Lua，请在来源网站查看账号或地区限制。",
        unavailable: "此来源没有该 AppID 的 Lua。",
        limited: "来源请求受限，请稍后再试。",
        blocked: "来源返回了网站访问验证，请打开来源网站并稍后重试。",
        network: "来源暂时不可用，请稍后再试。",
        response: "来源返回了无效内容。",
        connected: "访问令牌有效。",
        downloading: "正在从听雨的蛙云清单下载 Lua"
    }
};

function liushuileMessages(ctx) {
    return LIUSHUILE_MESSAGES[ctx.locale === "en" ? "en" : "zh"];
}

function liushuileCredentials(ctx) {
    var text = liushuileMessages(ctx);
    var session = ctx.session || {};
    var steamid = typeof session.steamid === "string" ? session.steamid.trim() : "";
    var token = typeof session.token === "string" ? session.token.trim() : "";
    if (!steamid || !token) return { error: text.credentials, errorKind: "missing_key" };
    if (!/^\d{17}$/.test(steamid)) return { error: text.steamid, errorKind: "not_configured" };
    return { query: "steamid=" + encodeURIComponent(steamid) + "&token=" + encodeURIComponent(token) };
}

async function authorization(ctx) {
    var status = { authorized: !liushuileCredentials(ctx).error };
    if (!ctx.input || !ctx.input.refresh) return status;
    status.link = LIUSHUILE_API + "/auth/steam?next=%2F";
    status.description = liushuileMessages(ctx).browser;
    status.browser = {
        port: 8801, origin: LIUSHUILE_API, callbackPath: "/bind",
        probes: { "/ping": { ok: true }, "/health": { ok: true, bind: { bound: false } } }
    };
    return status;
}

async function authorize(ctx) {
    var callback = ctx.input && ctx.input.callback;
    if (!callback || typeof callback !== "object" || Array.isArray(callback) || callback.server !== LIUSHUILE_API) {
        return { authorized: false, error: liushuileMessages(ctx).callback, errorKind: "invalid_response" };
    }
    var session = { steamid: callback.steamid, token: callback.token };
    var credentials = liushuileCredentials({ session: session, locale: ctx.locale });
    if (credentials.error) return Object.assign({ authorized: false }, credentials);
    var result = await liushuileVerify(ctx, credentials);
    if (result.error) return Object.assign({ authorized: false }, result);
    return { authorized: true, session: { steamid: session.steamid.trim(), token: session.token.trim() } };
}

function liushuileJson(response) {
    try { return JSON.parse(response.text); } catch (_) { return null; }
}

function liushuileFailure(ctx, response) {
    var text = liushuileMessages(ctx);
    var kind, message;
    if (response.status === 401) {
        kind = "invalid_key"; message = text.expired;
    } else if (response.status === 403) {
        var body = liushuileJson(response);
        kind = body ? "permission_denied" : "network";
        message = body ? text.denied : text.blocked;
    } else if (response.status === 404) {
        kind = "not_found"; message = text.unavailable;
    } else if (response.status === 429) {
        kind = "quota"; message = text.limited;
    } else if (response.status >= 500) {
        kind = "network"; message = text.network;
    } else if (!response.ok) {
        kind = "invalid_response"; message = text.response;
    } else {
        return null;
    }
    var failure = { error: message, errorKind: kind, statusCode: response.status };
    if (response.status === 401) failure.session = null;
    return failure;
}

async function download(ctx) {
    var credentials = liushuileCredentials(ctx);
    if (credentials.error) return credentials;
    var text = liushuileMessages(ctx);
    ctx.log(text.downloading + " · AppID " + ctx.params.appid);
    // The official desktop client sends these credentials in the query string.
    // Keep the complete URL out of task logs and response errors.
    var response = await ctx.http.get(
        LIUSHUILE_API + "/api/lua/" + encodeURIComponent(ctx.params.appid) + "?" + credentials.query,
        { headers: { Accept: "text/plain" }, responseType: "text", timeout: 120, maxBytes: 4 * 1024 * 1024, allowNonSuccess: true }
    );
    var failure = liushuileFailure(ctx, response);
    if (failure) return failure;
    var content = response.text || "";
    if (/html|json/i.test(response.contentType || "") ||
        /^\s*</.test(content) || !/^\s*addappid\s*\(/m.test(content)) {
        return { error: text.response, errorKind: "invalid_response", statusCode: response.status };
    }
    return { filename: ctx.params.appid + ".lua", content: content, encoding: "text", contentType: "text/plain; charset=utf-8", capability: "lua" };
}

async function liushuileVerify(ctx, credentials) {
    var response = await ctx.http.get(LIUSHUILE_API + "/api/me/rev?" + credentials.query, {
        headers: { Accept: "application/json" }, responseType: "text", timeout: 30, maxBytes: 128 * 1024, allowNonSuccess: true
    });
    var failure = liushuileFailure(ctx, response);
    if (failure) return failure;
    var data = liushuileJson(response);
    var text = liushuileMessages(ctx);
    if (!data || data.ok !== true || !Number.isSafeInteger(data.rev) || data.rev < 0 || !Number.isSafeInteger(data.count) || data.count < 0) {
        return { error: text.response, errorKind: "invalid_response", statusCode: response.status };
    }
    return { ok: true, message: text.connected };
}

async function test(ctx) {
    var credentials = liushuileCredentials(ctx);
    var result = credentials.error ? credentials : await liushuileVerify(ctx, credentials);
    if (!result.error) return result;
    var failure = { ok: false, message: result.error, errorKind: result.errorKind };
    if (result.statusCode != null) failure.statusCode = result.statusCode;
    if (Object.prototype.hasOwnProperty.call(result, "session")) failure.session = result.session;
    return failure;
}
