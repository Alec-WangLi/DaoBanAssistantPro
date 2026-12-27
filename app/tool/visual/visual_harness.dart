// app/tool/visual/visual_harness.dart
//
// 视觉渲染工装：把界面在**真字体**下渲染成 PNG，供人工审阅与前后对比。
//
// 为什么需要它：`flutter test` 默认字体把每个字形都画成方块，于是 widget 测试
// 只能断言「节点在不在」「文本是什么」，看不出「第二个字被裁掉」「行盒比格子高
// 出几像素」「这个间距很丑」——只有肉眼能发现的问题。这里把真字体装上、屏幕尺寸
// 钉死，让界面变成一张可看的图。
//
// 这不是像素回归基线：不比对、不失败，只产出渲染物。产物落在 gitignored 的
// `app/build/visual/`，用 `flutter test tool/visual/render_screens_test.dart` 生成。
//
// 字体是**探测**来的，不是写死的路径——换台机器跑不动时，缺哪一类会在输出里
// 明确写出来，而不是悄悄退回方块字。
//
// 这个文件放在 tool/ 而不是 test/，是为了不被 `flutter test` 默认跑起来（它只出图，
// 不是断言集）。代价是分析器不把它当测试代码看，于是 SharedPreferences 的
// setMockInitialValues 会被误报——实际调用方就是 `flutter test`。
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/app_info.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/glass/glass.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/layout.dart';
import 'package:shiftassistantpro/core/theme/app_theme.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/monthly_pattern.dart';
import 'package:shiftassistantpro/domain/day_extra.dart';
import 'package:shiftassistantpro/domain/recurring_todo.dart';
import 'package:shiftassistantpro/domain/schedule_chain.dart';
import 'package:shiftassistantpro/domain/schedule_template.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/state/app_settings.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

// 插件通道的桩搬到了 `test/support/plugin_channels.dart`（`test/` 下的用例也要
// 用它 —— 凡是要 pump 主壳的都会撞上「首帧后请求权限」那个没人接的异步异常）。
// **`import` 给本文件自己用（`pumpScreen` 里要调），`export` 给下游用** ——
// 两者都要，`export` 不会把名字引进本文件。`export` 必须待在所有声明之前。
import '../../test/support/plugin_channels.dart';
import 'package:shiftassistantpro/core/clock.dart';
import 'device_matrix.dart';

export '../../test/support/plugin_channels.dart';
// 设备矩阵（逻辑尺寸 / DPR / 系统栏 / 来源）是唯一来源，定义在 device_matrix.dart；
// 既有常量名（kVisualSize / kFoldOpenSize / …）继续从这里可见，调用点不用改 import。
export 'device_matrix.dart';

/// 出图倍率（PNG 取像倍率）。2.0 让文字边缘干净，同时 PNG 还不至于大到没法一眼看完。
/// 与设备档位自身的 DPR（[DeviceProfile.dpr]）是两回事：后者决定逻辑 dp ↔ 物理像素。
const double kVisualDpr = 2.0;

/// 产物目录（相对 `app/`，即运行 `flutter test` 时的工作目录）。
///
/// 不是 `const`：宣传图脚本（`tool/promo/`）要在 main() 里把它改成
/// `build/promo`，免得把宣传用的截图混进回归工装的产物里。回归工装自己不碰它。
String kVisualOutDir = 'build/visual';

// ---------------------------------------------------------------------------
// 字体
// ---------------------------------------------------------------------------
//
// 三份字体**在仓库里**（`app/test/fonts/`），本地与 CI 读同一份字节 —— 量尺只有一把。
//
// 为什么不探 SDK 了：`flutter test` 用的那两个英文字体住在
// `$FLUTTER_ROOT/bin/cache/artifacts/material_fonts`，而 CI 的 flutter-action 还原
// 缓存之后那个目录**是空的**（2026-11-05 run 42030769732 实测：Noto 的 19MB 与 Droid
// 的 4MB 都装上了，只有这个目录不存在）。原来那套「从可执行文件向上找 + FLUTTER_ROOT
// 兜底」的两条路指向的是同一个空目录，于是 CI 上量到的是方块的宽度，8 条「文字放不放
// 得下」的用例一起红，报错还指向 `header-single-row` 找不到 —— 与真因毫无关系。
//
// 为什么是 Noto 而不是等线：等线（Deng.ttf）是 Windows 自带字体，不能随仓库分发；
// Noto Sans CJK 是 SIL OFL，可以。这份是 `NotoSansCJK-Regular.ttc` 的第 2 个面（SC）
// 的子集：GB2312 全部 6,763 字 ∪ 仓库里实际用到的 1,514 字 = 6,784 字，外加
// 拉丁 / 标点 / 全角区，2,858,516 B。要重抽的话命令见
// `docs/decisions/ui-rules.md` 的「视觉工装的字体」一节。
const String _fontDir = 'test/fonts';
const String _latinPath = '$_fontDir/roboto-regular.ttf';
const String _iconsPath = '$_fontDir/materialicons-regular.otf';
const String _cjkPath = '$_fontDir/NotoSansSC-Regular.otf';

/// 装上的字体家族名；CJK 走 fallback，拉丁仍用 Roboto。
const String _cjkFamily = 'HarnessCJK';

bool _fontsReady = false;
bool _latinLoaded = false;

/// 实际采用的 CJK 字体路径。
String? loadedCjkFont;

Future<void> _loadFamily(String family, String path) async {
  final bytes = await File(path).readAsBytes();
  final loader = FontLoader(family)
    ..addFont(Future.value(
        bytes.buffer.asByteData(bytes.offsetInBytes, bytes.length)));
  await loader.load();
}

/// 幂等。**必须在 `setUpAll` 里调用**，不能在用例体内。
///
/// 读字体文件是真 I/O，而 `testWidgets` 的用例体跑在 fake_async 的伪造时钟区里
/// ——那里的真 I/O future 不会完成，用例会静默挂死。`setUpAll` 不在那个区里。
Future<void> ensureVisualFonts() async {
  if (_fontsReady) return;
  _fontsReady = true;

  // 缺了就当场抛，缺哪个文件写哪个文件。**不再有「退化到方块继续跑」这条路**：
  // 缺字体时这些用例照样跑、量到的是方块字宽，结果没有意义。工作目录必须是 app/。
  for (final path in [_latinPath, _iconsPath, _cjkPath]) {
    if (!File(path).existsSync()) {
      throw StateError('[visual] 缺字体文件 $path —— 这三份是仓库内资产'
          '（app/$_fontDir/），不该缺。请确认工作目录是 app/。');
    }
  }

  await _loadFamily('Roboto', _latinPath);
  await _loadFamily('MaterialIcons', _iconsPath);
  _latinLoaded = true;

  // `VISUAL_CJK_FONT` 仍是**覆盖**语义（设了就只认它）：留给「想用系统里另一份
  // 中文字体对一下」的场合。不设就用仓库里那份。
  final override = Platform.environment['VISUAL_CJK_FONT'];
  final cjk = override != null && override.isNotEmpty ? override : _cjkPath;
  if (!File(cjk).existsSync()) {
    throw StateError('[visual] VISUAL_CJK_FONT 指向的字体不存在：$cjk');
  }
  await _loadFamily(_cjkFamily, cjk);
  loadedCjkFont = cjk;

  stdout.writeln('[visual] 字体就绪（仓库内）：Roboto + MaterialIcons + $cjk');

  // 玻璃拨到默认的「标准」档再出图 —— 否则看到的是省电档那个不透明填充，
  // 不是真实观感。
  useStandardGlassTier();

  // 每个用例各建一个内存库是有意为之（互不污染），drift 的「重复建库」告警
  // 在这个用法下纯属噪音。
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  // 打赏二维码是 `Image.asset`，解码是异步的；第一张图（浅色）会拍到空白，
  // 后面的变体因为缓存已热才正常。在 setUpAll 的真异步区里先推进 imageCache，
  // 让所有变体都直接命中。
  await _precacheAsset('assets/donate/alipay.png');
  await _precacheAsset('assets/donate/wechat.png');
}

/// 把一张 asset 图片预解码进全局 imageCache。
///
/// `AssetImage` 的缓存键只含 bundle / 名字 / scale，不含 devicePixelRatio，
/// 所以这里用 `ImageConfiguration.empty` 解出来的键与 `Image.asset` 在页面里
/// 用的是同一个 —— 先热一次，后面的 widget 测试就能同步拿到。
Future<void> _precacheAsset(String key) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final completer = Completer<void>();
  final stream = AssetImage(key).resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  listener = ImageStreamListener(
    (_, __) {
      if (!completer.isCompleted) completer.complete();
      stream.removeListener(listener);
    },
    onError: (error, stack) {
      if (!completer.isCompleted) completer.completeError(error, stack);
      stream.removeListener(listener);
    },
  );
  stream.addListener(listener);
  await completer.future;
}

