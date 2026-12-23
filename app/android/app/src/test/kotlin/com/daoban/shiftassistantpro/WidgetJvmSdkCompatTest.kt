package com.daoban.shiftassistantpro

import android.content.Context
import android.os.Build
import android.view.View
import android.widget.ImageView
import androidx.test.core.app.ApplicationProvider
import kotlin.math.abs
import org.junit.After
import org.junit.Assert.assertEquals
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

    // P0 回归（API 26–30 月历 `setAlpha(float)` 崩溃）：
    // `View.setAlpha(float)` 直到 API 31 才 `@RemotableViewMethod`，旧 API 上
    // `RemoteViews.apply` 抛 `ActionException`。修复为 API<31 改调
    // `ImageView.setImageAlpha(int)`（0..255，与 View alpha 逐档等价），API 31+ 保留
    // `setFloat("setAlpha")`。原「已知缺陷基线/计数」已删除：三档（含新增 API 30）
    // 一律按正常用例断言，不再吞异常。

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
                val todayIdx = snap.days.indexOfFirst { it.day == WidgetTestFixtures.ANCHOR_TODAY.toEpochDay() }
                val (lunarLines, noteLines) = WidgetRenderer.todayContentLines(
                    context, snap, todayIdx, f, w.toFloat(),
                )
                val plan = WidgetRenderer.todayScalePlan(
                    f, w.toFloat(), h.toFloat(), todoVisible, lunarLines, noteLines,
                )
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
        for ((f, w, h) in monthCases) {
            val label = "sdk=$expectedSdk month zh f=$f w=$w h=$h"
            WidgetJvmTestSupport.setEnv(f, true)
            val root = WidgetJvmTestSupport.renderAndLayout(
                context, monthSnap, WidgetVariant.MONTH, widgetId++, w, h,
            )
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
        assertTrue(failures.take(10).joinToString("\n"), failures.isEmpty())
    }

    /**
     * 月历胶囊 alpha 语义（P0 的语义回归，不止「不抛异常」）：
     *  - 相邻月 0.45 / 当月周末非今天 0.85 / 其余 1.0；
     *  - API 31+：仍走 `setFloat("setAlpha")` → `view.alpha` 精确等于档位，`imageAlpha` 保持默认 255；
     *  - API<31：走 `setImageAlpha(int)` → `imageAlpha == round(档位×255)`（115 / 217 / 255），
     *    `view.alpha` 保持 1.0；换算误差 ≤ 0.5/255（8 位量化边界）。
     */
    @Test
    fun monthPillAlphaSemanticsOnThisApi() {
        val snap = WidgetTestFixtures.snapshot(context, zh = true, themeMode = "system")
        WidgetJvmTestSupport.setEnv(1.0f, true)
        val id = widgetId++
        val root = WidgetJvmTestSupport.renderAndLayout(
            context, snap, WidgetVariant.MONTH, id, 351, 498,
        )
        val first = WidgetRenderer.displayedMonth(context, id, snap)
        val gridStart = first.minusDays((first.dayOfWeek.value - 1).toLong())
        val todayEpoch = WidgetTestFixtures.ANCHOR_TODAY.toEpochDay()
        var adj = 0
        var weekend = 0
        var normal = 0
        for (slot in 0 until 42) {
            val slotId = context.resources.getIdentifier("wg_m_slot${slot + 1}", "id", context.packageName)
            val slotView = root.findViewById<View?>(slotId) ?: continue
            val pill = slotView.findViewById<ImageView?>(R.id.wg_mc_pill) ?: continue
            if (!WidgetJvmTestSupport.isVisible(root, pill)) continue
            val date = gridStart.plusDays(slot.toLong())
            val inMonth = date.year == first.year && date.monthValue == first.monthValue
            val isToday = date.toEpochDay() == todayEpoch
            val isWeekend = date.dayOfWeek.value >= 6
            val expected = when {
                !inMonth -> 0.45f
                isWeekend && !isToday -> 0.85f
                else -> 1f
            }
            when {
                !inMonth -> adj++
                isWeekend && !isToday -> weekend++
                else -> normal++
            }
            val label = "sdk=$expectedSdk slot=${slot + 1} date=$date expected=$expected"
            if (Build.VERSION.SDK_INT >= 31) {
                assertEquals("$label view.alpha", expected, pill.alpha, 0f)
                assertEquals("$label API31+ 应保留 setFloat 路径（imageAlpha 默认 255）", 255, pill.imageAlpha)
            } else {
                val expectedInt = Math.round(expected * 255f)
                assertEquals("$label imageAlpha", expectedInt, pill.imageAlpha)
                assertEquals("$label API<31 不应改 view.alpha", 1f, pill.alpha, 0f)
                assertTrue(
                    "$label 8 位量化误差过大: imageAlpha=${pill.imageAlpha}",
                    abs(pill.imageAlpha / 255f - expected) <= 0.5f / 255f + 1e-6f,
                )
            }
        }
        assertTrue("应覆盖相邻月格（实际 $adj）", adj > 0)
        assertTrue("应覆盖当月周末非今天格（实际 $weekend）", weekend > 0)
        assertTrue("应覆盖普通/今天格（实际 $normal）", normal > 0)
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
                        val root = WidgetJvmTestSupport.renderAndLayout(
                            context, snap, variant, widgetId++, w, h,
                        )
                        val allow = if (variant == WidgetVariant.TODAY) setOf(R.id.wg_tc_note) else emptySet()
                        val issues = WidgetJvmTestSupport.textIssues(root, allow) +
                            WidgetJvmTestSupport.boundsIssues(root)
                        if (issues.isNotEmpty()) failures.add("[$label] ${issues.take(8).joinToString("; ")}")
                    }
                }
            }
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
    sdk = [30],
    fontScale = 1.0f,
    qualifiers = "w360dp-h640dp-xhdpi",
    instrumentedPackages = ["com.daoban.shiftassistantpro"],
)
class WidgetSdk30CompatTest : WidgetJvmSdkCompatBase() {
    override val expectedSdk: Int = 30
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
