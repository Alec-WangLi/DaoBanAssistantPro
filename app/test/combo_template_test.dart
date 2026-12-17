// 组合模板：主方案 + 叠加配置一起存进「我的模板」，并往返编解码。
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/monthly_pattern.dart';
import 'package:shiftassistantpro/domain/schedule_template.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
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

ShiftSchedule _overlaySchedule() => ShiftSchedule(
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

ShiftSchedule _monthlyOverlay() => ShiftSchedule(
      name: '按月兼职',
      anchorDate: DateTime.utc(2026, 1, 1),
      classes: const [
        ShiftClass(name: '早', abbr: '早'),
        ShiftClass(name: '晚', abbr: '晚'),
      ],
      cycle: const [],
      monthly: true,
      monthlySegments: const [
        MonthlySegment(startDay: 1, classIndex: 0),
        MonthlySegment(startDay: 16, classIndex: 1),
      ],
      teamCount: 2,
      teamNames: const ['甲', '乙'],
      ourTeamIndex: 0,
      teamSegOffsets: const [0, 1],
    );

void main() {
  group('TemplateOverlay 编解码', () {
    test('叠加的结构 / 展示名 / 颜色 / 开关一起往返，日期不参与模板', () {
      final src = _overlaySchedule();
      final overlay = TemplateOverlay.fromSchedule(
        src,
        label: ' 兼职 ',
        color: 0xFF00AA00,
        enabled: false,
      );
      final raw = encodeTemplateOverlays([overlay]);
      final back = decodeTemplateOverlays(raw);
      expect(back, hasLength(1));
      final o = back.single;
      expect(o.scheduleName, '兼职方案');
      expect(o.label, '兼职');
      expect(o.color, 0xFF00AA00);
      expect(o.enabled, isFalse);
      expect(o.classes.map((c) => c.name), ['值班']);
      expect(o.cycle, [0]);
      expect(o.teamCount, 1);
      expect(o.teamOffsets, [0]);
      expect(o.monthly, isFalse);
      expect(o.classes.every((c) => c.id == null), isTrue);
    });

    test('按月叠加的 monthly 与段表 / 段偏移也往返', () {
      final o = TemplateOverlay.fromSchedule(_monthlyOverlay());
      final back = decodeTemplateOverlays(encodeTemplateOverlays([o])).single;
      expect(back.monthly, isTrue);
      expect(back.monthlySegments.map((s) => '${s.startDay}:${s.classIndex}'),
          ['1:0', '16:1']);
      expect(back.teamSegOffsets, [0, 1]);
      expect(back.cycle, isEmpty);
    });

    test('从方案取叠加模板：班组相位归一化到第 0 位', () {
      final src = ShiftSchedule(
        name: '副方案',
        anchorDate: DateTime.utc(2026, 1, 1),
        classes: const [ShiftClass(name: '班', abbr: '班')],
        cycle: const [0],
        teamCount: 3,
        teamNames: const ['甲', '乙', '丙'],
        ourTeamIndex: 1,
        teamOffsets: const [0, 1, 2],
        teamSegOffsets: const [],
      );
      final o = TemplateOverlay.fromSchedule(src);
      expect(o.teamCount, 3);
      expect(o.teamOffsets.first, 0);
      expect(o.teamOffsets, [0, 1, -1]);
    });

    test('坏数据容错：不是数组 / 缺班次的条目被跳过', () {
      expect(decodeTemplateOverlays(''), isEmpty);
      expect(decodeTemplateOverlays('{坏'), isEmpty);
      expect(decodeTemplateOverlays('[{"name":"x","classes":""}]'), isEmpty);
      expect(decodeTemplateOverlays('[1, null]'), isEmpty);
    });

    test('模板本体带 overlays 字段，默认空', () {
      final t = ScheduleTemplate.fromSchedule(_main(), name: '主');
      expect(t.overlays, isEmpty);
      expect(t.hasOverlays, isFalse);
      final combo = ScheduleTemplate.fromSchedule(
        _main(),
        name: '组合',
        overlays: [
          TemplateOverlay.fromSchedule(_overlaySchedule(), label: '兼职'),
        ],
      );
      expect(combo.hasOverlays, isTrue);
      expect(combo.overlays.single.label, '兼职');
    });
  });

  group('仓库往返', () {
    test('saveTemplate / listTemplates 保留叠加配置；老模板读回为空', () async {
      final raw = sqlite3.sqlite3.openInMemory();
      final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
      addTearDown(db.close);
      final repo = AppRepository(db);

      await repo.saveTemplate(ScheduleTemplate.fromSchedule(_main(), name: '老模板'));
      await repo.saveTemplate(ScheduleTemplate.fromSchedule(
        _main(),
        name: '组合模板',
        overlays: [
          TemplateOverlay.fromSchedule(_overlaySchedule(),
              label: '兼职', color: 0xFF00AA00, enabled: false),
        ],
      ));
      final all = await repo.listTemplates();
      final combo = all.firstWhere((t) => t.name == '组合模板');
      expect(combo.overlays, hasLength(1));
      expect(combo.overlays.single.label, '兼职');
      expect(combo.overlays.single.color, 0xFF00AA00);
      expect(combo.overlays.single.enabled, isFalse);
      expect(combo.overlays.single.classes.single.name, '值班');

      final old = all.firstWhere((t) => t.name == '老模板');
      expect(old.overlays, isEmpty);
    });
  });
}