/// 把 CJK 挂到文本样式后面：拉丁仍走 Roboto，缺字时回落到中文字体。
///
/// 用 [TextTheme.apply] 而不是 `ThemeData(fontFamily:)`，是因为前者能同时设
/// fallback 列表；而控件里那些显式写的 `TextStyle(fontSize: 16)` 会 merge 到
/// 环境样式上，把这个 family 列表一并继承过去。
ThemeData _applyVisualFonts(ThemeData theme) {
  final cjk = loadedCjkFont == null ? const <String>[] : const [_cjkFamily];
  final latin = _latinLoaded ? 'Roboto' : null;
  return theme.copyWith(
    textTheme: theme.textTheme
        .apply(fontFamily: latin, fontFamilyFallback: cjk),
    primaryTextTheme: theme.primaryTextTheme
        .apply(fontFamily: latin, fontFamilyFallback: cjk),
  );
}

// ---------------------------------------------------------------------------
// 玻璃档位
// ---------------------------------------------------------------------------

/// 把玻璃拨到「标准」档（默认档）：省电关、液态关。
///
/// 出图与对比度审计的**默认状态**，由 `ensureVisualFonts()` 调一次。不拨的话，
/// 低端机自动降级会让玻璃退化成不透明填充，拍出来的不是真实观感。
void useStandardGlassTier() {
  lowEndDevice = false;
  liquidGlassEnabled.value = false;
  recomputeGlassTiers();
}

/// 把玻璃拨到「液态」档。给液态档的屏单与对比度审计用。
void useLiquidGlassTier() {
  lowEndDevice = false;
  liquidGlassEnabled.value = true;
  recomputeGlassTiers();
}


// ---------------------------------------------------------------------------
// 测试桩
// ---------------------------------------------------------------------------

// `stubPluginChannels()` 现在来自 `test/support/plugin_channels.dart`，在本文件
// 顶上 `export` 出去了（见那里的说明：`test/` 下的用例也要用它）。

// ---------------------------------------------------------------------------
// 外壳
// ---------------------------------------------------------------------------

/// 与 `ShiftAssistantApp` 同构的最小外壳：同样的主题构造函数、同样的本地化
/// 委托、同样的语言开关。不直接用真的 App，是为了让每个用例能指定 home，
/// 从而单独渲染某一个屏。
class VisualApp extends StatelessWidget {
  const VisualApp({
    super.key,
    required this.home,
    this.brightness = Brightness.light,
    this.language = 'zh',
    this.fontSize = AppFontSize.standard,
  });

  final Widget home;
  final Brightness brightness;
  final String language;

  /// 字号档位 —— **走 App 自己那一套**（`AppFontSize`），不是平台字号。
  ///
  /// v0.11.12 起字号只由 App 决定（设计 §3）：根部的 `MediaQuery` 会把平台报上来的
  /// `textScaler` 整个换掉。工装是**另一个根**（`VisualApp` 是它自己的 `MaterialApp`），
  /// 所以这里也得自己套一层，否则拍出来的图会跟着测试环境的平台字号走。
  ///
  /// **必须能改**：以前只有 1.0× 那一档出图，于是「字号一大就被截」这类问题在图上
  /// **结构性地看不见**（v0.9.9 修的那个日历农历截断就是这么漏掉的，v0.11.12 那次
  /// 静默省略也是一样）。
  final AppFontSize fontSize;

  @override
  Widget build(BuildContext context) {
    L10n.locale = language;
    final base = brightness == Brightness.dark ? buildDarkTheme() : buildLightTheme();
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: Locale(language),
      supportedLocales: const [Locale('zh'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: _applyVisualFonts(base),
      // 在 `builder` 里套：这个 context 在 App 自己的 `MediaQuery` **之下**，
      // 在这里 `of(context)` 拿到的是真实那一份，改文字缩放不会顺带把
      // `size` / `padding` 一起改掉。
      //
      // **「标准」档也要套**（不再像从前那样 1.0 就返回 null）：套上才等于
      // 「无论平台报什么，都以我们这一档为准」—— 与真机上的行为一致。
      builder: (context, child) {
        // D13：工装同样按 `min(fontScaleMax, 系统 × App 档)`；平台默认 1.0，除非用例故意设平台字号。
        final double systemScale =
            MediaQuery.textScalerOf(context).scale(14) / 14;
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
              textScaler:
                  TextScaler.linear(fontSize.effectiveScale(systemScale))),
          child: child!,
        );
      },
      home: home,
    );
  }
}

// ---------------------------------------------------------------------------
// 数据
// ---------------------------------------------------------------------------

/// 一套贴近真实使用的数据：一条当前方案（四班三倒 + 跨午夜夜班）+ 一条备用
/// 方案（12 天长周期）。造两条是为了图片上看得到「排班管理」的多行形态、
/// 以及周期条在不同长度下的样子。
///
/// 返回当前方案的 id。
Future<int> seedVisualDatabase(AppDatabase db) async {
  final repo = AppRepository(db);

  // 班组名是要**落库**的数据（`saveSchedule` 用 L10n.defaultTeamNames 生成），
  // 而 L10n.locale 是个全局：不在这里钉死，这堆图的名字就取决于上一个用例
  // 把语言留成了什么，同一个界面两次渲染会不一样。
  L10n.locale = 'zh';

  final today = dateOnly(appNow());

  // 六天一轮的四班三倒：白 / 白 / 中 / 中 / 夜 / 休。
  // 夜班跨午夜（20:30 → 08:00），专门让「跨午夜」那段展示逻辑有东西可画。
  final triShift = [
    const ShiftClass(name: '白班', abbr: '白', startMinute: 480, endMinute: 1080, color: 0xFF4C8DFF, alarmEnabled: true, alarms: [ShiftAlarm(minute: 420)]),
    const ShiftClass(name: '中班', abbr: '中', startMinute: 1080, endMinute: 1320, color: 0xFFFF9F0A),
    const ShiftClass(name: '夜班', abbr: '夜', startMinute: 1230, endMinute: 1920, isNight: true, color: 0xFF7A5CFF, alarmEnabled: true, alarms: [ShiftAlarm(minute: 1170)]),
    const ShiftClass(name: '休班', abbr: '休', isRest: true, color: 0xFF9AA0B4),
  ];
  final currentId = await repo.saveSchedule(
    name: '炼油三部 · 四班三倒',
    anchorDate: today,
    classes: triShift,
    cycle: const [0, 0, 1, 1, 2, 3],
    makeCurrent: true,
    teamCount: 4,
    teamNames: L10n.defaultTeamNames(4),
    ourTeamIndex: 1,
    teamOffsets: const [0, 2, 4, 3],
  );

  // 12 天长周期，班次名长一点，用来检验名称/简称在窄列里的排布。
  final longCycle = [
    const ShiftClass(name: '白班', abbr: '白', startMinute: 480, endMinute: 1200, color: 0xFF4C8DFF),
    const ShiftClass(name: '上夜班', abbr: '上夜', startMinute: 1200, endMinute: 1920, color: 0xFF7A5CFF, alarmEnabled: true, alarms: [ShiftAlarm(minute: 1140)]),
    const ShiftClass(name: '下夜班', abbr: '下夜', startMinute: 0, endMinute: 480, color: 0xFF5A5F73),
    const ShiftClass(name: '大休', abbr: '休', isRest: true, color: 0xFF34C759),
  ];
  await repo.saveSchedule(
    name: '备选 · 12 天长周期',
    anchorDate: today.subtract(const Duration(days: 3)),
    classes: longCycle,
    cycle: const [0, 0, 0, 0, 3, 3, 1, 1, 1, 1, 2, 3],
    makeCurrent: false,
    teamCount: 2,
    teamNames: L10n.defaultTeamNames(2),
    ourTeamIndex: 0,
    teamOffsets: const [0, 6],
  );

  // 待办：信息卡日期行上那个「N 项待办」提示只在**选中那天**有待办时才画得出来，
  // 所以至少要在今天放一条。另外两条各有各的用：一条带提前提醒（列表副标题上
  // 那句提醒文案要有东西可显示）、一条已完成（已完成是另一套颜色 + 划线）。
  await repo.addEvent(
    title: '交体检报告',
    date: today,
    timeMinute: 14 * 60 + 30,
    advanceRemindMinutes: 15,
  );
  await repo.addEvent(title: '还备用钥匙', date: today);
  await repo.addEvent(
    title: '季度考核面谈',
    date: today.add(const Duration(days: 3)),
    timeMinute: 9 * 60,
    advanceRemindMinutes: 1440,
  );

  // 两条**已完成**的：待办页底部那个「已完成 N 条」折叠区要有东西可画。
  // 已完成的**不**计入日历的「N 项待办」与桌面小组件的待办数，所以加这两条
  // 只影响待办那几屏。
  for (final (title, daysAgo) in [('做完的：交体检报告', 3), ('做完的：还备用钥匙', 1)]) {
    final id = await repo.addEvent(
        title: title, date: today.subtract(Duration(days: daysAgo)));
    final row = (await repo.listEvents()).firstWhere((e) => e.id == id);
    await repo.setEventCompleted(row, true);
  }
  await db.into(db.scheduleEvents).insert(ScheduleEventsCompanion.insert(
        title: '领劳保用品',
        date: today,
        createdAt: appNow(),
        isCompleted: const Value(true),
      ));

  return currentId;
}

