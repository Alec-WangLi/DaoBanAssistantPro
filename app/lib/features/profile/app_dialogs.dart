import 'package:flutter/material.dart';

import '../../core/app_icons.dart';
import '../../core/app_info.dart';
import '../../core/design_tokens.dart';
import '../../core/haptics.dart';
import '../../core/l10n.dart';
import '../../core/update_checker.dart';
import '../../core/widgets/glass_action_button.dart';
import '../../core/widgets/glass_dialog.dart';
import '../../core/widgets/glass_loading.dart';
import '../../core/widgets/glass_pill.dart';
import '../alarm/alarm_service.dart';
import 'help_entry.dart';

/// 统一风格的应用弹窗（版本更新），配色跟随主题主色。
void showAppInfoDialog(
  BuildContext context, {
  required String title,
  String? content,
  Widget? body,
}) {
  assert(content != null || body != null, '正文总得给一份');
  showGlassDialog<void>(
    context: context,
    builder: (dialogContext) => GlassDialog(
      title: title,
      showClose: true,
      // **不要再套一层 `ConstrainedBox(420) + SingleChildScrollView`**：那会造出
      // 第二个、更小的视口，正文仍然在它自己的底边被切断（而且切在按钮上方一点点，
      // 看着还是像有块板子）。`GlassDialog` 现在自己就是「整块面板高的滚动区 +
      // 浮在上面的动作行」，交给它就行。
      //
      // `body` 给需要自己管状态/排版的正文（更新日志的「展开更早的」）；
      // 其余调用点还是传字符串，样式在这里统一。
      content: body ??
          Text(
            content!,
            style: AppTokens.rowSecondary.copyWith(height: 1.55),
          ),
      actions: [
        GlassActionButton(
          variant: GlassActionVariant.primary,
          onPressed: () => Navigator.pop(dialogContext),
          label: L10n.ok,
        ),
      ],
    ),
  );
}

