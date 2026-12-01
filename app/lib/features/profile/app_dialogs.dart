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
        'v0.14.10\n'
    '· 横着拿手机时，闹钟页改成左右两排：「未来 30 天的班次闹钟」与「自定义闹钟」并排，两段都完整可见、各自滑动；「新建闹钟 / 测试闹钟」移到标题行右上角\n'
    '· 横屏日历：右下角今天的卡片不再只露出下半截，整张都在；「宽但不够宽」的横屏（比如开着侧边栏）下月份网格也不会再整块消失\n'
    '· 修：每次更新完，最近任务里会出现两个倒班助手 —— 现在装完只会有一个\n'
    '\n'
'v0.14.9\n'
    '· 修：横着拿手机时，闹钟页里「还没有自定义闹钟，点下方「新建闹钟」添加」那句提示被挤成了零高度，一个字都看不见 —— 现在横屏正常显示\n'
    '· 小窗（分屏 / 悬浮小窗）里放不下这一段，改为不显示它；「新建闹钟」按钮一直在底部，加闹钟不受影响\n'
    '\n'
'v0.14.8\n'
    '· 特大字号 + 六行的月份：日历最后一行不再被信息卡裁掉 —— 卡片会按「给网格留足六行」自动让位，并收紧卡内间距把当天的内容装回去（实在装不下的那天，「其他班组」会整段收起，而不是露出半行）\n'
    '· 今日信息卡不再「下半截空一片」：普通日子会把多出来的高度均摊到各段之间，内容铺满卡片；点日期时卡片高度不变，上面的日历也不会抖\n'
    '\n'
'v0.14.7\n'
    '· 日历：六行的月份（比如这个 11 月）里，月末那一行不再被底部的今日信息卡裁掉 —— 整月一屏看全，不用再往下滑\n'
    '· 今日信息卡：底部那行「本月统计」下架了（统计页的环形图里是同一份数据）；「其他班组」收成一行，班组再多也不折行，卡片更紧凑\n'
    '· 六行月份里日历格子会略矮一点点（每行约 3dp），换来的是整月完整显示\n'
    '\n'
'v0.14.6\n'
    '· 修：两条闹钟前后脚响过之后，关掉闹钟屏幕可能还自己亮几分钟 —— 后一次响铃会漏掉前一次那把「屏幕常亮」，要等它自己的 16 分钟用完才放；现在每次响铃都先收掉上一次的\n'
    '· 低内存机器（自动进入省电档的那一档）上，响铃页那层缓慢流动的光晕改成静止 —— 与日历页同一条规矩：不做重效果，就别再推着它\n'
    '· App 退到后台后，光晕与闹钟页不再有看不见的刷新（纯省电，没有观感变化）\n'
    '· 安装包小了约 110 KB：去掉一个从未用到的图标字体\n'
    '\n'
'v0.14.5\n'
    '· 换月（‹ › 箭头与年月选择器）在 120Hz 手机上更顺了：转场里新旧两页网格以前每帧都要重画一遍，现在只画一次。实测「少一帧」的帧从 37.5% 降到 26.5%，明显卡顿从 11.7% 降到 2.7%\n'
    '· 60Hz 手机上观感不变，也没有新增任何设置项\n'
    '\n'
'v0.14.4\n'
    '· 闹钟可以渐响了：响铃时音量在 20 秒内从无声慢慢升到你设定的音量，不再一上来就那么大声。开关在「我的 → 渐响」，默认关闭\n'
    '· 统计导出的结束日期不再默认落在月底：默认到今天，日期选择器里未来的日子会置灰、点不动 —— 那几天还没有发生\n'
    '· 这一版的底层同时做了一次大修：通知引擎（flutter_local_notifications 17 → 23）与数据库引擎（drift / SQLite）升到当前维护主线，Android 构建链同步跟上；班次闹钟与待办提醒的行为保持原样\n'
    '\n'
'v0.14.2\n'
    '· 这一版没有你能看到的变化 —— 全是内部的护栏：把三处「文档说机器会拦、其实没拦」的检查补成真的（真实时钟、实心主色的调用点、省电档的像素），并把顶部栏胶囊和日历那颗圆形钮重复的一份玻璃配方收进同一处\n'
    '· 重复规则、时间与提醒这两个选择器进了看图工装 —— 它们此前不在出图清单里，等于没人真正看过\n'
    '· 43 处测试与工装里的「当前时间」改走可注入的入口，这类用例以后不会再随真实日期漂\n'
    '\n'