/// 造库 + 造数据。调用方负责 `addTearDown(db.close)`。
Future<AppDatabase> makeVisualDatabase() async {
  final raw = sqlite3.sqlite3.openInMemory();
  final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
  await seedVisualDatabase(db);
  return db;
}

/// 把「12 天长周期」那套设成当前方案（简称是「上夜 / 下夜」两个字）。
///
/// 用它单出一张「两字简称」的日历图：内置模板的简称都是**单字**，单字看不出
/// 胶囊放不放得下两个字的简称。v0.7.1 真机上两个字被省略成「上…」、系统字号
/// 放大后整串字直接消失，就是这类只有看图才能发现的问题。
///
/// 按名字找而不是记 id：id 由自增决定，写死会在改种子顺序时静默找错方案。
Future<void> makeLongCycleCurrent(AppDatabase db) async {
  final rows = await db.select(db.shiftScheduleRows).get();
  final longCycle = rows.firstWhere((r) => r.name.contains('12 天'));
  await AppRepository(db).setCurrentSchedule(longCycle.id);
}

/// 给「今天」预置一条按天覆盖（改成当前方案里的第一个班次）。
///
/// 出这张图的理由：日历上「今天」被单独调过时，格子上会多一个 4dp 小圆点、
/// 信息卡班次行尾巴上会多一颗「已调整」胶囊 —— 而这两处正是 v0.8.1 里
/// 设计语言偏差（裸文字 vs 胶囊）活过三道评审的画面，根因就是**它们从没进过
/// 屏单、没人真正看过**。补进来，下次改这两处至少有一张图摆在那里。
///
/// 走 `setDayOverrides` 而不是直接插 `shiftDayOverrides` 行：那是应用真正的写
/// 入口（classId → 当前方案 + `dayNumber` 换算都在它里面），照抄它才不会因为
/// 存储层换了形状而让这张图悄悄变空。
Future<void> seedTodayOverride(AppDatabase db) async {
  final repo = AppRepository(db);
  final schedule = await repo.getActiveSchedule();
  if (schedule == null || schedule.classes.isEmpty) return;
  final classId = schedule.classes.first.id;
  if (classId == null) return;
  await repo.setDayOverrides([dateOnly(appNow())], classId: classId);
}

/// 给「今天」记一条请假 + 一条加班 —— 统计页与日历标记的出图样本。
Future<void> seedTodayDayExtra(AppDatabase db) async {
  final repo = AppRepository(db);
  final today = dayNumber(dateOnly(appNow()));
  final scheduleId = await repo.currentScheduleId() ?? 0;
  await repo.setDayExtra(today, DayExtraKind.leave, 240,
      scheduleId: scheduleId, leaveKind: 'annual', note: '上午去医院');
  await repo.setDayExtra(today, DayExtraKind.overtime, 120,
      scheduleId: scheduleId, note: '替同事值晚班');
}

/// 给「今天」写一条调班备注 —— v0.14.14 格子角标的出图样本。
///
/// 同时给本月 15 号写一条：今天那格带选中描边，光看它分不清「点」与「描边」；
/// 15 号是未选中的普通格子，那才是用户日常翻月时看到的样子。
Future<void> seedTodayNote(AppDatabase db) async {
  final repo = AppRepository(db);
  final now = appNow();
  final scheduleId = await repo.currentScheduleId() ?? 0;
  await repo.setDayNote(dayNumber(dateOnly(now)), '跟张三换了班',
      scheduleId: scheduleId);
  await repo.setDayNote(dayNumber(DateTime(now.year, now.month, 15)), '家里有事',
      scheduleId: scheduleId);
}

/// 把一套「零点班」设为当前方案：夜班 00:00 上班、23:00 响铃。
///
/// 出这组图的理由：响铃钟点晚于上班钟点时，闹钟排的是**前一天**晚上
/// （`ShiftClass.alarmPreviousDay`）—— 班次编辑的钟点块、闹钟列表行、日历信息卡
/// 三处都要多一个「前一天」标记。种子库里原本那套四班三倒的夜班是 20:30 上班
/// （当天），这三处**一处都拍不出来**，等于改了也没有眼睛看着。
///
/// 锚点往前挪两天：周期是「白白零零休」，于是**今天**正好落在零点班上，信息卡
/// 那一行有东西可看。锚点跟着 `today` 算，换一天跑照样落在同一格。
Future<void> makeMidnightShiftCurrent(AppDatabase db) async {
  final repo = AppRepository(db);
  final today = dateOnly(appNow());
  await repo.saveSchedule(
    name: '三班倒 · 零点班',
    anchorDate: today.subtract(const Duration(days: 2)),
    classes: const [
      ShiftClass(
          name: '白班',
          abbr: '白',
          startMinute: 480,
          endMinute: 960,
          color: 0xFF4C8DFF,
          alarmEnabled: true,
          alarms: [ShiftAlarm(minute: 420)]),
      ShiftClass(
          name: '零点班',
          abbr: '零',
          startMinute: 0,
          endMinute: 480,
          color: 0xFF7A5CFF,
          alarmEnabled: true,
          alarms: [ShiftAlarm(minute: 23 * 60)]),
      ShiftClass(name: '休班', abbr: '休', isRest: true, color: 0xFF9AA0B4),
    ],
    cycle: const [0, 0, 1, 1, 2],
    makeCurrent: true,
    teamCount: 1,
    teamNames: L10n.defaultTeamNames(1),
    ourTeamIndex: 0,
    teamOffsets: const [0],
  );
}

/// 把当前方案换成「新加的那几颗色」—— 用来出「新色落到日历格子上」那一屏。
///
/// 为什么单单为它加一个种子：`shift_palette_test.dart` 量的是**描边对卡底的
/// 对比度**，量不出「整张日历上好不好认」。新色能不能读出来，是这一版算得出来
/// 但**没看过**的那件事（v0.11.6 的 Review Focus 5）。四个班次刻意挑了四处不同的
/// 色相、深浅各半，而且**不留休班** —— 每天都有胶囊才看得出排在一起的观感。
Future<void> makeNewPaletteShiftCurrent(AppDatabase db) async {
  final repo = AppRepository(db);
  final today = dateOnly(appNow());
  await repo.saveSchedule(
    name: '新配色 · 四班',
    anchorDate: today.subtract(const Duration(days: 3)),
    classes: const [
      ShiftClass(
          name: '早班', abbr: '早', startMinute: 480, endMinute: 960,
          color: 0xFF2E7D32), // 深绿
      ShiftClass(
          name: '中班', abbr: '中', startMinute: 960, endMinute: 1440,
          color: 0xFFB8860B), // 琥珀
      ShiftClass(
          name: '夜班', abbr: '夜', startMinute: 0, endMinute: 480,
          color: 0xFF795548), // 棕
      ShiftClass(
          name: '培训', abbr: '训', startMinute: 540, endMinute: 660,
          color: 0xFFF06292), // 粉
    ],
    cycle: const [0, 1, 2, 3],
    makeCurrent: true,
    teamCount: 1,
    teamNames: L10n.defaultTeamNames(1),
    ourTeamIndex: 0,
    teamOffsets: const [0],
  );
}
/// 把当前方案里那个班次改成带 [count] 个闹钟，其中一个带名字。
///
/// [nightShift] 为真时改用「零点班」形状（00:00–08:00、起床 23:00 + 班中 03:00）：
/// 只有这种形状才拍得出「前一天」那行小字与「班中补觉」两条混排的样子。
///
/// 闹钟列表是新界面 —— 令牌守门只能看出字面量，看不出「一行挤没挤、标记跟没跟着
/// 走、到上限有没有把按钮收掉」，只有出图能看，所以这几屏必须进屏单
/// （AGENTS.md 的规矩）。
Future<void> makeAlarmShowcase(
  AppDatabase db, {
  required int count,
  bool nightShift = false,
}) async {
  final today = dateOnly(appNow());
  await AppRepository(db).saveSchedule(
    name: nightShift ? '零点班 · 两条闹钟' : '白班 · 多条闹钟',
    anchorDate: today,
    classes: [
      ShiftClass(
        name: nightShift ? '零点班' : '白班',
        abbr: nightShift ? '零' : '白',
        startMinute: nightShift ? 0 : 8 * 60,
        endMinute: nightShift ? 8 * 60 : 20 * 60,
        color: 0xFF7A5CFF,
        alarmEnabled: true,
        alarms: [
          for (var k = 0; k < count; k++)
            ShiftAlarm(
              // 零点班那套刻着用户的例子：起床 23:00（前一天）+ 班中 03:00（当天）
              minute: nightShift
                  ? (k == 0 ? 23 * 60 : 3 * 60)
                  : const [
                      6 * 60 + 30,
                      12 * 60 + 30,
                      17 * 60 + 30,
                      22 * 60,
                      5 * 60,
                      9 * 60,
                    ][k % 6],
              label: k == 0 ? '起床' : (k == 1 ? '午休' : null),
            ),
        ],
      ),
      const ShiftClass(name: '休班', abbr: '休', isRest: true, color: 0xFF9AA0B4),
    ],
    // 让今天必落在上班那个班次上 —— 闹钟页才有行可看。
    cycle: const [0, 0, 1],
    makeCurrent: true,
    teamCount: 1,
    teamNames: L10n.defaultTeamNames(1),
    ourTeamIndex: 0,
    teamOffsets: const [0],
  );
}

