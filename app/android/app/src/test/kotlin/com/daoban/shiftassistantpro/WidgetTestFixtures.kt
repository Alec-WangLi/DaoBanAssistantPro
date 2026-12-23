package com.daoban.shiftassistantpro

import android.content.Context
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale

/**
 * 测试用小组件快照构造器。字段与 Dart 侧 `buildWidgetSnapshot` 的协议 v2 一一对应；
 * 文案贴近真实 App（中/英由 [zh] 切换），默认「最坏组合」：
 * 2 行农历 + 备注 + 4 个班组 + 已调班 + 工作/工资块三行。
 *
 * 时间**必须确定性**：固定锚点 [ANCHOR_TODAY]（2026-12-23，周三；`WidgetRenderer`
 * 读的 `LocalDate.now()` / `System.currentTimeMillis()` 由测试 `@Before` 用
 * [WidgetJvmTestSupport.lockClock] 锁到同一时刻 —— 锚点日按网格 `idx=23` 恰好是
 * 白班；别再按 `LocalDate.now()` 现算，否则不同日期跑出来班次不同、基线漂移）。
 * 月历窗口覆盖「今天所在月的 42 格 + 前后各 10 天」。
 */
internal object WidgetTestFixtures {

    /** 固定锚点日（周三，12:00 本地时）：网格中今天恰好为白班。 */
    val ANCHOR_TODAY: LocalDate = LocalDate.of(2026, 12, 23)

    /** 锚点日正午本地毫秒（与 [WidgetJvmTestSupport.lockClock] 同源，避开时区跨日）。 */
    val ANCHOR_MILLIS: Long =
        ANCHOR_TODAY.atTime(12, 0).atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()

    private const val SHIFT_WHITE = 0xFF4C8DFF.toInt()
    private const val SHIFT_NIGHT = 0xFF7A5CFF.toInt()
    private const val SHIFT_OFF = 0xFF5A5F73.toInt()