const String _changelogZh =
        'v0.15.23\n'
    '· 工资设置：日薪制现在可以单独设置加班基数（默认按日薪，与之前一致；也可选「自定义」按元/天填，工作日超时加班费与法定节假日补差改按这个基数算，基本日薪不变）\n'
    '· 工资设置：加班倍率（工作日 / 休息日 / 法定节假日）现在可以设为 0，设为 0 时该类加班不再计加班费\n'
    '· 日历「调整班次」：整天请假时格子、底栏信息卡、桌面小组件与闹钟页的班次胶囊会直接换成请假（显示假别），不再只挂原班次；半天 / 部分请假、年假落在休班日仍照旧保留原班次并加请假标记，有附加排班时只替换请假的那一层，当天的加班标记照常保留\n'
    '· 方案里没有休班班次时（例如上 12 休 12 的两班倒），「调整班次」里会多出一个「休息」选项，点它把当天改成休息，日历、统计、工资与闹钟都按休息日算\n'
    '· 没有新表、没有数据库迁移，覆盖安装即可，原有数据全部保留\n'
    '\n'
        'v0.15.22\n'
    '· 修复弹窗底部动作按钮（取消 / 删除等）的点击范围：点在按钮视觉边缘外 1dp 也能触发；按钮外观、48dp 可点范围与弹窗布局都不变\n'
    '· 没有新表、没有数据库迁移，覆盖安装即可，原有数据全部保留\n'
    '\n'
        'v0.15.21\n'
    '· 可点范围修复：日历顶栏的年月 /「今天」胶囊、请假弹层的类型与时长标签、统计页的翻月圆钮，以前上下多出来的点击区不生效，现在点在视觉边缘外一点也能触发\n'
    '· 补齐可点范围：日历顶栏的翻月与统计圆钮、待办行尾的删除钮、设置里的开关，视觉大小不变，可点范围扩大到 48dp 左右，读屏也会按更大的区域朗读\n'
    '· 帮助页的字体大小说明改为与新规则一致：四档字号在系统字号基础上再放大或缩小，最终不超过系统字号的 1.5 倍；上一版更新日志第三条里的「我的页主题」更正为「我的页主色调」\n'
    '· 没有新表、没有数据库迁移，覆盖安装即可，原有数据全部保留\n'
    '\n'
        'v0.15.20\n'
    '· 界面图标统一换代：全 App 的图标换成同一套圆角线框风格，观感与之前略有不同属于本次统一的一部分；之前没有说明的图标按钮补了长按提示（如排班编辑里的加减周期天数 / 班组、清除颜色 / 日期）\n'
    '· 颜色与状态统一：弹窗遮罩加深到 45% 黑；删除 / 清空类危险操作的红色加深，白字更清晰；删除类红色图标与红字统一色值；禁用态按钮更淡\n'
    '· 可点范围更大：顶部年月胶囊、「今天」、分段选择器（主题 / 语言 / 字号 / 工作休息等）、小标签、步骤圆钮与弹窗动作按钮的可点范围扩大到 48dp 左右，视觉尺寸不变；分段器三处偏矮的（排班编辑工作 / 休息、闹钟锚点、我的页主色调）统一到标准 44 高\n'
    '· 字号与系统字号联动：字号改为「系统字号 × App 字号档」，总倍率上限 1.5 倍（以前完全忽略系统字号）；图标随字号同比例放大；底栏在 1.5 倍下自动缩小防溢出；待办副标题最多显示 3 行，英文长副标题不再截断\n'
    '· 没有新表、没有数据库迁移，覆盖安装即可，原有数据全部保留\n'
    '\n'
        'v0.15.19\n'
    '· 年假改为按「天」计：选「年假」后不再调小时数，按您勾选的日期每天记 1 天（最少 1 天、不可拆）；跨天夜班请把班次开始日和次日一起勾上，下夜休班那天也能记年假并显示「年」标记；弹层有提示，信息卡显示「年假 N 天」，统计页、工资明细的请假扣款行与导出的 CSV 里年假也都按天显示\n'
    '· 工资里的年假扣款更准：按当天班次时长封顶（12 小时班休 1 天年假只扣 12 小时，不再按 24 小时扣）；同月既有年假又有事假等其他假时，明细行两段并列显示，不再漏掉其他假\n'
    '· AI 填写助手的提示词与解析同步支持工资通用模板的新设置（模板、用工性质、工资条勾项、自定义加减项、公积金基数、个税口径、年终奖计税），粘回回答即可应用；「综合工时（按计时算）」这类说法不再被误认成计时模板\n'
    '· 请假记录新增「天数」一列，覆盖安装会自动迁移，原有排班、请假与工资数据全部保留\n'
    '\n'
        'v0.15.18\n'
    '· 工资页明细与工时卡现在也按「我的工资条有这些项目」的勾选显示：设置页里没勾的项目在工资页不再列出，只影响显示，不删除已填金额，应发合计与预计到手仍按完整配置计算；年视图的同名合并与明细空态提示同步对齐\n'
    '· 年终奖录入弹层的提示改为按当前计税口径显示：已选「单独计税」时写明按单独计税估算（奖金 ÷ 12 定档，不并入综合所得累计），未开启个税估算时提示「只计入应发」，不再一律显示「未按单独计税」\n'
    '· 没有新表、没有数据库迁移，覆盖安装即可，原有数据全部保留\n'
    '\n'
        'v0.15.17\n'
    '· 工资设置新增「用模板快速设置（约 30 秒）」：选一种最像您工资条的模板（标准月薪 / 工厂计时 / 综合工时 / 绩效+津贴），最少只填 1 项核心金额（如基本工资或时薪）就能下一步，预览本月预计应发与到手后保存；未配置时的空态与设置页顶部都能进入，取消不改原配置\n'
    '· 工厂计时模板先选用工性质（非全日制 / 劳务派遣 / 平台零工·日结），自动带出社保与个税口径（劳务派遣缴五险一金，平台零工按劳务报酬预扣）；综合工时模板须勾选「单位已获批综合计算工时」才能继续\n'
    '· 用模板后设置页按「我的工资条有这些项目」勾选显示：12 个常见项目（固定补贴、月度奖金 / 绩效、月度补贴、夜班津贴、加班费、工时 / 综合工时、请假扣款、社保公积金、个税、自定义加项、自定义减项、按月补发 / 扣）只显示勾选的，取消勾选不删已填金额；低频字段收进默认折叠的「高级设置」\n'
    '· 新增自定义加项 / 减项列表（名称 + 每月金额，最多 30 条）与 8 个「常见项快加」（岗位工资、工龄工资、全勤奖、餐补、交通补贴、高温津贴、中班津贴、护龄津贴）：加项进应发并参与计税与社保基数，减项税后从到手扣\n'
    '· 社保与公积金可分开填基数（公积金基数留空 = 同社保基数，可另设上下限）；个税口径可选工资薪金累计预扣或劳务报酬预扣（单次 800 元以内不扣，详见设置页说明）；年终奖计税可选并入综合所得或单独计税，单独计税时另列「年终奖个税」扣款行\n'
    '· 旧工资配置保持原布局与原有计算，不做迁移；没有新表、没有数据库迁移，覆盖安装即可，原有数据全部保留\n'
    '\n'
        'v0.15.16\n'
    '· 桌面「今日」小组件不再溢出：窄卡片、矮卡片和系统大字号下会按实际文字行高与折行数缩放，本月班次、农历、当天备注与工作信息完整显示，不裁字也不越出卡片\n'
    '· 响铃界面适配横屏：按可用高度调整上滑轨道，顶部时钟、标签与「上滑关闭」整块自适应缩放，横屏（含带说明的联动闹钟和特大字号）下都完整可见、可上滑关闭\n'
    '· 英文界面小窗适配：底部导航栏四个标签在窄窗口下自动缩小为单行，不再折行顶出导航胶囊\n'
    '· 修复 Android 8–11 上桌面「整月」小组件可能闪退的问题\n'
    '· 修复几处偶发报错：删除排班模板、改排班、刷新权限等操作在页面已经关闭后继续执行引发的异常；全新安装时不再做一次无用的历史闹钟扫描\n'
    '· 没有新表、没有数据库迁移，覆盖安装即可，原有数据全部保留\n'
    '\n'
        'v0.15.15\n'
    '· 桌面三张小组件统一字阶，字号随手机屏幕尺寸与系统字体大小在安全范围内自适应，放大后也不裁字、不溢出；有附加排班时，本周条与今日卡空间不够只显示主班次并标出「另 N 班」，桌面月历的统计也只计主班次（App 内日历信息卡不变）\n'
    '· 今日卡（4×4）底部并入工作与工资信息：今日工作倒计时、本月工时、发薪日与可选的预计工资；原 4×2「工资工时」卡下线，桌面上若还有它请移除；工资设置里的发薪日与「显示预计工资」开关继续有效\n'
    '· 系统小组件选择器更好认：卡名改为「本周」「今日」「整月」短名并带说明，预览从灰白骨架换成彩色无字示意图（与卡片布局同源）\n'
    '· 整月卡标题栏加高到 44dp 更好点按，并新增「今天」按钮回到本月；周末列颜色淡一档，空态增加标题与说明；三张卡都支持读屏朗读（班次、备注、月历各格）\n'
    '· 浅色与深色壁纸下文字对比度都按 4.5:1 校准；桌面月历统计前缀改为「本月班次」以免与「本月工时」混淆；没有新表、没有数据库迁移，覆盖安装即可，原有数据全部保留；桌面已有旧「今日」或「整月」卡片时需重启桌面或删卡重加才能看到新布局\n'
    '\n'
        'v0.15.14\n'
    '· 新增第 4 张桌面小组件「工资工时」（4×2）：今日工作倒计时（上班前倒数到上班、上班中倒数到下班，下班 / 休息日 / 无排班显示对应短文案；原生每秒自己走，跨零点的夜班也算得对）+ 本月累计工时（截至今天的正常工时与加班，与统计页同口径）+ 发薪日倒计时（在「工资设置 → 桌面小组件」填每月发薪日 1–31，当月没有这一天按月末算；留空则不显示）\n'
    '· 预计工资默认隐藏：工资设置页新增「在桌面小组件显示预计工资」开关（默认关），打开后才显示本月预计应发；发薪日与预计工资整块受支持者工资开关控制，未开启或未配置工资时不显示；在 App 里改发薪日、改工资或拨开关，桌面卡片立刻更新\n'
    '· 没有新表、没有数据库迁移（发薪日存在工资配置 JSON 里，旧配置自动读成未设置），覆盖安装即可，原有数据全部保留；新卡在桌面小部件里单独添加，已有的三张卡不受影响\n'
            ;