/// 三档落点同屏：中班（16:30–次日 00:30）的 `00:15` 是**次日**、夜班（00:00–08:00）
/// 的 `23:00` 是**前一天**，`19:00` 落在当天（不标）。
///
/// 三档标记是 v0.11.1 新加的读法，而它只在**不落在当天**时才画 —— 一张静止帧上
/// 三种都要出现，才看得出它们长得一样不一样（尤其是中英两种长度不同的前缀
/// 会不会把那一行挤掉）。编辑页会把方案里每个班次都画出来，所以一套方案装三个
/// 班次就够。
Future<void> makeTriTierAlarmShowcase(AppDatabase db) async {
  final today = dateOnly(appNow());
  await AppRepository(db).saveSchedule(
    name: '三档落点',
    anchorDate: today,
    classes: const [
      ShiftClass(
        name: '中班',
        abbr: '中',
        startMinute: 16 * 60 + 30,
        endMinute: 30, // 回绕式：次日 00:30
        color: 0xFFFF9F0A,
        alarmEnabled: true,
        alarms: [
          ShiftAlarm(minute: 0 * 60 + 15, label: '准备下班'), // 次日 00:15
          ShiftAlarm(minute: 19 * 60), // 当天 19:00（不标）
        ],
      ),
      ShiftClass(
        name: '夜班',
        abbr: '夜',
        startMinute: 0,
        endMinute: 8 * 60,
        color: 0xFF7A5CFF,
        alarmEnabled: true,
        alarms: [ShiftAlarm(minute: 23 * 60, label: '起床')], // 前一天 23:00
      ),
      ShiftClass(name: '休班', abbr: '休', isRest: true, color: 0xFF9AA0B4),
    ],
    cycle: const [0, 0, 1],
    makeCurrent: true,
    teamCount: 1,
    teamNames: L10n.defaultTeamNames(1),
    ourTeamIndex: 0,
    teamOffsets: const [0],
  );
}

/// 把一套「五班三倒 · 10 天一轮」设为当前方案，但**各班组仍按 1 天错开** ——
/// 也就是「撞班」那个状态（白白中中休夜夜休休休，5 个班组天天撞）。
///
/// 2026-09-21 用户反馈的原样复刻：周期从 5 天改成 10 天之后，`_setCycleLength`
/// 只管周期、不碰各组的周期起始日，于是同一天两个班组上同一个班。编辑器里新加的
/// 撞班提示 + 一键均分只在这个状态下才画得出来，不预置它就没图可看。
Future<void> makeCrewClashCurrent(AppDatabase db) async {
  final repo = AppRepository(db);
  await repo.saveSchedule(
    name: '五班三倒 · 10 天一轮',
    anchorDate: dateOnly(appNow()),
    classes: const [
      ShiftClass(
          name: '白班',
          abbr: '白',
          startMinute: 8 * 60 + 30,
          endMinute: 20 * 60 + 30,
          color: 0xFF4C8DFF,
          alarmEnabled: true,
          alarms: [ShiftAlarm(minute: 7 * 60)]),
      ShiftClass(
          name: '中班',
          abbr: '中',
          startMinute: 16 * 60,
          endMinute: 24 * 60,
          color: 0xFFFF9F0A),
      ShiftClass(
          name: '夜班',
          abbr: '夜',
          startMinute: 0,
          endMinute: 8 * 60,
          color: 0xFF7A5CFF,
          alarmEnabled: true,
          alarms: [ShiftAlarm(minute: 23 * 60)]),
      ShiftClass(name: '休班', abbr: '休', isRest: true, color: 0xFF9AA0B4),
    ],
    cycle: const [0, 0, 1, 1, 3, 2, 2, 3, 3, 3],
    makeCurrent: true,
    teamCount: 5,
    teamNames: L10n.defaultTeamNames(5),
    ourTeamIndex: 0,
    teamOffsets: const [0, 1, 2, 3, 4],
  );
}

/// 给「选择你的倒班方式」预置两条**「我的模板」**，让那一组画得出来。
///
/// 那一组只在库里有模板时才出现（首启的用户看不到空分组），不预置就没图可看 ——
/// 而它正好是本轮唯一新增的界面元素（分组标题旁边的「管理」、卡片上的
/// 「N 天一轮 · N 个班组」副标题）。两条故意不同长：一条 4 天、一条 10 天，
/// 好看出副标题与色条不是写死的。
/// 按月排班：每月的 1–10 中班、11–20 白班、21 号到月底夜班，三个班组按**段**错开
/// （0/1/2）—— 就是 2026-10-13 那位用户报上来的形状。
///
/// 时钟正是**回绕式**的写法（夜班 23:30 → 07:30 存成 450 < 1410），与内置模板和
/// 编辑器产出的同一种 —— 顺手让「跨午夜班次的时段文案」也在这张图里过一次。
Future<void> makeMonthlyScheduleCurrent(AppDatabase db) async {
  final repo = AppRepository(db);
  await repo.saveSchedule(
    name: '按月三班倒',
    // 按月不读基准日（每月 1 号恒等于第一段），给今天就行。
    anchorDate: dateOnly(appNow()),
    classes: const [
      ShiftClass(
          name: '中班',
          abbr: '中',
          startMinute: 15 * 60 + 30,
          endMinute: 23 * 60 + 30,
          color: 0xFF7A5CFF,
          alarmEnabled: true,
          alarms: [ShiftAlarm(minute: 14 * 60 + 30)]),
      ShiftClass(
          name: '白班',
          abbr: '白',
          startMinute: 7 * 60 + 30,
          endMinute: 15 * 60 + 30,
          color: 0xFF4C8DFF,
          alarmEnabled: true,
          alarms: [ShiftAlarm(minute: 6 * 60 + 30)]),
      ShiftClass(
          name: '夜班',
          abbr: '夜',
          startMinute: 23 * 60 + 30,
          endMinute: 7 * 60 + 30,
          color: 0xFFFF9F0A,
          alarmEnabled: true,
          alarms: [ShiftAlarm(minute: 22 * 60 + 30)]),
    ],
    cycle: const [],
    monthly: true,
    monthSegments: const [
      MonthlySegment(startDay: 1, classIndex: 0),
      MonthlySegment(startDay: 11, classIndex: 1),
      MonthlySegment(startDay: 21, classIndex: 2),
    ],
    makeCurrent: true,
    teamCount: 3,
    teamNames: L10n.defaultTeamNames(3),
    ourTeamIndex: 0,
    teamOffsets: const [],
    teamSegOffsets: const [0, 1, 2],
  );
}

