// @id query
// @type query
// @name 在线查询
// @description 按 AppID 查询来源，返回 Lua 或清单内容。
// @author FlSteamLua
// @version 1.0.0
// @provides lua
// @param appid type=number label="AppID" required=true

async function download(ctx) {
    return {
        error: ctx.locale === "en"
            ? "Implement download(ctx) to query this source and return game content."
            : "请实现 download(ctx)，查询此来源并返回游戏内容。",
        errorKind: "not_configured"
    };
}
