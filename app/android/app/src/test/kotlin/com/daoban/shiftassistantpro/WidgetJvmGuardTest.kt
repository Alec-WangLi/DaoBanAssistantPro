package com.daoban.shiftassistantpro

import android.content.Context
import android.text.TextUtils
import android.util.TypedValue
import android.view.View
import android.widget.FrameLayout
import android.widget.TextView
import androidx.test.core.app.ApplicationProvider
import kotlin.math.abs
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

/**
 * 原生小组件 JVM 结构护栏（Robolectric NATIVE + 真实 RemoteViews.apply）。
 *
 * 验证的是**实际 measure/layout 后的结构不变量**（非像素比对，跨平台/字体微小差异不假红）：
 *  - 今日卡 / 周条 / 月历在真实 AppWidgetOptions 宽高 × 常见与最坏宽度 × 系统字号
 *    0.85/1.0/1.15/1.3/2.0 × 中/英文下：
 *      · 可见 TextView 不省略、不横向超行宽、不纵向裁切；
 *      · 可见子视图不越出直接父容器与卡片根（关键控件不被卡底切掉）；
 *      · 关键控件按渲染 plan（`todayScalePlan` / `weekScalePlan`）的档位正确显示/隐藏；
 *  - 与 Dart 侧 `widget_font_scale_guard_test` 的纯函数数学护栏互补：那边算公式，
 *    这边量真实 Android 排版（字体/行高/取整/RemoteViews 序列化后真正生效的属性）。
 *
 * 不比对 bitmaps；截图产物由 [WidgetProbeTest] 负责。
 */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(
    sdk = [37],
    fontScale = 1.0f,
    qualifiers = "w360dp-h640dp-xhdpi",
    instrumentedPackages = ["com.daoban.shiftassistantpro"],
)
class WidgetJvmGuardTest {

    private val context: Context get() = ApplicationProvider.getApplicationContext()
    private var nextWidgetId = 9000

    private val fontScales = listOf(0.85f, 1.0f, 1.15f, 1.3f, 2.0f)
    private val allWidths = listOf(260, 275, 320, 351, 360, 393, 412)
    private val edgeWidths = listOf(260, 351, 412)

    @Before
    fun lockClock() {
        WidgetJvmTestSupport.lockClock()
    }

    @After
    fun tearDown() {
        WidgetJvmTestSupport.resetEnv()
    }