const String _changelogEn =
            'v0.15.23\n'
    '· Pay settings: daily-pay mode can now set its own overtime base (default follows the daily rate, as before; or choose Custom and enter an amount per day - weekday overtime pay and statutory holiday top-ups use this base while the basic daily pay stays the same)\n'
    '· Pay settings: overtime multipliers (weekday / rest day / statutory holiday) can now be set to 0; at 0 that type of overtime adds no overtime pay\n'
    '· Calendar Adjust shift: when you take a full-day leave, the shift capsule in the calendar cell, the bottom info card, the home-screen widget and the alarm page is replaced by the leave label instead of just tagging the original shift; half-day or partial leave, and annual leave on a rest day, keep the original shift with the leave tag as before; with extra schedules only the leave lane is replaced and the overtime tag stays\n'
    '· When a schedule has no rest shift (for example the 12-on 12-off two-shift pattern), Adjust shift now offers a Rest option that turns the day into a rest day; the calendar, statistics, pay and alarms all treat it as a rest day\n'
    '· No new tables and no database migration - install over the previous version and your data stays intact\n'
    '\n'
            'v0.15.22\n'
    '· Fixed the tap area of dialog action buttons at the bottom (Cancel / Delete, etc.): tapping 1dp outside the button visual edge now triggers them too; the button look, the 48dp tap target and the dialog layout are unchanged\n'
    '· No new tables and no database migration - install over the previous version and your data stays intact\n'
    '\n'
            'v0.15.21\n'
    '· Tap area fix: the month / Today capsules in the calendar top bar, the leave type and duration chips in the leave sheet, and the month arrows on Statistics had spare vertical tap area that did not respond; tapping just outside the visual edge now triggers them\n'
    '· Tap targets filled in: the month arrows and stats button in the calendar top bar, the delete button at the end of a todo row and switches in Settings keep their visual size but gain about a 48dp tap area, and screen readers announce the larger area too\n'
    '· The Help page font size note now matches the new rule: the four text size steps scale on top of the system font size and end up at no more than 1.5x the system size; the third item of the previous release notes now reads accent colour on the Me page instead of theme\n'
    '· No new tables and no database migration - install over the previous version and your data stays intact\n'
    '\n'
            'v0.15.20\n'
    '· Unified icon refresh: icons across the app now use one rounded outline set, so they may look slightly different - that is part of the unification; icon buttons that had no hint now show a long-press tooltip (such as cycle days / teams plus and minus and clear color / date in the schedule editor)\n'
    '· Unified colors and states: the dialog scrim is now 45% black; destructive buttons (delete / clear confirmations) use a deeper red with clearer white text; red delete icons and red text share one color; disabled buttons look lighter\n'
    '· Larger tap areas: the top month capsule, Today, segmented controls (theme / language / font size / work-rest, etc.), small chips, step buttons and dialog action buttons now have about 48dp tap areas without changing their visual size; three shorter segmented controls (work / rest in the schedule editor, alarm anchor, accent colour on the Me page) are unified to the standard 44 height\n'
    '· Font size follows the system: font size is now system font size × app font level, capped at 1.5x overall (system font size used to be ignored); icons scale with the font; the bottom bar shrinks at 1.5x to avoid overflow; todo subtitles show up to 3 lines so long English subtitles are not cut off\n'
    '· No new tables and no database migration - install over the previous version and your data stays intact\n'
    '\n'
            'v0.15.19\n'
    '· Annual leave is now counted in whole days: after choosing Annual leave there are no hour controls - each date you select gets 1 day (at least 1 day, not splittable); for overnight shifts select both the shift start day and the next day, and the night-off rest day also takes annual leave and shows the Y marker; the sheet has a hint, the info card shows Annual leave N days, and annual leave is shown in days on Statistics, in the leave deduction line of the pay details and in exported CSV files\n'
    '· Annual leave deduction in pay is more accurate: it is capped at that day shift length (a 12-hour shift with 1 day of annual leave deducts 12 hours, not 24); when a month has both annual leave and other leave such as personal leave, the detail line shows both parts and no longer drops the other leave\n'
    '· The AI setup helper prompt and parser now cover all new pay template settings (template, employment type, payslip item ticks, custom additions / deductions, housing fund base, tax method, year-end bonus tax), so a pasted answer applies directly; wording such as Comprehensive hours (calculated as hourly) is no longer mistaken for the hourly template\n'
    '· Leave records gain a Days column; installing over the previous version migrates automatically and keeps all your schedules, leave and pay data\n'
    '\n'
            'v0.15.18\n'
    '· The pay page line items and hours card now follow the same My payslip includes ticks as settings: items you unticked no longer show on the pay page; this only hides them and never deletes amounts you entered, and estimated gross and net still use your full config; the year view merge and empty state follow the same rule\n'
    '· The year-end bonus entry sheet hint now matches your current tax setting: when Separate taxation is selected it says the bonus is estimated separately (bonus ÷ 12 picks the bracket, outside comprehensive income withholding), and when tax estimation is off it says the bonus only counts toward gross, instead of always saying it is not taxed separately\n'
    '· No new tables and no database migration - install over the previous version and your data stays intact\n'
    '\n'
            'v0.15.17\n'
    '· Pay settings gains Quick setup with a template (~30 s): pick the template closest to your payslip (Standard monthly / Factory hourly / Comprehensive hours / Performance + allowances), enter just one key amount (basic salary or hourly rate) to continue, preview the estimated gross and net for this month, then save; available from the pay empty state and the top of settings, and cancelling leaves your config untouched\n'
    '· Factory hourly asks for the employment type first (part-time / dispatch / gig - daily) and sets social insurance and tax defaults accordingly (dispatch pays social insurance and housing fund; gig income is withheld as labor remuneration); Comprehensive hours requires ticking My employer is approved for comprehensive working hours to continue\n'
    '· With a template, settings shows sections according to My payslip includes: of 12 common items (fixed allowance, monthly bonus / performance, monthly allowance, night pay, overtime, hours / comprehensive hours, leave deduction, social insurance & housing fund, income tax, custom additions, custom deductions, monthly back pay / deduction) only the ticked ones appear, and unticking hides a section without deleting amounts you entered; rarely used fields move into the collapsed Advanced section\n'
    '· New custom addition / deduction lists (name + monthly amount, up to 30 items) and 8 Quick add presets (post pay, seniority pay, attendance bonus, meal allowance, transport allowance, heat allowance, mid-shift pay, nurse seniority): additions count toward gross, tax and social base, deductions come off net pay after tax\n'
    '· Social insurance and housing fund can use separate bases (leave the housing fund base empty to match the social base; it has its own floor and cap); income tax method can be salary (cumulative withholding) or labor remuneration withholding (no withholding up to 800 CNY per payment, see the note in settings); year-end bonus tax can be combined with comprehensive income or taxed separately, with a separate Year-end bonus tax deduction line\n'
    '· Existing pay configs keep the old layout and calculations with no migration; no new tables and no database migration - install over the previous version and your data stays intact\n'
    '\n'
            'v0.15.16\n'
    '· The Today home-screen widget no longer overflows: on narrow or short cards and with large system fonts it scales by the measured text line height and wrap count, so shifts this month, lunar date, the day note and work info all stay complete inside the card\n'
    '· The ringing screen now fits landscape: the swipe track adjusts to the available height and the top clock, labels and Swipe up to dismiss scale as one block, so everything stays visible and swipeable in landscape (including linked alarms with a detail line and extra-large fonts)\n'
    '· English UI on small windows: the four bottom navigation labels now shrink to a single line on narrow windows instead of wrapping out of the capsule\n'
    '· Fixed a possible crash of the Month home-screen widget on Android 8-11\n'
    '· Fixed a few occasional errors after a page was closed while an action was still running (deleting schedule templates, editing schedules, refreshing permissions); a fresh install no longer runs a needless sweep of old alarms\n'
    '· No new tables and no database migration - install over the previous version and your data stays intact\n'
    '\n'
            'v0.15.15\n'
    '· All three home-screen widgets now share one text hierarchy, and font sizes adapt to the phone screen and system font size within a safe range so nothing is clipped or overflows; when extra shifts (additional teams) are enabled and space is short, the week strip and Today card show only the main shift plus an N more shifts label, and the monthly tally on the month widget counts only the main shift (the in-app calendar info card is unchanged)\n'
    '· The Today card (4x4) now includes work and pay info at the bottom: today work countdown, hours this month, payday and optional estimated pay; the old 4x2 Pay & Hours card is retired, so remove it from your home screen if present; the payday and Show estimated pay settings under Pay settings still apply\n'
    '· The system widget picker is easier to recognize: cards use short names (This week, Today, Month) with a description, and previews are colorful text-free illustrations matching the real card layout instead of gray placeholders\n'
    '· The Month card header is taller (44dp) for easier tapping and gains a Today button to jump back to this month; weekend columns are tinted one step lighter, empty states gain a title and hint, and all three cards support screen-reader descriptions (shifts, notes and each calendar cell)\n'
    '· Text contrast on light and dark wallpapers is tuned to at least 4.5:1; the month widget tally prefix now reads Shifts this month to tell it apart from Hours this month; no new tables and no database migration - install over the previous version and your data stays intact; if an old Today or Month card is already on your home screen, restart the launcher or remove and re-add it to see the new layout\n'
    '\n'
            'v0.15.14\n'
    '· New fourth home-screen widget, Pay & Hours (4x2): a countdown to the end of today shift (before work counts down to the start, during work to the end; after work / rest day / no shift shows a short status; the widget ticks natively every second and handles overnight shifts) + hours so far this month (regular plus overtime up to today, same basis as Statistics) + a payday countdown (set the monthly payday 1-31 under Pay settings > Home-screen widget; months without that day use the last day; leave it empty to hide)\n'
    '· Estimated pay stays hidden by default: Pay settings gains a Show estimated pay on the widget switch (off by default); payday and estimated pay are shown only while the supporter pay feature is on and pay is configured; changes to the payday, pay settings or switches update the card right away\n'
    '· No new tables and no database migration (the payday lives in the pay config JSON; older configs read as not set) - install over the previous version and your data stays intact; add the new card from the widget picker, the existing three cards are unchanged\n'
                ;

