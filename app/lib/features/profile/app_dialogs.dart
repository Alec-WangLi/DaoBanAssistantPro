import 'package:flutter/material.dart';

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
        'v0.15.9\n'
    '· 「AI 填写助手」新增「我的工资资料」填写页：按工资条、个税 App、排班与口径三组填写（带「示例对照」提示），一键生成固定格式的资料文本，再复制「提示词和我的资料」发给豆包等 AI；资料只保存在填写页内存与剪贴板里，不写入手机、不上传，返回即清空\n'
    '· 月度奖金 / 绩效可以按月单独设置（不影响默认值），年终奖按月单列；工资页月视图新增「本月变动与对账」卡片，可改本月奖金 / 绩效、年终奖，并发薪后对账——填入工资条应发合计（或个税 App 本期收入），与 App 估算对比，差额可一键记入本月奖金 / 绩效或补发 / 补扣，也可只记实际收入、不改计算\n'
    '· 年视图新增「年度对账」卡片：显示全年应发、已录与未录月份、已录月份差额，还可填个税 App 全年收入与全年应发对比\n'
    '· 年终奖个税目前暂按并入综合所得估算，打开个税时会在工资页给出提示（单独计税留待后续版本）\n'
    '· 帮助页更新 AI 填写助手说明（先填工资资料，再复制提示词和资料），并新增「奖金每月不固定 / 年终奖怎么填」与「发薪后对账」两条常见问题\n'
    '· 没有新表、没有数据库迁移，覆盖安装即可，原有数据全部保留\n'
    '\n'
        'v0.15.8\n'
    '· 「AI 填写助手」更省心：提示词重写，要求 AI 只写有把握的字段、不要照抄示例默认值，并补充夜班每班金额、综合工时、加班基数、专项附加扣除等易错字段的规则与自查\n'
    '· 解析预览改为逐项勾选（默认全选），没勾的字段保持原值；会把已有数值改成 0 或关掉的行用红字提醒确认；AI 的说明 / 假设与「和当前设置相同」的字段分块折叠，不再混进「没认出的行」\n'
    '· 设置页的夜班 / 加班说明与帮助页的 AI 助手常见问题同步更新（建议发提示词时一并说明排班方式、本月班数、夜班班数与每班时长）\n'
    '· 没有新表、没有数据库迁移，覆盖安装即可，原有数据全部保留\n'
    '\n'
        'v0.15.7\n'
    '· 工资设置更好填了：每个分组下面多了一句「对照工资条」的说明，顶部新增可展开的虚构「示例对照」，帮助页也多了「工资计算」一节与四条常见问题\n'
    '· 新增「AI 填写助手」：复制提示词发给豆包等 AI，把它的回答整段粘回来，解析预览要改的字段后一键应用到设置（App 本身不联网，提示词里不含您的工资数字；应用后仍需点保存）\n'
    '· 工资字段更全：新增奖金、按月补发 / 补扣、企业年金、其他税前扣除；月薪制新增「加班费次月发放」开关；综合工时的月标准工时可改为「当月法定工作日 × 日标准工时」自动计算\n'
    '· 小时工资改用整数分子一次算完再取整，修复按小时加班 / 请假扣款偶尔多算几分钱（如 1 小时 150% 由 43.11 元变回 43.10 元）\n'
    '· 没有新表、没有数据库迁移，覆盖安装即可，原有数据全部保留\n'
    '\n'
        'v0.15.6\n'
    '· 工资计算（计件）多了一个顺手入口：在日历里点某一天 →「调整班次」面板多出一行「记一件」，点开就能选工序、调件数记一笔（工资开关要开着、计薪方式是计件；只对单日显示）\n'
    '\n'
        'v0.15.5\n'
    '· 修了工资计算的三处小问题：年视图里只在某几个月记了计件或补记工时，顶部却仍提示「这段时间还没有记录」；「反推时薪」没算上手动覆盖的日期性质，算出的时薪跟工资页对不上；计件明细的副标题改写成「3 件 · 合计 ¥7.50」，不再让人误当成单价\n'
    '\n'
        'v0.15.4\n'
    '· 「工资计算」上线（支持者专属功能开关）：在「我的 → 支持者 → 支持者功能」打开后，统计页顶部会出现本月预计工资入口，支持者页也有「打开工资计算」入口；关闭开关不会清掉已填配置\n'
    '· 支持月薪 / 时薪 / 日薪 / 计件四种计薪方式：月薪按排班自动算工作日加班 150%、休息日 200%、法定节假日 300%（另付 / 合计可切）、综合工时超额、请假扣款与调休抵扣；时薪 / 日薪可逐天补记工时；计件可维护工序单价并逐笔记件数\n'
    '· 社保公积金（养老 / 医疗 / 失业 / 公积金比例与基数上下限）、个税累计预扣（每月减除 5000、专项附加扣除、可填此前已预扣）、夜班津贴按班或按小时，全部可调\n'
    '· 每笔金额旁写明算式（如「3小时 × ¥25 × 150%」）；还能手动覆盖某天的日期性质、反推时薪、导出工资明细 CSV\n'
    '\n'
        'v0.15.3\n'
    '· 「恢复轮转」现在只恢复班次，不再把当天写的调班备注一起清掉 —— 想删备注，在「调整班次」面板里把备注清空后点「保存备注」\n'
    '\n'
        'v0.15.2\n'
    '· 检查更新和下载安装包更稳了：网络卡住时会按超时给出结果，不再一直转圈；下载中断会清掉半截文件；「关于」页连点「检查更新」只会查一次\n'
    '· 英文界面里日历格子的调休 / 加班标记、取色弹层的小样字和测试闹钟标题不再显示中文（调休上班日 W、加班 OT、小样 S）\n'
    '· 帮助文案更正了几处入口说明：顶栏饼图按钮是「统计」、「恢复轮转」在「调整班次」面板底部、「查看日志」在「关于倒班助手Pro」里；界面里统一叫「支持者功能」\n'
    '· 节假日数据更新后，日历「今日」信息卡会立刻按新数据重算\n'
    '· 导出诊断包与统计 CSV 后会自动清理缓存里的临时文件\n'
    '\n'
        'v0.15.1\n'
    '· 这一版没有新功能，是一次例行月度升级：通知引擎、数据库引擎与 Android 构建链都换到当前维护版本，更稳定也更安全；已在真机上覆盖安装验证，原有排班、待办、设置与闹钟保持原样\n'
    '\n'
        'v0.15.0\n'
    '· 「附加排班」上线（支持者专属）：在「我的 → 支持者 → 支持者功能」打开后，可在「排班管理」给主排班最多添加 3 个附加排班（可设显示名称、显示颜色、生效日期、单独停用）；同一天多个班次一起显示、各自响闹钟，还能临时加一班，存模板时一并带走\n'
    '· 班次闹钟可设「固定 / 上班 / 下班」时刻锚点：上班或下班会跟着当天班次的实际时间走，改班次、改时间后自动跟着变\n'
    '· 自定义闹钟可以起标题，重复方式新增「按班次」（休班也能选）—— 到这些班次那天按与班次闹钟同一套落点规则响\n'
    '· 「我的」页收短了：权限卡收成摘要并列出当前关着的项，点进去是整页明细；语言 / 字号 / 液态玻璃 / 触觉收进「外观设置」子页，主题与主色调仍在外观卡上\n'
    '· 支持者圣诞外观「极夜霜光」：整套节日配色与逐帧落雪，日历信息卡、弹窗、底部弹层、底栏与闹钟 / 待办 / 我的三页都加上雪檐、松枝、铃铛、红果和小圣诞树挂件；支持者页有 264 高夜景贺卡，打开外观时放一场 2.6 秒圣诞夜景烟花过场。可随时关闭，关掉逐像素还原\n'
    '· 闹钟更顺手：响铃可开启「渐响」（20 秒由无声升到设定音量）；横屏下闹钟页分左右两栏、日历改成左右分栏；自定义闹钟空态不再白占半屏\n'
    '· 日历与桌面：360×780 的六行月份能整屏看全，特大字号不再裁掉最后一行；写了备注的日子格子左上角有深蓝点；桌面月历小组件相邻月整格变淡\n'
    '· 法定节假日数据补到 2027，并接入 holiday-cn、chinese-days 两个开源上游 —— 自家数据缺年份时自动补齐\n'
    '· 「关于」页新增酷安 / 小红书反馈入口；只改备注不选班次也能保存了；换月转场更顺、后台响铃更省电\n'
    '\n'
    ;