    /**
     * 已知缺陷基线（burndown）：本批次只做探针/护栏，不改 `WidgetRenderer` 的业务排版
     * 常量（批次 3 的真机校准值），所以真实 AOSP 字体下已存在的 29 个今日卡溢出用例先按
     * 「带签名的已知缺陷」登记 —— 不删用例、不放宽断言：
     *  - 新出现的失败（不在基线里）依然红；
     *  - 已知用例变得更糟（签名集合变化）红；
     *  - 已修复（不再失败）也红，提示把该条从基线删掉，防止回潮。
     * 根因（详见 docs/decisions/widget.md「无真机 JVM 渲染测试」）：
     *  ① 垂直两段模型对行盒高度的估值比 AOSP 字体实测低（NotoSans 行高约 1.45em）；
     *     260–320dp 窄卡把农历/备注折成两行后，s≥1.15 会把底部工资行挤出卡片；
     *     250dp 短卡（Android<12）在 MINIMAL 档同样顶出。
     *  ② 260dp 卡「本月统计」单行未进宽度预算，s≥1.15（英文）/1.3（中文）时省略。
     * 键 = checkToday 的 caseKey；值 = 期望的 (问题类型:控件 id) 集合。
     */
    private val knownTodayDefects: Map<String, Set<String>> = mapOf(
        "zh f=1.15 w=260 h=396 todo=false" to setOf("ZERO_SIZE:wg_tc_work_payday:137x0", "ZERO_SIZE:wg_tc_work_salary:275x0"),
        "zh f=1.15 w=275 h=396 todo=false" to setOf("ZERO_SIZE:wg_tc_work_payday:137x0", "ZERO_SIZE:wg_tc_work_salary:305x0"),
        "zh f=1.15 w=320 h=396 todo=true" to setOf("VERTICAL_CLIP_INK:wg_tc_work_salary:px=5"),
        "zh f=1.15 w=320 h=396 todo=false" to setOf("VERTICAL_CLIP_INK:wg_tc_work_salary:px=5"),
        "zh f=1.3 w=260 h=396 todo=false" to setOf("ELLIPSIZED:wg_tc_tally:chars=3", "VERTICAL_CLIP_INK:wg_tc_work_hours:px=13", "ZERO_SIZE:wg_tc_work_payday:142x0", "ZERO_SIZE:wg_tc_work_salary:270x0"),
        "zh f=1.3 w=275 h=396 todo=false" to setOf("VERTICAL_CLIP_INK:wg_tc_work_hours:px=14", "ZERO_SIZE:wg_tc_work_payday:142x0", "ZERO_SIZE:wg_tc_work_salary:300x0"),
        "zh f=1.3 w=320 h=396 todo=true" to setOf("VERTICAL_CLIP_INK:wg_tc_work_payday:px=21", "VERTICAL_CLIP_INK:wg_tc_work_salary:px=26"),
        "zh f=1.3 w=320 h=396 todo=false" to setOf("VERTICAL_CLIP_INK:wg_tc_work_payday:px=21", "VERTICAL_CLIP_INK:wg_tc_work_salary:px=26"),
        "zh f=2.0 w=260 h=396 todo=false" to setOf("ELLIPSIZED:wg_tc_tally:chars=3", "VERTICAL_CLIP_INK:wg_tc_work_hours:px=13", "ZERO_SIZE:wg_tc_work_payday:142x0", "ZERO_SIZE:wg_tc_work_salary:270x0"),
        "zh f=2.0 w=275 h=396 todo=false" to setOf("VERTICAL_CLIP_INK:wg_tc_work_hours:px=14", "ZERO_SIZE:wg_tc_work_payday:142x0", "ZERO_SIZE:wg_tc_work_salary:300x0"),
        "zh f=2.0 w=320 h=396 todo=true" to setOf("VERTICAL_CLIP_INK:wg_tc_work_payday:px=21", "VERTICAL_CLIP_INK:wg_tc_work_salary:px=26"),
        "zh f=2.0 w=320 h=396 todo=false" to setOf("VERTICAL_CLIP_INK:wg_tc_work_payday:px=21", "VERTICAL_CLIP_INK:wg_tc_work_salary:px=26"),
        "zh f=1.15 w=351 h=250 todo=true" to setOf("VERTICAL_CLIP_INK:wg_tc_work_payday:px=23", "VERTICAL_CLIP_INK:wg_tc_work_salary:px=28"),
        "zh f=1.15 w=412 h=250 todo=true" to setOf("VERTICAL_CLIP_INK:wg_tc_work_payday:px=23", "VERTICAL_CLIP_INK:wg_tc_work_salary:px=28"),
        "zh f=1.3 w=351 h=250 todo=true" to setOf("VERTICAL_CLIP_INK:wg_tc_work_payday:px=23", "VERTICAL_CLIP_INK:wg_tc_work_salary:px=28"),
        "zh f=1.3 w=412 h=250 todo=true" to setOf("VERTICAL_CLIP_INK:wg_tc_work_payday:px=23", "VERTICAL_CLIP_INK:wg_tc_work_salary:px=28"),
        "zh f=2.0 w=351 h=250 todo=true" to setOf("VERTICAL_CLIP_INK:wg_tc_work_payday:px=23", "VERTICAL_CLIP_INK:wg_tc_work_salary:px=28"),
        "zh f=2.0 w=412 h=250 todo=true" to setOf("VERTICAL_CLIP_INK:wg_tc_work_payday:px=23", "VERTICAL_CLIP_INK:wg_tc_work_salary:px=28"),
        "en f=1.15 w=260 h=396 todo=false" to setOf("ELLIPSIZED:wg_tc_tally:chars=3", "VERTICAL_CLIP_INK:wg_tc_work_salary:px=14"),
        "en f=1.3 w=260 h=396 todo=false" to setOf("ELLIPSIZED:wg_tc_tally:chars=4", "VERTICAL_CLIP_INK:wg_tc_work_salary:px=33"),
        "en f=1.3 w=275 h=396 todo=false" to setOf("VERTICAL_CLIP_INK:wg_tc_work_salary:px=33"),
        "en f=2.0 w=260 h=396 todo=false" to setOf("ELLIPSIZED:wg_tc_tally:chars=4", "VERTICAL_CLIP_INK:wg_tc_work_salary:px=33"),
        "en f=2.0 w=275 h=396 todo=false" to setOf("VERTICAL_CLIP_INK:wg_tc_work_salary:px=33"),
        "en f=1.15 w=351 h=250 todo=true" to setOf("VERTICAL_CLIP_INK:wg_tc_work_salary:px=3"),
        "en f=1.15 w=412 h=250 todo=true" to setOf("VERTICAL_CLIP_INK:wg_tc_work_salary:px=3"),
        "en f=1.3 w=351 h=250 todo=true" to setOf("VERTICAL_CLIP_INK:wg_tc_work_salary:px=3"),
        "en f=1.3 w=412 h=250 todo=true" to setOf("VERTICAL_CLIP_INK:wg_tc_work_salary:px=3"),
        "en f=2.0 w=351 h=250 todo=true" to setOf("VERTICAL_CLIP_INK:wg_tc_work_salary:px=3"),
        "en f=2.0 w=412 h=250 todo=true" to setOf("VERTICAL_CLIP_INK:wg_tc_work_salary:px=3"),
    )

    /**
     * 确定性夜班（长中英时间串）已知缺陷基线：与主矩阵同源、带量级签名，独立键名
     * （`zh-night`/`en-night`）。新失败 / 签名变糟 / 修复未删基线都红。
     */
    private val knownTodayNightDefects: Map<String, Set<String>> = mapOf(
        "zh-night f=1.15 w=320 h=396" to setOf(
            "VERTICAL_CLIP_INK:wg_tc_work_payday:px=4",
            "VERTICAL_CLIP_INK:wg_tc_work_salary:px=8",
        ),
        "zh-night f=1.3 w=320 h=396" to setOf(
            "VERTICAL_CLIP_INK:wg_tc_work_payday:px=25",
            "VERTICAL_CLIP_INK:wg_tc_work_salary:px=30",
        ),
        "zh-night f=2.0 w=320 h=396" to setOf(
            "VERTICAL_CLIP_INK:wg_tc_work_payday:px=25",
            "VERTICAL_CLIP_INK:wg_tc_work_salary:px=30",
        ),
    )

