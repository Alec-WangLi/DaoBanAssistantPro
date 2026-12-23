package com.daoban.shiftassistantpro

import android.appwidget.AppWidgetManager
import android.content.Context
import android.os.Bundle
import android.os.SystemClock
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.TextView
import java.time.LocalDate
import java.util.Locale
import kotlin.math.roundToInt
import org.robolectric.RuntimeEnvironment

/**
 * 原生小组件 JVM 渲染护栏的公共工具：真实 RemoteViews apply + measure/layout，
 * 并检查**结构不变量**（不比对像素，避免字体/平台渲染差异假红）：
 *  - 可见 TextView 不出现省略号、行宽不超排版宽、行高不被纵向裁切；
 *  - 可见子视图不越出卡片根 / 直接父容器；
 *  - 关键控件在该显示时可见。
 */
internal object WidgetJvmTestSupport {

    /** 容差：px 取整与合成粗体量宽的 1–2px 偏差不算越界。 */
    const val TOLERANCE_PX = 2f

    private const val BASE_QUALIFIERS = "w360dp-h640dp-xhdpi"

    /**
     * 把测试时钟锁到 [WidgetTestFixtures.ANCHOR_MILLIS]/[WidgetTestFixtures.ANCHOR_TODAY]。
     *
     * 两条路都要锁，缺一不可：
     *  1. `WidgetClock.fix(ANCHOR_TODAY, ANCHOR_MILLIS)` —— 生产渲染（`WidgetRenderer` /
     *     `WidgetStore`）读「今天 / 现在」全部走 `WidgetClock`，这是真正决定 stale /
     *     倒计时 / 发薪月的时钟；**Robolectric 锁不住 `java.time.LocalDate.now()`**
     *     （它在 `java.time` 内部直接读真实墙钟，不经过被插桩的 app 类），2026-12-23
     *     当天因为真实日期恰好等于锚点而假绿，12-24 跨日后整片红。
     *  2. `ShadowPausedSystemClock.reset()` + `SystemClock.setCurrentTimeMillis(ANCHOR_MILLIS)`
     *     —— 锁 Android 的 `elapsedRealtime()/uptimeMillis()`，Chronometer 的
     *     `setChronometer(elapsedRealtime + …)` 与 Robolectric 内部时间依赖它。
     * 每个测试 `@Before` 调一次（Robolectric 每个用例重置），`resetEnv()` 里 `clear()`。
     */
    fun lockClock() {
        WidgetClock.fix(WidgetTestFixtures.ANCHOR_TODAY, WidgetTestFixtures.ANCHOR_MILLIS)
        org.robolectric.shadows.ShadowPausedSystemClock.reset()
        val ok = SystemClock.setCurrentTimeMillis(WidgetTestFixtures.ANCHOR_MILLIS)
        check(ok) { "SystemClock.setCurrentTimeMillis failed (target=${WidgetTestFixtures.ANCHOR_MILLIS})" }
    }

    /**
     * 生产代码实际读到的「今天 / 现在」（走 `WidgetClock`，与渲染同一入口），
     * 外加是否处于测试注入状态。供自证锁生效、不是空转。
     */
    fun clockReadout(): Pair<LocalDate, Long> = WidgetClock.today() to WidgetClock.millis()

    fun clockIsInjected(): Boolean = WidgetClock.isFixed()

    fun resetEnv() {
        RuntimeEnvironment.setFontScale(1.0f)
        RuntimeEnvironment.setQualifiers(BASE_QUALIFIERS)
        WidgetClock.clear()
    }

    fun setEnv(fontScale: Float, zh: Boolean, densityQualifier: String = "xhdpi") {
        RuntimeEnvironment.setFontScale(fontScale)
        val locale = if (zh) "zh-rCN" else "en-rUS"
        RuntimeEnvironment.setQualifiers("$locale-w360dp-h640dp-$densityQualifier")
    }

