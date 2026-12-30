// @id steam-toolbox
// @type database
// @name SteamToolbox
// @description 从 SteamToolbox 的公开配置解析订阅地址，更新密钥和令牌并生成 Lua。
// @author FlSteamLua
// @version 2.0.1
// @homepage https://gitee.com/biaogeNB/SteamToolbox
// @provides lua

async function resolveSubscriptionUrls(ctx) {
    var configurationKey = "5354422d546f6f6c626f78322e4369706865722e4145533235362e47434d4b21";
    function bytes(encoded) {
        var binary = atob(encoded);
        return Uint8Array.from(binary, function (character) { return character.charCodeAt(0); });
    }
    function hex(value) {
        return Array.from(value, function (byte) { return byte.toString(16).padStart(2, "0"); }).join("");
    }
    function base64(value) {
        var chunks = [];
        for (var index = 0; index < value.length; index += 32768) {
            chunks.push(String.fromCharCode.apply(null, value.subarray(index, index + 32768)));
        }
        return btoa(chunks.join(""));
    }
    async function configuration(value) {
        var text = value.trim();
        if (!text.startsWith("STBENC1:")) return text;
        try {
            var encoded = text.slice(8).replace(/\s/g, "");
            if (!/^[A-Za-z0-9+/]+={0,2}$/.test(encoded) || encoded.length % 4 !== 0) throw new Error();
            var packet = bytes(encoded);
            if (packet.length < 28) throw new Error();
            var decoded = await ctx.crypto.decryptAesGcm({
                keyHex: configurationKey,
                nonceHex: hex(packet.subarray(0, 12)),
                dataBase64: base64(packet.subarray(12)),
                aadBase64: ""
            });
            return new TextDecoder("utf-8", {fatal: true}).decode(bytes(decoded));
        } catch (_) {
            var error = new Error(ctx.locale === "en" ? "SteamToolbox configuration could not be decoded."
                : "SteamToolbox 配置解码失败。");
            error.errorKind = "invalid_response";
            throw error;
        }
    }
    var response = await ctx.http.get("https://gitee.com/biaogeNB/SteamToolbox/raw/master/toolbox2.txt", {
        responseType: "text", timeout: 30, maxBytes: 1048576, allowNonSuccess: true
    });
    if (!response.ok) throw subscriptionFault(ctx, "network", "network", response.status);
    var text = await configuration(response.text);
    var fields = Object.create(null);
    for (var line of text.split(/\r?\n/)) {
        var match = /^\s*(depotkeys|appaccesstokens)\s*[:：]\s*(.*?)\s*$/i.exec(line);
        if (!match) continue;
        var label = match[1].toLowerCase();
        if (Object.prototype.hasOwnProperty.call(fields, label)) {
            throw subscriptionFault(ctx, "invalid_response", "response");
        }
        fields[label] = match[2];
    }
    if (!fields.depotkeys || !fields.appaccesstokens) {
        throw subscriptionFault(ctx, "invalid_response", "response");
    }
    return {depotKeysUrl: fields.depotkeys, tokenKeysUrl: fields.appaccesstokens};
}

var SUBSCRIPTION_MESSAGES = {
    zh: {
        urls: "请填写两份密钥数据的 HTTPS 地址。",
        response: "订阅返回的数据格式无效。",
        duplicate: "订阅包含重复的规范化 ID。",
        empty: "订阅没有返回有效的密钥或令牌，已取消更新。",
        lost: "本次更新会清空一整类已有数据，已取消更新。",
        cache: "订阅缓存格式无效，请重新更新此订阅。",
        appid: "请输入有效的 Steam AppID。",
        missing: "此订阅没有此游戏的密钥或令牌。",
        network: "订阅请求失败，请检查网络或来源配置。",
        execution: "订阅脚本执行失败，请检查脚本或数据规模。",
        ready: "订阅可以使用。",
        depots: "正在下载 Depot 密钥",
        tokens: "正在下载 App 令牌",
        metadata: "正在读取游戏元数据",
        missingDepots: "未找到密钥的 Depot：",
        missingDlcDepots: "所选 DLC 缺少必要 Depot 密钥，已停止生成。"
    },
    en: {
        urls: "Enter HTTPS URLs for both key data files.",
        response: "The subscription returned invalid data.",
        duplicate: "The subscription contains duplicate normalized IDs.",
        empty: "No valid keys or tokens were returned. The update was cancelled.",
        lost: "The update would remove an entire category of saved data. It was cancelled.",
        cache: "The subscription cache is invalid. Update this subscription again.",
        appid: "Enter a valid Steam AppID.",
        missing: "This subscription has no keys or tokens for this game.",
        network: "The subscription request failed. Check the network or source configuration.",
        execution: "The subscription script failed. Check the script or data size.",
        ready: "The subscription is available.",
        depots: "Downloading depot keys",
        tokens: "Downloading app tokens",
        metadata: "Reading game metadata",
        missingDepots: "Depots without keys: ",
        missingDlcDepots: "Selected DLCs are missing required depot keys. Generation was stopped."
    }
};

