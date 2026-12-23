package com.daoban.shiftassistantpro

import android.content.Context
import android.os.Build
import android.view.View
import androidx.test.core.app.ApplicationProvider
import org.junit.After
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.GraphicsMode

/**
 * 三档 Android API（26 / 31 / 37）兼容矩阵：同一套结构不变量在低 API（无 `setColorInt`、
 * `auto()` 恒 false、烤死色路径）与 API 31+（主题感知双色值 + `-night` 资源）都能真实
 * apply/布局且不裁切、不越界、不崩。
 *
 * 只跑核心代表用例（全矩阵在 [WidgetJvmGuardTest]，SDK 37）；每档一个子类，由各自
 * `@Config(sdk=...)` 起 Robolectric 沙箱。需要 JDK 21（Robolectric 4.18.1 对 SDK 36/37 要求）。
 */
abstract class WidgetJvmSdkCompatBase {

    abstract val expectedSdk: Int

    private val context: Context get() = ApplicationProvider.getApplicationContext()
    private var widgetId = 12000

    /**
     * 已知缺陷（API 26–30 月历卡崩溃）：`WidgetRenderer.monthCard` 对 `wg_mc_pill` 调
     * `c.setFloat(id, "setAlpha", …)`；`View.setAlpha(float)` 直到 API 31 才标
     * `@RemotableViewMethod`（API 31/37 的 android-all 已核对注解），API 26 上
     * `RemoteViews.apply` 直接抛 `ActionException: ... setAlpha(float)`。
     * 本批次不改生产渲染逻辑：把「仍按已知方式崩溃」登记成基线（修好后会红、提示删基线）。
     */
    private fun isKnownApi26MonthCrash(e: android.widget.RemoteViews.ActionException): Boolean =
        expectedSdk < 31 && e.message?.contains("setAlpha(float)") == true

    @Before
    fun lockClock() {
        WidgetJvmTestSupport.lockClock()
    }

    @After
    fun tearDown() {
        WidgetJvmTestSupport.resetEnv()
    }

    @Test
    fun sdkIsActuallyApplied() {
        assertTrue(
            "expected SDK $expectedSdk but running on ${Build.VERSION.SDK_INT}",
            Build.VERSION.SDK_INT == expectedSdk,
        )
    }

    @Test
    fun todayCoreCasesCleanOnThisApi() {
        val failures = ArrayList<String>()
        for (zh in listOf(true, false)) {
            val lang = if (zh) "zh" else "en"
            val todo = WidgetTestFixtures.snapshot(context, zh = zh, withTodo = true, themeMode = "system")
            val noTodo = WidgetTestFixtures.snapshot(context, zh = zh, withTodo = false, themeMode = "system")
            val cases = listOf(
                // Triple(fontScale, widthDp, heightDp) + snapshot
                Triple(0.85f, 351, 396) to todo,
                Triple(1.0f, 351, 396) to todo,
                Triple(2.0f, 351, 396) to todo,
                Triple(1.0f, 260, 396) to todo,
                Triple(1.0f, 351, 250) to todo,
                Triple(1.0f, 351, 396) to noTodo,
                Triple(0.85f, 260, 396) to noTodo,
            )
            for ((cfg, snap) in cases) {
                val (f, w, h) = cfg
                val label = "sdk=$expectedSdk today $lang f=$f w=$w h=$h"
                WidgetJvmTestSupport.setEnv(f, zh)
                val root = WidgetJvmTestSupport.renderAndLayout(
                    context, snap, WidgetVariant.TODAY, widgetId++, w, h,
                )
                val todoVisible = snap.todayCard?.todoBadge != null
                val plan = WidgetRenderer.todayScalePlan(f, w.toFloat(), h.toFloat(), todoVisible)
                val extra = ArrayList<String>()
                extra += WidgetJvmTestSupport.requireVisible(root, "date", R.id.wg_tc_date)
                extra += WidgetJvmTestSupport.requireVisible(root, "shift", R.id.wg_tc_shift)
                extra += WidgetJvmTestSupport.requireVisible(root, "time", R.id.wg_tc_time)
                extra += WidgetJvmTestSupport.requireVisible(root, "tally", R.id.wg_tc_tally)
                extra += WidgetJvmTestSupport.requireVisible(root, "work_block", R.id.wg_tc_work_block)
                extra += WidgetJvmTestSupport.requireVisible(root, "work_hours", R.id.wg_tc_work_hours)
                extra += WidgetJvmTestSupport.requireVisible(root, "work_salary", R.id.wg_tc_work_salary)
                if (todoVisible) {
                    extra += WidgetJvmTestSupport.requireVisible(root, "todo_wrap", R.id.wg_tc_todo_wrap)
                } else {
                    extra += WidgetJvmTestSupport.requireGone(root, "todo_wrap", R.id.wg_tc_todo_wrap)
                }
                if (plan.mode == WidgetRenderer.TODAY_MODE_NORMAL) {
                    extra += WidgetJvmTestSupport.requireVisible(root, "lunar", R.id.wg_tc_lunar)
                    extra += WidgetJvmTestSupport.requireVisible(root, "crew_row", R.id.wg_tc_crew_row)
                } else {
                    extra += WidgetJvmTestSupport.requireGone(root, "crew_row", R.id.wg_tc_crew_row)
                    if (plan.mode == WidgetRenderer.TODAY_MODE_MINIMAL) {
                        extra += WidgetJvmTestSupport.requireGone(root, "lunar", R.id.wg_tc_lunar)
                    }
                }
                val issues = WidgetJvmTestSupport.textIssues(root, setOf(R.id.wg_tc_note)) +
                    WidgetJvmTestSupport.boundsIssues(root) + extra
                if (issues.isNotEmpty()) failures.add("[$label] ${issues.joinToString("; ")}")
            }
        }
        assertTrue(failures.take(10).joinToString("\n"), failures.isEmpty())
    }