    fun setOptions(context: Context, widgetId: Int, widthDp: Int, heightDp: Int) {
        val manager = AppWidgetManager.getInstance(context)
        // Robolectric 的 ShadowAppWidgetManager.updateAppWidgetOptions 只更新**已绑定**
        // 的实例（widgetInfos[widgetId] 为空时直接忽略，渲染器会读到缺省 351×396）。
        val info = android.appwidget.AppWidgetProviderInfo().apply {
            provider = android.content.ComponentName(
                context.packageName,
                TodayCardWidgetProvider::class.java.name,
            )
        }
        org.robolectric.Shadows.shadowOf(manager).putWidgetInfo(widgetId, info)
        val options = Bundle().apply {
            putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, widthDp)
            putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, heightDp)
        }
        manager.updateAppWidgetOptions(widgetId, options)
    }

    /** 渲染 + apply + 精确尺寸 measure/layout，返回真实视图树根。 */
    fun renderAndLayout(
        context: Context,
        snap: WidgetStore.Snapshot,
        variant: WidgetVariant,
        widgetId: Int,
        widthDp: Int,
        heightDp: Int,
    ): View {
        setOptions(context, widgetId, widthDp, heightDp)
        val rv = WidgetRenderer.render(context, snap, variant, widgetId)
        val root = rv.apply(context, FrameLayout(context))
        val density = context.resources.displayMetrics.density
        val w = (widthDp * density).roundToInt().coerceAtLeast(1)
        val h = (heightDp * density).roundToInt().coerceAtLeast(1)
        root.measure(
            View.MeasureSpec.makeMeasureSpec(w, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(h, View.MeasureSpec.EXACTLY),
        )
        root.layout(0, 0, w, h)
        return root
    }

    fun isVisible(root: View, view: View): Boolean {
        var cur: View? = view
        while (cur != null) {
            if (cur.visibility != View.VISIBLE) return false
            if (cur === root) return true
            cur = cur.parent as? View
        }
        return false
    }

    fun descendants(root: View): List<View> {
        val out = ArrayList<View>()
        fun walk(v: View) {
            if (v is ViewGroup) {
                for (i in 0 until v.childCount) {
                    val c = v.getChildAt(i)
                    out.add(c)
                    walk(c)
                }
            }
        }
        walk(root)
        return out
    }

    private fun nameOf(v: View): String {
        val res = if (v.id != View.NO_ID) {
            try {
                v.resources.getResourceEntryName(v.id)
            } catch (_: Exception) {
                "0x${v.id.toString(16)}"
            }
        } else "no-id"
        return "${v.javaClass.simpleName}#$res"
    }

    /** 视图相对 root 的位置矩形（按 left/top 累加；不处理滚动，小组件无滚动）。 */
    fun boundsIn(root: View, v: View): FloatArray {
        var x = 0f
        var y = 0f
        var cur: View = v
        while (cur !== root) {
            x += cur.left
            y += cur.top
            cur = cur.parent as? View ?: break
        }
        return floatArrayOf(x, y, x + v.width, y + v.height)
    }

    /**
     * 文本结构问题：ELLIPSIZED / LINE_OVERFLOW / VERTICAL_CLIP / ZERO_SIZE。
     * [allowEllipsisIds] 只放行设计上允许省略的控件（今日卡班次备注 `wg_tc_note`）。
     */
    fun textIssues(root: View, allowEllipsisIds: Set<Int> = emptySet()): List<String> {
        val out = ArrayList<String>()
        for (v in descendants(root)) {
            if (v !is TextView || !isVisible(root, v)) continue
            val name = nameOf(v)
            val text = v.text?.toString()?.replace("\n", "\\n") ?: ""
            val layout = v.layout
            if (layout == null) {
                out.add("NO_LAYOUT $name text=$text")
                continue
            }
            if (v.width <= 0 || v.height <= 0) {
                out.add("ZERO_SIZE $name ${v.width}x${v.height} text=$text")
                continue
            }
            val availW = v.width - v.totalPaddingLeft - v.totalPaddingRight
            val availH = v.height - v.totalPaddingTop - v.totalPaddingBottom
            for (line in 0 until layout.lineCount) {
                val ellipsis = layout.getEllipsisCount(line)
                if (ellipsis > 0 && v.id !in allowEllipsisIds) {
                    out.add(
                        "ELLIPSIZED($ellipsis) $name text=\"$text\" width=${v.width} availW=$availW",
                    )
                }
                val lineW = layout.getLineWidth(line)
                if (lineW > availW + TOLERANCE_PX) {
                    out.add(
                        "LINE_OVERFLOW $name line=$line lineW=${"%.1f".format(Locale.US, lineW)} " +
                            "availW=$availW text=\"$text\"",
                    )
                }
            }
            val layoutH = layout.height
            // 纵向是否真的裁到字：比较**字形墨迹**（Paint.getTextBounds 相对基线）与
            // TextView 盒高，而不是整行盒（行距/上下留白大于定高徽章盒是正常设计：
            // 周条 18dp 胶囊、今日卡 24dp 徽章）。实测 320dp 宽周条 f=1.15：
            // 行盒 41px > 盒高 36px，但墨迹 7..35px 完整可见。
            val inkIssue = verticalInkIssue(v, layout, text)
            if (inkIssue != null) {
                out.add("$inkIssue layoutH=$layoutH availH=$availH lines=${layout.lineCount}")
            }
            // TextView 自报行数超过 maxLines（部分系统会静默多画一行再被父容器裁）。
            if (v.maxLines in 1 until layout.lineCount) {
                out.add("MAX_LINES_EXCEEDED $name lines=${layout.lineCount} maxLines=${v.maxLines} text=\"$text\"")
            }
        }
        return out
    }

    /** 几何越界：可见子视图超出直接父容器或卡片根（底边被卡底切掉 / 右边顶出卡外）。 */
    fun boundsIssues(root: View): List<String> {
        val out = ArrayList<String>()
        val rootRect = boundsIn(root, root)
        for (v in descendants(root)) {
            if (!isVisible(root, v)) continue
            if (v.width <= 0 || v.height <= 0) continue
            val r = boundsIn(root, v)
            val name = nameOf(v)
            if (r[0] < rootRect[0] - TOLERANCE_PX || r[1] < rootRect[1] - TOLERANCE_PX ||
                r[2] > rootRect[2] + TOLERANCE_PX || r[3] > rootRect[3] + TOLERANCE_PX
            ) {
                out.add(
                    "OUT_OF_CARD $name rect=(${"%.1f".format(Locale.US, r[0])}," +
                        "${"%.1f".format(Locale.US, r[1])}," +
                        "${"%.1f".format(Locale.US, r[2])}," +
                        "${"%.1f".format(Locale.US, r[3])}) card=${root.width}x${root.height}",
                )
            }
            val parent = v.parent as? View
            if (parent != null && parent !== root) {
                val pr = boundsIn(root, parent)
                if (r[0] < pr[0] - TOLERANCE_PX || r[1] < pr[1] - TOLERANCE_PX ||
                    r[2] > pr[2] + TOLERANCE_PX || r[3] > pr[3] + TOLERANCE_PX
                ) {
                    out.add(
                        "OUT_OF_PARENT $name rect=(${"%.1f".format(Locale.US, r[0])}," +
                            "${"%.1f".format(Locale.US, r[1])}," +
                            "${"%.1f".format(Locale.US, r[2])}," +
                            "${"%.1f".format(Locale.US, r[3])}) parent=${nameOf(parent)} " +
                            "(${"%.1f".format(Locale.US, pr[0])}," +
                            "${"%.1f".format(Locale.US, pr[1])}," +
                            "${"%.1f".format(Locale.US, pr[2])}," +
                            "${"%.1f".format(Locale.US, pr[3])})",
                    )
                }
            }
        }
        return out
    }

    /** 逐行检查字形墨迹是否超出 TextView 盒的上下边界；只对**可见墨迹**判裁切。 */
    private fun verticalInkIssue(tv: TextView, layout: android.text.Layout, text: String): String? {
        val baseline0 = tv.baseline
        if (baseline0 < 0 || layout.lineCount == 0) {
            // 拿不到基线（空/异常布局）时退回行盒判据。
            return if (layout.height > tv.height + TOLERANCE_PX) {
                "VERTICAL_CLIP ${nameOf(tv)}"
            } else null
        }
        val paint = android.graphics.Paint(tv.paint)
        val offset = baseline0 - layout.getLineBaseline(0)
        val rect = android.graphics.Rect()
        for (line in 0 until layout.lineCount) {
            val start = layout.getLineStart(line)
            val end = layout.getLineEnd(line)
            val raw = text.substring(start, end)
            val s = raw.trimEnd('\n')
            if (s.isEmpty()) continue
            paint.getTextBounds(s, 0, s.length, rect)
            val base = layout.getLineBaseline(line) + offset
            val inkTop = base + rect.top
            val inkBottom = base + rect.bottom
            if (inkTop < -TOLERANCE_PX || inkBottom > tv.height + TOLERANCE_PX) {
                return "VERTICAL_CLIP_INK ${nameOf(tv)} inkTop=$inkTop inkBottom=$inkBottom boxH=${tv.height} text=\"$text\""
            }
        }
        return null
    }

    /** 必须存在的控件（按根下查找）；不存在或不可见都算失败。 */
    fun requireVisible(root: View, label: String, id: Int): List<String> {
        val v = root.findViewById<View?>(id)
            ?: return listOf("MISSING $label id=0x${id.toString(16)}")
        if (!isVisible(root, v)) {
            return listOf("NOT_VISIBLE $label id=0x${id.toString(16)} visibility=${v.visibility}")
        }
        return emptyList()
    }

    fun requireGone(root: View, label: String, id: Int): List<String> {
        val v = root.findViewById<View?>(id) ?: return emptyList()
        if (isVisible(root, v)) {
            return listOf("SHOULD_BE_GONE $label id=0x${id.toString(16)} visibility=${v.visibility}")
        }
        return emptyList()
    }

    /** 汇总某次布局的全部结构问题并带上用例标签。 */
    fun assertCleanLayout(
        label: String,
        root: View,
        allowEllipsisIds: Set<Int> = emptySet(),
        extraIssues: List<String> = emptyList(),
    ) {
        val issues = ArrayList<String>()
        issues.addAll(textIssues(root, allowEllipsisIds))
        issues.addAll(boundsIssues(root))
        issues.addAll(extraIssues)
        if (issues.isNotEmpty()) {
            throw AssertionError("[$label] ${issues.size} issue(s):\n  " + issues.joinToString("\n  "))
        }
    }
}