String get appChangelog => L10n.isEn ? _changelogEn : _changelogZh;

/// 折叠态下先画几版，剩下的点「展开更早的」再看。
///
/// **为什么不把十条一次全画**：这个弹窗是全 app 中文最密的一面（十条、每条一两行
/// 长句，一次要光栅化上千个不同字形）。2026-11-25 一位用户反馈「反复点开、关掉
/// 这个弹窗三四次之后，弹窗里的字变成错位的碎片，接着整页上下翻转」—— 查下来是
/// 字形图集被压满后采样错位（Impeller 在老机型驱动上的老问题，Flutter 上游
/// #195594 / #190519 同款），不是我们的逻辑。首屏压到三版，把这一次的字形量砍掉
/// 七成；顺带这个面板也更好读了。数据仍是十条，只是分批呈现。
const int kChangelogPreviewCount = 3;

/// 把更新日志切成一条条，每条从 `vX.Y.Z` 那一行开始。
///
/// 条目之间靠空行分隔，末尾的空行归到上一条里一并 trim 掉。
/// `app/test/changelog_window_test.dart` 也用它数条数。
List<String> splitChangelogVersions(String text) {
  final out = <String>[];
  final buf = StringBuffer();
  final head = RegExp(r'^v\d+\.\d+\.\d+$');
  for (final line in text.split('\n')) {
    if (head.hasMatch(line.trim()) && buf.length > 0) {
      out.add(buf.toString().trimRight());
      buf.clear();
    }
    buf.writeln(line);
  }
  final tail = buf.toString().trimRight();
  if (tail.isNotEmpty) out.add(tail);
  return out;
}