    @Test
    fun weekAndMonthCoreCasesCleanOnThisApi() {
        val failures = ArrayList<String>()
        val weekSnap = WidgetTestFixtures.snapshot(context, zh = true, themeMode = "system")
        val weekCases = listOf(
            Triple(1.0f, 260, 89),
            Triple(1.3f, 351, 89),
            Triple(2.0f, 351, 40),
            Triple(0.85f, 412, 89),
        )
        for ((f, w, h) in weekCases) {
            val label = "sdk=$expectedSdk week zh f=$f w=$w h=$h"
            WidgetJvmTestSupport.setEnv(f, true)
            val root = WidgetJvmTestSupport.renderAndLayout(
                context, weekSnap, WidgetVariant.WEEK_STRIP, widgetId++, w, h,
            )
            val plan = WidgetRenderer.weekScalePlan(f, w.toFloat(), h.toFloat())
            val extra = ArrayList<String>()
            val colIds = listOf(
                R.id.wg_ws_col1, R.id.wg_ws_col2, R.id.wg_ws_col3, R.id.wg_ws_col4,
                R.id.wg_ws_col5, R.id.wg_ws_col6, R.id.wg_ws_col7,
            )
            for ((i, id) in colIds.withIndex()) {
                extra += WidgetJvmTestSupport.requireVisible(root, "col${i + 1}", id)
                val col = root.findViewById<View?>(id)
                val day = col?.findViewById<View?>(R.id.wg_sc_day)
                if (day == null || !WidgetJvmTestSupport.isVisible(root, day)) extra += "col${i + 1} day hidden"
                val abbr = col?.findViewById<View?>(R.id.wg_sc_abbr)
                if (abbr == null || !WidgetJvmTestSupport.isVisible(root, abbr)) extra += "col${i + 1} abbr hidden"
                val wd = col?.findViewById<View?>(R.id.wg_sc_weekday)
                val wdVisible = wd != null && WidgetJvmTestSupport.isVisible(root, wd)
                if (!plan.hideWeekday && !wdVisible) extra += "col${i + 1} weekday hidden"
            }
            if (plan.hideWeekday) {
                val anyWd = colIds.any { id ->
                    val wd = root.findViewById<View?>(id)?.findViewById<View?>(R.id.wg_sc_weekday)
                    wd != null && WidgetJvmTestSupport.isVisible(root, wd)
                }
                if (anyWd) extra += "weekday visible although plan.hideWeekday=true"
            }
            val issues = WidgetJvmTestSupport.textIssues(root) +
                WidgetJvmTestSupport.boundsIssues(root) + extra
            if (issues.isNotEmpty()) failures.add("[$label] ${issues.distinct().joinToString("; ")}")
        }

        val monthSnap = WidgetTestFixtures.snapshot(context, zh = true, themeMode = "system")
        val monthCases = listOf(
            Triple(1.0f, 260, 498),
            Triple(1.3f, 351, 498),
            Triple(2.0f, 351, 320),
            Triple(0.85f, 412, 498),
        )
        var knownMonthCrash = 0
        for ((f, w, h) in monthCases) {
            val label = "sdk=$expectedSdk month zh f=$f w=$w h=$h"
            WidgetJvmTestSupport.setEnv(f, true)
            val root = try {
                WidgetJvmTestSupport.renderAndLayout(
                    context, monthSnap, WidgetVariant.MONTH, widgetId++, w, h,
                )
            } catch (e: android.widget.RemoteViews.ActionException) {
                if (isKnownApi26MonthCrash(e)) {
                    knownMonthCrash++
                    continue
                }
                throw e
            }
            if (expectedSdk < 31) {
                failures.add("[$label] KNOWN_DEFECT_FIXED API<31 月历不再因 setAlpha 崩溃，请删基线")
                continue
            }
            val extra = ArrayList<String>()
            extra += WidgetJvmTestSupport.requireVisible(root, "title", R.id.wg_m_title)
            extra += WidgetJvmTestSupport.requireVisible(root, "today", R.id.wg_m_today)
            for (i in 1..42) {
                val slotId = context.resources.getIdentifier("wg_m_slot$i", "id", context.packageName)
                val slot = root.findViewById<View?>(slotId)
                if (slot == null || !WidgetJvmTestSupport.isVisible(root, slot)) {
                    extra += "slot$i hidden"
                    continue
                }
                val dayId = context.resources.getIdentifier("wg_mc_day", "id", context.packageName)
                val day = slot.findViewById<View?>(dayId)
                if (day == null || !WidgetJvmTestSupport.isVisible(root, day)) extra += "slot$i day hidden"
            }
            val issues = WidgetJvmTestSupport.textIssues(root) +
                WidgetJvmTestSupport.boundsIssues(root) + extra
            if (issues.isNotEmpty()) failures.add("[$label] ${issues.take(10).joinToString("; ")}")
        }
        if (expectedSdk < 31 && knownMonthCrash != monthCases.size) {
            failures.add(
                "[sdk=$expectedSdk] 预期 ${monthCases.size} 例已知月历 setAlpha 崩溃，实际只命中 $knownMonthCrash 例",
            )
        }
        assertTrue(failures.take(10).joinToString("\n"), failures.isEmpty())
    }

