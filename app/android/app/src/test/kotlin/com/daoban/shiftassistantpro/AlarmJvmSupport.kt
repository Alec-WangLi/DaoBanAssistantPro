package com.daoban.shiftassistantpro

import android.app.AlarmManager
import android.app.Application
import android.app.PendingIntent
import android.content.Context
import androidx.test.core.app.ApplicationProvider
import java.time.ZoneId
import java.time.ZonedDateTime
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Implementation
import org.robolectric.annotation.Implements
import org.robolectric.shadows.ShadowAlarmManager
import org.robolectric.shadows.ShadowPendingIntent

/**
 * 原生闹钟链 JVM 测试公共工具（Robolectric）。
 *
 * 只放确定性 helper：墙钟一律由用例传入固定 `now`（测试源码禁墙钟，见
 * `WidgetJvmGuardTest.testSourcesDoNotCallWallClock`）。
 */
internal object AlarmJvmSupport {

    fun app(): Application = ApplicationProvider.getApplicationContext()

    /** 本地时区的固定时刻（与生产 `Calendar` / `LocalDate.now(zone)` 同一时区换算，跨时区 CI 仍一致）。 */
    fun localMillis(year: Int, month: Int, day: Int, hour: Int, minute: Int): Long =
        ZonedDateTime.of(year, month, day, hour, minute, 0, 0, ZoneId.systemDefault())
            .toInstant().toEpochMilli()

    /** Dart `DateTime.weekday` 约定（周一=1 … 周日=7）的位掩码。 */
    fun weekdayBit(dartWeekday: Int): Int = 1 shl (dartWeekday - 1)

    /**
     * 清空闹钟/提醒/巡检/静音三份 prefs 与 [AlarmStore] 的进程内镜像。
     * Robolectric 同一沙箱会复用单例静态状态，跨用例必须清干净（否则上一条的清单泄漏）。
     */
    fun resetStorage(context: Context) {
        for (name in listOf("alarm_store", "alarm_watchdog", "FlutterSharedPreferences")) {
            context.getSharedPreferences(name, Context.MODE_PRIVATE).edit().clear().commit()
        }
        // 先清 entries 镜像（null → 下次 all() 重读空盘）。quiets 没有公开的 clear()：
        // 用全区间 clearQuiets 把旧镜像筛空并覆写为空数组，再摘掉 prefs 键也无妨。
        AlarmStore.clear(context)
        AlarmStore.clearQuiets(context, 0, Int.MAX_VALUE)
        AlarmStore.clear(context)
        AlarmLog.clear(context)
        ControllableAlarmShadow.clearHooks()
    }

    fun alarmManager(context: Context): AlarmManager =
        context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    fun alarms(context: Context): List<ShadowAlarmManager.ScheduledAlarm> =
        shadowOf(alarmManager(context)).scheduledAlarms

    fun pi(pi: PendingIntent): ShadowPendingIntent = shadowOf(pi)

    fun componentName(pi: PendingIntent?): String? =
        pi?.let { shadowOf(it).savedIntent?.component?.className }

    fun requestCode(pi: PendingIntent?): Int = pi?.let { shadowOf(it).requestCode } ?: -1

    /** 按 operation 的 requestCode（= 闹钟 id）找已排定记录；showIntent 同码不算。 */
    fun alarmById(context: Context, id: Int): ShadowAlarmManager.ScheduledAlarm? =
        alarms(context).firstOrNull { requestCode(it.operation) == id }

    fun alarmsFor(context: Context, target: Class<*>): List<ShadowAlarmManager.ScheduledAlarm> =
        alarms(context).filter { componentName(it.operation) == target.name }

    /** 全部 id 的已排定记录（operation 的 requestCode）。 */
    fun scheduledIds(context: Context): List<Int> =
        alarms(context).map { requestCode(it.operation) }.sorted()
}

/**
 * 可注入失败的 `AlarmManager` shadow：生产/正常用例零影响（转发给 [ShadowAlarmManager]），
 * 只在静态开关打开时对指定方法抛 `SecurityException`，用于覆盖降级与失败记账分支。
 */
@Implements(AlarmManager::class)
class ControllableAlarmShadow : ShadowAlarmManager() {

    companion object {
        @JvmStatic var throwOnClock: (PendingIntent?) -> Boolean = { false }
        @JvmStatic var throwOnExactAllowWhileIdle: Boolean = false
        @JvmStatic var throwOnAllowWhileIdle: Boolean = false
        @JvmStatic var throwOnSet: Boolean = false

        @JvmStatic
        fun clearHooks() {
            throwOnClock = { false }
            throwOnExactAllowWhileIdle = false
            throwOnAllowWhileIdle = false
            throwOnSet = false
        }
    }

    @Implementation
    override fun setAlarmClock(info: AlarmManager.AlarmClockInfo, operation: PendingIntent?) {
        if (throwOnClock(operation)) throw SecurityException("injected setAlarmClock failure")
        super.setAlarmClock(info, operation)
    }

    @Implementation
    override fun setExactAndAllowWhileIdle(type: Int, triggerAtMillis: Long, operation: PendingIntent?) {
        if (throwOnExactAllowWhileIdle) throw SecurityException("injected exact failure")
        super.setExactAndAllowWhileIdle(type, triggerAtMillis, operation)
    }

    @Implementation
    override fun setAndAllowWhileIdle(type: Int, triggerAtMillis: Long, operation: PendingIntent?) {
        if (throwOnAllowWhileIdle) throw SecurityException("injected allowWhileIdle failure")
        super.setAndAllowWhileIdle(type, triggerAtMillis, operation)
    }

    @Implementation
    override fun set(type: Int, triggerAtMillis: Long, operation: PendingIntent?) {
        if (throwOnSet) throw SecurityException("injected set failure")
        super.set(type, triggerAtMillis, operation)
    }
}
