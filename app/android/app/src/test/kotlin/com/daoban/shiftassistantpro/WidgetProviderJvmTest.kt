package com.daoban.shiftassistantpro

import android.app.AlarmManager
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProviderInfo
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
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
 * 三张卡片 `AppWidgetProvider` 的 `onUpdate`/`onDeleted` 与 `WidgetRefreshReceiver` 的
 * 刷新/翻月分发：绑实例 → 渲染 + 排刷新；删卡清单月锚点；全无实例才取消刷新闹钟；
 * 翻月越界/未知 id 静默忽略。真实桌面宿主行为仍需真机（见 docs/decisions/widget.md）。
 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [33], shadows = [ControllableAlarmShadow::class])
class WidgetProviderJvmTest {

    private val context: Context get() = AlarmJvmSupport.app()
    private val mgr get() = AppWidgetManager.getInstance(context)
    private val mgrShadow get() = shadowOf(mgr)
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
        context.getSharedPreferences("shift_widget", Context.MODE_PRIVATE).edit().clear().commit()
    }

    private fun bind(id: Int, provider: Class<*>) {
        val info = AppWidgetProviderInfo().apply {
            this.provider = ComponentName(context.packageName, provider.name)
        }
        mgrShadow.putWidgetInfo(id, info)
        mgr.updateAppWidgetOptions(
            id,
            Bundle().apply {
                putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 351)
                putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 396)
            },
        )
    }

    private fun refreshAlarms() = AlarmJvmSupport.alarmsFor(context, WidgetRefreshReceiver::class.java)

    // ── hasAnyInstance 覆盖三张卡 ─────────────────────────────────────────

    @Test
    fun hasAnyInstance_falseWhenNothingBound() {
        assertFalse(ShiftWidgets.hasAnyInstance(context))
    }

    @Test
    fun hasAnyInstance_trueForEachRegisteredProvider() {
        bind(9101, TodayCardWidgetProvider::class.java)
        assertTrue(ShiftWidgets.hasAnyInstance(context))
        bind(9102, WeekStripWidgetProvider::class.java)
        assertTrue(ShiftWidgets.hasAnyInstance(context))
        bind(9103, MonthWidgetProvider::class.java)
        assertTrue(ShiftWidgets.hasAnyInstance(context))
    }

    // ── onUpdate：渲染 + 排下一次刷新 ────────────────────────────────────

    @Test
    fun todayCard_onUpdateRendersAndSchedulesNextRefresh() {
        bind(9201, TodayCardWidgetProvider::class.java)
        TodayCardWidgetProvider().onUpdate(context, mgr, intArrayOf(9201))
        assertNotNull("onUpdate 必须把 RemoteViews 推到该实例", mgrShadow.getViewFor(9201))
        val alarm = refreshAlarms().single()
        assertEquals(WidgetRefreshScheduler.ACTION_REFRESH, AlarmJvmSupport.pi(alarm.operation!!).savedIntent.action)
        assertEquals(AlarmManager.RTC_WAKEUP, alarm.type)
        assertTrue(alarm.triggerAtTime > 0L)
    }

    @Test
    fun weekStrip_onUpdateRendersAndSchedulesNextRefresh() {
        bind(9202, WeekStripWidgetProvider::class.java)
        WeekStripWidgetProvider().onUpdate(context, mgr, intArrayOf(9202))
        assertNotNull(mgrShadow.getViewFor(9202))
        assertEquals(1, refreshAlarms().size)
    }

    @Test
    fun monthProvider_onUpdateRendersAndSchedulesNextRefresh() {
        bind(9203, MonthWidgetProvider::class.java)
        MonthWidgetProvider().onUpdate(context, mgr, intArrayOf(9203))
        assertNotNull(mgrShadow.getViewFor(9203))
        assertEquals(1, refreshAlarms().size)
    }

    @Test
    fun onUpdate_schedulesNonExactAllowWhileIdleRefresh() {
        bind(9204, TodayCardWidgetProvider::class.java)
        TodayCardWidgetProvider().onUpdate(context, mgr, intArrayOf(9204))
        val alarm = refreshAlarms().single()
        assertTrue("刷新是静默的，走 allowWhileIdle", alarm.allowWhileIdle)
        assertEquals(-1L, alarm.windowLengthMs)
        assertEquals(40081, AlarmJvmSupport.requestCode(alarm.operation))
    }

    // ── onDeleted：清锚点 / 全无实例才取消刷新 ───────────────────────────

    @Test
    fun onDeleted_clearsMonthAnchorsForDeletedIdsOnly() {
        bind(9301, TodayCardWidgetProvider::class.java)
        bind(9302, MonthWidgetProvider::class.java)
        WidgetStore.setMonthAnchor(context, 9301, 20400L)
        WidgetStore.setMonthAnchor(context, 9302, 20450L)
        WidgetRefreshScheduler.schedule(context, base + 1000)

        TodayCardWidgetProvider().onDeleted(context, intArrayOf(9301))

        assertNull("被删实例的月锚点必须清掉（widgetId 会复用）", WidgetStore.monthAnchor(context, 9301))
        assertEquals("别的实例锚点不动", 20450L, WidgetStore.monthAnchor(context, 9302))
        assertEquals("还有实例在，刷新闹钟不能取消", 1, refreshAlarms().size)
    }

    @Test
    fun onDeleted_noInstancesLeftCancelsRefreshAndLogs() {
        WidgetStore.setMonthAnchor(context, 9401, 20400L)
        WidgetRefreshScheduler.schedule(context, base + 1000)
        assertFalse(ShiftWidgets.hasAnyInstance(context))

        TodayCardWidgetProvider().onDeleted(context, intArrayOf(9401))

        assertNull(WidgetStore.monthAnchor(context, 9401))
        assertTrue("三张卡都无实例时必须取消刷新闹钟", refreshAlarms().isEmpty())
    }

    @Test
    fun onDeleted_emptyIdsStillCancelsWhenNoInstances() {
        WidgetRefreshScheduler.schedule(context, base + 1000)
        MonthWidgetProvider().onDeleted(context, IntArray(0))
        assertTrue(refreshAlarms().isEmpty())
    }

    // ── WidgetRefreshReceiver ────────────────────────────────────────────

    @Test
    fun refreshReceiver_actionRefreshRendersAllBoundCardsAndSchedulesNext() {
        bind(9501, TodayCardWidgetProvider::class.java)
        bind(9502, WeekStripWidgetProvider::class.java)
        bind(9503, MonthWidgetProvider::class.java)

        WidgetRefreshReceiver().onReceive(
            context,
            Intent(context, WidgetRefreshReceiver::class.java).setAction(WidgetRefreshScheduler.ACTION_REFRESH),
        )

        assertNotNull(mgrShadow.getViewFor(9501))
        assertNotNull(mgrShadow.getViewFor(9502))
        assertNotNull(mgrShadow.getViewFor(9503))
        assertEquals("有实例才排下一次刷新", 1, refreshAlarms().size)
    }

    @Test
    fun refreshReceiver_unknownActionIsIgnored() {
        bind(9504, TodayCardWidgetProvider::class.java)
        WidgetRefreshReceiver().onReceive(
            context,
            Intent(context, WidgetRefreshReceiver::class.java).setAction("com.example.UNKNOWN"),
        )
        assertNull(mgrShadow.getViewFor(9504))
        assertTrue(AlarmJvmSupport.alarms(context).isEmpty())
    }

    @Test
    fun refreshReceiver_actionRefreshWithoutInstancesDoesNotSchedule() {
        WidgetRefreshReceiver().onReceive(
            context,
            Intent(context, WidgetRefreshReceiver::class.java).setAction(WidgetRefreshScheduler.ACTION_REFRESH),
        )
        assertTrue("桌面上没有实例时不要排刷新", refreshAlarms().isEmpty())
    }

    @Test
    fun refreshReceiver_monthStepBackToTodayClearsAnchorAndRenders() {
        bind(9601, MonthWidgetProvider::class.java)
        WidgetStore.setMonthAnchor(context, 9601, 20400L)
        WidgetRefreshReceiver().onReceive(
            context,
            Intent(context, WidgetRefreshReceiver::class.java)
                .setAction(WidgetRefreshReceiver.ACTION_MONTH_STEP)
                .putExtra(WidgetRefreshReceiver.EXTRA_WIDGET_ID, 9601)
                .putExtra(WidgetRefreshReceiver.EXTRA_DELTA, 0),
        )
        assertNull("delta=0 = 回到今天 → 清锚点", WidgetStore.monthAnchor(context, 9601))
        assertNotNull("要重画这一个实例", mgrShadow.getViewFor(9601))
        assertTrue("翻月不排刷新闹钟", refreshAlarms().isEmpty())
    }

    @Test
    fun refreshReceiver_monthStepBeyondCoveredRangeIsIgnored() {
        bind(9602, MonthWidgetProvider::class.java)
        WidgetStore.setMonthAnchor(context, 9602, 20400L)
        // 无快照时没有任何月份被覆盖 → 越界翻月必须吞掉，不动锚点
        WidgetRefreshReceiver().onReceive(
            context,
            Intent(context, WidgetRefreshReceiver::class.java)
                .setAction(WidgetRefreshReceiver.ACTION_MONTH_STEP)
                .putExtra(WidgetRefreshReceiver.EXTRA_WIDGET_ID, 9602)
                .putExtra(WidgetRefreshReceiver.EXTRA_DELTA, 1),
        )
        assertEquals(20400L, WidgetStore.monthAnchor(context, 9602))
        assertNull(mgrShadow.getViewFor(9602))
    }

    @Test
    fun refreshReceiver_monthStepUnknownWidgetIdIsIgnored() {
        WidgetStore.setMonthAnchor(context, 9999, 20400L)
        WidgetRefreshReceiver().onReceive(
            context,
            Intent(context, WidgetRefreshReceiver::class.java)
                .setAction(WidgetRefreshReceiver.ACTION_MONTH_STEP)
                .putExtra(WidgetRefreshReceiver.EXTRA_WIDGET_ID, 9999)
                .putExtra(WidgetRefreshReceiver.EXTRA_DELTA, 0),
        )
        assertEquals("查不到实例就什么都不做", 20400L, WidgetStore.monthAnchor(context, 9999))
    }

    @Test
    fun refreshReceiver_monthStepMissingWidgetIdIsIgnored() {
        WidgetRefreshReceiver().onReceive(
            context,
            Intent(context, WidgetRefreshReceiver::class.java)
                .setAction(WidgetRefreshReceiver.ACTION_MONTH_STEP)
                .putExtra(WidgetRefreshReceiver.EXTRA_DELTA, 1),
        )
        assertTrue(AlarmJvmSupport.alarms(context).isEmpty())
    }
}