function subscriptionMessage(ctx, key) {
    return SUBSCRIPTION_MESSAGES[ctx.locale === "en" ? "en" : "zh"][key];
}

function subscriptionFault(ctx, kind, key, statusCode) {
    var error = new Error(subscriptionMessage(ctx, key));
    error.errorKind = kind;
    if (statusCode != null) error.statusCode = statusCode;
    return error;
}

function subscriptionFailure(ctx, error) {
    var execution = error && ["InternalError", "TypeError", "ReferenceError", "SyntaxError"].includes(error.name);
    var result = {
        error: error && error.errorKind ? error.message : subscriptionMessage(ctx, execution ? "execution" : "network"),
        errorKind: error && error.errorKind || (execution ? "script_error" : "network")
    };
    if (error && error.statusCode != null) result.statusCode = error.statusCode;
    return result;
}

function subscriptionObject(value) {
    return value !== null && typeof value === "object" && !Array.isArray(value);
}

function subscriptionId(value, allowZero) {
    var text = typeof value === "string" ? value.trim() : String(value);
    if (!/^\+?\d+$/.test(text)) return null;
    var id = Number(text);
    return Number.isInteger(id) && id >= (allowZero ? 0 : 1) && id <= 4294967295
        ? String(id) : null;
}

function subscriptionToken(value) {
    var text = value.trim().replace(/^\+/, "");
    var number;
    if (/^\d{1,20}$/.test(text)) number = BigInt(text);
    else if (/^(?:[a-fA-F0-9]{16}|[a-fA-F0-9]{64})$/.test(text)) number = BigInt("0x" + text);
    else return null;
    return number <= 18446744073709551615n ? number.toString() : null;
}

function subscriptionJson(ctx, text) {
    try {
        // Preserve integer tokens before JSON.parse can round 64-bit values.
        var preserved = text.replace(
            /"(?:\\[\s\S]|[^"\\])*"|-?(?:0|[1-9]\d*)(?:\.\d+)?(?:[eE][+-]?\d+)?/g,
            function (token) {
                return /^-?(?:0|[1-9]\d*)$/.test(token) ? JSON.stringify(token) : token;
            }
        );
        return JSON.parse(preserved);
    } catch (_) {
        throw subscriptionFault(ctx, "invalid_response", "response");
    }
}

function subscriptionNormalize(ctx, raw, token) {
    if (!subscriptionObject(raw)) throw subscriptionFault(ctx, "invalid_response", "response");
    var values = Object.create(null);
    var ids = new Set();
    var skipped = 0;
    for (var rawId of Object.keys(raw)) {
        var id = subscriptionId(rawId, token);
        if (id === null) {
            skipped++;
            continue;
        }
        if (ids.has(id)) throw subscriptionFault(ctx, "invalid_response", "duplicate");
        ids.add(id);
        var rawValue = raw[rawId];
        if (typeof rawValue !== "string") {
            skipped++;
            continue;
        }
        var value = token ? subscriptionToken(rawValue) : rawValue.trim();
        if (value === null || !token && !/^[a-fA-F0-9]{64}$/.test(value)) {
            skipped++;
            continue;
        }
        values[id] = token ? value : value.toLowerCase();
    }
    if (Object.keys(raw).length > 0 && Object.keys(values).length === 0) {
        throw subscriptionFault(ctx, "invalid_response", "empty");
    }
    return {values: values, skipped: skipped};
}

function subscriptionStoredValues(ctx, raw, token) {
    if (!subscriptionObject(raw)) throw subscriptionFault(ctx, "invalid_response", "cache");
    var normalize = false;
    var aliases = null;
    for (var rawId in raw) {
        if (!Object.prototype.hasOwnProperty.call(raw, rawId)) continue;
        var id = subscriptionId(rawId, token);
        var value = raw[rawId];
        if (id === null || typeof value !== "string" ||
            (token ? !/^\d{1,20}$/.test(value) || BigInt(value) > 18446744073709551615n
                : !/^[a-fA-F0-9]{64}$/.test(value))) {
            throw subscriptionFault(ctx, "invalid_response", "cache");
        }
        if (id !== rawId) {
            if (Object.prototype.hasOwnProperty.call(raw, id) || aliases !== null && aliases.has(id)) {
                throw subscriptionFault(ctx, "invalid_response", "cache");
            }
            if (aliases === null) aliases = new Set();
            aliases.add(id);
            normalize = true;
        }
        if (token ? value.length > 1 && value.charAt(0) === "0" : /[A-F]/.test(value)) normalize = true;
    }
    if (!normalize) return raw;
    var result = {};
    for (var rawId in raw) {
        if (!Object.prototype.hasOwnProperty.call(raw, rawId)) continue;
        var id = subscriptionId(rawId, token);
        var value = raw[rawId];
        if (token && value.length > 1 && value.charAt(0) === "0") value = BigInt(value).toString();
        else if (!token && /[A-F]/.test(value)) value = value.toLowerCase();
        result[id] = value;
    }
    return result;
}

