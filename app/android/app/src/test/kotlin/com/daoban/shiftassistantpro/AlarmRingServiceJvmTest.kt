package com.daoban.shiftassistantpro

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.PowerManager
import android.os.Vibrator
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.android.controller.ServiceController
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowAlarmManager
import org.robolectric.shadows.ShadowPowerManager

/**
 * `AlarmRingService`：前台通知结构（`alarm_ring` 通道 / CATEGORY_ALARM / fullScreenIntent /
 * BigText / ongoing）、WakeLock 与震动、15 分钟自停与重启计时。
 *
 * 音源一律传 [AlarmSound.VIBRATE_ONLY]：不构造 MediaPlayer（假播放器覆盖不了真实出声，
 * 由真机验收兜底），只验证服务编排本身。
 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [33], shadows = [ControllableAlarmShadow::class])
class AlarmRingServiceJvmTest {

    private val context: Context get() = AlarmJvmSupport.app()

    @Before
    fun setUp() {
        AlarmJvmSupport.resetStorage(context)
        ShadowAlarmManager.setAutoSchedule(false)
        ShadowVibratorReset.reset()
    }

    @After
    fun tearDown() {
        AlarmJvmSupport.resetStorage(context)
    }

    private fun startingIntent(
        label: String? = "早班",
        detail: String? = "07:00 交接",
        uri: String? = AlarmSound.VIBRATE_ONLY,
        id: Int = 5,
    ): Intent = Intent(context, AlarmRingService::class.java).apply {
        putExtra("id", id)
        label?.let { putExtra("label", it) }
        detail?.let { putExtra("detail", it) }
        uri?.let { putExtra("uri", it) }
    }

    private fun start(
        label: String? = "早班",
        detail: String? = "07:00 交接",
        uri: String? = AlarmSound.VIBRATE_ONLY,
    ): Pair<ServiceController<AlarmRingService>, AlarmRingService> {
        val controller = Robolectric.buildService(AlarmRingService::class.java, startingIntent(label, detail, uri))
        return controller to controller.create().get()
    }

    private fun idleForSeconds(seconds: Long) {
        shadowOf(android.os.Looper.getMainLooper()).idleFor(seconds, java.util.concurrent.TimeUnit.SECONDS)
    }

    @Test
    fun startCommand_returnsStartNotSticky() {
        val controller = Robolectric.buildService(AlarmRingService::class.java)
        val service = controller.create().get()
        val ret = service.onStartCommand(startingIntent(), 0, 1)
        assertEquals(android.app.Service.START_NOT_STICKY, ret)
    }

    @Test
    fun startCommand_postsForegroundNotificationWithAlarmChannel() {
        val (controller, service) = start(label = "早班", detail = "07:00 交接")
        controller.startCommand(0, 1)
        val sh = shadowOf(service)
        assertEquals(1, sh.lastForegroundNotificationId)
        val n = sh.lastForegroundNotification
        assertNotNull("必须挂前台通知", n)
        assertEquals("alarm_ring", n!!.channelId)
        assertEquals(Notification.CATEGORY_ALARM, n.category)
        assertTrue("响铃通知常驻", n.flags and Notification.FLAG_ONGOING_EVENT != 0)
        assertTrue("不能自动消失", n.flags and Notification.FLAG_AUTO_CANCEL == 0)
        assertEquals("早班", n.extras.getCharSequence(Notification.EXTRA_TITLE)?.toString())
        assertEquals("07:00 交接", n.extras.getCharSequence(Notification.EXTRA_TEXT)?.toString())
        assertEquals("07:00 交接", n.extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString())
        assertNotNull("必须有全屏意图（锁屏兜底）", n.fullScreenIntent)
        assertNotNull(n.contentIntent)
        val nm = service.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val ch = nm.getNotificationChannel("alarm_ring")
        assertNotNull("通道必须在 notify 前建好", ch)
        assertEquals(NotificationManager.IMPORTANCE_HIGH, ch!!.importance)
        assertNull("响铃通道自身不出系统通知音（声音由服务播）", ch.sound)
    }

    @Test
    fun startCommand_notificationIntentsCarryLabelAndDetail() {
        val (controller, service) = start(label = "夜班", detail = "20:30 交接")
        controller.startCommand(0, 1)
        val n = shadowOf(service).lastForegroundNotification!!
        val content = AlarmJvmSupport.pi(n.contentIntent)
        assertTrue(content.isActivity)
        assertEquals(MainActivity::class.java.name, content.savedIntent.component?.className)
        assertEquals("夜班", content.savedIntent.getStringExtra("alarm_label"))
        assertEquals("20:30 交接", content.savedIntent.getStringExtra("alarm_detail"))
        val full = AlarmJvmSupport.pi(n.fullScreenIntent)
        assertTrue(full.isActivity)
        assertEquals(MainActivity::class.java.name, full.savedIntent.component?.className)
        assertEquals("夜班", full.savedIntent.getStringExtra("alarm_label"))
        assertEquals(0, content.requestCode)
        assertEquals("全屏意图与点击意图 requestCode 分开", 1, full.requestCode)
        for (pi in listOf(n.contentIntent, n.fullScreenIntent)) {
            val flags = AlarmJvmSupport.pi(pi).flags
            assertTrue(flags and PendingIntent.FLAG_IMMUTABLE != 0)
            assertTrue(flags and PendingIntent.FLAG_UPDATE_CURRENT != 0)
        }
    }

    @Test
    fun startCommand_withoutDetailUsesFallbackText() {
        val (controller, service) = start(detail = null)
        controller.startCommand(0, 1)
        val fallback = service.getString(R.string.alarm_ring_fallback)
        val n = shadowOf(service).lastForegroundNotification!!
        assertEquals(fallback, n.extras.getCharSequence(Notification.EXTRA_TEXT)?.toString())
        assertEquals(fallback, n.extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString())
    }

    @Test
    fun startCommand_withoutLabelUsesDefaultLabel() {
        val (controller, service) = start(label = null)
        controller.startCommand(0, 1)
        val n = shadowOf(service).lastForegroundNotification!!
        assertEquals(service.getString(R.string.alarm_default_label), n.extras.getCharSequence(Notification.EXTRA_TITLE)?.toString())
    }

    @Test
    fun startCommand_acquiresWakeLockAndVibratesWithPattern() {
        val (controller, service) = start()
        controller.startCommand(0, 1)
        val wl = ShadowPowerManager.getLatestWakeLock()
        assertNotNull("必须持 WakeLock 点亮屏幕", wl)
        assertTrue(wl!!.isHeld)
        val vibrator = service.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        val vib = shadowOf(vibrator)
        org.junit.Assert.assertArrayEquals(longArrayOf(0, 700, 400), vib.pattern)
        assertEquals(0, vib.repeat)
        assertTrue("必须正在震动", vib.isVibrating)
    }

    @Test
    fun autoStop_stopsForegroundAndSelfAtExactly15Minutes() {
        val (controller, service) = start()
        controller.startCommand(0, 1)
        val sh = shadowOf(service)
        idleForSeconds(14 * 60 + 59)
        assertFalse("14:59 还不到自停点", sh.isStoppedBySelf)
        idleForSeconds(2)
        assertTrue("满 15 分钟必须自停", sh.isStoppedBySelf)
        assertTrue("前台状态已撤", sh.isForegroundStopped)
        assertTrue("前台通知要移除", sh.notificationShouldRemoved)
    }

    @Test
    fun restart_resetsAutoStopWindow() {
        val (controller, service) = start()
        controller.startCommand(0, 1)
        idleForSeconds(10 * 60)
        controller.startCommand(0, 2)
        idleForSeconds(10 * 60)
        assertFalse("重新 onStartCommand 后应重新计 15 分钟", shadowOf(service).isStoppedBySelf)
        idleForSeconds(5 * 60 + 1)
        assertTrue("从第二次 start 起满 15 分钟才自停", shadowOf(service).isStoppedBySelf)
    }

    @Test
    fun restart_releasesPreviousWakeLockAndHoldsNewOne() {
        val (controller, service) = start()
        controller.startCommand(0, 1)
        val first = ShadowPowerManager.getLatestWakeLock()!!
        assertTrue(first.isHeld)
        controller.startCommand(0, 2)
        val second = ShadowPowerManager.getLatestWakeLock()!!
        assertFalse("上一轮 WakeLock 必须先放掉，不能泄漏", first.isHeld)
        assertTrue(second.isHeld)
        assertTrue(second !== first)
    }

    @Test
    fun startForegroundFailure_isCaughtLoggedAndStillSchedulesAutoStop() {
        val controller = Robolectric.buildService(AlarmRingService::class.java)
        val service = controller.create().get()
        shadowOf(service).setThrowInStartForeground(SecurityException("fgs denied"))
        val ret = service.onStartCommand(startingIntent(), 0, 1)
        assertEquals(android.app.Service.START_NOT_STICKY, ret)
        assertTrue(
            AlarmLog.read(context).contains("AlarmRingService: startForeground 失败"),
        )
        idleForSeconds(15 * 60 + 1)
        assertTrue("前台失败也不影响自停计时", shadowOf(service).isStoppedBySelf)
    }

    @Test
    fun onDestroy_releasesWakeLockCancelsVibrationAndAutoStopTimer() {
        val (controller, service) = start()
        controller.startCommand(0, 1)
        val wl = ShadowPowerManager.getLatestWakeLock()!!
        val vibrator = service.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        controller.destroy()
        assertFalse("销毁时必须释放 WakeLock", wl.isHeld)
        assertTrue("销毁时停止震动", shadowOf(vibrator).isCancelled)
        idleForSeconds(16 * 60)
        assertFalse("销毁后不得再触发自停", shadowOf(service).isStoppedBySelf)
    }

    @Test
    fun buildNotification_directlyProducesSameAlarmStructure() {
        val controller = Robolectric.buildService(AlarmRingService::class.java, startingIntent())
        val service = controller.create().get()
        val n = service.buildNotification("自定义", "说明文本")
        assertEquals("alarm_ring", n.channelId)
        assertEquals(Notification.CATEGORY_ALARM, n.category)
        assertEquals("自定义", n.extras.getCharSequence(Notification.EXTRA_TITLE)?.toString())
        assertEquals("说明文本", n.extras.getCharSequence(Notification.EXTRA_TEXT)?.toString())
        assertNotNull(n.fullScreenIntent)
    }
}

/** 每个用例前清空震动器 shadow 状态（静态，跨用例复用同一沙箱）。 */
internal object ShadowVibratorReset {
    fun reset() {
        org.robolectric.shadows.ShadowVibrator.reset()
    }
}
