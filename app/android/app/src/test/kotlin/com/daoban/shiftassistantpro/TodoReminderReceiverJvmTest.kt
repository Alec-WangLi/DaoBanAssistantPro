package com.daoban.shiftassistantpro

import android.Manifest
import android.app.Application
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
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
import org.robolectric.shadows.ShadowNotificationManager

/**
 * `TodoReminderReceiver.onReceive` / `handle(context, intent, now)`：
 * 队列先消费再发通知（无权限也不漏续排）、通知通道/样式/类别/点击意图、权限分支。
 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [33], shadows = [ControllableAlarmShadow::class])
class TodoReminderReceiverJvmTest {

    private val context: Context get() = AlarmJvmSupport.app()
    private val shadowApp get() = shadowOf(ApplicationProvider.getApplicationContext<Application>())
    private val nm get() = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    private val nmShadow get() = shadowOf(nm) as ShadowNotificationManager
    private val base = AlarmJvmSupport.localMillis(2026, 12, 23, 8, 0)

    @Before
    fun setUp() {
        AlarmJvmSupport.resetStorage(context)
        ShadowAlarmManager.setAutoSchedule(false)
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        shadowApp.grantPermissions(Manifest.permission.POST_NOTIFICATIONS)
    }

    @After
    fun tearDown() {
        AlarmJvmSupport.resetStorage(context)
    }

    private fun intent(
        id: Int? = 20001,
        title: String? = "交报告",
        body: String? = "今天 17:00 截止",
        repeatTimes: LongArray? = null,
    ): Intent = Intent(context, TodoReminderReceiver::class.java).apply {
        id?.let { putExtra("id", it) }
        title?.let { putExtra("title", it) }
        body?.let { putExtra("body", it) }
        repeatTimes?.let { putExtra("repeatTimes", it) }
    }

    private fun putQuiet(id: Int = 20001, millis: Long = base - 1000, repeatTimes: List<Long> = emptyList()) =
        AlarmStore.putQuiet(context, AlarmStore.Quiet(id, millis, "交报告", "今天 17:00 截止", repeatTimes))

    @Test
    fun handle_postsNotificationOnTodoChannelWithContent() {
        TodoReminderReceiver().handle(context, intent(), base)
        val n = nmShadow.getNotification(20001)
        assertNotNull("必须发出通知", n)
        assertEquals(TodoReminderReceiver.CHANNEL_ID, n!!.channelId)
        assertEquals("交报告", n.extras.getCharSequence(Notification.EXTRA_TITLE)?.toString())
        assertEquals("今天 17:00 截止", n.extras.getCharSequence(Notification.EXTRA_TEXT)?.toString())
        assertEquals("今天 17:00 截止", n.extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString())
        assertEquals(Notification.CATEGORY_REMINDER, n.category)
        assertTrue("点掉即消失", n.flags and Notification.FLAG_AUTO_CANCEL != 0)
        assertTrue("不是常驻通知", n.flags and Notification.FLAG_ONGOING_EVENT == 0)
    }

    @Test
    fun handle_createsHighImportanceVibratingChannelBeforeNotify() {
        TodoReminderReceiver().handle(context, intent(), base)
        val ch: NotificationChannel? = nm.getNotificationChannel(TodoReminderReceiver.CHANNEL_ID)
        assertNotNull("发通知前必须建好通道", ch)
        assertEquals(NotificationManager.IMPORTANCE_HIGH, ch!!.importance)
        assertTrue("通道默认开启震动", ch.shouldVibrate())
        assertEquals("待办提醒", ch.name.toString())
    }

    @Test
    fun handle_contentIntentOpensMainActivityWithTodoId() {
        TodoReminderReceiver().handle(context, intent(id = 20007), base)
        val n = nmShadow.getNotification(20007)!!
        val ci = n.contentIntent
        assertNotNull("必须有点击意图", ci)
        val sh = AlarmJvmSupport.pi(ci)
        assertTrue(sh.isActivity)
        assertEquals(MainActivity::class.java.name, sh.savedIntent.component?.className)
        assertEquals(20007, sh.savedIntent.getIntExtra("todo_id", -1))
        assertEquals(20007, sh.requestCode)
        assertTrue(sh.flags and PendingIntent.FLAG_IMMUTABLE != 0)
        assertTrue(sh.flags and PendingIntent.FLAG_UPDATE_CURRENT != 0)
        val flags = sh.savedIntent.flags
        assertTrue(flags and Intent.FLAG_ACTIVITY_NEW_TASK != 0)
        assertTrue(flags and Intent.FLAG_ACTIVITY_CLEAR_TOP != 0)
        assertTrue(flags and Intent.FLAG_ACTIVITY_SINGLE_TOP != 0)
    }

    @Test
    fun handle_missingBodyDefaultsToEmpty() {
        TodoReminderReceiver().handle(context, intent(body = null), base)
        val n = nmShadow.getNotification(20001)!!
        assertEquals("", n.extras.getCharSequence(Notification.EXTRA_TEXT)?.toString())
        assertEquals("", n.extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString())
    }

    @Test
    fun putQuietEntry_oneTimeIsConsumedOnReceive() {
        putQuiet(20001)
        TodoReminderReceiver().handle(context, intent(), base)
        assertTrue("一次性提醒触发后从清单删除", AlarmStore.allQuiets(context).isEmpty())
        assertNull(AlarmJvmSupport.alarmById(context, 20001))
    }

    @Test
    fun putQuietEntry_repeatQueueReschedulesNextPending() {
        putQuiet(20001, millis = base - 10_000, repeatTimes = listOf(base - 1000, base + 5000, base + 9000))
        TodoReminderReceiver().handle(
            context,
            intent(repeatTimes = longArrayOf(base - 1000, base + 5000, base + 9000)),
            base,
        )
        val a = AlarmJvmSupport.alarmById(context, 20001)
        assertNotNull("队里还有下次就必须续排", a)
        assertEquals(base + 5000, a!!.triggerAtTime)
        assertEquals(TodoReminderReceiver::class.java.name, AlarmJvmSupport.componentName(a.operation))
        val op = AlarmJvmSupport.pi(a.operation!!).savedIntent
        org.junit.Assert.assertArrayEquals(longArrayOf(base + 9000), op.getLongArrayExtra("repeatTimes"))
        assertEquals("交报告", op.getStringExtra("title"))
        assertEquals("今天 17:00 截止", op.getStringExtra("body"))
        val q = AlarmStore.allQuiets(context).single()
        assertEquals(base + 5000, q.millis)
        assertEquals(listOf(base + 9000), q.repeatTimes)
    }

    @Test
    fun handle_queueExhaustedRemovesQuietEntry() {
        putQuiet(20001, repeatTimes = listOf(base - 2000, base))
        TodoReminderReceiver().handle(
            context,
            intent(repeatTimes = longArrayOf(base - 2000, base)),
            base,
        )
        assertTrue(AlarmStore.allQuiets(context).isEmpty())
        assertTrue(AlarmJvmSupport.alarmsFor(context, TodoReminderReceiver::class.java).isEmpty())
    }

    @Test
    fun handle_missingTitleReturnsEarlyWithoutConsumingQueue() {
        putQuiet(20001, repeatTimes = listOf(base + 1000))
        TodoReminderReceiver().handle(context, intent(title = null), base)
        assertNull("无标题直接丢，不发通知", nmShadow.getNotification(20001))
        val q = AlarmStore.allQuiets(context).single()
        assertEquals(listOf(base + 1000), q.repeatTimes)
        assertTrue(AlarmJvmSupport.alarms(context).isEmpty())
    }

    @Test
    fun handle_withoutNotificationPermissionSkipsPostButStillConsumesOneTime() {
        shadowApp.denyPermissions(Manifest.permission.POST_NOTIFICATIONS)
        putQuiet(20001)
        TodoReminderReceiver().handle(context, intent(), base)
        assertNull("Android 13+ 无通知权限时 notify 无效", nmShadow.getNotification(20001))
        assertTrue("落盘诊断：没有通知权限", AlarmLog.read(context).contains("没有通知权限"))
        assertTrue("队列仍要消费", AlarmStore.allQuiets(context).isEmpty())
    }

    @Test
    fun handle_withoutNotificationPermissionStillReschedulesRepeatQueue() {
        shadowApp.denyPermissions(Manifest.permission.POST_NOTIFICATIONS)
        putQuiet(20001, repeatTimes = listOf(base + 5000))
        TodoReminderReceiver().handle(context, intent(repeatTimes = longArrayOf(base + 5000)), base)
        assertNull(nmShadow.getNotification(20001))
        val a = AlarmJvmSupport.alarmById(context, 20001)
        assertNotNull("无通知权限也要续排下一次", a)
        assertEquals(base + 5000, a!!.triggerAtTime)
    }

    @Test
    @Config(sdk = [30])
    fun handle_onApi30SkipsRuntimePermissionCheck() {
        shadowApp.denyPermissions(Manifest.permission.POST_NOTIFICATIONS)
        TodoReminderReceiver().handle(context, intent(), base)
        assertNotNull("Android 11 以下不看 POST_NOTIFICATIONS 运行时权限", nmShadow.getNotification(20001))
    }

    @Test
    fun ensureChannel_updatesNameFromLanguageAndKeepsExistingWhenNull() {
        TodoReminderReceiver.ensureChannel(context, "待办提醒")
        assertEquals("待办提醒", nm.getNotificationChannel(TodoReminderReceiver.CHANNEL_ID)!!.name.toString())
        TodoReminderReceiver.ensureChannel(context, "To-do reminders")
        assertEquals("To-do reminders", nm.getNotificationChannel(TodoReminderReceiver.CHANNEL_ID)!!.name.toString())
        TodoReminderReceiver.ensureChannel(context, null)
        assertEquals("null 保留已有通道名", "To-do reminders", nm.getNotificationChannel(TodoReminderReceiver.CHANNEL_ID)!!.name.toString())
    }

    @Test
    fun ensureChannel_withoutExistingUsesFallbackName() {
        TodoReminderReceiver.ensureChannel(context, null)
        val ch = nm.getNotificationChannel(TodoReminderReceiver.CHANNEL_ID)!!
        assertEquals("待办提醒", ch.name.toString())
        assertEquals(NotificationManager.IMPORTANCE_HIGH, ch.importance)
        assertTrue(ch.shouldVibrate())
    }

    @Test
    fun onReceive_delegatesToHandle() {
        putQuiet(20001)
        TodoReminderReceiver().onReceive(context, intent(id = 20001))
        assertNotNull(nmShadow.getNotification(20001))
        assertTrue(AlarmStore.allQuiets(context).isEmpty())
    }

    @Test
    fun handle_notificationUpdateReplacesSameIdRatherThanAccumulating() {
        TodoReminderReceiver().handle(context, intent(title = "第一版", body = "a"), base)
        TodoReminderReceiver().handle(context, intent(title = "第二版", body = "b"), base)
        assertEquals("同一 id 只留一条通知", 1, nmShadow.size())
        assertEquals("第二版", nmShadow.getNotification(20001)!!.extras.getCharSequence(Notification.EXTRA_TITLE)?.toString())
    }
}