async function subscriptionRead(ctx, collection, ids, token) {
    var values = ids === undefined ? await ctx.storage.all(collection)
        : await ctx.storage.getMany(collection, Array.from(new Set(ids.map(String))));
    return subscriptionStoredValues(ctx, values, token);
}

function subscriptionUrl(ctx, value) {
    var url;
    try { url = new URL(value); }
    catch (_) { throw subscriptionFault(ctx, "invalid_input", "urls"); }
    if (url.protocol !== "https:" || !url.hostname || url.username || url.password || url.hash) {
        throw subscriptionFault(ctx, "invalid_input", "urls");
    }
    return url.href;
}

async function subscriptionFetch(ctx, url) {
    var response = await ctx.http.get(url, {
        responseType: "text", timeout: 60, maxBytes: 32 * 1024 * 1024, allowNonSuccess: true
    });
    if (!response.ok) {
        var kind = response.status === 401 || response.status === 403 ? "invalid_key"
            : response.status === 404 ? "not_found" : response.status === 429 ? "quota" : "network";
        throw subscriptionFault(ctx, kind, "network", response.status);
    }
    return subscriptionJson(ctx, response.text);
}

async function update(ctx) {
    try {
        var urls = await resolveSubscriptionUrls(ctx);
        if (!subscriptionObject(urls)) throw subscriptionFault(ctx, "invalid_response", "response");
        var depotUrl = subscriptionUrl(ctx, urls.depotKeysUrl);
        var tokenUrl = subscriptionUrl(ctx, urls.tokenKeysUrl);
        ctx.log(subscriptionMessage(ctx, "depots"));
        var depots = subscriptionNormalize(ctx, await subscriptionFetch(ctx, depotUrl), false);
        ctx.log(subscriptionMessage(ctx, "tokens"));
        var tokens = subscriptionNormalize(ctx, await subscriptionFetch(ctx, tokenUrl), true);
        var depotCount = Object.keys(depots.values).length;
        var tokenCount = Object.keys(tokens.values).length;
        var previousDepotCount = await ctx.storage.count("depotKeys");
        var previousTokenCount = await ctx.storage.count("appTokens");
        if (previousDepotCount && !depotCount || previousTokenCount && !tokenCount) {
            throw subscriptionFault(ctx, "invalid_response", "lost");
        }
        if (!depotCount || !tokenCount) {
            throw subscriptionFault(ctx, "invalid_response", "empty");
        }
        var depotStatistics = await ctx.storage.replace("depotKeys", depots.values);
        var tokenStatistics = await ctx.storage.replace("appTokens", tokens.values);
        return {
            statistics: {
                depotKeys: {...depotStatistics, skipped: depots.skipped},
                appTokens: {...tokenStatistics, skipped: tokens.skipped}
            }
        };
    } catch (error) {
        return subscriptionFailure(ctx, error);
    }
}

async function query(ctx) {
    try {
        return {
            depotKeys: await subscriptionRead(ctx, "depotKeys", ctx.input.depotIds, false),
            appTokens: await subscriptionRead(ctx, "appTokens", ctx.input.appIds, true)
        };
    } catch (error) {
        return subscriptionFailure(ctx, error);
    }
}