    fun snapshot(
        context: Context,
        today: LocalDate = ANCHOR_TODAY,
        zh: Boolean = true,
        themeMode: String = "system",
        withTodo: Boolean = true,
        counting: Boolean = false,
        /** 强制今天为「上夜班」（长中英文时间串）的确定性用例；默认走网格班次。 */
        todayNight: Boolean = false,
    ): WidgetStore.Snapshot {
        val locale = if (zh) Locale.CHINA else Locale.US
        val firstOfMonth = today.withDayOfMonth(1)
        val gridStart = firstOfMonth.minusDays((firstOfMonth.dayOfWeek.value - 1).toLong())
        val end = maxOf(today.plusDays(10), gridStart.plusDays(41))
        val start = minOf(today.minusDays(10), gridStart)
        val nowMs = ANCHOR_MILLIS
        val weekdayNames = if (zh) listOf("周一", "周二", "周三", "周四", "周五", "周六", "周日")
        else listOf("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun")
        val dayFmt = DateTimeFormatter.ofPattern(if (zh) "M月d日" else "MMM d", locale)

        val days = ArrayList<WidgetStore.Day>()
        var d = start
        while (!d.isAfter(end)) {
            val idx = (d.toEpochDay() - start.toEpochDay()).toInt()
            val isToday = d == today
            val isRest = idx % 5 == 0 && !(isToday && todayNight)
            val isNight = (isToday && todayNight) || idx % 5 == 1
            val name = when {
                isRest -> if (zh) "休班" else "Off"
                isNight -> if (zh) "上夜班" else "Night"
                else -> if (zh) "白班" else "Day"
            }
            val abbr = when {
                isRest -> if (zh) "休" else "OFF"
                isNight -> if (zh) "上夜" else "NGT"
                else -> if (zh) "白" else "DAY"
            }
            val color = when {
                isRest -> SHIFT_OFF
                isNight -> SHIFT_NIGHT
                else -> SHIFT_WHITE
            }
            val timeRange = when {
                isRest -> null
                isNight -> if (zh) "20:30–次日08:30" else "8:30 PM–8:30 AM next day"
                else -> "08:30–20:30"
            }
            val shiftNote = when {
                isToday -> if (zh) "闹钟 07:00 等 2 个" else "Alarms 07:00 + 1"
                d == today.minusDays(1) -> if (zh) "休息日 · 不响闹钟" else "Day off · no alarm"
                else -> null
            }
            val userNote = if (isToday) {
                if (zh) "备注：替班到东门岗，晚 10 分钟交接" else "Note: Gate B handover, 10 min late"
            } else {
                null
            }
            val working = counting && isToday
            days.add(
                WidgetStore.Day(
                    day = d.toEpochDay(),
                    weekday = weekdayNames[d.dayOfWeek.value - 1],
                    dateShort = d.format(dayFmt),
                    hasShift = true,
                    isRest = isRest,
                    shiftName = name,
                    shiftAbbr = abbr,
                    color = color,
                    timeRange = timeRange,
                    lunarShort = "初八",
                    lunarIsHoliday = false,
                    shiftNote = shiftNote,
                    note = userNote,
                    workStartMs = if (working) nowMs - 3_600_000L else null,
                    workEndMs = if (working) nowMs + 3_600_000L else null,
                    workMinutes = if (isRest) 0 else 720,
                    paydayInDays = 3,
                    mainShiftName = name,
                    mainShiftAbbr = abbr,
                    mainShiftNote = shiftNote,
                    mainTimeRange = timeRange,
                    mainIsRest = isRest,
                    extraLaneCount = if (isToday) 1 else 0,
                    extraLabel = if (isToday) (if (zh) "另 1 班" else "+1 shift") else null,
                )
            )
            d = d.plusDays(1)
        }

        val todayEpoch = today.toEpochDay()
        val y = today.year
        val m = today.monthValue
        val monthTitle = if (zh) "${y}年${m}月" else today.format(DateTimeFormatter.ofPattern("MMM yyyy", Locale.US))
        val tally = if (zh) "本月 白12 · 上夜13 · 下夜13 · 休班13" else "This month DAY 12 · NGT 13 · OFF 13"
        val crews = if (zh) {
            listOf(
                WidgetStore.Crew("甲班", "甲", 0xFF00B3A6.toInt()),
                WidgetStore.Crew("乙班", "乙", 0xFFF08800.toInt()),
                WidgetStore.Crew("丙班", "丙", 0xFFE5484D.toInt()),
                WidgetStore.Crew("丁班", "丁", 0xFF7A5CFF.toInt()),
            )
        } else {
            listOf(
                WidgetStore.Crew("Crew A", "A", 0xFF00B3A6.toInt()),
                WidgetStore.Crew("Crew B", "B", 0xFFF08800.toInt()),
                WidgetStore.Crew("Crew C", "C", 0xFFE5484D.toInt()),
                WidgetStore.Crew("Crew D", "D", 0xFF7A5CFF.toInt()),
            )
        }
        val todayCard = WidgetStore.TodayCard(
            day = todayEpoch,
            lunarShort = "初八",
            lunarIsHoliday = false,
            lunarFull = "农历 丙午年 冬月初八 · 生肖马 · 日干壬辰",
            adjusted = true,
            todoCount = 2,
            todoBadge = if (withTodo) (if (zh) "2 项待办" else "2 todos") else null,
            crews = crews,
        )
        val workCard = WidgetStore.WorkCard(
            payday = 25,
            salaryText = if (zh) "预计工资 ¥12,345" else "Est. pay ¥12,345",
            salaryMonth = y * 100 + m,
            toStart = if (zh) "距上班" else "Until start",
            toEnd = if (zh) "距下班" else "Until off",
            done = if (zh) "已下班" else "Off work",
            rest = if (zh) "今日休息" else "Rest day",
            noShift = if (zh) "今日无排班" else "No shift today",
            hoursLabel = if (zh) "本月工时" else "Hours this month",
            hourUnit = if (zh) "小时" else "h",
            minUnit = if (zh) "分" else "m",
            unitSep = " ",
            paydayToday = if (zh) "今天发薪" else "Payday today",
            paydayFormat = if (zh) "距发薪 %d 天" else "%d day(s) to payday",
        )
        return WidgetStore.Snapshot(
            themeMode = themeMode,
            accent = 0xFF4F5BE8.toInt(),
            hasSchedule = true,
            emptyHint = if (zh) "去 App 里排一次班" else "Open the app to add a schedule",
            emptyTitle = if (zh) "还没有排班" else "No schedule yet",
            a11y = WidgetStore.A11y(
                openApp = if (zh) "打开倒班助手" else "Open Shift Assistant",
                weekRoot = if (zh) "本周排班" else "This week",
                weekCol = "{weekday} {date} {shift}",
                todayCard = if (zh) "今日卡：{date} {shift}" else "Today: {date} {shift}",
                monthRoot = if (zh) "整月排班" else "Month",
                monthCell = if (zh) "{weekday} {date} {shift}" else "{weekday} {date} {shift}",
                monthPrev = if (zh) "上个月" else "Previous month",
                monthNext = if (zh) "下个月" else "Next month",
                monthToday = if (zh) "回到今天" else "Back to today",
                monthTitle = "{title}",
            ),
            otherCrews = if (zh) "其他班组" else "Other crews",
            today = if (zh) "今天" else "Today",
            tomorrow = if (zh) "明天" else "Tomorrow",
            dayAfter = if (zh) "后天" else "Day after",
            adjustedBadge = if (zh) "已调班" else "Shift changed",
            boundaries = emptyList(),
            days = days,
            weekdays = if (zh) listOf("一", "二", "三", "四", "五", "六", "日")
            else listOf("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"),
            months = listOf(WidgetStore.MonthTitle(y, m, monthTitle, tally)),
            todayCard = todayCard,
            workCard = workCard,
        )
    }
}
