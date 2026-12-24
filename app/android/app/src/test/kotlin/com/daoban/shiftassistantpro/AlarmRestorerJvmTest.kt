package com.daoban.shiftassistantpro

import android.content.Context
import android.content.Intent
import org.junit.After
import org.junit.Assert.assertEquals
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
 * `AlarmRestorer.restore(context, now)`：开机 / 巡检重建清单的三条规则 ——
 * 每天/每周按 now 重算下一次、一次性未到点原时刻排回、一次性已过期删除不补响；
 * 另覆盖 `repeatType=3` 队列续排、排定失败保留清单并更新时刻、换通道后旧链路被撤。
 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [33], shadows = [ControllableAlarmShadow::class])
class AlarmRestorerJvmTest {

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

    private fun entry(
        id: Int,
        millis: Long,
        label: String = "闹钟",
        repeatType: Int = 0,
        hour: Int = 0,
        minute: Int = 0,
        weekdays: Int = 0,
        detail: String? = null,
        uri: String? = null,
        repeatTimes: List<Long> = emptyList(),
    ) = AlarmStore.Entry(id, millis, label, uri, repeatType, hour, minute, weekdays, detail, repeatTimes)

    private fun quiet(id: Int, millis: Long, title: String = "提醒", repeatTimes: List<Long> = emptyList()) =
        AlarmStore.Quiet(id, millis, title, "body", repeatTimes)

    @Test
    fun restore_dailyRepeatRecomputesNextDailyFromNow() {
        AlarmStore.put(context, entry(1, base - 60_000, repeatType = 1, hour = 6, minute = 30))
        val r = AlarmRestorer.restore(context, base)
        val expected = AlarmJvmSupport.localMillis(2026, 12, 24, 6, 30)
        assertEquals(1, r.alarms)
        assertEquals(0, r.quiets)
        assertEquals(expected, AlarmJvmSupport.alarmById(context, 1)!!.triggerAtTime)
        assertEquals(expected, AlarmStore.all(context).single().millis)
    }

    @Test
    fun restore_weeklyRepeatRecomputesNextWeeklyFromNow() {
        // 2026-12-23 周三，目标周五（Dart weekday=5）
        val fri = AlarmJvmSupport.weekdayBit(5)
        AlarmStore.put(context, entry(2, base - 1, repeatType = 2, hour = 7, minute = 5, weekdays = fri))
        val r = AlarmRestorer.restore(context, base)
        assertEquals(1, r.alarms)
        val expected = AlarmJvmSupport.localMillis(2026, 12, 25, 7, 5)
        assertEquals(expected, AlarmJvmSupport.alarmById(context, 2)!!.triggerAtTime)
        assertEquals(expected, AlarmStore.all(context).single().millis)
    }

    @Test
    fun restore_weeklyWithZeroMaskIsDroppedFromStore() {
        AlarmStore.put(context, entry(3, base + 1000, repeatType = 2, hour = 7, minute = 0, weekdays = 0))
        val r = AlarmRestorer.restore(context, base)
        assertEquals(0, r.alarms)
        assertTrue("坏数据（无星期掩码）应从清单删掉", AlarmStore.all(context).isEmpty())
        assertTrue(AlarmJvmSupport.alarms(context).isEmpty())
    }

    @Test
    fun restore_oneTimeFutureRearmsOriginalMillis() {
        val at = base + 100_000
        AlarmStore.put(context, entry(4, at))
        val r = AlarmRestorer.restore(context, base)
        assertEquals(1, r.alarms)
        assertEquals(at, AlarmJvmSupport.alarmById(context, 4)!!.triggerAtTime)
        assertEquals(at, AlarmStore.all(context).single().millis)
    }

    @Test
    fun restore_oneTimePastIsDeletedNotResounded() {
        AlarmStore.put(context, entry(5, base - 1))
        val r = AlarmRestorer.restore(context, base)
        assertEquals(0, r.alarms)
        assertNull("错过的闹钟不能补响", AlarmJvmSupport.alarmById(context, 5))
        assertTrue("错过的条目要从清单删掉", AlarmStore.all(context).isEmpty())
    }

