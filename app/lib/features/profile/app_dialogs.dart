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
        'v0.14.32\n'
    '· 日历顶部「2026年12月」的雪顶挂件重画：雪檐顺着胶囊轮廓收进圆角里、不再溢出边缘，雪滴自然垂落带着接触阴影，冬青红果与双铃缩进胶囊顶带；弹窗、底部弹层、信息卡与三页页顶的雪檐也换成同样的雪唇与两端收薄\n'
    '· 「我的」与闹钟页右上角的角簇换成了一棵完整的小圣诞树：三层松枝覆霜、四颗红果、金树干、雪堆、小礼盒与顶星；闹钟页的那棵挪到雪檐下方右侧\n'
    '· 打开圣诞外观的过场多了整幅圣诞夜景：极光星点、雪坡、两棵挂满彩灯的圣诞树、小松树、礼盒与雪人从雪地弹入，雪花落满全屏；「12·25」金胶囊改挂在贺卡正上方\n'
    '· 底部导航的雪檐改成铺满胶囊全宽、顺着圆角收薄，并放到滑块与液态透镜的下面 —— 滑块永远在最上层；原先拖动时挂件被透镜挤压与色散的联动去掉了\n'
    '\n'
        'v0.14.31\n'
    '· 日历「今日」信息卡围上一圈圣诞边饰：顶雪檐、底雪线、四角冬青红果、两侧松枝彩球金铃与礼盒、顶星暖光点 —— 只画在留白边框里，卡片高度与内容一点不变（小窗紧凑卡也同款）\n'
    '· 闹钟、待办、我的三页也有了节日装饰：页顶一道雪檐，标题右上松枝金铃角簇；闹钟页「下一次响铃」行首换上小金铃，空列表上方挂一只蝴蝶结花环（极小窗让位）；待办「重复待办」胶囊戴雪帽、新建按钮右上斜搭一顶圣诞帽、空页也挂花环；我的「外观」卡套上雪檐冬青环带\n'
    '· 支持者页的「圣诞快乐」贺卡重做成一张 264 高的夜景卡：霜夜档是亮窗小木屋、两盏路灯、圣诞树与礼盒；松绿档是戴圣诞帽的雪人与金丝带圣诞树；莓红档是一只装着圣诞树的玻璃雪球与糖果拐杖 —— 卡里还飘着雪，右上「12·25」金胶囊\n'
    '· 打开圣诞外观那一刻会放一场 2.6 秒的过场：六发烟花错峰绽放，弹性弹入「圣诞快乐」贺卡，雪花金尘与彩纸散开；不挡任何点击，系统关闭动画时不播放\n'
    '\n'
        'v0.14.30\n'
    '· 雪花不再糊成一团：换成六臂晶体、六角星与小圆点三套清晰贴图，中近景的雪花缓缓自转，雪也比以前更亮更清楚\n'
    '· 圣诞外观的挂件更大、更满了：弹窗与底部弹层换成一整圈框边 —— 顶边松枝雪檐、垂挂的金铃、冬青红果、彩球、星星、暖光点与左下角小礼盒，底边一道雪线；底栏是一顶加宽的雪帽加左右两簇铃铛松枝；日历年月胶囊也换上雪顶、冬青与双铃\n'
    '· 挂件用上了圣诞红与松绿：红果、礼盒、蝴蝶结和松枝把节日气氛拉满，同时仍只画在边框留白里，压不到标题、按钮、把手和图标文字\n'
    '· 底部导航的挂件接上了液态玻璃：拖动或切换页面时，透镜边缘扫过雪帽与两端挂件，它们会像图标一样被挤一下、被顶起，并带出冷暖色散与高光；停下就恢复原样\n'
    '\n'
        'v0.14.29\n'
    '· 圣诞外观的雪花更流畅了：改为逐帧驱动、与背景呼吸光效分开，三层远近景深加轻微摇曳，不再一帧一帧地跳\n'
    '· 圣诞外观多了几处小挂件：底栏胶囊上沿一顶雪帽、右上角一枝松枝金铃；弹窗右上角一颗冬青霜果；底部弹层与日历年月胶囊旁也各添了点缀；关闭圣诞外观时，界面与原来完全一样\n'
    '· 圣诞外观更好找了：在「我的 → 外观设置」里就有「圣诞外观」入口；1 月 6 日之后开着时，那一行会提示「圣诞季已过，可随时关闭」，不会替您自动关掉\n'
    '· 省电模式、系统关闭动画或应用退到后台时，雪花会自动停下，回来再接着飘；拖动底部导航时只暂停光晕，雪花照常落\n'
    '\n'
        'v0.14.28\n'
    '· 桌面小组件月历分清月份：上个月、下个月那几格整体再淡一档 —— 日期变灰之外，班次胶囊也一起变淡、简称字改灰，本月保持原样，一眼就能看出哪几格属于本月\n'
    '\n'
        'v0.14.27\n'
    '· 排班名称更好懂了：原来的「主方案 / 叠加排班表」统一改称「主排班 / 附加排班」，临时加的班叫「临时班次」；排班管理里的「显示名称」「显示颜色」一眼就明白，日历筛选与批量调班也跟着改名\n'
    '· 附加排班管理行重新排版：窄屏下日期范围与上下移按钮自动换到第二行，字号放大或小窗里不再挤成一团\n'
    '· 闹钟页自适应：「未来 30 天」没有班次闹钟时，上半屏不再空一大块，自定义闹钟紧跟在提示下方；两边都有内容时仍各占一半独立滚动\n'
    '\n'
        'v0.14.26\n'
    '· 修：已有 3 张叠加排班表时用组合模板新建排班，之前会悄悄留下一两套没挂上叠加的「未使用」排班且没有任何提示；现在会在建任何东西之前先拦下并说明现有几套、模板还需几套，腾出名额再试即可，原有排班一条不动\n'
    '· 顺带：组合模板恢复的叠加排班表现在排在现有叠加表后面，不会打乱已有的先后顺序\n'
    '\n'
        'v0.14.25\n'
    '· 叠加排班最后的收尾：新增「临时加一班」—— 在日历选中某一天，点班次行或单日改班入口就能临时加一班，不用归属任何排班方案或周期；可设名称、起止时间、颜色、是否夜班与上下班提醒，当天和主方案、叠加表一起生效，卡上点它可随时改或删\n'
    '· 「我的模板」现在可以把当前方案的叠加排班表一起存下来：用这套模板新建排班时，主方案与各张叠加表（名称、颜色、结构与启用状态）会一起恢复；叠加表的生效日期范围不随模板保存，建好后按需再设\n'
    '· 顺手修的：叠加排班表编辑页里「标识色」的取色弹窗标题现在正确显示「标识色」，不再写通用的「班次颜色」\n'
    '\n'
        'v0.14.24\n'
    '· 叠加排班二期补齐：请假、加班与调班备注现在按方案各自记录 —— 有叠加表时，信息卡里每一轨显示各自那一套，点哪一轨就只改那套方案；整天请假也只压那一轨的班次闹钟\n'
    '· 「未来 30 天」里叠加轨的每一条闹钟都有独立开关，同一天可以只关其中一轨；叠加排班表可改绑方案、上下移动调整先后顺序\n'
    '· 日历顶栏可「只看某层」：把某一层暂时隐起来只是视图筛选，不改数据也不动闹钟\n'
    '· 长按拖选批量调班时可选择改主方案还是某条叠加层；所选日期里叠加表没生效、或叠加与主方案是同一套时，会直接提示原因\n'
    '· 统计页有叠加表时可切换统计范围（全部 / 主方案 / 某条叠加）；导出的 CSV 每条轨一行，多一列「方案/来源」\n'
    '· 「按班次」的闹钟与重复待办现在能精确选「方案 · 班次」；旧规则里只写了班次名的仍按同名匹配全部方案\n'
    '\n'
    ;

