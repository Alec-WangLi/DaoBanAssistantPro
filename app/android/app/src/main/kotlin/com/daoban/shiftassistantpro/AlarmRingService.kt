package com.daoban.shiftassistantpro

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.IBinder
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator

/**
 * 前台服务：闹钟到点时循环播放铃声 + 震动，并显示一条前台通知。
 *
 * 前台服务不受「后台启动 Activity」限制，也不受通知声音静音影响，
 * 是国产 ROM 上闹钟能稳定响铃的关键。
 */
class AlarmRingService : Service() {
    private var playback: AlarmSound.Playback? = null
    private var vibrator: Vibrator? = null
    private var wakeLock: PowerManager.WakeLock? = null

    /**
     * 响铃多久没人管就自己停。
     *
     * 15 分钟是**拍的**（不是量出来的）：够把人叫醒又赖一会儿床；再长，人不在就是
     * 白耗电 + 一直占着前台服务、震动与 WakeLock。参考 iOS 的响铃上限也是这个量级。
     */
    private val autoStopMs = 15 * 60 * 1000L

    private val autoStopHandler = Handler(Looper.getMainLooper())
    private val autoStopRunnable = Runnable { autoStop() }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val id = intent?.getIntExtra("id", -1) ?: -1
        val label = intent?.getStringExtra("label") ?: getString(R.string.alarm_default_label)
        val detail = intent?.getStringExtra("detail")
        val uriStr = intent?.getStringExtra("uri")
        // 设备能力那串由 `AlarmReceiver` 每进程带一次（这里再带就重复了）。
        AlarmLog.diagnostic(
            this,
            "AlarmRingService.onStartCommand: id=$id label=$label"
        )
        try {
            startForeground(1, buildNotification(label, detail))
            AlarmLog.diagnostic(
                this,
                "AlarmRingService: 前台通知已建（fullScreenIntent + CATEGORY_ALARM）"
            )
        } catch (t: Throwable) {
            // Android 14+ 的 FGS 类型校验、后台启动限制都在这里炸。**从前没有
            // try**：抛出去就是服务没起来、一声不响 —— 而这条 error 是「收到了
            // 闹钟却没响」唯一能落盘的证据。
            AlarmLog.error(
                this,
                "AlarmRingService: startForeground 失败: ${t.javaClass.name}: ${t.message}"
            )
        }
        wakeScreen()
        startSound(uriStr)
        // **重新计时**：每次 onStartCommand 都排一次。`onStartCommand` 会因为
        // 「再睡一会」（重新排定后又响）与重复的 startService 再进来，那时要的是一个
        // **新的**窗口，不是接上一轮的剩余时间。
        autoStopHandler.removeCallbacks(autoStopRunnable)
        autoStopHandler.postDelayed(autoStopRunnable, autoStopMs)
        AlarmLog.info(this, "AlarmRingService: ${autoStopMs / 1000} 秒后自动停止")
        return START_NOT_STICKY
    }

    /**
     * 超时自停。**走的是与用户手动关闭完全相同的那条拆除路径**：
     * `MainActivity.onAlarmAutoStopped()`（撤 `setShowWhenLocked`/`setTurnScreenOn`
     * + 让 Dart 收掉响铃界面）、撤通知、`stopSelf()` → `onDestroy` 停声/停震/放锁。
     *
     * ⚠️ `exitLockScreenMode()` **绝不能省**：那两个标志是只进不出的，不撤就等于把
     * 「锁屏下能直接操作 App」那个洞重新打开（v0.8.0 修过一次）。
     */
    private fun autoStop() {
        AlarmLog.info(this, "AlarmRingService: 到时无人关闭，自动停止响铃")
        try {
            MainActivity.onAlarmAutoStopped()
        } catch (e: Exception) {
            AlarmLog.error(this, "AlarmRingService: 自停回调失败: ${e.message}")
        }
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun startSound(uriStr: String?) {
        // **先把上一轮停干净**：`onStartCommand` 会因为「再睡一会」（重新排定后
        // 又响）与重复的 startService 再进来。从前这里直接覆盖 `player` ——
        // 上一次的播放器没人 release，会一直响下去（加了渐响之后还会多一条
        // 对着旧播放器跑的 ramp）。先停旧的，新的才是唯一在响的那一个。
        playback?.stop()
        playback = null
        // 音源挑选与「自选铃声坏了回落内置」都在 AlarmSound 里（两条响铃链路共用）。
        playback = AlarmSound.start(this, uriStr)
        try {
            val v = getSystemService(VIBRATOR_SERVICE) as Vibrator
            vibrator = v
            v.vibrate(VibrationEffect.createWaveform(longArrayOf(0, 700, 400), 0))
        } catch (_: Exception) {
        }
    }

    /** 点亮屏幕：锁屏/息屏时闹钟到点也能看到全屏关闭界面。 */
    @Suppress("DEPRECATION")
    private fun wakeScreen() {
        try {
            // **先放掉上一轮那把**：两条闹钟在 15 分钟窗口内先后到点会进同一个
            // Service 实例，从前直接把新锁赋给 `wakeLock`，第一把就成了孤儿 ——
            // 要等它自己的 16 分钟超时才到期，用户关掉第二条响铃后屏幕还亮着。
            // ⚠️ **不能写成 `if (isHeld) return`**：每次 `onStartCommand` 都必须拿到
            // 一个**比 `autoStopMs` 更长的新窗口**（理由见下面那段注释），提前 return
            // 会让「仅震动」档重新出现「一直震」。
            wakeLock?.let { if (it.isHeld) it.release() }
            wakeLock = null
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            val wl = pm.newWakeLock(
                PowerManager.FULL_WAKE_LOCK
                    or PowerManager.ACQUIRE_CAUSES_WAKEUP
                    or PowerManager.ON_AFTER_RELEASE,
                "shiftassistant:alarm_ring"
            )
            // ⚠️ **超时必须长过 `autoStopMs`**：原来写死 10 分钟，而自停是 15 分钟 ——
            // 「仅震动」那一档没有音频在放，锁一掉 CPU 就可能睡下去，那个
            // `postDelayed(autoStopMs)` 要等到**下一次有人唤醒设备**才跑，于是闹钟
            // 会一直震下去 —— 正好是自停要治的那件事。多给一分钟余量，
            // 真正的释放仍然在 `onDestroy`（用户手动关闭那条路照样立刻放）。
            wl.acquire(autoStopMs + 60_000L)
            wakeLock = wl
            AlarmLog.info(
                this,
                "AlarmRingService: WakeLock 已获取(FULL_WAKE_LOCK+ACQUIRE_CAUSES_WAKEUP)"
            )
        } catch (e: Exception) {
            AlarmLog.error(
                this,
                "AlarmRingService: WakeLock 获取失败: ${e.javaClass.name}: ${e.message}"
            )
        }
    }

    internal fun buildNotification(label: String, detail: String?): Notification {
        val channelId = "alarm_ring"
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channel = NotificationChannel(
            channelId, getString(R.string.alarm_channel_name), NotificationManager.IMPORTANCE_HIGH
        )
        channel.setSound(null, null)
        nm.createNotificationChannel(channel)

        val launch = Intent(this, MainActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
            putExtra("alarm_label", label)
            // 点通知回到响铃界面时也要带上说明（自定义闹钟的重复规则 / 待办的时间），
            // 与 AlarmReceiver 直接拉起的那条一致 —— 从前只带了 label，从通知点进
            // 响铃界面会少一行。
            putExtra("alarm_detail", detail)
        }
        // 内容点击：回到响铃界面
        val pi = PendingIntent.getActivity(
            this, 0, launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        // 全屏通知：锁屏/息屏时自动弹出全屏关闭界面（requestCode 与上面区分开）
        val fullScreenPi = PendingIntent.getActivity(
            this, 1, launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = Notification.Builder(this, channelId)
            .setSmallIcon(getDrawableId("ic_notification"))
            .setContentTitle(label)
            // 待办的联动闹钟 / 多轨合并的班次闹钟会带说明（「9月15日 周二 · 14:30」、
            // 「方案A · 白班 / 方案B · 夜班」），用 BigTextStyle 让说明在拉开的通知里
            // 完整可读，而不是被单行 contentText 截成省略号。
            .setContentText(detail ?: getString(R.string.alarm_ring_fallback))
            .setStyle(Notification.BigTextStyle().bigText(detail ?: getString(R.string.alarm_ring_fallback)))
            .setContentIntent(pi)
            .setFullScreenIntent(fullScreenPi, true)
            .setCategory(Notification.CATEGORY_ALARM)
            .setOngoing(true)
            .setAutoCancel(false)
        return builder.build()
    }

    private fun getDrawableId(name: String): Int =
        resources.getIdentifier(name, "drawable", packageName)

    override fun onDestroy() {
        // 先把定时器摘掉：服务已经被用户关掉之后再触发一次自停，会去动一个已经
        // 停掉的响铃（轻则多一条日志，重则把用户刚打开的那层界面收掉）。
        autoStopHandler.removeCallbacks(autoStopRunnable)
        // 走 Playback.stop：它会先摘掉渐响计时器再释放播放器。
        playback?.stop()
        playback = null
        try {
            vibrator?.cancel()
        } catch (_: Exception) {
        }
        vibrator = null
        try {
            wakeLock?.release()
        } catch (_: Exception) {
        }
        wakeLock = null
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
