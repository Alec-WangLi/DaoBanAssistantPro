package com.daoban.shiftassistantpro

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDate

/**
 * 桌面小组件快照的落盘与读取 —— [AlarmStore] 的同族。
 *
 * 存的是 Dart 侧算好的**一整份 JSON 串**（见 `lib/features/widget/widget_snapshot.dart`），
 * 原生只负责原样落盘、按需解析。为什么不让原生直接读 Drift 的 SQLite：那要耦合
 * 一份由 `build_runner` 生成的表结构，且要在 Kotlin 里重写一遍轮转引擎 —— 两份引擎
 * 就是两个 bug 源。
 *
 * 解析失败一律按「无快照」处理（渲染成占位态），不抛。一条坏数据不该让整张卡片消失。
 */
object WidgetStore {
    private const val PREFS = "shift_widget"
    private const val KEY = "snapshot"

    /** 一天。字段与 Dart 侧 `buildWidgetSnapshot` 的 `days[i]` 一一对应。 */
    data class Day(
        val day: Long,
        val weekday: String,
        val dateShort: String,
        val hasShift: Boolean,
        val isRest: Boolean,
        val shiftName: String,
        val shiftAbbr: String,
        val color: Int,
        /** 已是完整显示串（含「次日」/「(next day)」等语序）；无时间时为 null。 */
        val timeRange: String?,
        /**
         * 月历格子的第三行（农历短标签，如「初八」）。
         *
         * 原生不查农历（那是 Dart 侧的事），所以它**按日期烘焙** —— 与
         * [dateShort] / [weekday] 同类，跨天对表右移时跟着那一天走，不会腐坏。
         */
        val lunarShort: String,
        /** 这一天的农历是否落在法定节假日（Dart 侧 `LunarInfo.isLegalHoliday`）。 */
        val lunarIsHoliday: Boolean,
        /**
         * 今日卡班次那一行后面的备注（「休息日 · 不响闹钟」/「闹钟 07:00」/
         * 「闹钟 07:00 等 2 个」）。没有排班的那天为 null。
         *
         * **按日烘焙**（与 [lunarShort] 同类）：挂 `todayCard` 的话，跨天刷新时
         * 原生只重渲染旧快照、不跑 Dart，它每天过零点就消失了。
         */
        val shiftNote: String?,
        /**
         * 用户自己写的当天备注（调班备注 / 请假加班备注，与日历底栏信息卡同源同格式，
         * 多行用 `\n` 分隔；没有备注时 null）。**按日烘焙**（与 [shiftNote] 同类）：
         * 跨天刷新时跟着那一天走，不随 `todayCard` 过期。
         *
         * v0.15.13 新增。旧快照没有这个键 → 解析成 null，渲染端设 GONE。
         */
        val note: String?,
        /**
         * v0.15.14 工资工时卡：当天第一个工作班次的起止时刻（epoch 毫秒），按日
         * 烘焙。跨天右移后跟着那一天走；休息 / 无排班日为 null。夜班的结束落在次日。
         */
        val workStartMs: Long?,
        val workEndMs: Long?,
        /**
         * 当天工时分钟（`shiftStatsFor` 口径：正常工时扣请假 + 加班，整天请假不计；
         * 跨零点夜班整段算在上班开始那天）。原生把「本月、截至今天」的行求和显示。
         */
        val workMinutes: Int,
        /** 距下一次发薪还有几天（0 = 今天发薪）；未设置发薪日 / 工资未开启时为 null。 */
        val paydayInDays: Int?,
        /**
         * 桌面小组件整改批次 1 起的主班次可选字段（协议仍 v2，只增不改）。
         * 旧快照没有这些键 → 全部解析成 null，由下面 resolved* 回退到旧的 join 字段。
         */
        val mainShiftName: String?,
        val mainShiftAbbr: String?,
        val mainShiftNote: String?,
        val mainTimeRange: String?,
        val mainIsRest: Boolean?,
        /** 主班次之外还有几条生效轨（附加排班 / 手动临时班次）；缺键 / 旧快照 = 0。 */
        val extraLaneCount: Int,
        /** 多轨提示（zh「另 N 班」/ en「+N shift(s)」）；无附加轨 / 旧快照 = null。 */
        val extraLabel: String?,
    ) {
        /**
         * 这份快照是否带主班次字段（批次 1 起带 `mainShiftName` 键）。
         *
         * 必须有这个判据才能分开「新快照的故意 null」与「旧快照缺键」：
         * 新快照里 `mainShiftNote` 为 null 表示多轨且主班次是休班（不许回退到旧的
         * 多轨 join `shiftNote`），旧快照缺键才回退。
         */
        val hasMainFields: Boolean
            get() = mainShiftName != null

        /** 主班次名；旧快照回退旧 `shiftName`。无班日新快照是空串 `""`（不是 null）。 */
        val resolvedShiftName: String
            get() = mainShiftName ?: shiftName

        /** 主班次简称；旧快照回退旧 `shiftAbbr`。 */
        val resolvedShiftAbbr: String
            get() = mainShiftAbbr ?: shiftAbbr

        /**
         * 主班次备注；旧快照缺键才回退 `shiftNote`。新快照 null 就是没有备注
         * （无班日 / 多轨且主班次休班）。
         */
        val resolvedShiftNote: String?
            get() = if (hasMainFields) mainShiftNote else shiftNote

        /** 主班次时间串；旧快照缺键才回退 `timeRange`。 */
        val resolvedTimeRange: String?
            get() = if (hasMainFields) mainTimeRange else timeRange

        // 批次 3：原先这里有个 `resolvedIsRest`（mainIsRest ?: isRest），但渲染器没有任何
        // 调用方（「休班 vs 空白表」按 hasShift + resolvedShiftName 判），已按审查意见删除；
        // mainIsRest 字段本身仍解析保留（协议字段对齐，旧 isRest 继续保留）。
    }

