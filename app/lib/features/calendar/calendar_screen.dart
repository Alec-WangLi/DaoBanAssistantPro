import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_icons.dart';
import '../../core/app_motion.dart';
import '../../core/clock.dart';
import '../../core/design_tokens.dart';
import '../../core/frame_notifier.dart';
import '../../core/glass/glass.dart';
import '../../core/glass/liquid_lens.dart';
import '../../core/haptics.dart';
import '../../core/holiday_sync.dart';
import '../../core/l10n.dart';
import '../../core/layout.dart';
import '../../core/theme/animated_background.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/glass_choice_chip.dart';
import '../../core/widgets/glass_loading.dart';
import '../../core/widgets/glass_pickers.dart';
import '../../core/widgets/glass_pill.dart';
import '../../core/widgets/glass_pressable.dart';
import '../../core/widgets/glass_snackbar.dart';
import '../../core/widgets/hit_target.dart';
import '../../core/widgets/seasonal_ornament.dart';
import '../../data/app_repository.dart';
import '../../domain/day_extra.dart';
import '../../domain/day_leave_display.dart';
import '../../domain/day_summary.dart';
import '../../domain/lunar_info.dart';
import '../../domain/piece_work.dart';
import '../../domain/salary_config.dart';
import '../../domain/schedule_chain.dart';
import '../../domain/shift_rotation.dart';
import '../../domain/shift_stats.dart';
import '../../state/app_settings.dart';
import '../alarm/alarm_service.dart';
import '../salary/salary_sheets.dart';
import '../stats/stats_screen.dart';
import '../widget/widget_service.dart';
import 'calendar_lane_view.dart';
import 'calendar_lens.dart';
import 'calendar_range_band.dart';
import 'day_extra_sheet.dart';
import 'info_card_metrics.dart';
import 'lens_warp_scope.dart';
import 'manual_shift_dialog.dart';
import 'range_band.dart';
import 'shift_override_picker.dart';

/// 月历主界面：简约灰白背景 + 磨砂卡片日期格 + 农历 + 可拖拽玻璃选择块 + 底部信息卡。
/// 一行文字在给定样式与缩放下的**自然行高**。
///
/// 信息卡那行班次用它把行高钉死：外面套的那层 `FittedBox` 会连高度一起缩，
/// 于是「三条闹钟」那天的一行会比「一条」那天矮几 dp —— 而卡片高度**不许**
/// 跟着当天内容变（`calendar_screen_test.dart` 那条用例盯着）。
///
/// 与 `info_card_metrics.dart` 量同一行用的是同一个办法（同一个样式、同一串
/// 占位文字），两处必须同源。
double _oneLineHeight(BuildContext context, TextStyle style) {
  // **必须 `merge` 环境样式，不能只抄字体族。**
  //
  // `info_card_metrics.dart` 的 `_Measure.text` 用的是 `def.style.merge(style)` ——
  // 于是行高里带着环境那层的 `height`（Material 的 1.43）。只抄 family 的话量出来
  // 会矮 7dp，而卡片高度正是拿它钉的：卡片比内容高出 7dp，白占网格，
  // `calendar_screen_test.dart` 那条用例当场就红（v0.11.12 栽过一次）。
  final def = DefaultTextStyle.of(context);
  final painter = TextPainter(
    // i18n-ignore: 量行高的占位串，不画到屏幕上（与 info_card_metrics 同一行高口径）
    text: TextSpan(text: '班次', style: def.style.merge(style)),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  return painter.height;
}

/// 量一段文字在给定样式与缩放下的宽度。
///
/// 顶栏那个「一行放不放得下」的判据用它（见 `_oneRowFits`）—— 与
/// `schedule_editor_screen.dart` 里那个私有的同款；两边各自私有，不为一个十行的
/// 小函数开一个共享件。
double _textWidth(String text, TextStyle style, TextScaler scaler) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();
  return painter.width;
}

/// 那枚块**这一帧**的状态：在哪、多快、速度是不是「活的」。
///
/// 存在的理由：这三个值原来住在整页的 `State` 里，每帧 `setState` ⇒ **整页重建**
/// （实测 436 个 widget/帧，而标准档同场景 6 个）。搬进 `FrameNotifier` 之后，
/// 重建范围只剩「那枚块那一层」与「被挤的那几格」。
@immutable
class BlockFrame {
  const BlockFrame({
    required this.pos,
    required this.velocity,
    required this.live,
  });

  /// 块左上角（格层坐标）。
  final Offset pos;

  /// 速度（px/s，逻辑像素）。二维都认。
  final Offset velocity;

  /// 这一帧的速度有没有来源：手指在拖，或者块自己在滑行。
  ///
  /// 与从前 `velocityLive: _dragActive || _flying` 同一个判据 —— 松手之后父层
  /// **不归零**（留给透镜自己衰减），所以这个标志还得管住「别把陈旧的反复灌回来」。
  final bool live;

  /// `publish` 靠 `==` 挡掉重复写：拖动中同一帧被重建两次是常态。
  @override
  bool operator ==(Object other) =>
      other is BlockFrame &&
      other.pos == pos &&
      other.velocity == velocity &&
      other.live == live;

  @override
  int get hashCode => Object.hash(pos, velocity, live);
}

/// 跨层批量调整时的目标层选项：主方案（overlay == null）或某条叠加。
class _LaneTarget {
  const _LaneTarget({required this.overlay});

  final ScheduleOverlay? overlay;

