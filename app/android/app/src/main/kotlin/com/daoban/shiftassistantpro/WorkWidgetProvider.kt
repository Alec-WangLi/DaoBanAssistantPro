package com.daoban.shiftassistantpro

/**
 * 4×2 工资 / 工时（v0.15.14）。内容全在 [WidgetRenderer.workCard]。
 *
 * **已下线**（2026-12-23 批次 2 并入今日卡）：不再在 manifest 注册、不在
 * `ShiftWidgets.PROVIDERS` 里；本文件保留以维持编译，待主会话清理。
 */
class WorkWidgetProvider : ShiftWidgetBase() {
    override val variant = WidgetVariant.WORK
}
