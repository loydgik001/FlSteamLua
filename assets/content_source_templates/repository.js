// @id repository
// @type query
// @name 仓库文件
// @description 按 AppID 分支获取仓库里的 Lua、Depot 密钥和清单文件。
// @author FlSteamLua
// @version 1.0.0
// @provides lua,manifest
// @manifest-types ids,files
// @param appid type=number label="AppID" required=true
// @param repository type=text label="GitHub 仓库" description="owner/repo" required=true default="Auiowu/ManifestAutoUpdate"
// @param token type=password label="GitHub Token" description="可选，仅发送给 GitHub API 和原始文件服务。 Optional, sent only to the GitHub API and raw file service."

var REPOSITORY_MESSAGES = {
    zh: {
        repository: "请输入 owner/repo 格式的 GitHub 仓库。",
        token: "GitHub Token 格式无效。",
        appid: "请输入有效的 Steam AppID。",
        response: "仓库返回的数据格式无效。",
        truncated: "仓库文件列表不完整，已停止下载。",
        missing: "仓库没有此游戏所需的内容。",
        denied: "GitHub 拒绝了访问，请检查令牌或仓库权限。",
        quota: "GitHub 请求额度已用完，请稍后重试。",
        network: "无法访问仓库，请检查网络或来源配置。",
        ready: "仓库可以访问。",
        branch: "正在读取游戏分支",
        files: "正在获取仓库文件"
    },
    en: {
        repository: "Enter a GitHub repository in owner/repo format.",
        token: "The GitHub token is invalid.",
        appid: "Enter a valid Steam AppID.",
        response: "The repository returned invalid data.",
        truncated: "The repository file list is incomplete. The download was stopped.",
        missing: "The repository does not contain the requested game content.",
        denied: "GitHub denied access. Check the token or repository permissions.",
        quota: "The GitHub request quota has been reached. Try again later.",
        network: "The repository is unavailable. Check the network or source configuration.",
        ready: "The repository is available.",
        branch: "Reading the game branch",
        files: "Fetching repository files"
    }
};

function repositoryMessage(ctx, key) {
    return REPOSITORY_MESSAGES[ctx.locale === "en" ? "en" : "zh"][key];
}

function repositoryFault(ctx, kind, key, statusCode) {
    var error = new Error(repositoryMessage(ctx, key));
    error.errorKind = kind;
    if (statusCode != null) error.statusCode = statusCode;
    return error;
}

function repositoryFailure(ctx, error) {
    var result = {
        error: error && error.errorKind ? error.message : repositoryMessage(ctx, "network"),
        errorKind: error && error.errorKind || "network"
    };
    if (error && error.statusCode != null) result.statusCode = error.statusCode;
    return result;
}

function repositoryObject(value) {
    return value !== null && typeof value === "object" && !Array.isArray(value);
}

function repositoryConfiguration(ctx) {
    var repository = typeof ctx.params.repository === "string" ? ctx.params.repository.trim() : "";
    if (!/^[A-Za-z0-9-]+\/[A-Za-z0-9_.-]+$/.test(repository) || repository.length > 201 ||
        repository.split("/")[1] === "." || repository.split("/")[1] === "..") {
        throw repositoryFault(ctx, "invalid_input", "repository");
    }
    var token = ctx.params.token == null ? "" : ctx.params.token;
    if (typeof token !== "string" || /[\r\n\u0000]/.test(token)) {
        throw repositoryFault(ctx, "invalid_input", "token");
    }
    return {repository: repository, token: token.trim()};
}

function repositoryId(value) {
    var text = String(value);
    if (!/^[1-9]\d*$/.test(text)) return null;
    var id = Number(text);
    return Number.isInteger(id) && id <= 4294967295 ? id : null;
}

function repositoryGid(value) {
    return typeof value === "string" && /^[1-9]\d{0,19}$/.test(value) &&
        BigInt(value) <= 18446744073709551615n;
}

async function repositoryGet(ctx, configuration, url, responseType, maxBytes) {
    var headers = {Accept: "application/vnd.github+json"};
    if (configuration.token) headers.Authorization = "Bearer " + configuration.token;
    var response = await ctx.http.get(url, {
        headers: headers, responseType: responseType, timeout: 60,
        maxBytes: maxBytes, allowNonSuccess: true
    });
    if (!response.ok) {
        var quota = response.status === 429 || response.status === 403 &&
            response.headers && response.headers["x-ratelimit-remaining"] === "0";
        var kind = quota ? "quota" : response.status === 401 || response.status === 403 ? "invalid_key"
            : response.status === 404 ? "not_found" : "network";
        var key = quota ? "quota" : kind === "invalid_key" ? "denied" : kind === "not_found" ? "missing" : "network";
        throw repositoryFault(ctx, kind, key, response.status);
    }
    return response;
}