    /** 窗口覆盖到的某个月的标题（「2026年9月」/「September 2026」）。 */
    data class MonthTitle(
        val y: Int,
        val m: Int,
        val title: String,
        /**
         * 那个月的班次统计串（「本月 大休13 · 白7 · 上夜6 · 下夜5」）。
         * 没有排班、或整月没有班次定义（空白表跟随法定节假日）时为 null。
         */
        val tally: String?,
    )

    /** 今日卡片里的一条「其他班组」。 */
    data class Crew(
        val name: String,
        val abbr: String,
        val color: Int,
    )

    /**
     * 今日卡片的详情。
     *
     * ⚠️ [day] 是**生成那天**的 epochDay。农历、待办数、其他班组都是那天的 ——
     * 跨天之后这份数据就过期了，渲染前必须拿它跟 `LocalDate.now().toEpochDay()`
     * 比一下：对不上就走降级态（农历与其他班组留空，只用 `days[todayIndex]` 里
     * 那份按日期烘焙的数据）。**绝不能把旧数据当成今天显示。**
     */
    data class TodayCard(
        val day: Long,
        val lunarShort: String,
        val lunarIsHoliday: Boolean,
        /**
         * 完整农历描述（「农历 丙午年 八月初八 · 生肖马 · 日干壬辰 · 国际民主日」）。
         *
         * 4×3 比原来的紧凑档高出约 95dp，多出来的地方放**真内容**而不是把行距摊开 ——
         * 这句就是那份内容（App 的完整版信息卡用的也是它）。
         */
        val lunarFull: String,
        val adjusted: Boolean,
        /**
         * 今日未完成待办数。**仅供线上协议 / 诊断，界面不用它** —— 徽章画的是
         * [todoBadge]（Dart 侧给的完整文字）。解析它是为了协议字段对齐与日志排查，
         * 不要以为它驱动着什么。
         */
        val todoCount: Int,
        /**
         * 「N 项待办」徽章上的**文字**，由 Dart 侧 `L10n.todoCount` 产出；没有待办时
         * 为 null（原生据此整块隐藏徽章）。原生不许有中文字面量，而这个串是双语的。
         */
        val todoBadge: String?,
        val crews: List<Crew>,
    )