const String _changelogEn =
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
            'v0.14.32\n'
    '· The snow trim on the calendar month pill is redrawn: the snow eave follows the pill outline and stays inside its rounded corners, with soft drips, a contact shadow, holly berries and twin bells tucked into the top band; dialog, sheet, info card and page-top eaves get the same tapered snow lip\n'
    '· The corner ornament on the Me and Alarm pages is now a proper little Christmas tree - three frosted pine tiers, four red berries, a golden trunk, a snow drift, a tiny gift and a topper star; on the Alarm page it moves under the snow eave on the right\n'
    '· Turning on the Christmas look now plays a full winter-night stage: aurora and stars, snowy hills, two decorated Christmas trees, a small pine, gifts and a snowman rising out of the snow, plus falling snow across the screen; the 12·25 gold pill now sits right above the card\n'
    '· The bottom nav snow now spans the whole capsule, tapers into its rounded ends and sits beneath the slider and liquid lens - the slider is always on top; the old lens squeeze and dispersion on ornaments is removed\n'
    '\n'
            'v0.14.31\n'
    '· The calendar info card gets a Christmas border: a snow eave on top, a snow line below, holly berries in the corners, pine sprigs with baubles, bells and gift boxes along the sides, a star and warm lights - drawn only in the padding, so the card height and content stay exactly the same (the compact card in small windows too)\n'
    '· The Alarm, To-do and Me pages join in: a snow eave at the top of each page and a pine-and-bells cluster beside the title; the next-alarm line on Alarm opens with a little golden bell, empty lists sit under a ribboned wreath (hidden in very small windows); the Recurring to-dos pill wears a snow cap, the new-item button gets a Santa hat resting on its corner, the empty to-do page shows a wreath, and the Appearance card on Me gets a snow-eave and holly trim\n'
    '· The Merry Christmas card on the Supporter page is now a 264-tall night scene: the frost look shows a lit-window cabin, two lampposts, a decorated tree and gift boxes; the festive look a snowman in a Santa hat beside a gold-ribboned tree; the playful look a glass snow globe with a tree inside and a candy cane - snow falls inside the card and a gold 12·25 pill sits top right\n'
    '· Turning the Christmas look on now plays a 2.6-second celebration: six fireworks in staggered bursts, a bouncy Merry Christmas card, a burst of snow and gold dust and confetti; it never blocks taps and is skipped when system animations are turned off\n'
    '\n'
            'v0.14.30\n'
    '· Snowflakes no longer blur into blobs: they now use crisp three-tile sprites - six-armed crystals, six-point stars and small dots - the mid and near flakes slowly rotate, and the snow is brighter and clearer\n'
    '· Christmas ornaments are bigger and fuller: dialogs and bottom sheets get a full decorative frame - pine boughs and a snow eave along the top, hanging golden bells, holly with red berries, baubles, stars, warm lights and a small gift box at the bottom left, plus a snow line along the bottom; the bottom nav wears a wider snow cap with a cluster of bells and pine at each end; the calendar month pill gets a snow crest, holly and twin bells\n'
    '· Ornaments now use Christmas red and pine green: red berries, gift boxes, bows and pine sprigs bring the festive feel, while still drawing only in the border padding so they never cover titles, buttons, handles or icon labels\n'
    '· Bottom navigation ornaments join the liquid glass: as you drag or switch pages, the lens edge squeezes and lifts the snow cap and end clusters just like the icons, with warm and cool dispersion plus a highlight, then settles back when you stop\n'
    '\n'
            'v0.14.29\n'
    '· Falling snow in the Christmas look is now smooth: it runs every frame, separate from the background glow timer, with three depth layers and a gentle sway instead of stepping in jumps\n'
    '· The Christmas look gains small ornaments: a snow cap and a pine sprig with a bell on the bottom nav capsule, holly berries in the top-right corner of dialogs, and small sprigs on bottom sheets and beside the calendar month pill; with the Christmas look off, the app is exactly as before\n'
    '· Easier to find the Christmas look: it now has its own entry in Me > Appearance settings; after January 6, while it is on, that row notes that Christmas is over and you can turn it off anytime - it is never switched off for you\n'
    '· Snow pauses automatically in battery saver, when system animations are disabled, or while the app is in the background, and resumes when you come back; dragging the bottom navigation only pauses the glow, not the snow\n'
    '\n'
            'v0.14.28\n'
    '· Home widget month view: days from the previous and next months now fade as a whole - the shift pills fade and their labels turn grey along with the grey date numbers, while the current month stays crisp, so the month boundaries are clear at a glance\n'
    '\n'
            'v0.14.27\n'
    '· Clearer schedule names: Main / overlay schedules are now Main schedule / Additional schedules, and a one-off shift is a Manual shift; the overlay editor labels are Display name and Display colour, and the calendar filters and batch-adjust picker follow the same wording\n'
    '· Overlay schedule rows have a new responsive layout: on narrow screens the date range and reorder arrows move to a second line, so they no longer crowd together with large fonts or in small windows\n'
    '· The alarm page now adapts: when the upcoming 30-day shift alarms list is empty, custom alarms move up right below the notice instead of being pushed down by a large empty half-screen; when both lists have content they still split the screen and scroll independently\n'
    '\n'
            'v0.14.26\n'
    '· Fix: creating a schedule from a combo template when 3 overlay schedules already exist could silently leave one or two unused schedule entries with no overlays attached and no message; now it stops before writing anything and explains how many overlays exist and how many the template needs, so free a slot and try again - existing schedules stay untouched\n'
    '· Also: overlays restored by a combo template are now appended after existing overlays, keeping your current order intact\n'
    '\n'
            'v0.14.25\n'
    '· Overlay schedules are now complete with a one-off shift: on a selected day, tap the shift row or the single-day adjust entry to add a shift just for that day, with no schedule or rotation needed; set its name, start and end times, colour, night flag and start/end reminders, and it takes effect alongside the main schedule and any overlays - tap it on the card to edit or delete it anytime\n'
    '· My templates can now save a schedule together with its overlay schedules: creating a schedule from that template restores the main schedule and each overlay (name, colour, structure and enabled state); overlay date ranges are not stored in the template and can be set after creation\n'
    '· Fixed: the colour picker title opened from the overlay schedule editor now reads Accent colour instead of the generic Shift colour\n'
    '\n'
            'v0.14.24\n'
    '· Overlay schedules, part two: leave, overtime and schedule notes are now stored per schedule - with overlays active, each lane on the info card shows its own record and tapping a lane edits only that schedule; a full-day leave suppresses only that lane\'s shift alarms\n'
    '· In the 30-day preview, each overlay lane alarm has its own switch, so you can turn off one lane without affecting the other; overlays can be rebound to another schedule and reordered up or down\n'
    '· The calendar top bar adds an Only this layer view filter: hiding a layer changes the view only, never data or alarms\n'
    '· Long-press drag to batch-adjust days now asks which layer to edit (main or an overlay) and explains when the selected dates are outside that overlay\'s range or point at the same schedule as the main one\n'
    '· With overlays active, stats can be scoped to All, Main or a single overlay; CSV export writes one row per lane and adds a Source column\n'
    '· By-shift custom alarms and recurring todos can now pick an exact schedule and shift; old rules that only name a shift still match that shift on every schedule\n'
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
