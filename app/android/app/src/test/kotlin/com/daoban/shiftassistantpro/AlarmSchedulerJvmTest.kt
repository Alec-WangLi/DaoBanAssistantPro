package com.daoban.shiftassistantpro

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import org.junit.After
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowAlarmManager

/**
 * `AlarmScheduler` 的 JVM 行为断言（Robolectric 4.18.1 + 可控 AlarmManager shadow）。
 *
 * 覆盖：`schedule`/`arm`、`scheduleQuiet`/`armQuiet` 的精确与降级分支、落盘、
 * `cancel`/`cancelTodoReminders`（`FLAG_NO_CREATE` 不造 PendingIntent）、`reconcile`
 * 先排后清 / 两通道互斥 / 失败也进清单，以及 `nextPending`/`nextDaily`/`nextWeekly`
 * 三个带 `now` 的纯函数。真机仍需覆盖实际响铃、Doze 与厂商 ROM 行为。
 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [33], shadows = [ControllableAlarmShadow::class])
class AlarmSchedulerJvmTest {

    private val context: Context get() = AlarmJvmSupport.app()
    private val base = AlarmJvmSupport.localMillis(2026, 12, 23, 8, 0)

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

    // ── arm / schedule ───────────────────────────────────────────────────

    @Test
    fun schedule_armsAlarmClockAtMillisOnRtcWakeup() {
        AlarmScheduler.schedule(
            context, id = 11, millis = base + 3_600_000L, label = "早班",
            uri = "content://ring/1", repeatType = 0,
        )
        val a = AlarmJvmSupport.alarmById(context, 11)
        assertNotNull("schedule 必须通过 setAlarmClock 排上", a)
        assertEquals(base + 3_600_000L, a!!.triggerAtTime)
        assertEquals(AlarmManager.RTC_WAKEUP, a.type)
        assertNotNull("setAlarmClock 必须带 showIntent", a.showIntent)
        assertNotNull("setAlarmClock 必须带 operation", a.operation)
    }

    @Test
    fun schedule_operationTargetsAlarmReceiverWithAllExtras() {
        AlarmScheduler.schedule(
            context, id = 12, millis = base + 60_000L, label = "夜班",
            uri = "file:///ringtone/a.ogg", repeatType = 2,
            hour = 21, minute = 45, weekdays = 0b00101, detail = "每周一三五",
            repeatTimes = longArrayOf(base + 120_000L),
        )
        val a = AlarmJvmSupport.alarmById(context, 12)!!
        val sh = AlarmJvmSupport.pi(a.operation!!)
        assertTrue(sh.isBroadcast)
        assertEquals(AlarmReceiver::class.java.name, sh.savedIntent.component?.className)
        assertEquals(12, sh.requestCode)
        val i = sh.savedIntent
        assertEquals("夜班", i.getStringExtra("label"))
        assertEquals("file:///ringtone/a.ogg", i.getStringExtra("uri"))
        assertEquals(12, i.getIntExtra("id", -1))
        assertEquals(2, i.getIntExtra("repeatType", -1))
        assertEquals(21, i.getIntExtra("hour", -1))
        assertEquals(45, i.getIntExtra("minute", -1))
        assertEquals(0b00101, i.getIntExtra("weekdays", -1))
        assertEquals("每周一三五", i.getStringExtra("detail"))
        assertArrayEquals(longArrayOf(base + 120_000L), i.getLongArrayExtra("repeatTimes"))
    }

    @Test
    fun schedule_showIntentTargetsMainActivityWithLabelAndDetail() {
        AlarmScheduler.schedule(
            context, id = 13, millis = base + 60_000L, label = "午班",
            uri = null, repeatType = 0, detail = "9月15日 周二 · 14:30",
        )
        val a = AlarmJvmSupport.alarmById(context, 13)!!
        val show = AlarmJvmSupport.pi(a.showIntent!!)
        assertTrue(show.isActivity)
        assertEquals(MainActivity::class.java.name, show.savedIntent.component?.className)
        assertEquals(13, show.requestCode)
        val flags = show.savedIntent.flags
        assertTrue(flags and Intent.FLAG_ACTIVITY_NEW_TASK != 0)
        assertTrue(flags and Intent.FLAG_ACTIVITY_CLEAR_TOP != 0)
        assertTrue(flags and Intent.FLAG_ACTIVITY_SINGLE_TOP != 0)
        assertEquals("午班", show.savedIntent.getStringExtra("alarm_label"))
        assertEquals("9月15日 周二 · 14:30", show.savedIntent.getStringExtra("alarm_detail"))
    }

    @Test
    fun schedule_pendingIntentsAreImmutableAndUpdateCurrent() {
        AlarmScheduler.schedule(context, id = 14, millis = base + 1, label = "x", uri = null)
        val a = AlarmJvmSupport.alarmById(context, 14)!!
        for (pi in listOf(a.operation!!, a.showIntent!!)) {
            val flags = AlarmJvmSupport.pi(pi).flags
            assertTrue("必须 IMMUTABLE", flags and PendingIntent.FLAG_IMMUTABLE != 0)
            assertTrue("必须 UPDATE_CURRENT", flags and PendingIntent.FLAG_UPDATE_CURRENT != 0)
        }
    }

    @Test
    fun schedule_defaultsNullDetailAndUri() {
        AlarmScheduler.schedule(context, id = 15, millis = base + 1, label = "默认", uri = null)
        val i = AlarmJvmSupport.pi(AlarmJvmSupport.alarmById(context, 15)!!.operation!!).savedIntent
        assertNull(i.getStringExtra("uri"))
        assertNull(i.getStringExtra("detail"))
        assertEquals("默认", i.getStringExtra("label"))
        // 显式 undefined 走默认值：label 有值、detail/uri 为 null
        assertEquals(0, i.getIntExtra("repeatType", -1))
        assertEquals(0, i.getIntExtra("hour", -1))
        assertEquals(0, i.getIntExtra("minute", -1))
        assertEquals(0, i.getIntExtra("weekdays", -1))
    }

    @Test
    fun schedule_persistsEntryInStore() {
        AlarmScheduler.schedule(
            context, id = 16, millis = base + 5_000L, label = "落盘",
            uri = "content://r", repeatType = 1, hour = 6, minute = 30,
            weekdays = 3, detail = "每天 06:30", repeatTimes = longArrayOf(1L, 2L),
        )
        val e = AlarmStore.all(context).single()
        assertEquals(16, e.id)
        assertEquals(base + 5_000L, e.millis)
        assertEquals("落盘", e.label)
        assertEquals("content://r", e.uri)
        assertEquals(1, e.repeatType)
        assertEquals(6, e.hour)
        assertEquals(30, e.minute)
        assertEquals(3, e.weekdays)
        assertEquals("每天 06:30", e.detail)
        assertEquals(listOf(1L, 2L), e.repeatTimes)
    }

    @Test
    fun schedule_sameIdReplacesStoreEntryAndScheduledAlarm() {
        AlarmScheduler.schedule(context, id = 17, millis = base + 1000, label = "旧", uri = null)
        AlarmScheduler.schedule(context, id = 17, millis = base + 2000, label = "新", uri = null)
        val entries = AlarmStore.all(context)
        assertEquals(1, entries.size)
        assertEquals("新", entries.single().label)
        val scheduled = AlarmJvmSupport.alarms(context).filter {
            AlarmJvmSupport.requestCode(it.operation) == 17
        }
        assertEquals("同一个 id 只留一条系统记录", 1, scheduled.size)
        assertEquals(base + 2000, scheduled.single().triggerAtTime)
    }

    @Test
    fun arm_returnsEntryWithoutWritingStore() {
        val entry = AlarmScheduler.arm(
            context, id = 18, millis = base + 7000, label = "批量", uri = null,
            repeatType = 2, hour = 9, minute = 15, weekdays = 0b101, detail = "d",
            repeatTimes = longArrayOf(5L),
        )
        assertEquals(18, entry.id)
        assertEquals(base + 7000, entry.millis)
        assertEquals(listOf(5L), entry.repeatTimes)
        assertTrue("arm 不落盘", AlarmStore.all(context).isEmpty())
        assertNotNull("arm 仍须排进 AlarmManager", AlarmJvmSupport.alarmById(context, 18))
    }

    // ── armQuiet / scheduleQuiet ─────────────────────────────────────────

    @Test
    fun scheduleQuiet_exactWhenPermissionGranted() {
        AlarmScheduler.scheduleQuiet(
            context, id = 20001, millis = base + 90_000L, title = "交报告",
            body = "今天 17:00", repeatTimes = longArrayOf(base + 180_000L),
        )
        val a = AlarmJvmSupport.alarmById(context, 20001)
        assertNotNull(a)
        assertEquals(AlarmManager.RTC_WAKEUP, a!!.type)
        assertEquals(base + 90_000L, a.triggerAtTime)
        assertTrue("必须 allowWhileIdle", a.allowWhileIdle)
        assertEquals("精确档 windowLength=0", 0L, a.windowLengthMs)
        assertNull("安静提醒不占系统闹钟栏（无 showIntent）", a.showIntent)
        val sh = AlarmJvmSupport.pi(a.operation!!)
        assertTrue(sh.isBroadcast)
        assertEquals(TodoReminderReceiver::class.java.name, sh.savedIntent.component?.className)
        assertEquals(20001, sh.requestCode)
        val i = sh.savedIntent
        assertEquals(20001, i.getIntExtra("id", -1))
        assertEquals("交报告", i.getStringExtra("title"))
        assertEquals("今天 17:00", i.getStringExtra("body"))
        assertArrayEquals(longArrayOf(base + 180_000L), i.getLongArrayExtra("repeatTimes"))
    }

    @Test
    fun scheduleQuiet_flagsAreImmutableAndUpdateCurrent() {
        AlarmScheduler.scheduleQuiet(context, id = 20002, millis = base + 1, title = "t", body = "b")
        val flags = AlarmJvmSupport.pi(AlarmJvmSupport.alarmById(context, 20002)!!.operation!!).flags
        assertTrue(flags and PendingIntent.FLAG_IMMUTABLE != 0)
        assertTrue(flags and PendingIntent.FLAG_UPDATE_CURRENT != 0)
    }

    @Test
    fun scheduleQuiet_degradesToInexactWhenExactAlarmDenied() {
        ShadowAlarmManager.setCanScheduleExactAlarms(false)
        AlarmScheduler.scheduleQuiet(context, id = 20003, millis = base + 30_000L, title = "t", body = "b")
        val a = AlarmJvmSupport.alarmById(context, 20003)
        assertNotNull("降级后仍必须排上", a)
        assertTrue(a!!.allowWhileIdle)
        assertEquals("非精确档 windowLength=-1", -1L, a.windowLengthMs)
        assertEquals("宁可晚几分钟也必须保留原时刻", base + 30_000L, a.triggerAtTime)
        assertEquals(TodoReminderReceiver::class.java.name, AlarmJvmSupport.componentName(a.operation))
    }

    @Test
    @Config(sdk = [30])
    fun scheduleQuiet_onApi30SkipsPermissionCheckAndStaysExact() {
        ShadowAlarmManager.setCanScheduleExactAlarms(false)
        AlarmScheduler.scheduleQuiet(context, id = 20004, millis = base + 10_000L, title = "t", body = "b")
        val a = AlarmJvmSupport.alarmById(context, 20004)
        assertNotNull(a)
        assertEquals("Android 11 以下没有精确闹钟权限开关，直接走精确", 0L, a!!.windowLengthMs)
    }

    @Test
    fun scheduleQuiet_persistsQuietEntry() {
        AlarmScheduler.scheduleQuiet(
            context, id = 20005, millis = base + 20_000L, title = "体检",
            body = "带报告", repeatTimes = longArrayOf(base + 40_000L),
        )
        val q = AlarmStore.allQuiets(context).single()
        assertEquals(20005, q.id)
        assertEquals(base + 20_000L, q.millis)
        assertEquals("体检", q.title)
        assertEquals("带报告", q.body)
        assertEquals(listOf(base + 40_000L), q.repeatTimes)
    }

    @Test
    fun scheduleQuiet_sameIdReplacesQuietEntryAndAlarm() {
        AlarmScheduler.scheduleQuiet(context, id = 20006, millis = base + 1000, title = "旧", body = "1")
        AlarmScheduler.scheduleQuiet(context, id = 20006, millis = base + 2000, title = "新", body = "2")
        assertEquals(1, AlarmStore.allQuiets(context).size)
        assertEquals("新", AlarmStore.allQuiets(context).single().title)
        val scheduled = AlarmJvmSupport.alarms(context).filter {
            AlarmJvmSupport.requestCode(it.operation) == 20006
        }
        assertEquals(1, scheduled.size)
        assertEquals(base + 2000, scheduled.single().triggerAtTime)
    }

    @Test
    fun armQuiet_returnsQuietWithoutWritingStore() {
        val q = AlarmScheduler.armQuiet(
            context, id = 20007, millis = base + 5000, title = "t", body = "b",
            repeatTimes = longArrayOf(7L),
        )
        assertEquals(20007, q.id)
        assertEquals(base + 5000, q.millis)
        assertEquals(listOf(7L), q.repeatTimes)
        assertTrue(AlarmStore.allQuiets(context).isEmpty())
        assertNotNull(AlarmJvmSupport.alarmById(context, 20007))
    }

    @Test
    fun armQuiet_bothPathsRejectedDoesNotThrow() {
        ControllableAlarmShadow.throwOnExactAllowWhileIdle = true
        ControllableAlarmShadow.throwOnAllowWhileIdle = true
        val q = AlarmScheduler.armQuiet(context, id = 20008, millis = base + 9, title = "t", body = "b", repeatTimes = LongArray(0))
        assertEquals(20008, q.id)
        assertNull("两条路都拒绝时系统里没有记录", AlarmJvmSupport.alarmById(context, 20008))
        val log = AlarmLog.read(context)
        assertTrue("必须落盘退化也失败的 error", log.contains("scheduleQuiet: 退化排定也失败"))
        // scheduleQuiet 仍把记录写进清单，供重启/巡检重试
        AlarmScheduler.scheduleQuiet(context, id = 20009, millis = base + 11, title = "t2", body = "b2")
        assertEquals(listOf(20009), AlarmStore.allQuiets(context).map { it.id })
    }

    // ── cancel / cancelTodoReminders ─────────────────────────────────────

    @Test
    fun cancel_removesScheduledAlarmAndStoreEntry() {
        AlarmScheduler.schedule(context, id = 21, millis = base + 1000, label = "a", uri = null)
        AlarmScheduler.schedule(context, id = 22, millis = base + 2000, label = "b", uri = null)
        AlarmScheduler.cancel(context, 21)
        assertNull(AlarmJvmSupport.alarmById(context, 21))
        assertNotNull("别的 id 不受影响", AlarmJvmSupport.alarmById(context, 22))
        assertEquals(listOf(22), AlarmStore.all(context).map { it.id })
    }

    @Test
    fun cancel_unknownIdOnlyRemovesStoreEntryIfAny() {
        AlarmStore.put(
            context,
            AlarmStore.Entry(23, base + 1000, "ghost", null, 0, 0, 0, 0, null),
        )
        AlarmScheduler.cancel(context, 23)
        assertTrue(AlarmStore.all(context).isEmpty())
        assertTrue(AlarmJvmSupport.alarms(context).isEmpty())
    }

    @Test
    fun cancelTodoReminders_cancelsTodoRangeOnBothChannelsAndKeepsOthers() {
        // 20001 走响铃通道 + 同 id 也在安静通道排一条（两种目标都要撤）
        AlarmScheduler.schedule(context, id = 20001, millis = base + 1000, label = "联动", uri = null)
        AlarmScheduler.armQuiet(context, id = 20001, millis = base + 1000, title = "t", body = "b", repeatTimes = LongArray(0))
        AlarmScheduler.scheduleQuiet(context, id = 20002, millis = base + 2000, title = "静", body = "b")
        // 段外：自定义闹钟 10001 与班次闹钟 5、以及一个段外安静提醒 6
        AlarmScheduler.schedule(context, id = 10001, millis = base + 3000, label = "自定义", uri = null)
        AlarmScheduler.schedule(context, id = 5, millis = base + 4000, label = "班次", uri = null)
        AlarmScheduler.scheduleQuiet(context, id = 6, millis = base + 5000, title = "段外静", body = "b")

        AlarmScheduler.cancelTodoReminders(context)

        assertNull("待办响铃通道 20001 应撤", AlarmJvmSupport.alarmById(context, 20001))
        assertNull("待办安静通道 20002 应撤", AlarmJvmSupport.alarmById(context, 20002))
        assertNotNull("段外自定义 10001 保留", AlarmJvmSupport.alarmById(context, 10001))
        assertNotNull("段外班次 5 保留", AlarmJvmSupport.alarmById(context, 5))
        assertNotNull("段外安静提醒 6 保留", AlarmJvmSupport.alarmById(context, 6))
        assertEquals(listOf(5, 10001), AlarmStore.all(context).map { it.id }.sorted())
        assertEquals(listOf(6), AlarmStore.allQuiets(context).map { it.id })
    }

    @Test
    fun cancelTodoReminders_keepStoreTrueCancelsAlarmsButKeepsRecords() {
        AlarmScheduler.schedule(context, id = 40001, millis = base + 1000, label = "重复待办", uri = null)
        AlarmScheduler.scheduleQuiet(context, id = 20002, millis = base + 2000, title = "静", body = "b")

        AlarmScheduler.cancelTodoReminders(context, keepStore = true)

        assertNull(AlarmJvmSupport.alarmById(context, 40001))
        assertNull(AlarmJvmSupport.alarmById(context, 20002))
        assertEquals(listOf(40001), AlarmStore.all(context).map { it.id })
        assertEquals(listOf(20002), AlarmStore.allQuiets(context).map { it.id })
    }

    @Test
    fun cancelTodoReminders_blindScanUsesNoCreate() {
        // 没有任何待办记录时跑一次清扫；若盲扫用 UPDATE_CURRENT 会为 20000..20999 造出
        // PendingIntent —— 用 FLAG_NO_CREATE 回查必须全部为 null。
        AlarmScheduler.cancelTodoReminders(context)
        for (id in listOf(20000, 20001, 20500, 20999)) {
            for (target in listOf(TodoReminderReceiver::class.java, AlarmReceiver::class.java)) {
                val pi = PendingIntent.getBroadcast(
                    context, id, Intent(context, target),
                    PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
                )
                assertNull("盲扫不得为 $id 新建 PendingIntent ($target)", pi)
            }
        }
    }

    // ── reconcile ────────────────────────────────────────────────────────

    private fun spec(
        id: Int,
        millis: Long,
        label: String = "闹",
        repeatType: Int = 0,
        repeatTimes: LongArray = LongArray(0),
    ) = AlarmScheduler.AlarmSpec(
        id = id, millis = millis, label = label, repeatType = repeatType,
        hour = 0, minute = 0, weekdays = 0, detail = null, repeatTimes = repeatTimes,
    )

    private fun quietSpec(
        id: Int,
        millis: Long,
        title: String = "提醒",
        repeatTimes: LongArray = LongArray(0),
    ) = AlarmScheduler.QuietSpec(
        id = id, millis = millis, title = title, body = "body", repeatTimes = repeatTimes,
    )

    @Test
    fun reconcile_armsAlarmsAndQuietsAndRecordsThemInOwnedRanges() {
        val summary = AlarmScheduler.reconcile(
            context,
            alarms = listOf(spec(10001, base + 1000, "自定义"), spec(20001, base + 2000, "待办")),
            quiets = listOf(quietSpec(20002, base + 3000, "交材料")),
            cancelIds = IntArray(0),
            ranges = listOf(intArrayOf(10000, 11000), intArrayOf(20000, 42000)),
        )
        assertEquals(2, summary.armed)
        assertEquals(1, summary.quieted)
        assertEquals(0, summary.cancelled)
        assertEquals(0, summary.failed)
        assertTrue(summary.elapsedMs >= 0)
        assertEquals(base + 1000, AlarmJvmSupport.alarmById(context, 10001)!!.triggerAtTime)
        assertEquals(AlarmReceiver::class.java.name, AlarmJvmSupport.componentName(AlarmJvmSupport.alarmById(context, 20001)!!.operation))
        assertEquals(TodoReminderReceiver::class.java.name, AlarmJvmSupport.componentName(AlarmJvmSupport.alarmById(context, 20002)!!.operation))
        assertEquals(listOf(10001, 20001), AlarmStore.all(context).map { it.id }.sorted())
        assertEquals(listOf(20002), AlarmStore.allQuiets(context).map { it.id })
    }

    @Test
    fun reconcile_cancelIdsRemovesBothChannels() {
        AlarmScheduler.schedule(context, id = 99, millis = base + 1000, label = "要撤", uri = null)
        AlarmScheduler.armQuiet(context, id = 99, millis = base + 1000, title = "t", body = "b", repeatTimes = LongArray(0))
        AlarmScheduler.schedule(context, id = 98, millis = base + 1000, label = "要留", uri = null)

        val summary = AlarmScheduler.reconcile(
            context, alarms = listOf(spec(98, base + 1000)), quiets = emptyList(),
            cancelIds = intArrayOf(99), ranges = listOf(intArrayOf(10000, 11000)),
        )
        assertEquals(1, summary.cancelled)
        assertNull(AlarmJvmSupport.alarmById(context, 99))
        assertNotNull(AlarmJvmSupport.alarmById(context, 98))
    }

    @Test
    fun reconcile_replacesOnlyOwnedRangesAndKeepsOutsiders() {
        // 段外班次闹钟 5 已在清单里；本次只拥有 10000..11000
        AlarmScheduler.schedule(context, id = 5, millis = base + 500, label = "班次", uri = null)
        AlarmStore.put(context, AlarmStore.Entry(10009, base + 600, "旧自定义", null, 0, 0, 0, 0, null))
        AlarmStore.putQuiet(context, AlarmStore.Quiet(7, base + 700, "旧段外静", "b"))

        AlarmScheduler.reconcile(
            context, alarms = listOf(spec(10001, base + 800)), quiets = emptyList(),
            cancelIds = IntArray(0), ranges = listOf(intArrayOf(10000, 11000)),
        )
        assertEquals(listOf(5, 10001), AlarmStore.all(context).map { it.id }.sorted())
        assertNotNull("段外班次仍在系统里", AlarmJvmSupport.alarmById(context, 5))
        assertEquals(listOf(7), AlarmStore.allQuiets(context).map { it.id })
    }

    @Test
    fun reconcile_alarmSpecCancelsOtherQuietChannelForSameId() {
        AlarmScheduler.scheduleQuiet(context, id = 20001, millis = base + 1000, title = "旧安静", body = "b")
        AlarmScheduler.reconcile(
            context, alarms = listOf(spec(20001, base + 2000, "换联动")), quiets = emptyList(),
            cancelIds = IntArray(0), ranges = listOf(intArrayOf(20000, 42000)),
        )
        val a = AlarmJvmSupport.alarmById(context, 20001)
        assertNotNull(a)
        assertEquals("只能留在响铃通道", AlarmReceiver::class.java.name, AlarmJvmSupport.componentName(a!!.operation))
        val remaining = AlarmJvmSupport.alarms(context).filter { AlarmJvmSupport.requestCode(it.operation) == 20001 }
        assertEquals("旧安静通道必须被撤", 1, remaining.size)
    }

    @Test
    fun reconcile_quietSpecCancelsOtherAlarmChannelForSameId() {
        AlarmScheduler.schedule(context, id = 20002, millis = base + 1000, label = "旧联动", uri = null)
        AlarmScheduler.reconcile(
            context, alarms = emptyList(), quiets = listOf(quietSpec(20002, base + 2000, "换安静")),
            cancelIds = IntArray(0), ranges = listOf(intArrayOf(20000, 42000)),
        )
        val a = AlarmJvmSupport.alarmById(context, 20002)
        assertNotNull(a)
        assertEquals(TodoReminderReceiver::class.java.name, AlarmJvmSupport.componentName(a!!.operation))
        assertEquals(1, AlarmJvmSupport.alarms(context).count { AlarmJvmSupport.requestCode(it.operation) == 20002 })
    }

    @Test
    fun reconcile_readsRingtoneUriFromFlutterPrefs() {
        context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .edit().putString("flutter.ringtoneUri", "content://media/ring/42").commit()
        AlarmScheduler.reconcile(
            context, alarms = listOf(spec(10001, base + 1000)), quiets = emptyList(),
            cancelIds = IntArray(0), ranges = listOf(intArrayOf(10000, 11000)),
        )
        assertEquals("content://media/ring/42", AlarmStore.all(context).single().uri)
        val op = AlarmJvmSupport.pi(AlarmJvmSupport.alarmById(context, 10001)!!.operation!!).savedIntent
        assertEquals("content://media/ring/42", op.getStringExtra("uri"))
    }

    @Test
    fun reconcile_armedAlarmFailureStillRecordedAndCounted() {
        ControllableAlarmShadow.throwOnClock = { pi ->
            AlarmJvmSupport.pi(pi!!).savedIntent.getIntExtra("id", -1) == 10002
        }
        val summary = AlarmScheduler.reconcile(
            context,
            alarms = listOf(spec(10001, base + 1000, "成功"), spec(10002, base + 2000, "失败")),
            quiets = emptyList(),
            cancelIds = IntArray(0),
            ranges = listOf(intArrayOf(10000, 11000)),
        )
        assertEquals(1, summary.armed)
        assertEquals(1, summary.failed)
        assertNull("失败的那条系统里没有", AlarmJvmSupport.alarmById(context, 10002))
        assertEquals(listOf(10001, 10002), AlarmStore.all(context).map { it.id }.sorted())
        val failed = AlarmStore.all(context).first { it.id == 10002 }
        assertEquals("失败也进清单且保留原时刻", base + 2000, failed.millis)
        assertTrue(AlarmLog.read(context).contains("排定失败 id=10002"))
    }

    @Test
    fun reconcile_schedulesWatchdogAfterReconcile() {
        AlarmScheduler.reconcile(
            context, alarms = emptyList(), quiets = emptyList(),
            cancelIds = IntArray(0), ranges = emptyList(),
        )
        val watchdog = AlarmJvmSupport.alarmsFor(context, AlarmWatchdogReceiver::class.java)
        assertEquals("收尾必须排上巡检", 1, watchdog.size)
        assertEquals(AlarmWatchdog.ACTION, AlarmJvmSupport.pi(watchdog.single().operation!!).savedIntent.action)
    }

    // ── nextPending / nextDaily / nextWeekly / nextDigest / 取证 ──────────

    @Test
    fun nextPending_returnsBaseWhenFutureAndKeepsWholeQueue() {
        val r = AlarmScheduler.nextPending(base + 1, longArrayOf(base + 1000, base + 2000), now = base)
        assertNotNull(r)
        assertEquals("base 严格大于 now 才保留", base + 1, r!!.first)
        assertArrayEquals(longArrayOf(base + 1000, base + 2000), r.second)
    }

    @Test
    fun nextPending_skipsPastBaseAndQueueHead() {
        val r = AlarmScheduler.nextPending(
            base, longArrayOf(base - 1000, base, base + 1, base + 500), now = base,
        )
        assertEquals(base + 1, r!!.first)
        assertArrayEquals(longArrayOf(base + 500), r.second)
    }

    @Test
    fun nextPending_returnsNullWhenNothingIsAfterNow() {
        assertNull(AlarmScheduler.nextPending(base, longArrayOf(base - 2, base), now = base))
        assertNull(AlarmScheduler.nextPending(base - 1, LongArray(0), now = base))
    }

    @Test
    fun nextPending_emptyQueueStillReturnsFutureBase() {
        val r = AlarmScheduler.nextPending(base + 10, LongArray(0), now = base)
        assertEquals(base + 10, r!!.first)
        assertArrayEquals(LongArray(0), r.second)
    }

    @Test
    fun nextDaily_returnsLaterTodayWhenTimeNotPassed() {
        val now = AlarmJvmSupport.localMillis(2026, 12, 23, 8, 0)
        assertEquals(
            AlarmJvmSupport.localMillis(2026, 12, 23, 8, 30),
            AlarmScheduler.nextDaily(now, 8, 30),
        )
    }

    @Test
    fun nextDaily_rollsToTomorrowWhenExactlyAtOrAfterTime() {
        val exact = AlarmJvmSupport.localMillis(2026, 12, 23, 8, 30)
        assertEquals(
            AlarmJvmSupport.localMillis(2026, 12, 24, 8, 30),
            AlarmScheduler.nextDaily(exact, 8, 30),
        )
        assertEquals(
            AlarmJvmSupport.localMillis(2026, 12, 24, 8, 30),
            AlarmScheduler.nextDaily(exact + 1, 8, 30),
        )
    }

    @Test
    fun nextDaily_crossesMonthAndYearBoundary() {
        val now = AlarmJvmSupport.localMillis(2026, 12, 31, 23, 0)
        assertEquals(
            AlarmJvmSupport.localMillis(2027, 1, 1, 6, 15),
            AlarmScheduler.nextDaily(now, 6, 15),
        )
    }

    @Test
    fun nextWeekly_picksNextMatchingWeekdayStrictlyAfterNow() {
        // 2026-12-23 周三 08:00；目标周四（Dart weekday=4）
        val now = AlarmJvmSupport.localMillis(2026, 12, 23, 8, 0)
        val thu = AlarmJvmSupport.weekdayBit(4)
        assertEquals(
            AlarmJvmSupport.localMillis(2026, 12, 24, 7, 15),
            AlarmScheduler.nextWeekly(now, thu, 7, 15),
        )
    }

    @Test
    fun nextWeekly_sameWeekdaySkippedToFollowingWeek() {
        val now = AlarmJvmSupport.localMillis(2026, 12, 23, 8, 0)
        val wed = AlarmJvmSupport.weekdayBit(3)
        assertEquals(
            "同日也必须严格晚于 now：推到下周三",
            AlarmJvmSupport.localMillis(2026, 12, 30, 8, 0),
            AlarmScheduler.nextWeekly(now, wed, 8, 0),
        )
    }

    @Test
    fun nextWeekly_multipleWeekdaysPickEarliestUpcoming() {
        // 周三之后最近的是周四（4）而不是周一（1）
        val now = AlarmJvmSupport.localMillis(2026, 12, 23, 8, 0)
        val mask = AlarmJvmSupport.weekdayBit(1) or AlarmJvmSupport.weekdayBit(4)
        assertEquals(
            AlarmJvmSupport.localMillis(2026, 12, 24, 9, 5),
            AlarmScheduler.nextWeekly(now, mask, 9, 5),
        )
    }

    @Test
    fun nextWeekly_zeroMaskFallsBackToSeventhDay() {
        val now = AlarmJvmSupport.localMillis(2026, 12, 23, 8, 0)
        assertEquals(
            AlarmJvmSupport.localMillis(2026, 12, 30, 6, 0),
            AlarmScheduler.nextWeekly(now, 0, 6, 0),
        )
    }

    @Test
    fun nextDigest_noneWhenEmpty() {
        assertEquals("无", AlarmScheduler.nextDigest(context, base))
    }

    @Test
    fun nextDigest_picksEarliestFutureAcrossAlarmsAndQuietsAndSkipsPast() {
        AlarmScheduler.scheduleQuiet(context, id = 20001, millis = base - 1000, title = "过期", body = "b")
        AlarmScheduler.schedule(context, id = 3, millis = base + 5000, label = "晚", uri = null)
        AlarmScheduler.scheduleQuiet(context, id = 20002, millis = base + 2000, title = "早", body = "b")
        val at = base + 2000
        val expectedTime = java.time.ZonedDateTime.ofInstant(
            java.time.Instant.ofEpochMilli(at), java.time.ZoneId.systemDefault(),
        ).format(java.time.format.DateTimeFormatter.ofPattern("MM-dd HH:mm"))
        assertEquals("$expectedTime id=20002", AlarmScheduler.nextDigest(context, base))
    }

    @Test
    fun nextDigest_entryWinsTieWithQuiet() {
        AlarmScheduler.schedule(context, id = 5, millis = base + 5000, label = "铃", uri = null)
        AlarmScheduler.scheduleQuiet(context, id = 20002, millis = base + 5000, title = "静", body = "b")
        assertTrue(AlarmScheduler.nextDigest(context, base).endsWith("id=5"))
    }

    @Test
    fun formatAt_usesMonthDayHourMinute() {
        val at = AlarmJvmSupport.localMillis(2026, 3, 5, 7, 8)
        assertEquals("03-05 07:08", AlarmScheduler.formatAt(at))
    }

    @Test
    fun startupSnapshot_reportsSystemNextAndStoreEarliestWithExpiredMarker() {
        AlarmScheduler.schedule(context, id = 31, millis = base + 60_000, label = "未来", uri = null)
        val snap = AlarmScheduler.startupSnapshot(context, base)
        val at = base + 60_000
        assertTrue(snap.startsWith("启动快照（重排前）：系统下一跳 "))
        assertTrue(snap.contains(AlarmScheduler.formatAt(at)))
        assertTrue(snap.contains("id=31"))
        assertFalse("未来条目不带已过期", snap.contains("（已过期）"))
        // 过期条目：系统下一跳仍报系统里的，清单最早带（已过期）
        AlarmStore.remove(context, 31)
        AlarmStore.put(context, AlarmStore.Entry(32, base - 1000, "过期", null, 0, 0, 0, 0, null))
        val snap2 = AlarmScheduler.startupSnapshot(context, base)
        assertTrue(snap2.contains("id=32（已过期）"))
    }

    @Test
    fun startupSnapshot_emptyReportsNoneForBoth() {
        val snap = AlarmScheduler.startupSnapshot(context, base)
        assertEquals("启动快照（重排前）：系统下一跳 无 / 清单最早 无", snap)
    }

    @Test
    @Config(sdk = [26])
    fun lastExitDigest_belowApi30ReportsUnsupported() {
        assertEquals("上次退出原因：Android 11 以下没有这个接口", AlarmScheduler.lastExitDigest(context))
    }

    @Test
    fun idBasesAreDisjoint() {
        assertTrue(AlarmScheduler.CUSTOM_BASE_ID > 359)
        assertTrue(AlarmScheduler.TODO_BASE_ID < AlarmScheduler.RECURRING_BASE_ID)
        assertTrue(AlarmScheduler.TODO_BASE_ID + 2000 <= AlarmScheduler.RECURRING_BASE_ID)
    }
}
