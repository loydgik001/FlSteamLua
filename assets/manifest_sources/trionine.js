// @name ManifestHub (Trionine)
// @id trionine
// @type query
// @provides lua,manifest
// @manifest-types files
// @description 使用 Trionine 网站的 Lua 索引与清单文件仓库，无需 API Key。清单按指定版本或公开分支下载。
// @author FlSteamLua
// @version 1.0.1
// @homepage https://manifesthub.trionine.com/
// @param appid type=number label="AppID" required=true

var T9_INDEX = "https://manifesthub.trionine.com/data/lua-map.json";
var T9_LUA = "https://raw.githubusercontent.com/bsinwhg/ManifestHubLua/main/luas/";
var T9_MANIFEST = "https://raw.githubusercontent.com/qwe213312/k25FCdfEOoEJ42S6/main/";
var T9_MESSAGES = {
    zh: {
        input: "请输入有效的 AppID、Depot ID 和清单版本。",
        missing: "Trionine 没有请求的 Lua 或清单文件。",
        missingManifests: "Trionine 暂未收录此游戏所请求版本的清单文件。可将清单来源设为“不指定，由 Steam 或内核获取”，仅导入 Lua。",
        invalid: "Trionine 返回的内容格式无效。",
        blocked: "来源网站要求访问验证，请在网站检查访问状态。",
        quota: "Trionine 来源请求受限，请稍后重试。",
        network: "无法访问 Trionine 来源，请稍后重试。",
        encrypted: "此 Lua 含有加密参数，无法直接用于当前内核。",
        ready: "Trionine Lua 索引可用。",
        lua: "正在下载 Trionine Lua",
        manifest: "正在下载 Trionine 清单",
        skipped: "来源尚未收录清单"
    },
    en: {
        input: "Enter a valid AppID, Depot ID and manifest version.",
        missing: "Trionine does not have the requested Lua or manifest files.",
        missingManifests: "Trionine does not have manifest files for the requested versions of this game. Choose no manifest source to import Lua only and let Steam or the kernel fetch manifests.",
        invalid: "Trionine returned invalid content.",
        blocked: "The source website requires an access check. Check access on its website.",
        quota: "The Trionine source is limiting requests. Try again later.",
        network: "The Trionine source is unavailable. Try again later.",
        encrypted: "This Lua contains encrypted parameters that the current kernel cannot read.",
        ready: "The Trionine Lua index is available.",
        lua: "Downloading Trionine Lua",
        manifest: "Downloading Trionine manifest",
        skipped: "Manifest not yet available from this source"
    }
};