    @Test
    fun restore_repeatType3PicksNextFromQueueAndKeepsRemaining() {
        val queue = listOf(base - 10_000, base - 1000, base + 2000, base + 4000)
        AlarmStore.put(context, entry(6, base - 20_000, repeatType = 3, repeatTimes = queue))
        val r = AlarmRestorer.restore(context, base)
        assertEquals(1, r.alarms)
        val a = AlarmJvmSupport.alarmById(context, 6)!!
        assertEquals(base + 2000, a.triggerAtTime)
        val op = AlarmJvmSupport.pi(a.operation!!).savedIntent
        org.junit.Assert.assertArrayEquals(
            longArrayOf(base + 4000), op.getLongArrayExtra("repeatTimes"),
        )
        val e = AlarmStore.all(context).single()
        assertEquals(base + 2000, e.millis)
        assertEquals(listOf(base + 4000), e.repeatTimes)
    }

    @Test
    fun restore_repeatType3QueueExhaustedIsDropped() {
        AlarmStore.put(context, entry(7, base - 5000, repeatType = 3, repeatTimes = listOf(base - 1000, base)))
        val r = AlarmRestorer.restore(context, base)
        assertEquals(0, r.alarms)
        assertNull(AlarmJvmSupport.alarmById(context, 7))
        assertTrue(AlarmStore.all(context).isEmpty())
    }

    @Test
    fun restore_repeatType3FutureBaseKeepsWholeQueue() {
        AlarmStore.put(
            context,
            entry(8, base + 1000, repeatType = 3, repeatTimes = listOf(base + 2000, base + 3000)),
        )
        AlarmRestorer.restore(context, base)
        val a = AlarmJvmSupport.alarmById(context, 8)!!
        assertEquals(base + 1000, a.triggerAtTime)
        assertEquals(
            listOf(base + 2000, base + 3000),
            AlarmStore.all(context).single().repeatTimes,
        )
    }

    @Test
    fun restore_failureKeepsEntryAndUpdatesComputedTime() {
        ControllableAlarmShadow.throwOnClock = { pi ->
            AlarmJvmSupport.pi(pi!!).savedIntent.getIntExtra("id", -1) == 9
        }
        AlarmStore.put(context, entry(9, base - 60_000, repeatType = 1, hour = 6, minute = 30))
        val r = AlarmRestorer.restore(context, base)
        assertEquals(0, r.alarms)
        assertNull(AlarmJvmSupport.alarmById(context, 9))
        val kept = AlarmStore.all(context).single()
        assertEquals("失败也要留在清单里", 9, kept.id)
        assertEquals("时刻更新成刚算出来的下一个", AlarmJvmSupport.localMillis(2026, 12, 24, 6, 30), kept.millis)
        assertTrue(AlarmLog.read(context).contains("AlarmRestorer: 排定 id=9 失败"))
    }

    @Test
    fun restore_failureOnRepeatType3KeepsUpdatedQueue() {
        ControllableAlarmShadow.throwOnClock = { pi ->
            AlarmJvmSupport.pi(pi!!).savedIntent.getIntExtra("id", -1) == 10
        }
        AlarmStore.put(
            context,
            entry(10, base - 5000, repeatType = 3, repeatTimes = listOf(base - 1000, base + 2000, base + 5000)),
        )
        AlarmRestorer.restore(context, base)
        val kept = AlarmStore.all(context).single()
        assertEquals(base + 2000, kept.millis)
        assertEquals(listOf(base + 5000), kept.repeatTimes)
    }

    @Test
    fun restore_alarmCancelsOldQuietChannelForSameId() {
        // 旧记录走安静通道；换到联动闹钟后重建，只留 AlarmReceiver 那一条
        AlarmScheduler.armQuiet(context, id = 20001, millis = base + 1000, title = "旧", body = "b", repeatTimes = LongArray(0))
        AlarmStore.put(context, entry(20001, base + 2000, label = "联动"))
        AlarmRestorer.restore(context, base)
        val forId = AlarmJvmSupport.alarms(context).filter { AlarmJvmSupport.requestCode(it.operation) == 20001 }
        assertEquals(1, forId.size)
        assertEquals(AlarmReceiver::class.java.name, AlarmJvmSupport.componentName(forId.single().operation))
    }

    @Test
    fun restore_quietCancelsOldAlarmChannelForSameId() {
        AlarmScheduler.arm(
            context, id = 20002, millis = base + 1000, label = "旧联动", uri = null,
            repeatType = 0, hour = 0, minute = 0, weekdays = 0, detail = null,
            repeatTimes = LongArray(0),
        )
        AlarmStore.putQuiet(context, quiet(20002, base + 2000, "安静"))
        val r = AlarmRestorer.restore(context, base)
        assertEquals(1, r.quiets)
        val forId = AlarmJvmSupport.alarms(context).filter { AlarmJvmSupport.requestCode(it.operation) == 20002 }
        assertEquals(1, forId.size)
        assertEquals(TodoReminderReceiver::class.java.name, AlarmJvmSupport.componentName(forId.single().operation))
    }