'v0.14.1\n'
    '· 这一版只做「统一」，没有新功能。修掉一处真问题：「重复待办 → 每月」选中的那一天，白字压在实心主色上 —— 默认那颗蓝看得清，换成青或橙之后只剩 2.6:1，糊成一片。现在按设计规范压深到刚好过线\n'
    '· 「运行日志」与「数据备份」两屏补进了看图工装：它们上线时漏登记，等于一直没人真正看过\n'
    '· 日志页没有内容时改用统一的空态样式 —— 以前是贴在面板左上角的一行小字\n'
    '· 内部补了四条护栏（界面文案、屏单覆盖、档位标志、构建号），这几类问题以后会被测试直接拦住\n'
    '\n'
'v0.14.0\n'
    '· 统计页（新）：月 / 年两种视图，实际在岗、正常工时、上班 / 休息天数、请假、加班、夜班、最长连班 / 连休都算好了；环形图、出勤构成条、月度工时柱；点年月标题直接跳\n'
    '· 请假与加班：日历上任意一天记时长、类型（也能自己起名）和备注；整天请假会自动压掉那天的班次闹钟。出勤表可以导出 CSV，拿去算工资或交班\n'
    '· 数据备份：「我的 → 数据备份」导出 .dshbackup（排班 + 待办 + 模板 + 闹钟 + 设置 + 自己的铃声），换机或重装后导入即恢复\n'
    '· 闹钟这一轮的重点是「不丢」：重排改成先排后清，不再有几秒钟一条闹钟都没有；每 6 小时巡检一次，被系统清掉的自动补回；闹钟页顶部多一行「下一次响铃」\n'
    '· 「查看日志」从弹窗改成整页：按天翻（保留 7 天）、能搜索、能一键导出诊断包\n'
    '· 权限页按品牌给入口：三星「休眠应用」、一加 / OPPO「自启动」，直接跳到系统的设置页\n'
    '· 顺带的一批：法定节假日自动更新（「关于」页也能手动刷一次）；「调整班次」能写备注；触觉走设备自己的预定义效果；选择器顶上都补了下拉短横，日期弹层点年月标题直接跳月，深色下箭头看得见了；深色下不再有黑压压的图标；底栏滑块跟手；「版本更新」先给最近三版\n'
    '· 「我的」新增「关于」整页（版本 / 开源地址 / 隐私说明）与打赏入口，打赏后可解锁「支持者专属」里的一封信\n'
    '· 修：HarmonyOS 3.0（荣耀 10、畅享 20 Pro 一类）一开就闪退；用系统文件管理器选铃声返回后没反应；重复待办改「从这天起」不生效；导入备份后点重启拉不起来\n'
    '\n'
    ;

const String _changelogEn =
            'v0.14.10\n'
    '· In landscape the alarm page now uses two columns: shift alarms for the next 30 days on the left, custom alarms on the right, both fully visible and scrolling on their own; New alarm and Test alarm move to the top-right of the title row\n'
    '· Landscape calendar: the today card no longer loses its top half - the whole card is visible; and on wide-but-not-wide-enough landscapes (with a side panel open, say) the month grid no longer disappears entirely\n'
    '· Fix: after an update the recents screen showed two copies of the app; now there is only one\n'
    '\n'
'v0.14.9\n'
    '· Fix: in landscape, the alarm page hint "No custom alarms yet - tap New alarm below to add one" was squeezed to zero height and showed nothing at all; it now renders properly\n'
    '· In a small window (split screen or a floating window) there is no room for that section, so it is hidden there; the New alarm button stays pinned at the bottom, so adding one is unaffected\n'
    '\n'
'v0.14.8\n'
    '· Extra-large text + six-row months: the last week is no longer clipped by the today card - the card now gives way so the calendar keeps all six rows, tightening its own spacing to keep the day content (on days that still do not fit, the Other crews row is dropped whole instead of being cut in half)\n'
    '· The today card no longer leaves its lower half empty: on ordinary days the spare height is spread between the sections, so the content fills the card - and the card height still never changes when you tap a day, so the calendar above stays put\n'
    '\n'
'v0.14.7\n'
    '· Calendar: in six-row months (this November, for example) the last week is no longer clipped by the today card at the bottom - the whole month fits on one screen, no scrolling\n'
    '· Today card: the monthly tally line at the bottom is gone (the stats page shows the same numbers in its ring chart), and Other crews now stays on a single line, so a crowded schedule no longer makes the card taller\n'
    '· In six-row months the day cells are a touch shorter (about 3dp per row) in exchange for showing the whole month\n'
    '\n'