    /**
     * 工资 / 工时卡（v0.15.14）的顶层数据与文案。
     *
     * 文案全部由 Dart 侧 `L10n` 产出（Kotlin 侧不许有用户可见字面量）；金额只在
     * 支持者功能生效、配置已填、且用户打开「在桌面显示预计工资」时才有值 ——
     * 未开启时 [salaryText] / [salaryMonth] 都是 null（快照里根本没有金额）。
     */
    data class WorkCard(
        /** 每月发薪日 1–31；未设置 / 工资未开启为 null。 */
        val payday: Int?,
        /** 「预计工资 ¥12,345」整行；默认隐藏金额时为 null。 */
        val salaryText: String?,
        /** [salaryText] 生成时的年月（yyyyMM）—— 跨月后旧估算不再当作本月显示。 */
        val salaryMonth: Int?,
        val toStart: String,
        val toEnd: String,
        val done: String,
        val rest: String,
        val noShift: String,
        val hoursLabel: String,
        val hourUnit: String,
        val minUnit: String,
        val unitSep: String,
        val paydayToday: String,
        val paydayFormat: String,
    )

    /**
     * 无障碍语义模板（批次 5，顶层 `a11y`，可选）。旧快照没有这个键时全部为空串，
     * 渲染侧退回「日期 + 班次」的最简拼串。Kotlin 里不写任何用户可见字面量。
     */
    data class A11y(
        val openApp: String = "",
        val weekRoot: String = "",
        val weekCol: String = "",
        val todayCard: String = "",
        val monthRoot: String = "",
        val monthCell: String = "",
        val monthPrev: String = "",
        val monthNext: String = "",
        val monthToday: String = "",
        val monthTitle: String = "",
    )

    /**
     * 一份完整的快照。
     *
     * [themeMode] 是 `"system" | "light" | "dark"` —— **模式，不是解析结果**。
     * `system` 由 [WidgetRenderer.isDark] 在渲染时读宿主配置现算，这样「跟随系统」
     * 永远是新鲜的。
     */
    data class Snapshot(
        val themeMode: String,
        /**
         * 主色 ARGB。三张卡里「今天」都用它：本周条的周几/日数字、月历的日数字、
         * 今日卡那个「今天」徽章 —— 见 `WidgetRenderer.weekStrip` / `monthCard` /
         * `renderTodayCard`。
         *
         * （原文指向的 `WidgetRenderer.large()` 是旧版式里的大卡函数，随五档一起删了。）
         */
        val accent: Int,
        val hasSchedule: Boolean,
        val emptyHint: String,
        /** 空态标题（批次 5 可选字段；旧快照缺省为空串 → 空态只显示提示）。 */
        val emptyTitle: String,
        /** 无障碍语义模板（批次 5 可选字段；缺省全空 → 渲染侧退回最简拼串）。 */
        val a11y: A11y,
        /**
         * 今日卡「其他班组」那四个字（顶层 `otherCrews`）。
         *
         * 它看着像个常量，但它是**文案** —— 原生不许有用户可见的中文字面量。
         */
        val otherCrews: String,
        /**
         * 「今天 / 明天 / 后天」三个相对文案（顶层 `labels`）。
         *
         * **本轮三张卡都不消费它们**：本周条用周几、今日卡用绝对日期、月历用日数字。
         * 保留是有意的 —— Dart 侧仍在发，将来要用不必改协议。别当成漏接的字段。
         */
        val today: String,
        val tomorrow: String,
        val dayAfter: String,
        /** 「已调班」徽章的文字（顶层 `labels.adjusted`）。原生不许有中文字面量。 */
        val adjustedBadge: String,
        val boundaries: List<Long>,
        val days: List<Day>,
        /** 七条周几文案（索引 0 = 周一）。月历表头行用 —— 原生不许有中文字面量。 */
        val weekdays: List<String>,
        /**
         * 窗口覆盖到的月份标题，升序。
         *
         * ⚠️ 月历渲染的是**今天所在的月**，而这份快照可能生成于上个月（跨天右移）。
         * 找不到对应月份时**隐藏标题行**，绝不借相邻月份的标题顶上 ——
         * 那是本仓「不让卡片理直气壮地写错」那条纪律的又一入口。
         */
        val months: List<MonthTitle>,
        val todayCard: TodayCard?,
        /** 工资 / 工时卡（v0.15.14）；旧快照没有这个键 → null。 */
        val workCard: WorkCard?,
    ) {
        /** 今天在 [days] 里的下标；快照过期（对不上）时返回 -1。 */
        fun indexOfToday(): Int {
            val t = WidgetClock.today().toEpochDay()
            return days.indexOfFirst { it.day == t }
        }
    }

