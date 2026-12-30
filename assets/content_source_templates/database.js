// @id database
// @type database
// @name 订阅数据库
// @description 更新本地数据库，再按 AppID 提供游戏内容。
// @author FlSteamLua
// @version 1.0.0
// @provides lua

async function update(ctx) {
    return {
        error: ctx.locale === "en"
            ? "Implement update(ctx) to store this source's data."
            : "请实现 update(ctx)，写入此来源的数据。",
        errorKind: "not_configured"
    };
}

async function query(ctx) {
    return {};
}

async function download(ctx) {
    return {
        error: ctx.locale === "en"
            ? "Implement download(ctx) to read this source's data and generate game content."
            : "请实现 download(ctx)，读取此来源的数据并生成游戏内容。",
        errorKind: "not_configured"
    };
}