function t9Message(ctx, key) { return T9_MESSAGES[ctx.locale === "en" ? "en" : "zh"][key]; }
function t9Failure(ctx, kind, message, status) {
    var result = { error: t9Message(ctx, message), errorKind: kind };
    if (status != null) result.statusCode = status;
    return result;
}
function t9Id(value) {
    var id = String(value == null ? "" : value);
    return /^[1-9]\d*$/.test(id) && Number(id) <= 4294967295 ? id : null;
}
function t9Gid(value) {
    return typeof value === "string" && /^[1-9]\d*$/.test(value) &&
        (value.length < 20 || value.length === 20 && value <= "18446744073709551615");
}
function t9HttpFailure(ctx, response) {
    if (response.status === 404) return t9Failure(ctx, "not_found", "missing", response.status);
    if (response.status === 429) return t9Failure(ctx, "quota", "quota", response.status);
    if (response.status === 401 || response.status === 403) return t9Failure(ctx, "network", "blocked", response.status);
    if (!response.ok) return t9Failure(ctx, "network", "network", response.status);
    return null;
}
async function t9Json(ctx, url) {
    var response = await ctx.http.get(url, {
        responseType: "text", headers: { Accept: "application/json" },
        maxBytes: 16 * 1024 * 1024, timeout: 45, allowNonSuccess: true
    });
    var failure = t9HttpFailure(ctx, response);
    if (failure) return failure;
    try { return { data: JSON.parse(response.text) }; }
    catch (_) { return t9Failure(ctx, "invalid_response", "invalid", response.status); }
}
async function t9Index(ctx) {
    var result = await t9Json(ctx, T9_INDEX);
    if (result.error) return result;
    var data = result.data;
    if (!data || !Array.isArray(data.f) || !data.a || typeof data.a !== "object" || Array.isArray(data.a)) {
        return t9Failure(ctx, "invalid_response", "invalid");
    }
    return result;
}
async function t9Lua(ctx, appid) {
    var index = await t9Index(ctx);
    if (index.error) return index;
    var slot = index.data.a[appid];
    if (slot == null) return t9Failure(ctx, "not_found", "missing");
    var folder = Number.isInteger(slot) && index.data.f[slot];
    if (typeof folder !== "string" || !/^[a-zA-Z0-9_-]+$/.test(folder)) return t9Failure(ctx, "invalid_response", "invalid");
    ctx.log(t9Message(ctx, "lua") + " · " + appid);
    var response = await ctx.http.get(T9_LUA + folder + "/" + appid + ".lua", {
        responseType: "text", headers: { Accept: "text/plain" },
        maxBytes: 8 * 1024 * 1024, timeout: 90, allowNonSuccess: true
    });
    var failure = t9HttpFailure(ctx, response);
    if (failure) return failure;
    var text = response.text;
    var declarations = typeof text === "string" ? text.replace(/--\[(=*)\[[\s\S]*?\]\1\]/g, "").replace(/--[^\r\n]*/g, "") : "";
    var first = /^\s*addappid\s*\(\s*(\d+)\s*[,)]/im.exec(declarations);
    if (/html|json/i.test(response.contentType || "") || !first || first[1] !== appid || text.indexOf("\u0000") >= 0) {
        return t9Failure(ctx, "invalid_response", "invalid");
    }
    if (/^[ \t]*(?:addappid|addtoken)\s*\([^\r\n]*["']shiki~/im.test(declarations)) return t9Failure(ctx, "invalid_response", "encrypted");
    return { filename: appid + ".lua", content: text, encoding: "text", capability: "lua", contentType: "text/plain; charset=utf-8" };
}
async function t9Targets(ctx, appid) {
    var selected;
    if (ctx.params.depotid != null || ctx.params.gid != null) {
        selected = [{ depotId: ctx.params.depotid, manifestId: ctx.params.gid }];
    } else if (ctx.params.manifestPins && ctx.params.manifestPins.length) {
        selected = ctx.params.manifestPins;
    } else {
        var result = await t9Json(ctx, "https://api.steamcmd.net/v1/info/" + appid);
        if (result.error) return result;
        var app = result.data && result.data.status === "success" && result.data.data && result.data.data[appid];
        if (!app || !app.depots || typeof app.depots !== "object") return t9Failure(ctx, "invalid_response", "invalid");
        selected = [];
        for (var id of Object.keys(app.depots)) {
            var depot = app.depots[id];
            if (!t9Id(id) || !depot || typeof depot !== "object" || depot.depotfromapp != null) continue;
            var manifest = depot.manifests && depot.manifests.public;
            if (manifest) selected.push({ depotId: id, manifestId: manifest.gid });
        }
    }
    if (!Array.isArray(selected)) return t9Failure(ctx, "invalid_input", "input");
    var targets = [], seen = new Set();
    for (var target of selected) {
        if (!target || !t9Id(target.depotId) || !t9Gid(target.manifestId)) return t9Failure(ctx, "invalid_input", "input");
        var name = target.depotId + "_" + target.manifestId;
        if (!seen.has(name)) { seen.add(name); targets.push({ depotId: String(target.depotId), manifestId: target.manifestId }); }
    }
    return { targets: targets };
}
async function download(ctx) {
    var appid = t9Id(ctx.params.appid);
    if (!appid) return t9Failure(ctx, "invalid_input", "input");
    var requested = ctx.params.requestedCapabilities || [];
    var lua = requested.length === 0 || requested.indexOf("lua") >= 0;
    var manifests = requested.length === 0 || requested.indexOf("manifestFiles") >= 0;
    var artifacts = [];
    if (lua) {
        var file = await t9Lua(ctx, appid);
        if (file.error && (file.errorKind !== "not_found" || !manifests)) return file;
        if (!file.error) artifacts.push(file);
    }
    if (manifests) {
        var selected = await t9Targets(ctx, appid);
        if (selected.error) return selected;
        // Keep GitHub content requests serial, including multi-depot downloads.
        for (var target of selected.targets) {
            var name = target.depotId + "_" + target.manifestId + ".manifest";
            ctx.log(t9Message(ctx, "manifest") + " · " + name);
            var response = await ctx.http.get(T9_MANIFEST + name, {
                responseType: "base64", headers: { Accept: "application/octet-stream" },
                timeout: 120, maxBytes: 64 * 1024 * 1024, allowNonSuccess: true
            });
            if (response.status === 404) { ctx.log(t9Message(ctx, "skipped") + " · " + name); continue; }
            var failure = t9HttpFailure(ctx, response);
            if (failure) return failure;
            var prefix;
            try { prefix = atob((response.base64 || "").slice(0, 1024)); }
            catch (_) { return t9Failure(ctx, "invalid_response", "invalid"); }
            if (!prefix || /^\s*[<{\[]/.test(prefix) || /html|json/i.test(response.contentType || "")) return t9Failure(ctx, "invalid_response", "invalid");
            artifacts.push({ filename: name, content: response.base64, encoding: "base64", capability: "manifestFiles", contentType: "application/octet-stream" });
        }
    }
    if (requested.indexOf("manifestFiles") >= 0 && !artifacts.some(function (artifact) { return artifact.capability === "manifestFiles"; })) {
        return t9Failure(ctx, "not_found", "missingManifests");
    }
    if (requested.indexOf("lua") >= 0 && !artifacts.some(function (artifact) { return artifact.capability === "lua"; })) {
        return t9Failure(ctx, "not_found", "missing");
    }
    return artifacts.length ? { artifacts: artifacts } : t9Failure(ctx, "not_found", "missing");
}
async function test(ctx) {
    var result = await t9Index(ctx);
    if (!result.error) return { ok: true, message: t9Message(ctx, "ready") };
    var failure = { ok: false, message: result.error, errorKind: result.errorKind };
    if (result.statusCode != null) failure.statusCode = result.statusCode;
    return failure;
}
