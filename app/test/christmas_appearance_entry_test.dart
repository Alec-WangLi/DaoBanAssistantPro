// app/test/christmas_appearance_entry_test.dart
//
// 圣诞外观入口（v0.14.29）：外观页只对已解锁支持者露出「圣诞外观」一行 ——
// 用户说「反正用户也可以关掉」，那就得先找得到；1 月 6 日之后开着时该行提示
// 「圣诞季已过，可随时关闭」（**不自动关**用户的主题）。
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/clock.dart';
import 'package:shiftassistantpro/core/glass/glass.dart';
import 'package:shiftassistantpro/core/widgets/glass_switch.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/features/profile/appearance_screen.dart';
import 'package:shiftassistantpro/features/profile/supporter_screen.dart';

Future<void> _pump(WidgetTester tester, Map<String, Object> prefs) async {
  tester.view.physicalSize = const Size(420, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues(prefs);
  await tester.pumpWidget(const ProviderScope(
    child: MaterialApp(home: AppearanceScreen()),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    L10n.locale = 'zh';
    AppTokens.christmasLook = ChristmasLook.off;
  });

  tearDown(() {
    AppTokens.christmasLook = ChristmasLook.off;
    appNow = DateTime.now;
  });

  test('圣诞季判据：12/1–1/6 在季内，1/7 起算过了', () {
    expect(christmasSeasonOver(DateTime(2026, 11, 30)), isTrue);
    expect(christmasSeasonOver(DateTime(2026, 12, 1)), isFalse);
    expect(christmasSeasonOver(DateTime(2026, 12, 31)), isFalse);
    expect(christmasSeasonOver(DateTime(2027, 1, 6)), isFalse);
    expect(christmasSeasonOver(DateTime(2027, 1, 7)), isTrue);
    expect(christmasSeasonOver(DateTime(2027, 10, 15)), isTrue);
  });

  testWidgets('未解锁支持者：外观页没有圣诞外观入口', (tester) async {
    await _pump(tester, <String, Object>{});
    expect(find.text(L10n.supporterChristmasTitle), findsNothing);
  });

  testWidgets('已解锁且关着：入口出现，副标题是「打开后…」', (tester) async {
    await _pump(tester, <String, Object>{'supporterUnlocked': true});
    expect(find.text(L10n.supporterChristmasTitle), findsOneWidget);
    expect(find.text(L10n.supporterChristmasHintOff), findsOneWidget);
  });

  testWidgets('已解锁且开着：副标题是「已打开…」，点入口进支持者页', (tester) async {
    await _pump(tester,
        <String, Object>{'supporterUnlocked': true, 'christmasTheme': true});
    expect(find.text(L10n.supporterChristmasTitle), findsOneWidget);
    expect(find.text(L10n.supporterChristmasHintOn), findsOneWidget);

    await tester.tap(find.text(L10n.supporterChristmasTitle));
    // v0.14.31 起支持者页贺卡自带常驻落雪（独立 Ticker）：不能 pumpAndSettle。
    // 有界推进把路由转场推完。
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    expect(find.byType(SupporterScreen), findsOneWidget);
  });

  testWidgets('1 月 6 日之后开着：提示「圣诞季已过，可随时关闭」（不自动关）',
      (tester) async {
    appNow = () => DateTime(2027, 1, 6);
    await _pump(tester,
        <String, Object>{'supporterUnlocked': true, 'christmasTheme': true});
    expect(find.text(L10n.supporterChristmasHintOn), findsOneWidget,
        reason: '1 月 6 日当天还在季内');
    expect(find.text(L10n.supporterChristmasAfterSeason), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    appNow = () => DateTime(2027, 1, 7);
    await _pump(tester,
        <String, Object>{'supporterUnlocked': true, 'christmasTheme': true});
    expect(find.text(L10n.supporterChristmasAfterSeason), findsOneWidget,
        reason: '节后要提示可以关掉，但不替用户自动关');
    expect(AppTokens.christmasLook, isNot(ChristmasLook.off),
        reason: '提示归提示，主题仍然开着');
  });

  testWidgets('D15（v0.15.21）：外观页开关语义高 ≥48，视觉顶外 1dp 可拨（标准 / 液态）',
      (tester) async {
    for (final bool liquid in <bool>[false, true]) {
      liquidGlassActive.value = liquid;
      addTearDown(() => liquidGlassActive.value = false);
      await _pump(tester, <String, Object>{});
      final Finder sw = find.byType(GlassSwitch).last;
      expect(tester.getSize(sw).height, 30,
          reason: 'liquid=$liquid：开关布局仍 30 高（命中扩展不占布局）');
      final SemanticsHandle h = tester.ensureSemantics();
      await tester.pump();
      final SemanticsNode node = tester.getSemantics(sw);
      expect(node.rect.height, greaterThanOrEqualTo(48 - 0.01),
          reason: 'liquid=$liquid：外观页开关语义矩形 ${node.rect} 高应 ≥ 48');
      h.dispose();
      final bool before = tester.widget<GlassSwitch>(sw).value;
      final Rect r = tester.getRect(sw);
      await tester.tapAt(Offset(r.center.dx, r.top - 1));
      await tester.pumpAndSettle();
      expect(tester.widget<GlassSwitch>(sw).value, !before,
          reason: 'liquid=$liquid：视觉顶外 1dp（48 命中区内）应拨动开关');
    }
  });
}