'v0.14.6\n'
    '· Fix: after two alarms rang in quick succession, the screen could stay awake for several minutes after you dismissed them - the second ring dropped the first one keep-awake, which only expired 16 minutes later. Each ring now releases the previous one first\n'
    '· On low-memory phones (the ones that drop to the power-save tier automatically), the ringing screen flowing glow now holds still - the same rule the calendar follows: if the tier skips heavy compositing, do not keep pushing the background\n'
    '· Once the app is in the background, the glow and the alarm page no longer refresh invisibly (pure power saving, nothing changes on screen)\n'
    '· The download shrank by about 110 KB: one icon font that was never used is gone\n'
    '\n'
'v0.14.5\n'
    '· Month switching (the ‹ › arrows and the month picker) is smoother on 120Hz phones: the transition used to repaint both grids on every frame, and now paints each one once. Frames falling to half the refresh rate dropped from 37.5% to 26.5%, and visible stutters from 11.7% to 2.7%\n'
    '· Nothing changes on 60Hz phones, and there are no new settings\n'
    '\n'
'v0.14.4\n'
    '· Alarms can now fade in: the ringtone rises from silence to your set volume over 20 seconds instead of starting at full blast. The switch lives in Me > Fade in and is off by default\n'
    '· The statistics export no longer defaults its end date to the end of the month: it defaults to today, and future days are greyed out and cannot be picked - they have not happened yet\n'
    '· This release also does an under-the-hood overhaul: the notification engine (flutter_local_notifications 17 -> 23) and the database engine (drift / SQLite) move to the current maintained mainline, with the Android build chain following. Shift alarms and todo reminders behave exactly as before\n'
    '\n'
'v0.14.2\n'
    '· Nothing you can see this time - it is all internal guard rails: three checks that the standards claimed were automated but were not (the real clock, the solid-accent call sites, the power-save tier pixels) are now real, and one duplicated glass recipe in the top-bar pill and the calendar round button is folded into a single place\n'
    '· The recurring-rule and time/reminder pickers are now in the screenshot harness - they were missing from it, so nobody had actually looked at them\n'
    '· 43 places in the tests and the harness now read the current time through the injectable clock, so those cases will not drift with the real date any more\n'
    '\n'
'v0.14.1\n'
    '· This one is about consistency, not features. One real fix: in Recurring to-do > Monthly, the selected day put white text on the solid accent - fine on the default blue, but teal or orange left it at 2.6:1 and it smeared. It now darkens just enough to pass\n'
    '· The Log and Backup screens are now in the screenshot harness: they shipped without being registered, so nobody had actually looked at them\n'
    '· The log page uses the shared empty state instead of one small line pinned to the top-left of the panel\n'
    '· Four new guards behind the scenes (UI copy, screen coverage, glass tiers, build number), so this class of drift fails the build instead of the eye\n'
    '\n'
'v0.14.0\n'
    '· Statistics (new): monthly and yearly views for hours on duty, normal hours, work / rest days, leave, overtime, night shifts and the longest work / rest streak, with a donut, an attendance bar and monthly hour columns; tap the year-month title to jump\n'
    '· Leave and overtime: record hours, a type (you can name your own) and a note on any calendar day; a full-day leave also cancels that day shift alarm. The attendance table exports to CSV for payroll or handover\n'
    '· Backup: My > Backup exports a .dshbackup file (schedules + todos + templates + alarms + settings + your own ringtones); import it after a reinstall or on a new phone and everything is back\n'
    '· Alarms this round are about not losing one: re-planning schedules the new batch before cancelling the old, a check-up every 6 hours restores whatever the system dropped, and the alarm page gains a next-alarm line\n'
    '· View log is now a full page: per-day logs (7 days kept), search, and a one-tap diagnostics bundle\n'
    '· Permissions gains brand entries: Samsung Sleeping apps, OnePlus / OPPO Auto-launch, each opening the right system screen\n'
    '· Along the way: public holidays update themselves (About can refresh them by hand too); Adjust shift takes a note; haptics use the built-in predefined effects; every sheet has the drag handle, date sheets jump to a month from their title and their arrows are visible in dark mode; no more black icons in dark mode; the sliders track your finger; the update log opens with the latest three versions\n'
    '· My gains a full About page (version / source / privacy) and a tip entry; tipping unlocks a letter under Supporter\n'
    '· Fix: instant crash on HarmonyOS 3.0 (Honor 10, Enjoy 20 Pro and the like); picking a ringtone with the system file manager did nothing on return; changing a recurring to-do starting day had no effect; tapping restart after a backup import brought nothing back\n'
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