  String get label =>
      overlay == null ? L10n.lanePickPrimary : overlay!.displayLabel;
}

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen>
    with SingleTickerProviderStateMixin {
  static const _hPad = 12.0; // 网格左右留白
  static const _weekdayH = 26.0; // 周标题行高
  static const _cellInset = AppTokens.gapHair; // 格子/玻璃块统一内缩

  /// 信息卡外层的内边距：顶部 8，底部给悬浮导航胶囊让位 96（胶囊 64 + 32 余量）。
  ///
  /// 竖屏版式要拿它算「卡片最多能有多高」（见 `build` 里的 `cardBudget`），
  /// 两处必须同源 —— 只改 `_infoCard` 的 padding 而不改预算，网格会多/少让高度。
  static const _kInfoCardTopPad = 8.0;
  // design-tokens-ignore: 信息卡让位高度（底栏 96 / 短屏 76），是预算不是间距
  static const _kInfoCardBottomInset = 96.0;

  /// 被「网格优先」压住时，卡片至少还要有这多高，否则不做截断（退回网格滚动）。
  /// 120 是「日期行 + 农历 + 班次行」三段的量级 —— 再矮就只剩一行字了。
  static const _kMinInfoCardHeight = 120.0;

  /// 格子卡片与选中块的圆角：**必须同源**。
  ///
  /// 选中块就盖在同一格上（同 inset、同尺寸），圆角差一档，四个角就会露出底下
  /// 的卡片。v0.7.3 真机实测正是如此：块是 `radiusL`(22)、卡片是 `radiusM`(16)，
  /// 四个角各露出一条约 4dp 的月牙，看起来就是「滑块没把格子盖住」。
  ///
  /// 两处都从这一个来源取，`calendar_screen_test` 里另有一条用例钉着两者相等
  /// —— 光靠自觉，这两个数迟早还会各走各的。
  static BorderRadius get _cellRadius =>
      BorderRadius.circular(AppTokens.radiusM);

  /// 这一页光晕背景的强度（`FlowingBackground.intensity`）。
  ///
  /// 响铃界面用满 1.0 —— 那是它的主角、只出现几秒。日历页是天天停留的一页，而且
  /// **大半被 92% 不透明的格子盖住**（浅色下格底是 `Colors.white` 0.92），光晕主要
  /// 从三处透出来：格子之间的缝、网格四周的留白、以及**信息卡那块真正的磨砂**
  /// （它是全页最大的一片 `BackdropFilter`）。深色下格底只有 6% 白，光晕透得更足，
  /// 所以同一档强度在深色里本来就更明显 —— 这也是它先按浅色调、再回来看深色的原因。
  static const double _bgIntensity = 0.65;

  late DateTime _month; // 显示月的 1 号
  late DateTime _selected; // 选中的日期（默认今天）

  /// 日历 / 信息卡的**只读视图筛选**：全部层 / 主方案 / 某条叠加。
  /// 只影响看什么，不写库、不改闹钟、不改启用状态。
  LaneViewFilter _laneFilter = LaneViewFilter.all;

  /// 当前筛选；若选中的叠加已被删 / 关掉，退回「全部层」。
  LaneViewFilter _effectiveLaneFilter(ScheduleChain? chain) {
    if (!_laneFilter.isOverlay || chain == null) return _laneFilter;
    final exists = chain.overlays
        .any((o) => o.enabled && o.id == _laneFilter.overlayId);
    return exists ? _laneFilter : LaneViewFilter.all;
  }

  bool _pressed = false; // 按下膨胀
  bool _dragActive = false; // 拖拽中（跟手，无过渡）
  double _visualCol = 0; // 选中块视觉列（连续小数，拖动时用）
  double _visualRow = 0; // 选中块视觉行（连续小数，拖动时用）
  double _grabCol = 0; // 手指相对选中块左缘的抓取偏移（列）
  double _grabRow = 0; // 手指相对选中块上缘的抓取偏移（行）

  /// 选中块的拖动速度（px/s，逻辑像素）—— 帧间差分 ÷ 真实帧间隔（`lensVelocityStep`，
  /// 一处实现、带低通）。**只有液态档那枚块读它**：标准档那枚是等比放大，不吃速度。
  double _vx = 0;
  double _vy = 0;

  /// 上一帧的帧戳与「那一帧块在哪一格」。`null` = 这一段拖动还没量过速度。
  Duration? _lastFrameStamp;
  double _lastVelCol = 0;
  double _lastVelRow = 0;

  // ── 滑行：点日期 / 点「今天」那一下，那枚块**自己飞过去**（只有液态档）──────
  //
  // 为什么位置要由我们自己算：`AnimatedPositioned` 走的时候我们**看不到中间位置**，
  // 于是 ① 速度恒为 0（形变与彩边都不发生）② 挤压场一直盯着**终点那一格**（块飞过的
  // 格子一点反应都没有）。位置一旦由我们算，速度、挤压场、以及画出来的那一帧就是
  // 同一个数推出来的 —— 用户 2026-10-01 说的「返回的动画还是以前那种效果」就是它。
  //
  // 标准档**一个字节都不走这条路**：那里 `lensCenter` 是 null、速度也没人消费，跑起来
  // 只是白付每帧重建 —— 那棵树仍旧由 `AnimatedPositioned` 自己走（逐像素不变）。
  Ticker? _ticker;
  bool _flying = false;

  /// 这一帧那枚块在哪儿（格子层坐标，与 `blockLeft/blockTop` 同一套）。
  /// 拖动中它就是手指的位置，滑行中它是算出来的中间位置。
  Offset _flightPos = Offset.zero;
  Offset? _flightFrom; // 这一趟的起点（null = 没有在跑的滑行）
  Offset? _flightTarget; // 上一次摆过的目标（null = 块不在树上）

  /// 滑行速度的换算要用格子尺寸，而那两个数只在 build 里算得出来 —— 起跑那一帧
  /// 存下来（中途换窗口大小会差一档，那也是下一帧就自愈的事）。
  double _flightCellW = 1;
  double _flightCellH = 1;

  /// 这一趟滑行已经走了多久。**自己累加，不拿 ticker 的 `elapsed`** —— 那个基准是
  /// ticker 自己的（停掉再开会不会归零不在我们手上），而这里只要帧间隔。
  Duration _flightElapsed = Duration.zero;
  Duration? _lastFlightStamp;

  /// 滑行的曲线与时长 —— **与标准档那棵树完全同一套**（`AnimatedPositioned` 用的
  /// 就是这两个数），这样两档飞得一样快、一样刹车。
  static const Curve _blockSlideCurve = AppMotion.curveEnter;
  static const Duration _blockSlideDuration = AppMotion.durMed;

  /// 长按拖选：起点与当前终点（null = 不在范围选择态）。
  DateTime? _rangeAnchor;
  DateTime? _rangeFocus;

  /// 多选态那枚带子**这一帧淌到了哪儿**（格坐标，含鼓出）。
  ///
  /// 挤字的场要用它，而场必须跟着**淌着的那一点**走：停在「末端吸附到的那一格」的
  /// 中心等于不挤（那一格的 `t` 恒为 0）。带子每帧把位置回调上来（`onTipPos`）。
  double? _rangeTipPos;

  /// 底栏信息卡高度的**上一次**计算结果。
  ///
  /// 高度只跟「月份 / 排班 / 宽度 / 语言 / 系统字号」有关，跟选中哪天无关 ——
  /// 这正是它不随点日期抖动的原因。而这几样在一次拖动里都不会变，所以量一次
  /// 缓存住即可：`_dayRows` 每帧都重建，量一次要排三十来个 `TextPainter`。
  /// 只留一条（同时只会显示一个月的卡片），键变了就重量。
  String? _cardMetricsKey;
  InfoCardMetrics? _cardMetrics;

  /// 本月里有没有**未完成**的待办。
  ///
  /// 信息卡日期行上的「N 项待办」徽章只在有待办的日子画，而卡片是定高的 ——
  /// 高度必须按**月**预留（有一天可能有就留），按天算的话点一天高度变一次，
  /// 上面的网格跟着抖。
  ///
  /// ⚠️ **`ref.watch` 就在这一句里，而它必须每次 build 都跑到** —— 别把它挪进
  /// 「缓存命中就提前返回」的那条路（那等于勾一条待办时这一页不再重建，徽章停住）。
  /// 这也是它**不进 [_factsFor]** 的原因之一（另一个原因是它依赖**数据**，
  /// 而 [_factsFor] 的键只跟方案与月份有关）。
  bool get _monthHasPendingTodos {
    final events = ref.watch(eventsProvider).valueOrNull;
    if (events == null) return false;
    // `e.date` 是 `dateOnly` 存的 UTC 纯日期，年月日与本地日期一致，直接取用。
    return events.any((e) =>
        !e.isCompleted &&
        e.date.year == _month.year &&
        e.date.month == _month.month);
  }

  /// 本月里有没有被**按天调整过**的日子。
  ///
  /// 与 `_monthHasPendingTodos` 一样**每次重建现算**（不进 [_factsFor] 那份缓存）：
  /// 它依赖按天覆盖，而 `chain.cacheKey` **不含覆盖**（那个指纹只覆盖「会影响信息卡
  /// 高度的方案特征」—— 见 `schedule_chain.dart` 的 `_sourceKey`）。把它关进缓存，
  /// 「已调班」胶囊那点高度就再也不会留出来（缓存键不变 ⇒ 永远不重量）。
  bool _monthHasOverrideHint(ScheduleChain? chain) =>
      chain?.monthHasOverrideHint(_month) ?? false;

  /// 本月里有没有被**按天调整过**的日子。
  ///
  /// 与 `_monthHasPendingTodos` 同一个道理：班次行尾巴上的「已调班」胶囊只在被
  /// 改过的那天画，而信息卡是定高的 —— 高度必须按**月**预留（这个月有被调过就
  /// 留），按天算的话点一天高度变一次，上面的网格跟着抖。
  ///
  /// 判定挪进 `ScheduleChain.monthHasOverrideHint`：跨时段的一个月里被改过的那天
  /// 可能归**另一套**方案，得逐天问「那天归哪套」—— 那正是链才知道的事。
  /// 这一帧「挤压场的中心」—— 42 格那层读它（`LensWarpScope`）。
  ///
  /// ⚠️ **只许从 [_publishFrame] 写**：帧间（`Ticker` / 指针 / 带子回调）用
  /// `publish`，帧内（`_gridBody` 里那个 `LayoutBuilder` 跑在**布局阶段**）必须
  /// `silent: true` —— 在那里通知会当场抛「setState() called during build」，
  /// 而静默写照样能在同一帧被读到（读的人每帧现读，见 `FrameBuilder`）。
  final FrameNotifier<Offset?> _lensCenter = FrameNotifier<Offset?>(null);

  /// 「此刻有东西在动」：拖动 / 滑行 / 多选拖选。
  ///
  /// 光晕拿它暂停（见 `FlowingBackground.pauseWhen`）—— 那些交互本来每帧都在画，
  /// 而光晕每 340ms 插进来一帧就是一次固定掉帧。
  ///
  /// ⚠️ **判据是「这一帧有没有东西在产出」，不是「手指按着」。** [_publishFrame]
  /// 只在真有运动源推帧时才被调用：滑行的 tick、拖动中**有位移**的指针事件、
  /// 带子末端在淌、以及换月时那个每帧重建整页的 `AnimatedSwitcher`。
  /// **手指按住不动时谁都不调它**，而那时屏幕上没有任何东西在变 —— 把光晕也冻住
  /// 是没有理由的（v0.10.21 之前判的是 `_dragActive`，按住就停，那是错的）。
  final ValueNotifier<bool> _interacting = ValueNotifier<bool>(false);

  /// 「动」的判定天然是**一帧一帧续**的：每一帧末无条件放掉，下一帧谁在动谁再置位。
  ///
  /// 于是运动源一停，光晕 340ms 后就接着走（`_t` 从没被推进过 ⇒ 恢复时不跳回）。
  /// 用 `addPostFrameCallback` 而不是 `Timer`：帧末必然跑到，而定时器会在
  /// 「已经没人动了」之后还挂着一条待处理项（widget 测试会因此报
  /// 「A Timer is still pending」）。
  bool _interactingClearScheduled = false;

  /// 这一帧有没有运动源推帧。
  bool _motionThisFrame = false;

  void _markInteracting() {
    _motionThisFrame = true;
    _syncInteracting();
    if (_interactingClearScheduled) return;
    _interactingClearScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _interactingClearScheduled = false;
      _motionThisFrame = false;
      _syncInteracting();
    });
  }

  /// 「此刻有没有东西在动」。写的是 `ValueNotifier`（监听者只起停 `Timer`、
  /// 不 `setState`），所以帧内（布局阶段）那一处也写得。
  void _syncInteracting() {
    if (!mounted) return;
    _interacting.value = _motionThisFrame;
  }

  /// 那枚块这一帧的状态（位置 / 速度 / 速度是不是活的）—— 只由 [_publishFrame] 写。
  final FrameNotifier<BlockFrame> _blockFrame =
      FrameNotifier<BlockFrame>(const BlockFrame(
          pos: Offset.zero, velocity: Offset.zero, live: false));

  /// 把这一帧的两个每帧值一起发出去。
  ///
  /// ⚠️ **两个通知源只从这一个方法出去**（各自写迟早会各说各话）。
  /// ⚠️ 调用点分两类：**帧间**（`Ticker` / 指针回调）默认通知；**帧内**
  /// （`_gridBody` 里那个 `LayoutBuilder` 跑在**布局阶段**）必须 `silent: true`
  /// —— 在那里通知会当场抛「setState() called during build」，而静默写照样能在
  /// 同一帧被读到（读的人每帧现读，见 `FrameBuilder`）。
  void _publishFrame({required Offset? center, bool silent = false}) {
    // 这一帧有东西在产出 ⇒ 把光晕停住（见 [_markInteracting] 那段说明）。
    _markInteracting();
    final BlockFrame f = BlockFrame(
      pos: _flightPos,
      velocity: Offset(_vx, _vy),
      live: _dragActive || _flying,
    );
    if (silent) {
      _lensCenter.publishSilently(center);
      _blockFrame.publishSilently(f);
    } else {
      _lensCenter.publish(center);
      _blockFrame.publish(f);
    }
  }

  /// 底栏信息卡该多高、以及本月每一天各自的内容高度（见 `info_card_metrics.dart`）。
  InfoCardMetrics _cardMetricsFor(BuildContext context, ScheduleChain? chain,
      double cardOuterWidth, LaneViewFilter filter) {
    final bool hasTodoHint = _monthHasPendingTodos;
    final bool hasOverrideHint = _monthHasOverrideHint(chain);
    final extras = ref.read(dayExtrasProvider).valueOrNull ??
        const <int, Map<int, DayExtra>>{};
    final dayNotes =
        ref.read(dayNotesProvider).valueOrNull ?? const <int, Map<int, String>>{};
    final key = [
      _month.year,
      _month.month,
      cardOuterWidth.toStringAsFixed(1),
      L10n.isEn,
      // 系统字号：`TextScaler` 可能是非线性的，拿某一档的实际缩放当代表值。
      MediaQuery.textScalerOf(context).scale(14).toStringAsFixed(3),
      // **整条链**的指纹：哪几套方案、各自的时段与内容（组名、班次简称、是否
      // 空白表）。少了它，跨时段时会拿到上一条链算出来的高度 —— 而卡片装不下时
      // **只在卡内静默滚动**（末行被裁掉，没有任何报错）。
      chain?.cacheKey ?? '-',
      // 有待办的那天日期行要多留一点（徽章比日期字高），按月参与。
      hasTodoHint,
      // 这个月有被按天调过的日子时，班次行要给「已调班」胶囊留高度，也按月。
      hasOverrideHint,
      // 请假 / 加班 / 备注会多占行（见 `info_card_metrics` 那两段）—— 记录变了
      // 高度就得重量，否则卡片会按旧高度渲染、备注被底边裁掉。
      _extrasSignature(extras),
      // 调班备注同理：它也是一行、也参与定高。
      _dayNotesSignature(dayNotes),
      // 视图筛选改变可见轨道数，也影响行数 / 高度。
      filter.key,
      // 法定节假日数据更新后会清农历缓存并 bump revision（`HolidaySync`）。
      // 高度模型逐日量 `lunarOf`，节假日在不在直接决定信息卡有没有徽章那一行 ——
      // 不把 revision 放进键里，更新完界面重建了、卡片高度却还是旧缓存算的，
      // 徽章会被底边裁掉（D3）。
      holidayDataRevision.value,
    ].join('|');
    if (key == _cardMetricsKey && _cardMetrics != null) return _cardMetrics!;
    final m = measureBottomInfoCardHeight(
      context: context,
      cardOuterWidth: cardOuterWidth,
      chain: chain,
      month: _month,
      hasTodoHint: hasTodoHint,
      hasOverrideHint: hasOverrideHint,
      extras: extras,
      dayNotes: dayNotes,
      laneFilter: filter,
    );
    _cardMetricsKey = key;
    _cardMetrics = m;
    return m;
  }

  /// 本月日级记录（请假 / 加班 / 类型 / 备注）的指纹，参与卡片高度的缓存键。
  String _extrasSignature(DayExtrasByDay extras) {
    final b = StringBuffer();
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    for (var d = 1; d <= days; d++) {
      final lanes = extras[dayNumber(DateTime(_month.year, _month.month, d))];
      if (lanes == null || lanes.isEmpty) continue;
      final ids = lanes.keys.toList()..sort();
      for (final sid in ids) {
        final e = lanes[sid]!;
        b.write('$d:$sid:${e.leaveMinutes},${e.overtimeMinutes},'
            '${e.leaveKind ?? ''},${e.leaveNote ?? ''},${e.overtimeNote ?? ''};');
      }
    }
    return b.toString();
  }

  /// 本月调班备注的指纹，与 [_extrasSignature] 同一个用途。
  ///
  /// 只把**这个月里真有备注的那几天**串进来：备注是全库一张表，拿整张表的哈希当
  /// 缓存键的话，别处加一条备注也会让本月卡片重量一次（重量不便宜）。
  String _dayNotesSignature(DayNotesByDay notes) {
    final b = StringBuffer();
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    for (var d = 1; d <= days; d++) {
      final lanes = notes[dayNumber(DateTime(_month.year, _month.month, d))];
      if (lanes == null || lanes.isEmpty) continue;
      final ids = lanes.keys.toList()..sort();
      for (final sid in ids) {
        final n = lanes[sid];
        if (n == null || n.isEmpty) continue;
        b.write('$d:$sid:$n;');
      }
    }
    return b.toString();
  }

  /// 信息卡最后那行「本月 早12 · 午8 · 夜8 · 休6」：**整个月**各上几天什么班。
  ///
  /// 数整月而不是数到今天为止 —— 于是同一月里每天这一行完全一样、量出来的高度也
  /// 一样，判定它画不画的时候不必按天重量。班次用 `shortLabel`（日历格子里那个
  /// 一到两个字的简称：早 / 午 / 夜 / 休，英文是 M / A / N / O），一行放得下；
  /// 班次多的排班会折到第二行，折行的高度也照量（见 `measureInfoCardLine`）。
  ///
  /// 实现在 `domain/day_summary.dart` 的 [monthTallyFor] —— 桌面小组件的今日卡
  /// 要用**同一份**（那边按月查，见 `widget_snapshot.dart`）。

  @override
  void initState() {
    super.initState();
    final n = appNow();
    _month = DateTime(n.year, n.month, 1);
    _selected = dateOnly(n);
    WidgetService.widgetLaunchRequested.addListener(_onWidgetLaunchRequested);
    // 法定节假日数据在后台更新完成时（`HolidaySync` 会 bump 它）：农历缓存已经
    // 被清掉，这里只要重建一遍，格子颜色 / 「班」标记 / 信息卡徽章就都跟上。
    holidayDataRevision.addListener(_onHolidayDataChanged);
    // 冷启动 / 小组件点击时本页尚未挂载（HomeShell 先 `jumpToPage(0)`、下一帧才建出
    // 本页）：那一刻的通知没人接，值会滞留在 notifier 上。这里补一次同步读取，
    // 把「已经落在 notifier 里的跳转意图」落到网格上 —— 否则热启动从别的 tab 切回
    // 日历时选中的还是今天。**不走 `_onWidgetLaunchRequested`**：那里 `setState` 在
    // `initState` 里是多余的（首帧本来就要 build），直接赋值即可。
    final pending = WidgetService.widgetLaunchRequested.value;
    if (pending != null) {
      WidgetService.widgetLaunchRequested.value = null;
      _month = DateTime(pending.year, pending.month, 1);
      _selected = dateOnly(pending);
    }
  }

  @override
  void dispose() {
    WidgetService.widgetLaunchRequested.removeListener(_onWidgetLaunchRequested);
    holidayDataRevision.removeListener(_onHolidayDataChanged);
    _lensCenter.dispose();
    _blockFrame.dispose();
    _interacting.dispose();
    _ticker?.dispose();
    super.dispose();
  }

  /// 后台把法定节假日表换掉了（一年一两次）：`LunarInfo` 缓存已被清，这里重建
  /// 一次就够 —— 格子颜色、「班」标记、信息卡上的法定节假日徽章全都读它。
  /// 信息卡高度的缓存键含 `holidayDataRevision`（见 [_cardMetricsFor]），
  /// 重建时会自动重新按新表量一次。
  void _onHolidayDataChanged() {
    if (mounted) setState(() {});
  }

  /// 用户在桌面小组件上点了某一天。
  ///
  /// 消费完由**这里**把 notifier 置回 null（不是 HomeShell）—— HomeShell 只负责
  /// 切到日历页，切完还得有人把日期落到网格上。置回会再触发一次监听，
  /// 靠开头那句「值为 null 就返回」兜住，不会递归。
  void _onWidgetLaunchRequested() {
    final d = WidgetService.widgetLaunchRequested.value;
    if (d == null) return;
    WidgetService.widgetLaunchRequested.value = null;
    if (!mounted) return;
    setState(() {
      _month = DateTime(d.year, d.month, 1);
      _selected = dateOnly(d);
    });
  }

  /// 换月动画的方向：`+1` 往后的月份、`-1` 往前的月份。
  ///
  /// 换月动画要「往哪翻就从哪边进来」，所以方向不能写死。`_today` 与月份选择器
  /// 可能一次跳好几个月，一律按实际前后关系定，不按点了哪个键。
  int _monthRoll = 1;

  /// 换月都要走这里：定方向 + 换月。月份没变就什么都不做（`_today` 在本月内点
  /// 一下不该触发一次动画）。
  ///
  /// **触觉也挂在这一处**（2026-11-11 用户点名要的「翻月一记」）：‹ › 箭头与
  /// 月份选择器都汇到这里，一次翻月恰好一记 `select()`。月份选择器里原来自己
  /// 那记**已经删掉** —— 留着就是一次操作两响（选中 → 弹层关 → 再走这里）。
  void _setMonth(DateTime m) {
    final next = DateTime(m.year, m.month, 1);
    if (next == _month) return;
    setState(() {
      _monthRoll = next.isAfter(_month) ? 1 : -1;
      _month = next;
    });
    Haptics.select();
  }

  void _prev() => _setMonth(DateTime(_month.year, _month.month - 1, 1));
  void _next() => _setMonth(DateTime(_month.year, _month.month + 1, 1));
  void _today() {
    final n = appNow();
    final today = dateOnly(n);
    final thisMonth = DateTime(n.year, n.month, 1);
    // 本月内点「今天」：月份没变、只有选中日回到今天 —— 那也是一次「选中变了」，
    // 该响；已经停在今天就什么都不响（没携带任何信息）。
    final changed = thisMonth != _month || today != _selected;
    setState(() {
      // 今天跳回本月要不要滑、往哪边滑，同样按前后关系定。
      _monthRoll = thisMonth.isAfter(_month) ? 1 : -1;
      _month = thisMonth;
      _selected = today;
    });
    if (changed) Haptics.select();
  }

  Future<void> _showMonthPicker() async {
    final picked = await showGlassMonthPicker(context, initialMonth: _month);
    if (picked != null && mounted) {
      _setMonth(picked);
    }
  }

  /// 换月那一下位移：往前翻往左走、往后翻往右走，两头都带淡入淡出。
  ///
  /// **只包「随月份变的那部分」** —— 网格，以及年月胶囊里那几个字。顶栏那几个圆形
  /// 按钮不包：它们不随月份变，跟着一起滑会显得整条顶栏在晃。
  ///
  /// 换月只有「‹ ›」和月份选择器两条路径（网格上没有横向手势，横向拖动归底栏导航），
  /// 所以这个位移不会跟任何手势打架。
  Widget _monthSlide({
    required DateTime month,
    required String tag,
    required Widget child,
  }) =>
      AnimatedSwitcher(
        duration: AppMotion.durMed,
        switchInCurve: AppMotion.curveEnter,
        switchOutCurve: AppMotion.curveExit,
        // 默认把两个孩子**居中**堆叠；5 行的月份换 6 行的月份时两者高度不同，居中
        // 会让旧的那版上下错开半行。按上沿对齐才是「一页换一页」。
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topLeft,
          children: [...previous, if (current != null) current],
        ),
        transitionBuilder: (child, animation) {
          // 进来的那个是当前月份（从翻页那一侧滑入），出去的是上一个月（往反方向
          // 滑走）—— 两个孩子方向相反，而 `AnimatedSwitcher` 给它们的 `animation`
          // 是同一个（一个正向、一个反向），光看 `animation` 分不出谁是谁，所以让
          // 每个孩子自己带上月份来分（[_MonthPane]）。
          final pane = child as _MonthPane;
          final dir = pane.month == month ? _monthRoll : -_monthRoll;
          // ⚠️ **换月也算「在动」**，而它得靠这一层带进来：整个转场里用的是**同一个
          // `_MonthPane` 实例**，子树不会每帧重建，所以 `_gridBody` 里那一处
          // `_publishFrame` 只在 `setState` 那一帧跑一次、不是每帧。
          // （第一版就是这么以为的 —— 注释还写成了「换月那个每帧重建整页的
          // AnimatedSwitcher」，于是那条用例其实什么都没验：换月动画 220ms
          // 比光晕一步的 340ms 还短，即使完全不暂停也看不出差别。最终审查抓出来的。）
          return _MonthRollWatcher(
            animation: animation,
            onFrame: _markInteracting,
            child: FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                // 位移只要一小段（卡片宽度的 6%），其余观感交给淡入淡出 —— 整屏
                // 宽度那种滑法在月历上太闹。
                begin: Offset(0.06 * dir, 0),
                end: Offset.zero,
              ).animate(animation),
              // 重绘边界：转场里两页网格的内容**不变**，只是被平移 + 淡入淡出。
              // 不设边界的话，每一帧都要把两页共 84 个格子重新录一遍 —— 120Hz 上
              // 单帧预算只有 8.33ms，2026-11-30 真机基线实测换月有 46.7% 的帧
              // 只跑到 60fps（小米 120Hz / Android 17）。加了边界，录制只在切换
              // 那一帧发生一次，之后每帧只改图层的变换与透明度。
              //
              // key 带月份：转场里新旧两页同时在树上，共用 key 会撞。
              child: RepaintBoundary(
                key: ValueKey(
                    'month-boundary-$tag-${pane.month.year}-${pane.month.month}'),
                child: child,
              ),
            ),
            ),
          );
        },
        child: _MonthPane(
          key: ValueKey('$tag-${month.year}-${month.month}'),
          month: month,
          child: child,
        ),
      );

  int get _leading => DateTime(_month.year, _month.month, 1).weekday - 1;
  int get _daysInMonth => DateTime(_month.year, _month.month + 1, 0).day;

  /// 本月网格占几行（含月初的空格）。
  int get _weekRows => (_leading + _daysInMonth + 6) ~/ 7;

  /// 某个日期在网格中的槽位矩形；不在本月返回 null。
  ///
  /// 多选态那条水带也用它 —— 它要的是「会动的那一头在哪一格」。
  Rect? _cellRect(DateTime date, double cellW, double cellH) {
    final first = DateTime(_month.year, _month.month, 1);
    final index = daysBetween(first, date) + _leading;
    if (index < _leading || index >= _leading + _daysInMonth) return null;
    final row = index ~/ 7;
    final col = index % 7;
    return Rect.fromLTWH(
        _hPad + col * cellW, _weekdayH + row * cellH, cellW, cellH);
  }

  Rect? _selectedRect(double cellW, double cellH) =>
      _cellRect(_selected, cellW, cellH);

  /// 手指位置 → 那一格的日期（越界 / 空格 / 不是本月都返回 null）。
  DateTime? _dateFromPosition(Offset pos, double cellW, double cellH) {
    final col = ((pos.dx - _hPad) / cellW).floor();
    final row = ((pos.dy - _weekdayH) / cellH).floor();
    if (col < 0 || col > 6 || row < 0) return null;
    final index = row * 7 + col;
    if (index < _leading) return null;
    final day = index - _leading + 1;
    if (day < 1 || day > _daysInMonth) return null;
    return DateTime(_month.year, _month.month, day);
  }

  /// 点按位置 → 选中日期。**只接点按**（唯一调用点是 `onTapDown`）。
  ///
  /// 滑块「拖到新的一格」不经过这里：拖拽那一路由 `onPanEnd` 吸附
  /// （走 `_nearestDateFromVisual`），触觉也在那边发。旧注释写成「2D 拖拽/点按」，
  /// 正是这种「看着也管拖拽」的措辞把触觉引到了错的落点。
  void _selectFromPosition(Offset pos, double cellW, double cellH) {
    final date = _dateFromPosition(pos, cellW, cellH);
    if (date != null && date != _selected) {
      // 与长按拖选同一口径：**吸附到的格子真的变了**才震。原地按一下不震。
      Haptics.select();
      setState(() => _selected = date);
    }
  }

  /// [date] 是否落在长按拖选的范围里（闭区间，两端谁前谁后都算）。
  bool _inSelectedRange(DateTime date) {
    final a = _rangeAnchor, b = _rangeFocus;
    if (a == null || b == null) return false;
    final lo = daysBetween(a, b) >= 0 ? a : b;
    final hi = daysBetween(a, b) >= 0 ? b : a;
    return daysBetween(lo, date) >= 0 && daysBetween(date, hi) >= 0;
  }

  /// 长按被取消时的统一收尾：滑块那套与范围态一起熄掉。
  ///
  /// 走到这儿的都是真·取消（切前台、来电）。长按赢下竞技场之后框架只把
  /// `PointerUp` 送进 `onLongPressEnd`，取消那一支只发 `onLongPressCancel` ——
  /// 不接它，那片范围淡染会一直挂在屏幕上，直到下一次长按。
  void _clearGestureState() {
    if (!_pressed &&
        !_dragActive &&
        _rangeAnchor == null &&
        _rangeFocus == null) {
      return; // 没有状态可清：不为一次无关的取消白白重建整棵网格
    }
    setState(() {
      _pressed = false;
      _dragActive = false;
      _rangeAnchor = null;
      _rangeFocus = null;
    });
  }

  /// 松手时：由选中块的连续视觉位置吸附到最近一格，返回该格日期（越界/空格返回 null）。
  DateTime? _nearestDateFromVisual() {
    final col = _visualCol.round();
    final row = _visualRow.round();
    if (col < 0 || col > 6 || row < 0) return null;
    final index = row * 7 + col;
    if (index < _leading) return null;
    final day = index - _leading + 1;
    if (day < 1 || day > _daysInMonth) return null;
    return DateTime(_month.year, _month.month, day);
  }

  /// 目标变了就起一次滑行。**在 `build` 里调** —— 目标本来就只在 build 里算得出来，
  /// 而目标没变时它一行都不做（同一帧里 build 跑几次是常态）。
  ///
  /// 用 `Ticker` 而不是 `AnimationController`：后者的 `forward()` 一调就会通知监听者，
  /// 在 build 里会撞「setState() called during build」。而这里只需要「每帧来一下」。
  void _syncBlockFlight(
      bool showBlock, Offset target, double cellW, double cellH) {
    if (!showBlock || !liquidGlassActive.value) {
      // 块不在树上 / 不是液态档：**清掉「上一次摆过哪儿」** —— 下次它再出现时
      // 直接落到位，不从上一处（很可能是另一个月的坐标）窜过来。
      _flightTarget = null;
      _stopFlight();
      return;
    }
    _flightCellW = cellW;
    _flightCellH = cellH;
    if (_dragActive) {
      // 拖动中位置由手指给（1:1 跟手），滑行让位。**这一条要在「目标没变」之前**：
      // 用户可能在那枚块还在飞的时候一把按住它（`onPanStart` 的目标恰好就是
      // `_selected` 那一格、与飞行的终点相同），那种帧不能当成「没变化」放过去。
      _stopFlight();
      _flightTarget = target;
      _flightPos = target;
      return;
    }
    if (_flightTarget == target) {
      // 目标没变（滑行途中每一帧都走到这里 —— 已经在飞了就别重起）。
      // 但**拖拽松手又吸附回同一格**时也是走到这里：`_selected` 没变、
      // 不触发「目标变了」那条路，而块还停在松手处（`_flightPos`）—— 必须
      // 从那儿滑回去（2027-01-01 用户实报：两格中间松手、滑块停在那里）。
      if (!_flying && _flightPos != target) {
        _startBlockFlight(_flightPos);
      }
      return;
    }
    final Offset? prev = _flightTarget;
    _flightTarget = target;
    if (prev == null) {
      // 头一次出现：直接落到位。**不飞** —— 「上一次的位置」是另一个月的坐标时
      // （换月之后块被藏起来又露出来）飞过去会从莫名其妙的地方窜出来。
      _stopFlight();
      _flightPos = target;
      return;
    }
    _startBlockFlight(_flightPos); // 中途被打断就从中途接着飞
  }

  /// 从 [from] 起飞、滑到当前 [_flightTarget]。`from == target` 时直接落位。
  void _startBlockFlight(Offset from) {
    if (from == _flightTarget) {
      _stopFlight();
      _flightPos = from;
      return;
    }
    _flightFrom = from;
    _flightElapsed = Duration.zero;
    _lastFlightStamp = null;
    _flying = true;
    // ⚠️ **ticker 只建一次，之后只 start / stop**（`SingleTickerProviderStateMixin`
    // 一个 State 只许 `createTicker` 一次）—— `CalendarLens` 那边踩过同一个坑。
    _ticker ??= createTicker(_onFlightTick);
    if (!_ticker!.isActive) _ticker!.start();
  }

  void _onFlightTick(Duration elapsed) {
    final Offset? from = _flightFrom;
    if (from == null) return; // 已经被停掉的余帧
    final Duration? prevStamp = _lastFlightStamp;
    final Duration raw = prevStamp == null ? Duration.zero : elapsed - prevStamp;
    // 掉帧时按**积分步长的上限**算（与弹簧同一条规矩）：不封顶的话卡顿那一帧会
    // 让位置瞬移，速度也跟着跳一下。
    final Duration dt = raw > Duration.zero && raw < LiquidLensSpring.maxStep
        ? raw
        : LiquidLensSpring.maxStep;
    _lastFlightStamp = elapsed;
    _flightElapsed += dt;

    final double t = (_flightElapsed.inMicroseconds /
            _blockSlideDuration.inMicroseconds)
        .clamp(0.0, 1.0);
    final Offset pos =
        Offset.lerp(from, _flightTarget!, _blockSlideCurve.transform(t))!;

    // 速度：**位置的帧间差分 ÷ 真实帧间隔** —— 与拖动那条同一个纯函数、同一道低通
    // （那里差分的是「格」，这里把像素差换算成格）。
    _vx = lensVelocityStep(
        deltaPage: (pos.dx - _flightPos.dx) / _flightCellW,
        itemW: _flightCellW,
        dt: dt,
        previous: _vx);
    _vy = lensVelocityStep(
        deltaPage: (pos.dy - _flightPos.dy) / _flightCellH,
        itemW: _flightCellH,
        dt: dt,
        previous: _vy);

    _flightPos = pos;
    if (t >= 1) _stopFlight();
    // ⚠️ **顺序要紧**：先落位、再 `_stopFlight()`（`live` 因此变 false）、**最后**才发
    // —— 这样最后一帧交出去的是「松手那一帧」，透镜那边「把最后的速度接过来、自己
    // 衰减」照样成立（v0.10.15 的裁定，别改）。
    _publishFrame(
        center: Offset(_flightPos.dx + _flightCellW / 2,
            _flightPos.dy + _flightCellH / 2));
  }

  /// 停下滑行。**速度不归零** —— 松手 / 落定之后那枚块还要靠最后一次速度把形变与
  /// 彩边**收回去**（它自己按帧衰减），归零就是「啪」地一下没了。
  void _stopFlight() {
    _flying = false;
    _flightFrom = null;
    _ticker?.stop();
  }

  @override
  Widget build(BuildContext context) {
    final scheduleAsync = ref.watch(activeScheduleProvider);
    // 整页按**天**解析：某天归哪套方案由链回答（spec §2 ②），所以下面
    // 「网格 / 信息卡 / 已调班」全都只认它，不再认「当前方案」。
    final chain = scheduleAsync.valueOrNull?.chain;
    ref.watch(appSettingsProvider.select((s) => s.language)); // 语言切换时重建（**只订阅语言** —— 全量 watch 会让拨触觉开关也白重建整页）

    return Scaffold(
      // 玻璃要有东西可透（见 `FlowingBackground`）：底色仍是主题给的那块平坦中性色，
      // 光晕叠在它上面。在此之前整页唯一的「流光」只出现在响铃界面，日历页是一块纯色
      // —— 满页磨砂其实没在磨东西，只靠高光与描边撑着。
      //
      // 包在 `SafeArea` **外面**：它是整页的底，不该被安全区切掉边。两层包在一行里，
      // 好让下面这一大段内容保持原缩进、不制造一片只有空白的 diff。
      body: FlowingBackground(
        intensity: _bgIntensity,
        // 拖动 / 滑行 / 拖选的时候把它停住（每 340ms 一次的固定掉帧就出在这儿）。
        pauseWhen: _interacting,
        // 这一页天天停留，「高级材质」一关就别再推动背景了（见那个参数的说明）。
        freezeWhenBlurDisabled: true,
        // 圣诞外观打开时才真的画雪；没打开时这一层不建。
        snow: true,
        child: SafeArea(child: Builder(builder: (context) {
          final layout = AppLayout.of(context);
          final dayExtras = ref.watch(dayExtrasProvider).valueOrNull ??
              const <int, Map<int, DayExtra>>{};
          // 备注也是全局按方案的一张表。网格要它来画「这天有备注」的角标
          // （v0.14.14）；信息卡那一路在 `_infoCard` 里另外 watch 一次。
          final dayNotes =
              ref.watch(dayNotesProvider).valueOrNull ?? const <int, Map<int, String>>{};
          final grid = Expanded(
            // 给下面两支宽屏的几何用例一个抓手。
            key: const Key('calendar-grid'),
            // 网格区高度要先量出来，才能决定格子长多高（见 _gridBody）。
            child: LayoutBuilder(
              builder: (context, c) => scheduleAsync.isLoading && chain == null
                  ? const GlassLoading()
                  // 网格可滚动：格子保持全尺寸，小屏 6 行放不下时滚动而非被裁切，
                  // 避免底部行与信息卡重叠。
                  : SingleChildScrollView(
                      child: _monthSlide(
                        month: _month,
                        tag: 'grid',
                        child: _gridBody(context, chain, c.maxHeight,
                            dayExtras, dayNotes),
                      ),
                    ),
            ),
          );

          // 宽屏两支共用的右栏。[compact] 只给「宽且矮」那一支 —— 那一栏只有
          // ~130dp 高，完整信息卡装不下。
          Widget rail({bool compact = false}) => SizedBox(
                key: const Key('info-rail'),
                width: _railWidth(layout),
                child: _sideRail(context, chain, compact: compact),
              );

          // **三支，不是两支。**
          //   · 宽横屏（平板 / 车机）→ 新版式：顶栏进左栏、今日卡贴右下；
          //   · 宽且矮（手机横屏）  → **今天的版式原样保留**，只多一层让位；
          //   · 其余                → 竖屏版式，一个像素不动。
          // ⚠️ 第二支存在的唯一理由：分栏判据换成 `isWideLandscape` 之后，900×420
          // 会掉进竖屏那一支、被 `if (!layout.isShort)` 把网格整块删掉 ——
          // 界面上只会少一块，**不报任何错**。
          if (layout.isWideLandscape) {
            // 顶栏在**左栏里面**（与网格一起），所以这一支不套外层 Column。
            return Padding(
              padding: const EdgeInsets.only(bottom: kNavCapsuleInset),
              child: Row(
                // **`stretch` 是这一支的核心**：右栏必须**占满整列高**，
                // 「今日卡贴右下角」才有意义。用 `start` 的话右栏会收缩到卡片高度
                // （实测 1280×800 下只有 308），于是「贴底」与「顶对齐」看起来一样 ——
                // Task 4 的用例第一版就是这么变成一句空话的。
                // 左栏不受影响：它本来就有 `Expanded` 的子件，高度恒被拉满。
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Column(
                      // **必须 `start`**：顶栏在宽横屏下会收缩到内容宽度，而 `Column`
                      // 默认的 `crossAxisAlignment: center` 会把它摆到左栏正中
                      // （实测 1280 下左缘落在 270.75）—— 设计要的是贴着左缘。
                      // 网格那一支不受影响：`Expanded` 里的 `LayoutBuilder` 拿到的
                      // 松约束 `maxWidth` 仍是整栏宽，它按 `constraints.biggest` 铺满。
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _header(context),
                        _laneFilterBar(context, chain),
                        grid,
                      ],
                    ),
                  ),
                  const SizedBox(width: AppTokens.spaceMd),
                  rail(),
                ],
              ),
            );
          }

          // ⚠️ **判据是 `isWide && isShort`，不能只写 `isWide`。**
          // 只写 `isWide` 的话，**竖着的平板**（800×1280）也落进这一支、被拆成左右
          // 两栏 —— 而 spec §4.1 要修的恰恰是这处怪相（七列格子要的是宽度，
          // 不是分栏）。加上 `isShort` 之后，这一支就只剩「宽且矮」的手机横屏。
          // 独立审查抓出来的（`calendar_screen_test.dart` 的「竖着的平板」钉着）。
          if (layout.isWide && layout.isShort) {
            // 宽屏左右分栏：网格与信息卡并排，网格拿到的可用高度从
            // 「减去底部信息卡」变成「整屏高度」，格子不用再被压扁。
            // 底下那 96 是给悬浮导航胶囊让位（从前没有它，最后一行被压在胶囊下）。
            return Column(
              children: [
                _header(context),
                _laneFilterBar(context, chain),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: kNavCapsuleInset),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        grid,
                        const SizedBox(width: AppTokens.spaceMd),
                        rail(compact: true),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }

          return Column(
            children: [
              _header(context),
              _laneFilterBar(context, chain),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, c) {
                    // **只在又窄又矮（200×400 小窗）里才不画网格。**
                    //
                    // 从前判的是 `isShort` 一票否决：宽 700 的横屏（可用宽差
                    // 一点没到 `isWide` 的 720）会整块丢掉月份网格、只剩一张卡
                    // —— 2026-12-02 工作机横屏反馈带出来的悬崖。窄才是小窗的
                    // 特征（宽 < 360），高矮不该单独决定网格的存亡。
                    final bool showGrid = !(layout.isShort && layout.isNarrow);

                    // **网格优先**：卡片最多能有多高 = 剩余高度 − 六行格子的可读下限
                    // − 卡片自己的上下留白。超过就按这个预算截断（见 `_infoCard`），
                    // 于是「特大字号 + 六行月份」也不会再把最后一行裁给卡片。
                    //
                    // 预算小到连一张卡都放不下（极矮的窗口）时给 null —— 退回旧行为
                    // （网格滚），别拿几十 dp 的卡片去截内容。
                    double? cardBudget;
                    if (showGrid) {
                      final double gridMin =
                          _weekdayH + _weekRows * _minCellH + 2;
                      final double budget = c.maxHeight -
                          gridMin -
                          _kInfoCardTopPad -
                          _kInfoCardBottomInset;
                      cardBudget =
                          budget >= _kMinInfoCardHeight ? budget : null;
                    }

                    return Column(
                      children: [
                        if (showGrid) grid,
                        _infoCard(context, chain,
                            compact: layout.isShort,
                            maxOuterHeight: cardBudget),
                      ],
                    );
                  },
                ),
              ),
            ],
          );
        })),
      ),
    );
  }

  /// 宽屏右栏的宽度：按屏宽取比例，再夹在 280~340。
  ///
  /// 为什么不是写死 300（本版之前的做法）：720/800 这种刚过线的宽度上，
  /// 写死 300 会把左栏挤到 360（格子 48dp）；比例 + 上下限在小屏上收窄右栏、
  /// 把宽度让给日历。
  double _railWidth(AppLayout layout) =>
      (layout.availableWidth * 0.27).clamp(280.0, 340.0);

  /// 宽屏右栏里的今日信息卡。
  ///
  /// 用的是 `inSidePane: true` 那条路（卡片高度交给内容，见 `_infoCard`）。
  ///
  /// **卡片推到底**（用户 2026-10-13：「就算是一小块，也得放在右下角吧」）：
  /// `ConstrainedBox(minHeight: 视口高)` 撑满这一栏，`Column(end)` 再把卡片压到底边。
  /// 有富余时这一层什么都不做（列高 = 视口高，卡片贴底）；**没富余时**（车机上开着
  /// 特大字号、六班组那种最满的卡片）列会长过视口，于是**这一栏自己滚** ——
  /// 外层的 `SingleChildScrollView` 就是这个兜底，别把它写成
  /// `NeverScrollableScrollPhysics`，那样会直接溢出成黄黑条纹。
  ///
  /// ⚠️ 这一栏**不是「面板套滚动」**（AGENTS.md 禁的是面板里再套一层滚动）：它是一个
  /// 布局列，卡片本身在 `inSidePane` 那条路上仍然是「高度交给内容」的。
  Widget _sideRail(BuildContext context, ScheduleChain? chain,
          {bool compact = false}) =>
      LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: Column(
              // 「宽且矮」那一支（手机横屏）右栏只有 ~130dp 高，完整卡片（200dp 起）
              // 被贴底裁掉上半截 —— 那一档改走单行紧凑卡并**贴顶**，先看到整张卡
              // （工作机横屏 780×360 的反馈，2026-12-02）。
              mainAxisAlignment:
                  compact ? MainAxisAlignment.start : MainAxisAlignment.end,
              children: [
                _infoCard(context, chain, inSidePane: true, compact: compact)
              ],
            ),
          ),
        ),
      );

  /// 顶栏那一行装不装得下 —— **按排版实测**，不拿宽度阈值猜（理由见 `_header`）。
  ///
  /// 固定件全是量得出来的：左右留白、三个圆形钮、四个 `gapIconText`、两个胶囊的
  /// 内边距、「今天」胶囊里的图标与文字；可变件只有年月那一串。
  bool _oneRowFits(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    // 量宽必须**带上当时那一套字体**：`Text` 会从环境继承 family（工装里中英双字体
    // 就是这么挂上去的），而裸的 `TextPainter` 只会用兜底字体 —— 两者的中文宽度
    // 差得很远（实测同一个「2026年10月」：兜底 128、真字体 86）。
    final ambient = DefaultTextStyle.of(context);
    TextStyle styled(TextStyle t) =>
        ambient.style.merge(t); // 与 `info_card_metrics` 的 `_Measure` 同一配方
    final need = 24.0 + // 左右留白 12×2
        40.0 * 3 + // 三个圆形钮
        AppTokens.gapIconText * 4 +
        8.0 * 2 * 2 + // 两个 GlassPill 的内边距（各两侧 8）
        // D13（批次 4b）：图标随字号同比例放大（`AppIcon.applyTextScaling`），
        // 「今天」胶囊里的图标按缩放后的尺寸占宽，别再写死 iconMd。
        scaler.scale(AppTokens.iconMd) +
        4 + // 「今天」胶囊里图标与文字之间的间距
        _textWidth(L10n.today, styled(AppTokens.labelStrong), scaler) +
        _textWidth(L10n.yearMonth(_month), styled(AppTokens.titleStrong), scaler);
    return need <= MediaQuery.sizeOf(context).width;
  }

  Widget _header(BuildContext context) {
    // 上下留白归到节奏档：10 → spaceMd(12)、6 → spaceSm(8)。
    //
    // **矮屏再紧一档：8 / 4。** 工作机横屏（780×360 + 系统栏 24/48）的可用高只有
    // 288dp，顶栏这 8dp 正好是右栏今日卡「整张装得下」与「差 4dp 被裁」的分界
    // （2026-12-02 的横屏反馈）。竖屏这一档逐像素不变。
    final bool short = AppLayout.of(context).isShort;
    final pad = EdgeInsets.fromLTRB(
      12,
      short ? AppTokens.spaceSm : AppTokens.spaceMd,
      12,
      short ? AppTokens.spaceXs : AppTokens.spaceSm,
    );
    // 一行放不下就拆两行：上行只放「‹ 年月 ›」，下行放「时段总览 / 今天」。
    // 控件收到 32 见方：一是给年月腾出完整显示「2026年10月」的宽度，二是省下 10px 高度。
    //
    // **判据是排版实测，不是宽度阈值**（v0.11.12 改）。从前判的是
    // `AppLayout.isNarrow`（宽 < 360），于是「2026年10月」比「2026年9月」多一个字
    // 就悄悄溢出了 —— 用户 2026-10-13 报的正是它（真我 GT7 Pro）。
    // 固定件全是量得出来的：三个圆形钮 + 四个间距 + 「今天」胶囊，年月那串用
    // `TextPainter` 量。**大 / 特大档下走两行是常态版式**，不是应急。
    if (!_oneRowFits(context)) {
      const narrowSide = 32.0;
      const narrowGap = 4.0;
      return Padding(
        key: const Key('header-two-row'),
        padding: pad,
        // v0.15.21：两行档的 Row 高 32（紧贴视觉），外边包透传层（外层给 Padding
        // 里的上下留白，内层给每个紧 Row）—— 否则 48dp 命中区的纵向光晕被父盒
        // 的 size.contains 拦掉（真机 C1 同源）。
        child: HitTargetPassthrough(
          child: Column(
            children: [
              HitTargetPassthrough(
                child: Row(
                  children: [
                    _circleIcon(context, AppIcons.chevronPrevious, L10n.prevMonth,
                        _prev, size: narrowSide),
                    const SizedBox(width: narrowGap),
                    Expanded(
                      child: GlassPill(
                        onTap: _showMonthPicker,
                        height: narrowSide,
                        // 年月这几个字跟着网格一起滑（见 `_monthSlide`），方向才一致。
                        child: _monthSlide(
                          month: _month,
                          tag: 'pill',
                          // `FittedBox(scaleDown)` 是**兜底**：上面那个「一行放不放得下」
                          // 是预估（差几个 dp 就可能误判 —— 实测英文特大档差约 1dp），
                          // 而这里要的是「绝不省略」。设计 §2 的第 2 档降级：缩，不省略。
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              L10n.yearMonth(_month),
                              maxLines: 1,
                              style: AppTokens.titleStrong,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: narrowGap),
                    _circleIcon(context, AppIcons.chevronNext, L10n.nextMonth,
                        _next, size: narrowSide),
                  ],
                ),
              ),
              const SizedBox(height: narrowGap),
              HitTargetPassthrough(
                child: Row(
                  children: [
                    const Spacer(),
                    // 统计入口与「今天」同一组、靠右：两行档里它原来孤零零挂在
                    // 最左边，读起来像另一个月历控件（v0.13.17 用户反馈）。
                    _circleIcon(context, AppIcons.chartPie, L10n.statistics,
                        _openStats, size: narrowSide),
                    const SizedBox(width: narrowGap),
                    GlassPill(
                      onTap: _today,
                      accent: true,
                      height: narrowSide,
                      // 窄档连年月都要省着放，「今天」只留图标（整屏的窄档同样如此）。
                      child: const AppIcon(
                        AppIcons.today,
                        size: AppTokens.iconMd,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 年月这几个字跟着网格一起滑（见 `_monthSlide`），方向才一致。
    final monthPill = GlassPill(
      onTap: _showMonthPicker,
      child: _monthSlide(
        month: _month,
        tag: 'pill',
        // 兜底同两行档：预估差几个 dp 时缩一点，而不是省略。
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            L10n.yearMonth(_month),
            maxLines: 1,
            style: AppTokens.titleStrong,
          ),
        ),
      ),
    );

    // 圣诞档（v0.14.29 起；v0.14.30 改饱满档）：单行顶栏的年月胶囊叠一条静态挂饰
    // —— 雪顶横跨胶囊上沿（压进 3dp）+ 左端冬青红果 + 小星 + 右端双铃。盒子向
    // 胶囊上沿之上多出 `overhang`（= 顶栏上留白：普通 12 / 矮屏 8，正好落在留白里），
    // 往胶囊里最多压 7dp（文字字顶在胶囊上沿下 ≥ 8dp），横向不越胶囊两侧 6dp；
    // 不占布局、不碰胶囊点击（IgnorePointer）。两行档不加（那一档年月胶囊已塞满整行）。
    // 关档时不套 Stack（树与像素同中性档）。
    final double monthOverhang = short ? AppTokens.spaceSm : AppTokens.spaceMd;
    final Widget monthPillWithCharm = AppTokens.christmasPalette == null
        ? monthPill
        : Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              monthPill,
              Positioned(
                left: -6,
                right: -6,
                top: -monthOverhang,
                bottom: 0,
                child: SeasonalOrnament(
                  kind: SeasonalOrnamentKind.monthTrim,
                  overhang: monthOverhang,
                ),
              ),
            ],
          );

    // 宽横屏下**不套 `Expanded`**：套着它就会拿到多宽撑多宽，1280 的屏上那是
    // 一条 1600px 的长条（用户 2026-10-13 报的「顶栏太长」）。整行也一起收缩到
    // 内容宽度 → 靠左。其余档位照旧撑满整行（`Expanded` 保证年月完整显示）。
    final wide = AppLayout.of(context).isWideLandscape;

    return Padding(
      // 宽横屏沿用同一个 key：它仍然是「一行档」，只是排布不同。
      key: const Key('header-single-row'),
      padding: pad,
      // v0.15.21：Row 高 = 视觉高（40），紧盒子外必须套透传层，后代的 HitTarget
      // （年月 / 今天 / 圆形钮）扩展才收得到命中（真机 C1）。
      child: HitTargetPassthrough(
        child: Row(
          mainAxisSize: wide ? MainAxisSize.min : MainAxisSize.max,
          children: [
          _circleIcon(
              context, AppIcons.chevronPrevious, L10n.prevMonth, _prev),
          const SizedBox(width: AppTokens.gapIconText),
          if (wide) monthPillWithCharm else Expanded(child: monthPillWithCharm),
          const SizedBox(width: AppTokens.gapIconText),
          _circleIcon(
              context, AppIcons.chevronNext, L10n.nextMonth, _next),
          const SizedBox(width: AppTokens.gapIconText),
          // 统计入口：纯图标圆形钮（省宽，保证年月完整显示）。
          // 图标用饼图而不是 insights —— 它与旁边两颗翻月箭头太像了（v0.13.17）。
          _circleIcon(context, AppIcons.chartPie, L10n.statistics,
              _openStats),
          const SizedBox(width: AppTokens.gapIconText),
          GlassPill(
            onTap: _today,
            accent: true,
            // accent 变体是实心主色底，内容用白（别再跟着 colorScheme.primary，
            // 那样就是主色字压在主色底上）。
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppIcon(
                  AppIcons.today,
                  size: AppTokens.iconMd,
                  color: Colors.white,
                ),
                // 320 宽下「今天」两个字会挤掉年月的显示宽度，窄屏只留图标。
                if (!AppLayout.of(context).isNarrow) ...[
                  const SizedBox(width: 4),
                  Text(
                    L10n.today,
                    // 压在实心主色胶囊上的白字，「前景色已定」，不归明度两档。
                    style: AppTokens.labelStrong.copyWith(
                      color: AppTokens.glassChipInk,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        ),
      ),
    );
  }

  /// 叠加排班存在时才出现的「只看某层」视图筛选条。
  /// 纯视图状态，不写库、不影响闹钟与叠加开关；没有叠加时返回 0 高占位。
  Widget _laneFilterBar(BuildContext context, ScheduleChain? chain) {
    final overlays = <ScheduleOverlay>[
      for (final o in chain?.overlays ?? const <ScheduleOverlay>[])
        if (o.enabled) o,
    ];
    if (overlays.isEmpty) return const SizedBox.shrink();
    final filter = _effectiveLaneFilter(chain);
    final primary = Theme.of(context).colorScheme.primary;
    Widget chip(LaneViewFilter f, String label, Color color, Key key) {
      return GlassChoiceChip(
        key: key,
        label: label,
        color: color,
        selected: filter == f,
        onTap: () => setState(() => _laneFilter = f),
      );
    }

    return SingleChildScrollView(
      key: const Key('lane-filter-bar'),
      scrollDirection: Axis.horizontal,
      // design-tokens-ignore: 显式 0 边距：这一侧不留白，0 不在节奏档内
      padding: const EdgeInsets.fromLTRB(12, 0, 12, AppTokens.spaceXs),
      child: Row(
        children: [
          chip(LaneViewFilter.all, L10n.laneFilterAll, primary,
              const Key('lane-filter-all')),
          const SizedBox(width: AppTokens.spaceXs),
          chip(LaneViewFilter.primary, L10n.laneFilterPrimary, primary,
              const Key('lane-filter-primary')),
          for (final o in overlays)
            if (o.id != null) ...[
              const SizedBox(width: AppTokens.spaceXs),
              chip(
                LaneViewFilter.overlay(o.id!),
                o.displayLabel,
                o.color != null ? Color(o.color!) : primary,
                Key('lane-filter-overlay-${o.id}'),
              ),
            ],
        ],
      ),
    );
  }

  Widget _circleIcon(BuildContext context, IconData icon, String tooltip,
      VoidCallback onTap,
      {double size = 40}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // D15（v0.15.21，真机 C7）：手搓圆钮 40dp 也套 HitTarget —— 命中区与语义矩形
    // 补到 48（不占布局），扩展区靠外层 `HitTargetPassthrough` 透传进来。
    return HitTarget(
      child: Tooltip(
      message: tooltip,
      // 按压反馈 = 玻璃的 Q 弹缩放（`GlassPressable` 没有 `onTap`，点击由
      // `GestureDetector` 承载）。水波纹只该出现在弹层的 `ListTile` 里 ——
      // 这颗手搓的圆钮套 `InkWell` 会在圆外凭空多一圈波纹（spec §7）。
      // `opaque`：让整颗 40dp 都吃点击，不只在图标那点面积上。
      child: GlassPressable(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: AppTokens.glassChipTint(isDark),
              ),
              border: Border.all(color: AppTokens.glassChipBorder(isDark)),
              boxShadow: [
                BoxShadow(
                  color: AppTokens.glassChipShadow(isDark),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: AppIcon(icon,
                size: AppTokens.iconMd,
                color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
      ),
      ),
    );
  }

  /// 弹「临时加一班」弹窗（没有则新建、已有则编辑 / 删除），写库后重排闹钟。
  ///
  /// 入口：信息卡点那一轨（临时班次直接进、普通班次的「调整班次」弹层里也有一行）。
  /// 临时班次由支持者「叠加排班表」功能开关控制，关着时入口不出现。
  Future<void> _editManualShift(DateTime day) async {
    final chain = ref.read(activeScheduleProvider).valueOrNull?.chain;
    final existing = chain?.manualShiftOn(day);
    final result = await showManualShiftDialog(
      context,
      day: day,
      existing: existing,
    );
    if (result == null || !mounted) return;
    final repo = ref.read(appRepositoryProvider);
    if (result.delete) {
      await repo.deleteManualShift(dayNumber(day));
      Haptics.commit();
      await AlarmService.replanAfterScheduleChange(repo);
      if (!mounted) return;
      showGlassSnack(context, L10n.manualShiftDeleted,
          icon: AppIcons.success);
      return;
    }
    final shift = result.shift;
    if (shift == null) return;
    await repo.saveManualShift(shift);
    Haptics.commit();
    await AlarmService.replanAfterScheduleChange(repo);
    if (!mounted) return;
    showGlassSnack(context, L10n.manualShiftSaved(shift.name),
        icon: AppIcons.success);
  }

  /// 弹「调整班次」选择层，把 [from]..[to] 这段日子改掉（或恢复轮转）。
  ///
  /// 改完必须重排闹钟：这天可能从工作班变成休班（不该响），或从休班变成夜班
  /// （要响）—— 不重排的话闹钟跟日历就对不上了。
  Future<void> adjustDays(DateTime from, DateTime to, {DayShift? lane}) async {
    final chain = ref.read(activeScheduleProvider).valueOrNull?.chain;
    if (chain == null) return;
    final days = <DateTime>[];
    final span = daysBetween(from, to);
    for (var i = 0; i <= span; i++) {
      days.add(dateOnly(DateTime(from.year, from.month, from.day + i)));
    }

    // 多天拖选（没有从信息卡指定某一轨）且有叠加层时，先让用户选目标层：
    // 主方案或某条叠加。选中的层会把它自己的方案 id 写进 `{scheduleId, day}`
    // 覆盖表；没有叠加层时沿用旧路径，不弹选择。
    ScheduleOverlay? chosenOverlay;
    if (lane == null) {
      final overlays = <ScheduleOverlay>[
        for (final o in chain.overlays)
          if (o.enabled && o.id != null) o,
      ];
      if (overlays.isNotEmpty) {
        final options = <_LaneTarget>[
          const _LaneTarget(overlay: null),
          for (final o in overlays) _LaneTarget(overlay: o),
        ];
        final chosen = await showGlassOptionPicker<_LaneTarget>(
          context,
          title: L10n.lanePickTitle,
          options: options,
          labelOf: (t) => t.label,
          selected: options.first,
        );
        if (chosen == null || !mounted) return;
        chosenOverlay = chosen.overlay;
      }
    }

    final ShiftSchedule? schedule;
    final int? targetScheduleId;
    final bool explicitLane;
    if (lane != null) {
      schedule = lane.schedule;
      targetScheduleId = lane.scheduleId ?? chain.scheduleIdOn(from);
      explicitLane = true;
    } else if (chosenOverlay != null) {
      final o = chosenOverlay;
      for (final d in days) {
        if (!o.activeOn(d)) {
          if (mounted) {
            showGlassSnack(context, L10n.overlayNotActiveRange,
                icon: AppIcons.info);
          }
          return;
        }
        if (chain.scheduleIdOn(d) == o.scheduleId) {
          if (mounted) {
            showGlassSnack(context, L10n.overlaySameAsPrimary,
                icon: AppIcons.info);
          }
          return;
        }
      }
      schedule = o.schedule;
      targetScheduleId = o.scheduleId;
      explicitLane = true;
    } else {
      schedule = chain.scheduleOn(from);
      targetScheduleId = null;
      explicitLane = false;
    }

    if (schedule == null ||
        schedule.isBlank ||
        schedule.classes.isEmpty) {
      // 空白表（跟随法定节假日）没有班次定义可挑，入口本来就不该出现；
      // 这里再兜一次，免得别处误调。
      return;
    }

    // 拖选跨了时段边界 → **拦住**（只针对主链；叠加层本身按全段校验）。
    //
    // 选择层列的是**某一套**的班次定义，而覆盖表的主键是 `{scheduleId, day}`、
    // 按天归属 —— 放过去只能得到「列了 A 的班次、却只对 A 的日子生效」这种
    // **静默半生效**，正是最难查的那类 bug。拦住是不让用户走进那个状态，
    // 代价只是一句话。（与「不跨月拖选」同一条思路。）
    //
    // 判等用 `identical` 而不是 `==`：`ShiftSchedule` 没有 `operator ==`，
    // 两份内容相同的不同实例会被 `==` 判成不等 —— 这里问的是「是不是**同一套**」。
    if (!explicitLane) {
      for (var i = 1; i < days.length; i++) {
        final before = chain.scheduleOn(days[i - 1]);
        final here = chain.scheduleOn(days[i]);
        if (!identical(before, here)) {
          if (mounted) {
            showGlassSnack(
              context,
              L10n.spansTwoSchedules(here?.name ?? '', L10n.monthDay(days[i])),
              icon: AppIcons.info,
            );
          }
          return;
        }
      }
    }

    final activeSchedule = schedule;
    final hasOverride =
        days.any((d) => activeSchedule.dayOverrides.containsKey(dayNumber(d)));
    final current =
        days.length == 1 ? schedule.shiftOn(days.single) : null;
    // 调班备注按方案存。预填：单日直接取；多天只在「各天一致且非空」时预填，
    // 否则留空 —— 预填「其实是某一天的值」比空着更容易误导。
    final allNotes =
        ref.read(dayNotesProvider).valueOrNull ?? const <int, Map<int, String>>{};
    int noteScheduleIdFor(DateTime d) => explicitLane
        ? (targetScheduleId ?? chain.scheduleIdOn(d) ?? 0)
        : (chain.scheduleIdOn(d) ?? 0);
    String? noteOn(DateTime d) =>
        dayNoteOn(allNotes, dayNumber(d), noteScheduleIdFor(d));
    String? initialNote;
    if (days.length == 1) {
      initialNote = noteOn(days.single);
    } else {
      final notes = <String>{for (final d in days) noteOn(d) ?? ''};
      if (notes.length == 1 && notes.first.isNotEmpty) initialNote = notes.first;
    }

    final choice = await showShiftOverridePicker(
      context,
      schedule: schedule,
      from: from,
      to: to,
      currentClass: hasOverride ? current : null,
      canRestore: hasOverride,
      initialNote: initialNote,
      showManualAction:
          days.length == 1 && ref.read(overlayFeatureActiveProvider),
      hasManualShift: days.length == 1 && chain.manualShiftOn(days.single) != null,
      // 工资计算二期：计件模式的「记一件」快捷入口。只给单日 —— 计件记录
      // 属于某一天，多天区间落到哪一天没有明确答案。功能开关与计薪方式
      // 都从当前设置读；关着 / 非计件时面板与原来一模一样。
      showPieceAction: days.length == 1 &&
          ref.read(salaryFeatureActiveProvider) &&
          parseSalaryConfig(ref.read(appSettingsProvider).salaryConfigJson)
                  .mode ==
              SalaryPayMode.piece,
    );
    if (choice == null || !mounted) return;

    // 「临时加一班」：只属于这一天，不是对某套方案的覆盖，另走自己的弹窗。
    if (choice.intent == ShiftOverrideIntent.manual) {
      await _editManualShift(days.single);
      return;
    }

    // 计件「记一件」：只补记一条计件记录，不改班次，也不碰闹钟。
    if (choice.intent == ShiftOverrideIntent.piece) {
      await _addPieceEntry(days.single);
      return;
    }

    // 只改备注、不动班次（2026-12-09 issue #18）。备注只影响信息卡展示，不参与
    // 「今天归哪套」，所以**不重排闹钟**；多天区间写同一句（与改班时一致）。
    if (choice.intent == ShiftOverrideIntent.noteOnly) {
      final repo = ref.read(appRepositoryProvider);
      for (final d in days) {
        await repo.setDayNote(dayNumber(d), choice.note,
            scheduleId: noteScheduleIdFor(d));
      }
      Haptics.commit();
      if (!mounted) return;
      showGlassSnack(context, L10n.noteSaved,
          icon: AppIcons.success);
      return;
    }

    // 请假 / 加班：不是「换个班次」，走日级记录那条路。
    if (choice.intent == ShiftOverrideIntent.leave ||
        choice.intent == ShiftOverrideIntent.overtime) {
      await _applyDayExtra(
        kind: choice.intent == ShiftOverrideIntent.leave
            ? DayExtraKind.leave
            : DayExtraKind.overtime,
        chain: chain,
        from: from,
        to: to,
        days: days,
        current: current,
        schedule: schedule,
        targetScheduleId: explicitLane ? targetScheduleId : null,
      );
      return;
    }

    final repo = ref.read(appRepositoryProvider);
    if (choice.restore) {
      if (explicitLane && targetScheduleId != null) {
        await repo.clearDayOverridesForSchedule(targetScheduleId, days);
      } else {
        await repo.clearDayOverrides(days);
      }
      // **只撤班次覆盖，不动当天的调班备注**（2026-12-21 用户拍板）：
      // 备注是用户自己写的一句旁注（「渣油学习」「跟张三换了班」），恢复轮转
      // 只该把班次还回轮转表；v0.13.20 最初实现时连带清掉备注，用户指出不该清。
      // 要删备注走弹层里「只改备注 → 清空 → 保存备注」那条路。
    } else {
      // 无休班方案的「休息」选项（2026-12-30）：写 -1 哨兵，`shiftOn` 返回内置休班。
      final isRestChoice = choice.intent == ShiftOverrideIntent.rest;
      final classId = isRestChoice ? kRestOverrideClassId : choice.shift!.id!;
      if (explicitLane && targetScheduleId != null) {
        await repo.setDayOverridesForSchedule(targetScheduleId, days,
            classId: classId);
      } else {
        await repo.setDayOverrides(days, classId: classId);
      }
      // **只在用户动过备注框时写**：多天区间里各天的备注可能不同，弹层里预填的是
      // 空值，照「空即删除」写库会把那些天的备注一起抹掉。
      if (choice.noteChanged) {
        for (final d in days) {
          await repo.setDayNote(dayNumber(d), choice.note,
              scheduleId: noteScheduleIdFor(d));
        }
      }
    }
    // 「应用改班 / 恢复轮转」落在写库之后 ——「改班」是词汇表里点名的 commit
    // 语义（`haptics.dart` 的 `commit()` 文档）。写失败就走不到这一步。
    Haptics.commit();
    await AlarmService.replanAfterScheduleChange(repo);
    if (!mounted) return;
    showGlassSnack(
      context,
      choice.restore
          ? L10n.restoredRotation(days.length)
          : L10n.adjustedDays(
              days.length,
              choice.intent == ShiftOverrideIntent.rest
                  ? L10n.rest
                  : choice.shift!.name),
    );
  }

  /// 弹计件录入弹层，把一条计件记录写到 [day]（日历「调整班次」面板的「记一件」）。
  ///
  /// 与工资页 `_addPieceRecord` 同口径：没有工序时只提示 `salaryProcessEmpty`；
  /// 写库后 `Haptics.commit()` + 「已记录」提示条。不重排闹钟 —— 计件记录
  /// 不影响「今天归哪套」排班（E2 只管排班结构变化）。
  Future<void> _addPieceEntry(DateTime day) async {
    final processes = await ref.read(pieceProcessesProvider.future);
    if (!mounted) return;
    if (processes.isEmpty) {
      showGlassSnack(context, L10n.salaryProcessEmpty,
          icon: AppIcons.info);
      return;
    }
    final res = await showSalaryPieceSheet(
      context,
      initialDay: day,
      processes: processes,
    );
    if (!mounted || res == null) return;
    final p = res.process!;
    await ref.read(appRepositoryProvider).addPieceEntry(PieceEntry(
          processId: p.id,
          day: dayNumber(res.day),
          processName: p.name,
          unitPriceCents: p.unitPriceCents,
          count: res.count,
          note: res.note,
        ));
    Haptics.commit();
    if (!mounted) return;
    showGlassSnack(context, L10n.salaryRecordSaved,
        icon: AppIcons.success);
  }

  /// 写某段日子的请假 / 加班记录（按方案存）。
  ///
  /// 「整天」按**每天各自的班次时长**写库：区间里各天时长不同也各自算；某天没有
  /// 班次（空白表 / 未排班）时整天算不出分钟数，跳过那天而不是写一条 0 记录。
  /// 写库后必须重排闹钟：整天请假只会抑制那一轨的班次闹钟（见 `planShiftAlarms`）。
  Future<void> _applyDayExtra({
    required DayExtraKind kind,
    required ScheduleChain chain,
    required DateTime from,
    required DateTime to,
    required List<DateTime> days,
    required ShiftClass? current,
    required ShiftSchedule schedule,
    int? targetScheduleId,
  }) async {
    final extras = ref.read(dayExtrasProvider).valueOrNull ??
        const <int, Map<int, DayExtra>>{};
    int scheduleIdFor(DateTime d) =>
        targetScheduleId ?? chain.scheduleIdOn(d) ?? 0;
    DayExtra? extraOf(DateTime d) =>
        dayExtraOn(extras, dayNumber(d), scheduleIdFor(d));
    int existingOf(DateTime d) {
      final e = extraOf(d);
      if (e == null) return 0;
      return kind == DayExtraKind.leave ? e.leaveMinutes : e.overtimeMinutes;
    }

    final existing = days.length == 1 ? existingOf(days.single) : null;
    final hasExisting = days.any((d) => existingOf(d) > 0);
    // 多天区间里各天的类型 / 备注可能不同：只有所有天一致时才预填，否则留空 ——
    // 预填「其实是某一天的值」比空着更容易误导。
    String? existingKind;
    String? existingNote;
    if (kind == DayExtraKind.leave) {
      final kinds = <String?>{for (final d in days) extraOf(d)?.leaveKind};
      if (kinds.length == 1) existingKind = kinds.first;
    }
    final notes = <String?>{
      for (final d in days)
        kind == DayExtraKind.leave
            ? extraOf(d)?.leaveNote
            : extraOf(d)?.overtimeNote,
    };
    if (notes.length == 1) existingNote = notes.first;
    final selection = await showDayExtraSheet(
      context,
      kind: kind,
      from: from,
      to: to,
      dayCount: days.length,
      existingMinutes: existing == null || existing <= 0 ? null : existing,
      fullDayMinutes:
          current == null ? null : shiftDurationMinutes(current),
      hasExisting: hasExisting,
      initialLeaveKind:
          kind == DayExtraKind.leave ? existingKind : null,
      initialNote: existingNote,
      customLeaveTypes: ref.read(appSettingsProvider).customLeaveTypes,
      onCustomLeaveTypesChanged: (types) => ref
          .read(appSettingsProvider.notifier)
          .setCustomLeaveTypes(types),
    );
    if (selection == null || !mounted) return;

    final repo = ref.read(appRepositoryProvider);
    for (final d in days) {
      final n = dayNumber(d);
      final sid = scheduleIdFor(d);
      if (selection.clear) {
        await repo.clearDayExtra(n, kind, scheduleId: sid);
        continue;
      }
      final dayShift = schedule.shiftOn(d) ?? current;
      // 年假按天：每个选中日期 1 天（1440 分钟），休班 / 下夜延续日 / 无班次照写；
      // 其他假别保持原分钟口径（整天 = 当天班次时长，算不出跳过）。
      final w = kind == DayExtraKind.leave
          ? leaveWriteValues(
              leaveKind: selection.leaveKind,
              isFullDay: selection.isFullDay,
              minutes: selection.minutes,
              shiftMinutes: dayShift == null
                  ? null
                  : shiftDurationMinutes(dayShift),
            )
          : leaveWriteValues(
              leaveKind: null,
              isFullDay: selection.isFullDay,
              minutes: selection.minutes,
              shiftMinutes: dayShift == null
                  ? null
                  : shiftDurationMinutes(dayShift),
            );
      if (w != null) {
        await repo.setDayExtra(
          n,
          kind,
          w.minutes,
          scheduleId: sid,
          leaveKind:
              kind == DayExtraKind.leave ? selection.leaveKind : null,
          note: selection.note,
          days: kind == DayExtraKind.leave ? w.days : 0,
        );
      }
    }
    Haptics.commit();
    await AlarmService.replanAfterScheduleChange(repo);
    if (!mounted) return;

    final range = days.length == 1
        ? L10n.monthDay(from)
        : '${L10n.monthDay(days.first)} – ${L10n.monthDay(days.last)}';
    // 有类型时把类型写进提示里（「已记录 11月17日 年假 整天」），否则退回「请假」。
    final kindLabel = kind == DayExtraKind.leave
        ? (L10n.leaveKindLabel(selection.leaveKind) ?? L10n.leave)
        : L10n.overtime;
    showGlassSnack(
      context,
      selection.clear
          ? L10n.dayExtraCleared(range, kindLabel)
          : L10n.dayExtraSaved(
              range,
              kindLabel,
              kind == DayExtraKind.leave &&
                      isAnnualLeaveKind(selection.leaveKind)
                  ? L10n.annualLeaveDaysText(days.length)
                  : selection.isFullDay
                      ? L10n.fullDay
                      : L10n.durationText(selection.minutes),
            ),
    );
  }

  /// 打开统计页。顶栏那颗按钮从「排班时段」换成它之后，时段总览仍在
  /// `我的 → 排班管理 → 排班时段`（统计页不再重复放这个入口）。
  void _openStats() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const StatsScreen()));
  }

  Widget _gridBody(BuildContext context, ScheduleChain? chain,
      double availHeight, DayExtrasByDay extras,
      DayNotesByDay dayNotes) {
    final laneFilter = _effectiveLaneFilter(chain);
    return LayoutBuilder(
      builder: (context, constraints) {
        final cellW = (constraints.maxWidth - _hPad * 2) / 7;
        final cellH = calendarCellHeight(
          cellW: cellW,
          // 预留 2px：cellH 按剩余空间均分算出来后，网格内容的高度就
          // **正好等于**可用高度，一行都不多 —— 真机上一旦有亚像素取整，
          // 最后一行就会被滚动容器裁掉一条。留 2px 让内容稳稳落在视口内。
          // （真正的大头是 _minCellH 曾经顶得比视口还高，见那里的说明。）
          availHeight: availHeight - 2,
          weekRows: _weekRows,
          weekdayH: _weekdayH,
          // 窄屏 / 短屏上格子可以更「瘦高」一些：格子本来就窄，再按 0.62
          // 卡住高度就装不下三行字了。竖屏不传这个参数，用的还是 0.62。
          aspectMin: (AppLayout.of(context).isNarrow ||
                  AppLayout.of(context).isShort)
              ? 0.46
              : _cellAspectMin,
        );
        final selectedRect = _selectedRect(cellW, cellH);
        final showBlock = _dragActive || selectedRect != null;
        final blockLeft = _dragActive
            ? _hPad + _visualCol * cellW
            : (selectedRect?.left ?? 0);
        final blockTop = _dragActive
            ? _weekdayH + _visualRow * cellH
            : (selectedRect?.top ?? 0);
        // 目标变了就起一次滑行。**必须在算 `lensCenter` 之前**：挤压场用的是
        // 「这一帧块在哪儿」，而那正是它更新出来的。
        _syncBlockFlight(showBlock, Offset(blockLeft, blockTop), cellW, cellH);

        // ── 多选态那条水带（只有液态档画）────────────────────────────────
        // 长按的落点（anchor）固定不动，动的是 focus —— 往回拖时它就是**起端**。
        final DateTime? bandAnchor = _rangeAnchor;
        final DateTime? bandFocus = _rangeFocus;
        final bool bandVisible = bandAnchor != null && bandFocus != null;
        final Rect? bandTip = bandVisible ? _cellRect(bandFocus, cellW, cellH) : null;
        // ⚠️ **落点算不出来就不画**：拖选当中另一根手指点了 ‹ / ›（或点「今天」、
        // 或桌面小组件跳过来）会让 `_month` 一换 —— 那时的 `bandFocus` 就不在新月
        // 的格子里了，`_cellRect` 返回 null。少了这一条，下面那句 `bandTip!`
        // 会当场抛（独立审查抓的，用例跟着它一起写）。
        final bool showBand = bandTip != null && liquidGlassActive.value;
        // 挤字的场中心 = **淌着的末端**（还没收到第一帧回调时退回它吸附到的那一格）。
        //
        // ⚠️ `tipPos` 量的是那一端的**格边**（`k` = 第 k 格的右/左缘），所以场心要
        // **再加半格**才是那一格的中心 —— 少这半格，场会偏在格的边上，连末端自己
        // 那一格都被挤（出图上当场看得见）。
        final double bandTipCol =
            bandTip == null ? 0 : (bandTip.left - _hPad) / cellW;
        final Offset? bandWarpCenter = !showBand
            ? null
            : Offset(
                _hPad + ((_rangeTipPos ?? bandTipCol) + 0.5) * cellW,
                bandTip.center.dy);

        // 挤压场的中心：多选态跟着**会动的那一头**（水带末端），否则跟着那枚块。
        // ⚠️ 这一段跑在 `LayoutBuilder` 的**布局阶段** —— 只能静默写。
        _publishFrame(
            center: !liquidGlassActive.value
                ? null
                : showBand
                    ? bandWarpCenter
                    : (showBlock
                        ? Offset(_flightPos.dx + cellW / 2,
                            _flightPos.dy + cellH / 2)
                        : null),
            silent: true);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) {
            setState(() {
              _pressed = true;
              _dragActive = false;
            });
            _selectFromPosition(d.localPosition, cellW, cellH);
          },
          onTapUp: (_) => setState(() => _pressed = false),
          // 点按被取消（长按 / 拖动赢下竞技场、或系统收走指针）：`onTapUp` 不会再来，
          // 不把 `_pressed` 熄掉的话块会一直停在按下态（标准档 1.22 放大 / 液态档
          // 保持升起）。与 `_clearGestureState` 同一口径。
          onTapCancel: () {
            if (_pressed) setState(() => _pressed = false);
          },
          // 拖动被取消（系统收走指针等）：与松手同一条收尾，吸附到最近一格后
          // 由 `_syncBlockFlight` 把块滑回去。
          onPanCancel: _clearGestureState,
          onPanStart: (d) {
            final rect = _selectedRect(cellW, cellH);
            double startCol, startRow;
            if (rect != null) {
              startCol = (rect.left - _hPad) / cellW;
              startRow = (rect.top - _weekdayH) / cellH;
            } else {
              startCol =
                  ((d.localPosition.dx - _hPad) / cellW).floor().toDouble();
              startRow = ((d.localPosition.dy - _weekdayH) / cellH)
                  .floor()
                  .toDouble();
            }
            setState(() {
              _pressed = true;
              _dragActive = true;
              _visualCol = startCol;
              _visualRow = startRow;
              _grabCol = (d.localPosition.dx - _hPad) / cellW - startCol;
              _grabRow = (d.localPosition.dy - _weekdayH) / cellH - startRow;
              // 速度从这一格起算：上一段拖动的尾巴不许再算进来。
              _vx = 0;
              _vy = 0;
              _lastFrameStamp = null;
              _lastVelCol = startCol;
              _lastVelRow = startRow;
            });
          },
          onPanUpdate: (d) {
            final double col = (d.localPosition.dx - _hPad) / cellW - _grabCol;
            final double row = (d.localPosition.dy - _weekdayH) / cellH - _grabRow;
            // 速度：**位置的帧间差分 ÷ 真实的帧间隔**（`lensVelocityStep`，带低通）。
            // 与底栏 / 分段器 / 开关 / 响铃那枚药丸同一套 —— **别退回 `delta × 60`**：
            // 120Hz 上每帧位移只有一半、形变也就只有一半（v0.10.6 与 v0.10.14 各踩过一次）。
            //
            // ⚠️ **只在帧戳真的变了时才算**：同一帧 rebuild 多次是常态（指针事件不按帧到达），
            // 第二遍进来位移已经被吃掉、算出来是 0，而低通会把那个 0 当真。
            final Duration stamp =
                SchedulerBinding.instance.currentSystemFrameTimeStamp;
            if (stamp != _lastFrameStamp) {
              final Duration? prev = _lastFrameStamp;
              _lastFrameStamp = stamp;
              if (prev != null) {
                _vx = lensVelocityStep(
                    deltaPage: col - _lastVelCol,
                    itemW: cellW,
                    dt: stamp - prev,
                    previous: _vx);
                _vy = lensVelocityStep(
                    deltaPage: row - _lastVelRow,
                    itemW: cellH,
                    dt: stamp - prev,
                    previous: _vy);
              }
              _lastVelCol = col;
              _lastVelRow = row;
            }
            final DateTime? before = _nearestDateFromVisual();
            _visualCol = col;
            _visualRow = row;
            if (liquidGlassActive.value) {
              // 位置与速度每帧都在变 —— 走通知源，**整页不跟着重建**。
              _flightPos = Offset(_hPad + col * cellW, _weekdayH + row * cellH);
              _publishFrame(
                  center: Offset(_flightPos.dx + cellW / 2,
                      _flightPos.dy + cellH / 2));
              // **吸附到的那一格真的变了才重建整页**：那一格的班次胶囊要画成实心，
              // 而那是「标题级」的状态。与 `onLongPressMoveUpdate` 同一条纪律
              // —— 每帧重建整页正是这一轮要消掉的东西。
              if (_nearestDateFromVisual() != before) setState(() {});
            } else {
              // 标准档那棵树一个字不改：它的位置由 `AnimatedPositioned` 自己走，
              // 而那个位置是从布局里的 `_visualCol/_visualRow` 算出来的。
              setState(() {});
            }
          },
          onPanEnd: (_) {
            final date = _nearestDateFromVisual();
            // 与 `_selectFromPosition` 同一口径：**吸附到的格子真的变了**才震。
            // 快甩（100ms 内就超过 slop）这一路 `onTapDown` 从来没响过 ——
            // 竞技场里 Pan 先赢、Tap 直接被判负，所以「拖到新的一格」的触觉
            // 只有这儿发得出来；慢按起手那一下则由 `_selectFromPosition` 负责。
            // `changed` 要先取：下面 `setState` 会把 `_selected` 改成 `date`。
            final changed = date != null && date != _selected;
            setState(() {
              _pressed = false;
              _dragActive = false;
              if (date != null) _selected = date;
              // ⚠️ **不要把 `_vx` / `_vy` 归零**：松手之后那枚块还要靠最后一次速度
              // 把形变**收回去**（`CalendarLens` 自己按帧衰减）。归零的话形变会
              // 「啪」地消失，而不是收回去。下一次 `onPanStart` 才清它。
            });
            if (changed) Haptics.select();
          },
          // 长按拖选：按住不动约 500ms 长按赢，立刻滑动仍然是上面的 Pan 赢 ——
          // 两套手势在竞技场里天然分流，互不顶掉（`_pressed` / `_dragActive` 是
          // 两套状态，长按起手时要把滑块那套先熄掉，免得玻璃块跟长按同时亮）。
          onLongPressStart: (d) {
            // 空白表方案（跟随法定节假日）没有班次定义可挑，长按不该进入范围态
            // （spec §7.3）—— 否则用户拖出一片淡染、松手却什么也不发生。判据
            // 与信息卡入口、`adjustDays` 内部那一处同源。
            //
            // 整条链上有一套「有周期」的就能进 —— 具体那天归哪套、能不能挑，
            // 由 `adjustDays` 按起点那天再判一次。
            final canPick = chain?.hasCycle ?? false;
            final date =
                canPick ? _dateFromPosition(d.localPosition, cellW, cellH) : null;
            setState(() {
              // 长按赢下竞技场之后 `onTapUp` / `onPanEnd` 都不会再来，滑块那套
              // 状态必须在这儿熄掉 —— 不然玻璃块停在按下的放大态，或者跟范围
              // 淡染一起亮。落在本月之外的空白格时 `date` 是 null，范围态因此
              // 保持为空（后续 moveUpdate / end 都空转），但这一下同样要把上面
              // 那两个标志清掉。
              _pressed = false;
              _dragActive = false;
              _rangeAnchor = date;
              _rangeFocus = date;
              // 上一段拖选留下的末端位置不许漏到这一段来（场会先歪一帧）。
              _rangeTipPos = null;
            });
            // 进入多选态那一下**更明显**，好跟后面每进一格的轻震分开（spec §4.3）。
            // 放在 `setState` 之外：它的回调必须同步且无副作用，触觉是副作用。
            //
            // 但**没进入多选态就不许响**：长按落在空白格 / 周标题上，或整张空白表
            // 方案（`canPick` 为假，spec §7.3）时 `date` 是 null、`_rangeAnchor`
            // 也没设上 —— 那一下什么也没发生，却发一记「进入多选态」的强震，
            // 正是这套设计要避免的「震了却不携带信息」。
            if (date != null) Haptics.modeEnter();
          },
          onLongPressMoveUpdate: (d) {
            if (_rangeAnchor == null) return;
            final date = _dateFromPosition(d.localPosition, cellW, cellH);
            if (date == null || date == _rangeFocus) return;
            // 吸附到的格子真的变了才震 —— 原地抖一下不响；范围往回缩时同样会响，
            // 两个方向一致（spec §4.3）。
            Haptics.select();
            setState(() => _rangeFocus = date);
          },
          onLongPressEnd: (_) {
            final from = _rangeAnchor;
            final to = _rangeFocus;
            setState(() {
              _rangeAnchor = null;
              _rangeFocus = null;
            });
            if (from == null || to == null) return;
            // 起点终点谁在前都行，调换成正序 —— `adjustDays` 不认 `from > to`，
            // 传反了它会静默拼出空列表、弹一条误导的提示。
            final a = daysBetween(from, to) >= 0 ? from : to;
            final b = daysBetween(from, to) >= 0 ? to : from;
            adjustDays(a, b);
          },
          // 手指被系统取消（切前台、来电 —— 网格外面就是滚动容器）：
          // `onLongPressEnd` 只在 `PointerUp` 时发，取消只有这一条回调。
          // 注意长按赢下竞技场之后它**照样**会发：`GestureRecognizerState`
          // 只有 ready/possible/defunct 三档，accept 不改 state，所以
          // `_checkLongPressCancel` 的 `state == possible` 仍然成立。
          onLongPressCancel: _clearGestureState,
          child: ClipRect(
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: _hPad),
                  child: Column(
                    children: [
                      _weekdayRow(context, cellW),
                      ..._dayRows(context, cellW, cellH, chain, extras, dayNotes,
                          laneFilter),
                    ],
                  ),
                ),
                // 水带画在**网格之上、那枚块之下**：它是一层（逐格淡染盖不住格与格之间
                // 那 4px 的缝），而那枚「今天/选中的一天」始终压在最上面。
                if (showBand)
                  Positioned.fill(
                    child: CalendarRangeBand(
                      size: Size(2 * _hPad + 7 * cellW,
                          _weekdayH + _weekRows * cellH),
                      cellW: cellW,
                      cellH: cellH,
                      hPad: _hPad,
                      weekdayH: _weekdayH,
                      runs: rangeRowRuns(
                          from: bandAnchor!, to: bandFocus!, month: _month),
                      movingEnd: daysBetween(bandAnchor, bandFocus) >= 0,
                      tipCell: ((bandTip.left - _hPad) / cellW).round(),
                      accent: Theme.of(context).colorScheme.primary,
                      isDark: Theme.of(context).brightness == Brightness.dark,
                      // 末端淌到哪儿了。**走通知源，不是 `setState`** —— 带子在动的
                      // 时候这个回调是**每帧**发的，`setState` 就等于每帧把整页重建
                      // 一遍（独立审查实测 509 个 widget/帧，比滑行那条路还狠）。
                      //
                      // 场心仍然跟着「淌着的那一点」（规格 §4.5 那条订正：不能跟
                      // 「末端吸附到的那一格」，格心的权重恒为 0，那样一格都不挤）。
                      onTipPos: (double v) {
                        if (!mounted) return;
                        _rangeTipPos = v; // 真值照记（布局那一份也读它当兜底）
                        _publishFrame(
                            center: Offset(_hPad + (v + 0.5) * cellW,
                                bandTip.center.dy));
                      },
                    ),
                  ),
                if (showBlock) _blockPlacement(context, cellW, cellH, blockLeft, blockTop),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 周标题行。
  ///
  /// 每个标签**包一层 `FittedBox(scaleDown)`**：`_weekdayH` 是个固定常数（26），
  /// 而这一行的字号是 `labelSecondary` **再乘系统字号** —— 系统字号放到 2×，字高
  /// 约 30dp 就顶出这条 26dp 的带了，`Center` 不裁也不省略，于是这行字**压进下面
  /// 第一行格子里**（2026-09-29 用户截图里那行看着「挤」的就是它）。
  ///
  /// **有意不去按系统字号长高 `_weekdayH`**：那个常量同时被 `_gridBody` 的命中
  /// 测试算式用（`d.localPosition.dy - _weekdayH`，六处），改成逐帧算的值要让那些
  /// 算式一起跟着走 —— 漏一处就是「系统字号调大之后点哪一格都不对」。而且换来的
  /// 高度换不成更大的字：格子里的字是按**格子高度**缩放的，网格本身是定尺的。
  ///
  /// 这条与整格那层 `FittedBox` 是同一条设计规则：**网格是定尺的点阵，字一律归一到
  /// 格子里**；真正按系统字号长的是底栏信息卡（`info_card_metrics.dart` 用
  /// `textScaler` 实测高度）。
  Widget _weekdayRow(BuildContext context, double cellW) {
    final labels = L10n.weekdays;
    return SizedBox(
      height: _weekdayH,
      child: Row(
        children: List.generate(7, (i) => SizedBox(
              width: cellW,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    labels[i],
                    style: AppTokens.labelSecondary
                        .copyWith(color: AppTokens.inkMuted(context)),
                  ),
                ),
              ),
            )),
      ),
    );
  }

  List<Widget> _dayRows(BuildContext context, double cellW, double cellH,
      ScheduleChain? chain, DayExtrasByDay extras,
      DayNotesByDay dayNotes, LaneViewFilter laneFilter) {
    // 比「同一天」用 `isSameDay` 而不是 `==`：`dateOnly` 是 UTC 日期、这里的
    // `date` 是本地日期，`DateTime.==` 连 `isUtc` 一起比，`==` 恒为假
    // （「今天」的日期因此一直没加粗过）。
    final today = appNow();
    // 班次胶囊画成实心的那一格 = 滑块当前吸附到的格。拖动中跟 `_visual` 走而不是
    // 跟 `_selected`：`_selected` 要松手才更新，跟它的话，手指滑过的中间格会停在
    // 「淡染胶囊压在淡主色底上」的糊态；跟吸附格则滑块盖住的格子永远是实心的。
    // 吸附用的是松手时同一个函数，所以「实心 → 松手落地」不会跳格。
    final blockDate = _dragActive ? _nearestDateFromVisual() : _selected;
    final cells = <Widget>[];
    for (var i = 0; i < _leading; i++) {
      cells.add(SizedBox(width: cellW, height: cellH));
    }
    for (var d = 1; d <= _daysInMonth; d++) {
      final date = DateTime(_month.year, _month.month, d);
      // 这一格的中心（格层坐标）—— 液态档拿它去算「内容被透镜挤成什么样」。
      final int slot = _leading + d - 1;
      final Offset cellCenter = Offset(_hPad + (slot % 7 + 0.5) * cellW,
          _weekdayH + (slot ~/ 7 + 0.5) * cellH);
      final view = buildLaneDayView(
        chain: chain,
        date: date,
        filter: laneFilter,
        extras: extras,
        notes: dayNotes,
      );
      cells.add(_dayCell(
          context,
          date,
          // 当前筛选下的各轨班次（全部层 = 主方案 + 叠加；也可只看单层）。
          view.entries,
          lunarOf(date),
          cellW,
          cellH,
          isSameDay(date, today),
          blockDate != null && isSameDay(date, blockDate),
          // 逐格那层 14% 淡染：**液态档由那条带子取代**（标准档一个字没改）。
          !liquidGlassActive.value &&
              _rangeAnchor != null &&
              _rangeFocus != null &&
              _inSelectedRange(date),
          // 液态档才有：这一格的内容听那个「挤压场中心」自己变。
          // 标准档传 null ⇒ **一个 LensWarpScope 都不挂**，那棵树与今天逐字节相同。
          extra: view.cellExtra,
          entryExtras: view.entryExtras,
          hasNote: view.hasNoteMarker,
          warpCenter: liquidGlassActive.value ? cellCenter : null));
    }
    final rows = <Widget>[];
    for (var i = 0; i < cells.length; i += 7) {
      final chunk = cells.sublist(i, math.min(i + 7, cells.length));
      rows.add(Row(children: chunk));
    }
    return rows;
  }

  /// 磨砂卡片日期格。
  ///
  /// 排布按**这天有没有班次**分两种，一个方案要么整月有班次、要么整月没有，
  /// 所以两种排布不会混在同一个月里：
  ///
  /// 三行**全部居中**：日期 / 班次 / 农历。日历里最该一眼看到的是「哪天是什么
  /// 班」，所以班次做成带底色的胶囊占中位，日期与农历都不抢戏。
  ///
  /// 日期曾经缩到左上角当定位标记 —— 收回居中，因为格子是**圆角**矩形，左上角
  /// 那一小块是被切掉的：日期贴着内容框的左缘，就会蹭到圆角的弧度外，看起来像
  /// 溢出了格子（班组多、卡片更高、格子更矮时最明显）。
  ///
  /// 「无班次」（「跟随法定节假日（无班次）」那套方案，以及还没建排班）只是少画
  /// 中间那一行，三行居中的骨架不变。
  ///
  /// 格子里的字按**格子高度**等比缩放（[AppTokens.scaled]）：格子高是按剩余
  /// 空间算出来的，长高时字不跟着长，格子里就空出一大块、字显得小。
  ///
  /// [solid] 表示这格的班次胶囊要画成实心（滑块当前吸附的那一格）。
  ///
  /// [adjusted] 表示这天被「按天改班」覆盖过，胶囊右上角点一个小圆点。
  /// [inRange] 表示这天落在长按拖选的范围里，整格铺一层主色淡染。
  ///
  /// [warp] 是液态档那枚透镜把它**内容**挤了一下的仿射变换（`null` = 不套）。
  /// 只套内容、**不套卡片**：卡片动了就成了「格子自己在扭」，而用户要的是
  /// 「一枚玻璃压过去」。`Transform` 只改绘制、不改布局，所以字的排版不会跟着变。
  Widget _dayCell(BuildContext context, DateTime date, List<DayShift> entries,
      LunarInfo lunar, double cellW, double cellH, bool isToday, bool solid,
      bool inRange,
      {DayExtra? extra,
      List<DayExtra?> entryExtras = const [],
      bool hasNote = false,
      Offset? warpCenter}) {
    DayExtra? extraAt(int i) => i < entryExtras.length ? entryExtras[i] : null;
    bool replacedAt(int i) => isFullDayLeave(entries[i].shift, extraAt(i));
    // 所有**带请假**的轨都整天替换了（没有请假轨时为 false，不能空真）：
    // 同一天晚上加班的「加」标记要保留（B1）。
    final leaveLaneIdx = <int>[
      for (var i = 0; i < entries.length; i++)
        if ((extraAt(i)?.leaveMinutes ?? 0) > 0) i,
    ];
    final bool allLeaveReplaced =
        leaveLaneIdx.isNotEmpty && leaveLaneIdx.every(replacedAt);
    final lunarColor = lunar.isLegalHoliday
        ? AppTokens.holiday
        : AppTokens.inkMuted(context);
    final surface = Theme.of(context).colorScheme.surface;
    final primary = Theme.of(context).colorScheme.primary;
    final bool multi = entries.length > 1;
    final DayShift? firstEntry = entries.isEmpty ? null : entries.first;
    // 整天请假替换（B1，2026-12-30）：显示层把这一轨换成「假」类胶囊，
    // 数据层 shiftOn 不变（工资 / 统计 / 闹钟读数据层）。
    final ShiftClass? shift = multi
        ? null
        : (firstEntry == null
            ? null
            : displayShiftOf(firstEntry.shift, extraAt(0)));
    final bool adjusted = multi
        ? entries.any((e) => e.adjusted)
        : (firstEntry?.adjusted ?? false);

    // 缩放系数按**去掉格子内缩后的可用高**算：内容排在被 `_cellInset` 收窄的
    // 盒子里，用 cellH 直接算会让内容恒比盒子高一点点，外层的 FittedBox 每次
    // 都缩回去一档，等于缩放没生效。
    final s = ((cellH - _cellInset * 2) / _cellDesignH)
        .clamp(1.0, cellMaxScale(AppLayout.of(context)));
    final contentW = cellW - _cellInset * 2;
    // 太窄就画不出胶囊（小窗里格宽只有 25），退回彩色文字。
    final chip = entries.isNotEmpty && contentW >= _chipMinContentW;

    final dateLine = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        '${date.day}',
        maxLines: 1,
        // `cellDateSm` 自带 height 1.15：M3 默认行高 1.5，三行文字的行盒加起来
        // 比格子可用高度多出几个像素，真机上每个格子都会 BOTTOM OVERFLOWED。
        // 今天加粗走同一角色的 `copyWith`，不另立令牌。
        style: AppTokens.scaled(AppTokens.cellDateSm, s).copyWith(
          fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );

    final lunarStyle = AppTokens.scaled(AppTokens.tinyLabel, s);
    // 农历这行**必须有自己的 `FittedBox`**，与上面的日期行同一个写法。
    //
    // 它原来是 `maxLines: 1` + `ellipsis`，而整格外面那层 `FittedBox` 救不了它：
    // 外层给这一行的约束是**固定的 `contentW` 宽**，文字先按那个宽度排好、省略号
    // 已经烘进结果里了，之后外层再等比缩小也变不回来（缩小不能「取消省略」）。
    // 日期与班次胶囊没这个问题，正因为它们各自有一层 `FittedBox`：文字在**无界宽**
    // 下自然排布，再由那层按需缩放。
    //
    // 症状（2026-09-29 用户反馈的截图）：「财神节 / 地藏节 / 中秋节」这类**三个字
    // 以上**的节日名被截成「财…」「地…」。两个字的「廿一」放得下、三个字放不下，
    // 正是「格内容宽 44dp 上下 + 字号 13.75px」这条线上发生的事；**系统字号一放大
    // 就更容易撞上**（App 全app 都没有钳制 `textScaler`，而这一行的字号是在令牌
    // 基础上再乘系统缩放）。所以它不是「窄屏专属」，窄屏只是让它更早出现。
    //
    // 去掉 `ellipsis` 而不是留着：无界宽下它永远不会触发，留着会让人以为这里
    // 还有一条省略的退路。
    final lunarLine = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text.rich(
          TextSpan(
            children: [
              if (lunar.isMakeupWorkday)
                TextSpan(
                  text: '${L10n.cellMakeupTag} ',
                  // 调休日的短标签：与农历同一角色，转主色 + 加粗区分。
                  // 单行写法是守门测试的要求：`fontWeight` 字面量只有与
                  // `copyWith` 同行才豁免。
                  style: lunarStyle
                      .copyWith(color: primary, fontWeight: FontWeight.w700),
                ),
              // 请假 / 加班的标记：与调休日同一位置、同一手法。请假优先（一天
              // 两样都有时至少先看见「假」）；两样都进这一行的原因是格子高度
              // 由日历定死，多一行会把字挤小，而这里只是前缀两三个字母。
              if (extra != null && extra.leaveMinutes > 0)
                TextSpan(
                  // 有类型时显示类型首字（年 / 事 / 病 / 调 / 其），没类型仍是「假」。
                  // 整天请假替换后农历行保留这个前缀（与胶囊重复，但既有的
                  // 「每格都显『年』」回归用例依赖它；见 docs/decisions/schedule.md）。
                  text: '${L10n.leaveKindShort(extra.leaveKind)} ',
                  style: lunarStyle
                      .copyWith(color: primary, fontWeight: FontWeight.w700),
                )
              else if (extra != null && extra.overtimeMinutes > 0)
                TextSpan(
                  text: '${L10n.cellOvertimeTag} ',
                  style: lunarStyle
                      .copyWith(color: primary, fontWeight: FontWeight.w700),
                ),
              // 整天请假替换后，同一天晚上的加班「加」标记也要保留（B1）。
              if (extra != null &&
                  extra.leaveMinutes > 0 &&
                  extra.overtimeMinutes > 0 &&
                  allLeaveReplaced)
                TextSpan(
                  text: '${L10n.cellOvertimeTag} ',
                  style: lunarStyle
                      .copyWith(color: primary, fontWeight: FontWeight.w700),
                ),
              // `cellLabel` 而不是 `shortLabel`：格子装不下 4 个字以上的节日名，
              // 而把长名字丢给上面那层 `FittedBox` 缩会变成 6px 的糊字（完整但
              // 没人看得见）。两者的分工见 `LunarInfo.cellLabel` 的说明。
              TextSpan(text: lunar.cellLabel),
            ],
          ),
          maxLines: 1,
          style: lunarStyle.copyWith(color: lunarColor),
        ),
      ),
    );

    final children = <Widget>[dateLine];
    if (multi) {
      // 整天请假替换后的展示类（isRest: true）参与过滤：替换成「假」的那一轨
      // 与原休班一样不进 onDuty，不再被当成出勤轨挤掉真正的休班轨。
      final onDuty = <DayShift>[
        for (var i = 0; i < entries.length; i++)
          if (!displayShiftOf(entries[i].shift, extraAt(i)).isRest) entries[i],
      ];
      final visible = onDuty.isEmpty ? <DayShift>[entries.first] : onDuty;
      children.add(const SizedBox(height: AppTokens.gapHair));
      children.add(Padding(
        padding: const EdgeInsets.symmetric(horizontal: _chipSideGap),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (chip)
              // 中间行占位高度钉成「单轨胶囊的自然高度」：多个胶囊并排一行宽过
              // 格子时 FittedBox 会把整行等比缩，**行高跟着塌**，于是居中 Column
              // 里日期下沉、农历上浮，与邻居不在同一基线（2027-01-01 真机实测
              // 同月单轨格日期字顶 716px、多轨格 735px）。固定高度后胶囊在里头
              // 居中缩放，宽度照旧按 FittedBox 缩。
              // 高度与 `_shiftChip` 的 AnimatedContainer 同源：字高 + 上下内边距
              // + 上下各 1dp 描边。只用令牌算，不写字号字面量。
              // ⚠️ 字高还要乘根部 textScaler（D13 生效倍率，最高 1.5×）：`Text`
              // 内部会把字号再乘一次 textScaler，漏掉它的话系统/App 字号放大时
              // 单轨胶囊实际变高、占位却不变，两格基线又会错开（2027-01-01 复审①）。
              SizedBox(
                height: AppTokens.cellShift.fontSize! *
                        MediaQuery.textScalerOf(context).scale(14) /
                        14 *
                        AppTokens.cellShift.height! *
                        s +
                    AppTokens.padChipV * 2 * s +
                    2,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < visible.length; i++) ...[
                          if (i > 0) const SizedBox(width: AppTokens.gapHair),
                          _shiftChip(
                            context,
                            displayShiftOf(visible[i].shift,
                                extraAt(entries.indexOf(visible[i]))),
                            s,
                            solid,
                            ValueKey('day-chip-${date.day}-${visible[i].slot}'),
                            colorOverride: _displayColor(
                                visible[i].displayColor,
                                visible[i].shift,
                                extraAt(entries.indexOf(visible[i]))),
                            compact: true,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              )
            else
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  visible
                      .map((e) => displayShiftOf(e.shift,
                              extraAt(entries.indexOf(e))).shortLabel)
                      .join('/'),
                  maxLines: 1,
                  style: AppTokens.scaled(AppTokens.microStrong, s).copyWith(
                    color: AppTokens.inkFor(
                        Color(visible.first.displayColor), surface),
                  ),
                ),
              ),
            if (adjusted)
              Positioned(
                right: -2,
                top: -2,
                child: _cornerDot(
                    key: ValueKey('day-adjusted-${date.day}'),
                    color: Color(visible.first.displayColor)),
              ),
          ],
        ),
      ));
    } else if (shift != null) {
      children.add(const SizedBox(height: AppTokens.gapHair));
      children.add(chip
          // 两侧留硬边距：胶囊再宽也碰不到格子边（更碰不到选中滑块）。
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: _chipSideGap),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  _shiftChip(context, shift, s, solid,
                      ValueKey('day-chip-${date.day}'),
                      colorOverride: firstEntry == null
                          ? null
                          : _displayColor(firstEntry.displayColor,
                              firstEntry.shift, extraAt(0))),
                  // 右上角那个点 = 这天被单独调过班（`day-adjusted-N`）。
                  //
                  // **左上角那个「有闹钟」的点 v0.11.20 又去掉了**：用户装上
                  // v0.11.19 看了一眼就说「不美观」—— 挂了闹钟的日子接近一半，
                  // 半个网格都顶着一个小点，看着像脏东西。判据 `shiftHasAlarms`
                  // 与 `_cornerDot` 都留着（信息卡那行还在用它；下一个想标什么
                  // 的人也能直接复用），只是不在格子上画了。
                  if (adjusted)
                    Positioned(
                      right: -2,
                      top: -2,
                      child: _cornerDot(
                          key: ValueKey('day-adjusted-${date.day}'),
                          color: Color(shift.color)),
                    ),
                ],
              ),
            )
          : FittedBox(
              // 与日期、农历、周标题同一条规则：文字在**无界宽**下排好，再由这层
              // 按需缩小 —— 有 `ellipsis` 的话，省略号会先按 `contentW` 烘进结果，
              // 外层再怎么缩也变不回来（农历那一行的原话见 `lunarLine` 上面）。
              fit: BoxFit.scaleDown,
              child: Text(
                shift.shortLabel,
                // 窄到画不出胶囊时的退路：班次色是给色块用的强色，当文字色太浅
                // （橙 2.06:1、灰 2.60:1），要按格子底色算一版可读的。
                maxLines: 1,
                style: AppTokens.scaled(AppTokens.microStrong, s).copyWith(
                  color: AppTokens.inkFor(Color(shift.color), surface),
                ),
              ),
            ));
    }
    children
      ..add(const SizedBox(height: AppTokens.gapHair))
      ..add(lunarLine);

    // 内容那一层（日期 + 班次胶囊 + 农历）。抽出来是为了让「挤那一下」能套在它外面。
    final Widget fittedContent = FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: contentW,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: children,
        ),
      ),
    );

    return SizedBox(
      width: cellW,
      height: cellH,
      child: Container(
        key: ValueKey('day-card-${date.day}'),
        margin: const EdgeInsets.all(_cellInset),
        decoration: _cardDecoration(context),
        child: Stack(
          children: [
            // 长按拖选时，圈住的日子铺一层主色淡染（画在内容下面，不挡字）。
            // 逐格画而不是画一个外接矩形：日期区间在月历里是折行的（周五到
            // 下周二），外接矩形会把区间之外整整一行都染上。
            if (inRange)
              Positioned.fill(
                child: DecoratedBox(
                  // 有 key 是为了让「圈住了哪几格」可断言 —— 淡染本身没有文字，
                  // 只能靠 key 找（`_rangeSpan` 那几条用例）。
                  key: ValueKey('day-range-${date.day}'),
                  decoration: BoxDecoration(
                    // 14% 是全 app 的淡染约定值（同一行「已调整」胶囊、待办徽章
                    // 都用它）—— 原来是 18%，是这里唯一一处 18% 的染色。
                    color: primary.withValues(alpha: 0.14),
                    borderRadius: _cellRadius,
                  ),
                ),
              ),
            Positioned.fill(
              // 整格内容一起可缩，而不是让某一行自己想办法。
              //
              // 字号已按格子高度缩放，这一层只是**兜底**：用户把系统字号调到
              // 1.2 倍以上时三行字仍可能高过格子，Column 会报 BOTTOM OVERFLOWED、
              // release 下被裁字。外层的滚动容器救不了这里：它管的是「整个网格
              // 高过视口」，管不到「字高过格子」。
              //
              // 宽度给死值，所以 scaleDown 只在**高度**不够时才动手。
              //
              // 外面那层是液态档「内容被透镜边缘挤」——
              // **`warpCenter == null` 时一层 `LensWarpScope` 都不挂**
              // （恒等的 `Transform` 也是要付代价的），而挂上时它只改绘制：
              // `Transform` 不动布局，字的排版与换行都不变。
              child: warpCenter == null
                  ? fittedContent
                  : LensWarpScope(
                      center: _lensCenter,
                      cellCenter: warpCenter,
                      cellW: cellW,
                      cellH: cellH,
                      inset: _cellInset,
                      child: fittedContent,
                    ),
            ),
            // 这天有备注：格卡左上角一枚深蓝点（v0.14.14）。
            //
            // 挂在**格子卡片**上、不挂在班次胶囊上 —— 空白表、或时段设成「无」
            // 的日子没有胶囊，备注照样要看得见（用例「那天没有班次、但有备注」
            // 钉的就是这一条）。胶囊右上角留给「已调整」点，两个标记各占一角。
            //
            // 尺寸走 `spaceXs`（4dp）与 `day-adjusted-N` 完全相同：spec §7.4
            // 要求角标固定 3–4dp、不跟格子高度缩放，小窗里缩成 1–2px 就等于没有。
            //
            // 位置用 `spaceSm`（8dp）而不是贴着卡片边：选中那天的块有一圈 2px
            // 主色描边，贴边的点会跟它糊成一个「缺口」（出图第一版就是这样）。
            if (hasNote)
              Positioned(
                left: AppTokens.spaceSm,
                top: AppTokens.spaceSm,
                child: _cornerDot(
                    key: ValueKey('day-note-${date.day}'),
                    color: AppTokens.noteMark),
              ),
          ],
        ),
      ),
    );
  }

  /// 日历格子里的班次胶囊。
  ///
  /// 配方与信息卡的「其他班组」色块、「法定节假日」徽章**同一套**：班次色淡染底
  /// + 同色描边 + [AppTokens.inkFor] 文字。同一个「信息胶囊」在应用里只该有一套
  /// 长相，不因为进了日历就换配方。
  ///
  /// [solid] 为真时底色换成班次色实心、文字走 [AppTokens.onSolid]，用于滑块当前
  /// 吸附的那一格 —— 那一格是全屏唯一需要「一眼锁定」的。**只换颜色，不换几何**
  /// （描边宽度、内边距、字号一律不动），所以胶囊尺寸与内容高度不随选中态变化，
  /// 不会连带触发布局跳动。
  ///
  /// 底色走 [AnimatedContainer]，选中/取消时渐变过去而不是硬切；文字色是跳变的
  /// —— 两个候选（`inkFor` 与 `onSolid`）各自在对应底色上可读，中间态可接受，
  /// 而 Color.lerp 两个可读色反而会穿过不可读区。
  /// 显示层颜色：整天请假替换成 [AppTokens.chartLeave]，否则原色。
  /// UI 层直接取令牌（domain 的 `displayColorOf` 只给快照这类 int 场景）。
  Color _displayColor(int base, ShiftClass shift, DayExtra? extra) =>
      isFullDayLeave(shift, extra) ? AppTokens.chartLeave : Color(base);

  Widget _shiftChip(BuildContext context, ShiftClass shift, double s,
      bool solid, Key key,
      {Color? colorOverride, bool compact = false}) {
    final color = colorOverride ?? Color(shift.color);
    final fill = solid ? 1.0 : 0.14;
    final ink = solid
        ? AppTokens.onSolid(color)
        : AppTokens.inkFor(
            color,
            Color.alphaBlend(
                color.withValues(alpha: fill),
                Theme.of(context).colorScheme.surface));
    final label = shift.shortLabel;

    return AnimatedContainer(
      key: key,
      duration: AppMotion.durMed,
      curve: AppMotion.curveFade,
      padding: EdgeInsets.symmetric(
          horizontal: (compact ? 4 : _chipPadH) * s,
          vertical: AppTokens.padChipV * s),
      decoration: BoxDecoration(
        color: color.withValues(alpha: fill),
        borderRadius: BorderRadius.circular(AppTokens.radiusS),
        border: Border.all(
            color: solid ? color : color.withValues(alpha: 0.45)),
      ),
      // 文字套一层 `scaleDown`：简称是用户可改的（可能两个字、三个字），系统
      // 字号也可能被放大 —— 光按「字数 × 基准字号」算可用宽度是**零余量**的，
      // 差一点点就退化成省略号，再多一点整串字都放不下、只剩一个空胶囊
      // （v0.7.1 真机实测：两字简称显示成「上…」，系统字号放大后直接空白）。
      // 交给 FittedBox 按实际排版缩，放得下就一个像素都不缩。
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          maxLines: 1,
          style: AppTokens.scaled(AppTokens.cellShift, s).copyWith(color: ink),
        ),
      ),
    );
  }

  /// 「今天」徽章：实心主色 + 白字。
  ///
  /// 完整信息卡与小窗那张精简卡**共用** —— 两处各写一份的话，迟早长成两个样。
  Widget _todayBadge(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.spaceSm, vertical: AppTokens.padChipV),
        decoration: BoxDecoration(
          // 实心主色 + 白字。原来是「主色 14% 淡底 + 主色字」，
          // 实测对比度 3.84:1（深色下 2.93:1），低于 AA 的 4.5:1。
          color: Theme.of(context).colorScheme.primary,
          borderRadius: BorderRadius.circular(AppTokens.radiusL),
        ),
        child: Text(
          L10n.today,
          style: AppTokens.microStrong.copyWith(color: Colors.white),
        ),
      );

  /// 「已调班」徽章：这天被单独调动过。
  ///
  /// 形状抄同一行的邻居 —— **「N 项待办」徽章那套配方**（14% 淡染底 + 45% 同色
  /// 描边 + `radiusL` + `inkFor` 文字，见 `_todoHintBadge`），只是不带图标。
  /// 原来这里是一句**裸 `Text`**，而同一行另外两个徽章（「今天」「N 项待办」）
  /// 都是胶囊 —— 三种形状并排看着就散。
  ///
  /// 完整卡与小窗的精简卡**共用**。小窗那张尤其需要它：那里格子窄到画不出胶囊、
  /// 圆点根本不会出现，信息卡是唯一还能承载这个标记的地方。
  ///
  /// 胶囊比裸文字高，所以它在**完整卡**里的高度必须进定高模型：见
  /// `info_card_metrics.dart` 的 `_adjustedBadgeH` 与 `hasOverrideHint`。
  Widget _adjustedBadge(BuildContext context, Color primary) => Container(
        key: const Key('info-card-adjusted'),
        padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.spaceSm, vertical: AppTokens.padChipV),
        decoration: BoxDecoration(
          color: primary.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(AppTokens.radiusL),
          border: Border.all(color: primary.withValues(alpha: 0.45)),
        ),
        child: Text(
          L10n.adjusted,
          style: AppTokens.microStrong.copyWith(
              color: AppTokens.inkFor(
                  primary,
                  Color.alphaBlend(primary.withValues(alpha: 0.14),
                      Theme.of(context).colorScheme.surface))),
        ),
      );

  /// 信息卡日期行上的「N 项待办」提示。
  ///
  /// 形状与同一行的「今天」徽章对齐（同内边距、同圆角），颜色走「信息胶囊」那套
  /// 淡染配方（14% 底 + 45% 描边 + `inkFor` 文字）—— 同一行两个徽章等高等形，
  /// 只有轻重不同。高度与「今天」徽章一样是 12px 文字那一档，所以日期行的高度
  /// 不因它而变。
  Widget _todoHintBadge(BuildContext context, int count) {
    final accent = Theme.of(context).colorScheme.primary;
    final ink = AppTokens.inkFor(
        accent,
        Color.alphaBlend(accent.withValues(alpha: 0.14),
            Theme.of(context).colorScheme.surface));
    return Container(
      key: const Key('info-card-todo-hint'),
      padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.spaceSm, vertical: AppTokens.padChipV),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppTokens.radiusL),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(AppIcons.todo,
              size: AppTokens.iconSm, color: ink),
          const SizedBox(width: AppTokens.gapIconText),
          Text(L10n.todoCount(count),
              style: AppTokens.microStrong.copyWith(color: ink)),
        ],
      ),
    );
  }

  /// 信息卡上的「法定节假日 + 节日名」红色胶囊。
  ///
  /// **配方与「其他班组」色块同一套**（14% 淡染底 / 45% 描边 / `radiusS` /
  /// 文字走 [AppTokens.inkFor]）—— 两者是同一类「信息胶囊」，没理由两套。
  /// 这里原来单独一套（12% / 35% / `radiusL` / 原色字），原色红压在同色淡底
  /// 上只有 3.46:1（浅色）/ 3.37:1（深色），两套主题都够不到 AA 的 4.5:1；
  /// 调度色块那条路径正是为此才走 `inkFor`。
  ///
  /// 图标 + 「法定节假日」+ 节日名**一行**放下：徽章自占一行，宽度不再是稀缺
  /// 资源，不必再拆成上下两行、也不必把标签缩到 9px。大小与字重（12/w600 对
  /// 14/w700）留给主次关系。
  Widget _holidayBadge(BuildContext context, String name) {
    final surface = Theme.of(context).colorScheme.surface;
    final ink = AppTokens.inkFor(
        AppTokens.holiday,
        Color.alphaBlend(
            AppTokens.holiday.withValues(alpha: 0.14), surface));
    return Container(
      key: const Key('info-card-holiday-badge'),
      padding: const EdgeInsets.symmetric(
          horizontal: 8, vertical: AppTokens.padChipV),
      decoration: BoxDecoration(
        color: AppTokens.holiday.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppTokens.radiusS),
        border: Border.all(color: AppTokens.holiday.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(AppIcons.holiday, size: AppTokens.iconSm, color: ink),
          const SizedBox(width: AppTokens.gapIconText),
          Flexible(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: L10n.legalHoliday,
                    style: AppTokens.microLabel.copyWith(color: ink),
                  ),
                  const TextSpan(text: '  '),
                  TextSpan(
                    text: name,
                    style: AppTokens.labelStrong.copyWith(color: ink),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BoxDecoration(
      color: isDark
          ? Colors.white.withValues(alpha: 0.06)
          : Colors.white.withValues(alpha: 0.92),
      borderRadius: _cellRadius,
      border: Border.all(
        color: isDark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.black.withValues(alpha: 0.06),
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ],
    );
  }

  /// 那枚块**摆在哪儿**。两档各一棵树：
  ///
  /// · **标准档**：`AnimatedPositioned` 自己走 —— 那棵树**一个字节都没动**。
  /// · **液态档**：位置由我们算（`_flightPos`），因为滑行时的速度与挤压场都要那个
  ///   中间位置，而 `AnimatedPositioned` 不把它交出来（见 `_syncBlockFlight`）。
  ///
  /// 两棵树用**同一套曲线与时长**（`_blockSlideCurve` / `_blockSlideDuration`），
  /// 所以两档飞起来一样快、一样刹车。
  Widget _blockPlacement(BuildContext context, double cellW, double cellH,
      double left, double top) {
    if (liquidGlassActive.value) {
      // 位置每帧都在变 —— 走通知源，**整页不跟着重建**。
      //
      // ⚠️ **`Stack` 的孩子必须是 `Positioned`**：`FrameBuilder` 直接塞进去会让那
      // 一块变成「非定位孩子」，布局当场错。所以外面套 `Positioned.fill`，由 builder
      // 返回的**内层 `Stack`**（`clipBehavior: Clip.none`，让透镜照旧能鼓到格子外）
      // 去摆那个真的 `Positioned`。外层那个 Stack 的裁剪行为因此与今天一字不差。
      return Positioned.fill(
        child: FrameBuilder<BlockFrame>(
          listenable: _blockFrame,
          builder: (BuildContext context, BlockFrame f, Widget? _) => Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned(
                left: f.pos.dx,
                top: f.pos.dy,
                width: cellW,
                height: cellH,
                // ⚠️ **透镜本体必须在这里现建**（不能在 builder 外面建好再传进来）：
                // 它每帧要一个新速度（`_blockFrame.value` 刚写进去的那一份），而同一个
                // widget **实例**是不会被重建的 —— 建在外面等于把它冻在第一帧的速度上
                // （v0.10.17 那条「滑行中彩边亮起来」的用例当场抓到过）。
                child: AnimatedScale(
                  // ⚠️ 液态档**钉在 1.0**：按住那个动作改由「四面鼓出 + 浮起阴影」
                  // 承担（`CalendarLens` 的升程），两个叠在一起就重了。
                  scale: 1.0,
                  duration: AppMotion.durMed,
                  curve: AppMotion.curveOvershoot,
                  child: _glassBlock(context, cellW, cellH),
                ),
              ),
            ],
          ),
        ),
      );
    }
    // 标准档：位置由 `AnimatedPositioned` 自己走，**那棵树一个字不改**
    // （`scale` 仍是 `_pressed` 那 1.22）。
    return AnimatedPositioned(
      duration: _dragActive ? Duration.zero : _blockSlideDuration,
      curve: _blockSlideCurve,
      left: left,
      top: top,
      width: cellW,
      height: cellH,
      child: AnimatedScale(
        scale: _pressed ? 1.22 : 1.0,
        duration: AppMotion.durMed,
        curve: AppMotion.curveOvershoot,
        child: _glassBlock(context, cellW, cellH),
      ),
    );
  }

  /// 可拖拽的玻璃选择块（与格子同 inset、同圆角，精确覆盖）。
  Widget _glassBlock(BuildContext context, double cellW, double cellH) {
    final accent = Theme.of(context).colorScheme.primary;
    // 液态档：一枚真的玻璃透镜（按住四面鼓出、拖动跟速度形变、边缘挤过格子里的字）。
    // 它替下的是那个 1.22 的等比放大 —— 标准档那棵树上那条路径一个字没动。
    if (liquidGlassActive.value) {
      return CalendarLens(
        // 与标准档那一枚**同一个 key**：它就是「选中块」这一个东西，
        // 两个档位各是一棵树，但对外（单测、工装）是同一个身份。
        key: const Key('calendar-selection-block'),
        size: Size(cellW, cellH),
        liftTarget: (_pressed || _dragActive) ? 1 : 0,
        // 速度的**两条来路**都从这一个入口进去：手指在拖（`onPanUpdate` 的帧间
        // 差分），以及那枚块自己在滑行（`_onFlightTick` 算的）。两处都是每帧一个新
        // 采样，所以 `CalendarLens` 那边那条「别把陈旧的值反复灌回来」照样成立。
        // 这两个值每帧都在变，从通知源现读（`_publishFrame` 刚写进去的那一份）。
        velocityLive: _blockFrame.value.live,
        velocity: _blockFrame.value.velocity,
        isDark: Theme.of(context).brightness == Brightness.dark,
        accent: accent,
      );
    }
    return Container(
      key: const Key('calendar-selection-block'),
      margin: const EdgeInsets.all(_cellInset),
      decoration: BoxDecoration(
        borderRadius: _cellRadius,
        // 14% 是全 app 的淡染约定值。这里从前是 13% —— 拖动选范围时
        // 范围底色（14%）会紧贴这一块，两个值同屏只显得脏。
        color: accent.withValues(alpha: 0.14),
        border: Border.all(color: accent, width: 2),
        // **没有 boxShadow**，这是有意的，别加回来。
        //
        // 这一层画在网格**之上**（Stack 的后一个 child），所以它必须是半透明的
        // —— 不透明就把选中那格的日期、班次胶囊、农历全糊掉了（试过，格子直接
        // 变空）。而正因为它是半透明的，一旦有 `boxShadow`（主色 25%），阴影就会
        // 从块**内部**透出来再叠一层：格子内部实际吃到约 33% 的主色，而不是
        // 设计要的 13%。
        //
        // 后果是选中那格的**实心班次胶囊被洗掉色相**：橙 `#FF9F0A` 洗成棕
        // `#C28758`，蓝 `#4C8DFF` 会和主色块糊成一片。而「选中那格的班次最抢眼」
        // 正是实心胶囊的全部意义。
        //
        // 想在块外留光晕也不行：阴影只能画在内容之上，才会被看得见；画在内容
        // 之下就会被格子自身近乎不透明的卡片底（白 92%）盖住。所以这里二选一，
        // 选保住胶囊的色相 —— 「选中」这个信号由 2px 主色描边 + 13% 淡染承担，
        // 它们本来就扛得住。
      ),
    );
  }

  /// 完整信息卡里的一行班次（主方案或某条叠加）。
  ///
  /// 只有一条主方案时与从前那一行逐键一致；叠加时每行前面带来源名、各自可点开
  /// 调整自己那一套方案。行高按一行的自然行高钉死（`info_card_metrics` 同源）。
  Widget _infoShiftRow(
      BuildContext context, DayShift entry, DayExtra? extra,
      {required bool showSource,
      required bool isFirst,
      required Color primary,
      required Color muted}) {
    final suffix = isFirst ? '' : '-${entry.slot}';
    final canAdjust = entry.schedule.classes.isNotEmpty;
    // 整天请假替换（B1）：显示层把这一轨换成假别名，数据层不变。
    final fullDayLeave = isFullDayLeave(entry.shift, extra);
    final shift = displayShiftOf(entry.shift, extra);
    final displayColor = _displayColor(entry.displayColor, entry.shift, extra);
    return GlassPressable(
      key: isFirst
          ? const Key('info-card-shift-entry')
          : Key('info-card-shift-entry$suffix'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: canAdjust
            ? () => entry.isManual
                ? _editManualShift(_selected)
                : adjustDays(_selected, _selected, lane: entry)
            : null,
        child: Row(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                  color: displayColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SizedBox(
                height: _oneLineHeight(context, AppTokens.titleStrong),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                    key: isFirst
                        ? const Key('info-card-shift-line')
                        : Key('info-card-shift-line$suffix'),
                    TextSpan(
                      children: [
                        if (showSource)
                          TextSpan(
                            text: '${entry.sourceLabel} · ',
                            style: AppTokens.microText.copyWith(
                              color: muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        TextSpan(
                          text: shift.name,
                          style: AppTokens.titleStrong.copyWith(
                            color: AppTokens.inkFor(displayColor,
                                Theme.of(context).colorScheme.surface),
                          ),
                        ),
                        if (!fullDayLeave &&
                            shift.startMinute != null &&
                            shift.endMinute != null)
                          TextSpan(
                            text: '  ${_timeRange(shift)}',
                            style: AppTokens.rowPrimary,
                          ),
                        if (!fullDayLeave)
                          TextSpan(
                            text: '   ${alarmNote(shift)}',
                            style:
                                AppTokens.rowSecondary.copyWith(color: muted),
                          ),
                        if (extra != null && extra.leaveMinutes > 0)
                          TextSpan(
                            text:
                                '   ${L10n.extraLeaveLine(extra.leaveMinutes, kind: extra.leaveKind, days: extra.effectiveLeaveDays)}',
                            style: AppTokens.rowSecondary
                                .copyWith(color: primary),
                          ),
                        if (extra != null && extra.overtimeMinutes > 0)
                          TextSpan(
                            text:
                                '   ${L10n.extraOvertimeLine(extra.overtimeMinutes)}',
                            style: AppTokens.rowSecondary
                                .copyWith(color: primary),
                          ),
                      ],
                    ),
                    maxLines: 1,
                  ),
                ),
              ),
            ),
            if (entry.adjusted)
              Padding(
                padding: const EdgeInsets.only(left: AppTokens.spaceSm),
                child: _adjustedBadge(context, primary),
              ),
            if (canAdjust)
              Padding(
                padding: const EdgeInsets.only(left: AppTokens.spaceSm),
                child: AppIcon(AppIcons.chevronNext,
                    key: isFirst
                        ? const Key('info-card-shift-chevron')
                        : Key('info-card-shift-chevron$suffix'),
                    size: AppTokens.iconSm,
                    color: muted),
              ),
          ],
        ),
      ),
    );
  }

  /// 底部玻璃信息卡（完整分行）。
  ///
  /// [maxOuterHeight] 是「网格优先」给卡片的高度上限（竖屏版式算好传进来；
  /// 右栏 / 小窗传 null = 不设上限）。卡片自然高度超过它时按它截断，并把卡内
  /// 节奏收紧一档（内边距 12→8、段距 8→4），把当天的内容装回去 —— 于是
  /// 「特大字号 + 六行月份」也不会再把网格最后一行裁掉。
  Widget _infoCard(BuildContext context, ScheduleChain? chain,
      {bool inSidePane = false, bool compact = false, double? maxOuterHeight}) {
    final lunar = lunarOf(_selected);
    // 这天的请假 / 加班与调班备注都按方案存；下面由层视图模型统一挑出当前筛选
    // 可见的几轨以及各自的记录。
    final extras = ref.watch(dayExtrasProvider).valueOrNull ??
        const <int, Map<int, DayExtra>>{};
    final notes =
        ref.watch(dayNotesProvider).valueOrNull ?? const <int, Map<int, String>>{};
    final laneFilter = _effectiveLaneFilter(chain);
    final view = buildLaneDayView(
      chain: chain,
      date: _selected,
      filter: laneFilter,
      extras: extras,
      notes: notes,
    );
    // 这一屏讲的是**选中那天**，所以取那天所属的方案（按当前筛选）。
    final daySchedule = view.daySchedule;
    // 当前筛选下这天生效的轨（全部层 = 主方案 + 叠加）。
    final entries = view.entries;
    // 真值：空白表（跟随法定节假日）**没有班次定义**，这里就是 null —— 于是
    // 信息卡、小窗精简卡都不替它写「上班」。
    //
    // 别退回「给空白表合成一个班次」那一版（v0.9.15 试过）：那是拿显示去迁就判据。
    // 「有没有班表在管」是**另一件事**，由 `view.hasSchedule` 回答（只有
    // 「整月没有任何班表」时才写「这段时间没有排班」）。
    final shift = entries.isEmpty
        ? null
        : displayShiftOf(
            entries.first.shift,
            view.entryExtras.isEmpty ? null : view.entryExtras.first);
    final fallbackExtra = view.fallbackExtra;
    final isToday = _selected == dateOnly(appNow());
    final muted = AppTokens.inkMuted(context);
    // 「信息胶囊」那套配方一律走主色（「今天」「N 项待办」「已调整」同一族），
    // 与下面的 `accent`（跟着当天第一条班次色走）不是一回事。
    final primary = Theme.of(context).colorScheme.primary;
    final accent = entries.isNotEmpty
        ? _displayColor(entries.first.displayColor, entries.first.shift,
            view.entryExtras.isEmpty ? null : view.entryExtras.first)
        : primary;

    // 短屏（手机横屏 / 小窗）走单行紧凑版：360×360 这类窗口里网格才是主角，
    // 完整信息卡（约 340 高）会把网格挤到只剩一条缝。这里保留
    // 「哪天 · 什么班 · 几点到几点」，带上闹钟图标；农历、今天徽章与其他
    // 班组收起来 —— 网格上本来就直接画着班次与农历，信息没有丢。
    if (compact) {
      final timeText =
          (shift != null && shift.startMinute != null && shift.endMinute != null)
              ? _timeRange(shift)
              : null;
      final isAdjusted = entries.isNotEmpty && entries.first.adjusted;
      final singleExtra =
          entries.isEmpty ? fallbackExtra : view.entryExtras.first;
      return Padding(
        // 右栏里没有底部悬浮控件要躲：那一栏外面的 `kNavCapsuleInset` 已经让过位，
        // 这里再留 76 就是双份空白（卡片被顶到栏底外面）。
        // design-tokens-ignore: 短屏信息卡底部让位 76（与 _kInfoCardBottomInset 96 同族），不是节奏间距
        padding: EdgeInsets.fromLTRB(16, 8, 16, inSidePane ? 8 : 76),
        // 与完整信息卡那行班次**同一条规则**：`GlassPressable` 承载按压缩放
        // （它自己没 `onTap`），点击由 `GestureDetector` 拿 —— 这条玻璃卡套
        // `InkWell` 会凭空多一圈水波纹，最扎眼（完整卡那段说明了同一条；spec §7）。
        child: GlassPressable(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: (entries.isEmpty || entries.first.schedule.classes.isEmpty)
                ? null
                : () => entries.first.isManual
                    ? _editManualShift(_selected)
                    : adjustDays(_selected, _selected, lane: entries.first),
            child: _cardTrimmed(
              padding: const EdgeInsets.fromLTRB(AppTokens.spaceLg,
                  AppTokens.spaceMd, AppTokens.spaceMd, AppTokens.spaceMd),
              barWidth: 0,
              panel: GlassTile(
              key: const Key('info-card-compact-panel'),
              padding: const EdgeInsets.fromLTRB(AppTokens.spaceLg,
                  AppTokens.spaceMd, AppTokens.spaceMd, AppTokens.spaceMd),
              // 小窗这一档**同时**意味着「不画网格」（见 build 里那条 `isShort`），
              // 所以这张卡就是屏幕上唯一的内容 —— 它得把该说的都说清楚，而不是
              // 像从前那样只挤一行「日期 · 班次 · 时间」。
              //
              // **「已调班」徽章必须在这里。** 小窗下格子里那个圆点根本画不出来
              // （格子窄到画不出胶囊），信息卡是唯一还能承载标记的地方；不给它，
              // 小窗里被调过的日子在界面上就完全没有痕迹了。
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 4,
                        height: 18,
                        decoration: BoxDecoration(
                          // design-tokens-ignore: 4×18 装饰竖条，上面不垫任何文字
                          color: accent,
                          borderRadius:
                              BorderRadius.circular(AppTokens.radiusS),
                        ),
                      ),
                      const SizedBox(width: AppTokens.gapIconTextLg),
                      Flexible(
                        child: Text(
                          // 200dp 宽下带星期那份（「9月18日 星期五」）会被截成
                          // 「9月18…」，读不出日期；今天与否由旁边的徽章说。
                          // 完整卡仍然带星期。
                          L10n.monthDay(_selected),
                          // 折两行、不省略（v0.11.12 的规矩）：这一行旁边还有
                          // 今天徽章与「已调班」徽章，窄窗 + 大字号下一个月日
                          // 都可能放不下 —— 高度这里有的是。
                          maxLines: 2,
                          style: AppTokens.sectionTitle,
                        ),
                      ),
                      if (isToday) ...[
                        const SizedBox(width: AppTokens.spaceSm),
                        _todayBadge(context),
                      ],
                    ],
                  ),
                  // 多轨（主排班 + 附加排班 + 临时班次）在紧凑卡里要显示好几行，
                  // 200×400 小窗下再加上农历会超出卡片 18px。农历本来就是点缀 ——
                  // 单轨保留，多轨让位给每一轨的日期与班次。
                  if (entries.length <= 1) ...[
                    const SizedBox(height: AppTokens.spaceSm),
                    Text(
                      // 用格子用的那个短农历（「初八」），不用 `fullDescription`
                      // —— 后者在 200dp 宽下要三行、截出来是「九…」这种半截字。
                      // 窄窗里要的是「哪天、什么班、调没调过」，农历是点缀。
                      lunar.shortLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTokens.rowSecondary.copyWith(
                        color:
                            lunar.isLegalHoliday ? AppTokens.holiday : muted,
                      ),
                    ),
                  ],
                  if (entries.length == 1) ...[
                    const SizedBox(height: AppTokens.spaceSm),
                    Row(
                      // 顶上对齐：左边色点、右边「名 + 徽章」一行、时间再一行。
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding:
                              const EdgeInsets.only(top: AppTokens.padChipV),
                          child: Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                                color: _displayColor(
                                    entries.first.displayColor,
                                    entries.first.shift,
                                    view.entryExtras.isEmpty
                                        ? null
                                        : view.entryExtras.first),
                                shape: BoxShape.circle),
                          ),
                        ),
                        const SizedBox(width: AppTokens.gapIconText),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                height: _oneLineHeight(
                                    context, AppTokens.rowPrimary),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        entries.first.isOverlay ||
                                                entries.first.isManual
                                            ? '${entries.first.sourceLabel} · ${shift!.name}'
                                            : shift!.name,
                                        key: const Key('compact-shift-name'),
                                        maxLines: 1,
                                        style: AppTokens.rowPrimary,
                                      ),
                                      if (isAdjusted) ...[
                                        const SizedBox(
                                            width: AppTokens.gapIconText),
                                        _adjustedBadge(context, accent),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                              if (timeText != null) ...[
                                const SizedBox(height: AppTokens.gapHair),
                                SizedBox(
                                  height: _oneLineHeight(
                                      context, AppTokens.labelSecondary),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      timeText,
                                      key: const Key('compact-shift-time'),
                                      maxLines: 1,
                                      style: AppTokens.labelSecondary,
                                    ),
                                  ),
                                ),
                              ],
                              if (singleExtra != null && !singleExtra.isEmpty) ...[
                                const SizedBox(height: AppTokens.gapHair),
                                Text(
                                  L10n.dayExtraLine(
                                          singleExtra.leaveMinutes,
                                          singleExtra.overtimeMinutes,
                                          leaveKind: singleExtra.leaveKind) ??
                                      '',
                                  key: const Key('compact-day-extra'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTokens.microText
                                      .copyWith(color: primary),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (entries.first.schedule.classes.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(
                                left: AppTokens.gapIconText,
                                top: AppTokens.padChipV),
                            child: AppIcon(AppIcons.chevronNext,
                                key: const Key('compact-shift-chevron'),
                                size: AppTokens.iconSm,
                                color: muted),
                          ),
                      ],
                    ),
                  ] else if (entries.length > 1) ...[
                    // 多轨紧凑卡行数多：段间距与行间距各收一档，200×400
                    // 特大字号下也能整张装下（原来会溢出 4px）。
                    const SizedBox(height: AppTokens.spaceXs),
                    for (var ei = 0; ei < entries.length; ei++)
                      Padding(
                        padding: EdgeInsets.only(
                            bottom: ei == entries.length - 1
                                ? 0
                                : AppTokens.gapHair),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(
                                  top: AppTokens.padChipV),
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                    color: _displayColor(
                                        entries[ei].displayColor,
                                        entries[ei].shift,
                                        ei < view.entryExtras.length
                                            ? view.entryExtras[ei]
                                            : null),
                                    shape: BoxShape.circle),
                              ),
                            ),
                            const SizedBox(width: AppTokens.gapIconText),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      '${entries[ei].sourceLabel} · ${displayShiftOf(entries[ei].shift, ei < view.entryExtras.length ? view.entryExtras[ei] : null).name}'
                                      '${entries[ei].shift.startMinute != null && entries[ei].shift.endMinute != null && !isFullDayLeave(entries[ei].shift, ei < view.entryExtras.length ? view.entryExtras[ei] : null) ? '  ${_timeRange(entries[ei].shift)}' : ''}',
                                      maxLines: 1,
                                      style: AppTokens.rowSecondary,
                                    ),
                                  ),
                                  if (view.entryExtras[ei] != null &&
                                      !view.entryExtras[ei]!.isEmpty)
                                    Text(
                                      L10n.dayExtraLine(
                                              view.entryExtras[ei]!.leaveMinutes,
                                              view.entryExtras[ei]!
                                                  .overtimeMinutes,
                                              leaveKind:
                                                  view.entryExtras[ei]!.leaveKind) ??
                                          '',
                                      key: Key('compact-day-extra-${entries[ei].slot}'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTokens.microText
                                          .copyWith(color: primary),
                                    ),
                                ],
                              ),
                            ),
                            if (entries[ei].schedule.classes.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(
                                    left: AppTokens.gapIconText,
                                    top: AppTokens.padChipV),
                                child: AppIcon(
                                    AppIcons.chevronNext,
                                    size: AppTokens.iconSm,
                                    color: muted),
                              ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
            ),
          ),
        ),
      );
    }

    // 选中那天还没完成的待办条数。只说数量，不列内容（用户要的只是「今天有
    // 待办」这一眼）。口径抽在 `isPendingTodoOn`（`app_repository.dart`）里 ——
    // 桌面小组件快照的今日待办数与这里必须是同一个判定。
    final pendingTodos = ref
            .watch(eventsProvider)
            .valueOrNull
            ?.where((e) => isPendingTodoOn(e, _selected))
            .length ??
        0;

    // 卡片内容。做成**闭包**而不是直接赋值：它在 `LayoutBuilder` 里才建出来
    // （卡片宽度与「当天富余多少」都要等布局阶段才知道），闭包顺手把上面这些
    // 派生值都捕获了，不必为此抽一层参数长长的私有方法。
    //
    // [sectionGap] 由调用点按「当天富余」算好：普通日子把空出来的那截均摊到三段
    // 间距上，卡片下半截就不会永远空着；被网格预算压住时收到 4。
    // [showCrews] 同理 —— 被压住且当天装不下时，整段「其他班组」收掉，
    // 而不是让它被卡底滚出去（那看起来就是「内容少了一截」）。
    Widget buildContent(
            double sectionGap, bool showCrews, bool denseAux) =>
        Column(
      key: const Key('info-card-content'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            // **必须能收窄。** 这一行是「日期 + 今天徽章 + 待办徽章」三个并排，
            // 而日期这一串（「9月29日 星期二」）没有弹性 —— 系统字号一放大
            // （1.8× 实测）它就顶穿卡片右边缘 76px，把「N 项待办」徽章整个挤出去。
            //
            // 用 `FittedBox(scaleDown)` 而不是 `Flexible + ellipsis`：这一行里
            // 日期与两个徽章都要紧（徽章分别说「今天」和「有几件待办」），
            // 谁也丢不得。放不下时**缩日期**、三个元素全留着；放得下时它一像素
            // 都不动（`scaleDown` 只缩不放）。
            //
            // 高度方向也因此是安全的：`info_card_metrics.dart` 是**按缩放大小的
            // 字号**量这一行的，这里缩完只会更矮，不会把定高撑破。
            //
            // 与紧凑卡那一支（`Flexible` + 省略号）有意不同：那一支窄到 200dp，
            // 缩到那个宽度日期就没法看了，宁可直接省略（那边另有说明）。
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  L10n.monthDayWeekday(_selected),
                  // 设计规格把字重收成「标题 w700 / 强调 w600 / 正文 w500」，
                  // w800 只留给响铃大时钟与角标「今天」，所以日期行走 w700 的
                  // sectionTitle。
                  style: AppTokens.sectionTitle,
                ),
              ),
            ),
            if (isToday) ...[
              const SizedBox(width: 8),
              _todayBadge(context),
            ],
            // 待办提示塞在**这一行**里，不新占一行：这一行本来就有个和它一样高的
            // 「今天」徽章，所以卡片高度（进而格子高度）一像素都不动 —— 信息卡是
            // 定高的，多一行会让六个格子集体矮一截（见 `info_card_metrics.dart`）。
            //
            // 窄屏不显示：三个元素并排在这点宽度里放不下，而挤掉日期的字比少一条
            // 提示更糟（紧凑卡片分支同样把农历、今天徽章都收起来了）。
            //
            // 侧栏（横屏的左右分栏）同样不显示 —— 那一栏比竖屏底栏还窄，
            // 实测这一行会横向溢出 24px。
            if (pendingTodos > 0 &&
                !inSidePane &&
                !AppLayout.of(context).isNarrow) ...[
              const SizedBox(width: AppTokens.spaceSm),
              _todoHintBadge(context, pendingTodos),
            ],
          ],
        ),
        SizedBox(height: sectionGap),
        // 节假日徽章自占一行、农历独占下一行。
        //
        // 这两条曾经并排过，理由是「徽章自占一行的话，放假那天卡片凭空高 24，
        // 上面六个格子就集体矮一截」。但卡片 v0.6.6 起是**定高**的，多出来的
        // 内容由定高吸收、网格不再跟着抖 —— 那条理由已经不成立。代价却是实打
        // 实的：徽章连图标带「法定节假日 · 」有一百多 dp 宽，把农历挤到右边只
        // 剩一半宽度，两行都显示不全（v0.6.7 用户实测）。
        if (lunar.isLegalHoliday) ...[
          _holidayBadge(context, lunar.legalHolidayName),
          // 徽章是给下面这行农历作注解的，贴紧一点成一组。
          const SizedBox(height: AppTokens.spaceXs),
        ],
        Text(
          // 有备注、又被网格预算压住时，农历降成单行短标签，把位置让给备注
          // （v0.14.17，用户 2026-12-14 反馈）。只在「备注真的会被裁」的日子
          // 降级 —— 无备注的日子一个像素不动。节假日名仍在上面那枚徽章里。
          denseAux ? lunar.shortLabel : lunar.fullDescription,
          // 三行封顶（v0.11.12 从 2 提上来）：宽屏一行就够，窄屏 + 大字号下
          // 两行装不完最长的那些农历串 —— 而**不许省略**（设计 §6.2）。
          // denseAux 是唯一例外：短标签本身就只有一行，省略只是兜底。
          maxLines: denseAux ? 1 : 3,
          overflow: denseAux ? TextOverflow.ellipsis : null,
          style: AppTokens.rowSecondary.copyWith(
            color: lunar.isLegalHoliday ? AppTokens.holiday : muted,
          ),
        ),
        // 段与段之间的间距由调用点算好（普通日子把当天富余均摊进来，被网格预算
        // 压住时收到 4）—— 基线值与 `info_card_metrics.dart` 的 `_gapAfterDate` /
        // `_gapBetweenSections` 同步：**卡片高度仍按 8 的基线算**，均摊只花富余。
        SizedBox(height: sectionGap),
        // 班次名、时间、闹钟**同一行**。分开写要两行（一行文字 + 它的间距，
        // 约 26dp），而卡片内部可用高度只有 210dp —— 六班组那种排满的日子
        // 本来就已经被底边裁掉一截（v0.6.7 实测 224dp）。
        //
        // 三段并成一段富文本，是为了让省略号落对地方：各自 Flexible 的话，
        // 剩余宽度会被三等分，最长的时间串（「20:30 – 次日08:30」）反而先
        // 被截掉。并成一段后按「班次名 → 时间 → 闹钟」的顺序从尾部省略，
        // 优先级正好反过来。
        // `shift` 是真值：空白表（跟随法定节假日）这天是 null，走下面「有班表、
        // 但没班次」那一支（什么都不写）。
        if (entries.isNotEmpty)
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) const SizedBox(height: AppTokens.spaceXs),
            _infoShiftRow(
              context,
              entries[i],
              // 每轨显示它自己那套方案的请假 / 加班记录（按方案各自核算）。
              i < view.entryExtras.length ? view.entryExtras[i] : null,
              showSource: entries.length > 1 ||
                  entries[i].isOverlay ||
                  entries[i].isManual,
              isFirst: i == 0,
              primary: primary,
              muted: muted,
            ),
          ]
        // 判据是「**这天有没有班表在管**」，不是「这天有没有班次」。
        else if (!view.hasSchedule)
          Text(L10n.noSchedule,
              style: AppTokens.rowSecondary.copyWith(color: muted)),
        // 没有班次可挂的那天，请假 / 加班摘要单独占一行 —— 它本来在班次那行
        // 富文本尾巴上，没有班次时就没地方显示了。完整换行，不省略。
        if (entries.isEmpty &&
            fallbackExtra != null &&
            (fallbackExtra.leaveMinutes > 0 ||
                fallbackExtra.overtimeMinutes > 0)) ...[
          const SizedBox(height: AppTokens.spaceXs),
          Text(
            L10n.dayExtraLine(
                    fallbackExtra.leaveMinutes, fallbackExtra.overtimeMinutes,
                    leaveKind: fallbackExtra.leaveKind) ??
                '',
            key: const Key('info-card-extra-line'),
            style: AppTokens.rowSecondary.copyWith(color: primary),
          ),
        ],
        // 备注：请假 / 加班备注与调班备注按方案逐行展示，完整折行（不省略）。
        // 这些行与 `info_card_metrics.dart` 量的是同一份 `view.noteLines`。
        for (final line in view.noteLines) ...[
          const SizedBox(height: AppTokens.spaceXs),
          Text(
            line.text,
            key: Key(line.key),
            style: AppTokens.microText.copyWith(color: primary),
          ),
        ],
        if (showCrews) ...[
          SizedBox(height: sectionGap),
          // 标签与色块同一行：标签独占一行要白占 12 + 16 + 6 = 34dp。
          //
          // v0.14.7 起色块**永远一行**（约 22dp 高），放不下就横向滚动 —— 从前
          // 用 `Wrap` 折行，4~6 个班组的日子会多占 1~2 行，而六行月份的网格
          // 恰恰就差这一截：360×780 上最后一行会被裁进卡片下面（用户 2026-11-30
          // 真机实测）。代价是第五、六组的色块要滑一下才看得到，右缘用渐隐提示。
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                // 4 与色块文字的实际起点（padChipV 3 + 描边 1）对齐。
                padding: const EdgeInsets.only(top: AppTokens.spaceXs),
                child: Text(L10n.otherCrews,
                    style: AppTokens.microText.copyWith(color: muted)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ShaderMask(
                  // 右缘渐隐：色块比一行宽时，露出去的那截才读得出「还能滑」。
                  // 只作用在最右边 8%，内容没超宽时它落在空白上，看不出来。
                  shaderCallback: (rect) => const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [Colors.white, Colors.white, Colors.transparent],
                    stops: [0, 0.92, 1],
                  ).createShader(rect),
                  blendMode: BlendMode.dstIn,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        // `showCrews` 在调用点已经保证非空（见那里的判据）。
                        for (final (i, chip)
                            in _otherCrewChips(daySchedule!, _selected).indexed) ...[
                          if (i > 0) const SizedBox(width: AppTokens.spaceSm),
                          chip,
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );

    final padding = inSidePane
        // design-tokens-ignore: 显式 0 边距：这一侧不留白，0 不在节奏档内
        ? const EdgeInsets.fromLTRB(0, 8, 16, 16)
        // 底栏时要给悬浮胶囊让出高度（竖屏 96，短屏 76）；右栏时胶囊在
        // 屏幕底部、与这一栏无关，只需要常规留白。竖屏的 96 = 胶囊高 64
        // + 32 余量：84 时卡片底边几乎贴在胶囊上（v0.6.7 用户实测），
        // 又放开了 12。顶部 8 与 `build` 里算卡片预算用的是同一组常量。
        : const EdgeInsets.fromLTRB(
            16, _kInfoCardTopPad, 16, _kInfoCardBottomInset);

    // 卡片外框宽度要量出来才能算高度（内容区宽度决定农历与色块各占几行），
    // 而宽度只有这里才知道 —— 所以在内边距**里面**再套一层 LayoutBuilder。
    // `buildContent` 是闭包，所以搬进来不必给内容补一长串参数。
    return Padding(
      padding: padding,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final metrics = inSidePane
              ? null
              : _cardMetricsFor(context, chain, constraints.maxWidth, laneFilter);

          // ── 「网格优先」的上限（v0.14.8）────────────────────────────────
          // 卡片自然高度（当月最满的一天）超过竖屏给的预算时按预算截断，并收紧
          // 卡内节奏（内边距 12→8、段距 8→4）把当天的内容装回去。预算由 `build`
          // 里的 `cardBudget` 算好传进来；右栏 / 小窗传 null（不设上限）。
          final double? natural = metrics?.outerHeight;
          final bool tight = !inSidePane &&
              maxOuterHeight != null &&
              natural != null &&
              natural > maxOuterHeight;
          final double? cardHeight =
              metrics == null ? null : (tight ? maxOuterHeight : natural);

          final double vPad = tight ? AppTokens.spaceSm : AppTokens.spaceMd;

          // ── 段间距：把当天的富余均摊出去（v0.14.8）────────────────────
          // 卡高是按当月**最满的一天**定的（点日期不许抖），普通日子于是空出
          // 一截。从前那截由「本月统计」填着，那一行下架之后卡片下半截看着像
          // 少了内容 —— 现在把富余均摊到「日期 / 农历 / 班次 / 其他班组」之间的
          // 三个间距上（每个最多 +12），最满的那天自然回到 8dp 基线。
          //
          // `dayContentHeights` 是**保守**高度（给待办徽章与「已调班」胶囊都留了
          // 位），所以算出来的富余只会偏多：最坏情况是卡片底部多留几个 dp，不会
          // 把内容顶出定高。被网格预算压住（tight）时不均摊，间距收到 4。
          // ── 段间距：把当天的富余均摊出去（v0.14.8）────────────────────
          // 卡高是按当月**最满的一天**定的（点日期不许抖），普通日子于是空出
          // 一截。从前那截由「本月统计」填着，那一行下架之后卡片下半截看着像
          // 少了内容 —— 现在把富余均摊到「日期 / 农历 / 班次 / 其他班组」之间的
          // 间距上（每个最多 +20），最满的那天自然回到基线。
          //
          // `dayContentHeights` 是**保守**高度（给待办徽章与「已调班」胶囊都留了
          // 位），所以算出来的富余只会偏多：最坏情况是卡片底部多留几个 dp，不会
          // 把内容顶出定高。
          //
          // 两档节奏（还是同一套算式）：正常内边距 12 / 段距 8；被网格预算压住时
          // 收成 8 / 4。**两种节奏都要均摊** —— 只收紧不均摊的话，像「大字号」
          // 那种只差 1dp 就被判定为「被压住」的档位，卡片反而会空出一大截。
          final int measuredGaps = 2 +
              ((daySchedule != null && daySchedule.teamCount > 1) ? 1 : 0);
          final double baseGap = tight ? AppTokens.spaceXs : AppTokens.spaceSm;
          final double inner = (cardHeight ?? 0) -
              (tight ? AppTokens.spaceSm * 2 + 2 : AppTokens.spaceMd * 2 + 2);
          final int day = _selected.day;
          final double contentH = metrics != null &&
                  day >= 1 &&
                  day <= metrics.dayContentHeights.length
              ? metrics.dayContentHeights[day - 1]
              : 0;

          // 被压住、当天内容又装不进收紧后的卡内高：**整段**收掉「其他班组」，
          // 而不是让它被卡底滚出去（看起来就是「内容少了一截」）。判据用保守
          // 高度，只会更早收掉、不会迟。
          bool showCrews = measuredGaps > 2;
          if (showCrews && tight && contentH > inner) showCrews = false;

          // 备注优先：只有在「这一天确实有备注」且「卡片已被预算压住、内容
          // 还装不下」时，才把农历降成单行短标签。备注是用户特地写的，
          // 不能因为农历占了三行就被静默裁到卡边下面（卡内滚动没有提示）。
          final bool hasNote = view.noteLines.isNotEmpty || view.hasNoteMarker;
          final bool denseAux = tight && hasNote && contentH > inner;

          double sectionGap = baseGap;
          if (metrics != null) {
            // 度量用的是 8dp 基线；换成收紧档（4）时把差额补回来，再算富余。
            final double contentAtBase = contentH -
                measuredGaps * AppTokens.spaceSm +
                measuredGaps * baseGap;
            final double slack = math.max(0, inner - contentAtBase - 1);
            // 除数必须是 buildContent 里**真实画出的** sectionGap 段数：固定 2 段
            // （日期→农历、农历→班次）+ showCrews 时 1 段。按 measuredGaps-1 算在
            // 单班组（showCrews=false）时得 1，富余被摊两遍，备注会被挤出卡底
            // （v0.15.12，issue #25）。
            final int gaps = 2 + (showCrews ? 1 : 0);
            sectionGap += math.min(slack / gaps, AppTokens.spaceXl);
          }

          final content = buildContent(sectionGap, showCrews, denseAux);

          // 底栏时面板必须**撑满**那个定高盒子。`Stack` 默认 `StackFit.loose`，
          // 只给非定位子节点松约束，面板于是缩到内容高度；而左侧色条是
          // `Positioned(top/bottom: vPad)`，量的却是外面那个定高盒子 —— 两边
          // 各按各的高度走，色条就比卡片长出几十 dp、垂在空白里（v0.6.6 用户
          // 实测：卡片 126 高，色条 212 高）。给面板一层定高，两者才对得上。
          //
          // 右栏那份反过来要贴内容高度：那边没有「撑满」的必要，也就没有空档，
          // 所以不套这层（`metrics` 为 null → 高度交给内容），色条跟着面板走本来就是对的。
          final Widget panel = GlassTile(
            key: const Key('info-card-panel'),
            padding: EdgeInsets.fromLTRB(
                AppTokens.spaceXl, vPad, AppTokens.spaceLg, vPad),
            child: inSidePane
                ? content
                // 兜底：字号被系统放大到装不下（或被网格预算压住）时，卡片内部
                // 滚动，而不是溢出成黄黑条纹。正常字号下内容矮于卡片，这一层
                // 不产生任何滚动。
                : SingleChildScrollView(child: content),
          );
          // v0.14.31：圣诞档在面板外再叠一层整圈环带（`cardTrim`）。
          final Widget trimmed = _cardTrimmed(
            panel: panel,
            padding: EdgeInsets.fromLTRB(
                AppTokens.spaceXl, vPad, AppTokens.spaceLg, vPad),
            barWidth: 6,
          );

          return Stack(
            children: [
              SizedBox(
                key: const Key('info-card-box'),
                height: cardHeight,
                child: trimmed,
              ),
              Positioned(
                left: 0,
                // 上下与面板内边距一致，色条才是「卡片内高」而不是靠边。
                top: vPad,
                bottom: vPad,
                width: 6,
                child: DecoratedBox(
                  key: const Key('info-card-accent-bar'),
                  decoration: BoxDecoration(
                    // design-tokens-ignore: 6dp 宽的装饰色条，上面不垫任何文字
                    color: accent,
                    // 6dp 宽的细长条就是胶囊：圆角取高度的一半。
                    borderRadius: AppTokens.pillOf(6),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }


  /// 圣诞档（v0.14.31）：给信息卡套一层整圈环带 `cardTrim`（只在留白环里画）。
  ///
  /// 内容内缩 = GlassPanel 的 1dp 描边 + 卡片内边距；`StackFit.passthrough` 让
  /// 面板继续拿到与原来完全相同的约束（定高档仍撑满定高），关档直接返回面板 ——
  /// 不插节点、不套 `Stack`、逐像素不变。
  Widget _cardTrimmed({
    required Widget panel,
    required EdgeInsets padding,
    required double barWidth,
  }) {
    if (AppTokens.christmasPalette == null) return panel;
    final EdgeInsets inset = EdgeInsets.fromLTRB(padding.left + 1,
        padding.top + 1, padding.right + 1, padding.bottom + 1);
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: <Widget>[
        panel,
        Positioned.fill(
          child: SeasonalOrnament(
            kind: SeasonalOrnamentKind.cardTrim,
            contentInset: inset,
            barWidth: barWidth,
          ),
        ),
      ],
    );
  }

  /// 其他班组当天班次：色点 + 组名 + 简称，横向换行，6 个班组也放得下。
  List<Widget> _otherCrewChips(ShiftSchedule schedule, DateTime date) {
    final chips = <Widget>[];
    for (var i = 0; i < schedule.teamCount; i++) {
      if (i == schedule.ourTeamIndex) continue;
      final t = schedule.teamShift(i, date);
      if (t == null) continue;
      final name = i < schedule.teamNames.length
          ? schedule.teamNames[i]
          : (L10n.isEn ? 'Team ${i + 1}' : '${i + 1}班');
      chips.add(Container(
        padding: const EdgeInsets.symmetric(
            horizontal: 8, vertical: AppTokens.padChipV),
        decoration: BoxDecoration(
          color: Color(t.color).withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(AppTokens.radiusS),
          border: Border.all(color: Color(t.color).withValues(alpha: 0.45)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration:
                  BoxDecoration(color: Color(t.color), shape: BoxShape.circle),
            ),
            const SizedBox(width: AppTokens.gapIconText),
            Text('$name ${t.shortLabel}',
                style: AppTokens.microLabel.copyWith(
                    // 色块底是班次色 14% 的淡染，字要按它算可读版本。
                    color: AppTokens.inkFor(
                        Color(t.color),
                        Color.alphaBlend(
                            Color(t.color).withValues(alpha: 0.14),
                            Theme.of(context).colorScheme.surface)))),
          ],
        ),
      ));
    }
    return chips;
  }
}

String _timeRange(ShiftClass t) {
  var e = t.endMinute!;
  final nextDay = e > 1440 || e < t.startMinute!;
  if (e > 1440) e -= 1440;
  return L10n.timeRange(formatClock(t.startMinute!), formatClock(e), nextDay);
}

/// 格子角上那个小圆点（右上 = 这天调过班，左上 = 这个班挂了闹钟）。
///
/// spec §7.4：**固定在 3–4dp、不跟格子高度缩放** —— 格子里的字是按格子高等比
/// 缩放的，小窗里缩到 1–2px 就等于没有。这里借间距刻度上的 4dp 一档
/// （`spaceXs`）：光学刻度（`gapHair` / `padChipV` …）最高的 3dp 也在区间内，
/// 但它们表达的是「控件内部两个元素贴合的微距」，用在标记的**尺寸**上语义不对。
Widget _cornerDot({required Key key, required Color color}) => Container(
      key: key,
      width: AppTokens.spaceXs,
      height: AppTokens.spaceXs,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );

/// 「这个班次挂没挂联动闹钟」与「那一行怎么写」已经搬到 `domain/day_summary.dart`
/// （`shiftHasAlarms` / `alarmNote`）—— 桌面小组件的今日卡要用**同一份**，
/// 两处各写一遍必然分岔，而分岔时不报错。
///
/// 信息卡（完整版）在**底栏**时的高度不再是写死的常数，改成按当前月最满的
/// 一天算出来 —— 实现在 `info_card_metrics.dart`，那里写了为什么。
///
/// 这里只留一条约束给下游：**高度必须与「选中哪天」无关**。竖屏下这一页是
/// `Column[顶栏, Expanded(网格), 信息卡]`，格子高度按**剩余空间**算
/// （`calendarCellHeight(availHeight:)`），卡片只要随当天内容长高一像素，
/// 六个格子就集体矮一像素、选下一天再弹回来 —— 点一天晃一次。
///
/// 也不能反过来把网格与卡片解耦（留白、或让网格自己滚动）：v0.6.1 刚把
/// 「网格与信息卡之间的一条空带」消掉，那条空带是明确不接受的。所以卡片
/// 始终撑满自己的盒子，多出来的空间留在卡片内部 —— 它是一块面板，不是一条
/// 会伸缩的条。
///
/// 高度算得准不准由 `calendar_screen_test.dart` 的「点开某天」用例盯着：它把
/// 整月每一天都点一遍，断言高度不变、内容装得下、且贴得够紧。

// 格子高宽比：0.78 = 自然比例，0.62 = 「不许再瘦」的下限比例（越小格子越高）。
const double _cellAspect = 0.78;
const double _cellAspectMin = 0.62;

/// 格子内容在**设计尺寸**下的自然高度：日期 `cellDateSm` 13×1.15 + `gapHair` +
/// 班次胶囊（`cellShift` 13×1.15 + 上下 `padChipV` 各 3 + 描边 1×2）+ `gapHair`
/// + 农历 `tinyLabel` 11×1.15 ≈ 54.6。
///
/// 格子里的字按 `(cellH − 内缩) / 这个值` 等比缩放（见 `_dayCell`），所以它就是
/// 「缩放系数 1.0」的那把尺子。
const double _cellDesignH = 55;

/// 格子字号的缩放上限。再大就喧宾夺主：格子被字填满、格子之间的呼吸感没了。
/// 1.25 是 v0.7.2 从 1.35 调下来的（配合 `cellShift` 15→13），单字胶囊的字号
/// 上限从 20.25 降到 16.25。
///
/// **这条判断只在手机上成立** —— 宽屏档另有一档，见 [_cellMaxScaleWide]。
const double _cellMaxScale = 1.25;

/// 宽屏档（`AppLayout.isWide`）的格子字号上限。
///
/// **为什么宽屏要放开**：格子内容按 `(cellH − 内缩) / _cellDesignH(55)` 等比缩放、
/// 再夹上限。车机上 cellH ≈ 90~120，`(104 − 12) / 55 ≈ 1.67` —— 1.25 那道天花板
/// 早就顶到了，于是「调大字号 / 屏幕更大」都不再让字变大（用户 2026-10-13 报的
/// 第 5 条：字号调到特大，日历界面看着还是小）。1.7 让内容占到格子的约 78%，
/// 仍有呼吸。
///
/// **判据取 `isWide` 而不是 `isWideLandscape`**：宽且矮那一支格子只有 41dp 高，
/// 上限根本不生效，多一个分支只是多一处要维护的东西。
///
/// ⚠️ **这是起手值**（照 1920×720 上 cellH≈90 反推的），出图之后可能还要回来调。
const double _cellMaxScaleWide = 1.7;

/// 格子内容的缩放上限，按档位取（见上面两个常量的说明）。
///
/// 抽成顶层纯函数（公开）是为了能直接断言「按档位分叉」——
/// 与 [calendarCellHeight] 同一个理由。
double cellMaxScale(AppLayout layout) =>
    layout.isWide ? _cellMaxScaleWide : _cellMaxScale;

/// 班次胶囊的左右内边距。用最小的一档栅格（4）：这里装的是 1–2 个字的简称，
/// 信息卡色块那 8 会让单字胶囊的宽度接近文字的两倍，手机上（格内容宽约 52）
/// 就装不下。v0.7.3 从 6 收到 4 —— 配合字号 13→12，让两个字也留得出余量。
const double _chipPadH = AppTokens.spaceXs;

/// 胶囊与格子左右边缘的**硬边距**。
///
/// 简称是用户可改的（两个字、甚至三个字），胶囊宽度会随字号缩放长到「内容宽」
/// 为止 —— 那样它就**贴住格子边**，与选中滑块一起看很挤（用户实测反馈）。
/// 这里两侧各留一条硬边距，放不下就由胶囊内的 `FittedBox` 缩文字，而不是撑满。
const double _chipSideGap = 4;

/// 画胶囊所需的最小内容宽度。单字胶囊在设计尺寸下自然宽
/// `_chipPadH`×2 + 描边 1×2 + 13 = 27，留一点余量取 34。
/// 小窗（200 宽）格子内容宽只有 21，落到这条线以下就退回纯色文字。
const double _chipMinContentW = 34;

/// 格子高的下限 = **格子里的三行字实测要多高**。
///
/// 不画胶囊的那一支（无班次方案、小窗）是日期 `cellDateSm` 13 + `gapHair` 2 +
/// 班次简称 `microStrong` 12 + `gapHair` 2 + 农历 `tinyLabel` 11，三者都自带
/// `height: 1.15` 压过行盒：≈ 45.4，再加格子自身 `_cellInset` 上下各 2 一共 4
/// —— 约 49.4，稳稳落在 58 之内。
///
/// 画胶囊那一支高一些（内容 ≈ 54.6、加内缩约 58.6），**正好贴着这道下限**：
/// 多出来的零点几像素由 `_dayCell` 那层 `FittedBox` 按需缩掉，肉眼看不出来，
/// 所以这里不为它抬低下限。
///
/// **曾经是 80**，那是 `height: 1.15` 压行盒之前按 M3 默认行高 1.5 标定的
/// （27 + 2 + 18 + 2 + 16.5 + 4 ≈ 70，再垫到 80）。行盒压紧后这个数一直没
/// 跟着降，于是下限反过来把**网格**顶出了视口：400×869 的手机上网格视口
/// 只有 405dp，五行的月份被顶到 26+5×80=426（溢出 21dp）、六行的顶到 506
/// （溢出 101dp），最后一行被 `SingleChildScrollView` 裁在信息卡上沿 ——
/// 用户看到的就是「最后一行被卡片压住」（v0.6.5 实测）。
///
/// 下限只该管「三行字装不装得下」，不管别的；把它抬到内容需求之上，就等于
/// 让网格自己制造溢出。真正的兜底是外层那个滚动容器：空间确实不够时滚动，
/// 而不是把每一格都撑破视口。
///
/// 字号被系统放大时格子**不会**跟着长高，那是 `_dayCell` 里那层
/// `FittedBox` 的事 —— 内容按需缩，不由这个下限兜。
///
/// **v0.14.7 从 58 收到 55**：360×780（系统栏 24/48）上六行月份要把「顶栏 +
/// 信息卡 + 胶囊让位」之外的全部空间留给 6 行，58 那一档永远差 3~10dp、最后一行
/// 被裁进卡片下面（用户 2026-11-30 真机实测）。55 让每行再让 3dp，胶囊那一支
/// 多出来的 3.6dp 由 `_dayCell` 的 `FittedBox` 按 0.94× 缩掉，肉眼看不出来。
/// **再往下就别动了**：0.78× 的日期已经是 10dp 上下，再小就真的读不出。
const double _minCellH = 55;

/// 「差一点点就装得下」时，每行最多让出多少 dp。
///
/// 起因：2026-11-05 把视觉工装的字体钉成仓库内的 Noto Sans CJK 之后，360×780
/// 特大档的信息卡比原来（等线）高 2dp，网格可用高度从 316 掉到 314，而
/// `_weekdayH + 5 × _minCellH = 26 + 290 = 316` —— 正好多 2dp，网格于是多出一条
/// 「滑一下才看到最后一行」的滚动条（探针实测 `maxScrollExtent == 2.0`）。
///
/// 2dp 的滚动条对用户没有意义，格子少 0.4dp 也看不出来；但差得多就必须照旧滚动
/// （那是「真的装不下」，见下面 [_minCellH] 的理由）。所以只吃掉**每行 ≤1dp** 的差额。
const double _cellFitTolerance = 1.0;

/// 日历格子高度：**宽高共同决定**。
///
/// 抽成顶层纯函数是为了能直接断言「横屏进入压缩分支」——
/// `SingleChildScrollView` 的尺寸是它的视口（等于可用高度），不是内容高度，
/// 拿它测不出压缩。
///
/// 空间富余时拉高，但不超过 [_cellAspectMin] 那道「不许再瘦」的比例；
/// 空间不足时**压缩到够用**，但不低于可读下限。
///
/// 原来空间不足时直接取 `cellW / _cellAspect`（只按宽度算）：横屏下 cellW 大
/// → 格子高 160 → 一个月六行要 960px，一屏只看得到一行多。那道「不许再瘦」
/// 的下限只在富余时生效、不足时反而没有任何压缩通道，逻辑正好反了。
///
/// [_minCellH] 那道下限**必须作用在最终值上**，不能只挂在其中一个分支里。
/// 宽屏上 `cellW / aspectMin` 大，走富余分支不会低于下限；窄屏（小窗 200 宽
/// 时 cellW ≈ 25）上它只有 54，于是富余分支返回一个**比格子里的三行字还矮**
/// 的高度 —— 每个格子都会 BOTTOM OVERFLOWED。下限是「装不下三行字」这件事
/// 决定的，跟走哪个分支无关。
double calendarCellHeight({
  required double cellW,
  required double availHeight,
  required int weekRows,
  required double weekdayH,
  double aspectMin = _cellAspectMin,
}) {
  final naturalCellH = cellW / _cellAspect;
  final fillCellH = (availHeight - weekdayH) / weekRows;
  final shrunk = fillCellH >= naturalCellH
      ? math.min(fillCellH, cellW / aspectMin)
      : fillCellH;
  final fitted = math.max(shrunk, _minCellH);
  // 差一点点就装得下时，让格子吃掉那点差额，而不是多出一条滚动条。
  // 判据按「每行」算：差额摊到每一格不超过 [_cellFitTolerance] 才算「差一点点」。
  final overflow = weekdayH + weekRows * fitted - availHeight;
  if (overflow > 0 && overflow / weekRows <= _cellFitTolerance) {
    return fitted - overflow / weekRows;
  }
  return fitted;
}

/// 换月动画里的一「页」（网格，或年月胶囊里那几个字），带着**它自己那个月**。
///
/// 带月份只为一件事：`_monthSlide` 的 `transitionBuilder` 一次拿到两个孩子 —— 进来
/// 的新月份、出去的旧月份 —— 而两者的滑动方向相反（进来的从翻页那一侧滑入，出去的
/// 往另一侧滑走）。`AnimatedSwitcher` 给两个孩子的 `animation` 是同一个（一个正向、
/// 一个反向），`animation` 本身分不出谁是谁，让每个孩子自己带上月份就分得清了。
/// 换月转场里**每帧**回调一次 —— 好让「换月」也能算进「有没有东西在动」。
///
/// 存在的理由：`AnimatedSwitcher` 的 `transitionBuilder` 只在 **build** 时跑一次，而
/// 转场里用的是同一个 `_MonthPane` 实例（子树不重建），所以父层拿不到「动画还在跑」
/// 这件事。而 `AnimatedBuilder` 会跟着 `animation` 每帧重建 —— 这就是那个信号。
///
/// ⚠️ 回调写在 **build 里**是安全的：它落到 [CalendarScreen] 的 `_markInteracting`，
/// 而那一处只写一个 `ValueNotifier`（监听者只起停 `Timer`、不 `setState`）——
/// 与 `_gridBody` 那个布局阶段的 `publishSilently` 同一条理由。
/// ⚠️ `animation.isCompleted` 之后不再回调，光晕才恢复得起来。
class _MonthRollWatcher extends StatelessWidget {
  const _MonthRollWatcher({
    required this.animation,
    required this.onFrame,
    required this.child,
  });

  final Animation<double> animation;
  final VoidCallback onFrame;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (BuildContext context, Widget? child) {
        if (!animation.isCompleted) onFrame();
        return child!;
      },
      child: child,
    );
  }
}

class _MonthPane extends StatelessWidget {
  const _MonthPane({super.key, required this.month, required this.child});

  final DateTime month;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

