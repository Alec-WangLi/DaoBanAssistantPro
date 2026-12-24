package com.daoban.shiftassistantpro

import android.app.AlarmManager
import android.app.Application
import android.content.Context
import android.content.Intent
import androidx.test.core.app.ApplicationProvider
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowAlarmManager

/**
 * `AlarmReceiver.onReceive` / `handle(context, intent, now)`：
 * 前台服务启动、直接拉起全屏界面的 Intent 形态、以及按 repeatType 续排/删清单。
 * 用 [AlarmReceiver.handle] 注入固定 `now`，不依赖墙钟。
 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [33], shadows = [ControllableAlarmShadow::class])
class AlarmReceiverJvmTest {

    private val context: Context get() = AlarmJvmSupport.app()
    private val shadowApp get() = shadowOf(ApplicationProvider.getApplicationContext<Application>())
    private val base = AlarmJvmSupport.localMillis(2026, 12, 23, 8, 0)

    @Before
    fun setUp() {
        AlarmJvmSupport.resetStorage(context)
        ShadowAlarmManager.setAutoSchedule(false)
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        shadowApp.clearStartedServices()
        shadowApp.clearNextStartedActivities()
    }

    @After
    fun tearDown() {
        AlarmJvmSupport.resetStorage(context)
    }

    private fun intent(
        id: Int? = 10,
        label: String? = "早班",
        detail: String? = "07:00",
        uri: String? = null,
        repeatType: Int? = null,
        hour: Int? = null,
        minute: Int? = null,
        weekdays: Int? = null,
        repeatTimes: LongArray? = null,
    ): Intent = Intent(context, AlarmReceiver::class.java).apply {
        id?.let { putExtra("id", it) }
        label?.let { putExtra("label", it) }
        detail?.let { putExtra("detail", it) }
        uri?.let { putExtra("uri", it) }
        repeatType?.let { putExtra("repeatType", it) }
        hour?.let { putExtra("hour", it) }
        minute?.let { putExtra("minute", it) }
        weekdays?.let { putExtra("weekdays", it) }
        repeatTimes?.let { putExtra("repeatTimes", it) }
    }

    private fun storeEntry(id: Int = 10, millis: Long = base - 1000) =
        AlarmStore.put(context, AlarmStore.Entry(id, millis, "旧", null, 0, 0, 0, 0, null))

    @Test
    fun handle_startsForegroundServiceForAlarmRingServiceWithExtras() {
        AlarmReceiver().handle(
            context,
            intent(id = 10, label = "早班", detail = "备注行", uri = "content://r/1"),
            base,
        )
        val svc = shadowApp.nextStartedService
        assertNotNull("必须启动前台响铃服务", svc)
        assertEquals(AlarmRingService::class.java.name, svc.component?.className)
        assertEquals(10, svc.getIntExtra("id", -1))
        assertEquals("早班", svc.getStringExtra("label"))
        assertEquals("备注行", svc.getStringExtra("detail"))
        assertEquals("content://r/1", svc.getStringExtra("uri"))
    }

    @Test
    fun handle_launchesMainActivityDirectlyWithFlagsAndExtras() {
        AlarmReceiver().handle(context, intent(label = "午班", detail = "周四 · 12:00"), base)
        val act = shadowApp.nextStartedActivity
        assertNotNull("前台时应直接拉起全屏响铃界面", act)
        assertEquals(MainActivity::class.java.name, act.component?.className)
        val flags = act.flags
        assertTrue(flags and Intent.FLAG_ACTIVITY_NEW_TASK != 0)
        assertTrue(flags and Intent.FLAG_ACTIVITY_CLEAR_TOP != 0)
        assertTrue(flags and Intent.FLAG_ACTIVITY_SINGLE_TOP != 0)
        assertEquals("午班", act.getStringExtra("alarm_label"))
        assertEquals("周四 · 12:00", act.getStringExtra("alarm_detail"))
    }

    @Test
    fun handle_defaultsWhenExtrasMissing() {
        AlarmReceiver().handle(context, Intent(context, AlarmReceiver::class.java), base)
        val svc = shadowApp.nextStartedService
        assertEquals(0, svc.getIntExtra("id", -1))
        assertEquals("闹钟", svc.getStringExtra("label"))
        assertNull(svc.getStringExtra("detail"))
        assertNull(svc.getStringExtra("uri"))
        val act = shadowApp.nextStartedActivity
        assertEquals("闹钟", act.getStringExtra("alarm_label"))
        assertNull(act.getStringExtra("alarm_detail"))
    }

    @Test
    fun handle_writesForegroundDiagnosticLines() {
        AlarmReceiver().handle(context, intent(id = 10, label = "早班"), base)
        val log = AlarmLog.read(context)
        assertTrue(log.contains("AlarmReceiver.onReceive: id=10 label=早班 repeatType=0"))
        // info 级只进 Logcat；落盘的是入口与收尾的 diagnostic
        assertTrue(log.contains("AlarmReceiver: 处理完毕，下一跳"))
    }

    @Test
    fun handle_oneTimeRemovesStoreEntryAndDoesNotRearm() {
        storeEntry(10)
        AlarmReceiver().handle(context, intent(id = 10, repeatType = 0), base)
        assertTrue("一次性响过就删清单", AlarmStore.all(context).isEmpty())
        assertTrue("不应再排下一次", AlarmJvmSupport.alarmsFor(context, AlarmReceiver::class.java).isEmpty())
    }

    @Test
    fun handle_dailyReschedulesNextDailyWithSameIdAndFields() {
        storeEntry(10)
        AlarmReceiver().handle(
            context,
            intent(
                id = 10, label = "早班", detail = "每天 06:30", uri = "content://r",
                repeatType = 1, hour = 6, minute = 30,
            ),
            base,
        )
        val a = AlarmJvmSupport.alarmById(context, 10)
        assertNotNull(a)
        val expected = AlarmJvmSupport.localMillis(2026, 12, 24, 6, 30)
        assertEquals(expected, a!!.triggerAtTime)
        assertEquals(AlarmReceiver::class.java.name, AlarmJvmSupport.componentName(a.operation))
        val i = AlarmJvmSupport.pi(a.operation!!).savedIntent
        assertEquals("早班", i.getStringExtra("label"))
        assertEquals("content://r", i.getStringExtra("uri"))
        assertEquals(1, i.getIntExtra("repeatType", -1))
        assertEquals(6, i.getIntExtra("hour", -1))
        assertEquals(30, i.getIntExtra("minute", -1))
        assertEquals("每天 06:30", i.getStringExtra("detail"))
        val e = AlarmStore.all(context).single()
        assertEquals(expected, e.millis)
        assertEquals("早班", e.label)
    }

    @Test
    fun handle_weeklyReschedulesNextWeekly() {
        val fri = AlarmJvmSupport.weekdayBit(5)
        storeEntry(10)
        AlarmReceiver().handle(
            context,
            intent(id = 10, repeatType = 2, hour = 9, minute = 15, weekdays = fri),
            base,
        )
        val expected = AlarmJvmSupport.localMillis(2026, 12, 25, 9, 15)
        assertEquals(expected, AlarmJvmSupport.alarmById(context, 10)!!.triggerAtTime)
        val e = AlarmStore.all(context).single()
        assertEquals(expected, e.millis)
        assertEquals(fri, e.weekdays)
    }

    @Test
    fun handle_weeklyWithZeroMaskDoesNotRearmOrRemove() {
        storeEntry(10)
        AlarmReceiver().handle(context, intent(id = 10, repeatType = 2, weekdays = 0), base)
        assertTrue(AlarmJvmSupport.alarmsFor(context, AlarmReceiver::class.java).isEmpty())
        assertEquals(listOf(10), AlarmStore.all(context).map { it.id })
    }

    @Test
    fun handle_repeatType3ReschedulesWithRemainingQueue() {
        storeEntry(10)
        val queue = longArrayOf(base - 1000, base + 2000, base + 4000)
        AlarmReceiver().handle(
            context,
            intent(id = 10, label = "报告", detail = "重复待办", repeatType = 3, repeatTimes = queue),
            base,
        )
        val a = AlarmJvmSupport.alarmById(context, 10)!!
        assertEquals(base + 2000, a.triggerAtTime)
        val i = AlarmJvmSupport.pi(a.operation!!).savedIntent
        org.junit.Assert.assertArrayEquals(longArrayOf(base + 4000), i.getLongArrayExtra("repeatTimes"))
        assertEquals("报告", i.getStringExtra("label"))
        assertEquals(3, i.getIntExtra("repeatType", -1))
        val e = AlarmStore.all(context).single()
        assertEquals(base + 2000, e.millis)
        assertEquals(listOf(base + 4000), e.repeatTimes)
    }

    @Test
    fun handle_repeatType3ExhaustedQueueRemovesStoreEntry() {
        storeEntry(10)
        AlarmReceiver().handle(
            context,
            intent(id = 10, repeatType = 3, repeatTimes = longArrayOf(base - 1000, base)),
            base,
        )
        assertTrue(AlarmStore.all(context).isEmpty())
        assertTrue(AlarmJvmSupport.alarmsFor(context, AlarmReceiver::class.java).isEmpty())
    }

    @Test
    fun handle_repeatType3WithoutQueueExtraConsumesEntry() {
        storeEntry(10)
        AlarmReceiver().handle(context, intent(id = 10, repeatType = 3), base)
        assertTrue(AlarmStore.all(context).isEmpty())
        assertTrue(AlarmJvmSupport.alarmsFor(context, AlarmReceiver::class.java).isEmpty())
    }

    @Test
    fun handle_defaultRepeatTypeIsOneTime() {
        storeEntry(10)
        AlarmReceiver().handle(context, intent(id = 10), base)
        assertTrue(AlarmStore.all(context).isEmpty())
        assertTrue(AlarmJvmSupport.alarmsFor(context, AlarmReceiver::class.java).isEmpty())
    }

    @Test
    fun handle_repeatType3IgnoresDailyFields() {
        // 同时带 hour/minute/repeatType=3：必须走队列，不按 nextDaily 重算
        storeEntry(10)
        AlarmReceiver().handle(
            context,
            intent(
                id = 10, repeatType = 3, hour = 6, minute = 30,
                repeatTimes = longArrayOf(base + 5000),
            ),
            base,
        )
        assertEquals(base + 5000, AlarmJvmSupport.alarmById(context, 10)!!.triggerAtTime)
    }

    @Test
    fun onReceive_delegatesToHandleAndConsumesOneTimeEntry() {
        storeEntry(10)
        AlarmReceiver().onReceive(context, intent(id = 10, label = "直接调"))
        val svc = shadowApp.nextStartedService
        assertNotNull(svc)
        assertEquals("直接调", svc.getStringExtra("label"))
        assertNotNull(shadowApp.nextStartedActivity)
        assertTrue(AlarmStore.all(context).isEmpty())
        assertFalse(AlarmJvmSupport.alarms(context).any { it.type == AlarmManager.ELAPSED_REALTIME_WAKEUP })
    }
}
