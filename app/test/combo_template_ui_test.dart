// 组合模板的界面链路：
//   · 编辑器「存为模板」把当前方案的叠加配置一起收进模板（受功能开关控制）；
//   · 选择页卡片副标题标出「含 N 套叠加」；
//   · 用组合模板新建方案时把叠加排班也建出来并挂到新主方案上。
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_dialog.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/monthly_pattern.dart';
import 'package:shiftassistantpro/domain/schedule_template.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/calendar/schedule_editor_screen.dart';
import 'package:shiftassistantpro/features/calendar/shift_template_picker_screen.dart';
import 'package:shiftassistantpro/features/profile/supporter_store.dart';
import 'package:shiftassistantpro/state/app_settings.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

ShiftSchedule _main() => ShiftSchedule(
      name: '主方案',
      anchorDate: DateTime.utc(2026, 1, 1),
      classes: const [
        ShiftClass(
          name: '白班',
          abbr: '白',
          startMinute: 8 * 60,
          endMinute: 20 * 60,
          color: 0xFF4C8DFF,
        ),
        ShiftClass(name: '休班', abbr: '休', isRest: true, color: 0xFF9AA0B4),
      ],
      cycle: const [0, 1],
      teamCount: 2,
      teamNames: const ['甲', '乙'],
      ourTeamIndex: 0,
      teamOffsets: const [0, 1],
    );

ShiftSchedule _overlayDomain() => ShiftSchedule(
      name: '兼职方案',
      anchorDate: DateTime.utc(2026, 2, 1),
      classes: const [
        ShiftClass(
          name: '值班',
          abbr: '值',
          startMinute: 18 * 60,
          endMinute: 22 * 60,
          color: 0xFFFF9F0A,
        ),
      ],
      cycle: const [0],
      teamCount: 1,
      teamNames: const ['我'],
      ourTeamIndex: 0,
      teamOffsets: const [0],
    );

ScheduleTemplate _comboTemplate() => ScheduleTemplate(
      id: 5,
      name: '组合模板',
      classes: _main().classes,
      cycle: _main().cycle,
      teamCount: 2,
      teamOffsets: const [0, 1],
      overlays: [
        TemplateOverlay.fromSchedule(
          _overlayDomain(),
          label: '兼职',
          color: 0xFF00AA00,
          enabled: false,
        ),
      ],
    );

class _ComboRepo extends AppRepository {
  _ComboRepo(
    super.db, {
    List<ScheduleTemplate>? templates,
    this.overlayRows = const [],
  }) : templates = List.of(templates ?? const []);

  final List<ScheduleTemplate> templates;
  final List<ScheduleOverlayRow> overlayRows;

  final List<Map<String, Object?>> saves = [];
  final List<Map<String, Object?>> overlaysAdded = [];
  ScheduleTemplate? savedTemplate;

  @override
  Future<ShiftSchedule?> getScheduleDomain(int id) async {
    if (id == 7) return _main();
    if (id == 8) return _overlayDomain();
    return null;
  }

  @override
  Future<List<ScheduleTemplate>> listTemplates() async => List.of(templates);

  @override
  Future<int> saveTemplate(ScheduleTemplate t) async {
    savedTemplate = t;
    templates.insert(0, t);
    return templates.length;
  }

  @override
  Future<List<ScheduleOverlayRow>> listScheduleOverlays() async =>
      List.of(overlayRows);

  @override
  Future<int> saveSchedule({
    int? scheduleId,
    required String name,
    required DateTime anchorDate,
    required List<ShiftClass> classes,
    required List<int> cycle,
    bool makeCurrent = true,
    int teamCount = 4,
    List<String> teamNames = const ['一班', '二班', '三班', '四班'],
    int ourTeamIndex = 0,
    List<int> teamOffsets = const [],
    bool monthly = false,
    List<MonthlySegment> monthSegments = const [],
    List<int> teamSegOffsets = const [],
  }) async {
    saves.add({
      'name': name,
      'makeCurrent': makeCurrent,
      'classes': classes.map((c) => c.name).toList(),
      'cycle': List.of(cycle),
      'teamCount': teamCount,
      'teamOffsets': List.of(teamOffsets),
      'monthly': monthly,
      'monthSegments': List.of(monthSegments),
      'teamSegOffsets': List.of(teamSegOffsets),
    });
    // 主方案先建（100），之后每条叠加依次 101、102…
    return 99 + saves.length;
  }