void showChangelogDialog(BuildContext context) {
  showAppInfoDialog(context, title: L10n.changelog, body: const _ChangelogBody());
}

/// 更新日志正文：先给最近 [kChangelogPreviewCount] 版，其余的收在一颗胶囊后面。
class _ChangelogBody extends StatefulWidget {
  const _ChangelogBody();

  @override
  State<_ChangelogBody> createState() => _ChangelogBodyState();
}

class _ChangelogBodyState extends State<_ChangelogBody> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final versions = splitChangelogVersions(appChangelog);
    final shown =
        _expanded ? versions : versions.take(kChangelogPreviewCount).toList();
    final hidden = versions.length - shown.length;
    final primary = Theme.of(context).colorScheme.primary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          shown.join('\n\n'),
          style: AppTokens.rowSecondary.copyWith(height: 1.55),
        ),
        if (hidden > 0 || _expanded) ...[
          const SizedBox(height: AppTokens.spaceMd),
          // 三层，缺一层就出毛病（都真踩过）：
          //   · `GlassPill` 的 `Container` 带 `alignment`，等于里面垫了一层
          //     `Align` —— 它会吃满可用宽度，胶囊就**铺成整行**（真机截图确认）；
          //     所以必须在外层套 `IntrinsicWidth`，把宽度收到「文字 + 图标」的
          //     内在宽（挤不下时收到可用宽）。
          //   · `Align` 那层给的是松约束，右/中轴对齐才有意义。
          //   · 里面的 `Flexible` 不能删：Row 给非 flex 孩子的是**无界主轴约束**，
          //     文字按整行内在宽铺开，200dp 小窗 + 标准字号下横向溢出 29px
          //     （`text_fit_guard_test` 报的就是它）。
          // 合起来的效果：常态下胶囊缩到文字，挤不下时先截文字、图标留在原位。
          Align(
            alignment: Alignment.centerLeft,
            child: IntrinsicWidth(
              child: GlassPill(
                onTap: () {
                  Haptics.select();
                  setState(() => _expanded = !_expanded);
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        _expanded
                            ? L10n.t('收起', 'Collapse')
                            : L10n.t('展开更早的 $hidden 版',
                                'Show $hidden earlier versions'),
                        style: AppTokens.labelStrong.copyWith(color: primary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppTokens.spaceXs),
                    Icon(
                      _expanded ? AppIcons.expandLess : AppIcons.expandMore,
                      size: AppTokens.iconSm,
                      color: primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// 检查更新结果弹窗：展示正式版与测试版两个通道，各自可下载（仅当比当前新）。
void showUpdateDialog(BuildContext context, UpdateCheckResult result) {
  const current = appVersion;
  showGlassDialog<void>(
    context: context,
    builder: (dialogContext) => GlassDialog(
      title: L10n.checkUpdate,
      showClose: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${L10n.version}：v$current',
            style: AppTokens.labelStrong,
          ),
          Text(
            L10n.currentVersionHint,
            style: AppTokens.tinyLabel
                .copyWith(color: AppTokens.inkMuted(dialogContext)),
          ),
          _updateChannelRow(context, dialogContext, L10n.stableChannel,
              L10n.stableChannelHint, result.latestStable, current),
          _updateChannelRow(context, dialogContext, L10n.testChannel,
              L10n.testChannelHint, result.latestPrerelease, current),
        ],
      ),
      actions: const [],
    ),
  );
}

/// 检查更新失败的提示：三条通道（官网清单 / 仓库清单 / GitHub API）都失败才会出现。
///
/// 走弹窗而不是 snack —— snack 只停 2 秒，这条提示却要用户读完再去做一件事。
void showUpdateFailedDialog(BuildContext context) {
  showAppInfoDialog(
    context,
    title: L10n.checkUpdate,
    content: L10n.updateCheckFailed,
  );
}

Widget _updateChannelRow(
    BuildContext outer, BuildContext ctx, String label, String hint,
    UpdateInfo? info, String current) {
  final muted = AppTokens.inkMuted(ctx);
  final downloadable = info == null
      ? null
      : (UpdateChecker.compareVersion(info.version, current) > 0 ? info : null);
  return Padding(
    padding: const EdgeInsets.only(top: AppTokens.spaceMd),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppTokens.labelStrong),
              Text(
                info == null ? L10n.channelNone : 'v${info.version}',
                style: AppTokens.rowSecondary.copyWith(color: muted),
              ),
              Text(hint, style: AppTokens.tinyLabel.copyWith(color: muted)),
            ],
          ),
        ),
        if (downloadable != null)
          GlassActionButton(
            variant: GlassActionVariant.primary,
            onPressed: () {
              Navigator.pop(ctx);
              _downloadAndInstall(outer, downloadable);
            },
            label: L10n.download,
          )
        else
          Text(L10n.alreadyLatest,
              style: AppTokens.rowSecondary.copyWith(color: muted)),
      ],
    ),
  );
}