    /**
     * 缺陷签名 = 问题类型 + 控件 id + **量级**（省略字数 / 墨迹越界 px / 超行宽 px /
     * 超行数 / 零尺寸值 / 几何越界 px）。只记「类型:控件」会放行同一控件溢出恶化；
     * 这里带量级，恶化（如省略 2 字→5 字、裁切 4px→12px）签名变化 → 红。
     * 检测器/测试夹具改格式时同步这里。
     */
    private fun issueSignature(issue: String): String? {
        val view = Regex("#(wg_\\w+)").find(issue)?.groupValues?.get(1) ?: return null
        Regex("\\bELLIPSIZED\\((\\d+)\\)").find(issue)?.let {
            return "ELLIPSIZED:$view:chars=${it.groupValues[1]}"
        }
        if (issue.startsWith("VERTICAL_CLIP_INK ")) {
            val top = Regex("inkTop=(-?\\d+)").find(issue)?.groupValues?.get(1)?.toInt() ?: return null
            val bottom = Regex("inkBottom=(-?\\d+)").find(issue)?.groupValues?.get(1)?.toInt() ?: return null
            val boxH = Regex("boxH=(\\d+)").find(issue)?.groupValues?.get(1)?.toInt() ?: return null
            val overflow = maxOf(0, -top, bottom - boxH)
            return "VERTICAL_CLIP_INK:$view:px=$overflow"
        }
        if (issue.startsWith("LINE_OVERFLOW ")) {
            val lineW = Regex("lineW=(-?[0-9.]+)").find(issue)?.groupValues?.get(1)?.toDoubleOrNull() ?: return null
            val availW = Regex("availW=(-?\\d+)").find(issue)?.groupValues?.get(1)?.toIntOrNull() ?: return null
            val px = kotlin.math.ceil(lineW - availW).toInt().coerceAtLeast(0)
            return "LINE_OVERFLOW:$view:px=$px"
        }
        if (issue.startsWith("MAX_LINES_EXCEEDED ")) {
            val lines = Regex("lines=(\\d+)").find(issue)?.groupValues?.get(1)?.toIntOrNull() ?: return null
            val maxLines = Regex("maxLines=(\\d+)").find(issue)?.groupValues?.get(1)?.toIntOrNull() ?: return null
            return "MAX_LINES_EXCEEDED:$view:over=${lines - maxLines}"
        }
        if (issue.startsWith("ZERO_SIZE ")) {
            val dims = Regex("ZERO_SIZE \\S+ (-?\\d+)x(-?\\d+)").find(issue) ?: return null
            return "ZERO_SIZE:$view:${dims.groupValues[1]}x${dims.groupValues[2]}"
        }
        if (issue.startsWith("OUT_OF_CARD ")) {
            // OUT_OF_CARD $name rect=(x1,y1,x2,y2) card=WxH
            val nums = Regex("-?[0-9]+(?:\\.[0-9]+)?").findAll(issue.substringAfter("rect="))
                .map { it.value.toDouble() }.take(6).toList()
            if (nums.size < 6) return null
            val overflow = maxOf(-nums[0], -nums[1], nums[2] - nums[4], nums[3] - nums[5], 0.0)
            return "OUT_OF_CARD:$view:px=${kotlin.math.ceil(overflow).toInt()}"
        }
        if (issue.startsWith("OUT_OF_PARENT ")) {
            // OUT_OF_PARENT $name rect=(x1,y1,x2,y2) parent=Name#res (px1,py1,px2,py2)
            val groups = Regex("\\(([^)]*)\\)").findAll(issue).map { g ->
                g.groupValues[1].split(",").mapNotNull { it.trim().toDoubleOrNull() }
            }.toList()
            if (groups.size < 2 || groups[0].size < 4 || groups[1].size < 4) return null
            val r = groups[0]; val pr = groups[1]
            val overflow = maxOf(pr[0] - r[0], pr[1] - r[1], r[2] - pr[2], r[3] - pr[3], 0.0)
            return "OUT_OF_PARENT:$view:px=${kotlin.math.ceil(overflow).toInt()}"
        }
        return null
    }

    // ── 确定性：时钟/日期锚点与源码禁墙钟 ─────────────────────────────

    @Test
    fun clockAndFixturesAreDeterministicAndAnchoredToDayShift() {
        val (date, ms) = WidgetJvmTestSupport.clockReadout()
        assertEquals("Robolectric 时钟未锁到锚点日", WidgetTestFixtures.ANCHOR_TODAY, date)
        assertEquals("Robolectric 时钟未锁到锚点毫秒", WidgetTestFixtures.ANCHOR_MILLIS, ms)
        val epoch = WidgetTestFixtures.ANCHOR_TODAY.toEpochDay()
        val zhDay = WidgetTestFixtures.snapshot(context, zh = true).days.first { it.day == epoch }
        assertFalse("锚点日必须是白班（不能是休班）", zhDay.isRest)
        assertEquals("08:30–20:30", zhDay.timeRange)
        val enDay = WidgetTestFixtures.snapshot(context, zh = false).days.first { it.day == epoch }
        assertFalse("锚点日（英文）必须是白班", enDay.isRest)
        assertEquals("08:30–20:30", enDay.timeRange)
        // 确定性夜班固定用例：不依赖运行日期，覆盖长中/英时间串
        val zhNight = WidgetTestFixtures.snapshot(context, zh = true, todayNight = true).days.first { it.day == epoch }
        assertFalse(zhNight.isRest)
        assertTrue("中文夜班时间串异常：${zhNight.timeRange}", zhNight.timeRange?.contains("次日") == true)
        val enNight = WidgetTestFixtures.snapshot(context, zh = false, todayNight = true).days.first { it.day == epoch }
        assertFalse(enNight.isRest)
        assertTrue("英文夜班时间串异常：${enNight.timeRange}", enNight.timeRange?.contains("next day") == true)
    }