  @override
  Future<int> addScheduleOverlay({
    required int scheduleId,
    String? label,
    int? color,
    bool enabled = true,
    DateTime? startDate,
    DateTime? endDate,
    int? sortOrder,
  }) async {
    overlaysAdded.add({
      'scheduleId': scheduleId,
      'label': label,
      'color': color,
      'enabled': enabled,
      'sortOrder': sortOrder,
      'startDate': startDate,
      'endDate': endDate,
    });
    return overlaysAdded.length;
  }
}

Future<_ComboRepo> _pumpPicker(
  WidgetTester tester, {
  List<ScheduleTemplate>? templates,
  List<ScheduleOverlayRow>? overlayRows,
  bool featureOn = true,
}) async {
  tester.view.physicalSize = const Size(900, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final raw = sqlite3.sqlite3.openInMemory();
  final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
  addTearDown(db.close);
  final repo = _ComboRepo(
      db,
      templates: templates ?? [_comboTemplate()],
      overlayRows: overlayRows ??
          [
            ScheduleOverlayRow(
              id: 1,
              scheduleId: 8,
              label: '兼职',
              color: 0xFF00AA00,
              sortOrder: 0,
              enabled: false,
            ),
          ]);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      appRepositoryProvider.overrideWithValue(repo),
      overlayFeatureActiveProvider.overrideWithValue(featureOn),
    ],
    child: MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Consumer(builder: (context, ref, _) {
            return ElevatedButton(
              onPressed: () => createScheduleFromTemplatePicker(context, ref,
                  makeCurrent: true),
              child: const Text('new'),
            );
          }),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('zh');
    await initializeDateFormatting('en');
    L10n.locale = 'zh';
  });

  setUp(() {
    L10n.locale = 'zh';
    overlayFeatureActive = false;
    supporterUnlockedMemory.value = false;
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    overlayFeatureActive = false;
    supporterUnlockedMemory.value = false;
  });

  testWidgets('选择页卡片副标题标出含几套叠加', (tester) async {
    await _pumpPicker(tester);
    await tester.tap(find.text('new'));
    await tester.pumpAndSettle();
    final base = L10n.savedTemplateSubtitle(2, 2);
    expect(find.text('组合模板'), findsOneWidget);
    expect(find.text(L10n.savedTemplateWithOverlays(base, 1)),
        findsOneWidget);
  });

  testWidgets('用组合模板建方案：主方案 + 叠加排班与叠加行一起建出来', (tester) async {
    final repo = await _pumpPicker(tester);

    await tester.tap(find.text('new'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('组合模板'));
    await tester.pumpAndSettle();

    expect(repo.saves, hasLength(2));
    expect(repo.saves[0]['name'], '组合模板');
    expect(repo.saves[0]['makeCurrent'], isTrue);
    expect(repo.saves[0]['cycle'], [0, 1]);
    expect(repo.saves[0]['teamCount'], 2);

    expect(repo.saves[1]['name'], '兼职方案',
        reason: '叠加排班用模板里那套方案的名字');
    expect(repo.saves[1]['makeCurrent'], isFalse,
        reason: '建叠加不能把当前主方案抢走');
    expect(repo.saves[1]['classes'], ['值班']);
    expect(repo.saves[1]['cycle'], [0]);
    expect(repo.saves[1]['teamCount'], 1);

    final added = repo.overlaysAdded.single;
    expect(added['scheduleId'], 101);
    expect(added['label'], '兼职');
    expect(added['color'], 0xFF00AA00);
    expect(added['enabled'], isFalse);
    expect(added['sortOrder'], 1,
        reason: '已有叠排序 0，新恢复的叠加接在后面，不打乱现有顺序');
    expect(added['startDate'], isNull);
    expect(added['endDate'], isNull,
        reason: '叠加的日期范围不属于模板，套用后默认不限');
  });

  testWidgets('叠加表已达上限时套用组合模板：先拦下并提示，不建任何排班', (tester) async {
    final repo = await _pumpPicker(tester, overlayRows: [
      for (var i = 0; i < kMaxOverlaySchedules; i++)
        ScheduleOverlayRow(
          id: i + 1,
          scheduleId: 8 + i,
          label: '叠$i',
          sortOrder: i,
          enabled: true,
        ),
    ]);

    await tester.tap(find.text('new'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('组合模板'));
    await tester.pumpAndSettle();

    expect(repo.saves, isEmpty,
        reason: '名额不够时主方案与叠加方案一条都不该建，避免留下孤儿方案');
    expect(repo.overlaysAdded, isEmpty);
    expect(
      find.text(L10n.savedTemplateOverlayLimit(
          kMaxOverlaySchedules, kMaxOverlaySchedules, 1)),
      findsOneWidget,
    );
  });

  testWidgets('功能开关关闭时：用组合模板只建主方案，不建也挂不上叠加', (tester) async {
    final repo = await _pumpPicker(tester, featureOn: false);
    await tester.tap(find.text('new'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('组合模板'));
    await tester.pumpAndSettle();

    expect(repo.saves, hasLength(1));
    expect(repo.overlaysAdded, isEmpty);
  });

  testWidgets('编辑器存为模板：把叠加配置一起收进模板', (tester) async {
    tester.view.physicalSize = const Size(900, 4600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final raw = sqlite3.sqlite3.openInMemory();
    final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
    addTearDown(db.close);
    final repo = _ComboRepo(db, overlayRows: [
      ScheduleOverlayRow(
        id: 1,
        scheduleId: 8,
        label: '兼职',
        color: 0xFF00AA00,
        sortOrder: 0,
        enabled: false,
        startDate: DateTime.utc(2026, 3, 1),
        endDate: DateTime.utc(2026, 3, 31),
      ),
    ]);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appRepositoryProvider.overrideWithValue(repo),
        overlayFeatureActiveProvider.overrideWithValue(true),
      ],
      child: const MaterialApp(home: ScheduleEditorScreen(scheduleId: 7)),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.bookmark_add_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(
            of: find.byType(GlassDialog), matching: find.byType(TextField)),
        '我的组合');
    await tester.tap(find.descendant(
        of: find.byType(GlassDialog), matching: find.text(L10n.save)));
    await tester.pumpAndSettle();

    final saved = repo.savedTemplate;
    expect(saved, isNotNull);
    expect(saved!.name, '我的组合');
    expect(saved.overlays, hasLength(1));
    final o = saved.overlays.single;
    expect(o.scheduleName, '兼职方案');
    expect(o.label, '兼职');
    expect(o.color, 0xFF00AA00);
    expect(o.enabled, isFalse);
    expect(o.classes.map((c) => c.name), ['值班']);
    expect(o.cycle, [0]);
    expect(o.teamCount, 1);
  });

  testWidgets('功能开关关闭时：编辑器存模板不采集叠加配置', (tester) async {
    tester.view.physicalSize = const Size(900, 4600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final raw = sqlite3.sqlite3.openInMemory();
    final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
    addTearDown(db.close);
    final repo = _ComboRepo(db, overlayRows: [
      ScheduleOverlayRow(
        id: 1,
        scheduleId: 8,
        label: '兼职',
        color: 0xFF00AA00,
        sortOrder: 0,
        enabled: true,
      ),
    ]);

    // 即使全局标志被别的用例弄脏，UI 读的是 provider（这里钉 false）。
    overlayFeatureActive = true;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        appRepositoryProvider.overrideWithValue(repo),
        overlayFeatureActiveProvider.overrideWithValue(false),
      ],
      child: const MaterialApp(home: ScheduleEditorScreen(scheduleId: 7)),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.bookmark_add_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(
            of: find.byType(GlassDialog), matching: find.byType(TextField)),
        '只有主方案');
    await tester.tap(find.descendant(
        of: find.byType(GlassDialog), matching: find.text(L10n.save)));
    await tester.pumpAndSettle();

    expect(repo.savedTemplate, isNotNull);
    expect(repo.savedTemplate!.overlays, isEmpty);
  });
}
