package com.daoban.shiftassistantpro

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowAlarmManager

/**
 * `WidgetRefreshScheduler`：非精确 `setAndAllowWhileIdle` 排定 / 退化 `set()` / 排失败不崩 /
 * `cancel` 撤掉且不碰响铃闹钟。
 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [33], shadows = [ControllableAlarmShadow::class])
class WidgetRefreshSchedulerJvmTest {

    private val context: Context get() = AlarmJvmSupport.app()
    private val base = AlarmJvmSupport.localMillis(2026, 12, 23, 8, 0)

    @Before
    fun setUp() {
        AlarmJvmSupport.resetStorage(context)
        ShadowAlarmManager.setAutoSchedule(false)
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        context.getSharedPreferences("shift_widget", Context.MODE_PRIVATE).edit().clear().commit()
    }

    @After
    fun tearDown() {
        AlarmJvmSupport.resetStorage(context)
    }

    @Test
    fun schedule_armsNonExactAllowWhileIdleForRefreshReceiver() {
        val at = base + 60_000
        WidgetRefreshScheduler.schedule(context, at)
        val list = AlarmJvmSupport.alarmsFor(context, WidgetRefreshReceiver::class.java)
        assertEquals(1, list.size)
        val a = list.single()
        assertEquals(at, a.triggerAtTime)
        assertEquals(AlarmManager.RTC_WAKEUP, a.type)
        assertTrue(a.allowWhileIdle)
        assertEquals("默认非精确档 windowLength=-1", -1L, a.windowLengthMs)
        val sh = AlarmJvmSupport.pi(a.operation!!)
        assertTrue(sh.isBroadcast)
        assertEquals(40081, sh.requestCode)
        assertEquals(WidgetRefreshScheduler.ACTION_REFRESH, sh.savedIntent.action)
        assertTrue(sh.flags and PendingIntent.FLAG_IMMUTABLE != 0)
        assertTrue(sh.flags and PendingIntent.FLAG_UPDATE_CURRENT != 0)
    }

    @Test
    fun schedule_sameSlotReplacesPreviousTrigger() {
        WidgetRefreshScheduler.schedule(context, base + 1000)
        WidgetRefreshScheduler.schedule(context, base + 9000)
        val list = AlarmJvmSupport.alarmsFor(context, WidgetRefreshReceiver::class.java)
        assertEquals("同一刷新槽只留一条", 1, list.size)
        assertEquals(base + 9000, list.single().triggerAtTime)
    }

    @Test
    fun schedule_fallsBackToSetWhenAllowWhileIdleThrows() {
        ControllableAlarmShadow.throwOnAllowWhileIdle = true
        val at = base + 7777
        WidgetRefreshScheduler.schedule(context, at)
        val a = AlarmJvmSupport.alarmsFor(context, WidgetRefreshReceiver::class.java).single()
        assertEquals(at, a.triggerAtTime)
        assertFalse("退化为不保证唤醒的 set()", a.allowWhileIdle)
        assertEquals(WidgetRefreshScheduler.ACTION_REFRESH, AlarmJvmSupport.pi(a.operation!!).savedIntent.action)
    }

    @Test
    fun schedule_bothPathsFailDoesNotThrowAndLogs() {
        ControllableAlarmShadow.throwOnAllowWhileIdle = true
        ControllableAlarmShadow.throwOnSet = true
        WidgetRefreshScheduler.schedule(context, base + 1234)
        assertTrue(AlarmJvmSupport.alarms(context).isEmpty())
        assertTrue(AlarmLog.read(context).contains("WidgetRefreshScheduler.schedule 彻底失败"))
    }

    @Test
    fun cancel_removesScheduledRefreshAlarm() {
        WidgetRefreshScheduler.schedule(context, base + 5000)
        WidgetRefreshScheduler.cancel(context)
        assertTrue(AlarmJvmSupport.alarmsFor(context, WidgetRefreshReceiver::class.java).isEmpty())
    }

    @Test
    fun cancel_whenNothingScheduledIsSafe() {
        WidgetRefreshScheduler.cancel(context)
        assertTrue(AlarmJvmSupport.alarms(context).isEmpty())
    }

    @Test
    fun cancel_doesNotTouchAlarmSchedulerAlarms() {
        AlarmScheduler.schedule(context, id = 5, millis = base + 1000, label = "班次闹钟", uri = null)
        WidgetRefreshScheduler.schedule(context, base + 2000)
        WidgetRefreshScheduler.cancel(context)
        assertTrue(AlarmJvmSupport.alarmsFor(context, WidgetRefreshReceiver::class.java).isEmpty())
        assertEquals(base + 1000, AlarmJvmSupport.alarmById(context, 5)!!.triggerAtTime)
    }

    @Test
    fun schedule_doesNotCreateOtherAlarmChannels() {
        WidgetRefreshScheduler.schedule(context, base + 1000)
        assertEquals(
            listOf(WidgetRefreshReceiver::class.java.name),
            AlarmJvmSupport.alarms(context).mapNotNull { AlarmJvmSupport.componentName(it.operation) }.distinct(),
        )
    }
}