Future<void> seedMyTemplates(AppDatabase db) async {
  final repo = AppRepository(db);
  final domain = await repo.getActiveSchedule();
  if (domain != null) {
    await repo.saveTemplate(
        ScheduleTemplate.fromSchedule(domain, name: '我现在的班表'));
  }
  await repo.saveTemplate(const ScheduleTemplate(
    name: '五班三倒 · 10 天一轮',
    classes: [
      ShiftClass(
          name: '早班',
          abbr: '早',
          startMinute: 8 * 60,
          endMinute: 16 * 60,
          color: 0xFF4C8DFF,
          alarmEnabled: true,
          alarms: [ShiftAlarm(minute: 7 * 60)]),
      ShiftClass(
          name: '中班',
          abbr: '中',
          startMinute: 16 * 60,
          endMinute: 24 * 60,
          color: 0xFFFF9F0A),
      ShiftClass(
          name: '夜班',
          abbr: '夜',
          startMinute: 0,
          endMinute: 8 * 60,
          color: 0xFF7A5CFF,
          alarmEnabled: true,
          alarms: [ShiftAlarm(minute: 23 * 60)]),
      ShiftClass(name: '休班', abbr: '休', isRest: true, color: 0xFF9AA0B4),
    ],
    cycle: [0, 0, 1, 1, 3, 2, 2, 3, 3, 3],
    teamCount: 5,
    teamOffsets: [0, 2, 4, 6, 8],
  ));
}

/// 给待办页预置一条重复待办（含一条已完成的历史）+ 一条普通待办。
///
/// 不预置的话待办页是空态 —— 新加的循环标记、标题旁的「重复待办」入口、
/// 以及管理面板里的行，一个都拍不到。
///
/// 用**每天**那条规则，是为了让「历史 + 当前」两条落在不同的日子上：系列从昨天
/// 起效，生成器先建昨天那条、标成已完成，再建今天这条。用「每周几」的话两次
/// occurrence 会是同一天（生成器永远落在「不晚于今天的最近一次」），图上就是两条
/// 同一天的待办，看着像坏了。
Future<void> seedRecurringTodo(AppDatabase db) async {
  final repo = AppRepository(db);
  final t = appNow();
  final yesterday = DateTime(t.year, t.month, t.day - 1);
  final id = await repo.addRecurringTodo(
    title: '每天交班',
    repeat: RecurRepeat.daily,
    startDate: dateOnly(yesterday),
    timeMinute: 7 * 60,
    advanceRemindMinutes: 0,
  );
  // 先生成「昨天那一条」再勾掉 —— 于是它成了带删除线的历史；再生成今天这条。
  // （生成器落的是「不晚于今天的那一次」，所以昨天那条必须用 yesterday 当 today
  // 跑一次才会出现，直接跑今天只会得到一条。）
  //
  // 取行时**按 seriesId 过滤**：视觉库自己还预置着几条普通待办，`.single` 会炸
  //（「Bad state: Too many elements」）。
  await repo.advanceRecurringTodos(today: dateOnly(yesterday));
  await repo.setEventCompleted(
    (await repo.listEvents()).where((e) => e.seriesId == id).single,
    true,
  );
  await repo.advanceRecurringTodos(today: dateOnly(t));
  await repo.addEvent(
    title: '交体检报告',
    date: dateOnly(t),
    timeMinute: 17 * 60,
    advanceRemindMinutes: 60,
  );

  // 「按班次 · 夜班 · 00:00」：让「次日 00:00」这个落点标记在待办行上有图可看。
  // 今天必须落在跨午夜的夜班日上：锚点往前挪一天、三天轮转「白 / 夜 / 休」，
  // 于是今天 = 夜班（与 `makeMidnightShiftCurrent` 同一手法）。
  final today0 = dateOnly(t);
  await repo.saveSchedule(
    name: '夜班 · 提醒落次日',
    anchorDate: DateTime(today0.year, today0.month, today0.day - 1),
    classes: const [
      ShiftClass(
          name: '白班',
          abbr: '白',
          startMinute: 480,
          endMinute: 1200,
          color: 0xFF4C8DFF),
      ShiftClass(
          name: '夜班',
          abbr: '夜',
          startMinute: 1230,
          endMinute: 480,
          color: 0xFF7A5CFF),
      ShiftClass(name: '休班', abbr: '休', isRest: true, color: 0xFF9AA0B4),
    ],
    cycle: const [0, 1, 2],
    makeCurrent: true,
    teamCount: 1,
    teamNames: L10n.defaultTeamNames(1),
    ourTeamIndex: 0,
    teamOffsets: const [0],
  );
  await repo.addRecurringTodo(
    title: '夜班写台账',
    repeat: RecurRepeat.shift,
    startDate: today0,
    shiftNames: const ['夜班'],
    timeMinute: 0,
    advanceRemindMinutes: 0,
  );
  await repo.advanceRecurringTodos(today: today0);
}

/// 让种子库里**已有的第二套方案**带一个生效时段，边界落在**本月中间**。
///
/// 于是同一个月的格子左半边画第一套、右半边画第二套 —— 一张图就能看出衔接对不对。
/// 边界**必须落在本月中间**：落在上月 / 下月时，这一屏什么都看不出来。
///
/// 刻意让**第一套（当前）不设时段**：那样切换弹层里它标的是「其余日子」——
/// 这四个字正是用户要读懂的解析规则（设了时段的按天接管，剩下的才归当前方案），
/// 而它只有在「当前方案没时段」时才出现。第二套设**两端**，顺带把「最长的那种
/// 标签会不会挤坏那一行」也拍进去。
Future<void> seedScheduleChain(AppDatabase db) async {
  final repo = AppRepository(db);
  final rows = await repo.listSchedules();
  if (rows.length < 2) return;
  final t = appNow();

  // 第三套：让时间线上出现**三种不同的日期说法**（其余时间 / 「～ 止」/「起 ～」）。
  // 只给这一屏加，不动共享的 `seedVisualDatabase`（那会让别的屏的图都变）。
  final third = await repo.saveSchedule(
    name: '新项目部 · 三班倒',
    anchorDate: dateOnly(t),
    classes: const [
      ShiftClass(
          name: '白班',
          abbr: '白',
          startMinute: 480,
          endMinute: 1080,
          color: 0xFF4C8DFF),
      ShiftClass(
          name: '中班',
          abbr: '中',
          startMinute: 1080,
          endMinute: 1320,
          color: 0xFFFF9F0A),
      ShiftClass(name: '夜班', abbr: '夜', startMinute: 1230, endMinute: 1920, color: 0xFF7A5CFF),
    ],
    cycle: const [0, 1, 2],
    makeCurrent: false,
    teamCount: 3,
    teamNames: L10n.defaultTeamNames(3),
    ourTeamIndex: 0,
    teamOffsets: const [0, 1, 2],
  );

  // 第一套（当前）**不设段** —— 它是「其余时间」，标签正好是那四个字。
  await repo.addSpan(
    rows[1].id,
    from: DateTime(t.year, t.month, 15),
    to: DateTime(t.year, t.month + 1, 0), // 本月最后一天
  );
  await repo.addSpan(third, from: DateTime(t.year, t.month + 1, 1));
}

/// 整月一天班都没有：删掉所有段、把「其余时间」设成「无」。
///
/// 屏单 31 用它拍「其余时间为无」的日历 —— v0.14.12 起不再叠居中指路，
/// 这张图要证明网格是一张完整可用的日历。
Future<void> seedNoScheduleAtAll(AppDatabase db) async {
  final repo = AppRepository(db);
  for (final s in await repo.listSpans()) {
    await repo.deleteSpan(s.id);
  }
  await repo.setRemainingNone();
}

/// 库里**只剩一套「法定班次」**（跟随法定节假日、没有班次定义）。
///
/// 这一屏是 2026-09-30 用户反馈的现场：那种班表在 v0.9.14 里被「这段时间没有
/// 排班」整月盖住 —— 而它**从没进过屏单**（空白表此前只进过单测，由
/// `calendar_screen_test` 的 `blank: true` 造出来）。这正是「新界面必须补进屏单」
/// 那条教训的又一例：单测问得出「有没有指路」，问不出「整张日历被盖住好不好看」。
///
/// 形状与编辑器打开「跟随法定节假日」时一致：`cycle` 为空、班组收敛成「我」一个。
Future<void> seedBlankSchedule(AppDatabase db) async {
  final repo = AppRepository(db);
  for (final s in await repo.listSpans()) {
    await repo.deleteSpan(s.id);
  }
  for (final s in await repo.listSchedules()) {
    await repo.deleteSchedule(s.id);
  }
  await repo.saveSchedule(
    name: L10n.holidayScheduleName,
    anchorDate: dateOnly(appNow()),
    classes: const [],
    cycle: const [],
    makeCurrent: true,
    teamCount: 1,
    teamNames: [L10n.isEn ? 'Me' : '我'],
    ourTeamIndex: 0,
    teamOffsets: const [],
  );
}

