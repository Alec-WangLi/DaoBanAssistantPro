package com.daoban.shiftassistantpro

import java.time.LocalDate

/**
 * 小组件渲染读「今天 / 现在」的唯一入口。
 *
 * 生产恒走系统墙钟（[fixed] 为 null，行为与直接 `LocalDate.now()` /
 * `System.currentTimeMillis()` 一致）。JVM 测试通过 [fix] 注入锚点日
 * （`ANCHOR_TODAY` / `ANCHOR_MILLIS`）：Robolectric 的 `SystemClock` 锁不住
 * `java.time.LocalDate.now()`（它在 `java.time` 内部直接读真实墙钟），只锁
 * `SystemClock` 会让测试在锚点日当天假绿、跨日后整片红（2026-12-24 实踩）。
 */
internal object WidgetClock {
    data class Fixed(val today: LocalDate, val millis: Long)

    @Volatile
    private var fixed: Fixed? = null

    /** 测试注入固定时钟；生产不调用。 */
    internal fun fix(today: LocalDate, millis: Long) {
        fixed = Fixed(today, millis)
    }

    /** 测试清理注入；生产不调用。 */
    internal fun clear() {
        fixed = null
    }

    /** 供自证：当前是否处于测试注入状态。 */
    internal fun isFixed(): Boolean = fixed != null

    fun today(): LocalDate = fixed?.today ?: LocalDate.now()

    fun millis(): Long = fixed?.millis ?: System.currentTimeMillis()
}
