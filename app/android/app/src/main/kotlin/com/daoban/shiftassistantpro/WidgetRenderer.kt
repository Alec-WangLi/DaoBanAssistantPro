package com.daoban.shiftassistantpro

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Paint
import android.graphics.text.LineBreaker
import android.graphics.Typeface
import android.os.Build
import android.os.SystemClock
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import android.util.TypedValue
import android.widget.RemoteViews

import java.time.LocalDate

/**
 * 排版。**纯渲染**：不写业务状态、不排闹钟、不读除宿主配置之外的任何系统状态
 * （每次渲染只往 `app_log.txt` 落一行诊断日志，见各卡 `AlarmLog.diagnostic`；
 * 读到有效 options 时记进 `WidgetStore.setWidgetSize` 供下次缺失回退，不碰排班数据）。
 *
 * 与 ShiftWidgetBase 分开是为了能单独读懂它 —— 这个类里没有一行涉及
 * 「什么时候刷新」「刷新排在哪」，只有「给我一份快照，我给你一棵 RemoteViews 树」。
 *
 * 四条纪律：
 *  1. Kotlin 侧一个中文字面量都不许有。所有文案都来自快照（Dart 侧 `L10n` 产出）。
 *     唯一的例外是占位态那行应用名，它取自 `applicationInfo.loadLabel()`。
 *  2. 明暗：**API 31+ 走主题感知** —— 文字用 `setColorInt` 日夜双值，背景用同名 +
 *     `drawable-night`，由宿主在配置变化时重新应用、按当时的 uiMode 解析。
 *     2026-11-09 真机实测（MIUI / HyperOS）：App 进程被杀后切深浅色，三张卡都会
 *     自动翻转、且没有本 App 的日志 —— 宿主确实会重新应用。API < 31 没有
 *     `setColorInt`，仍走**显式选资源**的烤死路径（只翻背景不翻字比不翻更糟）。
 *  3. 布局只用 RemoteViews 白名单里的类：FrameLayout / LinearLayout / RelativeLayout /
 *     GridLayout + TextView / ImageView。**没有 ConstraintLayout**，报的是运行期
 *     `ClassNotFoundException`，不是编译错误。
 *  4. **往容器里 `addView` 之前必须先 `removeAllViews`**（每一个容器、每一次渲染，
 *     包括 `continue` 逃掉的那几支）。见下面那条长说明 —— 漏掉它不会报任何错，
 *     只在部分机型上表现为「内容一变就重影」。
 */
object WidgetRenderer {

    /*
     * ── 纪律 4 的长说明：为什么每个容器在 addView 之前都要 removeAllViews ──
     *
     * 症状（2026-09-29 用户反馈，几个 OPPO / vivo 用户，开发机上复现不出来）：
     * 把某天的「前夜」按天改成「休班」之后，桌面小组件上的字**重影**了 ——
     * 旧班的字压在新班的字上、上一周的日期压在今天的日期上。
     *
     * 机制：桌面（宿主）收到与手上那棵视图树**同一个布局 id** 的 RemoteViews 时，
     * **不会重新 inflate**，而是走 `RemoteViews.reapply(...)`，把整串动作在已有的
     * 视图树上重放一遍。而 `AppWidgetHostView` 只管换掉旧的**根**视图，**不负责
     * 清空容器里的子视图**。于是同一个槽位每渲染一次就多一个格子；格子根是
     * `match_parent`（`widget_strip_cell.xml` / `widget_month_cell.xml`），
     * 后加的不会把先加的挤开，而是**叠在同一块面积上**。
     *
     * 为什么平时看不出来：两层内容完全一样时，合成结果只是略微糊一点、胶囊深一档，
     * 没人会注意。**只有某一格的内容变了，旧层才露出来** —— 这正是「改了排班才出现」
     * 的原因，也是它被当成新 bug 的原因（其实一直在叠，只是从前看不见）。
     *
     * 为什么只有部分机型：新一些的 AOSP / 启动器会**回收**已加进去的子视图
     * （`canRecycleView`，Android 12 起进了 CTS），刚好把缺陷盖住；旧框架与厂商分叉
     * 会老老实实再加一个。所以「我这台上没问题」不能当成这条不存在 —— 它取决于宿主，
     * 不取决于我们。`RemoteViews.addView` 的官方文档写的就是这条：宿主可能回收布局，
     * 要用 `removeAllViews(int)` 清掉已有的子视图。
     *
     * 护栏：`app/test/widget_fixed_cards_guard_test.dart` 里那条「每处 addView 的容器
     * 都先被 removeAllViews 清过」，扫的就是本文件。**别为消掉它的红而放宽正则** ——
     * 它是这条约定唯一的凭据（本文件没有编译期可以依赖的东西）。
     */

    /**
     * dp → px。`RemoteViews` 里的尺寸单位是 px，送给 `WidgetChip` 画位图前要自己乘密度。
     */
    private fun dpToPx(context: Context, dp: Int): Int =
        (dp * context.resources.displayMetrics.density).toInt()