async function download(ctx) {
    try {
        var appIdText = subscriptionId(ctx.params.appid, false);
        if (appIdText === null) throw subscriptionFault(ctx, "invalid_input", "appid");
        var appId = Number(appIdText);
        var mainToken = await ctx.storage.get("appTokens", appIdText);
        var appTokens = {};
        if (mainToken.found) appTokens[appIdText] = mainToken.value;
        appTokens = subscriptionStoredValues(ctx, appTokens, true);
        ctx.log(subscriptionMessage(ctx, "metadata"));
        async function metadata(id) {
            return ctx.steam.getAppInfo(id, {
                accessToken: appTokens[String(id)] || null,
                refresh: ctx.input.refreshMetadata === true
            });
        }
        var main = await metadata(appId);
        var allDlcIds = new Set(main.dlcAppIds);
        var requestedDlcIds = new Set(ctx.input.dlcIds || []);
        var selectedDlcIds = new Set(main.dlcAppIds.filter(function (id) { return requestedDlcIds.has(id); }));
        var dlcTokens = await subscriptionRead(ctx, "appTokens", Array.from(selectedDlcIds), true);
        for (var id of Object.keys(dlcTokens)) appTokens[id] = dlcTokens[id];
        var dlcs = [];
        for (var id of selectedDlcIds) dlcs.push(await metadata(id));
        function linkedDlcId(value) {
            return value.dlcAppId == null
                ? allDlcIds.has(value.depotId) ? value.depotId : null : value.dlcAppId;
        }
        function includesDepot(value) {
            var linked = linkedDlcId(value);
            return linked === null || selectedDlcIds.has(linked);
        }
        var keyIds = new Set([main.appId]);
        function collectDepots(depots) {
            for (var value of depots) {
                if (includesDepot(value)) keyIds.add(value.depotId);
            }
        }
        collectDepots(main.depots);
        for (var dlc of dlcs) {
            keyIds.add(dlc.appId);
            collectDepots(dlc.depots);
        }
        var data = {
            depotKeys: await subscriptionRead(ctx, "depotKeys", Array.from(keyIds), false),
            appTokens: appTokens
        };
        var baseDepotIds = new Set(main.depots.filter(function (value) {
            return value.hasContent && linkedDlcId(value) === null;
        }).map(function (value) { return value.depotId; }));
        var missingDlcIds = new Set();
        var missingDlcDepotIds = new Set();
        function requireDlcDepot(value, dlcId) {
            if (!value.hasContent || baseDepotIds.has(value.depotId) || data.depotKeys[String(value.depotId)]) return;
            missingDlcIds.add(dlcId);
            missingDlcDepotIds.add(value.depotId);
        }
        for (var value of main.depots) {
            var linked = linkedDlcId(value);
            if (selectedDlcIds.has(linked)) requireDlcDepot(value, linked);
        }
        for (var dlc of dlcs) {
            for (var value of dlc.depots) {
                if (includesDepot(value)) requireDlcDepot(value, dlc.appId);
            }
        }
        if (missingDlcIds.size) {
            var failure = subscriptionFault(ctx, "not_found", "missingDlcDepots");
            var ascending = function (a, b) { return a - b; };
            failure.message += " DLC: " + Array.from(missingDlcIds).sort(ascending).join(", ") +
                ". Depot: " + Array.from(missingDlcDepotIds).sort(ascending).join(", ") + ".";
            throw failure;
        }
        var lines = ["-- Generated by FlSteamLua from a local key cache."];
        var written = new Set();
        var writtenTokens = new Set();
        var missing = new Set();
        var matched = 0;
        function app(id, name, requireKey) {
            var key = data.depotKeys[String(id)];
            if (!key && requireKey) {
                missing.add(id);
                return;
            }
            if (written.has(id)) return;
            written.add(id);
            var line = key ? 'addappid(' + id + ', 1, "' + key + '")' : "addappid(" + id + ")";
            if (name) line += " -- " + name.replace(/[\r\n]/g, " ");
            lines.push(line);
            if (key) matched++;
        }
        function token(id) {
            var value = data.appTokens[String(id)];
            if (value !== undefined && !writtenTokens.has(id)) {
                writtenTokens.add(id);
                lines.push('addtoken(' + id + ', "' + value + '")');
                matched++;
            }
        }
        function depot(value) {
            if (!includesDepot(value)) return;
            var alreadyWritten = written.has(value.depotId);
            app(value.depotId, value.name, true);
            if (!alreadyWritten && written.has(value.depotId) && value.manifestGid !== null) {
                lines.push((ctx.input.pinManifests === true ? "" : "--") +
                    'setManifestid(' + value.depotId + ',"' + value.manifestGid + '",0)');
            }
        }
        app(main.appId, main.name, false);
        token(main.appId);
        main.depots.forEach(depot);
        for (var dlc of dlcs) {
            app(dlc.appId, dlc.name, false);
            token(dlc.appId);
            dlc.depots.forEach(depot);
        }
        if (!matched && !selectedDlcIds.size) throw subscriptionFault(ctx, "not_found", "missing");
        var logs = [];
        if (missing.size) logs.push(subscriptionMessage(ctx, "missingDepots") +
            Array.from(missing).sort(function (a, b) { return a - b; }).join(", "));
        return {filename: appIdText + ".lua", encoding: "text", content: lines.join("\n") + "\n", logs: logs};
    } catch (error) {
        return subscriptionFailure(ctx, error);
    }
}

async function test(ctx) {
    var result = await update(ctx);
    if (result.error) return result;
    return {success: true, message: subscriptionMessage(ctx, "ready"), statistics: result.statistics};
}
