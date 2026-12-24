package com.daoban.shiftassistantpro

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowAlarmManager

/**
 * `AlarmWatchdog`：`nextTarget` = min(now+6h, 最早闹钟-1h) 且不早于 now+10min；
 * `ensureScheduled` 只往前挪不后推；`forceScheduled` 无条件重排；排定失败不记账。
 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [33], shadows = [ControllableAlarmShadow::class])
class AlarmWatchdogJvmTest {

    private val context: Context get() = AlarmJvmSupport.app()
    private val base = AlarmJvmSupport.localMillis(2026, 12, 23, 8, 0)
    private val sixHours = 6L * 60 * 60 * 1000
    private val lead = 60L * 60 * 1000
    private val minGap = 10L * 60 * 1000

    @Before
    fun setUp() {
        AlarmJvmSupport.resetStorage(context)
        ShadowAlarmManager.setAutoSchedule(false)
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
    }

    @After
    fun tearDown() {
        AlarmJvmSupport.resetStorage(context)
    }

    private fun prefs() = context.getSharedPreferences("alarm_watchdog", Context.MODE_PRIVATE)

    private fun watchdogPendingIntent(): PendingIntent = PendingIntent.getBroadcast(
        context, 40091,
        Intent(context, AlarmWatchdogReceiver::class.java).setAction(AlarmWatchdog.ACTION),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun putAlarm(id: Int, millis: Long) =
        AlarmStore.put(context, AlarmStore.Entry(id, millis, "闹钟", null, 0, 0, 0, 0, null))

    // ── nextTarget（纯函数，显式 now） ────────────────────────────────────

    @Test
    fun nextTarget_withNoAlarmsIsNowPlusSixHours() {
        assertEquals(base + sixHours, AlarmWatchdog.nextTarget(context, base))
    }

    @Test
    fun nextTarget_usesEarliestFutureAlarmMinusLead() {
        putAlarm(1, base + 2 * 60 * 60 * 1000)
        assertEquals(base + 2 * 60 * 60 * 1000 - lead, AlarmWatchdog.nextTarget(context, base))
    }

    @Test
    fun nextTarget_ignoresPastAlarms() {
        putAlarm(1, base - 1000)
        assertEquals(base + sixHours, AlarmWatchdog.nextTarget(context, base))
    }

    @Test
    fun nextTarget_ignoresQuietReminders() {
        AlarmStore.putQuiet(context, AlarmStore.Quiet(20001, base + 2 * 60 * 60 * 1000, "提醒", "b"))
        assertEquals(base + sixHours, AlarmWatchdog.nextTarget(context, base))
    }

    @Test
    fun nextTarget_neverSchedulesEarlierThanMinGap() {
        // 恰好 now+70min：lead = now+10min，允许
        putAlarm(1, base + lead + minGap)
        assertEquals(base + minGap, AlarmWatchdog.nextTarget(context, base))
        // 再早 1ms：lead 会落到 now+10min 以内 → 防自激退回 now+6h
        AlarmStore.clear(context)
        putAlarm(2, base + lead + minGap - 1)
        assertEquals(base + sixHours, AlarmWatchdog.nextTarget(context, base))
        // 闹钟就在 30 分钟后：照样退回 now+6h
        AlarmStore.clear(context)
        putAlarm(3, base + 30 * 60 * 1000)
        assertEquals(base + sixHours, AlarmWatchdog.nextTarget(context, base))
    }

    @Test
    fun nextTarget_picksEarliestAmongMultipleFutureAlarms() {
        putAlarm(1, base + 5 * 60 * 60 * 1000)
        putAlarm(2, base + 2 * 60 * 60 * 1000)
        putAlarm(3, base - 1000)
        assertEquals(base + 2 * 60 * 60 * 1000 - lead, AlarmWatchdog.nextTarget(context, base))
    }

    // ── schedule / ensureScheduled / forceScheduled ──────────────────────

    @Test
    fun schedule_setsAllowWhileIdleWithDedicatedActionAndRecordsAt() {
        val at = base + 123_456
        AlarmWatchdog.schedule(context, at)
        val a = AlarmJvmSupport.alarmById(context, 40091)
        assertNotNull(a)
        assertEquals(at, a!!.triggerAtTime)
        assertEquals(AlarmManager.RTC_WAKEUP, a.type)
        assertTrue(a.allowWhileIdle)
        assertEquals(AlarmWatchdogReceiver::class.java.name, AlarmJvmSupport.componentName(a.operation))
        val sh = AlarmJvmSupport.pi(a.operation!!)
        assertEquals(AlarmWatchdog.ACTION, sh.savedIntent.action)
        assertEquals(40091, sh.requestCode)
        assertTrue(sh.flags and PendingIntent.FLAG_IMMUTABLE != 0)
        assertTrue(sh.flags and PendingIntent.FLAG_UPDATE_CURRENT != 0)
        assertEquals(at, prefs().getLong("next_at", 0L))
    }

    @Test
    fun schedule_fallsBackToSetWhenAllowWhileIdleThrows() {
        ControllableAlarmShadow.throwOnAllowWhileIdle = true
        val at = base + 7777
        AlarmWatchdog.schedule(context, at)
        val a = AlarmJvmSupport.alarmById(context, 40091)
        assertNotNull("降级 set() 仍要排上", a)
        assertEquals(at, a!!.triggerAtTime)
        org.junit.Assert.assertFalse("set() 不带 allowWhileIdle", a.allowWhileIdle)
        assertEquals("降级成功也要记账", at, prefs().getLong("next_at", 0L))
    }

    @Test
    fun schedule_bothPathsFailDoesNotRecordPrefs() {
        ControllableAlarmShadow.throwOnAllowWhileIdle = true
        ControllableAlarmShadow.throwOnSet = true
        AlarmWatchdog.schedule(context, base + 1234)
        assertEquals(null, AlarmJvmSupport.alarmById(context, 40091))
        assertEquals("排失败不记账，下次 ensureScheduled 还会重试", 0L, prefs().getLong("next_at", 0L))
    }

    @Test
    fun schedule_samePendingIntentReplacesPreviousRecord() {
        AlarmWatchdog.schedule(context, base + 1000)
        AlarmWatchdog.schedule(context, base + 2000)
        val list = AlarmJvmSupport.alarmsFor(context, AlarmWatchdogReceiver::class.java)
        assertEquals(1, list.size)
        assertEquals(base + 2000, list.single().triggerAtTime)
        assertEquals(base + 2000, prefs().getLong("next_at", 0L))
    }

    @Test
    fun ensureScheduled_firstCallSchedulesAndRecordsPending() {
        AlarmWatchdog.ensureScheduled(context)
        val list = AlarmJvmSupport.alarmsFor(context, AlarmWatchdogReceiver::class.java)
        assertEquals(1, list.size)
        assertTrue(list.single().allowWhileIdle)
        val at = prefs().getLong("next_at", 0L)
        assertTrue("必须记账且 non-zero", at > 0L)
        assertEquals(at, list.single().triggerAtTime)
    }

    @Test
    fun ensureScheduled_doesNotPushBackEarlierPending() {
        AlarmWatchdog.ensureScheduled(context)
        val first = prefs().getLong("next_at", 0L)
        assertTrue(first > 0L)
        // 模拟系统侧记录丢失：撤掉 AlarmManager 里的那条，但保留「已排到 first」的记账。
        // 若 ensureScheduled 误判为「可以保持」，第二次调用必须不重排（区间里 pending <= target）。
        AlarmJvmSupport.alarmManager(context).cancel(watchdogPendingIntent())
        assertTrue(AlarmJvmSupport.alarmsFor(context, AlarmWatchdogReceiver::class.java).isEmpty())

        AlarmWatchdog.ensureScheduled(context)

        assertTrue(
            "已有更早的 pending（<= target）时不得重排",
            AlarmJvmSupport.alarmsFor(context, AlarmWatchdogReceiver::class.java).isEmpty(),
        )
        assertEquals(first, prefs().getLong("next_at", 0L))
    }

    @Test
    fun ensureScheduled_reschedulesWhenPendingIsStalePast() {
        prefs().edit().putLong("next_at", 1L).commit()
        AlarmWatchdog.ensureScheduled(context)
        val list = AlarmJvmSupport.alarmsFor(context, AlarmWatchdogReceiver::class.java)
        assertEquals(1, list.size)
        val at = prefs().getLong("next_at", 0L)
        assertTrue("过期 pending 要重排成未来时刻", at > 1L)
        assertEquals(at, list.single().triggerAtTime)
    }

    @Test
    fun ensureScheduled_movesEarlierWhenStoredPendingIsLaterThanTarget() {
        prefs().edit().putLong("next_at", Long.MAX_VALUE / 2).commit()
        AlarmWatchdog.ensureScheduled(context)
        val list = AlarmJvmSupport.alarmsFor(context, AlarmWatchdogReceiver::class.java)
        assertEquals(1, list.size)
        val at = prefs().getLong("next_at", 0L)
        assertTrue("要把过晚的 pending 往前挪", at in 1 until Long.MAX_VALUE / 2)
        assertEquals(at, list.single().triggerAtTime)
    }

    @Test
    fun forceScheduled_reschedulesEvenWhenPendingAlreadyCoversTarget() {
        AlarmWatchdog.ensureScheduled(context)
        val first = prefs().getLong("next_at", 0L)
        AlarmJvmSupport.alarmManager(context).cancel(watchdogPendingIntent())

        AlarmWatchdog.forceScheduled(context)

        val list = AlarmJvmSupport.alarmsFor(context, AlarmWatchdogReceiver::class.java)
        assertEquals("force 无条件重排（重启后记账不可信）", 1, list.size)
        val second = prefs().getLong("next_at", 0L)
        assertTrue(second >= first)
        assertEquals(second, list.single().triggerAtTime)
    }

    @Test
    fun ensureScheduled_retriesAfterFailedSchedule() {
        ControllableAlarmShadow.throwOnAllowWhileIdle = true
        ControllableAlarmShadow.throwOnSet = true
        AlarmWatchdog.ensureScheduled(context)
        assertEquals(0L, prefs().getLong("next_at", 0L))

        ControllableAlarmShadow.clearHooks()
        AlarmWatchdog.ensureScheduled(context)
        val list = AlarmJvmSupport.alarmsFor(context, AlarmWatchdogReceiver::class.java)
        assertEquals("上次失败没记账，这次必须重试并排上", 1, list.size)
        assertEquals(prefs().getLong("next_at", 0L), list.single().triggerAtTime)
    }
}