/// 空态屏（`62_alarm_empty` / `63_todos_empty`）用的库。
///
/// **空态此前从没进过屏单**（41 屏里零覆盖）—— 而它正是 v0.8.1 那类「没进屏单 =
/// 没人真正看过」的界面。两条空态各要一份**真的空**的库，否则拍出来的是一张排满
/// 内容的页、那一条等于没拍：
///   · 闹钟页那句「近 30 天无班次闹钟」只在**有班表在管、而未来 30 天一个班次闹钟
///     都没有**时出现（`chain == null` 时走的是转圈，不是空态）。所以**不能**给一份
///     「一张排班都没有」的空库 —— 那样 `seedIfEmpty` 会补回默认的四班两倒、反而画
///     满闹钟。要的是 `seedBlankSchedule` 那张**没有班次**的空白表。
///   · 待办页那句「还没有待办事项」只在**一条待办都没有**时出现。
/// 附加排班 / 临时班次出图样本：给默认方案加两个附加排班与今天的一条临时班次。
///
/// 附加排班的小节与日历筛选条此前不在屏单里 —— 改名成「主排班 / 附加排班」
/// 之后必须眼睛看过：管理页的说明 + 列表行 + 添加按钮、日历上的多轨信息卡。
Future<void> seedAdditionalSchedulesShowcase(AppDatabase db) async {
  final repo = AppRepository(db);
  final rows = await repo.listSchedules();
  final fallback = rows.firstWhere((r) => r.name.contains('12 天'));
  final today = dateOnly(appNow());
  final sideId = await repo.saveSchedule(
    name: '兼职 · 周末班',
    anchorDate: today,
    classes: const [
      ShiftClass(
          name: '早班',
          abbr: '早',
          startMinute: 9 * 60,
          endMinute: 17 * 60,
          color: 0xFF34C759),
      ShiftClass(
          name: '晚班',
          abbr: '晚',
          startMinute: 17 * 60,
          endMinute: 22 * 60,
          color: 0xFFFF9F0A),
    ],
    cycle: const [0, 1],
    makeCurrent: false,
    teamCount: 1,
    teamNames: L10n.defaultTeamNames(1),
    ourTeamIndex: 0,
    teamOffsets: const [0],
  );
  await repo.addScheduleOverlay(
    scheduleId: sideId,
    label: '兼职',
    color: 0xFF34C759,
    startDate: DateTime(today.year, today.month, 1),
    endDate: DateTime(today.year, today.month + 1, 0),
  );
  await repo.addScheduleOverlay(
    scheduleId: fallback.id,
    label: '学车',
    color: 0xFFFF9F0A,
  );
  await repo.saveManualShift(ManualShift(
    day: dayNumber(today),
    name: '临时支援',
    abbr: '支',
    startMinute: 9 * 60,
    endMinute: 17 * 60,
    color: 0xFFFF453A,
  ));
}

Future<void> seedEmptyStates(AppDatabase db) async {
  await seedBlankSchedule(db);
  final repo = AppRepository(db);
  for (final e in await repo.listEvents()) {
    await repo.deleteEvent(e);
  }
}

/// 所有屏都可能读 SharedPreferences（设置、引导、更新检查），给一份空的。
void setUpVisualPrefs() {
  AppTokens.christmasLook = ChristmasLook.off;
  SharedPreferences.setMockInitialValues(<String, Object>{});
}

/// 让首启引导与「版本更新」弹窗都不弹。
///
/// 主壳（HomeShell）在首帧后会弹「使用帮助」，`lastSeenVersion` 与当前版本
/// 不一致时还会弹「更新简介」——两个都会盖住整个界面。
Map<String, Object> get onboardingPrefs => {
      'onboarded': true,
      'lastSeenVersion': appVersion,
    };

// ---------------------------------------------------------------------------
// 渲染
// ---------------------------------------------------------------------------