/// 帮助类弹窗的公共外壳：同一个 [GlassDialog]、同样的滚动上限与「知道了」。
///
/// **《使用帮助》自 v0.11.17 起不再是弹窗**（它是整页了，见
/// `help_center_screen.dart`），「桌面小组件」那份说明也并进了它 ——
/// 于是这个壳子只剩「开始使用」一个用户。**留着它**：那是全 app 唯一一个
/// 「内容是一份短条目清单」的弹窗，下一个要弹类似东西的人照它办，
/// 而不是又造一套圆角 / 滚动上限 / 按钮措辞。
void _showHelpDialog(
  BuildContext context, {
  required String title,
  required Widget content,
}) {
  showGlassDialog<void>(
    context: context,
    builder: (dialogContext) => GlassDialog(
      title: title,
      showClose: true,
      // **不要再套 `ConstrainedBox(maxHeight: …) + SingleChildScrollView`。**
      // 它造出**第二个更小的视口**：正文在那个高度就结束，面板底下空一截，
      // 用户读成「按钮没浮起来、底下压着一层蒙版」（2026-10-01 反馈）。
      // `GlassDialog` 自己的内容区就铺满面板、并负责滚动，动作行由它用
      // `Positioned` 浮在上面 —— 这里只要把 content 原样交给它。
      // （v0.10.0 从 `showAppInfoDialog` 里拆掉的就是这两层，这个调用点当时漏了。）
      content: content,
      actions: [
        GlassActionButton(
          variant: GlassActionVariant.primary,
          onPressed: () => Navigator.pop(dialogContext),
          label: L10n.ok,
        ),
      ],
    ),
  );
}