    /**
     * 落盘一份快照。**返回真的写成了没有** —— 调用方（`MainActivity` 的
     * `widgetPushSnapshot`）要把它如实回给 Dart，否则「推失败」这个信号整条链上
     * 不存在，Dart 侧的重推逻辑就永远不触发。
     *
     * ⚠️ 用 `commit()` 而不是 `apply()`：`apply()` 是异步落盘，**拿不到成败**。
     * 这里多花的那几毫秒只在一次推送里发生（不是每帧），换「失败可观测」值得。
     */
    @Synchronized
    fun write(context: Context, json: String): Boolean {
        return try {
            prefs(context).edit().putString(KEY, json).commit()
        } catch (e: Exception) {
            AlarmLog.error(context, "WidgetStore.write 失败: ${e.message}")
            false
        }
    }

    /** 读并解析；没有 / 版本对不上 / 解析失败都返回 null（调用方走降级态）。 */
    @Synchronized
    fun snapshot(context: Context): Snapshot? {
        val raw = try {
            prefs(context).getString(KEY, null)
        } catch (e: Exception) {
            AlarmLog.error(context, "WidgetStore.read 失败: ${e.message}")
            null
        } ?: return null

        return try {
            parse(raw)
        } catch (e: Exception) {
            AlarmLog.error(context, "WidgetStore 解析失败，按无快照处理: ${e.message}")
            null
        }
    }

    // ── 每个实例「现在翻到哪个月」 ────────────────────────────────────────────
    //
    // 与快照同一个 SharedPreferences 文件、另一批键。

    /**
     * 锚点：那个月 **1 日**的 epochDay；没有这条 = 跟随今天。
     *
     * 为什么落盘而不是放内存：`RemoteViews` **没有进程内状态**（卡片是宿主进程里的
     * 一棵视图树，我们自己的进程可能根本没起来）。所以「翻到哪个月」必须和快照一样
     * 存下来 —— 这也正是「翻月不需要 App 活着」这条性质的全部依据。
     *
     * **存绝对值，不存「相对今天的偏移」**：偏移会让跨天把用户翻到的那个月一起挪走
     * （今天进 10 月，他翻到的「9 月」就变成了「10 月」）。
     */
    @Synchronized
    fun monthAnchor(context: Context, widgetId: Int): Long? {
        val v = prefs(context).getLong(monthKey(widgetId), NO_ANCHOR)
        return if (v == NO_ANCHOR) null else v
    }

    /** 传 null = 清掉（回今天）。 */
    @Synchronized
    fun setMonthAnchor(context: Context, widgetId: Int, epochDayOfFirst: Long?) {
        val e = prefs(context).edit()
        if (epochDayOfFirst == null) {
            e.remove(monthKey(widgetId))
        } else {
            e.putLong(monthKey(widgetId), epochDayOfFirst)
        }
        e.apply()
    }

    /** 删卡时清掉。不清的话系统把 widgetId 复用给新卡时，新卡会继承上一张卡的月份。 */
    @Synchronized
    fun clearMonthAnchors(context: Context, widgetIds: IntArray) {
        if (widgetIds.isEmpty()) return
        val e = prefs(context).edit()
        for (id in widgetIds) e.remove(monthKey(id))
        e.apply()
    }

