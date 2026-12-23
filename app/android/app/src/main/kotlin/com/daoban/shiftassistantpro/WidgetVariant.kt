package com.daoban.shiftassistantpro

/**
 * 固定卡（三张：本周 / 今日 / 整月；原 4×2 WORK 已于 2026-12-23 批次 2 下线并入今日卡并
 * 随死代码清理删除）。**尺寸与内容都在编译期定死**（`resizeMode="none"`），运行期不再
 * 分档 —— 这是本轮重做的全部要点：一张卡只为它自己的尺寸排版。
 */
enum class WidgetVariant {
    /** 4×1 本周条：周几 / 日数字 / 班次胶囊，七列。 */
    WEEK_STRIP,

    /** 4×4 今日信息卡：照搬 App 底栏信息卡的完整版 + 工作/工时/发薪/工资块。 */
    TODAY,

    /** 4×5 整月：月份标题 + 周几行 + 6×7 格。 */
    MONTH,
}