const String _changelogEn =
            'v0.15.9\n'
    '· The AI setup helper gains a My pay details page: fill in three groups (payslip, tax app, schedule and conventions with example hints) and generate a fixed-format text, then copy Prompt + my details for an AI such as Doubao; the details stay only in the page memory and clipboard - never saved to the phone or uploaded, and cleared when you leave\n'
    '· Monthly bonus / performance can now be set per month without changing the default, and year-end bonus is listed per month; the month view of the pay page gains a This month changes & reconcile card to edit this month bonus / year-end bonus and reconcile after payday - enter the payslip gross (or the tax app current income), compare with the app estimate, and put the difference into this month bonus / performance or back pay / deduction in one tap, or just record the actual income without changing the calculation\n'
    '· The year view gains a Yearly reconcile card: full-year estimated gross, months entered and missing, difference on entered months, plus an optional tax-app full-year income to compare against the full-year gross\n'
    '· Year-end bonus tax is currently estimated as merged into comprehensive income, with a note on the pay page when income tax is on (separate taxation comes in a later version)\n'
    '· The help page updates the AI helper answer (fill in your pay details first, then copy the prompt and details) and adds two FAQs: variable monthly bonus / year-end bonus, and reconciling after payday\n'
    '· No new tables and no database migration - install over the previous version and your data stays intact\n'
    '\n'
            'v0.15.8\n'
    '· The AI setup helper is easier to trust: a rewritten prompt asks the AI to output only fields it is confident about, never copy placeholder defaults from the example, and spells out the tricky fields (night allowance per shift, comprehensive hours, overtime base, special deductions) plus a self-check\n'
    '· The preview now has a tick box per field (all ticked by default) and unticked fields keep their current value; rows that would set an existing value to 0 or turn it off show a red warning; the AI notes and the fields already matching your settings fold into their own sections instead of mixing with unrecognised lines\n'
    '· Night allowance and overtime hints plus the AI helper FAQ are updated (send your shift pattern, shifts this month, night shifts and shift length with the prompt)\n'
    '· No new tables and no database migration - install over the previous version and your data stays intact\n'
    '\n'
            'v0.15.7\n'
    '· Pay settings are easier to fill in: each group now has a payslip-matching hint under its title, a collapsible fictional worked example sits at the top, and the help page gains a Pay calculator section with four common questions\n'
    '· New AI setup helper: copy the prompt and send it to an AI such as Doubao, paste the whole reply back, preview the fields to change and apply them to the settings in one tap (the app stays offline, the prompt contains no salary figures, and you still tap Save afterwards)\n'
    '· More pay fields: bonus, monthly back pay / deduction, enterprise annuity and other pre-tax deductions; monthly pay gains an Overtime paid next month switch; comprehensive hours can use the month statutory workdays x daily hours as the monthly standard\n'
    '· Hourly pay is now computed from the exact integer ratio and rounded once, fixing a few cents of drift in hourly overtime and leave deductions (e.g. 1 h at 150% now gives 43.10 instead of 43.11)\n'
    '· No new tables and no database migration - install over the previous version and your data stays intact\n'
    '\n'
            'v0.15.6\n'
    '· Piece work now has a quick entry: tap a day in the calendar and the Adjust shift sheet gains an Add piece row that opens the piece-entry sheet (pick a process, adjust the count). Shown only when the pay switch is on, the pay mode is piece work, and a single day is selected\n'
    '\n'
            'v0.15.5\n'
    '· Three small pay-calculator fixes: in the year view, logging piecework or extra hours in only some months no longer leaves the No records in this period banner at the top; Derive hourly rate now takes your manual day-type overrides into account so it matches the pay page; piecework detail lines now read 3 pcs · total ¥7.50 instead of an unlabeled amount that looked like a unit price\n'
    '\n'
            'v0.15.4\n'
    '· Pay calculator arrives (a supporter feature switch): turn it on under Me > Supporter > Supporter features and a monthly estimated pay entry appears at the top of Statistics, plus an Open pay calculator row on the Supporter page; switching it off keeps your settings\n'
    '· Four pay modes: monthly, hourly, daily and piece work. Monthly follows your schedule: weekday overtime 150%, rest-day 200%, statutory holidays 300% (in addition or total), comprehensive hours, leave deductions and time-off offset; hourly / daily let you log hours per day; piece work keeps a process list with unit prices and per-entry piece counts\n'
    '· Social insurance and housing fund (pension / medical / unemployment / housing fund rates plus base floor and cap), cumulative income tax (5000 monthly allowance, special deductions, prior withholding), night allowance per shift or per hour - all adjustable\n'
    '· Every amount shows its formula (e.g. 3h x 25 x 150%); you can also override a day\'s type, derive an hourly rate from paid overtime, and export a pay breakdown as CSV\n'
    '\n'
            'v0.15.3\n'
    '· Restore rotation now only restores the shift and no longer clears the note you wrote for that day - to delete a note, clear it in the Adjust shift sheet and tap Save note\n'
    '\n'
            'v0.15.2\n'
    '· Update checks and APK downloads are more reliable: a stalled network now times out with a clear result instead of spinning forever, interrupted downloads remove the partial file, and tapping Check for updates repeatedly on the About page only runs it once\n'
    '· English UI no longer shows Chinese for the calendar makeup / overtime tags, the colour picker sample letter or the test alarm title (makeup workday W, overtime OT, sample S)\n'
    '· Help copy now points to the right places: the pie-chart button opens Statistics, Restore rotation sits at the bottom of the Adjust shift sheet, and View log lives under About; the in-app wording is now Supporter features throughout\n'
    '· After holiday data updates, the calendar Today info card recalculates right away\n'
    '· Exporting a diagnostic bundle or stats CSV now cleans up its temporary file afterwards\n'
    '\n'
            'v0.15.1\n'
    '· No new features this time - a routine monthly upgrade: the notification engine, database engine and Android build chain move to their current maintained versions for better stability and security; verified with an in-place install on a real device, so existing schedules, to-dos, settings and alarms stay exactly as they were\n'
    '\n'
            'v0.15.0\n'
    '· Additional schedules arrive (supporter feature): turn the switch on under Me > Supporter > Supporter features, then add up to 3 additional schedules to your main schedule under Schedule management (display name, colour, active dates, enable/disable each). Every shift on a day shows and rings its own alarms; you can also add a one-off shift, and templates now carry additional schedules along\n'
    '· Shift alarms can anchor to Fixed, Start or End: Start and End follow that day\'s actual shift times and update automatically when the shift or its time changes\n'
    '· Custom alarms can have a title and a new By shift repeat (rest shifts included) - they ring on those shifts using the same day-placement rules as shift alarms\n'
    '· The Me page is shorter: permissions collapse into a summary that still lists anything switched off, with a full detail page behind it; language, text size, liquid glass and haptics move into an Appearance settings sub-page while theme and accent colour stay on the Appearance card\n'
    '· Supporter Christmas look "Polar Night": a full festive palette with frame-by-frame snow, snow eaves, pine sprigs, bells, berries and little Christmas trees on the calendar info card, dialogs, bottom sheets, navigation bar and the Alarm / To-do / Me pages; a 264-tall night-scene card on the Supporter page, and a 2.6-second Christmas night fireworks celebration when you switch it on. Turn it off anytime to restore the normal look pixel for pixel\n'
    '· Nicer alarms: an optional Fade in rises from silence to your set volume over 20 seconds; in landscape the alarm page splits into two columns and the calendar becomes a two-pane layout; empty custom alarms no longer leave half the screen blank\n'
    '· Calendar and widgets: a six-row month fits on a 360x780 screen and extra-large text no longer clips the last row; days with a note show a blue dot in the top-left corner; home widget month view fades days from adjacent months as a whole\n'
    '· Public holiday data now covers 2027 and pulls missing years from the open-source holiday-cn and chinese-days feeds\n'
    '· Feedback entries for Coolapk and Xiaohongshu on the About page; notes can now be saved without picking a shift first; smoother month transitions and lower background alarm power use\n'
    '\n'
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
                      _expanded ? Icons.expand_less : Icons.expand_more,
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
            icon: Icons.edit_calendar_outlined,
            title: L10n.gettingStartedSchedTitle,
            lines: [L10n.gettingStartedSchedBody],
            bulleted: false),
        const SizedBox(height: 16),
        HelpEntry(
            icon: Icons.shield_outlined,
            title: L10n.gettingStartedPermTitle,
            lines: [L10n.gettingStartedPermBody],
            bulleted: false),
        const SizedBox(height: 16),
        HelpEntry(
            icon: Icons.touch_app_outlined,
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
              width: 28,
              height: 28,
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
