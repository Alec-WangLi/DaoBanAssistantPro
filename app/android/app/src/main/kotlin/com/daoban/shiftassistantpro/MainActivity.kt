package com.daoban.shiftassistantpro

import android.Manifest
import android.app.ActivityManager
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import java.io.File
import java.io.IOException
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        /** 由原生闹钟拉起时待处理的闹钟标签（Flutter 启动后读取）。 */
        var pendingAlarmLabel: String? = null

        /**
         * 与 [pendingAlarmLabel] 配套的说明（标题下面那行）。班次/自定义闹钟为空，
         * 待办的联动闹钟会带上「9月15日 周二 · 14:30」这样一行。
         */
        var pendingAlarmDetail: String? = null

        /**
         * 由待办提醒的通知冷启动拉起时待处理的待办 id（Flutter 启动后读取）。
         * -1 = 没有。热启动不走这里，直接推 `onTodoTapped` 给已经在跑的 Dart。
         */
        var pendingTodoId: Int = -1

        /**
         * 冷启动由小组件拉起时待处理的「要跳到哪天」（`LocalDate.toEpochDay()`）。
         * -1 = 没有。热启动不走这里，直接推 `onWidgetDayTapped` 给已经在跑的 Dart
         * —— 与上面 `pendingTodoId` 完全同一套分界，理由见 `handleAlarmIntent`。
         */
        var pendingWidgetDay: Int = -1

        /**
         * 当前活着的 Activity。只为**响铃超时自停**服务 —— 见 [onAlarmAutoStopped]。
         *
         * 用同进程的静态引用而不是「发个 Intent 把它拉起来」：拉 Activity 正是
         * MIUI「后台弹出界面」不开时会**静默拒绝**的那件事，而自停要干的恰恰是在
         * 那条路走不通时收尾。同进程直接调，不经过系统那一层。
         */
        @Volatile
        private var instance: MainActivity? = null

        /**
         * 响铃超时自停：`AlarmRingService` 到点后回来收尾。
         *
         * 做的是与用户手动关闭**完全相同**的两件事 —— 撤锁屏标志
         * （`setShowWhenLocked`/`setTurnScreenOn` 是只进不出的，不撤就等于把
         * 「锁屏下能直接操作 App」那个洞重新打开，v0.8.0 修过一次），
         * 并让 Dart 把那层响铃界面收掉。
         *
         * Activity 已经没了就什么都不做：没有界面要收、也没有锁屏标志要撤。
         */
        fun onAlarmAutoStopped() {
            val a = instance ?: return
            a.runOnUiThread {
                a.exitLockScreenMode()
                a.flutterChannel?.invokeMethod("onAlarmAutoStopped", null)
                AlarmLog.info(a, "MainActivity: 响铃自停 —— 已撤锁屏标志并通知 Dart 收界面")
            }
        }

        /** 自选铃声请求码 —— 与插件占用的请求码区分开。 */
        private const val REQ_PICK_RINGTONE = 40071
        private const val REQ_SAVE_BACKUP = 40072
        private const val REQ_PICK_BACKUP = 40073

        /** 存相册的存储权限请求（只有 API 26–28 会用到，见 `saveImageToGallery`）。 */
        private const val REQ_SAVE_IMAGE_PERMISSION = 40074

        /** 自选铃声在私有目录里的子目录名（`filesDir/ringtone/`）。 */
        const val RINGTONE_DIR = "ringtone"

        /**
         * 自选铃声的文件大小上限。铃声要整个复制进私有目录，用户误选一个几百 MB
         * 的整轨音频会白白占掉存储、还拖慢那次选择；给个上限并在界面上说清楚。
         */
        private const val MAX_RINGTONE_BYTES = 32L * 1024 * 1024
        private const val MAX_BACKUP_BYTES = 200L * 1024 * 1024
    }

    private val settingsChannel = "com.daoban.shiftassistantpro/settings"

    /**
     * 触觉专用通道。与 settings 分开，是因为它有自己的原生实现
     * （`Haptics.kt`）与一条测试侧的回落链（见 `lib/core/haptics.dart`）。
     */
    private val hapticsChannel = "com.daoban.shiftassistantpro/haptics"
    private var flutterChannel: MethodChannel? = null
    private var playingRingtone: android.media.Ringtone? = null
    private var alarmPlayer: AlarmSound.Playback? = null
    private var alarmVibrator: Vibrator? = null

    /** 等文件选择器回来的那个 Flutter 回调（同一时刻只允许一个）。 */
    private var pendingRingtoneResult: MethodChannel.Result? = null
    private var pendingSaveBackupResult: MethodChannel.Result? = null
    private var pendingSaveBackupSource: String? = null
    private var pendingPickBackupResult: MethodChannel.Result? = null

    /**
     * 等存储权限（`WRITE_EXTERNAL_STORAGE`）回来才继续的「存相册」请求（API 26–28）。
     * 权限回调里把字节写进 MediaStore 并把结果回给 Dart —— 照 [pendingSaveBackupResult]
     * 的模式，同一时刻只挂一个。
     */
    private var pendingSaveImageResult: MethodChannel.Result? = null
    private var pendingSaveImageBytes: ByteArray? = null
    private var pendingSaveImageName: String? = null
    private var pendingSaveImageMime: String? = null

    /**
     * App 活着时收系统深浅色切换。
     *
     * 这是 API < 31（没有 `setColorInt`）与「宿主不重新应用 RemoteViews」时的兜底；
     * manifest 那条在 Android 8+ 的隐式广播限制下收不到，已删。
     */
    private var themeReceiver: BroadcastReceiver? = null

    private fun registerThemeReceiver() {
        val r = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                AlarmLog.info(context, "MainActivity: 运行时收到 ${intent.action}")
                ShiftWidgets.refreshAll(context)
            }
        }
        try {
            ContextCompat.registerReceiver(
                this,
                r,
                IntentFilter(Intent.ACTION_CONFIGURATION_CHANGED),
                ContextCompat.RECEIVER_NOT_EXPORTED,
            )
            themeReceiver = r
        } catch (e: Exception) {
            AlarmLog.error(this, "MainActivity: 主题探针注册失败: ${e.message}")
        }
    }

    override fun onDestroy() {
        // 权限弹窗还挂着时 Activity 被销毁：回调永远不会来，先把等待中的「存相册」
        // 请求明确回错再清空 —— 否则 Dart 侧的 Future 一直悬挂，而且这 4 个字段
        // 一直占着，之后每次存相册都会被「已有存相册在等待权限」挡掉。
        pendingSaveImageResult?.error("SAVE_IMAGE_FAILED", "Activity 已销毁", null)
        pendingSaveImageResult = null
        pendingSaveImageBytes = null
        pendingSaveImageName = null
        pendingSaveImageMime = null
        // 响铃自停靠这个引用回来撤锁屏标志：Activity 没了就把它清掉，别让它挂着一个
        // 已经销毁的 Activity（那会把整个 Activity 泄漏到进程结束）。
        instance = null
        themeReceiver?.let { r ->
            try {
                unregisterReceiver(r)
            } catch (_: Exception) {
            }
            themeReceiver = null
        }
        super.onDestroy()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        // **取证必须排在所有重排之前**（v0.13.22）：Dart 那边一起来就会
        // `reschedule`，把清单里已经过期的那一条当成陈旧记录撤掉 —— 实测进程起来
        // 约 180ms 就发生。之后系统里到底有没有那条闹钟，就再也看不出来了。
        // 两行都只读、只落盘，不影响任何功能。
        val bootAt = System.currentTimeMillis()
        runCatching { AlarmLog.diagnostic(this, AlarmScheduler.startupSnapshot(this, bootAt)) }
        runCatching { AlarmLog.diagnostic(this, AlarmScheduler.lastExitDigest(this)) }
        // 关键：必须在 setContentView（super.onCreate 内部）之前设置，锁屏冷启动才能点亮屏幕并显示
        applyShowWhenLocked(intent)
        super.onCreate(savedInstanceState)
        instance = this
        // **进程启动一行**：用户贴日志时，这一行给出「哪个版本、什么机型、几项权限
        // 开没开」。设备那串每进程只带一次（与 `AlarmReceiver` 共用同一个 key）——
        // 否则闹钟先响、Activity 后起，同一份日志里就有两条 200 字设备信息
        // （2026-11-22 反馈：4 行日志 3 行是设备信息）。
        val state = AlarmLog.deviceStateOnce(this, "device-state")
        AlarmLog.diagnostic(
            this,
            "进程启动：v${versionName()}" + (if (state.isEmpty()) "" else " $state"),
        )
        handleAlarmIntent(intent)
        handleWidgetIntent(intent)
        registerThemeReceiver()
        // 捕获原生未处理异常（含闹钟 receiver 触发时的崩溃），写入日志文件
        val default = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, throwable ->
            try {
                appendLog(
                    "NATIVE CRASH: ${throwable.javaClass.name}: ${throwable.message}\n" +
                        throwable.stackTraceToString()
                )
            } catch (_: Exception) {
            }
            default?.uncaughtException(thread, throwable)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleAlarmIntent(intent)
        handleWidgetIntent(intent)
    }

    private fun applyShowWhenLocked(intent: Intent?) {
        val label = intent?.getStringExtra("alarm_label")
        if (label != null && Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
            AlarmLog.info(this, "MainActivity: (onCreate 前) 已 setShowWhenLocked+setTurnScreenOn")
        }
    }

    /**
     * 撤掉「盖在锁屏上」的状态 —— 与 [applyShowWhenLocked] 成对。
     *
     * `setShowWhenLocked(true)` 是**只进不出**的：不显式关掉，这个 Activity 会一直
     * 处于「可以盖在锁屏上」的状态，直到进程被杀。后果是用户关掉响铃界面之后，露
     * 出来的是 **App 主界面**、锁屏回不来 —— 真人测试反馈，这也意味着锁屏下能直接
     * 看到并操作 App 内容。
     *
     * 响铃一停就撤掉这两个标志，系统会把锁屏盖回来，正好是「关掉响铃 → 回到锁屏」。
     */
    private fun exitLockScreenMode() {
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(false)
            setTurnScreenOn(false)
            AlarmLog.info(this, "MainActivity: 已 setShowWhenLocked(false)+setTurnScreenOn(false)")
        }
    }

    /**
     * 小米机型的 App 权限页 —— 「后台弹出界面」「锁屏显示」这两项都在那里。
     *
     * 这不是标准 Android 权限：MIUI 的 `ActivityStarterImpl` 会**静默**拒绝从后台
     * 拉起 Activity（logcat 里只有一行 `MIUILOG- Permission Denied Activity`），
     * 表现就是闹钟只响、不弹界面。它没有公开 API，状态也读不到，只能把用户送到
     * 这个页面自己开。
     */
    private fun miuiPermissionEditor(): Intent =
        Intent("miui.intent.action.APP_PERM_EDITOR").apply {
            putExtra("extra_pkgname", packageName)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }

    /** 这台机器上有没有那个页面（非小米机型解析不到）。 */
    private fun miuiPermissionPageAvailable(): Boolean = try {
        if (Build.VERSION.SDK_INT >= 33) {
            packageManager.resolveActivity(
                miuiPermissionEditor(), PackageManager.ResolveInfoFlags.of(0L)
            ) != null
        } else {
            @Suppress("DEPRECATION")
            (packageManager.resolveActivity(miuiPermissionEditor(), 0) != null)
        }
    } catch (_: Exception) {
        false
    }

    /**
     * 三星「设备维护 → 电池 → 后台使用限制」那一页。
     *
     * 它管着「睡眠应用 / 深度休眠应用」两份名单：进了名单的 App，**系统会把它
     * 已排好的闹钟一起取消**，表现是「几天偶尔漏响一次」。One UI 8.5 / Android 16
     * 上仍然没有公开的查询接口，只能把用户送过去。
     *
     * 两个包名都试：新机型是 `com.samsung.android.lool`，老机型（One UI 早期）
     * 是 `com.samsung.android.sm`，两个都解析不到就不是三星，界面不显示这一行。
     */
    private fun samsungBatteryPage(): Intent? = resolveFirst(
        listOf(
            "com.samsung.android.lool" to "com.samsung.android.sm.ui.battery.BatteryActivity",
            "com.samsung.android.sm" to "com.samsung.android.sm.ui.battery.BatteryActivity"
        )
    )

    /**
     * 一加 / OPPO（ColorOS / OxygenOS）的「自启动管理」页。
     *
     * **为什么要有这一行**：2026-11-25 一位一加 PLK110（Android 16）用户连着两天
     * 「某条班次闹钟没响」。日志能证明闹钟在 08:00:03 与 08:18:46 各排了一次、
     * 0 失败，落盘清单里活到 10:06，而那一刻 `AlarmReceiver.onReceive` 一个字都
     * 没有 —— 进程在整个时间窗里一次都没起来。这一档在 ColorOS 上对应「自启动 /
     * 应用速冻 / 睡眠待机优化」，进程起不来时**广播照样不投递**，症状与本包一致。
     *
     * 组件名换过好几轮（ColorOS 7 → 12 → OxygenOS 16），逐个试；都解析不到就返回
     * null：界面不显示这一行，调用方落回系统「应用信息」页。
     */
    private fun colorOsStartupPage(): Intent? = resolveFirst(
        listOf(
            "com.coloros.safecenter" to
                "com.coloros.safecenter.permission.startup.StartupAppListActivity",
            "com.coloros.safecenter" to
                "com.coloros.safecenter.startupapp.StartupAppListActivity",
            "com.oplus.safecenter" to
                "com.oplus.safecenter.permission.startup.StartupAppListActivity",
            "com.oplus.safecenter" to
                "com.oplus.safecenter.startupapp.StartupAppListActivity",
            // 自启动页在个别版本上并入「耗电管理」，退一步也能到那儿。
            "com.coloros.oppoguardelf" to
                "com.coloros.powermanager.fuelgaue.PowerUsageModelActivity",
            "com.oplus.battery" to
                "com.oplus.powermanager.fuelgaue.PowerUsageModelActivity"
        )
    )

    /** 逐个试 `包名 + 组件名`，第一个解析得到的返回；都不会返回 null。 */
    private fun resolveFirst(candidates: List<Pair<String, String>>): Intent? {
        for ((pkg, cls) in candidates) {
            val i = Intent().apply {
                component = ComponentName(pkg, cls)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            val found = try {
                if (Build.VERSION.SDK_INT >= 33) {
                    packageManager.resolveActivity(
                        i, PackageManager.ResolveInfoFlags.of(0L)
                    ) != null
                } else {
                    @Suppress("DEPRECATION")
                    (packageManager.resolveActivity(i, 0) != null)
                }
            } catch (_: Exception) {
                false
            }
            if (found) return i
        }
        return null
    }

    private fun handleAlarmIntent(intent: Intent?) {
        val label = intent?.getStringExtra("alarm_label")
        val detail = intent?.getStringExtra("alarm_detail")
        AlarmLog.info(
            this,
            "MainActivity.handleAlarmIntent: label=$label, ${AlarmLog.deviceState(this)}"
        )
        if (label != null) {
            // **只有 Dart 还没就绪（冷启动）时才暂存**，由它 init 时来取；热启动直接
            // 推过去就行。以前这里是无条件暂存的，而清空只发生在 `getPendingAlarm`
            // —— Dart 每次引擎启动只调那一次。于是热启动留下的值没人清：界面销毁重建
            // 时 Dart 会把这枚**陈旧的**值当成新闹钟读出来，再弹一次响铃界面，而且
            // 没有声音（根本没有闹钟在响）。与下面 todo_id 那段同一套写法。
            if (flutterChannel == null) {
                pendingAlarmLabel = label
                pendingAlarmDetail = detail
            }
            if (Build.VERSION.SDK_INT >= 27) {
                setShowWhenLocked(true)
                setTurnScreenOn(true)
                AlarmLog.info(this, "MainActivity: 已 setShowWhenLocked(true)+setTurnScreenOn(true)")
            }
            AlarmLog.info(this, "MainActivity: invokeMethod(onAlarmFired, $label)")
            // 两张牌一起给：响铃界面除了标题还要显示说明（待办的联动闹钟靠它
            // 交代「什么事、几点」）。
            flutterChannel?.invokeMethod(
                "onAlarmFired", mapOf("label" to label, "detail" to detail)
            )
        }

        // 待办提醒的通知被点开：冷启动时 Dart 还没就绪，先记下来由它 `init` 时取；
        // 热启动时 Dart 已经在跑，直接推给它（与闹钟的 onAlarmFired 同一套）。
        val todoId = intent?.getIntExtra("todo_id", -1) ?: -1
        if (todoId >= 0) {
            AlarmLog.info(this, "MainActivity: 收到待办提醒点击 todo_id=$todoId")
            if (flutterChannel == null) {
                pendingTodoId = todoId
            } else {
                flutterChannel?.invokeMethod("onTodoTapped", todoId)
            }
        }
    }

    private fun handleWidgetIntent(intent: Intent?) {
        // 小组件某一天那一格带过来的日期。单元是「自 epoch 的天数」，与 Dart 的
        // `dayNumber()` 同口径 —— 不传毫秒，省得两边为时区各算一遍。
        val day = intent?.getIntExtra("widget_day", -1) ?: -1
        if (day < 0) return
        AlarmLog.info(this, "MainActivity: 小组件点击 day=$day")
        if (flutterChannel == null) {
            pendingWidgetDay = day
        } else {
            flutterChannel?.invokeMethod("onWidgetDayTapped", day)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, settingsChannel)
        flutterChannel = channel

        // 触觉：Dart 侧 `core/haptics.dart` 的三档语义 → 设备自己调好的
        // 预定义效果（CLICK / HEAVY_CLICK）。为什么不用 Flutter 自带的
        // `HapticFeedback.*`，见 Haptics.kt 的文件头。
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            hapticsChannel,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "play" -> {
                    val decor = window?.decorView
                    if (decor != null) {
                        Haptics.play(decor, call.arguments as? String ?: Haptics.SELECT)
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        // 把振动能力写进「查看日志」：认不认预定义效果 / 有没有原语 / 走哪一档。
        // 换品牌排查「为什么不震 / 手感不对」时，这一行就是答案。
        Haptics.logCapabilities(this)

        channel
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openAppSettings" -> {
                        try {
                            startActivity(
                                Intent(
                                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    Uri.parse("package:$packageName")
                                )
                            )
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("OPEN_SETTINGS_FAILED", e.message, null)
                        }
                    }
                    "checkMiuiPermissionPage" -> {
                        result.success(miuiPermissionPageAvailable())
                    }
                    "openMiuiPermissionPage" -> {
                        try {
                            startActivity(miuiPermissionEditor())
                            result.success(true)
                        } catch (e: Exception) {
                            // 解析得到不等于打得开（个别 ROM 会拦），失败让 Dart 侧
                            // 落回系统「应用信息」页，至少用户能自己翻到权限那一栏。
                            AlarmLog.error(
                                this,
                                "打开小米权限页失败: ${e.javaClass.name}: ${e.message}"
                            )
                            result.success(false)
                        }
                    }
                    "checkSamsungBatteryPage" -> {
                        result.success(samsungBatteryPage() != null)
                    }
                    "openSamsungBatteryPage" -> {
                        try {
                            val i = samsungBatteryPage()
                            if (i == null) {
                                result.success(false)
                            } else {
                                startActivity(i)
                                result.success(true)
                            }
                        } catch (e: Exception) {
                            AlarmLog.error(
                                this,
                                "打开三星电池页失败: ${e.javaClass.name}: ${e.message}"
                            )
                            result.success(false)
                        }
                    }
                    // 一加 / OPPO（ColorOS / OxygenOS）的「自启动管理」页。
                    // 与小米那两项同一个理由：厂商私有页面、没有公开查询接口。
                    // 2026-11-25 一加 PLK110 用户两次「某条闹钟没响」，进程在整个
                    // 时间窗里一次都没起来 —— 最像的就是这一档（自启动 / 后台运行）。
                    "checkColorOsStartupPage" -> {
                        result.success(colorOsStartupPage() != null)
                    }
                    "openColorOsStartupPage" -> {
                        try {
                            val i = colorOsStartupPage()
                            if (i == null) {
                                result.success(false)
                            } else {
                                startActivity(i)
                                result.success(true)
                            }
                        } catch (e: Exception) {
                            AlarmLog.error(
                                this,
                                "打开一加自启动页失败: ${e.javaClass.name}: ${e.message}"
                            )
                            result.success(false)
                        }
                    }
                    "openOverlaySettings" -> {
                        try {
                            startActivity(
                                Intent(
                                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                    Uri.parse("package:$packageName")
                                )
                            )
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("OPEN_OVERLAY_FAILED", e.message, null)
                        }
                    }
                    "checkOverlayPermission" -> {
                        result.success(Settings.canDrawOverlays(this))
                    }
                    "checkBatteryOptimization" -> {
                        try {
                            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                            result.success(pm.isIgnoringBatteryOptimizations(packageName))
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    "checkFullScreenIntentPermission" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= 34) {
                                val nm = getSystemService(NOTIFICATION_SERVICE)
                                        as android.app.NotificationManager
                                result.success(nm.canUseFullScreenIntent())
                            } else {
                                result.success(true)
                            }
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    "openFullScreenIntentSettings" -> {
                        try {
                            startActivity(
                                Intent(
                                    Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                                    Uri.parse("package:$packageName")
                                )
                            )
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("OPEN_FSI_FAILED", e.message, null)
                        }
                    }
                    "requestIgnoreBatteryOptimizations" -> {
                        try {
                            startActivity(
                                Intent(
                                    Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                                    Uri.parse("package:$packageName")
                                )
                            )
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("BATTERY_OPT_FAILED", e.message, null)
                        }
                    }
                    "clearNotificationCache" -> {
                        try {
                            val sp = getSharedPreferences(
                                "scheduled_notifications", MODE_PRIVATE
                            )
                            sp.edit().clear().apply()
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("CLEAR_CACHE_FAILED", e.message, null)
                        }
                    }
                    "appendLog" -> {
                        val msg = call.argument<String>("msg") ?: ""
                        appendLog(msg)
                        result.success(null)
                    }
                    "logInfo" -> {
                        val msg = call.argument<String>("msg") ?: ""
                        logInfo(msg)
                        result.success(null)
                    }
                    "openUrl" -> {
                        try {
                            val url = call.argument<String>("url") ?: ""
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("OPEN_URL_FAILED", e.message, null)
                        }
                    }
                    "saveImageToGallery" -> {
                        // 打赏页的微信收款码存系统相册（MediaStore.Images）：微信经营码
                        // 没有公开的唤起付款页 scheme，只能「扫一扫 → 相册」识别。
                        // 字节由 Dart 侧读 asset 后传过来（约 122 KB，远低于通道上限）。
                        val bytes = call.argument<ByteArray>("bytes")
                        val rawName = call.argument<String>("name") ?: ""
                        val mime = call.argument<String>("mime") ?: "image/png"
                        if (bytes == null || bytes.isEmpty()) {
                            result.error("SAVE_IMAGE_FAILED", "bytes 为空", null)
                        } else if (Build.VERSION.SDK_INT < 29 &&
                            ContextCompat.checkSelfPermission(
                                this, Manifest.permission.WRITE_EXTERNAL_STORAGE
                            ) != PackageManager.PERMISSION_GRANTED
                        ) {
                            // API 26–28 写公共相册要存储权限（29+ 走 scoped storage 不要）。
                            if (pendingSaveImageResult != null) {
                                result.error("SAVE_IMAGE_FAILED", "已有存相册在等待权限", null)
                            } else {
                                pendingSaveImageResult = result
                                pendingSaveImageBytes = bytes
                                pendingSaveImageName = galleryFileName(rawName)
                                pendingSaveImageMime = mime
                                try {
                                    requestPermissions(
                                        arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
                                        REQ_SAVE_IMAGE_PERMISSION
                                    )
                                } catch (e: Exception) {
                                    // requestPermissions 同步抛错时回调不会来：不清空这 4 个
                                    // 字段的话，之后每次点「微信」都只会得到「已有存相册在等待权限」。
                                    pendingSaveImageResult = null
                                    pendingSaveImageBytes = null
                                    pendingSaveImageName = null
                                    pendingSaveImageMime = null
                                    result.error("SAVE_IMAGE_FAILED", e.message, null)
                                }
                            }
                        } else {
                            saveImageToGalleryAsync(
                                bytes, galleryFileName(rawName), mime, result
                            )
                        }
                    }
                    "installApk" -> {
                        try {
                            val path = call.argument<String>("path") ?: ""
                            val file = File(path)
                            val uri = FileProvider.getUriForFile(
                                this, "$packageName.fileprovider", file
                            )
                            val intent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("INSTALL_APK_FAILED", e.message, null)
                        }
                    }
                    "readLog" -> result.success(readLog())
                    "clearLog" -> {
                        clearLog()
                        result.success(null)
                    }
                    // 按天分段的日志（v0.13.20）：清单 + 读某一份。
                    "listLogFiles" -> {
                        try {
                            result.success(AlarmLog.listFiles(this))
                        } catch (e: Exception) {
                            result.error("LIST_LOG_FAILED", e.message, null)
                        }
                    }
                    "readLogFile" -> {
                        val name = call.argument<String>("name") ?: ""
                        result.success(AlarmLog.readFile(this, name))
                    }
                    // 诊断包：设备 / 权限快照与原生落盘清单。
                    "deviceReport" -> result.success(AlarmLog.deviceReport(this))
                    "nativeAlarmStore" -> result.success(AlarmStore.dump(this))
                    "listRingtones" -> {
                        try {
                            // 用 applicationContext 走 RingtoneManager(Context) 构造：
                            // 若传 Activity 会走 managedQuery 注册托管 cursor，本方法结束 close 后，
                            // Activity 重启 requery 时抛 StaleDataException。
                            val manager = RingtoneManager(applicationContext)
                            manager.setType(RingtoneManager.TYPE_ALL)
                            val cursor = manager.cursor
                            val list = ArrayList<Map<String, String>>()
                            if (cursor != null && cursor.moveToFirst()) {
                                do {
                                    val position = cursor.position
                                    val title = cursor.getString(
                                        RingtoneManager.TITLE_COLUMN_INDEX
                                    ) ?: "铃声 $position"
                                    val uri = manager.getRingtoneUri(position).toString()
                                    val map = HashMap<String, String>()
                                    map["title"] = title
                                    map["uri"] = uri
                                    list.add(map)
                                } while (cursor.moveToNext())
                            }
                            cursor?.close()
                            result.success(list)
                        } catch (e: Exception) {
                            result.error("LIST_RINGTONES_FAILED", e.message, null)
                        }
                    }
                    "pickRingtoneFile" -> {
                        // 系统文件选择器（SAF）挑一个音频，选完**复制进应用私有
                        // 目录**再存路径。
                        //
                        // 不直接存选择器给的 `content://` URI：那种授权不持久，
                        // 重启或系统清理后被回收，闹钟到点会读不到 —— 而失败发生
                        // 在响铃那一刻，用户听不到任何错误提示。复制进私有目录就
                        // 没有这个问题，也不需要申请任何存储权限。
                        //
                        // **用 ACTION_GET_CONTENT 而不是 ACTION_OPEN_DOCUMENT**
                        // （2026-11-15 改）：我们要的是「导入一份副本」，不是长期
                        // 持有一个文档 —— 持久授权用不上，而 GET_CONTENT 是各厂商
                        // 文件管理器实现得最全的那一个。OPEN_DOCUMENT 在个别 OEM
                        // 选择器上回传协议不完整（只填 clipData 不填 data），表现
                        // 就是「选完返回，App 一声不响」。
                        if (pendingRingtoneResult != null) {
                            result.error("PICK_IN_PROGRESS", "已有选择器在等待", null)
                        } else {
                            pendingRingtoneResult = result
                            try {
                                startActivityForResult(
                                    Intent(Intent.ACTION_GET_CONTENT).apply {
                                        addCategory(Intent.CATEGORY_OPENABLE)
                                        type = "audio/*"
                                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                    },
                                    REQ_PICK_RINGTONE
                                )
                            } catch (e: Exception) {
                                pendingRingtoneResult = null
                                result.error("PICK_RINGTONE_FAILED", e.message, null)
                            }
                        }
                    }
                    "importRingtone" -> {
                        // 把**已有的**一个音源 URI 复制进应用私有目录（2026-11-16）。
                        //
                        // 用处：「系统铃声」那一栏列出来的是 `RingtoneManager` 给的
                        // `content://media/...` URI，旧代码直接把它存进 prefs —— 而
                        // 这种 URI 在响铃那一刻（后台服务、没有媒体读取权限）可能
                        // 打不开，表现是「设了铃声，闹钟响的还是内置那声」。改成
                        // 选中就复制一份 `file://`，与「从文件中选择」同一条路。
                        val raw = call.argument<String>("uri") ?: ""
                        if (raw.isEmpty()) {
                            result.error("RINGTONE_UNREADABLE", "缺少 uri", null)
                        } else {
                            Thread {
                                var tooLarge = false
                                val copied = try {
                                    copyRingtoneIntoPrivateDir(Uri.parse(raw))
                                } catch (e: RingtoneTooLargeException) {
                                    tooLarge = true
                                    null
                                }
                                runOnUiThread {
                                    when {
                                        tooLarge -> result.error(
                                            "RINGTONE_TOO_LARGE", "铃声文件太大", null
                                        )
                                        copied == null -> result.error(
                                            "RINGTONE_UNREADABLE", "读不到这条铃声", null
                                        )
                                        else -> result.success(
                                            mapOf("name" to copied.first, "uri" to copied.second)
                                        )
                                    }
                                }
                            }.start()
                        }
                    }
                    "clearRingtoneFile" -> {
                        try {
                            File(filesDir, RINGTONE_DIR).listFiles()?.forEach { it.delete() }
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("CLEAR_RINGTONE_FAILED", e.message, null)
                        }
                    }
                    "saveBackupFile" -> {
                        // Dart 侧先把文件写到缓存目录，这里只负责让用户选保存位置
                        // 并把文件复制过去 —— 大块字节不走 MethodChannel。
                        //
                        // 统计导出（CSV）复用这条通道，只多带一个 `mime` 参数：
                        // 用 text/csv 让文件管理器和 Excel 认得出来。
                        val name = call.argument<String>("name")
                            ?: "shiftassistant-backup.dshbackup"
                        val source = call.argument<String>("sourcePath") ?: ""
                        val mime = call.argument<String>("mime")
                            ?: "application/octet-stream"
                        if (pendingSaveBackupResult != null || pendingPickBackupResult != null) {
                            result.error("BACKUP_PICKER_BUSY", "已有文件选择器在等待", null)
                        } else if (source.isEmpty() || !File(source).exists()) {
                            result.error("BACKUP_SOURCE_MISSING", "备份文件不存在", null)
                        } else {
                            pendingSaveBackupResult = result
                            pendingSaveBackupSource = source
                            try {
                                startActivityForResult(
                                    Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                        addCategory(Intent.CATEGORY_OPENABLE)
                                        type = mime
                                        putExtra(Intent.EXTRA_TITLE, name)
                                    },
                                    REQ_SAVE_BACKUP
                                )
                            } catch (e: Exception) {
                                pendingSaveBackupResult = null
                                pendingSaveBackupSource = null
                                result.error("SAVE_BACKUP_FAILED", e.message, null)
                            }
                        }
                    }
                    "pickBackupFile" -> {
                        if (pendingSaveBackupResult != null || pendingPickBackupResult != null) {
                            result.error("BACKUP_PICKER_BUSY", "已有文件选择器在等待", null)
                        } else {
                            pendingPickBackupResult = result
                            try {
                                startActivityForResult(
                                    Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                        addCategory(Intent.CATEGORY_OPENABLE)
                                        // 自定义扩展名没有标准 MIME，用 */* 让文件管理器
                                        // 能选到它；格式校验在 Dart 侧做。
                                        type = "*/*"
                                    },
                                    REQ_PICK_BACKUP
                                )
                            } catch (e: Exception) {
                                pendingPickBackupResult = null
                                result.error("PICK_BACKUP_FAILED", e.message, null)
                            }
                        }
                    }
                    "restartApp" -> {
                        result.success(null)
                        val launch = packageManager.getLaunchIntentForPackage(packageName)
                        if (launch != null) {
                            // **不要杀进程**：Android 14+ 会把「进程已死 + PendingIntent
                            // 拉起 Activity」判成后台启动并 BAL_BLOCK（真机日志
                            // `Background activity launch blocked`），App 直接消失。
                            // 正确做法是清空任务栈、从当前前台 Activity 启一个新任务：
                            // 旧 Activity 被销毁 → 旧 FlutterEngine 释放 → 新 Activity
                            // 建新引擎 → Dart main() 再跑一遍，导入的库在打开数据库
                            // 之前完成替换。整个过程都在前台，不受 BAL 限制。
                            launch.addFlags(
                                Intent.FLAG_ACTIVITY_NEW_TASK or
                                    Intent.FLAG_ACTIVITY_CLEAR_TASK
                            )
                            startActivity(launch)
                        }
                    }
                    "getVolumeLevels" -> {
                        try {
                            val audio = getSystemService(AUDIO_SERVICE) as AudioManager
                            val map = HashMap<String, Int>()
                            map["alarm"] = audio.getStreamVolume(AudioManager.STREAM_ALARM)
                            map["alarmMax"] =
                                audio.getStreamMaxVolume(AudioManager.STREAM_ALARM)
                            map["notification"] =
                                audio.getStreamVolume(AudioManager.STREAM_NOTIFICATION)
                            map["notificationMax"] =
                                audio.getStreamMaxVolume(AudioManager.STREAM_NOTIFICATION)
                            map["music"] = audio.getStreamVolume(AudioManager.STREAM_MUSIC)
                            map["musicMax"] =
                                audio.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
                            result.success(map)
                        } catch (e: Exception) {
                            result.error("GET_VOLUME_FAILED", e.message, null)
                        }
                    }
                    "playRingtone" -> {
                        try {
                            playingRingtone?.stop()
                            playingRingtone = null
                            val uriStr = call.argument<String>("uri")
                            // 「仅震动」试听：震一下就走。**不能落到下面的
                            // `Uri.parse("vibrateOnly")` 上** —— 那会当成一个坏音源，
                            // 被 RingtoneManager 静默忽略或抛异常，用户按了试听
                            // 什么都不发生，看着就像这个选项坏了。
                            if (uriStr == AlarmSound.VIBRATE_ONLY) {
                                val v = getSystemService(VIBRATOR_SERVICE) as Vibrator
                                v.vibrate(
                                    VibrationEffect.createOneShot(
                                        400, VibrationEffect.DEFAULT_AMPLITUDE
                                    )
                                )
                                result.success(null)
                            } else {
                                val uri = if (uriStr.isNullOrEmpty()) {
                                    Uri.parse(
                                        "android.resource://$packageName/raw/alarm_beep"
                                    )
                                } else {
                                    Uri.parse(uriStr)
                                }
                                val rt = RingtoneManager.getRingtone(this, uri)
                                // 试听走「闹钟音量」，静音/免打扰下也能听到
                                rt.setAudioAttributes(
                                    AudioAttributes.Builder()
                                        .setUsage(AudioAttributes.USAGE_ALARM)
                                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                                        .build()
                                )
                                playingRingtone = rt
                                rt.play()
                                result.success(null)
                            }
                        } catch (e: Exception) {
                            result.error("PLAY_RINGTONE_FAILED", e.message, null)
                        }
                    }
                    "stopRingtone" -> {
                        try {
                            playingRingtone?.stop()
                            playingRingtone = null
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("STOP_RINGTONE_FAILED", e.message, null)
                        }
                    }
                    "startAlarm" -> {
                        try {
                            stopAlarmInternal()
                            // 音源挑选与「自选铃声坏了回落内置」都在 AlarmSound 里
                            // （后台那条链路 AlarmRingService 用的是同一份）。
                            alarmPlayer = AlarmSound.start(
                                this, call.argument<String>("uri")
                            )

                            val v = getSystemService(VIBRATOR_SERVICE) as Vibrator
                            alarmVibrator = v
                            v.vibrate(
                                VibrationEffect.createWaveform(longArrayOf(0, 700, 400), 0)
                            )
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("START_ALARM_FAILED", e.message, null)
                        }
                    }
                    "stopAlarm" -> {
                        stopAlarmInternal()
                        stopService(Intent(this, AlarmRingService::class.java))
                        // 响铃结束，把「盖在锁屏上」一起撤掉：滑块关闭与「再睡一会」
                        // 两条路都走这里，主界面不会留在锁屏上。
                        exitLockScreenMode()
                        result.success(null)
                    }
                    "scheduleNativeAlarm" -> {
                        try {
                            val id = call.argument<Int>("id") ?: 0
                            val millis = call.argument<Long>("millis") ?: 0L
                            val label = call.argument<String>("label") ?: "闹钟"
                            val detail = call.argument<String>("detail")
                            val repeatType = call.argument<Int>("repeatType") ?: 0
                            val hour = call.argument<Int>("hour") ?: 0
                            val minute = call.argument<Int>("minute") ?: 0
                            val weekdays = call.argument<Int>("weekdays") ?: 0
                            val sp = getSharedPreferences(
                                "FlutterSharedPreferences", Context.MODE_PRIVATE
                            )
                            val uri = sp.getString("flutter.ringtoneUri", null)
                            AlarmScheduler.schedule(
                                this, id, millis, label, uri,
                                repeatType, hour, minute, weekdays, detail,
                                longArrayArg(call, "repeatTimes")
                            )
                            // 单条排定（贪睡 / 测试闹钟）也要落盘：用户报「没响」时
                            // 日志里得看得见它什么时候该响、排在了哪个 id 上。
                            AlarmLog.diagnostic(
                                this,
                                "scheduleNativeAlarm: id=$id label=$label " +
                                    "触发 ${AlarmScheduler.formatAt(millis)} " +
                                    "repeatType=$repeatType"
                            )
                            result.success(null)
                        } catch (e: Exception) {
                            AlarmLog.error(this, "scheduleNativeAlarm 失败: ${e.javaClass.name}: ${e.message}")
                            result.error("SCHEDULE_ALARM_FAILED", e.message, null)
                        }
                    }
                    "cancelNativeAlarm" -> {
                        try {
                            val id = call.argument<Int>("id") ?: 0
                            // 走 AlarmScheduler.cancel：排定记录与落盘清单一起撤。
                            // 直接 am.cancel 会在清单里留下一条幽灵闹钟。
                            AlarmScheduler.cancel(this, id)
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("CANCEL_ALARM_FAILED", e.message, null)
                        }
                    }
                    // 一整批重排：**先排、后撤**，一次跨端、一次落盘。
                    // 放后台线程：几百条 `setAlarmClock` + 一次清单写入，主线程上会
                    // 把正播着的响铃界面卡住（冷启动那次就是闹钟刚响的时刻）。
                    "reconcileNativeAlarms" -> {
                        Thread {
                            try {
                                AlarmScheduler.reconcile(
                                    this,
                                    alarmSpecs(call.argument<List<*>>("alarms")),
                                    quietSpecs(call.argument<List<*>>("quiets")),
                                    intArrayArg(call, "cancelIds"),
                                    rangesArg(call.argument<List<*>>("ranges")),
                                )
                                result.success(null)
                            } catch (e: Exception) {
                                AlarmLog.error(
                                    this,
                                    "reconcileNativeAlarms 失败: ${e.javaClass.name}: ${e.message}"
                                )
                                result.error("RECONCILE_FAILED", e.message, null)
                            }
                        }.start()
                    }
                    // 落盘清单里当前记着的全部 id —— Dart 侧据此算差集。读失败回空，
                    // 调用方据此一条都不撤（不知道系统里有什么的时候，盲撤更危险）。
                    "nativeAlarmStoreIds" -> {
                        try {
                            result.success(AlarmStore.allIds(this))
                        } catch (e: Exception) {
                            AlarmLog.error(this, "nativeAlarmStoreIds 失败: ${e.message}")
                            result.success(emptyList<Int>())
                        }
                    }
                    "appendDiagnostic" -> {
                        try {
                            AlarmLog.diagnostic(this, call.argument<String>("msg") ?: "")
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("APPEND_DIAG_FAILED", e.message, null)
                        }
                    }
                    // 一次性历史清扫的标记。留在原生这份 prefs 里：出厂重置会清空
                    // Flutter 那份，而重置之后不需要再盲扫（空库重排的差集已经撤干净）。
                    // 全新安装也直接算「已扫」（AlarmStore.legacySweepDone 会记上标记）：
                    // 没有旧版本残留可清，省掉两万多次系统查询。
                    "legacySweepDone" -> result.success(
                        AlarmStore.legacySweepDone(
                            this, AlarmStore.detectFreshInstall(this)
                        )
                    )
                    "markLegacySweepDone" -> {
                        AlarmStore.markLegacySwept(this)
                        result.success(null)
                    }
                    "cancelAllNativeAlarms" -> {
                        // `keepStore`：升级后的一次性清扫用 —— 只撤系统里的，
                        // **不动落盘清单**。清单留给随后那次整批重排改写：清扫与重排
                        // 之间进程若被杀，清单里还留着旧的一批，开机重排能排回去。
                        val keepStore = call.argument<Boolean>("keepStore") ?: false
                        // 后台线程执行，避免上万次查询 / cancel 卡住主线程（重排时开关动画会卡顿）。
                        // **只查已存在的（FLAG_NO_CREATE）**：盲扫范围里绝大多数 id 从未存在，
                        // 用 FLAG_UPDATE_CURRENT 会为每个 id 新建一条 PendingIntentRecord，
                        // 两段扫描（通知 + 原生）合起来 2 万多枚 —— Android 11（API 30）
                        // 调试包在 BinderProxy.ProxyMap 超 20000 条时直接 AssertionError
                        // 崩进程（`Binder ProxyMap has too many entries`），正式包也会白白
                        // 在 system_server 留一堆记录（`Too many PendingIntent created for uid`）。
                        Thread {
                            try {
                                val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
                                for (id in 0 until 9600) existingNativePendingIntent(id)?.let { am.cancel(it) }
                                for (id in 10000..11000) existingNativePendingIntent(id)?.let { am.cancel(it) }
                                for (id in 99990..100000) existingNativePendingIntent(id)?.let { am.cancel(it) }
                                // 清单一起清空：随后 Dart 会把要留的重新排一遍，
                                // 两份清单因此始终一致。
                                if (!keepStore) AlarmStore.clear(this)
                                result.success(null)
                            } catch (e: Exception) {
                                result.error("CANCEL_ALL_ALARM_FAILED", e.message, null)
                            }
                        }.start()
                    }
                    "cancelAllNotificationAlarms" -> {
                        Thread {
                            try {
                                val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
                                for (id in 0 until 9600) cancelNotificationAlarm(am, id)
                                for (id in 10000..11000) cancelNotificationAlarm(am, id)
                                for (id in 99990..100000) cancelNotificationAlarm(am, id)
                                result.success(null)
                            } catch (e: Exception) {
                                result.error("CANCEL_ALL_NOTIF_ALARM_FAILED", e.message, null)
                            }
                        }.start()
                    }
                    "getPendingAlarm" -> {
                        // 冷启动那次：把标签与说明一起给出去，读完两个都清空。
                        val label = pendingAlarmLabel
                        val detail = pendingAlarmDetail
                        pendingAlarmLabel = null
                        pendingAlarmDetail = null
                        result.success(
                            if (label == null) null
                            else mapOf("label" to label, "detail" to detail)
                        )
                    }
                    "getPendingTodoId" -> {
                        val id = pendingTodoId
                        pendingTodoId = -1
                        result.success(if (id >= 0) id else null)
                    }
                    "widgetPushSnapshot" -> {
                        val json = call.argument<String>("json") ?: ""
                        if (json.isEmpty()) {
                            result.error("BAD_ARGS", "json 缺失", null)
                        } else {
                            // **如实回话**：原来无论成败都 `result.success(true)`，
                            // 于是 Dart 侧拿不到「没写进去」这个事实，重推逻辑形同虚设。
                            // 落盘成没成、刷新有没有抛，两条都算进这个布尔里。
                            val written = WidgetStore.write(this, json)
                            if (!written) {
                                AlarmLog.error(this, "widgetPushSnapshot: 快照落盘失败")
                            }
                            val refreshed = try {
                                ShiftWidgets.refreshAll(this)
                                true
                            } catch (e: Exception) {
                                AlarmLog.error(this, "widgetPushSnapshot: refreshAll 抛了: ${e.message}")
                                false
                            }
                            result.success(written && refreshed)
                        }
                    }
                    "getWidgetLaunchDay" -> {
                        val d = pendingWidgetDay
                        pendingWidgetDay = -1
                        result.success(if (d >= 0) d else null)
                    }
                    "scheduleTodoReminder" -> {
                        try {
                            val id = call.argument<Int>("id") ?: -1
                            val millis = call.argument<Long>("millis") ?: 0L
                            val title = call.argument<String>("title") ?: ""
                            val body = call.argument<String>("body") ?: ""
                            if (id < 0 || title.isEmpty()) {
                                result.error("BAD_ARGS", "id/title 缺失", null)
                            } else {
                                AlarmScheduler.scheduleQuiet(
                                    this, id, millis, title, body,
                                    longArrayArg(call, "repeatTimes")
                                )
                                AlarmLog.info(
                                    this, "scheduleTodoReminder: id=$id, millis=$millis"
                                )
                                result.success(null)
                            }
                        } catch (e: Exception) {
                            result.error("SCHEDULE_TODO_FAILED", e.message, null)
                        }
                    }
                    "cancelAllTodoReminders" -> {
                        // 放后台：现在它按落盘清单逐个撤（几百到几千次 PendingIntent
                        // 操作），再加上一小段旧号段的盲扫兜底 —— 在主线程上会把
                        // 重排时正播着的开关动画卡住。
                        // `keepStore` 同上：一次性清扫只撤系统里的，清单留给重排改写。
                        val keepStore = call.argument<Boolean>("keepStore") ?: false
                        Thread {
                            try {
                                AlarmScheduler.cancelTodoReminders(this, keepStore)
                                result.success(null)
                            } catch (e: Exception) {
                                result.error("CANCEL_TODO_FAILED", e.message, null)
                            }
                        }.start()
                    }
                    "ensureTodoChannel" -> {
                        try {
                            TodoReminderReceiver.ensureChannel(
                                this, call.argument<String>("name")
                            )
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("ENSURE_CHANNEL_FAILED", e.message, null)
                        }
                    }
                    "getTotalRamBytes" -> {
                        try {
                            val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
                            val mi = ActivityManager.MemoryInfo()
                            am.getMemoryInfo(mi)
                            result.success(mi.totalMem)
                        } catch (e: Exception) {
                            result.success(-1L)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    // -----------------------------------------------------------------------
    // 自选铃声：系统文件选择器 → 复制进私有目录
    // -----------------------------------------------------------------------

    /**
     * 权限回调（目前只有 API 26–28 存相册要的 `WRITE_EXTERNAL_STORAGE`）。
     * **必须调 super**：插件的权限回调也走这里转发（与 [onActivityResult] 同一个理由）。
     */
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQ_SAVE_IMAGE_PERMISSION) return
        val result = pendingSaveImageResult
        val bytes = pendingSaveImageBytes
        val name = pendingSaveImageName ?: GALLERY_DEFAULT_NAME
        val mime = pendingSaveImageMime ?: "image/png"
        pendingSaveImageResult = null
        pendingSaveImageBytes = null
        pendingSaveImageName = null
        pendingSaveImageMime = null
        if (result == null || bytes == null) {
            result?.error("SAVE_IMAGE_FAILED", "缺少待写入的图片", null)
            return
        }
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (!granted) {
            result.error("SAVE_IMAGE_FAILED", "没有存储权限", null)
            return
        }
        saveImageToGalleryAsync(bytes, name, mime, result)
    }

    /**
     * 文件选择器回来。[FlutterActivity] 是 `android.app.Activity`（不是
     * `ComponentActivity`），所以用不了 `registerForActivityResult`，只能走
     * `startActivityForResult` + 这个回调。
     *
     * **必须调 super**：插件的 onActivityResult 也走这里转发（通知权限、
     * 精确闹钟授权都要），漏掉会让那些插件的授权流程收不到结果。
     */
    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_SAVE_BACKUP) {
            handleSaveBackupResult(resultCode, data)
            return
        }
        if (requestCode == REQ_PICK_BACKUP) {
            handlePickBackupResult(resultCode, data)
            return
        }
        if (requestCode != REQ_PICK_RINGTONE) return
        val result = pendingRingtoneResult
        pendingRingtoneResult = null
        // 「用户按返回取消了」与「选了但没给 URI」**必须分开**（2026-11-15）。
        // 以前两者都走 `success(null)` → Dart 静默返回，界面上**一声不响** ——
        // 真机反馈就是「选完返回，铃声没出现」，日志里也什么都没有。
        if (resultCode != RESULT_OK) {
            AlarmLog.diagnostic(this, "ringtone pick: 用户取消（code=$resultCode）")
            result?.success(null)
            return
        }
        val uri = resolvePickedUri(data)
        if (uri == null) {
            // 各家文件管理器的回传方式不一致：标准是 data.data，多选语义的选择器
            // （真机视频里那台就是「已选择 1 项 / 选择」）常见只填 clipData。
            AlarmLog.error(
                this,
                "ringtone pick: 拿到 RESULT_OK 但没有 URI（${describePickIntent(data)}）"
            )
            result?.error("PICK_NO_URI", "选择器没有返回文件", null)
            return
        }
        // **必须落盘**（`diagnostic` 而不是 `info`）：报障时用户能给的只有
        // 「查看日志」里那一份，`info` 只进 Logcat —— 2026-11-15 那次就是因为
        // 这一行没落盘，用户贴来的日志里看不到任何 pick 记录，无从判断。
        AlarmLog.diagnostic(
            this,
            "ringtone pick: ${uri.scheme}://${uri.authority}（${describePickIntent(data)}）"
        )
        // 复制是磁盘 I/O（一个音频文件可能十几 MB），放后台线程，拷完回主线程。
        Thread {
            var tooLarge = false
            val copied = try {
                copyRingtoneIntoPrivateDir(uri)
            } catch (e: RingtoneTooLargeException) {
                tooLarge = true
                null
            }
            runOnUiThread {
                // 错误码分开给：文件太大要在界面上说清是「太大」而不是「失败」，
                // 否则用户只会反复重试同一个文件。
                when {
                    tooLarge -> result?.error(
                        "RINGTONE_TOO_LARGE", "铃声文件太大", null
                    )
                    copied == null -> result?.error(
                        "COPY_RINGTONE_FAILED", "复制铃声文件失败", null
                    )
                    else -> result?.success(
                        mapOf("name" to copied.first, "uri" to copied.second)
                    )
                }
            }
        }.start()
    }

    private fun handleSaveBackupResult(resultCode: Int, data: Intent?) {
        val result = pendingSaveBackupResult
        val sourcePath = pendingSaveBackupSource
        pendingSaveBackupResult = null
        pendingSaveBackupSource = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null || sourcePath == null) {
            result?.success(null)
            return
        }
        Thread {
            val ok = try {
                contentResolver.openOutputStream(uri)?.use { out ->
                    File(sourcePath).inputStream().use { input -> input.copyTo(out) }
                } != null
            } catch (e: Exception) {
                AlarmLog.error(this, "backup: 写入失败 ${e.javaClass.name}: ${e.message}")
                false
            }
            runOnUiThread {
                if (ok) {
                    result?.success(mapOf("uri" to uri.toString()))
                } else {
                    result?.error("SAVE_BACKUP_FAILED", "写入备份文件失败", null)
                }
            }
        }.start()
    }

    private fun handlePickBackupResult(resultCode: Int, data: Intent?) {
        val result = pendingPickBackupResult
        pendingPickBackupResult = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result?.success(null)
            return
        }
        Thread {
            var tooLarge = false
            val dest = File(cacheDir, "backup_import.dshbackup")
            val ok = try {
                val size = queryFileSize(uri)
                if (size != null && size > MAX_BACKUP_BYTES) {
                    tooLarge = true
                    false
                } else {
                    contentResolver.openInputStream(uri)?.use { input ->
                        dest.outputStream().use { out -> input.copyTo(out) }
                    } != null
                }
            } catch (e: Exception) {
                AlarmLog.error(this, "backup: 读取失败 ${e.javaClass.name}: ${e.message}")
                false
            }
            runOnUiThread {
                when {
                    tooLarge -> result?.error("BACKUP_TOO_LARGE", "备份文件太大", null)
                    !ok -> result?.error("READ_BACKUP_FAILED", "读取备份文件失败", null)
                    else -> result?.success(mapOf("path" to dest.absolutePath))
                }
            }
        }.start()
    }

    /**
     * 把 [bytes] 写进系统相册（MediaStore.Images），结果回给 [result]。
     *
     * 写文件是磁盘 I/O：放后台线程、写完回主线程（照 [copyRingtoneIntoPrivateDir]
     * 那套路）。API 29+ 用 `RELATIVE_PATH` + `IS_PENDING`：先挂起插入、写完再把
     * `IS_PENDING` 放开，相册不会扫到半张图；任何一步失败都先 `delete(uri)` 把挂起的
     * 空记录清掉再报错。API 26–28 走老的 `EXTERNAL_CONTENT_URI` + 文件名（权限已在
     * 调用前确认过）。
     */
    private fun saveImageToGalleryAsync(
        bytes: ByteArray,
        name: String,
        mime: String,
        result: MethodChannel.Result,
    ) {
        Thread {
            var uri: Uri? = null
            try {
                val values = galleryContentValues(name, mime)
                uri = contentResolver.insert(
                    MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values
                )
                if (uri == null) {
                    runOnUiThread {
                        result.error("SAVE_IMAGE_FAILED", "相册插入失败", null)
                    }
                    return@Thread
                }
                val ok = contentResolver.openOutputStream(uri)?.use { out ->
                    out.write(bytes)
                    true
                } ?: false
                if (!ok) throw IOException("openOutputStream 返回 null")
                if (Build.VERSION.SDK_INT >= 29) {
                    val done = ContentValues().apply {
                        put(MediaStore.MediaColumns.IS_PENDING, 0)
                    }
                    val updated = contentResolver.update(uri, done, null, null)
                    // update 返回 0 行 = 这条记录没有从挂起变可见（相册里看不见它）：
                    // 不能报「已保存」，抛出去让下面的 catch 删掉那条挂起记录再回错。
                    if (updated <= 0) {
                        throw IOException("IS_PENDING 释放失败（update=$updated）")
                    }
                }
                val uriStr = uri.toString()
                AlarmLog.diagnostic(this, "gallery: 已存相册 $name（${bytes.size} 字节）→ $uriStr")
                runOnUiThread { result.success(uriStr) }
            } catch (e: Exception) {
                AlarmLog.error(this, "gallery: 存相册失败 ${e.javaClass.name}: ${e.message}")
                try {
                    if (uri != null) contentResolver.delete(uri, null, null)
                } catch (_: Exception) {
                    // 清理失败不影响报错：那张挂起记录最多在相册里留一条空项。
                }
                runOnUiThread {
                    result.error("SAVE_IMAGE_FAILED", e.message ?: "写入相册失败", null)
                }
            }
        }.start()
    }

    /**
     * 把 [uri] 指向的音频复制到 `filesDir/ringtone/`，返回 (显示名, file:// URI)。
     * 失败返回 null；文件超过 [MAX_RINGTONE_BYTES] 抛 [RingtoneTooLargeException]。
     */
    private fun copyRingtoneIntoPrivateDir(uri: Uri): Pair<String, String>? {
        return try {
            // 没有扩展名就按 MIME 补一个：MediaPlayer 认格式靠容器 + 扩展名两条
            // 线索，个别机型上缺扩展名的文件会起不来 —— 那时闹钟照常震动、却
            // 一声不响，是最难查的一类。
            val rawName = queryDisplayName(uri) ?: "ringtone"
            val name = if (rawName.contains('.')) {
                rawName
            } else {
                val ext = mimeToExtension(contentResolver.getType(uri))
                if (ext == null) rawName else "$rawName.$ext"
            }
            val size = queryFileSize(uri)
            if (size != null && size > MAX_RINGTONE_BYTES) {
                throw RingtoneTooLargeException(size)
            }
            val dir = File(filesDir, RINGTONE_DIR).apply { mkdirs() }
            // 只留一份：换铃声时把上一个删掉，别在私有目录里堆垃圾。
            dir.listFiles()?.forEach { it.delete() }
            val safe = name.replace(Regex("[^\\p{L}\\p{N}._-]"), "_").take(48)
            val dest = File(dir, safe)
            contentResolver.openInputStream(uri).use { input ->
                if (input == null) return null
                dest.outputStream().use { out -> input.copyTo(out) }
            }
            AlarmLog.diagnostic(this, "ringtone: 已复制 $name（$size 字节）到 $dest")
            name to Uri.fromFile(dest).toString()
        } catch (e: RingtoneTooLargeException) {
            AlarmLog.error(this, "ringtone: 文件太大，拒绝复制 ${e.bytes} 字节")
            throw e
        } catch (e: SecurityException) {
            // 选择器没把读权限带给我们就返回了 —— 单独记一条，
            // 与「文件坏了」区分得开（日志里一眼能看出来）。
            AlarmLog.error(
                this,
                "ringtone: 没有读取权限 ${uri.scheme}://${uri.authority}"
            )
            null
        } catch (e: Exception) {
            AlarmLog.error(this, "ringtone: 复制失败 ${e.javaClass.name}: ${e.message}")
            null
        }
    }

    /**
     * 从选择器的返回意图里取 URI，**三种回传方式都认**：
     * `data` → `clipData` 第一项 → `EXTRA_STREAM`。
     *
     * 只认 `data` 是不够的：部分 OEM 文件管理器（尤其多选语义的选择器）把结果
     * 放在 clipData 里，`data` 为 null。那时旧代码会把它当成「用户取消」，
     * 界面上一声不响 —— 2026-11-15 的真机反馈就是这种。
     */
    @Suppress("DEPRECATION")
    private fun resolvePickedUri(data: Intent?): Uri? {
        if (data == null) return null
        data.data?.let { return it }
        val clip = data.clipData
        if (clip != null && clip.itemCount > 0) {
            clip.getItemAt(0)?.uri?.let { return it }
        }
        (data.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri)?.let { return it }
        return null
    }

    /** 日志里那半截现场：意图里到底带了什么（不写文件名，够定位就行）。 */
    private fun describePickIntent(data: Intent?): String {
        if (data == null) return "intent=null"
        val u = data.data
        val clip = data.clipData?.itemCount ?: 0
        return "data=${u?.scheme}://${u?.authority} clip=$clip"
    }

    /** 音频 MIME → 扩展名。只列选择器实际会给的那几种。 */
    private fun mimeToExtension(mime: String?): String? = when (mime) {
        "audio/mpeg", "audio/mp3", "audio/x-mp3" -> "mp3"
        "audio/mp4", "audio/m4a", "audio/x-m4a" -> "m4a"
        "audio/aac", "audio/x-aac" -> "aac"
        "audio/ogg", "application/ogg" -> "ogg"
        "audio/flac", "audio/x-flac" -> "flac"
        "audio/wav", "audio/x-wav", "audio/wave" -> "wav"
        "audio/amr", "audio/3gpp" -> "amr"
        "audio/midi", "audio/x-midi" -> "mid"
        else -> null
    }

    /** 文件选择器里那一项的显示名（`OpenableColumns.DISPLAY_NAME`）。 */
    private fun queryDisplayName(uri: Uri): String? = try {
        contentResolver.query(uri, null, null, null, null)?.use { c ->
            val i = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
            if (i >= 0 && c.moveToFirst()) c.getString(i) else null
        }
    } catch (_: Exception) {
        null
    }

    /** 文件大小（读不到返回 null，由复制本身兜底）。 */
    private fun queryFileSize(uri: Uri): Long? = try {
        contentResolver.query(uri, null, null, null, null)?.use { c ->
            val i = c.getColumnIndex(OpenableColumns.SIZE)
            if (i >= 0 && c.moveToFirst() && !c.isNull(i)) c.getLong(i) else null
        }
    } catch (_: Exception) {
        null
    }

    private fun appendLog(msg: String) = AlarmLog.error(this, msg)

    private fun logInfo(msg: String) = AlarmLog.info(this, msg)

    private fun readLog(): String = AlarmLog.read(this)

    /** 版本号（日志里那行「进程启动」用）。读不到就给个占位，绝不让它影响启动。 */
    private fun versionName(): String = try {
        packageManager.getPackageInfo(packageName, 0).versionName ?: "?"
    } catch (_: Exception) {
        "?"
    }

    private fun clearLog() = AlarmLog.clear(this)

    private fun stopAlarmInternal() {
        // Playback.stop 会先摘掉渐响计时器再释放播放器；直接 stop/release 会让
        // 还在跑的 ramp 对着已释放的 MediaPlayer 调 setVolume。
        alarmPlayer?.stop()
        alarmPlayer = null
        try {
            alarmVibrator?.cancel()
        } catch (_: Exception) {
        }
        alarmVibrator = null
    }

    /// 只查**已经存在**的原生闹钟 PendingIntent；不存在返回 null，不创建。
    ///
    /// 一次性历史清扫按号段盲查两万多个 id：用 `FLAG_UPDATE_CURRENT` 会把每个
    /// 不存在的 id 都新建一条记录 + 一枚 IIntentSender binder 代理，API 30 调试包
    /// 撞 `BinderProxy.ProxyMap` 上限（20000，`Build.IS_DEBUGGABLE`）直接断言崩溃。
    /// `FLAG_NO_CREATE` 查不到就是 null，既不建记录也不涨代理表。
    private fun existingNativePendingIntent(id: Int): PendingIntent? {
        val intent = Intent(this, AlarmReceiver::class.java)
        return PendingIntent.getBroadcast(
            this, id, intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun cancelNotificationAlarm(am: AlarmManager, id: Int) {
        try {
            val intent = Intent(
                this,
                com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver::class.java
            )
            // 同 existingNativePendingIntent：只取消真实存在的，绝不新建（盲扫 9600 个 id）。
            val pi = PendingIntent.getBroadcast(
                this, id, intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
            ) ?: return
            am.cancel(pi)
        } catch (_: Exception) {
        }
    }
}

/** 自选的铃声文件超过 [MainActivity] 允许复制的上限。要单独一类错误码，用户才知道该换个文件。 */
class RingtoneTooLargeException(val bytes: Long) : Exception("ringtone too large: $bytes")

/**
 * Dart 过通道递来的「时刻表」→ `LongArray`（重复待办的原生续排用）。
 *
 * 声明成顶层私有函数而不是 [MainActivity] 的成员：两个 handler 都要用，而它不碰
 * 任何 Activity 状态。
 *
 * 元素一律按 `Number` 取 `toLong()`：标准编解码器把 Dart 的 int 解成
 * `Integer`（放得下 32 位时）或 `Long`，不一定是哪个。
 * 字段缺失（老版本 Dart 不传）→ 空数组，语义就是「一次性」。
 */
internal fun longArrayArg(call: MethodCall, key: String): LongArray {
    val raw = call.argument<List<*>>(key) ?: return LongArray(0)
    return raw.mapNotNull { (it as? Number)?.toLong() }.toLongArray()
}

/** Dart 侧 `[from, to, ...]` 的 int 列表 → `IntArray`（空 / 错类型一律给空）。 */
internal fun intArrayArg(call: MethodCall, key: String): IntArray {
    val raw = call.argument<List<*>>(key) ?: return IntArray(0)
    return raw.mapNotNull { (it as? Number)?.toInt() }.toIntArray()
}

/**
 * Dart 侧 `NativeAlarm` 的 Map → [AlarmScheduler.AlarmSpec]。
 *
 * 缺 `id` / `millis` 的条目直接跳过：这两样缺了没法排，排一个 id=0 的闹钟出去
 * 反而会顶掉别人的槽位。
 */
internal fun alarmSpecs(raw: List<*>?): List<AlarmScheduler.AlarmSpec> =
    (raw ?: emptyList<Any>()).mapNotNull { item ->
        val m = item as? Map<*, *> ?: return@mapNotNull null
        val id = (m["id"] as? Number)?.toInt() ?: return@mapNotNull null
        val millis = (m["millis"] as? Number)?.toLong() ?: return@mapNotNull null
        AlarmScheduler.AlarmSpec(
            id = id,
            millis = millis,
            label = m["label"] as? String ?: "闹钟",
            repeatType = (m["repeatType"] as? Number)?.toInt() ?: 0,
            hour = (m["hour"] as? Number)?.toInt() ?: 0,
            minute = (m["minute"] as? Number)?.toInt() ?: 0,
            weekdays = (m["weekdays"] as? Number)?.toInt() ?: 0,
            detail = m["detail"] as? String,
            repeatTimes = (m["repeatTimes"] as? List<*>)
                ?.mapNotNull { (it as? Number)?.toLong() }
                ?.toLongArray() ?: LongArray(0),
        )
    }

/** Dart 侧 `NativeQuiet` 的 Map → [AlarmScheduler.QuietSpec]（缺参同样跳过）。 */
internal fun quietSpecs(raw: List<*>?): List<AlarmScheduler.QuietSpec> =
    (raw ?: emptyList<Any>()).mapNotNull { item ->
        val m = item as? Map<*, *> ?: return@mapNotNull null
        val id = (m["id"] as? Number)?.toInt() ?: return@mapNotNull null
        val millis = (m["millis"] as? Number)?.toLong() ?: return@mapNotNull null
        AlarmScheduler.QuietSpec(
            id = id,
            millis = millis,
            title = m["title"] as? String ?: "",
            body = m["body"] as? String ?: "",
            repeatTimes = (m["repeatTimes"] as? List<*>)
                ?.mapNotNull { (it as? Number)?.toLong() }
                ?.toLongArray() ?: LongArray(0),
        )
    }

/** Dart 侧 `[[from, to], ...]` → 号段列表。格式不对的整条丢掉（宁可少一段）。 */
internal fun rangesArg(raw: List<*>?): List<IntArray> =
    (raw ?: emptyList<Any>()).mapNotNull { item ->
        val pair = item as? List<*> ?: return@mapNotNull null
        if (pair.size < 2) return@mapNotNull null
        val from = (pair[0] as? Number)?.toInt() ?: return@mapNotNull null
        val to = (pair[1] as? Number)?.toInt() ?: return@mapNotNull null
        intArrayOf(from, to)
    }

/** 「存相册」在文件名不可用时的回落名（与 Dart 侧传的 name 同风格）。 */
internal const val GALLERY_DEFAULT_NAME = "shiftassistant-donate.png"

/**
 * Dart 过通道递来的图片名 → 能直接当相册 `DISPLAY_NAME` 用的文件名。
 *
 * 去掉路径（`/` 与 `\` 之后的部分才算文件名）、把 `[^\p{L}\p{N}._-]` 换成 `_`、
 * 去掉首尾的 `.`；剩下的为空（空串 / 只有分隔符 / 只有点）就回落
 * [GALLERY_DEFAULT_NAME]。不碰 Activity 状态，纯函数，给 JVM 用例钉住。
 */
internal fun galleryFileName(raw: String): String {
    val base = raw.substringAfterLast('/').substringAfterLast('\\').trim()
    val safe = base.replace(Regex("[^\\p{L}\\p{N}._-]"), "_").trim('.')
    return safe.ifEmpty { GALLERY_DEFAULT_NAME }
}

/**
 * 「存相册」insert 用的 ContentValues。
 *
 * API 29+ 才带 `RELATIVE_PATH`（放到 `Pictures/ShiftAssistantPro/`）与
 * `IS_PENDING = 1`（先挂起、写完再放开）；26–28 只给文件名与 MIME —— 老系统
 * 不认这两个列，传了反而炸。判据直接读 `Build.VERSION.SDK_INT`（不走参数），
 * Android Lint 的 NewApi 才认得出这是版本门槛；两档由 JVM 用例按 sdk 33 / 26 钉住。
 */
internal fun galleryContentValues(name: String, mime: String): ContentValues =
    ContentValues().apply {
        put(MediaStore.MediaColumns.DISPLAY_NAME, name)
        put(MediaStore.MediaColumns.MIME_TYPE, mime)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            put(
                MediaStore.MediaColumns.RELATIVE_PATH,
                Environment.DIRECTORY_PICTURES + "/ShiftAssistantPro"
            )
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
    }