    // ── 每个实例最近一次读到的有效 options 尺寸（2026-12-31） ─────────────────
    //
    // vivo 反馈（2026-12-30）：开机后第一次渲染 `getAppWidgetOptions` 拿不到值，
    // 退回缺省 498dp 把月历算成 s=1.0（农历被裁）；点一下「今天」后 options 到位
    // 又变成 s≈0.55 —— 同一张卡两次渲染差 1.8 倍。缺省值只是「从没读到过」的
    // 兜底；只要读到过一次有效 options，就记下来，下次 options 缺失时沿用上次
    // 的真实尺寸（与上次画面一致），不再退回缺省。

    /** 最近一次有效 options 的 (宽, 高) dp；从没读到过返回 null。 */
    @Synchronized
    fun widgetSize(context: Context, widgetId: Int): Pair<Int, Int>? {
        val p = prefs(context)
        val w = p.getInt(sizeWKey(widgetId), 0)
        val h = p.getInt(sizeHKey(widgetId), 0)
        return if (w > 0 && h > 0) w to h else null
    }

    /** 记下有效 options；与已存相同则不写盘（每次渲染都会调用）。 */
    @Synchronized
    fun setWidgetSize(context: Context, widgetId: Int, w: Int, h: Int) {
        if (w <= 0 || h <= 0) return
        val p = prefs(context)
        if (p.getInt(sizeWKey(widgetId), 0) == w && p.getInt(sizeHKey(widgetId), 0) == h) return
        p.edit()
            .putInt(sizeWKey(widgetId), w)
            .putInt(sizeHKey(widgetId), h)
            .apply()
    }

    /** 删卡时清掉（widgetId 会被系统复用）。 */
    @Synchronized
    fun clearWidgetSizes(context: Context, widgetIds: IntArray) {
        if (widgetIds.isEmpty()) return
        val e = prefs(context).edit()
        for (id in widgetIds) {
            e.remove(sizeWKey(id))
            e.remove(sizeHKey(id))
        }
        e.apply()
    }

    private fun sizeWKey(widgetId: Int) = "size_w_$widgetId"
    private fun sizeHKey(widgetId: Int) = "size_h_$widgetId"

    /** 键名只在这里拼一次 —— 读、写、清三处各拼一遍，迟早会有一个地方拼歪。 */
    private fun monthKey(widgetId: Int) = "month_$widgetId"