    @Test
    fun themeModesAndNightQualifierCleanOnThisApi() {
        val failures = ArrayList<String>()
        val themes = listOf("light", "dark", "system")
        val variants = listOf(
            Triple(WidgetVariant.TODAY, 351, 396),
            Triple(WidgetVariant.WEEK_STRIP, 351, 89),
            Triple(WidgetVariant.MONTH, 351, 498),
        )
        var knownMonthCrash = 0
        var monthAttempts = 0
        for (zh in listOf(true, false)) {
            val lang = if (zh) "zh" else "en"
            for (night in listOf(false, true)) {
                // 资源限定符顺序：locale → w/h → uiMode/night → density。
                val qualifiers = buildString {
                    append(if (zh) "zh-rCN" else "en-rUS")
                    append("-w360dp-h640dp")
                    if (night) append("-night")
                    append("-xhdpi")
                }
                RuntimeEnvironment.setFontScale(1.0f)
                RuntimeEnvironment.setQualifiers(qualifiers)
                for (theme in themes) {
                    // API<31 上 system 不能走 auto（无 setColorInt），真机同样退回烤死档；
                    // 这里仍跑 system 分支，验证它在低 API 上也不崩、不越界。
                    val snap = WidgetTestFixtures.snapshot(context, zh = zh, themeMode = theme)
                    for ((variant, w, h) in variants) {
                        val label = "sdk=$expectedSdk $lang theme=$theme night=$night ${variant.name} ${w}x$h"
                        if (variant == WidgetVariant.MONTH) monthAttempts++
                        val root = try {
                            WidgetJvmTestSupport.renderAndLayout(
                                context, snap, variant, widgetId++, w, h,
                            )
                        } catch (e: android.widget.RemoteViews.ActionException) {
                            if (variant == WidgetVariant.MONTH && isKnownApi26MonthCrash(e)) {
                                knownMonthCrash++
                                continue
                            }
                            throw e
                        }
                        if (variant == WidgetVariant.MONTH && expectedSdk < 31) {
                            failures.add("[$label] KNOWN_DEFECT_FIXED API<31 月历不再因 setAlpha 崩溃，请删基线")
                            continue
                        }
                        val allow = if (variant == WidgetVariant.TODAY) setOf(R.id.wg_tc_note) else emptySet()
                        val issues = WidgetJvmTestSupport.textIssues(root, allow) +
                            WidgetJvmTestSupport.boundsIssues(root)
                        if (issues.isNotEmpty()) failures.add("[$label] ${issues.take(8).joinToString("; ")}")
                    }
                }
            }
        }
        if (expectedSdk < 31 && knownMonthCrash != monthAttempts) {
            failures.add(
                "[sdk=$expectedSdk] 预期 $monthAttempts 例已知月历 setAlpha 崩溃，实际命中 $knownMonthCrash 例",
            )
        }
        assertTrue(failures.take(10).joinToString("\n"), failures.isEmpty())
    }
}

@RunWith(org.robolectric.RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@org.robolectric.annotation.Config(
    sdk = [26],
    fontScale = 1.0f,
    qualifiers = "w360dp-h640dp-xhdpi",
    instrumentedPackages = ["com.daoban.shiftassistantpro"],
)
class WidgetSdk26CompatTest : WidgetJvmSdkCompatBase() {
    override val expectedSdk: Int = 26
}

@RunWith(org.robolectric.RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@org.robolectric.annotation.Config(
    sdk = [31],
    fontScale = 1.0f,
    qualifiers = "w360dp-h640dp-xhdpi",
    instrumentedPackages = ["com.daoban.shiftassistantpro"],
)
class WidgetSdk31CompatTest : WidgetJvmSdkCompatBase() {
    override val expectedSdk: Int = 31
}

@RunWith(org.robolectric.RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@org.robolectric.annotation.Config(
    sdk = [37],
    fontScale = 1.0f,
    qualifiers = "w360dp-h640dp-xhdpi",
    instrumentedPackages = ["com.daoban.shiftassistantpro"],
)
class WidgetSdk37CompatTest : WidgetJvmSdkCompatBase() {
    override val expectedSdk: Int = 37
}