/// 首次启动弹的「开始使用」。
///
/// **不要退回成直接弹「使用帮助」**（2026-09-23 改的）：那份是九个条目、
/// 一千多字的说明书，当欢迎页用等于没写 —— 新用户第一眼要知道的是「现在该
/// 干什么」。完整说明仍在「我的 → 使用帮助」里，这条路径由最后一句话指出去。
void showGettingStartedDialog(BuildContext context) {
  final muted = AppTokens.inkMuted(context);
  _showHelpDialog(
    context,
    title: L10n.gettingStarted,
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(L10n.gettingStartedLead,
            style: AppTokens.rowSecondary.copyWith(height: 1.45, color: muted)),
        const SizedBox(height: 16),
        HelpEntry(
            icon: AppIcons.editCalendar,
            title: L10n.gettingStartedSchedTitle,
            lines: [L10n.gettingStartedSchedBody],
            bulleted: false),
        const SizedBox(height: 16),
        HelpEntry(
            icon: AppIcons.shield,
            title: L10n.gettingStartedPermTitle,
            lines: [L10n.gettingStartedPermBody],
            bulleted: false),
        const SizedBox(height: 16),
        HelpEntry(
            icon: AppIcons.touch,
            title: L10n.gettingStartedOverrideTitle,
            lines: [L10n.gettingStartedOverrideBody],
            bulleted: false),
        const SizedBox(height: 20),
        const Divider(height: 1),
        const SizedBox(height: 12),
        Text(L10n.gettingStartedMore,
            style: AppTokens.rowSecondary.copyWith(height: 1.45, color: muted)),
      ],
    ),
  );
}