/// 有界推进若干帧。
///
/// 不用 `pumpAndSettle`：它要等到「没有待调度的帧」才返回，而加载中的
/// `CircularProgressIndicator`、`FlowingBackground` 这类无限动画永远在调度下一帧，
/// 一旦首帧就是加载态就会挂死。逐帧推进既不会挂，出图也是确定性的。
///
/// 帧数给足 1 秒：drift 的流查询要走几轮事件循环才会把数据送上来，前几帧
/// 屏幕上还是转圈。
Future<void> settleVisual(WidgetTester tester, {int frames = 60}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// 把设备矩阵的 [DeviceInsets]（逻辑 dp）转成 `flutter_test` 的 [FakeViewPadding]。
///
/// 注意：`FakeViewPadding` 被写进 `TestFlutterView` 时是**物理像素**语义，
/// [pumpScreen] 会按档位 DPR 乘上去；这里保持 dp，便于与矩阵/文档一致。
FakeViewPadding fakePadding(DeviceInsets i) => FakeViewPadding(
      left: i.left,
      top: i.top,
      right: i.right,
      bottom: i.bottom,
    );

/// 断言当前测试视图的物理像素 / DPR / 系统栏 / insets 与档位一致。
///
/// 这是「物理像素与逻辑 dp 换算正确」的现场守门：`physicalSize / devicePixelRatio`
/// 必须回到档位的逻辑尺寸，且 viewPadding / viewInsets 按 DPR 换算回 dp 后等于档位值。
void expectViewMatchesDevice(WidgetTester tester, DeviceProfile device) {
  final view = tester.view;
  expect(view.devicePixelRatio, device.dpr, reason: '${device.id} DPR');
  final double logicalW = view.physicalSize.width / view.devicePixelRatio;
  final double logicalH = view.physicalSize.height / view.devicePixelRatio;
  expect(logicalW, closeTo(device.width, 1e-6),
      reason: '${device.id} 物理宽 ÷ DPR 应等于逻辑宽 dp');
  expect(logicalH, closeTo(device.height, 1e-6),
      reason: '${device.id} 物理高 ÷ DPR 应等于逻辑高 dp');
  double edge(num v) => v / view.devicePixelRatio;
  expect(edge(view.viewPadding.left), closeTo(device.padding.left, 1e-6),
      reason: '${device.id} 左安全区（dp）');
  expect(edge(view.viewPadding.top), closeTo(device.padding.top, 1e-6),
      reason: '${device.id} 上安全区（dp）');
  expect(edge(view.viewPadding.right), closeTo(device.padding.right, 1e-6),
      reason: '${device.id} 右安全区（dp）');
  expect(edge(view.viewPadding.bottom), closeTo(device.padding.bottom, 1e-6),
      reason: '${device.id} 下安全区（dp）');
  expect(edge(view.padding.bottom), closeTo(device.padding.bottom, 1e-6),
      reason: '${device.id} MediaQuery padding.bottom（dp）');
  expect(edge(view.viewInsets.left), closeTo(device.viewInsets.left, 1e-6),
      reason: '${device.id} 左 viewInsets（dp）');
  expect(edge(view.viewInsets.top), closeTo(device.viewInsets.top, 1e-6),
      reason: '${device.id} 上 viewInsets（dp）');
  expect(edge(view.viewInsets.right), closeTo(device.viewInsets.right, 1e-6),
      reason: '${device.id} 右 viewInsets（dp）');
  expect(edge(view.viewInsets.bottom), closeTo(device.viewInsets.bottom, 1e-6),
      reason: '${device.id} 下 viewInsets（dp）');
}

/// 装配一个界面、推进到稳定态，返回根 RepaintBoundary 的 key。
///
/// 出图（[renderScreen]）与对比度审计（`contrast_audit_test.dart`）都要先做这
/// 一步，差别只在装配完之后拿它干什么，所以拆出来共用。
///
/// [overrides] 换掉数据库等 provider；[beforeCapture] 可在稳定后做交互
/// （点开某天、展开某张卡），用来拍/量「操作之后」的状态。
///
/// 配对使用 [teardownVisual]。
Future<GlobalKey> pumpScreen(
  WidgetTester tester, {
  required Widget home,
  required List<Override> overrides,
  Brightness brightness = Brightness.light,
  String language = 'zh',
  Map<String, Object> extraPrefs = const {},
  Size size = kVisualSize,
  AppFontSize fontSize = AppFontSize.standard,
  FakeViewPadding? padding,
  FakeViewPadding? insets,
  double? dpr,
  DeviceProfile? device,
  Future<void> Function(WidgetTester tester)? beforeCapture,
  bool settleAfterCapture = true,
}) async {
  // 字体得在 setUpAll 里装好（见 ensureVisualFonts 的说明）。这里只做体检：
  // 忘了调用时给一句明确的话，而不是让图片出来全是方块再回头猜。
  if (!_fontsReady) {
    throw StateError(
        'ensureVisualFonts() 必须在 setUpAll 里 await 一次，否则中英文都渲染成方块。');
  }

  // 设备档位（device_matrix.dart）统一给出逻辑尺寸 / DPR / 系统栏 / insets；
  // 旧的 size / padding / dpr 参数保留给局部用例，优先级是 device > 显式参数 > 默认。
  final Size effectiveSize = device?.size ?? size;
  final double effectiveDpr = device?.dpr ?? dpr ?? kVisualDpr;
  final FakeViewPadding? effectivePadding =
      device != null ? fakePadding(device.padding) : padding;
  final FakeViewPadding? effectiveInsets =
      device != null ? fakePadding(device.viewInsets) : insets;
  if (device != null) {
    // 按档位内自己的默认值（若调用方没另传 language / brightness / fontSize）
    // 不在这里覆盖：矩阵交叉由调用方显式传参，避免「device 默认偷偷改掉配置」。
  }

  // 语言不能只靠 VisualApp 设 L10n.locale：各屏在 build 里 `ref.watch(appSettingsProvider)`
  // 重建，而那个 notifier 会从 SharedPreferences 读语言、反过来把 L10n.locale 覆盖
  // 回默认值——不写进 prefs 的话，「英文界面」渲染出来的其实还是中文。
  SharedPreferences.setMockInitialValues(
      <String, Object>{'language': language, 'fontSize': fontSize.name, ...extraPrefs});

  // 圣诞档在 `VisualApp` 建主题**之前**就要钉好：`buildLightTheme` /
  // `buildDarkTheme` 读的是 `AppTokens.christmasPalette`，晚一步就只能拍到
  // 默认底色。整数下标是工装横向对比用的，正式设置只认 `christmasTheme`。
  final lookIndex = extraPrefs['christmasLook'];
  AppTokens.christmasLook = lookIndex is int &&
          lookIndex >= 0 &&
          lookIndex < ChristmasLook.values.length
      ? ChristmasLook.values[lookIndex]
      : (extraPrefs['christmasTheme'] == true
          ? AppTokens.christmasDefaultLook
          : ChristmasLook.off);
  stubPluginChannels();

  // 物理像素 = 逻辑 dp × DPR；逻辑宽高由后续 `physicalSize / devicePixelRatio` 读回，
  // 与 device.size 一致的断言在 [expectViewMatchesDevice] 里（device 档位自动跑一次）。
  tester.view.physicalSize = Size(
    effectiveSize.width * effectiveDpr,
    effectiveSize.height * effectiveDpr,
  );
  tester.view.devicePixelRatio = effectiveDpr;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  // 系统栏按真机实测值传（例：工作机横屏的状态栏 24 / 导航栏 48）。
  // **不传就按 0 算** —— `AppLayout` 用「可用高」判档，而横屏手机上那 72dp
  // 正好是「装得下 / 装不下」的分界，不模拟就等于把问题藏起来（v0.14.7 的
  // 360×780 与 v0.14.10 的 780×360 都是这么量出来的）。
  // ⚠️ TestFlutterView 的 padding / viewPadding / viewInsets 单位是**物理像素**，
  // 而工装参数与设备矩阵给的是**逻辑 dp** —— 必须 × DPR 再写。此前工装直接写
  // `tester.view.padding = FakeViewPadding(top: 24, bottom: 48)`，在 DPR=2 下
  // 实际只有 12 / 24 dp（不是文档写的 24 / 48 dp）；2026-12-23 矩阵核对换算时
  // 抓到并改正（`expectViewMatchesDevice` 现场断言 dp 往返一致）。
  // padding 与 viewPadding 同步写：真机上无输入法时二者相等；只写 padding 会让
  // 「读 viewPadding 的安全区逻辑」拿到 0。insets 写 viewInsets（键盘 / 弹层占位）。
  FakeViewPadding scaleToPhysical(FakeViewPadding dp) => FakeViewPadding(
        left: dp.left * effectiveDpr,
        top: dp.top * effectiveDpr,
        right: dp.right * effectiveDpr,
        bottom: dp.bottom * effectiveDpr,
      );
  if (effectivePadding != null) {
    final FakeViewPadding physical = scaleToPhysical(effectivePadding);
    tester.view.padding = physical;
    tester.view.viewPadding = physical;
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
  }
  if (effectiveInsets != null) {
    tester.view.viewInsets = scaleToPhysical(effectiveInsets);
    addTearDown(tester.view.resetViewInsets);
  }
  if (device != null) {
    expectViewMatchesDevice(tester, device);
  }

  // 测试环境默认关掉阴影，玻璃的立体感会整个塌掉；渲染期间打开。
  // 这是框架的调试变量，用例结束时框架会校验它必须是原值，所以归还点在
  // teardownVisual 的 finally 里，放 addTearDown 就太晚了（那跑在校验之后）。
  debugDisableShadows = false;

  final boundaryKey = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundaryKey,
      child: ProviderScope(
        overrides: overrides,
        child: VisualApp(
          home: home,
          brightness: brightness,
          language: language,
          fontSize: fontSize,
        ),
      ),
    ),
  );
  await settleVisual(tester);

  if (beforeCapture != null) {
    await beforeCapture(tester);
    // ⚠️ **默认要稳住，但有些屏必须不稳住。**
    //
    // `settleVisual` 会推 60 帧；`beforeCapture` 里按住不放的那根手指**停在原地**，
    // 于是透镜速度衰减到 0 —— 而**光谱环、折边、形变全都由速度驱动**。
    // `40_nav_lens_dragging` 就是这么渲染的：它拍到的其实是「按住但静止」，
    // 恰好是这个档位唯一一切都正常的那个状态。**那一屏至今没拍到过彩虹边。**
    // 要拍「真的在动」必须传 `settleAfterCapture: false`。
    if (settleAfterCapture) await settleVisual(tester);
  }
  return boundaryKey;
}

/// 收尾：拆掉控件树、推一帧、把 [pumpScreen] 借走的框架调试变量还回去。
///
/// 为什么要自己拆树：drift 在「查询流被取消」时会用 `Timer.run` 排一个零延时
/// 定时器去收尾。如果任由测试框架在用例结束时替我们拆，那个定时器是在拆树过程
/// 中才被排上的，没人再推帧 → 框架校验「不留下待处理定时器」直接失败。
Future<void> teardownVisual(WidgetTester tester) async {
  try {
    await tester.pumpWidget(const SizedBox.shrink());
    // 必须带一个**非零**时长：`tester.pump()` 不传参时不会推进 fake 时钟
    // （压根不调 elapse），零延时定时器因此永远不会触发。
    await tester.pump(const Duration(milliseconds: 1));
  } finally {
    debugDisableShadows = true;
  }
}

/// 渲染一个界面并存成 PNG。
Future<void> renderScreen(
  WidgetTester tester, {
  required String name,
  required Widget home,
  required List<Override> overrides,
  Brightness brightness = Brightness.light,
  String language = 'zh',
  Map<String, Object> extraPrefs = const {},
  Size size = kVisualSize,
  AppFontSize fontSize = AppFontSize.standard,
  FakeViewPadding? padding,
  FakeViewPadding? insets,
  double? dpr,
  DeviceProfile? device,
  Future<void> Function(WidgetTester tester)? beforeCapture,
  bool settleAfterCapture = true,
}) async {
  final boundaryKey = await pumpScreen(
    tester,
    home: home,
    overrides: overrides,
    brightness: brightness,
    language: language,
    extraPrefs: extraPrefs,
    size: size,
    fontSize: fontSize,
    padding: padding,
    insets: insets,
    dpr: dpr,
    device: device,
    beforeCapture: beforeCapture,
    settleAfterCapture: settleAfterCapture,
  );

  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;

  // 取像与写盘都必须放进 runAsync。
  //
  // widget 测试跑在伪造的时钟/微任务区里：`toImage` 要把活派给引擎的真实
  // 任务队列再等回来，`File.writeAsBytes` 更是真 I/O —— 在伪造区里这两个
  // future 都不会完成。症状是文件被创建成 0 字节、测试一直不结束且不报错，
  // 极难从现象反推原因。
  final file = File('$kVisualOutDir/$name.png');
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: kVisualDpr);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    file.parent.createSync(recursive: true);
    await file.writeAsBytes(data!.buffer.asUint8List(), flush: true);
  });

  // 出图同时报一下逻辑尺寸，方便判断「图里挤」是不是因为画布比真机窄。
  stdout.writeln(
      '[visual] ${file.path}  ${size.width.toInt()}x${size.height.toInt()} @${kVisualDpr}x');

  await teardownVisual(tester);
}

