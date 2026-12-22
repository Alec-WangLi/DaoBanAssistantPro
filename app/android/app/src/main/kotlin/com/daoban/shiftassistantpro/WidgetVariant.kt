package com.daoban.shiftassistantpro

/**
 * 固定卡（2026-12-23 批次 2 起注册三张；4×2 WORK 已下线并入今日卡）。**尺寸与内容都在
 * 编译期定死**（`resizeMode="none"`），运行期不再分档 —— 这是本轮重做的全部要点：
 * 一张卡只为它自己的尺寸排版。
 */
enum class WidgetVariant {
    /** 4×1 本周条：周几 / 日数字 / 班次胶囊，七列。 */
    WEEK_STRIP,

    /** 4×3 今日信息卡：照搬 App 底栏信息卡的完整版 + 工作/工时/发薪/工资块。 */
    TODAY,

    /** 4×5 整月：月份标题 + 周几行 + 6×7 格。 */
    MONTH,

    /**
     * 4×2 工资 / 工时（v0.15.14）：**已下线**（2026-12-23 批次 2 并入今日卡）。
     * 枚举与 `WorkWidgetProvider` / `WidgetRenderer.workCard` 保留以维持编译，
     * 不再注册到 manifest / `ShiftWidgets.PROVIDERS`，待主会话清理。
     */
    WORK,
}