/// 关闭更新弹窗后，弹出下载进度弹窗（内部完成下载并自动拉起系统安装器）。
void _downloadAndInstall(BuildContext context, UpdateInfo info) {
  showGlassDialog<void>(
    context: context,
    // 下载做到一半不许被点掉。
    barrierDismissible: false,
    builder: (_) => _DownloadProgressDialog(info: info),
  );
}

/// 下载进度玻璃弹窗：实时百分比；下载完自动关闭并拉起安装，失败则就地提示。
class _DownloadProgressDialog extends StatefulWidget {
  const _DownloadProgressDialog({required this.info});

  final UpdateInfo info;

  @override
  State<_DownloadProgressDialog> createState() => _DownloadProgressDialogState();
}

class _DownloadProgressDialogState extends State<_DownloadProgressDialog> {
  /// -1 = 不确定进度（转圈），0–100 = 百分比。
  int _percent = -1;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final file = await UpdateChecker.downloadApk(widget.info, onProgress: (p) {
      if (mounted) setState(() => _percent = p);
    });
    if (!mounted) return;
    if (file != null) {
      Navigator.pop(context);
      await AlarmService.installApk(file.path);
    } else {
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final muted = AppTokens.inkMuted(context);
    return GlassDialog(
      title: L10n.downloadingUpdate,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'v${widget.info.version}',
            style: AppTokens.labelSecondary,
          ),
          const SizedBox(height: 16),
          if (_failed)
            Text(L10n.downloadFailed,
                style: AppTokens.rowSecondary.copyWith(color: muted))
          else if (_percent >= 0) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(AppTokens.radiusS),
              child: LinearProgressIndicator(
                value: _percent / 100,
                minHeight: 6,
                color: accent,
                backgroundColor: accent.withValues(alpha: 0.15),
              ),
            ),
            const SizedBox(height: 8),
            Text('$_percent%',
                style: AppTokens.rowSecondary.copyWith(color: muted)),
          ] else ...[
            const SizedBox(
              // design-tokens-ignore: 28 是加载器的容器尺寸，不是节奏间距
              width: 28, // design-tokens-ignore: 加载器容器 28，不是节奏间距
              height: 28, // design-tokens-ignore: 加载器容器 28，不是节奏间距
              child: GlassLoading(size: 24),
            ),
            const SizedBox(height: AppTokens.gapIconTextLg),
            Text(L10n.downloadingUpdate,
                style: AppTokens.rowSecondary.copyWith(color: muted)),
          ],
        ],
      ),
      actions: [
        if (_failed)
          GlassActionButton(
            onPressed: () => Navigator.pop(context),
            label: L10n.close,
          ),
      ],
    );
  }
}