    @Test
    fun testSourcesDoNotCallWallClock() {
        // 夹具/断言不许摸系统墙钟（LocalDate.now/System.currentTimeMillis 等），否则矩阵随日期漂移。
        // 唯一例外：WidgetJvmTestSupport.kt 的锁时钟管线（lockClock/clockReadout）。
        val dir = sequenceOf(
            java.io.File("src/test/kotlin/com/daoban/shiftassistantpro"),
            java.io.File("app/src/test/kotlin/com/daoban/shiftassistantpro"),
        ).firstOrNull { it.isDirectory }
            ?: fail("找不到测试源码目录（工作目录 ${java.io.File(".").absolutePath}）").let { error("unreachable") }
        val forbidden = listOf(
            // 拆开拼接，免得扫描器命中本行自己
            "LocalDate" + ".now(", "System" + ".currentTimeMillis(", "TimeOfDay" + ".now(",
            "Instant" + ".now(", "ZonedDateTime" + ".now(", "LocalDateTime" + ".now(",
        )
        val hits = ArrayList<String>()
        var scanned = 0
        for (f in dir.listFiles { x -> x.name.endsWith(".kt") }.orEmpty().sortedBy { it.name }) {
            if (f.name == "WidgetJvmTestSupport.kt") continue
            scanned++
            val code = stripKotlinComments(f.readText())
            code.lines().forEachIndexed { i, line ->
                for (bad in forbidden) {
                    if (line.contains(bad)) hits.add("${f.name}:${i + 1} $bad")
                }
            }
        }
        assertTrue("没扫到测试源码", scanned >= 4)
        assertTrue("测试源码出现墙钟调用（应改用 WidgetTestFixtures 锚点）：$hits", hits.isEmpty())
    }

    private fun stripKotlinComments(src: String): String =
        src.replace(Regex("/\\*.*?\\*/", RegexOption.DOT_MATCHES_ALL), " ")
            .replace(Regex("(?m)//.*$"), " ")

    // ── 确定性夜班（长中英时间串）─ 7 宽 × 5 字号 × 中英 ────────────────

    @Test
    fun todayNightShiftLongTimeStringClean() {
        val failures = ArrayList<String>()
        val seenKnown = HashSet<String>()
        var cases = 0
        val widgetId = nextWidgetId++
        for (zh in listOf(true, false)) {
            val lang = if (zh) "zh" else "en"
            val snap = WidgetTestFixtures.snapshot(context, zh = zh, todayNight = true)
            for (f in fontScales) {
                WidgetJvmTestSupport.setEnv(f, zh)
                for (w in allWidths) {
                    cases++
                    val key = "$lang-night f=$f w=$w h=396"
                    checkToday(
                        widgetId, snap, label = "today-night $key", caseKey = key,
                        widthDp = w, heightDp = 396, fontScale = f, todo = true,
                        failures = failures, seenKnown = seenKnown,
                        baseline = knownTodayNightDefects,
                    )
                }
            }
        }
        val stale = knownTodayNightDefects.keys - seenKnown
        if (stale.isNotEmpty()) failures.add("[baseline] 夜班基线条目未命中：$stale")
        if (failures.isEmpty() && seenKnown.isNotEmpty()) {
            println("today night-shift matrix: ${seenKnown.size} known-defect case(s) tracked by baseline")
        }
        assertNoFailures("today night-shift matrix ($cases cases)", failures)
    }

    // ── 检测器自证：防止护栏空转（假绿） ──────────────────────────────────