    /** `getLong` 的缺省值：SharedPreferences 没有「返回 null 的 long」这种取法。 */
    private const val NO_ANCHOR = Long.MIN_VALUE

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** 抽成 internal 便于将来单测；现在只有 [snapshot] 一个调用方。 */
    internal fun parse(raw: String): Snapshot? {
        val o = JSONObject(raw)
        // 版本对不上就当作看不懂 —— 比按老结构硬解出半份错数据强。
        if (o.optInt("v", -1) != 2) return null

        val labels = o.optJSONObject("labels") ?: JSONObject()
        val arr = o.optJSONArray("days") ?: JSONArray()
        val days = (0 until arr.length()).mapNotNull { i ->
            val d = arr.optJSONObject(i) ?: return@mapNotNull null
            Day(
                day = d.optLong("day", -1L),
                weekday = d.optString("weekday", ""),
                dateShort = d.optString("dateShort", ""),
                hasShift = d.optBoolean("hasShift", false),
                isRest = d.optBoolean("isRest", true),
                shiftName = d.optString("shiftName", ""),
                shiftAbbr = d.optString("shiftAbbr", ""),
                color = d.optInt("color", 0),
                // ⚠️ 不能写 `d.optString("timeRange", "").ifEmpty { null }`：
                // `optString(name, fallback)` 只在**键不存在**时才给 fallback；
                // 键存在而值是 JSON `null` 时，它走 `JSON.toString(JSONObject.NULL)`
                // 返回**四字符串 `"null"`**，`.ifEmpty` 不会触发。而 Dart 侧每个
                // 休班日发的正是 JSON null —— 那样卡片上会印出字面的 `null`。
                // AOSP 是刻意与参考实现逐 bug 兼容的（issue 13830），别改成
                // 「更干净」的 fallback 写法。
                timeRange = if (d.isNull("timeRange")) null else d.optString("timeRange"),
                lunarShort = d.optString("lunarShort", ""),
                lunarIsHoliday = d.optBoolean("lunarIsHoliday", false),
                // 同 timeRange 那条：先 isNull 判。`optString(k, fallback)` 在
                // 「键存在而值是 JSON null」时返回的是**四字符串 "null"**，
                // 那样卡片上会印出字面的 null。
                shiftNote = if (d.isNull("shiftNote")) null else d.optString("shiftNote"),
                // 用户备注（v0.15.13）：Dart 侧没备注时发 JSON null，旧快照干脆没这个
                // 键。`isNull` 对「键不存在」也为 true，两种都解析成 null；不先判的话
                // `optString` 会把 JSON null 读成字面 `"null"` 印到卡片上。
                note = if (d.isNull("note")) null else d.optString("note"),
                // v0.15.14 工资工时卡：可空字段同样先 isNull 判（缺键 / JSON null
                // 都是 null），数值字段缺键按 0。
                workStartMs = if (d.isNull("workStartMs")) null else d.optLong("workStartMs"),
                workEndMs = if (d.isNull("workEndMs")) null else d.optLong("workEndMs"),
                workMinutes = d.optInt("workMinutes", 0),
                paydayInDays = if (d.isNull("paydayInDays")) null else d.optInt("paydayInDays"),
                // 批次 1 主班次字段：可空字段一律先 isNull 判（缺键 / JSON null 都是
                // null → 旧快照回退；新快照的无班日 mainShiftName 是空串 ""，不是 null）。
                mainShiftName = if (d.isNull("mainShiftName")) null else d.optString("mainShiftName"),
                mainShiftAbbr = if (d.isNull("mainShiftAbbr")) null else d.optString("mainShiftAbbr"),
                mainShiftNote = if (d.isNull("mainShiftNote")) null else d.optString("mainShiftNote"),
                mainTimeRange = if (d.isNull("mainTimeRange")) null else d.optString("mainTimeRange"),
                mainIsRest = if (d.isNull("mainIsRest")) null else d.optBoolean("mainIsRest"),
                extraLaneCount = d.optInt("extraLaneCount", 0),
                extraLabel = if (d.isNull("extraLabel")) null else d.optString("extraLabel"),
            )
        }
        if (days.isEmpty()) return null

        val bArr = o.optJSONArray("boundaries") ?: JSONArray()
        val boundaries = (0 until bArr.length()).map { bArr.optLong(it, 0L) }
            .filter { it > 0L }

        val wdArr = o.optJSONArray("weekdays") ?: JSONArray()
        // ⚠️ **不要 `.filter { it.isNotEmpty() }`**：这份表是**按位置**用的
        // （`weekdays[i]` = 第 i 列），滤掉一条会让后面七条整体左移一格，
        // 七列表头**静默错一整列**。空了就让它空着占位 —— 空字符串照样渲染成一格空白，
        // 位置是对的。
        val weekdays = (0 until wdArr.length()).map { wdArr.optString(it, "") }

        val mArr = o.optJSONArray("months") ?: JSONArray()
        val months = (0 until mArr.length()).mapNotNull { i ->
            val m = mArr.optJSONObject(i) ?: return@mapNotNull null
            MonthTitle(
                y = m.optInt("y", 0),
                m = m.optInt("m", 0),
                title = m.optString("title", ""),
                tally = if (m.isNull("tally")) null else m.optString("tally"),
            )
        }

        // ⚠️ `optString(name, fallback)` 只在**键不存在**时才给 fallback；键存在而值是
        // JSON `null` 时它返回**四字符串 `"null"`**（Android 的 org.json 刻意与参考实现
        // 逐 bug 兼容，见 AOSP issue 13830）。Dart 侧有可空字段时一律先 isNull 判。
        val tcObj = o.optJSONObject("todayCard")
        val todayCard = tcObj?.let { t ->
            val crewArr = t.optJSONArray("crews") ?: JSONArray()
            TodayCard(
                day = t.optLong("day", -1L),
                lunarShort = t.optString("lunarShort", ""),
                lunarIsHoliday = t.optBoolean("lunarIsHoliday", false),
                lunarFull = t.optString("lunarFull", ""),
                adjusted = t.optBoolean("adjusted", false),
                todoCount = t.optInt("todoCount", 0),
                // 同 timeRange 那条：Dart 侧没有待办时发的正是 JSON `null`，
                // 不先 isNull 判就会印出字面的 `null`。
                todoBadge = if (t.isNull("todoBadge")) null else t.optString("todoBadge"),
                crews = (0 until crewArr.length()).mapNotNull { k ->
                    val c = crewArr.optJSONObject(k) ?: return@mapNotNull null
                    Crew(
                        name = c.optString("name", ""),
                        abbr = c.optString("abbr", ""),
                        color = c.optInt("color", 0),
                    )
                },
            )
        }

        val wcObj = o.optJSONObject("workCard")
        val workCard = wcObj?.let { w ->
            val l = w.optJSONObject("labels") ?: JSONObject()
            WorkCard(
                payday = if (w.isNull("payday")) null else w.optInt("payday"),
                salaryText = if (w.isNull("salaryText")) null else w.optString("salaryText"),
                salaryMonth = if (w.isNull("salaryMonth")) null else w.optInt("salaryMonth"),
                toStart = l.optString("toStart", ""),
                toEnd = l.optString("toEnd", ""),
                done = l.optString("done", ""),
                rest = l.optString("rest", ""),
                noShift = l.optString("noShift", ""),
                hoursLabel = l.optString("hoursLabel", ""),
                hourUnit = l.optString("hourUnit", ""),
                minUnit = l.optString("minUnit", ""),
                unitSep = l.optString("unitSep", ""),
                paydayToday = l.optString("paydayToday", ""),
                paydayFormat = l.optString("paydayFormat", ""),
            )
        }

        val aObj = o.optJSONObject("a11y") ?: JSONObject()
        // optString 遇 JSON null 会返回字面 "null"（AOSP issue 13830），先 isNull 判。
        fun optA11y(k: String): String = if (aObj.isNull(k)) "" else aObj.optString(k, "")
        val a11y = A11y(
            openApp = optA11y("openApp"),
            weekRoot = optA11y("weekRoot"),
            weekCol = optA11y("weekCol"),
            todayCard = optA11y("todayCard"),
            monthRoot = optA11y("monthRoot"),
            monthCell = optA11y("monthCell"),
            monthPrev = optA11y("monthPrev"),
            monthNext = optA11y("monthNext"),
            monthToday = optA11y("monthToday"),
            monthTitle = optA11y("monthTitle"),
        )

        return Snapshot(
            themeMode = o.optString("themeMode", "system"),
            accent = o.optInt("accent", 0),
            hasSchedule = o.optBoolean("hasSchedule", false),
            emptyHint = o.optString("emptyHint", ""),
            emptyTitle = if (o.isNull("emptyTitle")) "" else o.optString("emptyTitle", ""),
            a11y = a11y,
            otherCrews = o.optString("otherCrews", ""),
            today = labels.optString("today", ""),
            tomorrow = labels.optString("tomorrow", ""),
            dayAfter = labels.optString("dayAfter", ""),
            adjustedBadge = labels.optString("adjusted", ""),
            boundaries = boundaries,
            days = days,
            weekdays = weekdays,
            months = months,
            todayCard = todayCard,
            workCard = workCard,
        )
    }
}