    @Test
    fun restore_quietQueueContinuationUpdatesStore() {
        AlarmStore.putQuiet(
            context,
            quiet(20003, base - 1000, repeatTimes = listOf(base - 500, base + 1000, base + 3000)),
        )
        val r = AlarmRestorer.restore(context, base)
        assertEquals(1, r.quiets)
        val a = AlarmJvmSupport.alarmById(context, 20003)!!
        assertEquals(base + 1000, a.triggerAtTime)
        val q = AlarmStore.allQuiets(context).single()
        assertEquals(base + 1000, q.millis)
        assertEquals(listOf(base + 3000), q.repeatTimes)
    }

    @Test
    fun restore_quietAllPastIsDropped() {
        AlarmStore.putQuiet(context, quiet(20004, base - 2000))
        val r = AlarmRestorer.restore(context, base)
        assertEquals(0, r.quiets)
        assertNull(AlarmJvmSupport.alarmById(context, 20004))
        assertTrue(AlarmStore.allQuiets(context).isEmpty())
    }

    @Test
    fun restore_quietDegradesToInexactWhenPermissionDenied() {
        ShadowAlarmManager.setCanScheduleExactAlarms(false)
        AlarmStore.putQuiet(context, quiet(20005, base + 5000))
        val r = AlarmRestorer.restore(context, base)
        assertEquals(1, r.quiets)
        val a = AlarmJvmSupport.alarmById(context, 20005)!!
        assertEquals(base + 5000, a.triggerAtTime)
        assertTrue(a.allowWhileIdle)
        assertEquals("权限被收回时退化为非精确但仍排上", -1L, a.windowLengthMs)
        assertEquals(listOf(20005), AlarmStore.allQuiets(context).map { it.id })
    }

    @Test
    fun restore_mixedBatchReturnsCountsAndReplacesStore() {
        AlarmStore.put(context, entry(11, base + 1000))
        AlarmStore.put(context, entry(12, base - 1000, repeatType = 1, hour = 9, minute = 0))
        AlarmStore.put(context, entry(13, base - 500))
        AlarmStore.putQuiet(context, quiet(20006, base + 5000))
        AlarmStore.putQuiet(context, quiet(20007, base - 5000))

        val r = AlarmRestorer.restore(context, base)

        assertEquals(2, r.alarms)
        assertEquals(1, r.quiets)
        assertEquals(listOf(11, 12), AlarmStore.all(context).map { it.id }.sorted())
        assertEquals(listOf(20006), AlarmStore.allQuiets(context).map { it.id })
        assertNull("过期一次性已删", AlarmJvmSupport.alarmById(context, 13))
        assertNull("过期提醒已删", AlarmJvmSupport.alarmById(context, 20007))
        assertNotNull(AlarmJvmSupport.alarmById(context, 11))
        assertNotNull(AlarmJvmSupport.alarmById(context, 12))
        assertNotNull(AlarmJvmSupport.alarmById(context, 20006))
    }

    @Test
    fun restore_carriesAllEntryFieldsIntoRearmedIntent() {
        AlarmStore.put(
            context,
            entry(
                14, base, label = "夜班", repeatType = 1, hour = 20, minute = 45,
                detail = "每天 20:45", uri = "content://ring/9",
            ),
        )
        AlarmRestorer.restore(context, base)
        val op = AlarmJvmSupport.pi(AlarmJvmSupport.alarmById(context, 14)!!.operation!!).savedIntent
        assertEquals("夜班", op.getStringExtra("label"))
        assertEquals("content://ring/9", op.getStringExtra("uri"))
        assertEquals(14, op.getIntExtra("id", -1))
        assertEquals(1, op.getIntExtra("repeatType", -1))
        assertEquals(20, op.getIntExtra("hour", -1))
        assertEquals(45, op.getIntExtra("minute", -1))
        assertEquals("每天 20:45", op.getStringExtra("detail"))
    }

    @Test
    fun restore_emptyStoreIsNoOp() {
        val r = AlarmRestorer.restore(context, base)
        assertEquals(0, r.alarms)
        assertEquals(0, r.quiets)
        assertTrue(AlarmJvmSupport.alarms(context).isEmpty())
    }
}