/// 渲染时若控件树里出现了布局溢出，Flutter 会在控制台打 "A RenderFlex
/// overflowed"，但测试不会失败。这里主动把溢出抓成断言，让「图看着不对」
/// 变成「测试直接红」。
///
/// 必须在 pump 之前调用（拿 tester 的 FlutterError 钩子）。
void failOnOverflow(WidgetTester tester) {
  final previous = FlutterError.onError;
  final overflows = <String>[];
  FlutterError.onError = (details) {
    final text = details.exceptionAsString();
    if (text.contains('overflowed')) {
      overflows.add(text.split('\n').first);
    }
    previous?.call(details);
  };
  // 收尾时统一报，**不要**在错误回调里当场 fail()：那会把异常抛进帧管线，
  // flutter_test 处理不了，症状是一条用例卡到超时、后面全部连锁失败 ——
  // 于是每一轮只看得到第一条溢出，修一条要重跑一次。收集后统一报，
  // 一轮就能看到全部。
  addTearDown(() {
    FlutterError.onError = previous;
    if (overflows.isNotEmpty) {
      fail('布局溢出（${overflows.length} 处）：\n${overflows.join('\n')}');
    }
  });
}

/// **具名白名单：本来就该缩写的展示。**
///
/// 每条都要写清「为什么这里缩写是对的」—— 与 `design_tokens_test.dart` 的豁免
/// 同一套规矩：**故意不查的东西要看得见**（命中会打日志）。
const Map<String, String> kDeliberateEllipsis = <String, String>{};

/// 这一段文本是不是「本来就该被截」的。
bool _isDeliberate(String text) {
  if (kDeliberateEllipsis.containsKey(text)) {
    debugPrint('[text-fit] 白名单命中：「$text」 —— ${kDeliberateEllipsis[text]}');
    return true;
  }
  // 字符串自己就以 `…` 结尾 ⟹ 那个省略号是**我们烘进去的**（`LunarInfo.cellLabel`
  // 一类），不是 `TextOverflow.ellipsis` 画上去的。
  return text.endsWith('…') || text.endsWith('...');
}

/// 抓出这一帧里**所有被吃掉了字的段落**。
///
/// 两条判据，缺一不可：
///   ① 段落自己按 `maxLines` 截了（`didExceedMaxLines`）；
///   ② **容器把段落裁短了** —— 这一种 `didExceedMaxLines` 是 false，只查①会瞎。
///      判据是「在它自己的宽度下本来需要的高度 > 实际拿到的高度」，容差 2px
///      （0.5 会把 1px 的亚像素差当成裁切）。
///
/// 常设护栏在 `tool/visual/text_fit_guard_test.dart`；单屏的用例也用它。
List<String> truncatedParagraphs(WidgetTester tester) {
  final hits = <String>[];
  for (final ro in tester.allRenderObjects.whereType<RenderParagraph>()) {
    final text = ro.text.toPlainText().replaceAll('\n', ' ').trim();
    if (text.isEmpty) continue;
    if (_isDeliberate(text)) continue;
    if (ro.didExceedMaxLines) {
      hits.add('方式 1（段落自己截）▸ 「$text」');
      continue;
    }
    if (ro.size.width > 0 &&
        ro.getMaxIntrinsicHeight(ro.size.width) > ro.size.height + 2.0) {
      hits.add('方式 2（容器裁短）▸ 「$text」'
          '（本来需要 ${ro.getMaxIntrinsicHeight(ro.size.width).toStringAsFixed(1)}，'
          '只拿到 ${ro.size.height.toStringAsFixed(1)}）');
    }
  }
  return hits;
}

/// **正文一行字最多能有多宽**（= `AppLayout.maxContentWidth`）。
///
/// 判据来自 `CenteredContent`：宽屏（可用宽 ≥ 720）下内容限宽 720 并居中。一行字
/// 超过这个宽度，眼睛要在一条长线上来回找 —— 那是 `CenteredContent` 存在的全部理由。
/// 这条护栏钉的是「哪一页后来把 `CenteredContent` 丢了，或新写的页忘了套」。
const double kMaxReadableLineWidth = AppLayout.maxContentWidth;

/// 抓出这一帧里**实际画出来比可读行宽还宽的行**。
///
/// 与 [truncatedParagraphs] 是互补的两件事：那一条问「字有没有被吃掉」，这一条问
/// 「一行有没有铺得太开」。两条都不管好不好看，只管一条可断言的几何线。
///
/// ⚠️ **量的是「字实际铺开的宽度」，不是段落的盒子宽度**。段落盒子会被父级拉伸到
/// 整行（`crossAxisAlignment.stretch` 一类），那样量出来的是「容器多宽」而不是
/// 「字铺多开」—— 一段十二个字的说明躺在 800dp 的盒子里会被误报成 800dp 宽的行。
/// 所以这里按整段选区取 `getBoxesForSelection` 的字形盒子，逐盒量 `right - left`
/// 取最大值；居中 / 右对齐的短句也因此只按自己那一行的宽度计，不会被盒子宽度带偏。
/// （`RenderParagraph` 在这个 Flutter 版本上**没有**公开的 `computeLineMetrics`，
/// 别照别的版本里的写法抄。）
List<String> overlongLines(
  WidgetTester tester, {
  double maxWidth = kMaxReadableLineWidth,
}) {
  final hits = <String>[];
  for (final ro in tester.allRenderObjects.whereType<RenderParagraph>()) {
    final plain = ro.text.toPlainText();
    final text = plain.replaceAll('\n', ' ').trim();
    if (text.isEmpty) continue;
    double widest = 0;
    for (final box in ro.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: plain.length),
    )) {
      final w = box.right - box.left;
      if (w > widest) widest = w;
    }
    if (widest <= maxWidth) continue;
    hits.add('最宽一行 ${widest.toStringAsFixed(1)} > $maxWidth ▸ 「$text」');
  }
  return hits;
}

/// 当前生效方案的 id，给「打开编辑器」一类需要显式 id 的屏用。
Future<int> currentScheduleId(AppDatabase db) async {
  final row = await (db.select(db.shiftScheduleRows)
        ..where((s) => s.isCurrent.equals(true)))
      .getSingle();
  return row.id;
}

// ---------------------------------------------------------------------------
// 逐帧出图（供 scripts/make_gif.py 合成动图）
// ---------------------------------------------------------------------------

/// 逐帧出图，供 `scripts/make_gif.py` 合成 GIF（见长期记忆
/// `prefer-gifs-for-feature-demos`：关键功能展示优先用动图）。
///
/// 与 [renderScreen] 的区别是它**故意不稳住** —— 动画必须还在走才拍得成动图。
/// [onFrame] 在每帧取像**之前**调用，用来推进手势 / 切换状态；每帧之后按 [step]
/// 推进时钟。产物落 `build/visual/frames/<prefix>NNN.png`。
///
/// 两个坑写进 `make_gif.py` 里了：**不要抖动**（会毁掉 GIF 的压缩率）、
/// **`disposal=2`**（防残影）。
Future<void> renderFrames(
  WidgetTester tester, {
  required String prefix,
  required Widget home,
  required List<Override> overrides,
  required int count,
  Duration step = const Duration(milliseconds: 80),
  Brightness brightness = Brightness.light,
  Size size = kVisualSize,
  Map<String, Object> extraPrefs = const {},
  Future<void> Function(WidgetTester tester, int frame)? onFrame,
}) async {
  final GlobalKey key = await pumpScreen(
    tester,
    home: home,
    overrides: overrides,
    brightness: brightness,
    size: size,
    extraPrefs: extraPrefs,
  );
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;

  final Directory dir = Directory('$kVisualOutDir/frames');
  dir.createSync(recursive: true);

  for (int i = 0; i < count; i++) {
    if (onFrame != null) await onFrame(tester, i);
    final File file =
        File('${dir.path}/$prefix${i.toString().padLeft(3, '0')}.png');
    // 取像与写盘必须在真实异步区里（伪造时钟区里的 future 不会完成）——
    // 同 [renderScreen]。
    await tester.runAsync(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: kVisualDpr);
      final ByteData? data =
          await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await file.writeAsBytes(data!.buffer.asUint8List(), flush: true);
    });
    await tester.pump(step);
  }
  stdout.writeln('[gif] $count 帧 → ${dir.path}/$prefix*.png');
  await teardownVisual(tester);
}