async function repositoryJson(ctx, configuration, path) {
    var response = await repositoryGet(ctx, configuration,
        "https://api.github.com/repos/" + configuration.repository + path, "text", 8 * 1024 * 1024);
    try { return JSON.parse(response.text); }
    catch (_) { throw repositoryFault(ctx, "invalid_response", "response"); }
}

function repositoryPath(ctx, path) {
    if (!path || /[\\\u0000-\u001f]/.test(path) || path.split("/").some(function (part) {
        return !part || part === "." || part === "..";
    })) throw repositoryFault(ctx, "invalid_response", "response");
    var name = path.split("/").pop();
    if (/[<>:"|?*]/.test(name)) throw repositoryFault(ctx, "invalid_response", "response");
    return {path: path, name: name};
}

function repositoryManifest(ctx, file) {
    var match = /^([1-9]\d*)[_-]([1-9]\d*)\.manifest$/i.exec(file.name);
    if (!match) return null;
    var depotId = repositoryId(match[1]);
    if (depotId === null || !repositoryGid(match[2])) {
        throw repositoryFault(ctx, "invalid_response", "response");
    }
    return {depotId: depotId, manifestId: match[2]};
}

async function repositoryFiles(ctx, configuration, appId) {
    ctx.log(repositoryMessage(ctx, "branch"));
    var branch = await repositoryJson(ctx, configuration, "/branches/" + appId);
    if (!repositoryObject(branch) || !repositoryObject(branch.commit) || typeof branch.commit.sha !== "string" ||
        !/^[a-fA-F0-9]{40}$/.test(branch.commit.sha) || !repositoryObject(branch.commit.commit) ||
        !repositoryObject(branch.commit.commit.tree) || typeof branch.commit.commit.tree.sha !== "string" ||
        !/^[a-fA-F0-9]{40}$/.test(branch.commit.commit.tree.sha)) {
        throw repositoryFault(ctx, "invalid_response", "response");
    }
    var tree = await repositoryJson(ctx, configuration,
        "/git/trees/" + branch.commit.commit.tree.sha + "?recursive=1");
    if (!repositoryObject(tree) || !Array.isArray(tree.tree) ||
        tree.truncated != null && typeof tree.truncated !== "boolean") {
        throw repositoryFault(ctx, "invalid_response", "response");
    }
    if (tree.truncated === true) throw repositoryFault(ctx, "invalid_response", "truncated");
    var files = [];
    for (var item of tree.tree) {
        if (!repositoryObject(item)) throw repositoryFault(ctx, "invalid_response", "response");
        if (item.type !== "blob") continue;
        if (typeof item.path !== "string") throw repositoryFault(ctx, "invalid_response", "response");
        var lower = item.path.toLowerCase();
        if (!lower.endsWith(".lua") && !lower.endsWith(".manifest") && lower.split("/").pop() !== "key.vdf") continue;
        files.push(repositoryPath(ctx, item.path));
    }
    files.sort(function (a, b) { return a.path < b.path ? -1 : a.path > b.path ? 1 : 0; });
    return {sha: branch.commit.sha, files: files};
}

async function repositoryRaw(ctx, configuration, sha, file, binary) {
    return repositoryGet(ctx, configuration, "https://raw.githubusercontent.com/" +
        configuration.repository + "/" + sha + "/" + file.path.split("/").map(encodeURIComponent).join("/"),
        binary ? "base64" : "text", binary ? 128 * 1024 * 1024 : 8 * 1024 * 1024);
}

function repositoryVdf(ctx, text) {
    var tokens = [];
    var index = 0;
    function invalid() { throw repositoryFault(ctx, "invalid_response", "response"); }
    while (index < text.length) {
        var character = text[index];
        if (/\s|\uFEFF/.test(character)) { index++; continue; }
        if (text.slice(index, index + 2) === "//") {
            while (index < text.length && text[index] !== "\n") index++;
            continue;
        }
        if (character === "{" || character === "}") {
            tokens.push({kind: character});
            index++;
            continue;
        }
        var value = "";
        if (character === '"') {
            index++;
            var closed = false;
            while (index < text.length) {
                character = text[index++];
                if (character === '"') { closed = true; break; }
                if (character === "\\") {
                    if (index >= text.length) invalid();
                    character = text[index++];
                    character = character === "n" ? "\n" : character === "r" ? "\r" : character === "t" ? "\t" : character;
                }
                value += character;
            }
            if (!closed) invalid();
        } else {
            while (index < text.length && !/[\s{}"]/.test(text[index])) value += text[index++];
            if (!value) invalid();
        }
        tokens.push({kind: "value", value: value});
    }
    var position = 0;
    function object(nested, depth) {
        if (depth > 64) invalid();
        var result = Object.create(null);
        while (position < tokens.length) {
            var key = tokens[position++];
            if (key.kind === "}" && nested) return result;
            if (key.kind !== "value" || position >= tokens.length) invalid();
            var next = tokens[position++];
            var value = next.kind === "{" ? object(true, depth + 1) : next.kind === "value" ? next.value : invalid();
            var name = key.value.toLowerCase();
            if (Object.prototype.hasOwnProperty.call(result, name)) invalid();
            result[name] = value;
        }
        if (nested) invalid();
        return result;
    }
    return object(false, 0);
}

function repositoryLua(ctx, appId, text, pins) {
    var data = repositoryVdf(ctx, text);
    if (!repositoryObject(data.depots)) throw repositoryFault(ctx, "invalid_response", "response");
    var lines = ["-- Generated by FlSteamLua from a repository.", "addappid(" + appId + ")"];
    for (var id of Object.keys(data.depots)) {
        var depotId = repositoryId(id);
        var value = data.depots[id];
        if (depotId === null || !repositoryObject(value) || typeof value.decryptionkey !== "string" ||
            !/^[a-fA-F0-9]{64}$/.test(value.decryptionkey)) {
            throw repositoryFault(ctx, "invalid_response", "response");
        }
        lines.push('addappid(' + depotId + ', 1, "' + value.decryptionkey.toLowerCase() + '")');
    }
    for (var pin of pins) lines.push((ctx.input.pinManifests === true ? "" : "--") +
        'setManifestid(' + pin.depotId + ',"' + pin.manifestId + '",0)');
    return lines.join("\n") + "\n";
}

async function download(ctx) {
    try {
        var configuration = repositoryConfiguration(ctx);
        var appId = repositoryId(ctx.params.appid);
        if (appId === null) throw repositoryFault(ctx, "invalid_input", "appid");
        var requested = ctx.params.requestedCapabilities || ["lua", "manifestIds", "manifestFiles"];
        var wantLua = requested.includes("lua");
        var wantIds = requested.includes("manifestIds");
        var wantFiles = requested.includes("manifestFiles");
        if (!wantLua && !wantIds && !wantFiles) throw repositoryFault(ctx, "not_found", "missing");
        var branch = await repositoryFiles(ctx, configuration, appId);
        var lua = null;
        var key = null;
        if (wantLua) {
            var luaFiles = branch.files.filter(function (file) { return file.name.toLowerCase().endsWith(".lua"); });
            lua = luaFiles.find(function (file) { return file.name.toLowerCase() === appId + ".lua"; });
            if (!lua && luaFiles.length === 1) lua = luaFiles[0];
            if (!lua) {
                key = branch.files.find(function (file) { return file.name.toLowerCase() === "key.vdf"; });
                if (!key) throw repositoryFault(ctx, "not_found", "missing");
            }
        }
        var needPins = wantIds || wantLua && !lua;
        var manifests = [];
        var pins = new Map();
        if (wantFiles || needPins) {
            for (var file of branch.files) {
                if (!file.name.toLowerCase().endsWith(".manifest")) continue;
                var pin = needPins || ctx.params.depotid != null ? repositoryManifest(ctx, file) : null;
                if (ctx.params.depotid != null && (!pin || pin.depotId !== ctx.params.depotid || pin.manifestId !== ctx.params.gid)) continue;
                manifests.push(file);
                if (!needPins || !pin) continue;
                if (pins.has(pin.depotId) && pins.get(pin.depotId).manifestId !== pin.manifestId) {
                    throw repositoryFault(ctx, "invalid_response", "response");
                }
                pins.set(pin.depotId, pin);
            }
        }
        var artifacts = [];
        ctx.log(repositoryMessage(ctx, "files"));
        if (wantLua) {
            var content;
            if (lua) content = (await repositoryRaw(ctx, configuration, branch.sha, lua, false)).text;
            else {
                content = repositoryLua(ctx, appId,
                    (await repositoryRaw(ctx, configuration, branch.sha, key, false)).text, Array.from(pins.values()));
            }
            artifacts.push({filename: appId + ".lua", capability: "lua", encoding: "text", content: content});
        }
        if (wantFiles) {
            var names = new Set();
            for (var manifest of manifests) {
                var normalized = manifest.name.toLowerCase();
                if (names.has(normalized)) throw repositoryFault(ctx, "invalid_response", "response");
                names.add(normalized);
                var response = await repositoryRaw(ctx, configuration, branch.sha, manifest, true);
                artifacts.push({filename: manifest.name, capability: "manifestFiles", encoding: "base64", content: response.base64});
            }
        }
        var manifestPins = wantIds ? Array.from(pins.values()) : [];
        if (!artifacts.length && !manifestPins.length) throw repositoryFault(ctx, "not_found", "missing");
        return {artifacts: artifacts, manifestPins: manifestPins, logs: []};
    } catch (error) {
        return repositoryFailure(ctx, error);
    }
}

async function test(ctx) {
    try {
        var data = await repositoryJson(ctx, repositoryConfiguration(ctx), "");
        if (!repositoryObject(data) || typeof data.full_name !== "string") {
            throw repositoryFault(ctx, "invalid_response", "response");
        }
        return {success: true, message: repositoryMessage(ctx, "ready")};
    } catch (error) {
        return repositoryFailure(ctx, error);
    }
}