    /**
     * 班次胶囊位图的**宽度**：按简称在 [textSizeDp] 下的实际排版宽度现量，两侧各留 4dp。
     *
     * **为什么现量而不是定值。** v0.11.23 用的是「基准 40dp（周条 36dp）× 缩放」——
     * 那在格子小的时候会把胶囊顶到格边：真机量到月历那格占格宽 **95.5%**，而 App 里
     * 同一颗只有 **81%**（用户 2026-10-16：「跟里边班次的胶囊又重合了……APP 里边其实
     * 不重合，有点间隙」）。App 走的是 `_shiftChip`：`padding: horizontal spaceXs(4) × s`
     * 包着 `FittedBox(Text(cellShift))` —— 宽度**跟着文字走**，所以「白」窄、「大休」宽。
     *
     * **为什么是 `Paint.measureText`。** `RemoteViews` 在宿主进程渲染、量不到文字宽，
     * 而能改容器尺寸的 `setViewLayoutWidth` 要 API 31（本仓 minSdk 26）。本函数跑在
     * **我们自己的进程**里、用的是同一套系统字体，量出来的就是桌面上真正会画出来的
     * 那个宽。布局那侧由 `TextView(wrap_content + paddingHorizontal 4dp)` 驱动同样的宽度，
     * 两者差的那点零头由 `fitXY` 吸收。
     *
     * 那 4dp 与 App 的 `spaceXs` 同一个数，**有意不乘缩放** —— 布局里 `paddingHorizontal`
     * 是固定 dp，两边取同一个值才不会一个宽一个窄。
     */
    private fun chipWidthPx(context: Context, abbr: String, textSizeDp: Float): Int {
        val density = context.resources.displayMetrics.density
        // 批次 3：胶囊简称在布局里是静态 `android:textStyle="bold"`，量宽 Paint 必须同源
        // 用 DEFAULT_BOLD —— 否则量出来的是常规体宽度（更窄），宿主按它烤的位图会窄于
        // 实际粗体文字、简称被裁。文本尺寸由调用方传入「基准 × 统一缩放 s」。
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = textSizeDp * density
            typeface = Typeface.DEFAULT_BOLD
        }
        return (paint.measureText(abbr) + 8f * density)
            .toInt()
            .coerceAtLeast(dpToPx(context, 12))
    }

    /** 通用文字量宽（单位 px）：[bold] 必须与该 TextView 的静态 textStyle 一致。 */
    private fun textWidthPx(context: Context, text: String, textSizeDp: Float, bold: Boolean): Float {
        val density = context.resources.displayMetrics.density
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = textSizeDp * density
            if (bold) typeface = Typeface.DEFAULT_BOLD
        }
        return paint.measureText(text)
    }

    /**
     * 今日卡「其他班组」那颗**胶囊**的位图宽度：按「组名 + 空格 + 简称」在 [textSizeDp]
     * （= 基准 12 × 统一缩放 s，粗体，与 `wg_cc_text` 的 `applyScale` 同一个 s）下现量，
     * 再加布局里那四段固定宽 —— 左内边距 6 + 圆点 8 + 间距 6 + 右内边距 6 = **26dp**
     * （逐项见 `widget_crew_chip.xml`；这几段在布局里是固定 dp、不随 s 缩放）。
     * **改那边的内边距或圆点尺寸就要回来改这个 26。**
     *
     * ⚠️ 内边距取 **6 而不是 App 的 8**（2026-10-16 真机量出来的）：桌面这张卡宽
     * **341.7dp**，而 App 的信息卡是 **368dp** —— 同样的内容在桌面这边就少 26dp。
     *
     * 与 [chipWidthPx] 同一条路子：位图宽必须与布局真正量出来的一致，否则要么比文字窄
     * 被裁、要么空出一块。量宽 Paint 与 `wg_cc_text` 的静态粗体同源（`Typeface.DEFAULT_BOLD`）。
     * 批次 3 起调用方先拿这个宽做横向预算，放不下的胶囊槽位设 GONE，不再交给
     * `LinearLayout` 去挤（见 `renderTodayCard` 班组循环）。
     */
    private fun crewChipWidthPx(context: Context, text: String, textSizeDp: Float): Int {
        val density = context.resources.displayMetrics.density
        // 批次 3：`wg_cc_text` 静态粗体 + 受控缩放，量宽必须同为 DEFAULT_BOLD 且用同一个
        // 「12 × s」字号 —— 位图窄于文字会被裁、宽了会空出一块。26dp 是布局里四段固定宽
        // （左内边距 6 + 圆点 8 + 间距 6 + 右内边距 6），不随字号缩放。
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = textSizeDp * density
            typeface = Typeface.DEFAULT_BOLD
        }
        return (paint.measureText(text) + 26f * density).toInt()
    }

    // ── 统一字阶与自适应缩放（2026-12-23 批次 3） ─────────────────────────
    //
    // 历史（2026-10-15）：系统字号 200% 时今日卡被切、其他班组整行不见，根因是卡片
    // 尺寸编译期定死（resizeMode="none"）而字号写 sp。当时改成「全 dp + 按真实格子
    // 尺寸缩放」；但它只缩不放大（月历还钳在 1.25）、各卡各算一套（周条完全不缩放、
    // 徽章固定），且故意脱开系统 fontScale。
    //
    // 批次 3 用户追加要求：小组件字体要随不同手机分辨率（格子大小）与系统字号自适应。
    // 统一模型（三张现役卡同一份）：
    //   1) 基础字号仍是 dp（COMPLEX_UNIT_DIP，乘 density 不乘 fontScale）；
    //   2) 系统 fontScale 只**受控跟随**：夹在 [WIDGET_FONT_SCALE_MIN, WIDGET_FONT_SCALE_MAX]；
    //   3) 空间约束分两路：**宽度只约束 s，降档只看高度**。
    //      · 高度按「固定 + 可缩放」两段建模：
    //          actual(s) = fixed + scalable × s ≤ availH  ⇒  hFit = (availH − fixed) / scalable
    //        fixed 是行距/外边距/固定高盒子（徽章 24、班组 22、周条胶囊盒 18）这类
    //        不随字号变的量；scalable 是文字行盒之和。这样不会出现「按总高缩放、
    //        字缩了但空隙不缩 → 仍溢出」的错算；
    //      · 宽度按「固定宽徽章 + 文字宽 × s」建模：
    //          fixedW + textW × s ≤ availW  ⇒  wFit = (availW − fixedW) / textW
    //        今日卡日期行的固定宽徽章（今天 / 待办）不缩放，日期文字按预算宽缩放；
    //      · 今日卡是否降档（NORMAL / COMPACT / MINIMAL）**只看高度 hFit**，
    //        宽度再窄也只缩 s、绝不触发降档（窄卡 260–275dp 仍 NORMAL）。
    //   4) 最终 s = min(系统字号系数, 所选档位的高度 fit, 宽度 fit)，**不设向上钳位**
    //      （只有 fontScale 可以把它放大到 1.2；空间只缩不放）；也不设会把内容顶出
    //      卡外的下限——空间不够时先进入紧凑档隐藏次要内容（见 TodayPlan），
    //      绝不让缩放下限导致裁字。
    //   5) 设计基准按 Redmi K90 Pro Max（1200×2608 @480dpi = 3×）实测：4 列卡宽约
    //      341.7dp（今日卡内容列 299.7dp），4×1 卡高 87.0dp、4×4 卡高约 393.5dp。
    //      基准数与 App `design_tokens.dart` 同源：cellDateSm 13 / cellShift 12 /
    //      tinyLabel 11、_cellDesignH 55。

    /** 系统字号受控跟随：小于 0.9 按 0.9、大于 1.2 按 1.2。 */
    internal const val WIDGET_FONT_SCALE_MIN = 0.9f
    internal const val WIDGET_FONT_SCALE_MAX = 1.2f

    /** 空间 fit 低于此值时今日卡降档（隐藏次要内容）；周条同理但阈值见下。 */
    internal const val WIDGET_COMPACT_BELOW = 0.85f

    /**
     * 启动器 options 缺失 / 非正时的缺省卡尺寸（dp）。
     *
     * 2026-12-23 在 Redmi K90 Pro Max 上实测 OPTION_APPWIDGET_MIN_WIDTH/MIN_HEIGHT：
     * 三张 4 列卡均为宽 351；高 = 周条 89 / 今日卡 396 / 月历 498。
     *
     * ⚠️ **月历高故意不用 498**（vivo 反馈 2026-12-30）：那台机器（物理卡约 332dp 高）
     * 上 options 时有时无，缺省 498 把 6 行月格高算成 65.7dp → s 顶到 1.0 → 三行内容
     * 59dp 塞不进约 38dp 的真实格、农历被裁；点一下「今天」后 options 到位又变成
     * s≈0.56 —— 两张截图差 1.8 倍就是这么来的。缺省取**声明的最小高**
     * （`widget_month_info.xml` 的 minHeight=320dp）保守下界：6 行月格高 36dp →
     * s=0.52，与真实 options（≈332dp → 0.56）同一档，宁小勿裁。读到过一次有效
     * options 后还会记下来（`WidgetStore.setWidgetSize`），之后缺失沿用真实尺寸。
     */
    private const val DEFAULT_CARD_W_DP = 351
    private const val DEFAULT_WEEK_H_DP = 89
    private const val DEFAULT_TODAY_H_DP = 396
    private const val DEFAULT_MONTH_H_DP = 320

    // ── 批次 5：三卡间距 / 圆角基线（与 XML / drawable 同源，由 widget_beauty_guard_test 对账） ──
    /** 外层卡片圆角（`widget_card_*` / `widget_page_*` 的 22dp）与内嵌块圆角（格子/玻璃块 12dp）。 */
    internal const val CARD_CORNER_DP = 22f
    internal const val BLOCK_CORNER_DP = 12f

    // ── 今日卡（4×4） ──
    /** 横向占用：竖条 6 + 内容列 marginStart 14 + 右内边距 22（与 widget_today_card.xml 同源）。 */
    internal const val TODAY_BAR_W_DP = 6f
    internal const val TODAY_BAR_GAP_DP = 14f
    internal const val TODAY_PAD_RIGHT_DP = 22f
    internal const val TODAY_PAD_V_DP = 16f
    private const val TODAY_CARD_PAD_V = TODAY_PAD_V_DP
    private const val TODAY_CARD_PAD_H = TODAY_BAR_W_DP + TODAY_BAR_GAP_DP + TODAY_PAD_RIGHT_DP
    /**
     * 横向两段模型（批次 3 审查修正）：日期行里**不随字号缩放**的固定宽 = 今天徽章 52 +
     * marginStart 8（= 60，无待办时只有这一枚）+ 待办徽章 84 + marginStart 6（= 150，
     * 有待办时）。与 widget_today_card.xml 同源，由 `widget_font_scale_guard_test`
     * 解析布局对账；`todayScalePlan(..., todoVisible)` 按 `wg_tc_todo_wrap` 的实际
     * GONE/VISIBLE 同源布尔选 60 或 150 —— 无待办时不白占 90dp（260dp 窄卡无待办
     * wFit=(218−60)/102≈1.55，不再被误缩到 0.67）。
     * 日期文字预算 **102dp**：仓库内 NotoSansSC Regular 22dp 实测全 12×31 组合最宽
     * 「10月10日」= **92.84dp**（Roboto「May 10」= 71.58dp），合成粗体约 +6% + 2dp
     * 安全余量 ⇒ 需 ≥ 100.41dp（`widget_badge_width_test.dart` 盯着）。
     * 宽度 fit：`fixedW + 102 × s ≤ availW` ⇒ `wFit = (availW − fixedW) / 102`。
     * 之前用单一 `DESIGN_W=260` 缩放整卡，窄卡（4 列 260–275dp）会把日期和固定宽徽章
     * 一起算小、仍挤掉日期，而且误触发紧凑降档 —— 现在宽度只约束 s、**降档只由高度决定**。
     */
    internal const val TODAY_ROW_FIXED_W = 150f
    internal const val TODAY_ROW_FIXED_NO_TODO_W = 60f
    internal const val TODAY_DATE_TEXT_W = 102f
    /**
     * 「本月统计」单行宽度预算（dp，12dp 常规字重、s=1）。2026-12-23 Robolectric AOSP
     * 实测夹具文案：中文「本月 白12 · 上夜13 · 下夜13 · 休班13」**190dp**、英文
     * 「This month DAY 12 · NGT 13 · OFF 13」**196.5dp**；取 200 留 ≈3.5dp 余量。
     * 260dp 窄卡（availW 218）无待办时宽度 fit `218/200≈1.09`，大于它的 s 会让统计行
     * 被省略（原 29 例里 `ELLIPSIZED:wg_tc_tally` 的根因）。
     */
    internal const val TODAY_TALLY_TEXT_W = 200f
    /** 农历 / 用户备注的字阶基准（dp，与统一字阶表一致；`saveLines` 量宽与 `applyScale` 同源）。 */
    internal const val TODAY_LUNAR_TEXT_DP = 14f
    internal const val TODAY_USER_NOTE_TEXT_DP = 13f
    /**
     * 竖向两段模型（dp，批次 3 起；2026-12-23 溢出修复按 AOSP/NotoSans 实测行盒重标）。
     *
     * **固定段**（不随字号 s 缩放）。注意 `heightFit` 的可用高是
     * `availH = cardH − 2×TODAY_CARD_PAD_V`，所以 fixed **不含**上下 padding：
     *   NORMAL 124 = 行距 98（16+16+8+8+16+14+12+4+4）+ 班组行盒 22 + 安全余量 4；
     *   COMPACT 78 = 124 − 班组行盒 22 − 班组上距 16 − 备注上距 8；
     *   MINIMAL 62 = 78 − 农历上距 16。
     * **可缩放段**（s=1 时的行盒高，dp；Robolectric NATIVE xhdpi 实测 zh/en 取最坏）：
     *   CJK 行盒约 **1.5em**（22dp→33.5、18dp→27、14dp→21、13dp→20、12dp→18、16dp粗→24.5），
     *   批次 3 旧模型按 ≈1.2em 估计（例如农历每行 16.35、13dp 行 14.7）才把底部工资行
     *   挤出卡外。这里逐角色取实测上界：
     *   日期 33.5 / 农历每行 21.5 / 班次行 27.2 / 时间 20.2 / 备注每行 20.2 /
     *   本月统计 18.5 / 工作块 状态 20.2 + 工时 24.5 + 发薪·工资 20.2。
     *   农历与用户备注的**行数**由 `todayContentLines` 在系统字号上限下用 StaticLayout
     *   实测（1 或 2 行，隐藏/空为 0）—— 351dp 宽默认字号下两者都是 1 行（实际内容高
     *   约 322dp，与模型 124+206≈330 对齐、留余量），窄卡折成 2 行时按 2 行扣高，
     *   不再用「全按 1 行」的乐观估算，也不让宽卡默认字号被「全按 2 行」误缩。
     */
    internal const val TODAY_NORMAL_FIXED_H = 124f
    internal const val TODAY_COMPACT_FIXED_H = 78f
    internal const val TODAY_MINIMAL_FIXED_H = 62f
    internal const val TODAY_DATE_LINE_H = 33.5f
    internal const val TODAY_LUNAR_LINE_H = 21.5f
    internal const val TODAY_SHIFT_LINE_H = 27.2f
    internal const val TODAY_TIME_LINE_H = 20.2f
    internal const val TODAY_NOTE_LINE_H = 20.2f
    internal const val TODAY_TALLY_LINE_H = 18.5f
    internal const val TODAY_WORK_STATUS_LINE_H = 20.2f
    internal const val TODAY_WORK_HOURS_LINE_H = 24.5f
    internal const val TODAY_WORK_PAY_LINE_H = 20.2f
    internal const val TODAY_SCALABLE_BASE_H = TODAY_DATE_LINE_H + TODAY_SHIFT_LINE_H + TODAY_TIME_LINE_H + TODAY_TALLY_LINE_H + TODAY_WORK_STATUS_LINE_H + TODAY_WORK_HOURS_LINE_H + TODAY_WORK_PAY_LINE_H
    /** 单行基准（MINIMAL 无农历/备注）；实际可缩放高按实测行数叠加（见 todayScalePlan）。 */
    internal const val TODAY_MINIMAL_SCALABLE_H = TODAY_SCALABLE_BASE_H
    internal const val TODAY_COMPACT_SCALABLE_H = TODAY_MINIMAL_SCALABLE_H + TODAY_LUNAR_LINE_H
    internal const val TODAY_NORMAL_SCALABLE_H = TODAY_COMPACT_SCALABLE_H + TODAY_NOTE_LINE_H

    internal const val TODAY_MODE_NORMAL = 0
    internal const val TODAY_MODE_COMPACT = 1
    internal const val TODAY_MODE_MINIMAL = 2

    internal data class TodayPlan(val scale: Float, val mode: Int)

    // ── 周条（4×1） ──
    internal const val WEEK_PAD_H_DP = 8f
    internal const val WEEK_PAD_V_DP = 3f
    private const val WEEK_STRIP_PAD_H = 2f * WEEK_PAD_H_DP
    private const val WEEK_STRIP_PAD_V = 2f * WEEK_PAD_V_DP
    /** 月历根 padding 8dp（`widget_month_card.xml`）。 */
    internal const val MONTH_PAD_DP = 8f
    /** 单列可用宽 = (cardW-16)/7 − 4；最宽内容（2 字粗体简称胶囊 ≈33dp）。 */
    internal const val WEEK_COL_DESIGN_W = 33f
    /** 固定段：胶囊盒 18 + 上下外边距 5（2+3）+ 安全余量 2；可缩放段：周几 12 + 日 13 两行。 */
    internal const val WEEK_STRIP_FIXED_H = 25f
    internal const val WEEK_STRIP_TEXT_H = 38f
    internal const val WEEK_STRIP_TEXT_H_TIGHT = 21f
    internal const val WEEK_STRIP_COMPACT_BELOW = 0.7f

    internal data class WeekPlan(val scale: Float, val hideWeekday: Boolean)

    // ── 月历格（4×5） ──
    /** 单格内容宽（排除 4dp 边距）；最宽内容（2 字粗体简称胶囊 ≈33dp）。 */
    internal const val MONTH_CELL_DESIGN_W = 33f
    /**
     * 固定段：胶囊上距 3 + 农历上距 2 + **安全余量 5**；可缩放段：日 / 胶囊 / 农历三行
     * （≈50dp）。余量从 2 加到 5（批次 3 审查）：6 行月真机格高约 68dp，1.2 时按 50dp
     * 建模只剩约 0.6–1dp，留 5dp 后 6 行月大字号 s 收到约 1.16（5 行月格高 ~83dp 仍到 1.2），
     * 换取任何行高波动下都不裁「农历」行。
     */
    internal const val MONTH_CELL_FIXED_H = 10f
    internal const val MONTH_CELL_SCALABLE_H = 50f
    /**
     * 月历紧凑档（格小到三行档缩得读不出来时隐藏农历，只留日数字 + 胶囊两行；2026-12-31）：
     * 固定段 = 胶囊上距 3 + 安全余量 2；可缩放段 = 日数字行盒 19.5（13dp × 1.5em）
     * + 胶囊盒 18。是否降档只看高度。
     *
     * 阈值 **0.5**（不是今日卡的 0.85）：vivo 那台真实格高约 38dp，三行档 s≈0.56 仍装得下
     * 且农历是用户要的信息（App 日历格同样只缩不藏），若按 0.85 藏农历，缺省 320 那次
     * 与真实 options 那次还会差 16%。三行档 s<0.5 ⇔ 格高 <35dp（约 250dp 短卡 / 声明最小高
     * 以下的异常 options），那时才切紧凑档。
     */
    internal const val MONTH_COMPACT_BELOW = 0.5f
    internal const val MONTH_CELL_DAY_LINE_H = 19.5f
    internal const val MONTH_CELL_PILL_H = 18f
    internal const val MONTH_CELL_COMPACT_FIXED_H = 5f
    internal const val MONTH_CELL_COMPACT_SCALABLE_H = MONTH_CELL_DAY_LINE_H + MONTH_CELL_PILL_H
    /**
     * 月历标题行高（dp，批次 5 由 28 提到 44）：‹ / 月份 / 今天 / › 都是可点控件，
     * 命中区要求 ≥44×44dp；`monthCellPx` 用它反推格高、`widget_month_card.xml` 同源。
     */
    internal const val MONTH_HEADER_DP = 44f
    /** 标题行 ‹ › 命中宽（与 `widget_month_card.xml` 的 44dp 同源）。 */
    internal const val MONTH_ARROW_DP = 44f
    /** 月历标题基准字号与缩放下限（英文窄卡 shrink-only，底线 11dp 保证可读）。 */
    internal const val MONTH_TITLE_DP = 16f
    internal const val MONTH_TITLE_MIN_DP = 11f

    // ── 批次 5：tinted 文字对比度（复刻 AppTokens.inkFor：按对比度把前景色朝黑/白调深或调浅） ──
    /**
     * 算 tinted 文字对比底的**最坏实际卡底**（批次 5 收尾复核）：卡片底是半透明的
     * 渐变（浅卡白 97%→96% `#F7FFFFFF`→`#F5FFFFFF`；深卡 `#16161E` 97%→94%
     * `#F716161E`→`#F016161E`），实际颜色 = 卡底叠在壁纸上。不改卡片不透明度，
     * 按最极端的壁纸合成取两端最差值：
     *   · 浅卡叠纯黑壁纸（最小 alpha 245/255）：`#F5F5F5`（对深色字最不利）；
     *   · 深卡叠纯白壁纸（最小 alpha 240/255）：`#16161E` 叠白 → `#23232B`（对浅色字最不利）。
     * tintInkFor 用这两支选字色，于是在中间任意壁纸（[#F5F5F5,#FFFFFF] /
     * [#16161E,#23232B]）上都 ≥ AA 4.5；矩阵由 `widget_beauty_a11y_guard_test` 守。
     */
    internal const val CARD_SURFACE_LIGHT = 0xFFF5F5F5.toInt()
    internal const val CARD_SURFACE_DARK = 0xFF23232B.toInt()
    /**
     * 月历卡面板底的**最坏实际端点**（`widget_page_*` 是不透明页面底，不是 `widget_card_*`）：
     *   · 浅色页底渐变 `#F5F6FA`→`#F2F4F9`，取最暗端 `#F2F4F9`（对深色字最不利）；
     *   · 深色页底渐变 `#0B0B10`→`#15151B`，取最亮端 `#15151B`（对浅色字最不利）。
     * 月历标题行「今天」淡染胶囊直接压在页底上，字色必须按这两支选，不能借卡片底。
     */
    internal const val PAGE_SURFACE_LIGHT = 0xFFF2F4F9.toInt()
    internal const val PAGE_SURFACE_DARK = 0xFF15151B.toInt()
    /** WCAG AA 普通文字阈值（与 `AppTokens.inkFor` 默认 target 一致）。 */
    internal const val TINT_INK_TARGET = 4.5
    /** 淡染胶囊填充 alpha（与 `WidgetChip.tintedChip` 的 36 同源）。 */
    internal const val TINT_FILL_ALPHA = 36

    /**
     * 相邻月的格子里，班次胶囊位图压到的视觉强度（视图 alpha）。
     *
     * 用户 2026-12-18 反馈：相邻月的日数字已经变灰，但胶囊颜色跟本月一样鲜，
     * 看不出上月 / 当月 / 下月的分界。整格内容里最抢眼的就是这颗胶囊，所以
     * 相邻月把它压到 0.45：描边 45% × 0.45 ≈ 20%，淡染 14% × 0.45 ≈ 6%，
     * 本月仍是 1f —— 两个方向都显式设（见 [monthCard] 循环里那处调用）。
     * 不新烤位图：同一张 `tintedChip` 位图照旧按 (颜色, 尺寸) 复用。
     */
    private const val ADJACENT_PILL_ALPHA = 0.45f

    /** 上一次月历渲染的尺寸来源（opt / cache / default）—— 只在来源切换时打一行 logcat。 */
    @Volatile
    private var lastSizeSource: String? = null

    /** 系统 fontScale → 受控系数（夹在上下限内，不裸跟随）。 */
    internal fun systemFontFactor(fontScaleRaw: Float): Float =
        fontScaleRaw.coerceIn(WIDGET_FONT_SCALE_MIN, WIDGET_FONT_SCALE_MAX)

    /** 纯高度 fit：保证 `fixedH + scalableH×s ≤ availH`，下限仅防除零、不顶出内容。 */
    private fun heightFit(availH: Float, fixedH: Float, scalableH: Float): Float =
        ((availH - fixedH) / scalableH).coerceAtLeast(0.01f)

    /**
     * 今日卡统一 plan。
     * **降档只看高度**（NORMAL 高度 fit ≥ 0.85 → COMPACT ≥ 0.85 → MINIMAL），宽度绝不触发降档；
     * 最终 `s = min(系统字号系数, 所选档位的高度 fit, 宽度 fit)`。宽度 fit 取两条预算的较小者：
     *   · 日期行 `fixedW + TODAY_DATE_TEXT_W × s ≤ availW`（fixedW 按待办徽章是否显示
     *     取 60 / 150，与 `wg_tc_todo_wrap` 的 GONE/VISIBLE 同源）；
     *   · 本月统计单行 `TODAY_TALLY_TEXT_W × s ≤ availW`（260dp 无待办时约束 s≤1.09）。
     * 竖向高度 fit 按真实行盒（~1.5em）与实测行数建模：
     * `fixed + (BASE + LUNAR×lunarLines + NOTE×noteLines) × s ≤ availH`，
     * [lunarLines] / [noteLines] 由 [todayContentLines] 在系统字号上限下实测（0–2；
     * 编译期默认 2 是最坏情况）。返回的 s 同时保证竖向与两条横向预算都不溢出。
     */
    internal fun todayScalePlan(
        fontScaleRaw: Float,
        cardW: Float,
        cardH: Float,
        todoVisible: Boolean,
        lunarLines: Int = 2,
        noteLines: Int = 2,
    ): TodayPlan {
        val f = systemFontFactor(fontScaleRaw)
        val availW = cardW - TODAY_CARD_PAD_H
        val availH = cardH - 2f * TODAY_CARD_PAD_V
        val fixedW = if (todoVisible) TODAY_ROW_FIXED_W else TODAY_ROW_FIXED_NO_TODO_W
        val wFitDate = ((availW - fixedW) / TODAY_DATE_TEXT_W).coerceAtLeast(0.01f)
        val wFitTally = (availW / TODAY_TALLY_TEXT_W).coerceAtLeast(0.01f)
        val wFit = minOf(wFitDate, wFitTally)
        val lu = lunarLines.coerceIn(0, 2)
        val no = noteLines.coerceIn(0, 2)
        val normalScalable = TODAY_SCALABLE_BASE_H + TODAY_LUNAR_LINE_H * lu +
            TODAY_NOTE_LINE_H * no
        val normalH = heightFit(availH, TODAY_NORMAL_FIXED_H, normalScalable)
        if (normalH >= WIDGET_COMPACT_BELOW) {
            return TodayPlan(minOf(f, normalH, wFit), TODAY_MODE_NORMAL)
        }
        val compactScalable = TODAY_SCALABLE_BASE_H + TODAY_LUNAR_LINE_H * lu
        val compactH = heightFit(availH, TODAY_COMPACT_FIXED_H, compactScalable)
        if (compactH >= WIDGET_COMPACT_BELOW) {
            return TodayPlan(minOf(f, compactH, wFit), TODAY_MODE_COMPACT)
        }
        val minimalH = heightFit(availH, TODAY_MINIMAL_FIXED_H, TODAY_MINIMAL_SCALABLE_H)
        return TodayPlan(minOf(f, minimalH, wFit), TODAY_MODE_MINIMAL)
    }

    /**
     * 今日卡农历 / 用户备注的实际行数（0–2）。在**系统字号上限** `f = systemFontFactor(...)`
     * 下用 StaticLayout 实测（s 永远 ≤ f，字号越小行数不增，取上限行数即保守上界）：
     *   · 农历：跨天（stale）隐藏 → 0；否则按 14dp×f（`TODAY_LUNAR_TEXT_DP`）量 `tc.lunarFull`（布局 maxLines=2）；
     *   · 用户备注：空 / null → 0；否则按 13dp×f（`TODAY_USER_NOTE_TEXT_DP`）量 `d.note`（布局 maxLines=2）。
     * 量宽比内容列再让出 1dp，宁可多算一行也不漏算（防不同字体实现 1px 级差异）。
     */
    internal fun todayContentLines(
        context: Context,
        snap: WidgetStore.Snapshot,
        todayIndex: Int,
        fontScaleRaw: Float,
        cardW: Float,
    ): Pair<Int, Int> {
        val tc = snap.todayCard
        val stale = tc == null || tc.day != WidgetClock.today().toEpochDay()
        val d = snap.days.getOrNull(todayIndex)
        val f = systemFontFactor(fontScaleRaw)
        val density = context.resources.displayMetrics.density
        val widthPx = ((cardW - TODAY_CARD_PAD_H - 1f) * density).toInt().coerceAtLeast(1)
        val lunarLines = if (stale || tc == null) 0 else textLines(context, tc.lunarFull, TODAY_LUNAR_TEXT_DP * f, widthPx, 2)
        val note = d?.note
        val noteLines = if (note.isNullOrEmpty()) 0 else textLines(context, note, TODAY_USER_NOTE_TEXT_DP * f, widthPx, 2)
        return lunarLines to noteLines
    }

    /**
     * 在给定字号（dp）与可用宽（px）下文字会排成几行（夹在 1..maxLines）。
     * `.setBreakStrategy(LineBreaker.BREAK_STRATEGY_HIGH_QUALITY)`：该字段是编译期内联的
     * int 常量（值同 API 23 起的 `Layout.BREAK_STRATEGY_HIGH_QUALITY`），`setBreakStrategy`
     * 本身 API 23+（minSdk 26）；用 `LineBreaker` 的常量名只为满足 lint 的 IntDef 注解，
     * 运行期不引用 API 29 的类，故按压 `InlinedApi`。
     */
    @SuppressLint("InlinedApi")
    private fun textLines(
        context: Context,
        text: String,
        textSizeDp: Float,
        maxWidthPx: Int,
        maxLines: Int,
    ): Int {
        if (text.isEmpty() || maxWidthPx <= 0) return 0
        val density = context.resources.displayMetrics.density
        val paint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = textSizeDp * density
        }
        val layout = StaticLayout.Builder.obtain(text, 0, text.length, paint, maxWidthPx)
            .setAlignment(Layout.Alignment.ALIGN_NORMAL)
            .setIncludePad(true)
            .setBreakStrategy(LineBreaker.BREAK_STRATEGY_HIGH_QUALITY)
            .setHyphenationFrequency(Layout.HYPHENATION_FREQUENCY_NONE)
            .build()
        return layout.lineCount.coerceIn(1, maxLines)
    }

    /** 周条统一 plan：**只在高度极紧（< 0.7）时**隐藏周几单字，保日数字与胶囊；宽度只约束 s。 */
    internal fun weekScalePlan(fontScaleRaw: Float, cardW: Float, cardH: Float): WeekPlan {
        val f = systemFontFactor(fontScaleRaw)
        val wScale = ((((cardW - WEEK_STRIP_PAD_H) / 7f) - 4f) / WEEK_COL_DESIGN_W).coerceAtLeast(0.01f)
        val availH = cardH - WEEK_STRIP_PAD_V
        val normalH = heightFit(availH, WEEK_STRIP_FIXED_H, WEEK_STRIP_TEXT_H)
        if (normalH >= WEEK_STRIP_COMPACT_BELOW) return WeekPlan(minOf(f, normalH, wScale), false)
        val tightH = heightFit(availH, WEEK_STRIP_FIXED_H, WEEK_STRIP_TEXT_H_TIGHT)
        return WeekPlan(minOf(f, tightH, wScale), true)
    }

    internal data class MonthPlan(val scale: Float, val hideLunar: Boolean)

    /**
     * 月历单格统一 plan：宽度（cellW / 33）只约束 s，**降档只看高度**（与今日卡同一口径）。
     *   · 三行档（日 / 胶囊 / 农历）：hFit = (cellH − 10) / 50，≥ MONTH_COMPACT_BELOW(0.5) 用它；
     *   · 紧凑档（隐藏农历，只留日数字 + 胶囊）：hFit = (cellH − 5) / 37.5。
     * 最终 s = min(系统字号系数, 宽度 fit, 所选档位的高度 fit)，下限 0.01 ——
     * 绝不靠「s 顶大再把农历裁掉」（vivo 反馈 2026-12-30 的图一）。
     */
    internal fun monthCellPlan(fontScaleRaw: Float, cellW: Float, cellH: Float): MonthPlan {
        val f = systemFontFactor(fontScaleRaw)
        val wScale = (cellW / MONTH_CELL_DESIGN_W).coerceAtLeast(0.01f)
        val fullH = (cellH - MONTH_CELL_FIXED_H) / MONTH_CELL_SCALABLE_H
        if (fullH >= MONTH_COMPACT_BELOW) {
            return MonthPlan(minOf(f, wScale, fullH).coerceAtLeast(0.01f), false)
        }
        val compactH = (cellH - MONTH_CELL_COMPACT_FIXED_H) / MONTH_CELL_COMPACT_SCALABLE_H
        return MonthPlan(minOf(f, wScale, compactH).coerceAtLeast(0.01f), true)
    }

    /** 月历单格缩放系数（[monthCellPlan] 的 s）。 */
    internal fun monthCellScale(fontScaleRaw: Float, cellW: Float, cellH: Float): Float =
        monthCellPlan(fontScaleRaw, cellW, cellH).scale

    /**
     * 月历标题的 shrink-only 字号（dp，基准 16 → 下限 11；批次 5 收尾）：
     * 可用宽 = 卡宽 − 2×根 padding(8) − 2×箭头命中宽(44) −「今天」胶囊宽（已含其文字缩放），
     * 标题实际渲染宽 = `titleWidthAt16 × (返回值 × scale / 16)`，所以按
     * `titleWidthAt16 × scale` 与可用宽求比例（scale>1 时也保证不超宽），只缩不放；
     * 空串 / 无空间退回下限。与 Dart 护栏镜像同一算式。
     */
    internal fun monthTitleTextDp(
        cardW: Float,
        todayW: Float,
        titleWidthAt16: Float,
        scale: Float,
    ): Float {
        val availW = cardW - 2f * MONTH_PAD_DP - 2f * MONTH_ARROW_DP - todayW
        if (availW <= 0f || titleWidthAt16 <= 0f || scale <= 0f) return MONTH_TITLE_MIN_DP
        return (MONTH_TITLE_DP * (availW / (titleWidthAt16 * scale)))
            .coerceIn(MONTH_TITLE_MIN_DP, MONTH_TITLE_DP)
    }

    /**
     * 把字号设成「基准 × 缩放」。
     *
     * ⚠️ **必须 `COMPLEX_UNIT_DIP`**：`COMPLEX_UNIT_SP` 会乘 `fontScale` —— 系统字号
     * 由 [systemFontFactor] 受控夹限后并入统一缩放 `s`，不是裸跟随。
     */
    private fun applyScale(v: RemoteViews, id: Int, baseDp: Float, s: Float) {
        v.setTextViewTextSize(id, TypedValue.COMPLEX_UNIT_DIP, baseDp * s)
    }

    /**
     * 一次渲染解析出的卡尺寸（dp）+ 来源（诊断日志用）。
     * [raw] 形如 `opt=351x498` / `cache=330x355` / `default=351x320`。
     */
    private data class CardSize(val w: Float, val h: Float, val raw: String)

    /**
     * options 原值 → 实际用到的尺寸（dp）：
     *   1) 两个值都 >0 → 用它，并记进 [WidgetStore.setWidgetSize]（下次缺失时沿用）；
     *   2) 缺失 / 非正 → 用上次记下的有效尺寸（与上次画面一致）；
     *   3) 从没读到过 → 缺省（宽 [DEFAULT_CARD_W_DP] × 高 [defaultH]；月历缺省是
     *      声明的最小高 320，故意保守，见 [DEFAULT_MONTH_H_DP] 注释）。
     */
    private fun resolvedSize(context: Context, widgetId: Int, rawW: Int, rawH: Int, defaultH: Int): CardSize {
        if (rawW > 0 && rawH > 0) {
            WidgetStore.setWidgetSize(context, widgetId, rawW, rawH)
            return CardSize(rawW.toFloat(), rawH.toFloat(), "opt=${rawW}x$rawH")
        }
        val cached = WidgetStore.widgetSize(context, widgetId)
        if (cached != null) {
            return CardSize(cached.first.toFloat(), cached.second.toFloat(), "cache=${cached.first}x${cached.second}")
        }
        return CardSize(DEFAULT_CARD_W_DP.toFloat(), defaultH.toFloat(), "default=${DEFAULT_CARD_W_DP}x$defaultH")
    }

    /** 读启动器给的可用尺寸（dp）并走 [resolvedSize] 的缺省回退。 */
    private fun cardSizeDp(context: Context, widgetId: Int, defaultH: Int): CardSize {
        val opt = AppWidgetManager.getInstance(context).getAppWidgetOptions(widgetId)
        val rawW = opt.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
        val rawH = opt.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
        return resolvedSize(context, widgetId, rawW, rawH, defaultH)
    }

    /** WCAG 相对亮度（sRGB 线性化）—— 与 App 的 `AppTokens.contrastRatio` 同一套算式。 */
    private fun relLuminance(color: Int): Double {
        fun lin(c: Int): Double {
            val s = c / 255.0
            return if (s <= 0.03928) s / 12.92 else Math.pow((s + 0.055) / 1.055, 2.4)
        }

        return 0.2126 * lin((color shr 16) and 0xFF) +
            0.7152 * lin((color shr 8) and 0xFF) +
            0.0722 * lin(color and 0xFF)
    }

    /** WCAG 对比度。 */
    private fun contrastRatio(fg: Int, bg: Int): Double {
        val a = relLuminance(fg)
        val b = relLuminance(bg)
        return (maxOf(a, b) + 0.05) / (minOf(a, b) + 0.05)
    }

    /**
     * 实心块上的字色：**黑或白里对比更高的那一个**。
     *
     * ⚠️ **按对比度二选一，不是拿相对亮度卡一个阈值。** 这是与 App 的
     * `AppTokens.onSolid` 逐字同一条判据 —— 那条判据之所以能保证「恒 ≥ 4.58:1」，
     * 靠的正是「两个极值里取更大的那个」，与阈值无关。
     *
     * 第一版这里写成了 `亮度 > 0.55 ? 黑 : 白`，于是 **teal（`#00B3A6`，亮度 0.549）
     * 选了白字：实测 2.63:1** —— 而 `AGENTS.md` 记着「用户自己用的就是 teal」，
     * 这一格又正是本轮唯一「字压在用户自选的颜色上」的地方。判据错在这里是**静默**的：
     * 默认的蓝选出来是对的，只有换到 teal / 橙 / 粉那几档才现形。
     *
     * ⚠️ 两个候选必须是**纯白与纯黑**：那条 ≥ 4.58 的保证是按两个极值推的，
     * 换成近黑（第一版用的是 `#111818`）最坏一档会掉到约 4.1。
     */
    private fun onSolidInk(context: Context, color: Int): Int {
        val white = context.getColor(R.color.wg_on_solid_light)
        val black = context.getColor(R.color.wg_on_solid_dark)
        return if (contrastRatio(white, color) >= contrastRatio(black, color)) white else black
    }

    /** sRGB 通道线性混合：`fg` 以 `alpha/255` 叠在 `bg` 上（整数向下取整，Dart 护栏镜像同一算式）。 */
    internal fun compositeOver(fg: Int, bg: Int, alpha: Int): Int {
        fun ch(shift: Int): Int {
            val f = (fg shr shift) and 0xFF
            val b = (bg shr shift) and 0xFF
            return (f * alpha + b * (255 - alpha)) / 255
        }
        return (0xFF shl 24) or (ch(16) shl 16) or (ch(8) shl 8) or ch(0)
    }

    /**
     * **tinted 徽章 / 胶囊 / 主色文字上的字色**（批次 5）：逐字复刻 App
     * `AppTokens.inkFor(color, background, target = 4.5)` —— 底色是 `color` 以
     * `tintAlpha/255` 叠在卡片 `surface` 上的合成色（tinted 徽章 = 14% 淡染底），
     * 前景 `color` 若已达 4.5:1 原样返回，否则朝黑/白（由底色明暗定方向）按 4%
     * 一档逼近、最多到 72%，**只动明度不动色相**（与 App 日历格 / 信息胶囊同一套）。
     * `tintAlpha = 0` 用于直接压在卡片底上的主色字（如今日卡用户备注）。
     *
     * 只用于今日卡的 accent / 班次色文字三处（待办徽章、已调班徽章、用户备注）与
     * 月历「今天」胶囊；其他班组胶囊仍走中性 muted（批次 5 明确边界）。
     */
    internal fun tintInkFor(color: Int, surface: Int, tintAlpha: Int = TINT_FILL_ALPHA): Int {
        val bg = compositeOver(color, surface, tintAlpha)
        if (contrastRatio(color, bg) >= TINT_INK_TARGET) return color
        val toward = if (relLuminance(bg) > 0.5) 0xFF000000.toInt() else 0xFFFFFFFF.toInt()
        var t = 0.08
        while (t < 0.72 - 1e-9) {
            val cand = lerpArgb(color, toward, t)
            if (contrastRatio(cand, bg) >= TINT_INK_TARGET) return cand
            t += 0.04
        }
        return lerpArgb(color, toward, 0.72)
    }

    /** 与 Flutter `Color.lerp(a, b, t)` 同式：逐通道 `floor(a + (b − a) × t + 0.5)`，alpha 保留。 */
    private fun lerpArgb(a: Int, b: Int, t: Double): Int {
        fun ch(shift: Int): Int {
            val av = (a shr shift) and 0xFF
            val bv = (b shr shift) and 0xFF
            return kotlin.math.floor(av + (bv - av) * t + 0.5).toInt().coerceIn(0, 255)
        }
        return (ch(24) shl 24) or (ch(16) shl 16) or (ch(8) shl 8) or ch(0)
    }

    /** 无障碍语义模板填充：模板为空时用 fallback；把 `{key}` 替换成值。 */
    internal fun a11yFill(template: String, fallback: String, vars: Map<String, String>): String {
        var out = template.ifEmpty { fallback }
        for ((k, v) in vars) out = out.replace("{$k}", v)
        return out
    }

    /**
     * 月历一格的**真实像素尺寸**，用来烤「今天」那块实心块。
     *
     * 为什么非要贴近真实尺寸：宿主是 `fitXY` 拉伸位图的，宽高比对不上时圆角会被
     * 拉成椭圆。格子的尺寸是 `GridLayout` 的 `rowWeight` 在布局期算出来的，渲染这侧
     * 拿不到 —— 所以按 `AppWidgetOptions` 给的实际 dp 反推（卡 padding 8dp×2、
     * 标题行 `MONTH_HEADER_DP`（批次 5 起 44dp，原 28）、周几行约 20dp、格缝 2dp×2）。
     *
     * ⚠️ **行数必须按当月真实可见行数传进来**：5 行月每行约 77dp、6 行月约 65dp
     * （差约 18%），拿固定值去反推会让其中一档明显偏矮、四角露出白卡的角尖。
     */
    /**
     * 月历单格像素尺寸。`monthCard` 每次渲染只解析一次卡尺寸（`cardSizeDp` → [CardSize]），
     * 同一份喂给这里与字号 plan —— 不会出现两次读 options 之间值变了、位图与字号对不上。
     */
    private fun monthCellPx(context: Context, sz: CardSize, rows: Int): Pair<Int, Int> {
        val wDp = sz.w
        val hDp = sz.h
        val density = context.resources.displayMetrics.density
        val cellW = (((wDp - 2f * MONTH_PAD_DP) / 7f) - 4f) * density
        val cellH = (((hDp - 2f * MONTH_PAD_DP - MONTH_HEADER_DP - 20) / rows.toFloat()) - 4f) * density
        return cellW.toInt().coerceAtLeast(1) to cellH.toInt().coerceAtLeast(1)
    }

    /**
     * 网格里**真正会被布局的行数**：槽位按周一开头排 42 个，行数 = ceil(可见槽位 / 7)。
     *
     * 「可见」= 这一天在快照窗口里（`widget_month_card.xml` 顶部那两行注释讲了
     * `rowWeight` 是按可见行数均分的）。窗口到头那几格会被设成 GONE、不参与布局。
     */
    private fun monthGridRows(snap: WidgetStore.Snapshot, gridStart: LocalDate): Int {
        val epochs = HashSet<Long>(snap.days.size * 2)
        for (d in snap.days) epochs.add(d.day)
        var visible = 0
        for (slot in 0 until 42) {
            if (epochs.contains(gridStart.plusDays(slot.toLong()).toEpochDay())) visible++
        }
        return ((visible + 6) / 7).coerceAtLeast(1)
    }

    /**
     * 小组件点击用的 requestCode 基址。
     *
     * **必须远离项目里所有既有的 requestCode 区间。** 理由：这些 PendingIntent 的意图
     * 都是「无 action、无 data 的 `MainActivity`」，而 `PendingIntent` 的身份是
     * 「requestCode + 意图的 `filterEquals`」—— `filterEquals` **只比 action/data/
     * category/component，不比 extras，也不比 flags**。所以只要 requestCode 撞上，两个
     * 逻辑上毫不相干的点击就会共用同一个 PendingIntent，配 `FLAG_UPDATE_CURRENT`
     * 互相覆盖 extras。
     *
     * 既有区间（`AlarmScheduler` / `TodoReminderReceiver` 都用 `requestCode = 各自的 id`）：
     * 班次闹钟 0..600、自定义闹钟 10000..11000、待办行提醒 20000..39999、重复待办
     * 提醒 40000..41999，另有 `AlarmRingService` 的通知点击 0 / 1（同样带着
     * `alarm_label` 打向 `MainActivity`）与 `MainActivity.REQ_PICK_RINGTONE = 40071`。
     * 取 100000 起，全部避开。
     *
     * （`REQ_PICK_RINGTONE` 那个 40071 与重复待办的号段数值上挨着，但**不是同一个
     * 池**：它是 `getActivity` 的活动池，这里是 `getBroadcast` 的闹钟池，
     * `filterEquals` 连目标组件一起比。之所以写下来，是免得下一个人看到两个
     * 4 万多的号以为撞了。）
     *
     * `WidgetRefreshScheduler.REQ = 40081` **不在此列**：它是 `getBroadcast` 给
     * `WidgetRefreshReceiver` 且 `setAction` 过，目标组件与 `filterEquals` 都不同，
     * 本来就与这里不是同一个 PendingIntent。（`MainActivity.nativePendingIntent`
     * 同理，打向 `AlarmReceiver`。）
     *
     * 这条是 Task 7 的复审在 diff 之外发现的：初稿用 `widgetId * 16`，而 widget id 是
     * **设备级全局单调计数器**（新设备上第一个小组件拿到的就是 1 左右），于是
     * `Root(1) = 16` 正好落进班次闹钟的 id 区间里（那个区间从 0 起）。后果比「点错天」
     * 更糟 —— 小组件每次渲染都会把那枚 PendingIntent 上的 `alarm_label` /
     * `alarm_detail` 抹成空，闹钟通知点开的响铃界面因此失效。
     */
    private const val WIDGET_REQ_BASE = 100_000

    /**
     * 每个小组件实例占用的 requestCode 槽位数。
     *
     * 需要 `Root` + 42 个月历格 = 43，向上取到 64。
     *
     * ⚠️ **这个数不是随便取的，它是编址方案的护栏。** `Cell(w, n) = B + 64w + 1 + n`
     * （`n` 是 0 起的格子下标，实例共 `k` 格）。只要 **`k ≤ 63`**，格子偏移 `1 + n`
     * 就恒 `< 64` —— 要进位到 `B + 64(w+1)` 需要 `1 + n = 64`，即 `k ≥ 64`。于是
     * `Cell(w, n) − Root(w) = 1 + n` 恒落 `[1, 63]`、**恒不为 0**：`Cell` 既不会撞上
     * 本实例的 `Root`，也不会撞上**别的实例**的 `Root`（`Root(m) = B + 64m` 与 `B` 的差
     * 恒是 64 的倍数）。本仓最多用到 42 格（月历），远在护栏之内。
     *
     * ⚠️ **不要把这条推广成「`Cell` 永不为 64 的倍数」——那在绝对值上是错的**：
     * `B = 100_000 ≡ 32 (mod 64)`，于是 `Cell(w, 31) = 100_032 = 64 × 1563` 就是 64 的
     * 倍数。真正起作用的永远是上面那条**偏移**性质（`Cell − Root` 恒不为 0），
     * 不是「值本身不被 64 整除」。这个撞车类在本仓**真实发生过**（见 `launchIntent`
     * 的 KDoc）。基数从 32 提到 64 之后，`Int` 溢出的 widgetId 上限从约 6710 万降到
     * 约 3350 万，仍远够用。
     */
    private const val REQ_SLOTS_PER_WIDGET = 64

    /**
     * 翻月那两枚箭头的 requestCode 基数。**广播池**，与上面 `WIDGET_REQ_BASE`
     * （活动池，点格开 App 用 `getActivity`）**是两回事**。
     *
     * 900_000 离既有占用都够远：班次闹钟 0..600、自定义闹钟 10000..11000、待办提醒
     * 20000..39999、重复待办 40000..41999、选铃声 40071、刷新闹钟 40081。
     *
     * 编号 = `BASE + widgetId * 4 + dir`（dir：0 = 上月、1 = 下月、2 = 回今天，第 4 档
     * 留给将来）—— **每个实例、每个方向各一枚**：`Intent.filterEquals` 不比 extras，
     * 撞号会让两张卡共用一个箭头（点这张、那张翻页）。基数与展开形式由
     * `widget_fixed_cards_guard_test.dart` 扫源码钉住。
     */
    private const val WIDGET_MONTH_REQ_BASE = 900_000

    /** 整卡的 requestCode：低位 0 留给「不指定日期」。 */
    private fun rootRequestCode(widgetId: Int): Int = WIDGET_REQ_BASE + widgetId * REQ_SLOTS_PER_WIDGET

    /** 第 cell 格的 requestCode。低位 +1 起，避开 `rootRequestCode` 的 0。 */
    private fun cellRequestCode(widgetId: Int, cell: Int): Int =
        WIDGET_REQ_BASE + widgetId * REQ_SLOTS_PER_WIDGET + 1 + cell

    /**
     * 翻上 / 下月（`delta = ±1`）或回今天（`delta = 0`）：发给 [WidgetRefreshReceiver]
     * 的**广播**（与上面那个活动池无关，见 [WIDGET_MONTH_REQ_BASE]）。
     *
     * 越界不由这里拦：箭头那一侧没得翻时只是画成灰的，但**点击照样挂着** ——
     * `RemoteViews` 的 `reapply` 只重放新的动作串，**没有任何办法撤掉上一次设过的
     * 点击**。所以「能不能翻」由接收端判（同一个 [monthCovered]）。
     */
    private fun monthStepIntent(context: Context, widgetId: Int, delta: Int): PendingIntent {
        val dir = when {
            delta < 0 -> 0
            delta > 0 -> 1
            else -> 2      // 点标题 = 回今天
        }
        val i = Intent(context, WidgetRefreshReceiver::class.java)
            .setAction(WidgetRefreshReceiver.ACTION_MONTH_STEP)
            .putExtra(WidgetRefreshReceiver.EXTRA_WIDGET_ID, widgetId)
            .putExtra(WidgetRefreshReceiver.EXTRA_DELTA, delta)
        return PendingIntent.getBroadcast(
            context,
            WIDGET_MONTH_REQ_BASE + widgetId * 4 + dir,
            i,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    /**
     * 打开 App 的 PendingIntent。
     *
     * 用 `getActivity` + 显式组件：隐式 LAUNCHER intent 在某些 ROM 上会被解析到
     * 「选择启动器」之类的东西上。
     *
     * ⚠️ requestCode 走上面那两个函数，**整卡与格子必须落在同一个仿射命名空间里**。
     * `PendingIntent` 的身份是「requestCode + 意图的 `filterEquals`」——而 `filterEquals`
     * **不比较 extras**，配上 `FLAG_UPDATE_CURRENT`（会覆盖 extras），两个 requestCode
     * 只要**数值相等**就会共用一个 PendingIntent、互相冲掉 `widget_day`，点一下跳到错
     * 的那天。
     *
     * **为什么步长必须与格子数错开**：（**历史注** —— 下面这个 16 格的网格是本轮删掉的
     * 旧版式，留着只是为了记下这个撞车类当初是怎么来的。）当时一个网格实例真正用到
     * `Cell(w, 0..15)`（16 格）。
     * 若步长仍是 16，末格 `Cell(m, 15) = B + 16m + 16 = B + 16(m+1)` —— **正好等于下一个
     * 实例的 `Root(m+1)`**，撞成同一个 PendingIntent；这个撞车类在本仓**真实发生过**
     * （初稿让整卡用**裸 `widgetId`**，单实例时 `16w + c ≠ w` 不自撞，所以在只有 id 34
     * 的桌面上测全过、藏得住；而 widget id **不是**「系统给的小整数」——它是设备级单调
     * 计数器，不复用，差 16 倍的两实例够得着）。当时的修法是把步长提到 32：格子偏移
     * `1 + n` ≤ 16、恒小于步长 32，`Cell(m, n) − Root(m) = 1 + n` **恒不为 0** ——
     * 于是对任意实例都不相等，单实例内也不自撞。这不是「取个大点的数保险」，
     * 而是「格子数必须与步长错开到不产生进位碰撞」的硬约束，见 `REQ_SLOTS_PER_WIDGET`。
     * **Task 7 的月历一格一码、要用满 42 格**：步长 32 已经不够 —— 第 32 格
     * `Cell(m, 31) = B + 32m + 32` 正好又是下一个实例的 `Root(m+1)`（42 > 32，直接撞车）。
     * 故基数一并提到 64：42 格 ≤ 63，格子偏移 `1 + n` ≤ 42、恒 `< 64`，`Cell − Root`
     * 因此仍恒不为 0。
     *
     * 现在 `Root(n) = WIDGET_REQ_BASE + 64n`、`Cell(m, c) = WIDGET_REQ_BASE + 64m + 1 + c`；
     * 基址再把它们整体抬离所有既有区间（见 `WIDGET_REQ_BASE`）。`widgetId` 涨到约
     * 3350 万才会 `Int` 溢出。
     */
    private fun launchIntent(context: Context, requestCode: Int, epochDay: Int? = null): PendingIntent {
        val i = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            if (epochDay != null) putExtra("widget_day", epochDay)
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            i,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    /** 主题模式 → 此刻该用暗色吗。`system` 读宿主当前的配置，所以永远是新鲜的。 */
    fun isDark(context: Context, themeMode: String): Boolean = when (themeMode) {
        "light" -> false
        "dark" -> true
        else -> (context.resources.configuration.uiMode and
                Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
    }

    /*
     * ── 主题感知的渲染（2026-11-09 起正式采用） ──
     *
     * 原来的颜色在渲染时就被烤成具体 ARGB / 具体 drawable id，而刷新只在跨天、
     * 班次边界、App 数据变化时发生 —— 系统切深浅色不触发任何一条，于是小组件
     * 永远停在最后一次渲染的那一档。
     *
     * 现在 RemoteViews 自己带上「日/夜两份值」：
     *   · 文字色走 `setColorInt`（API 31+），宿主**重新应用**时按当时的 uiMode 选；
     *   · 背景走同名 + `drawable-night` 的两份 drawable，宿主重新应用时按当时的
     *     配置解析。
     * `themeMode` 明确选了 light / dark 时仍走原来的烤死路径 —— 那时小组件不该
     * 跟系统。`API < 31` 没有 `setColorInt`，也退回烤死的那一档。
     *
     * 实测与兜底见 `docs/decisions/widget.md`（2026-11-09：MIUI 宿主会重新应用）。
     */
    private fun themedColor(
        rv: RemoteViews,
        id: Int,
        system: Boolean,
        dark: Boolean,
        light: Int,
        night: Int,
    ) {
        if (system && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            rv.setColorInt(id, "setTextColor", light, night)
        } else {
            rv.setTextColor(id, if (dark) night else light)
        }
    }

    /** 主题感知只在 API 31+ 成立：`setColorInt` 与 `-night` 必须同进同退。 */
    private fun auto(system: Boolean): Boolean =
        system && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S

    /** 卡片底：跟随系统时用带了 `-night` 的那一份。 */
    private fun cardBackground(system: Boolean, dark: Boolean): Int =
        if (auto(system)) R.drawable.widget_card_auto
        else if (dark) R.drawable.widget_card_dark else R.drawable.widget_card_light

    /** 月历面板底：同上。 */
    private fun pageBackground(system: Boolean, dark: Boolean): Int =
        if (auto(system)) R.drawable.widget_page_auto
        else if (dark) R.drawable.widget_page_dark else R.drawable.widget_page_light

    /** 月历格卡底：同上。 */
    private fun cellBackground(system: Boolean, dark: Boolean): Int =
        if (auto(system)) R.drawable.widget_cell_auto
        else if (dark) R.drawable.widget_cell_dark else R.drawable.widget_cell_light

    /**
     * 三张卡的分派。**纯渲染**：不写盘、不排闹钟、不读除宿主配置之外的任何系统状态。
     *
     * 三张注册卡各自走自己的渲染函数：`weekStrip` / `todayStandalone` / `monthCard`。
     * 4×2 工资工时卡已于 2026-12-23 批次 2 下线并入今日卡，其枚举 / `workCard()` / 布局 /
     * 预览资源已被删除清理（`WidgetVariant` 只剩三支）。
     * 旧版式的五档渲染族（两行/五行列表、一周/两周网格、网格+今日卡片的装配壳）连同
     * 尺寸分档枚举已一并删净（Task 8 清账，见那次的提交信息）—— 尺寸在编译期定死
     * （`resizeMode="none"`），这里不再有分档分支。
     */
    fun render(
        context: Context,
        snap: WidgetStore.Snapshot?,
        variant: WidgetVariant,
        widgetId: Int,
    ): RemoteViews {
        if (snap == null) {
            return placeholder(
                context,
                dark = isDark(context, "system"),
                widgetId = widgetId,
                variant = variant,
            )
        }
        val todayIndex = snap.indexOfToday()
        if (todayIndex < 0) {
            // 快照过期：App 两个多月没打开，这份 days 里已经没有今天了。
            AlarmLog.info(context, "WidgetRenderer: 快照已过期，走占位态")
            return placeholder(
                context,
                isDark(context, snap.themeMode),
                widgetId = widgetId,
                system = snap.themeMode == "system",
                variant = variant,
            )
        }
        if (!snap.hasSchedule) return empty(context, snap, widgetId)
        return when (variant) {
            WidgetVariant.WEEK_STRIP -> weekStrip(context, snap, todayIndex, widgetId)
            WidgetVariant.TODAY -> todayStandalone(context, snap, todayIndex, widgetId)
            WidgetVariant.MONTH -> monthCard(context, snap, widgetId)
        }
    }

    /**
     * 4×1 本周条：**今天所在的那一周**（周一~周日），与 App 日历的一行同构。
     *
     * 列的位置由**日期**定，不由 `todayIndex` 定：先算本周一，再逐列拿 epochDay 去
     * `days[]` 里找。窗口是绝对日期的（spec §7.1），所以本周一即使是上个月的最后几天
     * 也在窗口里 —— 这正是换窗口换来的能力。
     *
     * 「今天」那列：周几与日数字走**主色**。**不许加粗** —— `TextView` 没有
     * `setTypeface(int)` 重载，`setInt(id, "setTypeface", …)` 会在宿主进程抛 `ActionException`。
     *
     * 胶囊走**淡染配方**（14% 底 + 45% 描边）而不是实心：那是 App 日历格里班次胶囊的
     * 同一套长相（spec §4.1），文字因此走中性 ink —— 淡染底混合后≈卡片底，
     * `wg_ink_*` 必然过 AA，而 `onSolid` 那套黑/白字在淡染底上是错的。
     *
     * **没班次（`hasShift == false`）那一列整个不画胶囊**，与 App 日历格一致（`shift == null`
     * 时那块根本不画）。这里**不能**拿 `wg_empty_*` 去画「淡占位」：`WidgetChip.tintedChip`
     * 里 fill/stroke 的 alpha 是写死的（36 / 115），`Paint.setAlpha` 会**覆盖**颜色字节自带的
     * alpha —— `#14000000` 会变成一条 45% 的黑描边环，比 App 的长相响得多。正常排班里
     * 「休班」是一个**有颜色的班次定义**（`hasShift == true`），照常画胶囊 ——
     * 这条只影响空白表方案下的无班次日。
     */
    private fun weekStrip(
        context: Context,
        snap: WidgetStore.Snapshot,
        todayIndex: Int,
        widgetId: Int,
    ): RemoteViews {
        val v = RemoteViews(context.packageName, R.layout.widget_week_strip)
        val dark = isDark(context, snap.themeMode)
        val system = snap.themeMode == "system"
        v.setInt(
            R.id.wg_ws_root,
            "setBackgroundResource",
            cardBackground(system, dark),
        )
        v.setOnClickPendingIntent(R.id.wg_ws_root, launchIntent(context, rootRequestCode(widgetId)))
        // 批次 5 无障碍：根节点语义（模板来自快照 a11y，旧快照退回 openApp / 空）。
        val weekRootDesc = snap.a11y.weekRoot.ifEmpty { snap.a11y.openApp }
        if (weekRootDesc.isNotEmpty()) v.setContentDescription(R.id.wg_ws_root, weekRootDesc)

        val inkLight = context.getColor(R.color.wg_ink_light)
        val inkNight = context.getColor(R.color.wg_ink_dark)
        val mutedLight = context.getColor(R.color.wg_muted_light)
        val mutedNight = context.getColor(R.color.wg_muted_dark)

        val todayEpoch = snap.days[todayIndex].day
        val today = LocalDate.ofEpochDay(todayEpoch)
        val monday = today.minusDays((today.dayOfWeek.value - 1).toLong())

        val columns = intArrayOf(
            R.id.wg_ws_col1, R.id.wg_ws_col2, R.id.wg_ws_col3, R.id.wg_ws_col4,
            R.id.wg_ws_col5, R.id.wg_ws_col6, R.id.wg_ws_col7,
        )
        // 统一缩放 plan（批次 3）：周条与月历/今日卡同一套受控系统字号 + 宽高 fit。
        // 尺寸每次渲染只解析一次（options → 上次有效值 → 缺省），格位图与字号共用。
        val weekSize = cardSizeDp(context, widgetId, DEFAULT_WEEK_H_DP)
        val weekCardW = weekSize.w
        val weekCardH = weekSize.h
        // 「今天」那一列那块位图的尺寸（见 `stripCellPx` 的 KDoc）。一周只算一次。
        val (colW, colH) = stripCellPx(context, weekSize)
        val weekPlan = weekScalePlan(context.resources.configuration.fontScale, weekCardW, weekCardH)
        val s = weekPlan.scale
        // 落盘（AlarmLog.diagnostic）：诊断包里要能看到 options 原值与最终 s ——
        // 以前是 AlarmLog.info 只进 logcat，vivo 反馈那次诊断包一条渲染日志都没有。
        AlarmLog.diagnostic(context, "WidgetRenderer week card=${weekCardW.toInt()}x${weekCardH.toInt()} rawOpt=${weekSize.raw} font=${context.resources.configuration.fontScale} s=$s hideWeekday=${weekPlan.hideWeekday}")

        for (col in columns.indices) {
            // **先清空再填** —— 这一句是「内容变了之后小组件重影」的修复，见本文件顶部
            // 那条 addView 的说明。放在循环开头而不是紧贴 addView：`continue` 逃掉的
            // 那一支（窗口里没有这天）同样要让容器里**一个子视图都不留**，否则旧格子
            // 会缩在 GONE 的槽位里，等这个槽位下次填上时又叠一层。
            v.removeAllViews(columns[col])
            val epoch = monday.plusDays(col.toLong()).toEpochDay()
            val i = snap.days.indexOfFirst { it.day == epoch }
            if (i < 0) {
                // 窗口里没有这天（理论上不会发生 —— 窗口恒含本周一与本周日）。
                // 不当成「没有班次」画：那会理直气壮地显示一张空卡。
                v.setViewVisibility(columns[col], android.view.View.GONE)
                continue
            }
            v.setViewVisibility(columns[col], android.view.View.VISIBLE)

            val d = snap.days[i]
            val isToday = epoch == todayEpoch

            // 点某一列 → 打开 App 并跳到那天。格子占槽位 1..7。
            v.setOnClickPendingIntent(
                columns[col],
                launchIntent(context, cellRequestCode(widgetId, col), epochDay = epoch.toInt()),
            )

            val c = RemoteViews(context.packageName, R.layout.widget_strip_cell)

            // ── 「今天」那一列铺一块**实心主色** ──
            // 与月历卡那张是同一件事（两张卡在桌面同一屏上，不能一个有一个没有）。
            // 主色是用户选的，静态 drawable 做不到，只能烤位图；一周只有一张。
            if (isToday) {
                c.setViewVisibility(R.id.wg_sc_block, android.view.View.VISIBLE)
                c.setImageViewBitmap(
                    R.id.wg_sc_block,
                    // 与月历那格**同一支、同参数**（2026-10-16 同步）：半透明玻璃块。
                    // 周条这一列底下没有独立白卡（七列都在同一张卡里），块直接压在
                    // 卡自己的近白底上 —— 与月历「白卡上压块」同一个观感。
                    WidgetChip.glassBlock(
                        snap.accent, colW, colH,
                        dpToPx(context, BLOCK_CORNER_DP.toInt()).toFloat(), dpToPx(context, 2).toFloat(),
                    ),
                )
            } else {
                c.setViewVisibility(R.id.wg_sc_block, android.view.View.GONE)
            }

            // 可见性无条件设满：宿主 reapply 时只重放新动作，漏设会保持上一次的状态。
            // 极矮卡（tight）隐藏周几单字，保日数字与胶囊（仍保持两态都设满）。
            c.setViewVisibility(
                R.id.wg_sc_weekday,
                if (weekPlan.hideWeekday) android.view.View.GONE else android.view.View.VISIBLE,
            )
            c.setViewVisibility(R.id.wg_sc_day, android.view.View.VISIBLE)

            // 周标题：**单字**，与月历表头同一份（快照顶层 `weekdays`，按周一起算）。
            // 周条 7 列恰好是「本周一..本周日」，所以下标直接对得上。
            // ⚠️ 今日卡那边读的是 `days[].weekday`（完整「周几」），那是另一条路。
            c.setTextViewText(R.id.wg_sc_weekday, snap.weekdays.getOrNull(col) ?: d.weekday)
            val weekdayText = snap.weekdays.getOrNull(col) ?: d.weekday
            // 字色一律走中性 —— 块是半透明的**浅底**，`onSolidInk` 在 teal / orange 上
            // 会给白字、读不出来（与月历 `monthCard` 同一条，2026-10-15 踩过）。
            themedColor(c, R.id.wg_sc_weekday, system, dark, mutedLight, mutedNight)
            // 日数字：与 App 的格子一样只印「日」，整串「9月19日」在 46dp 宽的列里排不下。
            c.setTextViewText(R.id.wg_sc_day, LocalDate.ofEpochDay(epoch).dayOfMonth.toString())
            themedColor(c, R.id.wg_sc_day, system, dark, inkLight, inkNight)

            // 没班次就不画胶囊 —— 与 App 日历格一致（`shift == null` 时那块不画）。
            // 不能拿 `wg_empty_*` 顶：`tintedChip` 的 `Paint.setAlpha` 会覆盖颜色字节自带的
            // alpha（fill 写死 36、stroke 写死 115），`#14000000` 会变成一条 45% 黑描边环。
            // **两个方向都要设满**：宿主 reapply 只重放新动作，漏设的一边会留着上一次的状态
            // （同一实例从有班次日切到无班次日时，胶囊会残留在那里）。
            // 主班次简称 + 旧快照回退（批次 2）：只展示主班次，附加排班靠右上角那枚
            // 5dp 主色圆点提示（不把「白 / 中 / 晚」拼进胶囊挤爆列宽）。
            val abbr = d.resolvedShiftAbbr
            if (d.hasShift && abbr.isNotEmpty()) {
                c.setViewVisibility(R.id.wg_sc_pill, android.view.View.VISIBLE)
                c.setViewVisibility(R.id.wg_sc_abbr, android.view.View.VISIBLE)
                // 宽度按简称现量（与月历同一支，粗体同源量宽）。批次 3：周条接入统一缩放 s，
                // 胶囊简称基准 12dp（与月历一致），位图宽度按 12×s 量。
                // 今天那列也走淡染：以前转实心是因为淡染压在实心主色块上会糊，
                // 块改半透明浅底之后那条理由没了。
                c.setImageViewBitmap(
                    R.id.wg_sc_pill,
                    WidgetChip.tintedChip(
                        d.color,
                        chipWidthPx(context, abbr, 12f * s),
                        dpToPx(context, 18),
                    ),
                )
                c.setTextViewText(R.id.wg_sc_abbr, abbr)
                themedColor(c, R.id.wg_sc_abbr, system, dark, inkLight, inkNight)
            } else {
                c.setViewVisibility(R.id.wg_sc_pill, android.view.View.GONE)
                c.setViewVisibility(R.id.wg_sc_abbr, android.view.View.GONE)
            }
            // 多轨标记：extraLaneCount > 0 时在格子右上角亮一枚 5dp 主色圆点
            // （位图按 accent + 尺寸缓存，整周共用一张）。两个方向都设满。
            if (d.extraLaneCount > 0) {
                c.setViewVisibility(R.id.wg_sc_extra_dot, android.view.View.VISIBLE)
                c.setImageViewBitmap(
                    R.id.wg_sc_extra_dot,
                    WidgetChip.circle(snap.accent, dpToPx(context, 5)),
                )
            } else {
                c.setViewVisibility(R.id.wg_sc_extra_dot, android.view.View.GONE)
            }
            // 统一字阶 × 同一个 s：周几 12 / 日数字 13 粗体 / 简称 12 粗体（布局初值同档）。
            applyScale(c, R.id.wg_sc_weekday, 12f, s)
            applyScale(c, R.id.wg_sc_day, 13f, s)
            applyScale(c, R.id.wg_sc_abbr, 12f, s)

            // 批次 5 无障碍：每列（可点）给出「周几 + 日期 + 班次」语义，模板来自快照 a11y；
            // 旧快照没有模板时退回「周几 日期 班次」的最简拼串。
            val colShiftTitle = if (d.hasShift && d.resolvedShiftName.isNotEmpty()) {
                d.resolvedShiftName
            } else {
                d.weekday
            }
            val colDesc = a11yFill(
                snap.a11y.weekCol,
                "$weekdayText ${d.dateShort} $colShiftTitle",
                mapOf(
                    "weekday" to weekdayText,
                    "date" to d.dateShort,
                    "shift" to colShiftTitle,
                ),
            )
            v.setContentDescription(columns[col], colDesc)

            v.addView(columns[col], c)
        }
        return v
    }

    /**
     * 那个月能不能画：它的**42 格**（从该月 1 日所在周的周一起连续 42 天）全在快照
     * 覆盖的范围内。翻月的箭头灰不灰、接收端吞不吞这枚点击，用的都是它。
     *
     * 为什么问「42 格」而不是「这个月在 `snap.months` 里」：窗口是按整周对齐的，
     * 边上那两个月可能**只被蹭到几天** —— 那种月份列在 `months` 里，却画不出一张完整
     * 的月历（大半格子没数据）。判据必须与「画得出来」严格一致，否则箭头亮着、
     * 点下去是一张空卡。
     */
    internal fun monthCovered(snap: WidgetStore.Snapshot?, firstOfMonth: LocalDate): Boolean {
        if (snap == null || snap.days.isEmpty()) return false
        val start = firstOfMonth
            .minusDays((firstOfMonth.dayOfWeek.value - 1).toLong())
            .toEpochDay()
        return start >= snap.days.first().day && start + 41 <= snap.days.last().day
    }

    /**
     * 这个实例**现在显示的是哪个月**：锚点 ?? 今天那个月；**锚点那个月要是画不出来
     * 就当没设**（数据过期 / 被挤到窗口外）。
     *
     * ⚠️ **接收端算目标月也走这里**，不许自己去读 `WidgetStore.monthAnchor`：盘上那个
     * 锚点可能已经是一个渲染端不认的值，两边各判一次就会出现「箭头作用在你没看见的
     * 那个月」—— 点一下跳到莫名其妙的地方。
     */
    internal fun displayedMonth(
        context: Context,
        widgetId: Int,
        snap: WidgetStore.Snapshot?,
    ): LocalDate {
        val todayFirst = WidgetClock.today().withDayOfMonth(1)
        val anchored = WidgetStore.monthAnchor(context, widgetId)
            ?.let { LocalDate.ofEpochDay(it).withDayOfMonth(1) }
        return if (anchored != null && monthCovered(snap, anchored)) anchored else todayFirst
    }

    /**
     * 4×5 整月：月份标题 + 周几行 + 6×7 格。
     *
     * **渲染哪个月**由 [displayedMonth] 定（锚点 ?? 今天，锚点画不出来就当没设）——
     * 不由快照的生成月定，也不需要 App 活着：数据早就在窗口里。
     *
     * **42 格是连续 42 天**（v0.9.17 起）：起点是「该月 1 日所在周的周一」，于是月头
     * 月尾那几格画的是**相邻月份**的日子（整格退到后景：日数字走 muted、胶囊位图走
     * [ADJACENT_PILL_ALPHA]、简称也走 muted）——整张卡读起来是一段连续的日子。
     * 窗口外的格仍然 GONE：**「相邻月」与「没数据」是两回事**。
     *
     * 月份标题从 `snap.months` 里按「年-月」查；**查不到就隐藏标题行**，
     * 绝不借相邻月份的标题顶上。
     *
     * 42 格共用 `widget_month_cell` 一张布局、每格一个 `RemoteViews` 实例；胶囊是
     * **定尺 40×18dp** 的 `tintedChip` 位图，靠 `WidgetChip` 的 LruCache 按 (颜色, 尺寸)
     * 复用 —— 同尺寸 + 同色共一张，42 格实际只画得出屈指可数的几张。**别在这条路上
     * 按格子改尺寸或按格子造唯一颜色**，那会把这套复用打掉（Task 1 的探针结论）。
     *
     * 没班次（空白表方案）那格不画胶囊，与 App 日历格一致（`shift == null` 时那块
     * 根本不画）—— 完整理由见 [weekStrip] 里那条「不能拿 `wg_empty_*` 顶上」。
     *
     * 不收 `todayIndex`：本卡渲染哪个月由锚点决定、42 格又是连续的日子，「今天」只能
     * 按日期现算（`epoch == todayEpoch`），快照里那份下标在这里用不上。
     */
    private fun monthCard(
        context: Context,
        snap: WidgetStore.Snapshot,
        widgetId: Int,
    ): RemoteViews {
        val v = RemoteViews(context.packageName, R.layout.widget_month_card)
        val dark = isDark(context, snap.themeMode)
        val system = snap.themeMode == "system"
        // 面板底**扮 App 的「日历页」**（浅灰 / 深底），42 张白格垫在它上面 ——
        // App 里就是这层关系（白卡垫在 `bgLight #F5F6FA` 上），桌面上没有「页面」
        // 这一层，得让面板去扮，白卡才显出来。见 `widget_page_*.xml`。
        v.setInt(
            R.id.wg_m_root,
            "setBackgroundResource",
            pageBackground(system, dark),
        )
        v.setOnClickPendingIntent(R.id.wg_m_root, launchIntent(context, rootRequestCode(widgetId)))
        val monthRootDesc = snap.a11y.monthRoot.ifEmpty { snap.a11y.openApp }
        if (monthRootDesc.isNotEmpty()) v.setContentDescription(R.id.wg_m_root, monthRootDesc)
        // 月历卡是页面底（不透明 widget_page_*），不是卡片底 —— 标题行「今天」淡染字
        // 必须按页底最坏端点选 ink（复审阻塞：此前误用 CARD_SURFACE 在 #F2F4F9 上
        // primary 4.487 / orange 4.495 跌破 4.5）。
        val pageSurface = if (dark) PAGE_SURFACE_DARK else PAGE_SURFACE_LIGHT

        val inkLight = context.getColor(R.color.wg_ink_light)
        val inkNight = context.getColor(R.color.wg_ink_dark)
        val mutedLight = context.getColor(R.color.wg_muted_light)
        val mutedNight = context.getColor(R.color.wg_muted_dark)
        val holiday = context.getColor(R.color.wg_holiday)

        val today = WidgetClock.today()
        val todayEpoch = today.toEpochDay()
        // 显示哪个月见 `displayedMonth` 的注释（锚点在盘上、但画不出来时按没设处理）。
        val firstOfMonth = displayedMonth(context, widgetId, snap)

        // 网格起点 / 当月可见行数 / 格子像素尺寸：整月只算一次（`monthCellPx` 里那次
        // `getAppWidgetOptions` 是一次 binder IPC，绝不能放进 42 格循环）。
        val leading = firstOfMonth.dayOfWeek.value - 1   // 周一 = 1 → 前导天数
        val gridStart = firstOfMonth.minusDays(leading.toLong())
        val cellRows = monthGridRows(snap, gridStart)
        // 尺寸每次渲染只解析一次（options → 上次有效值 → 缺省）：格位图尺寸与字号 plan 共用
        // 同一组宽高（旧写法 monthCellPx 与 cardSizeDp 各读一次 options，多一次 binder IPC，
        // 两次之间 options 变了还会让位图与字号对不上）。
        val monthSize = cardSizeDp(context, widgetId, DEFAULT_MONTH_H_DP)
        val mCardW = monthSize.w
        val mCardH = monthSize.h
        val (cellW, cellH) = monthCellPx(context, monthSize, cellRows)

        // 统一缩放（批次 3）：月历整卡所有字（标题/箭头/周几/格内日·胶囊·农历）共用同一个 s，
        // 不再只按行槽高放大到 1.25。格子尺寸取上面那一份（px → dp）。
        val cellDensity = context.resources.displayMetrics.density
        val monthPlan = monthCellPlan(
            context.resources.configuration.fontScale,
            cellW / cellDensity,
            cellH / cellDensity,
        )
        val monthScale = monthPlan.scale
        val hideLunar = monthPlan.hideLunar
        // 落盘（AlarmLog.diagnostic）：rawOpt 记尺寸来源（opt=启动器原值 / cache=沿用上次
        // 有效值 / default=缺省）—— 下次再遇「字体忽大忽小」直接看这一行就能钉死原因。
        AlarmLog.diagnostic(context, "WidgetRenderer month card=${mCardW.toInt()}x${mCardH.toInt()} rawOpt=${monthSize.raw} rows=$cellRows cell=${cellW}x$cellH font=${context.resources.configuration.fontScale} s=$monthScale hideLunar=$hideLunar")
        // 尺寸来源变了（options 出现 / 消失）才落一行 info 到 logcat（不写盘，避免刷屏）：
        // 真机 adb logcat 上能直接看到「哪一次渲染开始回退」。
        val srcKey = monthSize.raw.substringBefore('=')
        if (srcKey != lastSizeSource) {
            lastSizeSource = srcKey
            AlarmLog.info(context, "WidgetRenderer size source -> ${monthSize.raw}")
        }

        // ── 标题行：‹ 月份 › ──
        val title = snap.months.firstOrNull {
            it.y == firstOfMonth.year && it.m == firstOfMonth.monthValue
        }
        if (title == null) {
            // 查不到就隐藏（绝不借相邻月份的标题顶上）—— 既有纪律，不改。
            v.setViewVisibility(R.id.wg_m_title, android.view.View.GONE)
        } else {
            v.setViewVisibility(R.id.wg_m_title, android.view.View.VISIBLE)
            v.setTextViewText(R.id.wg_m_title, title.title)
            themedColor(v, R.id.wg_m_title, system, dark, mutedLight, mutedNight)
        }
        // 批次 5：标题行紧凑「今天 / Today」胶囊（主色淡染 + tintInkFor 字色），
        // 点它 = `monthStepIntent(delta 0)` 回本月；外层 44×44dp 命中区（见布局）。
        val todayLabel = snap.today
        // Today 胶囊的实际像素宽 = max(44dp 命中宽, 12dp×monthScale 文字宽 + 左右 20dp)，
        // 与布局 / tintedChip 位图同源；旧快照没有 today 时不占宽。
        val todayPxW = if (todayLabel.isNotEmpty()) {
            maxOf(
                dpToPx(context, 44),
                textWidthPx(context, todayLabel, 12f * monthScale, true).toInt() +
                    dpToPx(context, 20),
            )
        } else {
            0
        }
        // 标题 shrink-only（批次 5 收尾）：英文 / 窄卡标题在 16dp 放不下时按实测宽缩，
        // 底线 11dp；再乘月历统一缩放 monthScale。标题为空（查不到月）保持基准 16。
        val titleBaseDp = if (title != null) {
            monthTitleTextDp(
                mCardW,
                todayPxW / cellDensity,
                textWidthPx(context, title.title, MONTH_TITLE_DP, true) / cellDensity,
                monthScale,
            )
        } else {
            MONTH_TITLE_DP
        }
        // 月历标题行 / 周几行也接入同一缩放（批次 3）：标题 16 粗体（可缩）、箭头 16、周几 12。
        applyScale(v, R.id.wg_m_title, titleBaseDp, monthScale)
        applyScale(v, R.id.wg_m_prev, 16f, monthScale)
        applyScale(v, R.id.wg_m_next, 16f, monthScale)
        applyScale(v, R.id.wg_m_today_text, 12f, monthScale)

        if (todayLabel.isNotEmpty()) {
            v.setViewVisibility(R.id.wg_m_today, android.view.View.VISIBLE)
            v.setTextViewText(R.id.wg_m_today_text, todayLabel)
            v.setImageViewBitmap(
                R.id.wg_m_today_bg,
                WidgetChip.tintedChip(snap.accent, todayPxW, dpToPx(context, 24)),
            )
            v.setTextColor(R.id.wg_m_today_text, tintInkFor(snap.accent, pageSurface))
        } else {
            // 旧快照 / 异常：没有今天文案时隐藏按钮（但仍设满可见性，reapply 纪律）。
            v.setViewVisibility(R.id.wg_m_today, android.view.View.GONE)
        }
        v.setOnClickPendingIntent(R.id.wg_m_today, monthStepIntent(context, widgetId, 0))
        // 批次 5 无障碍：标题行各可点控件语义（模板来自快照 a11y）。
        if (snap.a11y.monthPrev.isNotEmpty()) {
            v.setContentDescription(R.id.wg_m_prev, snap.a11y.monthPrev)
        }
        if (snap.a11y.monthNext.isNotEmpty()) {
            v.setContentDescription(R.id.wg_m_next, snap.a11y.monthNext)
        }
        if (snap.a11y.monthToday.isNotEmpty()) {
            v.setContentDescription(R.id.wg_m_today, snap.a11y.monthToday)
        }
        val titleText = title?.title ?: ""
        v.setContentDescription(
            R.id.wg_m_title,
            a11yFill(snap.a11y.monthTitle, titleText, mapOf("title" to titleText)),
        )
        // **箭头永远设点击**，哪怕那一侧没得翻：`RemoteViews` 的 `reapply` 只重放
        // **新的**动作串，**没有任何办法撤掉上一次设过的点击**（与 v0.9.9 那条
        // `removeAllViews` 同源：宿主会复用已在的那棵视图树）。所以「到头了」由
        // **接收端**判 —— 颜色只作提示：能翻 = ink，翻不动 = muted（与标题同档）。
        val prevCovered = monthCovered(snap, firstOfMonth.minusMonths(1))
        val nextCovered = monthCovered(snap, firstOfMonth.plusMonths(1))
        themedColor(
            v, R.id.wg_m_prev, system, dark,
            if (prevCovered) inkLight else mutedLight,
            if (prevCovered) inkNight else mutedNight,
        )
        themedColor(
            v, R.id.wg_m_next, system, dark,
            if (nextCovered) inkLight else mutedLight,
            if (nextCovered) inkNight else mutedNight,
        )
        v.setOnClickPendingIntent(R.id.wg_m_prev, monthStepIntent(context, widgetId, -1))
        v.setOnClickPendingIntent(R.id.wg_m_next, monthStepIntent(context, widgetId, 1))
        // 点中间的月份文字 = 回今天（已经是今天那个月时是 no-op）。
        v.setOnClickPendingIntent(R.id.wg_m_title, monthStepIntent(context, widgetId, 0))

        // ── 周几行（7 条文案来自快照，原生不做 i18n） ──
        val wdIds = intArrayOf(
            R.id.wg_m_wd1, R.id.wg_m_wd2, R.id.wg_m_wd3, R.id.wg_m_wd4,
            R.id.wg_m_wd5, R.id.wg_m_wd6, R.id.wg_m_wd7,
        )
        for (i in wdIds.indices) {
            val text = snap.weekdays.getOrNull(i)
            if (text == null) {
                // 快照只有 7 条文案时不会走到这里；真缺了就隐藏，不拿别的顶上。
                v.setViewVisibility(wdIds[i], android.view.View.GONE)
            } else {
                v.setViewVisibility(wdIds[i], android.view.View.VISIBLE)
                v.setTextViewText(wdIds[i], text)
                themedColor(v, wdIds[i], system, dark, mutedLight, mutedNight)
            }
            applyScale(v, wdIds[i], 12f, monthScale)
        }

        // ── 42 格：从「该月 1 日所在周的周一」起**连续** 42 天 ──
        //
        // 月头月尾那几格因此画的是**相邻月份**的日子，整张卡读起来是一段连续的日子。
        // 窗口外的格仍然 GONE —— 「相邻月」（有数据、照画）与「没数据」（挖空）是两回事。
        val slotIds = IntArray(42) { i ->
            context.resources.getIdentifier("wg_m_slot${i + 1}", "id", context.packageName)
        }
        // 格子尺寸 `cellW / cellH` 已在函数开头、42 格循环之外算好（见那里注释）。

        // 42 格共用同一个 s = monthScale（循环外算一次 —— 别按格子算，会把位图缓存冲爆）。
        // 胶囊位图的**高度**按同一 s 缩放（18dp × s）；**宽度**按各格简称现量（`chipWidthPx`，
        // 粗体同源），量宽字号 = `design_tokens.cellShift` 基准 12 × s。
        val pillH = (18f * monthScale * cellDensity).toInt().coerceAtLeast(1)
        val chipTextDp = 12f * monthScale

        for (slot in 0 until 42) {
            // 先清空再填，理由与 `weekStrip` 那处逐字相同（含放在循环开头而非 addView
            // 前面的取舍）。42 格每格都要清 —— 窗外那几格也走这里。
            v.removeAllViews(slotIds[slot])
            val date = gridStart.plusDays(slot.toLong())
            val epoch = date.toEpochDay()
            val i = snap.days.indexOfFirst { it.day == epoch }
            if (i < 0) {
                // 快照没盖到这一天（窗口到头了 / 快照过期）。挖空 —— 画一张理直气壮的
                // 错日子比空着更糟。
                v.setViewVisibility(slotIds[slot], android.view.View.GONE)
                continue
            }
            v.setViewVisibility(slotIds[slot], android.view.View.VISIBLE)

            // 点某一格 → 打开 App 并跳到那天。相邻月的格同样如此（点 8 月 31 日就跳
            // 8 月 31 日，语义自洽）。格子占槽位 1..42（一个实例 64 个槽位）。
            v.setOnClickPendingIntent(
                slotIds[slot],
                launchIntent(context, cellRequestCode(widgetId, slot), epochDay = epoch.toInt()),
            )

            val d = snap.days[i]
            val inMonth = date.year == firstOfMonth.year &&
                date.monthValue == firstOfMonth.monthValue
            val isToday = epoch == todayEpoch
            // 批次 5：周末两列（周六/周日，原生按 LocalDate.dayOfWeek 算，不改协议）
            // 用 muted/faint 区分：日数字 muted、非今日的胶囊压到 0.85 透明度；节假日红保留。
            val isWeekend = date.dayOfWeek.value >= 6
            // 批次 5 无障碍：整格（可点）语义 = 日期 + 主班次名，模板来自快照 a11y；
            // 旧快照退回「日期 班次」最简拼串。
            val cellShift = if (d.hasShift && d.resolvedShiftName.isNotEmpty()) {
                d.resolvedShiftName
            } else {
                d.weekday
            }
            v.setContentDescription(
                slotIds[slot],
                a11yFill(
                    snap.a11y.monthCell,
                    "${d.dateShort} $cellShift",
                    mapOf("date" to d.dateShort, "shift" to cellShift),
                ),
            )
            val c = RemoteViews(context.packageName, R.layout.widget_month_cell)

            // ── 格子卡底（贴齐 App：白卡垫在「页面」上）──
            // 用**静态 `<shape>`**：圆角随控件尺寸走，天然不会被 `fitXY` 拉成椭圆。
            //
            // 2026-10-15：**今天那一格不再置 0 了**。原先置 0 是因为块是实心位图、
            // 卡底是静态 drawable，两者圆角在宽高比不一致时会错开、四角露出白卡的尖。
            // 现在块改回**半透明**（见下面那段），它本来就该压在白卡上 —— 与 App 里
            // 「页面底 → 白卡 → 主色块」三层同构。
            c.setInt(
                R.id.wg_mc_root,
                "setBackgroundResource",
                cellBackground(system, dark),
            )

            // ── 「今天」那块**半透明玻璃块**（2026-10-15 从实心改回来）──
            // 用户原话：「问题就出在这格子的外观跟 App 里的差别太多了，尤其是那个
            // 半透明块，如果你能实现的话，那基本上就很好了」。
            //
            // 当初（v0.11.9）做诚实的理由已经不成立了：那条写的是「半透明块压在任意
            // 壁纸上会消失」，而**同一轮**已经把月历的面板底换成了不透明的页面色、
            // 格子换回了白卡 —— 块压在白卡上，跟 App 里是同一个结构。App 那枚块自己
            // 也**不带模糊**（模糊在页面背景那一层）。详见规格 §5。
            //
            // 尺寸在循环外算好了（`cellW` / `cellH`），这里只贴。
            // 描边 1dp（2027-01-01）：与邻格白卡 `widget_cell_*` 的 1dp 描边同源，
            // 原来 2dp 双层边显重。周条那一处不动。
            if (isToday) {
                c.setViewVisibility(R.id.wg_mc_block, android.view.View.VISIBLE)
                c.setImageViewBitmap(
                    R.id.wg_mc_block,
                    WidgetChip.glassBlock(
                        snap.accent,
                        cellW,
                        cellH,
                        dpToPx(context, BLOCK_CORNER_DP.toInt()).toFloat(),
                        dpToPx(context, 1).toFloat(),
                    ),
                )
            } else {
                c.setViewVisibility(R.id.wg_mc_block, android.view.View.GONE)
            }

            // 可见性两个方向都要设满：宿主 `reapply` 只重放新动作，漏设的一边会留着
            // 上一次的状态。
            c.setViewVisibility(R.id.wg_mc_day, android.view.View.VISIBLE)
            c.setTextViewText(R.id.wg_mc_day, date.dayOfMonth.toString())
            // 三个字号一起按格子缩放。基准数与 `widget_month_cell.xml` 里的初值、
            // 以及 `design_tokens.dart` 的三个令牌**三处同源**：
            //   日数字 = cellDateSm 13 / 胶囊字 = cellShift 12 / 农历 = tinyLabel 11
            applyScale(c, R.id.wg_mc_day, 13f, monthScale)
            applyScale(c, R.id.wg_mc_abbr, 12f, monthScale)
            applyScale(c, R.id.wg_mc_lunar, 11f, monthScale)
            // 三种字色（批次 5）：今天格保持中性 ink 压在 accent 玻璃块上（对比度足够，
            // 不把字改成主色）；当月工作日 ink；相邻月与周末 muted（周末 faint 区分）。
            // 字重仍然只能靠布局里的 `textStyle`：`TextView` 没有 `setTypeface(int)`，
            // 反射会在宿主进程抛 `ActionException`。
            val useInk = (inMonth && !isWeekend) || isToday
            themedColor(
                c, R.id.wg_mc_day, system, dark,
                if (useInk) inkLight else mutedLight,
                if (useInk) inkNight else mutedNight,
            )

            // 没班次就不画胶囊 —— 与 App 日历格一致（`shift == null` 时那块根本不画）。
            // **相邻月的格照样画**（2026-09-30 定的「日数变灰、胶囊照画」），但整格
            // 再淡一档（2026-12-18 用户反馈「胶囊颜色跟本月一样，区分不出上月/当月/下月」）：
            // 胶囊位图压视图 alpha、简称走 muted。**两个方向都要显式设满**：
            // 宿主 reapply 只重放新动作，漏设的一边会保留上一次的淡度。
            // 点 alpha 而不是另烤一张淡位图：位图缓存照旧只按 (颜色, 尺寸) 复用。
            val pillAlpha = when {
                !inMonth -> ADJACENT_PILL_ALPHA
                isWeekend && !isToday -> 0.85f
                else -> 1f
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                c.setFloat(R.id.wg_mc_pill, "setAlpha", pillAlpha)
            } else {
                // P0（API 26–30）：`View.setAlpha(float)` 直到 API 31 才标
                // `@RemotableViewMethod`，旧系统上 RemoteViews.apply 直接抛
                // `ActionException: ... can't use method with RemoteViews: setAlpha(float)`。
                // 改调 `ImageView.setImageAlpha(int)`（API 26–30 与 31+ 均为
                // `@RemotableViewMethod`）：`wg_mc_pill` 是纯位图 ImageView（无背景、无子
                // 视图），只改 drawable alpha 与 View alpha 视觉等价；0..255 与 0f..1f
                // 四舍五入换算（0.45→115、0.85→217、1→255）。
                c.setInt(R.id.wg_mc_pill, "setImageAlpha", Math.round(pillAlpha * 255f))
            }
            // **不能**拿 `wg_empty_*` 顶上：`tintedChip` 里 `Paint.setAlpha` 会**覆盖**颜色
            // 字节自带的 alpha（fill 写死 36、stroke 写死 115），`#14000000` 会变成一条 45%
            // 的黑描边环，比 App 的长相响得多。正常排班里「休班」是一个**有颜色的班次定义**
            // （`hasShift == true`），照常画胶囊 —— 这条只影响空白表方案下的无班次日。
            // 主班次简称 + 旧快照回退（批次 2）：多轨只显示主班次，附加轨靠右上角
            // 那枚 5dp 主色圆点提示（与周条同一枚，位图缓存复用）。
            val abbr = d.resolvedShiftAbbr
            if (d.hasShift && abbr.isNotEmpty()) {
                c.setViewVisibility(R.id.wg_mc_pill, android.view.View.VISIBLE)
                c.setViewVisibility(R.id.wg_mc_abbr, android.view.View.VISIBLE)
                // **高度**恒定（循环外算好的 pillH）；**宽度按这一格的简称现量** ——
                // 与 App 的 `_shiftChip` 同一条（「白」窄、「大休」宽）。
                // LruCache 不会炸：宽度只由 (字号 × 文字宽) 决定，同宽的简称自然共用
                // 同一张位图，一屏仍是屈指可数的几张。**别按格子造唯一尺寸**（那才会冲爆）。
                // **今天那格也走淡染**：以前它转实心是因为淡染压在实心主色块上会糊成
                // 一片 —— 块改成半透明浅底之后那条理由没了，与 App 的普通格一致。
                c.setImageViewBitmap(
                    R.id.wg_mc_pill,
                    WidgetChip.tintedChip(
                        d.color, chipWidthPx(context, abbr, chipTextDp), pillH,
                    ),
                )
                c.setTextViewText(R.id.wg_mc_abbr, abbr)
                // 字色走中性：与日数字同一判据 `useInk`（当月工作日 `ink`；相邻月与
                // 周末 `muted`，都压在白卡上、对比度过 AA），与胶囊的视图 alpha 一起
                // 把相邻月整格退到后景、周末列也一档退后（批次 5）。
                themedColor(
                    c, R.id.wg_mc_abbr, system, dark,
                    if (useInk) inkLight else mutedLight,
                    if (useInk) inkNight else mutedNight,
                )
            } else {
                c.setViewVisibility(R.id.wg_mc_pill, android.view.View.GONE)
                c.setViewVisibility(R.id.wg_mc_abbr, android.view.View.GONE)
            }
            // 多轨标记：与周条同款 5dp 主色圆点，贴格子右上角、不改胶囊几何；
            // 42 格共用同一张缓存位图。两个方向都设满。
            if (d.extraLaneCount > 0) {
                c.setViewVisibility(R.id.wg_mc_extra_dot, android.view.View.VISIBLE)
                c.setImageViewBitmap(
                    R.id.wg_mc_extra_dot,
                    WidgetChip.circle(snap.accent, dpToPx(context, 5)),
                )
            } else {
                c.setViewVisibility(R.id.wg_mc_extra_dot, android.view.View.GONE)
            }

            // 农历：紧凑档（真实格高装不下三行）整行隐藏，两个方向都显式设满
            // （宿主 reapply 只重放新动作）；三行档才写字/上色。
            if (hideLunar) {
                c.setViewVisibility(R.id.wg_mc_lunar, android.view.View.GONE)
            } else {
                c.setViewVisibility(R.id.wg_mc_lunar, android.view.View.VISIBLE)
                c.setTextViewText(R.id.wg_mc_lunar, d.lunarShort)
                // 农历字色（批次 5 注释校正）：今天格用的是**半透明 accent 玻璃块 + 中性 ink**，
                // 不再有「块上字」那回事；法定节假日红字全年保留（含今天格）。
                themedColor(
                    c, R.id.wg_mc_lunar, system, dark,
                    if (d.lunarIsHoliday) holiday else mutedLight,
                    if (d.lunarIsHoliday) holiday else mutedNight,
                )
            }

            v.addView(slotIds[slot], c)
        }
        return v
    }

    /**
     * 本周条一列的真实像素尺寸（同 `monthCellPx` 的理由：位图被 `fitXY` 拉伸，
     * 宽高比对不上时圆角会被拉成椭圆）。周条**没有标题行与周几行** ——
     * 只有卡 padding 与块自己的外边距，所以比月历那格矮得多。
     *
     * ⚠️ **那两个减数是「布局里让掉了多少」，三个地方是一组，改一个要改三个**
     * （2026-10-16 用户真机反馈那轮改过一次，由 `widget_cell_block_guard_test.dart`
     * 逐个数对账）：
     *   · 宽：`- 16` 是 `widget_week_strip.xml` 的横向内边距 8dp × 2，
     *         `- 4` 是 `widget_strip_cell.xml` 里块自己的 2dp × 2。
     *   · 高：`- 6` 是那边的**纵向**内边距 3dp × 2 + 块纵向外边距 0。
     *
     * 纵向那两个数为什么与横向不同：块在纵向要长到「周几离上沿、下夜胶囊离下沿」
     * 与横向那 6.7dp 同一个量级 —— 原来横向 8dp + 块 2dp 时，块离卡上下沿 8.7dp，
     * 可块**里面**只剩 3.7dp / 5.3dp。真机量出来的数写在两份布局的头注里。
     */
    /** 周条单格像素尺寸（与月历 `monthCellPx` 同理：与字号 plan 共用同一份 [CardSize]）。 */
    private fun stripCellPx(context: Context, sz: CardSize): Pair<Int, Int> {
        val wDp = sz.w
        val hDp = sz.h
        val density = context.resources.displayMetrics.density
        val cellW = (((wDp - 16) / 7f) - 4f) * density
        val cellH = (hDp - 6) * density
        return cellW.toInt().coerceAtLeast(1) to cellH.toInt().coerceAtLeast(1)
    }

    /**
     * 今日卡片。照搬 App 底栏信息卡的**完整版**（`calendar_screen.dart` 的 `_infoCard`，
     * 不是 `compact` 版），元素与配方逐项对照 spec §7。
     *
     * ⚠️ **跨天降级**：`todayCard` 里的农历、待办数、其他班组都是**生成那天**的，
     * 而跨天刷新时原生只能对表右移、重算不了。所以先拿 `todayCard.day` 跟今天比：
     * 对不上就把这三样留空，只显示 `days[todayIndex]` 里那份按日期烘焙的数据
     * （日期、班次、时间）。**绝不把旧数据当成今天显示。**
     *
     * 命名是 `renderTodayCard` 而不是 `todayCard`：快照里有个属性也叫 `snap.todayCard`，
     * 同一屏里 `val tc = snap.todayCard` 挨着 `todayCard(...)` 读起来太绕（控制方裁定）。
     *
     * ⚠️ 本函数渲染的内容**永远在外壳内**（唯一的调用方是 `todayStandalone` 的槽位），
     * 所以自己**不画**卡片底 —— 画了就是双层边：外壳根与卡片根铺同一张带 `1dp`
     * stroke / 22dp 圆角的 drawable，成品上会多出一圈圆角描边、悬在外壳边框内侧。
     * 卡片底只画一层，在外壳上。
     */
    private fun renderTodayCard(
        context: Context,
        snap: WidgetStore.Snapshot,
        todayIndex: Int,
        widgetId: Int,
    ): RemoteViews {
        val v = RemoteViews(context.packageName, R.layout.widget_today_card)
        val dark = isDark(context, snap.themeMode)
        val system = snap.themeMode == "system"
        v.setOnClickPendingIntent(
            R.id.wg_tc_root,
            launchIntent(context, rootRequestCode(widgetId)),
        )

        val inkLight = context.getColor(R.color.wg_ink_light)
        val inkNight = context.getColor(R.color.wg_ink_dark)
        val mutedLight = context.getColor(R.color.wg_muted_light)
        val mutedNight = context.getColor(R.color.wg_muted_dark)
        val cardSurface = if (dark) CARD_SURFACE_DARK else CARD_SURFACE_LIGHT

        // 日期/班次/时间/色点一律取 `days[todayIndex]` 而**不是** `todayCard` ——
        // `days[]` 会被原生对表右移、永远是对的；`todayCard` 不会。
        val d = snap.days[todayIndex]
        val tc = snap.todayCard
        val stale = tc == null || tc.day != WidgetClock.today().toEpochDay()
        // 「N 项待办」徽章的文字：为空（没有待办）或快照跨天 → 整块隐藏。
        // 必须先于 todayScalePlan 算出来：宽度模型按这枚徽章实际 GONE/VISIBLE 扣固定宽
        // （`todayScalePlan` 的 todoVisible 与此处同源），无待办时不白占 90dp。
        val todoText = if (stale) null else tc.todoBadge
        val todoVisible = todoText != null

        // 统一缩放 plan（批次 3）：可用宽高来自启动器 options（缺省按 4 列实测校准），
        // 系统 fontScale 受控夹限后并入同一个 s；空间不够时依次降档隐藏次要内容
        // （COMPACT：隐藏其他班组 + 用户备注；MINIMAL：再隐藏农历），保证
        // 「本月统计 + 工作块（含发薪/预计工资）」不裁、不溢出。所有文字（含徽章、
        // 班组胶囊嵌套文字）共用同一个 s。
        val todaySize = cardSizeDp(context, widgetId, DEFAULT_TODAY_H_DP)
        val cardW = todaySize.w
        val cardH = todaySize.h
        val (lunarLines, noteLines) = todayContentLines(
            context, snap, todayIndex, context.resources.configuration.fontScale, cardW,
        )
        val todayPlan = todayScalePlan(
            context.resources.configuration.fontScale, cardW, cardH, todoVisible,
            lunarLines, noteLines,
        )
        val s = todayPlan.scale
        val availW = cardW - TODAY_CARD_PAD_H
        val density = context.resources.displayMetrics.density
        AlarmLog.diagnostic(context, "WidgetRenderer today card=${cardW.toInt()}x${cardH.toInt()} rawOpt=${todaySize.raw} font=${context.resources.configuration.fontScale} s=$s mode=${todayPlan.mode}")

        // ── 0. 左边那条通高的主色竖条 ──
        // 与 App 的信息卡对齐（`Positioned(left: 0, top/bottom: spaceLg, width: 6)`）：
        // **6dp 宽、通到内容底、圆头**。颜色跟当天班次色走、没班次退回主色（与 App
        // `accent = shift != null ? shift.color : primary` 同一条）。
        //
        // ⚠️ 位图高给 **200dp 这个「够长的常量」**，由 `fitXY` 拉到真实内容高
        // （约 168~192dp）：`bar()` 的圆头半径是 `w/2 = 3dp`，200 → 168~192 这一步
        // 缩放让两端半圆半径浮动在 2.5~3.4dp，肉眼看不出。**别去精算内容高** ——
        // 它随农历折行与「本月统计」有无而变化。
        // ⚠️ 布局那一侧必须能让它拉到内容高：根是**横向 LinearLayout**（`match_parent`
        // 高的子层会被二次测量成邻列高）；换成 FrameLayout 就会解析成固定 200dp。
        v.setImageViewBitmap(
            R.id.wg_tc_bar,
            WidgetChip.bar(
                if (d.hasShift) d.color else snap.accent,
                dpToPx(context, 6),
                dpToPx(context, 200),
            ),
        )
        v.setTextViewText(R.id.wg_tc_date, d.dateShort)
        themedColor(v, R.id.wg_tc_date, system, dark, inkLight, inkNight)
        // 日期 TextView 在布局里是 wrap_content：不设上界时 ellipsize 不生效，超宽会把
        // 待办徽章顶出卡外。按「可用宽 − 固定宽徽章（与 todayScalePlan 同源）」设
        // setMaxWidth，超宽时在日期内截断，徽章完整保留在卡内。
        val rowFixedW =
            if (todoVisible) TODAY_ROW_FIXED_W else TODAY_ROW_FIXED_NO_TODO_W
        val dateMaxPx = ((availW - rowFixedW) * density).toInt().coerceAtLeast(1)
        v.setInt(R.id.wg_tc_date, "setMaxWidth", dateMaxPx)

        // 「今天」徽章。宽度写死在布局里 —— RemoteViews 量不到文字宽度。
        // 高同样要与布局的 `wg_tc_today_wrap`（24dp）一致：`block` 的 radius 也按
        // **位图**高算，拉了 fitXY 会让两端的半圆变椭圆、上下描边偏重。
        // **实心主色 + 块上字**（贴齐 App 那枚药丸：App 里它就是实心主色 + 白字；
        // 桌面上原来是 14% 淡染，读起来是被冲淡的）。
        v.setImageViewBitmap(
            R.id.wg_tc_today_bg,
            WidgetChip.block(
                snap.accent,
                dpToPx(context, 52),
                dpToPx(context, 24),
                dpToPx(context, 12).toFloat(),
            ),
        )
        v.setTextViewText(R.id.wg_tc_today_text, snap.today)
        v.setTextColor(R.id.wg_tc_today_text, onSolidInk(context, snap.accent))

        // 「N 项待办」徽章（文字与可见性已在上方和 todayScalePlan 同源算好）。
        if (!todoVisible) {
            v.setViewVisibility(R.id.wg_tc_todo_wrap, android.view.View.GONE)
        } else {
            v.setViewVisibility(R.id.wg_tc_todo_wrap, android.view.View.VISIBLE)
            v.setImageViewBitmap(
                R.id.wg_tc_todo_bg,
                WidgetChip.tintedChip(snap.accent, dpToPx(context, 84), dpToPx(context, 24)),
            )
            v.setTextViewText(R.id.wg_tc_todo_text, todoText)
            // 批次 5（P1-3）：tinted 徽章上的主色字改按对比度选深/浅 ink（复刻 App inkFor）。
            v.setTextColor(R.id.wg_tc_todo_text, tintInkFor(snap.accent, cardSurface))
        }

        // ── 2. 农历：跨天就隐藏（它是生成那天的） ──
        // 今日卡（批次 2 起 4×4）比原来的紧凑档高出约 95dp 以上，多出来的地方要放**真内容**：
        // 换用 `LunarInfo.fullDescription`（App 完整版信息卡用的就是它），
        // 因此布局里那行是 maxLines="2"。
        if (stale || todayPlan.mode == TODAY_MODE_MINIMAL) {
            v.setViewVisibility(R.id.wg_tc_lunar, android.view.View.GONE)
        } else {
            v.setViewVisibility(R.id.wg_tc_lunar, android.view.View.VISIBLE)
            v.setTextViewText(R.id.wg_tc_lunar, tc.lunarFull)
            themedColor(
                v, R.id.wg_tc_lunar, system, dark,
                if (tc.lunarIsHoliday) context.getColor(R.color.wg_holiday) else mutedLight,
                if (tc.lunarIsHoliday) context.getColor(R.color.wg_holiday) else mutedNight,
            )
        }

        // ── 3. 班次行 ──
        if (!d.hasShift && auto(system)) {
            // 圆点的颜色也随深浅色走。位图是烤死的、重新应用时翻不了；
            // 走资源 id 才能让宿主按当时的 uiMode 解析 `-night` 那一份。
            v.setImageViewResource(R.id.wg_tc_dot, R.drawable.widget_dot_empty)
        } else {
            v.setImageViewBitmap(
                R.id.wg_tc_dot,
                WidgetChip.circle(
                    if (d.hasShift) {
                        d.color
                    } else {
                        context.getColor(
                            if (dark) R.color.wg_empty_dark else R.color.wg_empty_light,
                        )
                    },
                    dpToPx(context, 12),
                ),
            )
        }
        // 主班次接入（批次 2）：只显示主班次名；新快照无班日 mainShiftName 是空串
        // （不是 null，也不是「休」），所以用 hasShift + isNotEmpty 判空态 —— 休班日
        // 的 mainShiftName 是「休班」非空，照常显示班次名；空白表/无班才回退 weekday。
        // 旧快照的 resolvedShiftName 已回退到旧 shiftName。
        val shiftTitle = if (d.hasShift && d.resolvedShiftName.isNotEmpty()) {
            d.resolvedShiftName
        } else {
            d.weekday
        }
        v.setTextViewText(R.id.wg_tc_shift, shiftTitle)
        themedColor(v, R.id.wg_tc_shift, system, dark, inkLight, inkNight)

        // ── 3b. 班次备注（「休息日 · 不响闹钟」/「闹钟 07:00」） ──
        // 位置与 App 的信息卡一致：**班次名之后、已调班徽章之前**。
        // ⚠️ 取值走 `d.resolvedShiftNote`（按日烘焙）而不是 `tc.*` —— 跨天之后 `tc` 整块
        // 过期，而这一行不该跟着消失（它描述的是**今天那个班次**，`d` 永远是对的）。
        // 批次 2：主班次之外还有附加轨（extraLaneCount > 0）时把 extraLabel（「另 N 班」/
        // 「+N shifts」）并进备注 —— 有备注用分隔符「 · 」接上，没备注（多轨且主班次
        // 休班时 mainShiftNote 为 null）就直接显示 extraLabel。
        val extraLabel = if (d.extraLaneCount > 0) d.extraLabel else null
        val baseNote = d.resolvedShiftNote
        val shiftNoteText = when {
            baseNote.isNullOrEmpty() -> extraLabel
            extraLabel.isNullOrEmpty() -> baseNote
            else -> baseNote + " · " + extraLabel
        }
        // 「已调班」徽章是否显示（比备注优先：徽章是固定 96dp 盒子，不能被备注挤出卡外）。
        val showAdjusted = !(stale || !tc.adjusted)
        // 横向预算（批次 3）：备注是班次行里唯一可截断的次要文字。给它的 maxWidth 扣掉
        // 圆点 12 + 班次名边距 6 + 班次名实宽 + 备注边距 8 +（徽章边距 6 + 盒宽 96）。
        // TextView.setMaxWidth 是普通公开方法，RemoteViews.setInt 反射可用（minSdk 26）；
        // 超出的部分按布局里的 ellipsize="end" 显示省略号，徽章保持完整、不裁字。
        val badgeReservePx = if (showAdjusted) dpToPx(context, 6) + dpToPx(context, 96) else 0
        val noteMaxPx = (availW * density).toInt() - dpToPx(context, 12) - dpToPx(context, 6) -
            textWidthPx(context, shiftTitle, 18f * s, true).toInt() - dpToPx(context, 8) -
            badgeReservePx - (2f * density).toInt()
        if (shiftNoteText.isNullOrEmpty() || noteMaxPx < dpToPx(context, 24)) {
            v.setViewVisibility(R.id.wg_tc_note, android.view.View.GONE)
        } else {
            v.setViewVisibility(R.id.wg_tc_note, android.view.View.VISIBLE)
            v.setTextViewText(R.id.wg_tc_note, shiftNoteText)
            v.setInt(R.id.wg_tc_note, "setMaxWidth", noteMaxPx)
            themedColor(v, R.id.wg_tc_note, system, dark, mutedLight, mutedNight)
        }

        // 「已调班」徽章：底色跟当天班次色走（与 App 信息卡的 `_adjustedBadge` 同源）。
        // 与色条/色点一致地**回落**：休班日 `d.color` 是 Dart 侧的 `shift?.color ?? 0`
        // = 0（全透明），直接用会得到一个占 96dp 却什么也看不见的徽章。
        if (!showAdjusted) {
            v.setViewVisibility(R.id.wg_tc_adj_wrap, android.view.View.GONE)
        } else {
            v.setViewVisibility(R.id.wg_tc_adj_wrap, android.view.View.VISIBLE)
            val adjColor = if (d.hasShift) d.color else snap.accent
            v.setImageViewBitmap(
                R.id.wg_tc_adj_bg,
                WidgetChip.tintedChip(
                    adjColor,
                    dpToPx(context, 96),
                    dpToPx(context, 24),
                ),
            )
            v.setTextViewText(R.id.wg_tc_adj_text, snap.adjustedBadge)
            // 批次 5（P1-3）：班次色 tinted 徽章上的字色按对比度选 ink（原直接写班次色）。
            v.setTextColor(R.id.wg_tc_adj_text, tintInkFor(adjColor, cardSurface))
        }

        // ── 4. 时间 ──
        // 批次 2：用主班次时间（resolvedTimeRange 旧快照回退 timeRange），
        // 附加轨的时间不再拼成「08:30–20:30 / 12:00–20:00」把这一行撑爆。
        if (d.resolvedTimeRange == null) {
            v.setViewVisibility(R.id.wg_tc_time, android.view.View.GONE)
        } else {
            v.setViewVisibility(R.id.wg_tc_time, android.view.View.VISIBLE)
            v.setTextViewText(R.id.wg_tc_time, d.resolvedTimeRange)
            themedColor(v, R.id.wg_tc_time, system, dark, mutedLight, mutedNight)
        }

        // ── 4b. 用户当天备注（v0.15.13） ──
        // 调班备注 / 请假加班备注，与 App 信息卡同源同格式（多行用 `\n` 隔开）。
        // ⚠️ 取值走 `d.note`（按日烘焙）而不是 `tc.*` —— 跨天对表右移后它跟着那一天走。
        // 没有备注（null / 空串）时 GONE，不占位；旧快照没这个键解析出来也是 null。
        // ⚠️ 桌面上已有的旧卡片：宿主不会重新 inflate 外层布局（见 docs/decisions/
        // widget.md「RemoteViews 外层布局只 inflate 一次」），旧视图树里没有
        // `wg_tc_user_note` 这个 id —— `RemoteViews` 的各条动作在宿主侧对
        // `findViewById` 为 null 的视图都是空操作（不抛），这里不额外做存在性判断
        // （渲染端拿不到宿主视图树；`RemoteViews` 也没有查询控件的能力）。
        if (d.note.isNullOrEmpty() || todayPlan.mode != TODAY_MODE_NORMAL) {
            v.setViewVisibility(R.id.wg_tc_user_note, android.view.View.GONE)
        } else {
            v.setViewVisibility(R.id.wg_tc_user_note, android.view.View.VISIBLE)
            v.setTextViewText(R.id.wg_tc_user_note, d.note)
            // 批次 5（P1-3）：主色字直接压在卡片底上（无淡染底，tintAlpha = 0）。
            v.setTextColor(R.id.wg_tc_user_note, tintInkFor(snap.accent, cardSurface, 0))
        }

        // ── 5. 其他班组：跨天就整行隐藏（那是生成那天的） ──
        val crews = if (stale) emptyList() else tc.crews.take(4)
        val crewSlots = intArrayOf(
            R.id.wg_tc_crew_slot1, R.id.wg_tc_crew_slot2,
            R.id.wg_tc_crew_slot3, R.id.wg_tc_crew_slot4,
        )
        if (crews.isEmpty() || todayPlan.mode != TODAY_MODE_NORMAL) {
            // 紧凑档（COMPACT / MINIMAL）整行隐藏 —— 最低优先级的次要内容，两个方向都设满；
            // 槽位容器仍要清空（宿主 reapply 的纪律，与 `weekStrip` 同）。
            v.setViewVisibility(R.id.wg_tc_crew_row, android.view.View.GONE)
            for (slot in crewSlots.indices) v.removeAllViews(crewSlots[slot])
        } else {
            v.setViewVisibility(R.id.wg_tc_crew_row, android.view.View.VISIBLE)
            // 行首那个「其他班组」标签。它是一行里的**零号槽位**，所以只设一次，
            // 不参与下面按槽位循环（循环只清 4 个 crew_slot）。
            v.setTextViewText(R.id.wg_tc_crew_label, snap.otherCrews)
            themedColor(v, R.id.wg_tc_crew_label, system, dark, mutedLight, mutedNight)
            // 横向预算：标签宽 + 每颗胶囊（8dp 间距 + 粗体量宽）。放不下的胶囊宁可后面几颗
            // 隐藏（GONE），也不让 LinearLayout 把它们挤成省略号/不可见（批次 3 不裁字）。
            var usedPx = textWidthPx(context, snap.otherCrews, 12f * s, false)
            val availPx = availW * density
            for (slot in crewSlots.indices) {
                // 先清空再填，理由与 `weekStrip` 那处逐字相同。
                v.removeAllViews(crewSlots[slot])
                if (slot >= crews.size) {
                    v.setViewVisibility(crewSlots[slot], android.view.View.GONE)
                    continue
                }
                val crew = crews[slot]
                val crewText = "${crew.name} ${crew.abbr}"
                val chipW = crewChipWidthPx(context, crewText, 12f * s)
                val needPx = 8f * density + chipW
                if (usedPx + needPx > availPx) {
                    v.setViewVisibility(crewSlots[slot], android.view.View.GONE)
                    continue
                }
                usedPx += needPx
                v.setViewVisibility(crewSlots[slot], android.view.View.VISIBLE)
                val chip = RemoteViews(context.packageName, R.layout.widget_crew_chip)
                // 胶囊底：App `_otherCrewChips` 的同款（14% 淡染 + 45% 描边），
                // 宽度按「组名 + 简称」粗体现量 —— 见 `crewChipWidthPx` 的 KDoc。
                // 高 22dp 与 `wg_tc_crew_row` 同高（`tintedChip` 的圆角取高的一半）。
                chip.setImageViewBitmap(
                    R.id.wg_cc_bg,
                    WidgetChip.tintedChip(
                        crew.color,
                        chipW,
                        dpToPx(context, 22),
                    ),
                )
                chip.setImageViewBitmap(
                    R.id.wg_cc_dot,
                    WidgetChip.circle(crew.color, dpToPx(context, 8)),
                )
                chip.setTextViewText(R.id.wg_cc_text, crewText)
                applyScale(chip, R.id.wg_cc_text, 12f, s)
                // 文字色固定走 muted（批次 5 明确边界：只改今日卡三处 accent/班次色字，
                // 其他班组胶囊保持 muted —— 14% 淡染 + 近不透明卡片底对比度足够；
                // 早先「复刻 inkFor 不值当」的说法已由今日卡的 `tintInkFor` 取代，
                // 这里仍保留 muted 是产品口径而非技术限制）。
                themedColor(chip, R.id.wg_cc_text, system, dark, mutedLight, mutedNight)
                v.addView(crewSlots[slot], chip)
            }
        }

        // ── 6. 本月统计 ──
        // 「本月 大休13 · 白7 · 上夜6 · 下夜5」（App 的信息卡 v0.9.7 就有）。
        //
        // 取值链路：当天那条 `days[todayIndex]` 的 `day`（epochDay）→ 年月 → 在
        // `months[]` 里查那个月的 `tally`。**这样跨天与翻月都自动是对的** ——
        // `d` 永远指向"今天"，而 `months[]` 是按月存的（不是逐日烘）。
        // 查不到（窗口外、或没有排班）就 GONE：不画一句空话，也不留一行空白。
        val tally = run {
            val todayDate = LocalDate.ofEpochDay(d.day)
            snap.months
                .firstOrNull { it.y == todayDate.year && it.m == todayDate.monthValue }
                ?.tally
        }
        if (tally.isNullOrEmpty()) {
            v.setViewVisibility(R.id.wg_tc_tally, android.view.View.GONE)
        } else {
            v.setViewVisibility(R.id.wg_tc_tally, android.view.View.VISIBLE)
            v.setTextViewText(R.id.wg_tc_tally, tally)
            themedColor(v, R.id.wg_tc_tally, system, dark, mutedLight, mutedNight)
        }

        // ── 7. 工作 / 工时 / 发薪 / 预计工资（2026-12-23 批次 2：原 4×2 卡并入今日卡）──
        // 数据源与旧 4×2 workCard 完全同源：状态与倒计时走 days[] 的按日字段
        // （昨天 workEndMs 跨零点夜班优先，其次今天 workStartMs/workEndMs），
        // 本月工时 = days[].workMinutes 当月截至今天求和，发薪 = todayRow.paydayInDays，
        // 预计工资 = 顶层 workCard.salaryText 且 salaryMonth == 当前 yyyyMM。
        // 全部按日/按月烘焙，**不挂在 todayCard 的 stale 门控下**（时间/备注同一条路）。
        // 旧快照没有 workCard → 整块 GONE（旧宿主找不到新 id 是空操作）。
        val work = snap.workCard
        if (work == null) {
            v.setViewVisibility(R.id.wg_tc_work_block, android.view.View.GONE)
        } else {
            v.setViewVisibility(R.id.wg_tc_work_block, android.view.View.VISIBLE)
            val nowDate = WidgetClock.today()
            val nowMs = WidgetClock.millis()
            val todayRow = snap.days.getOrNull(todayIndex)

            val status = workStatusOf(snap, todayIndex, nowMs)
            v.setTextViewText(R.id.wg_tc_work_status, status.text)
            themedColor(
                v, R.id.wg_tc_work_status, system, dark,
                if (status.counting) mutedLight else inkLight,
                if (status.counting) mutedNight else inkNight,
            )
            if (status.counting) {
                v.setViewVisibility(R.id.wg_tc_work_chrono, android.view.View.VISIBLE)
                v.setChronometerCountDown(R.id.wg_tc_work_chrono, true)
                // Chronometer 的时基是 elapsedRealtime：把「目标 epoch 毫秒 − 现在 epoch
                // 毫秒」的差值加到当前 elapsedRealtime 上，宿主从那一刻倒计时。
                v.setChronometer(
                    R.id.wg_tc_work_chrono,
                    SystemClock.elapsedRealtime() + (status.targetMs - nowMs),
                    "%s",
                    true,
                )
                themedColor(v, R.id.wg_tc_work_chrono, system, dark, inkLight, inkNight)
            } else {
                v.setChronometer(R.id.wg_tc_work_chrono, 0L, "%s", false)
                v.setChronometerCountDown(R.id.wg_tc_work_chrono, false)
                v.setViewVisibility(R.id.wg_tc_work_chrono, android.view.View.GONE)
            }

            val hoursText = formatWorkHours(work, monthWorkMinutesOf(snap, nowDate))
            v.setTextViewText(R.id.wg_tc_work_hours_label, work.hoursLabel)
            themedColor(v, R.id.wg_tc_work_hours_label, system, dark, mutedLight, mutedNight)
            v.setTextViewText(R.id.wg_tc_work_hours, hoursText)
            themedColor(v, R.id.wg_tc_work_hours, system, dark, inkLight, inkNight)

            val paydayText = paydayTextOf(work, todayRow)
            val salaryText = work.salaryText
            val salaryFresh = !salaryText.isNullOrEmpty() &&
                work.salaryMonth == nowDate.year * 100 + nowDate.monthValue
            // 同一行里「预计工资」优先级高于发薪日文案：两者并排时若超出可用宽，隐藏
            // 发薪日、保住工资金额完整（单行 ellipsize 会先裁掉右端金额）。用粗体同源量宽。
            val dropPayday = salaryFresh && paydayText != null &&
                textWidthPx(context, paydayText, 12f * s, false) +
                dpToPx(context, 12) +
                textWidthPx(context, salaryText ?: "", 13f * s, false) > availW * density
            if (paydayText == null && !salaryFresh) {
                v.setViewVisibility(R.id.wg_tc_work_pay_row, android.view.View.GONE)
                v.setViewVisibility(R.id.wg_tc_work_payday, android.view.View.GONE)
                v.setViewVisibility(R.id.wg_tc_work_salary, android.view.View.GONE)
            } else {
                v.setViewVisibility(R.id.wg_tc_work_pay_row, android.view.View.VISIBLE)
                if (paydayText == null || dropPayday) {
                    v.setViewVisibility(R.id.wg_tc_work_payday, android.view.View.GONE)
                } else {
                    v.setViewVisibility(R.id.wg_tc_work_payday, android.view.View.VISIBLE)
                    v.setTextViewText(R.id.wg_tc_work_payday, paydayText)
                    themedColor(v, R.id.wg_tc_work_payday, system, dark, mutedLight, mutedNight)
                }
                if (!salaryFresh) {
                    v.setViewVisibility(R.id.wg_tc_work_salary, android.view.View.GONE)
                } else {
                    v.setViewVisibility(R.id.wg_tc_work_salary, android.view.View.VISIBLE)
                    v.setTextViewText(R.id.wg_tc_work_salary, salaryText ?: "")
                    themedColor(v, R.id.wg_tc_work_salary, system, dark, inkLight, inkNight)
                }
            }
        }

        // ── 字号：一律按卡内可用高缩放（`s` 在函数开头算好了） ──
        // 数值与 `widget_today_card.xml` 里的 dp 初值一一对应。
        // **徽章那三个不在里面**（见开头那段说明）。
        // 「其他班组」那两处（这里与 `widget_crew_chip.xml`）的 12 = App 的
        // `AppTokens.microText` / `microLabel` —— 原来是 11，比 App 与这张卡自己的
        // 「本月统计」都小一档（2026-10-16 用户真机反馈），由
        // `widget_today_card_guard_test.dart` 对着 Dart 令牌盯住两边不跑偏。
        // 统一字阶（批次 3，见 docs/decisions/widget.md 字阶表）：日期 22 粗 / 农历 14 /
        // 班次 18 粗 / 备注·时间·用户备注 13 / 徽章 11 / 班组·统计·标签 12 /
        // 工作块：状态 13、倒计时 18 粗、工时值 16 粗、工时标签 12、发薪 12、工资 13。
        // 所有文字（含三个徽章与班组胶囊嵌套文字）共用同一个 s。
        applyScale(v, R.id.wg_tc_date, 22f, s)
        applyScale(v, R.id.wg_tc_today_text, 11f, s)
        applyScale(v, R.id.wg_tc_todo_text, 11f, s)
        applyScale(v, R.id.wg_tc_adj_text, 11f, s)
        applyScale(v, R.id.wg_tc_lunar, TODAY_LUNAR_TEXT_DP, s)
        applyScale(v, R.id.wg_tc_shift, 18f, s)
        applyScale(v, R.id.wg_tc_note, 13f, s)
        applyScale(v, R.id.wg_tc_time, 13f, s)
        applyScale(v, R.id.wg_tc_user_note, TODAY_USER_NOTE_TEXT_DP, s)
        applyScale(v, R.id.wg_tc_crew_label, 12f, s)
        applyScale(v, R.id.wg_tc_tally, 12f, s)
        applyScale(v, R.id.wg_tc_work_status, 13f, s)
        applyScale(v, R.id.wg_tc_work_chrono, 18f, s)
        applyScale(v, R.id.wg_tc_work_hours_label, 12f, s)
        applyScale(v, R.id.wg_tc_work_hours, 16f, s)
        applyScale(v, R.id.wg_tc_work_payday, 12f, s)
        applyScale(v, R.id.wg_tc_work_salary, 13f, s)

        return v
    }

    /** 工作状态三件套：是否在计时、目标 epoch 毫秒、状态文案。 */
    private class WorkStatus(val counting: Boolean, val targetMs: Long, val text: String)

    /**
     * 今日工作状态（旧 4×2 workCard 与今日卡工作块共用）。
     *
     * 昨天那行的 `workEndMs` 还没到 → 现在仍在昨天开始的夜班里（跨零点窗口），
     * 倒计时到昨天那班的结束；否则看今天那行：`now < workStartMs` → 距上班；
     * `now < workEndMs` → 距下班；之后 → 已下班；没有工作班次 → 休息 / 无排班
     * （`hasShift` 区分「休班」与「空白表 / 无排班」）。
     */
    private fun workStatusOf(
        snap: WidgetStore.Snapshot,
        todayIndex: Int,
        nowMs: Long,
    ): WorkStatus {
        val labels = snap.workCard
        val today = WidgetClock.today()
        val todayEpoch = today.toEpochDay()
        val todayRow = snap.days.getOrNull(todayIndex)
        val yesterdayEnd = snap.days.firstOrNull { it.day == todayEpoch - 1 }?.workEndMs
        if (yesterdayEnd != null && yesterdayEnd > nowMs) {
            return WorkStatus(true, yesterdayEnd, labels?.toEnd ?: "")
        }
        if (todayRow != null) {
            val start = todayRow.workStartMs
            val end = todayRow.workEndMs
            if (start != null && end != null) {
                return when {
                    nowMs < start -> WorkStatus(true, start, labels?.toStart ?: "")
                    nowMs < end -> WorkStatus(true, end, labels?.toEnd ?: "")
                    else -> WorkStatus(false, 0L, labels?.done ?: "")
                }
            }
            val restOrNone =
                if (todayRow.hasShift) (labels?.rest ?: "") else (labels?.noShift ?: "")
            return WorkStatus(false, 0L, restOrNone)
        }
        return WorkStatus(false, 0L, labels?.noShift ?: "")
    }

    /** 本月累计工时：当前月、截至今天（`day <= 今天`）的 `days[].workMinutes` 之和。 */
    private fun monthWorkMinutesOf(snap: WidgetStore.Snapshot, today: LocalDate): Int {
        var total = 0
        val todayEpoch = today.toEpochDay()
        val ty = today.year
        val tm = today.monthValue
        for (d in snap.days) {
            if (d.day > todayEpoch) continue
            val ld = LocalDate.ofEpochDay(d.day)
            if (ld.year == ty && ld.monthValue == tm) total += d.workMinutes
        }
        return total
    }

    /** 把分钟数拼成「168小时30分 / 168h 30m」（单位与分隔符来自快照 `workCard.labels`）。 */
    private fun formatWorkHours(labels: WidgetStore.WorkCard?, minutes: Int): String {
        if (labels == null) return ""
        val hours = minutes / 60
        val mins = minutes % 60
        return when {
            hours == 0 && mins == 0 -> "0${labels.hourUnit}"
            hours == 0 -> "$mins${labels.minUnit}"
            mins == 0 -> "$hours${labels.hourUnit}"
            else -> "$hours${labels.hourUnit}${labels.unitSep}$mins${labels.minUnit}"
        }
    }

    /** 发薪日倒计时文案（按日烘焙的 `paydayInDays`；null = 未设置 / 工资未开启）。 */
    private fun paydayTextOf(labels: WidgetStore.WorkCard?, todayRow: WidgetStore.Day?): String? {
        val days = todayRow?.paydayInDays ?: return null
        return when {
            days == 0 -> labels?.paydayToday
            labels != null -> String.format(labels.paydayFormat, days)
            else -> null
        }
    }

    /**
     * 4×4 今日卡：外壳（画卡底）+ 嵌套 [renderTodayCard]。
     *
     * 与旧版最大的差别是**不再套在网格下面** —— 它是独立的一张卡，
     * 尺寸固定，所以内容按 4×4 排版（大一号的字、`lunarFull` 两行；批次 2 从 4×3
     * 升上来并并入工作/工资块，原因见 `widget_today_info.xml` 头注）。
     */
    private fun todayStandalone(
        context: Context,
        snap: WidgetStore.Snapshot,
        todayIndex: Int,
        widgetId: Int,
    ): RemoteViews {
        val v = RemoteViews(context.packageName, R.layout.widget_today_standalone)
        val dark = isDark(context, snap.themeMode)
        val system = snap.themeMode == "system"
        v.setInt(
            R.id.wg_ts_root,
            "setBackgroundResource",
            cardBackground(system, dark),
        )
        // 整卡点击设**外壳根**上：外壳铺满整个小组件，而内层卡片是 wrap_content 高、
        // 被 `gravity="center_vertical"` 居中 —— 卡底画到了上下那两截留白上，只在卡片上设
        // 点击就有一圈「看得见但不响应」的死区（4×4 下余量更明显）。这条与
        // `weekStrip` / `monthCard` / `empty` / `placeholder` 一致，见那几处的 KDoc。
        v.setOnClickPendingIntent(R.id.wg_ts_root, launchIntent(context, rootRequestCode(widgetId)))
        // 批次 5 无障碍：根节点语义 = 「今日卡：日期 班次，点按打开…」（模板来自快照
        // a11y；旧快照退回「日期 班次」最简拼串）。
        val d0 = snap.days[todayIndex]
        val shift0 = if (d0.hasShift && d0.resolvedShiftName.isNotEmpty()) {
            d0.resolvedShiftName
        } else {
            d0.weekday
        }
        v.setContentDescription(
            R.id.wg_ts_root,
            a11yFill(
                snap.a11y.todayCard,
                "${d0.dateShort} $shift0",
                mapOf("date" to d0.dateShort, "shift" to shift0),
            ),
        )
        // 先清空再填 —— 这一处塞进去的是**整棵今日卡子树**，叠起来比一格重影严重得多：
        // 槽位是个竖向 LinearLayout，多余的副本会往下排、把卡片撑出外壳后被裁掉。
        // 完整的机制说明见 `weekStrip` 那处。
        v.removeAllViews(R.id.wg_ts_slot)
        v.addView(R.id.wg_ts_slot, renderTodayCard(context, snap, todayIndex, widgetId))
        return v
    }

    /**
     * 空表态：没有排班（`snap.hasSchedule == false`）。
     *
     * 三张卡共用一张布局（`widget_empty`）—— 空表本来也没什么可说的，三档各写一张
     * 只会长成三个样。它原先挂在紧凑列表的壳上，那张壳随旧版式一起删了。
     *
     * 文案来自快照的 `emptyHint`（Dart 侧 `L10n.widgetEmptyHint` 产出）——
     * Kotlin 侧仍然一个字面量都没有。
     */
    private fun empty(context: Context, snap: WidgetStore.Snapshot, widgetId: Int): RemoteViews {
        val v = RemoteViews(context.packageName, R.layout.widget_empty)
        val dark = isDark(context, snap.themeMode)
        val system = snap.themeMode == "system"
        v.setInt(
            R.id.wg_e_root,
            "setBackgroundResource",
            cardBackground(system, dark),
        )
        v.setOnClickPendingIntent(R.id.wg_e_root, launchIntent(context, rootRequestCode(widgetId)))
        // 批次 5 空态两级层级：小图标 + 标题（emptyTitle，可选）+ 说明（emptyHint）。
        // 旧快照没有 emptyTitle → 隐藏标题，只显示提示（与原版一致）。
        v.setImageViewResource(R.id.wg_e_icon, R.mipmap.ic_launcher)
        val emptyTitle = snap.emptyTitle
        if (emptyTitle.isEmpty()) {
            v.setViewVisibility(R.id.wg_e_title, android.view.View.GONE)
        } else {
            v.setViewVisibility(R.id.wg_e_title, android.view.View.VISIBLE)
            v.setTextViewText(R.id.wg_e_title, emptyTitle)
            themedColor(
                v, R.id.wg_e_title, system, dark,
                context.getColor(R.color.wg_ink_light),
                context.getColor(R.color.wg_ink_dark),
            )
        }
        v.setTextViewText(R.id.wg_e_hint, snap.emptyHint)
        themedColor(
            v, R.id.wg_e_hint, system, dark,
            context.getColor(R.color.wg_muted_light),
            context.getColor(R.color.wg_muted_dark),
        )
        val emptyDesc = if (emptyTitle.isEmpty()) snap.emptyHint else "$emptyTitle ${snap.emptyHint}"
        if (emptyDesc.isNotBlank()) v.setContentDescription(R.id.wg_e_root, emptyDesc)
        return v
    }

    private fun placeholder(
        context: Context,
        dark: Boolean,
        widgetId: Int,
        system: Boolean = true,
        variant: WidgetVariant? = null,
    ): RemoteViews {
        val v = RemoteViews(context.packageName, R.layout.widget_placeholder)
        v.setInt(
            R.id.wg_ph_root,
            "setBackgroundResource",
            cardBackground(system, dark),
        )
        // 占位态也要能点开 App —— 它多半是「还没有快照」，点进去最该做的是打开
        // App 让它推一份下来。
        v.setOnClickPendingIntent(R.id.wg_ph_root, launchIntent(context, rootRequestCode(widgetId)))
        v.setImageViewResource(R.id.wg_ph_icon, R.mipmap.ic_launcher)
        // 批次 5：4×1 周条高度紧，按 variant 隐藏应用名一行，只留图标 + 提示；
        // 4×4 今日 / 4×5 整月保留图标 + 应用名 + 提示三行。
        val compact = variant == WidgetVariant.WEEK_STRIP
        if (compact) {
            v.setViewVisibility(R.id.wg_ph_label, android.view.View.GONE)
        } else {
            v.setViewVisibility(R.id.wg_ph_label, android.view.View.VISIBLE)
            v.setTextViewText(
                R.id.wg_ph_label,
                context.applicationInfo.loadLabel(context.packageManager).toString(),
            )
        }
        themedColor(
            v, R.id.wg_ph_label, system, dark,
            context.getColor(R.color.wg_muted_light),
            context.getColor(R.color.wg_muted_dark),
        )
        // 提示那一句用 ink 而不是 muted：它是这块卡**唯一**告诉用户「该做什么」的字，
        // 而应用名只是标识。两者都 11dp，靠颜色分层，不靠字号（4×1 只有 78dp 高）。
        // 文字本身来自 `@string/widget_placeholder_hint`（layout 里设的），
        // 这里只负责按深浅档给色 —— 与上面 label 同一条理由（RemoteViews 读不到
        // 夜间资源切换，颜色必须由渲染侧显式设）。
        themedColor(
            v, R.id.wg_ph_hint, system, dark,
            context.getColor(R.color.wg_ink_light),
            context.getColor(R.color.wg_ink_dark),
        )
        // 批次 5 无障碍：占位态根节点语义 = 提示文案（资源按系统语言解析）。
        v.setContentDescription(
            R.id.wg_ph_root,
            context.getString(R.string.widget_placeholder_hint),
        )
        return v
    }
}