    @Test
    fun detectorCatchesEllipsisVerticalClipAndBoundsOverflow() {
        val ctx = context
        // 1) 窄盒单行省略
        val tv = TextView(ctx).apply {
            text = "这是一段绝对放不下的很长很长的文字"
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            setTextSize(TypedValue.COMPLEX_UNIT_DIP, 20f)
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
            )
        }
        val root = FrameLayout(ctx)
        root.addView(tv)
        root.measure(
            View.MeasureSpec.makeMeasureSpec(60, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(60, View.MeasureSpec.EXACTLY),
        )
        root.layout(0, 0, 60, 60)
        val textIssues = WidgetJvmTestSupport.textIssues(root)
        assertTrue(
            "detector must flag ELLIPSIZED, got: $textIssues",
            textIssues.any { it.contains("ELLIPSIZED") },
        )

        // 2) 固定高盒子里的纵向裁切
        val clipped = TextView(ctx).apply {
            text = "第一行\n第二行\n第三行"
            setTextSize(TypedValue.COMPLEX_UNIT_DIP, 20f)
            layoutParams = FrameLayout.LayoutParams(60, 20)
        }
        val root2 = FrameLayout(ctx)
        root2.addView(clipped)
        root2.measure(
            View.MeasureSpec.makeMeasureSpec(60, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(40, View.MeasureSpec.EXACTLY),
        )
        root2.layout(0, 0, 60, 40)
        val vertical = WidgetJvmTestSupport.textIssues(root2)
        assertTrue(
            "detector must flag VERTICAL_CLIP, got: $vertical",
            vertical.any { it.contains("VERTICAL_CLIP") },
        )

        // 3) 子视图越出父容器 / 卡片根
        val wide = View(ctx).apply {
            layoutParams = FrameLayout.LayoutParams(200, 20)
        }
        val root3 = FrameLayout(ctx)
        root3.addView(wide)
        root3.measure(
            View.MeasureSpec.makeMeasureSpec(80, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(40, View.MeasureSpec.EXACTLY),
        )
        root3.layout(0, 0, 80, 40)
        val bounds = WidgetJvmTestSupport.boundsIssues(root3)
        assertTrue(
            "detector must flag OUT_OF_CARD / OUT_OF_PARENT, got: $bounds",
            bounds.any { it.contains("OUT_OF_CARD") },
        )

        // 4) 已知缺陷签名必须带量级：同控件同类型、更严重（省略更多字 / 裁切更多 px）要不同签名
        val mildEllipsis = issueSignature("ELLIPSIZED(2) TextView#wg_tc_tally text=\"x\" width=10 availW=5")
        val worseEllipsis = issueSignature("ELLIPSIZED(5) TextView#wg_tc_tally text=\"x\" width=10 availW=5")
        assertTrue("mild=$mildEllipsis worse=$worseEllipsis", mildEllipsis != null && worseEllipsis != null)
        assertTrue("同控件更严重的省略必须换签名: $mildEllipsis vs $worseEllipsis", mildEllipsis != worseEllipsis)
        val mildClip = issueSignature(
            "VERTICAL_CLIP_INK TextView#wg_tc_work_salary inkTop=0 inkBottom=40 boxH=36 text=\"x\" layoutH=41 availH=36 lines=1",
        )
        val worseClip = issueSignature(
            "VERTICAL_CLIP_INK TextView#wg_tc_work_salary inkTop=0 inkBottom=52 boxH=36 text=\"x\" layoutH=41 availH=36 lines=1",
        )
        assertTrue("mild=$mildClip worse=$worseClip", mildClip != null && worseClip != null)
        assertTrue("同控件更严重的裁切必须换签名: $mildClip vs $worseClip", mildClip != worseClip)
        assertEquals(
            "VERTICAL_CLIP_INK:wg_tc_work_salary:px=4",
            mildClip,
        )
        assertEquals(
            "VERTICAL_CLIP_INK:wg_tc_work_salary:px=16",
            worseClip,
        )
    }

    @Test
    fun environmentOverridesReallyApply() {
        // 字号/语言 qualifiers 的循环必须真的改到 Resources 配置，否则矩阵是假覆盖。
        WidgetJvmTestSupport.setEnv(1.3f, zh = false)
        val cfg = context.resources.configuration
        assertTrue(
            "fontScale override did not apply: ${cfg.fontScale}",
            abs(cfg.fontScale - 1.3f) < 0.01f,
        )
        val locale = cfg.locales[0]
        assertTrue("locale override did not apply: $locale", locale.language == "en")
        WidgetJvmTestSupport.setEnv(0.85f, zh = true)
        val cfg2 = context.resources.configuration
        assertTrue("fontScale 0.85 not applied: ${cfg2.fontScale}", abs(cfg2.fontScale - 0.85f) < 0.01f)
        assertTrue("zh locale not applied: ${cfg2.locales[0]}", cfg2.locales[0].language == "zh")
    }

    // ── 今日卡矩阵 ────────────────────────────────────────────────────────

    @Test
    fun todayCardMatrixNoClippingOrOverflow() {
        val failures = ArrayList<String>()
        val seenKnown = HashSet<String>()
        var cases = 0
        val widgetId = nextWidgetId++

        for (zh in listOf(true, false)) {
            val lang = if (zh) "zh" else "en"
            val snaps = mapOf(
                true to WidgetTestFixtures.snapshot(context, zh = zh, withTodo = true),
                false to WidgetTestFixtures.snapshot(context, zh = zh, withTodo = false),
            )
            // 常规 4×4 高度（实测校准 396dp）全宽度 × 全字号 × 有待办/无待办
            for (f in fontScales) {
                WidgetJvmTestSupport.setEnv(f, zh)
                for (w in allWidths) {
                    for (todo in listOf(true, false)) {
                        cases++
                        val key = "$lang f=$f w=$w h=396 todo=$todo"
                        checkToday(
                            widgetId, snaps.getValue(todo), label = "today $key", caseKey = key,
                            widthDp = w, heightDp = 396, fontScale = f, todo = todo,
                            failures = failures, seenKnown = seenKnown,
                        )
                    }
                }
            }
            // 短卡：Android<12 minHeight 250 / 旧 4×3 291 / 320 / 360 / 420；边缘宽度 × 全字号
            for (f in fontScales) {
                WidgetJvmTestSupport.setEnv(f, zh)
                for (h in listOf(250, 291, 320, 360, 420)) {
                    for (w in edgeWidths) {
                        cases++
                        val key = "$lang f=$f w=$w h=$h todo=true"
                        checkToday(
                            widgetId, snaps.getValue(true), label = "today $key", caseKey = key,
                            widthDp = w, heightDp = h, fontScale = f, todo = true,
                            failures = failures, seenKnown = seenKnown,
                        )
                    }
                }
            }
        }
        val staleBaseline = knownTodayDefects.keys - seenKnown
        if (staleBaseline.isNotEmpty()) {
            failures.add("[baseline] 基线条目未命中（用例已不存在？）：$staleBaseline")
        }
        if (failures.isEmpty() && seenKnown.isNotEmpty()) {
            println("todayCard matrix: ${seenKnown.size} known-defect case(s) tracked by baseline (not regressions)")
        }
        assertNoFailures("todayCard matrix ($cases cases)", failures)
    }

    @Test
    fun todayCardCountingChronometerAndExplicitThemes() {
        val failures = ArrayList<String>()
        var cases = 0
        val widgetId = nextWidgetId++
        for (zh in listOf(true, false)) {
            val lang = if (zh) "zh" else "en"
            val counting = WidgetTestFixtures.snapshot(context, zh = zh, counting = true)
            for (f in listOf(0.85f, 1.0f, 2.0f)) {
                WidgetJvmTestSupport.setEnv(f, zh)
                for (w in listOf(260, 351, 412)) {
                    cases++
                    val label = "today-counting $lang f=$f w=$w h=396"
                    val root = WidgetJvmTestSupport.renderAndLayout(
                        context, counting, WidgetVariant.TODAY, widgetId, w, 396,
                    )
                    val extra = ArrayList<String>()
                    extra.addAll(WidgetJvmTestSupport.requireVisible(root, "work_status", R.id.wg_tc_work_status))
                    extra.addAll(WidgetJvmTestSupport.requireVisible(root, "chrono", R.id.wg_tc_work_chrono))
                    extra.addAll(WidgetJvmTestSupport.requireVisible(root, "tally", R.id.wg_tc_tally))
                    extra.addAll(WidgetJvmTestSupport.requireVisible(root, "hours", R.id.wg_tc_work_hours))
                    extra.addAll(WidgetJvmTestSupport.requireVisible(root, "salary", R.id.wg_tc_work_salary))
                    val issues = WidgetJvmTestSupport.textIssues(root, setOf(R.id.wg_tc_note)) +
                        WidgetJvmTestSupport.boundsIssues(root) + extra
                    if (issues.isNotEmpty()) failures.add("[$label] $issues")
                }
            }
            // 显式 light / dark 主题（走烤死色路径）；system 已由主矩阵覆盖
            for (theme in listOf("light", "dark")) {
                WidgetJvmTestSupport.setEnv(1.0f, zh)
                val snap = WidgetTestFixtures.snapshot(context, zh = zh, themeMode = theme)
                cases++
                val label = "today-theme $lang theme=$theme"
                val root = WidgetJvmTestSupport.renderAndLayout(
                    context, snap, WidgetVariant.TODAY, widgetId, 351, 396,
                )
                val issues = WidgetJvmTestSupport.textIssues(root, setOf(R.id.wg_tc_note)) +
                    WidgetJvmTestSupport.boundsIssues(root) +
                    WidgetJvmTestSupport.requireVisible(root, "tally", R.id.wg_tc_tally)
                if (issues.isNotEmpty()) failures.add("[$label] $issues")
            }
        }
        assertNoFailures("todayCard counting/theme ($cases cases)", failures)
    }

    private fun checkToday(
        widgetId: Int,
        snap: WidgetStore.Snapshot,
        label: String,
        caseKey: String,
        widthDp: Int,
        heightDp: Int,
        fontScale: Float,
        todo: Boolean,
        failures: MutableList<String>,
        seenKnown: MutableSet<String>,
        baseline: Map<String, Set<String>> = knownTodayDefects,
    ) {
        val root = WidgetJvmTestSupport.renderAndLayout(
            context, snap, WidgetVariant.TODAY, widgetId, widthDp, heightDp,
        )
        val plan = WidgetRenderer.todayScalePlan(
            fontScale, widthDp.toFloat(), heightDp.toFloat(), todo,
        )
        val extra = ArrayList<String>()
        // 每档都必须保留：日期、班次、时间、本月统计、工作块全部三行（状态/倒计时、工时、发薪/工资）
        extra += WidgetJvmTestSupport.requireVisible(root, "date", R.id.wg_tc_date)
        extra += WidgetJvmTestSupport.requireVisible(root, "shift", R.id.wg_tc_shift)
        extra += WidgetJvmTestSupport.requireVisible(root, "time", R.id.wg_tc_time)
        extra += WidgetJvmTestSupport.requireVisible(root, "tally", R.id.wg_tc_tally)
        extra += WidgetJvmTestSupport.requireVisible(root, "work_block", R.id.wg_tc_work_block)
        extra += WidgetJvmTestSupport.requireVisible(root, "work_status", R.id.wg_tc_work_status)
        extra += WidgetJvmTestSupport.requireVisible(root, "work_hours", R.id.wg_tc_work_hours)
        extra += WidgetJvmTestSupport.requireVisible(root, "work_salary", R.id.wg_tc_work_salary)
        extra += WidgetJvmTestSupport.requireVisible(root, "today_text", R.id.wg_tc_today_text)
        if (todo) {
            extra += WidgetJvmTestSupport.requireVisible(root, "todo_wrap", R.id.wg_tc_todo_wrap)
            extra += WidgetJvmTestSupport.requireVisible(root, "todo_text", R.id.wg_tc_todo_text)
        } else {
            extra += WidgetJvmTestSupport.requireGone(root, "todo_wrap", R.id.wg_tc_todo_wrap)
        }
        when (plan.mode) {
            WidgetRenderer.TODAY_MODE_NORMAL -> {
                extra += WidgetJvmTestSupport.requireVisible(root, "lunar", R.id.wg_tc_lunar)
                extra += WidgetJvmTestSupport.requireVisible(root, "crew_row", R.id.wg_tc_crew_row)
                extra += WidgetJvmTestSupport.requireVisible(root, "user_note", R.id.wg_tc_user_note)
                extra += WidgetJvmTestSupport.requireGone(root, "chrono", R.id.wg_tc_work_chrono)
            }
            WidgetRenderer.TODAY_MODE_COMPACT -> {
                extra += WidgetJvmTestSupport.requireVisible(root, "lunar", R.id.wg_tc_lunar)
                extra += WidgetJvmTestSupport.requireGone(root, "crew_row", R.id.wg_tc_crew_row)
                extra += WidgetJvmTestSupport.requireGone(root, "user_note", R.id.wg_tc_user_note)
                extra += WidgetJvmTestSupport.requireGone(root, "chrono", R.id.wg_tc_work_chrono)
            }
            WidgetRenderer.TODAY_MODE_MINIMAL -> {
                extra += WidgetJvmTestSupport.requireGone(root, "lunar", R.id.wg_tc_lunar)
                extra += WidgetJvmTestSupport.requireGone(root, "crew_row", R.id.wg_tc_crew_row)
                extra += WidgetJvmTestSupport.requireGone(root, "user_note", R.id.wg_tc_user_note)
                extra += WidgetJvmTestSupport.requireGone(root, "chrono", R.id.wg_tc_work_chrono)
            }
        }
        val issues = WidgetJvmTestSupport.textIssues(root, setOf(R.id.wg_tc_note)) +
            WidgetJvmTestSupport.boundsIssues(root) + extra
        val expected = baseline[caseKey]
        if (expected == null) {
            if (issues.isNotEmpty()) {
                failures.add("[$label] plan=${plan.scale}/${plan.mode} " + issues.joinToString("; "))
            }
            return
        }
        seenKnown.add(caseKey)
        if (issues.isEmpty()) {
            failures.add("[$label] KNOWN_DEFECT_FIXED 该缺陷已修复，请从 knownTodayDefects 删掉这个键")
            return
        }
        val unclassified = issues.filter { issueSignature(it) == null }
        if (unclassified.isNotEmpty()) {
            failures.add("[$label] KNOWN_DEFECT 出现未登记问题类别：$unclassified")
            return
        }
        val actual = issues.mapNotNull { issueSignature(it) }.toSet()
        if (actual != expected) {
            failures.add(
                "[$label] KNOWN_DEFECT_SIGNATURE_CHANGED expected=$expected actual=$actual " +
                    "details=" + issues.joinToString("; "),
            )
        }
    }

    // ── 周条矩阵 ──────────────────────────────────────────────────────────

    @Test
    fun weekStripMatrixNoClippingOrOverflow() {
        val failures = ArrayList<String>()
        var cases = 0
        val widgetId = nextWidgetId++
        val colIds = listOf(
            R.id.wg_ws_col1, R.id.wg_ws_col2, R.id.wg_ws_col3, R.id.wg_ws_col4,
            R.id.wg_ws_col5, R.id.wg_ws_col6, R.id.wg_ws_col7,
        )
        for (zh in listOf(true, false)) {
            val lang = if (zh) "zh" else "en"
            val snap = WidgetTestFixtures.snapshot(context, zh = zh)
            // 常规 4×1 高度（89dp）全宽度 × 全字号
            val heightsByWidth: List<Pair<List<Int>, List<Int>>> = listOf(
                allWidths to listOf(89),
                edgeWidths to listOf(78, 50, 40), // 4×1 minHeight=40dp 等短卡
            )
            for (f in fontScales) {
                WidgetJvmTestSupport.setEnv(f, zh)
                for ((widths, heights) in heightsByWidth) {
                    for (w in widths) {
                        for (h in heights) {
                            cases++
                            val label = "week $lang f=$f w=$w h=$h"
                            val root = WidgetJvmTestSupport.renderAndLayout(
                                context, snap, WidgetVariant.WEEK_STRIP, widgetId, w, h,
                            )
                            val plan = WidgetRenderer.weekScalePlan(f, w.toFloat(), h.toFloat())
                            val extra = ArrayList<String>()
                            for ((i, colId) in colIds.withIndex()) {
                                extra += WidgetJvmTestSupport.requireVisible(root, "col${i + 1}", colId)
                                val col = root.findViewById<View?>(colId)
                                if (col != null) {
                                    val inCol = listOfNotNull(
                                        col.findViewById<View?>(R.id.wg_sc_day),
                                        col.findViewById<View?>(R.id.wg_sc_pill),
                                        col.findViewById<View?>(R.id.wg_sc_abbr),
                                    )
                                    for (v in inCol) {
                                        if (!WidgetJvmTestSupport.isVisible(root, v)) {
                                            extra += "invisible ${v.javaClass.simpleName} in col${i + 1}"
                                        }
                                    }
                                } else {
                                    extra += "missing col${i + 1}"
                                }
                            }
                            val weekdayId = R.id.wg_sc_weekday
                            // 7 列各有一枚 wg_sc_weekday；直接检查每列子视图可见性与 plan 一致。
                            if (plan.hideWeekday) {
                                val anyVisibleWeekday = colIds.any { colId ->
                                    val col = root.findViewById<View?>(colId)
                                    val wd = col?.findViewById<View?>(weekdayId)
                                    wd != null && WidgetJvmTestSupport.isVisible(root, wd)
                                }
                                if (anyVisibleWeekday) extra += "weekday visible although plan.hideWeekday=true"
                            } else {
                                for ((i, colId) in colIds.withIndex()) {
                                    val col = root.findViewById<View?>(colId)
                                    val wd = col?.findViewById<View?>(weekdayId)
                                    if (wd == null || !WidgetJvmTestSupport.isVisible(root, wd)) {
                                        extra += "weekday hidden in col${i + 1} although plan.hideWeekday=false"
                                    }
                                }
                            }
                            val issues = WidgetJvmTestSupport.textIssues(root) +
                                WidgetJvmTestSupport.boundsIssues(root) + extra
                            if (issues.isNotEmpty()) {
                                failures.add("[$label] plan=${plan.scale}/${plan.hideWeekday} " + issues.distinct().joinToString("; "))
                            }
                        }
                    }
                }
            }
        }
        assertNoFailures("weekStrip matrix ($cases cases)", failures)
    }

    // ── 月历矩阵 ──────────────────────────────────────────────────────────

    @Test
    fun monthCardMatrixNoClippingOrOverflow() {
        val failures = ArrayList<String>()
        var cases = 0
        val widgetId = nextWidgetId++
        for (zh in listOf(true, false)) {
            val lang = if (zh) "zh" else "en"
            val snap = WidgetTestFixtures.snapshot(context, zh = zh)
            val heightsByWidth: List<Pair<List<Int>, List<Int>>> = listOf(
                allWidths to listOf(498),
                edgeWidths to listOf(420, 320),
            )
            for (f in fontScales) {
                WidgetJvmTestSupport.setEnv(f, zh)
                for ((widths, heights) in heightsByWidth) {
                    for (w in widths) {
                        for (h in heights) {
                            cases++
                            val label = "month $lang f=$f w=$w h=$h"
                            val root = WidgetJvmTestSupport.renderAndLayout(
                                context, snap, WidgetVariant.MONTH, widgetId, w, h,
                            )
                            val extra = ArrayList<String>()
                            extra += WidgetJvmTestSupport.requireVisible(root, "title", R.id.wg_m_title)
                            extra += WidgetJvmTestSupport.requireVisible(root, "today", R.id.wg_m_today)
                            extra += WidgetJvmTestSupport.requireVisible(root, "today_text", R.id.wg_m_today_text)
                            for (i in 1..7) {
                                val id = context.resources.getIdentifier("wg_m_wd$i", "id", context.packageName)
                                extra += WidgetJvmTestSupport.requireVisible(root, "wd$i", id)
                            }
                            for (i in 1..42) {
                                val slotId = context.resources.getIdentifier("wg_m_slot$i", "id", context.packageName)
                                val slot = root.findViewById<View?>(slotId)
                                if (slot == null || !WidgetJvmTestSupport.isVisible(root, slot)) {
                                    extra += "missing/invisible slot$i"
                                    continue
                                }
                                for (childIdName in listOf("wg_mc_day", "wg_mc_pill", "wg_mc_abbr", "wg_mc_lunar")) {
                                    val cid = context.resources.getIdentifier(childIdName, "id", context.packageName)
                                    val child = slot.findViewById<View?>(cid)
                                    if (child == null || !WidgetJvmTestSupport.isVisible(root, child)) {
                                        extra += "slot$i missing/invisible $childIdName"
                                    }
                                }
                            }
                            val issues = WidgetJvmTestSupport.textIssues(root) +
                                WidgetJvmTestSupport.boundsIssues(root) + extra
                            if (issues.isNotEmpty()) {
                                failures.add("[$label] " + issues.distinct().take(20).joinToString("; "))
                            }
                        }
                    }
                }
            }
        }
        assertNoFailures("monthCard matrix ($cases cases)", failures)
    }

    // ── 高密度（3×）与暗色 smoke ─────────────────────────────────────────

    @Test
    fun xxhdpiDensitySmokeAllThreeCards() {
        val failures = ArrayList<String>()
        val widgetId = nextWidgetId++
        WidgetJvmTestSupport.setEnv(1.3f, zh = true, densityQualifier = "xxhdpi")
        val snap = WidgetTestFixtures.snapshot(context, zh = true, themeMode = "system")
        val cases = listOf(
            Triple(WidgetVariant.TODAY, 260, 396),
            Triple(WidgetVariant.TODAY, 351, 396),
            Triple(WidgetVariant.WEEK_STRIP, 260, 89),
            Triple(WidgetVariant.WEEK_STRIP, 351, 40),
            Triple(WidgetVariant.MONTH, 260, 498),
            Triple(WidgetVariant.MONTH, 351, 320),
        )
        for ((variant, w, h) in cases) {
            val label = "xxhdpi ${variant.name} w=$w h=$h"
            val root = WidgetJvmTestSupport.renderAndLayout(context, snap, variant, widgetId, w, h)
            val issues = WidgetJvmTestSupport.textIssues(root, setOf(R.id.wg_tc_note)) +
                WidgetJvmTestSupport.boundsIssues(root)
            if (issues.isNotEmpty()) failures.add("[$label] $issues")
        }
        assertNoFailures("xxhdpi smoke", failures)
    }

    private fun assertNoFailures(headline: String, failures: List<String>) {
        if (failures.isNotEmpty()) {
            val shown = failures.take(40).joinToString("\n  ")
            val more = if (failures.size > 40) "\n  … 还有 ${failures.size - 40} 条" else ""
            fail("$headline: ${failures.size} failing case(s):\n  $shown$more")
        }
    }
}
