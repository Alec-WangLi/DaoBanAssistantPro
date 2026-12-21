// app/test/supporter_screen_test.dart
//
// 支持者专属页：第一封来信 + 专属外观里的圣诞外观开关。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_switch.dart';
import 'package:shiftassistantpro/features/profile/christmas_scene.dart';
import 'package:shiftassistantpro/features/profile/supporter_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AppTokens.christmasLook = ChristmasLook.off;
    L10n.locale = 'zh';
  });

  tearDown(() => AppTokens.christmasLook = ChristmasLook.off);

  testWidgets('支持者页显示来信与圣诞外观开关，拨一下会落盘', (tester) async {
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: SupporterScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.text(L10n.supporterLetterTitle), findsOneWidget);
    expect(find.textContaining('谢谢你愿意'), findsOneWidget);

    expect(find.text(L10n.supporterChristmasTitle), findsOneWidget);
    expect(find.text(L10n.supporterChristmasHintOff), findsOneWidget);
    expect(find.byType(ChristmasScene), findsNothing,
        reason: '关着就不该有那张场景卡');

    expect(
        tester
            .widget<GlassSwitch>(find.byKey(const Key('supporter-christmas-switch')))
            .value,
        isFalse,
        reason: '默认关，不能替用户静默打开一个还没上线的外观');

    // v0.15.4 起工资计算开关卡插在来信与圣诞外观之间，圣诞开关落到首屏外。
    await tester.scrollUntilVisible(
        find.byKey(const Key('supporter-christmas-switch')), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester
        .tap(find.byKey(const Key('supporter-christmas-switch')));
    // v0.14.31 起贺卡自带常驻落雪（独立 Ticker），ListView 预取范围里一构建
    // 出来 pumpAndSettle 就永远等不到停 —— 有界推进。
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }

    expect(
        tester
            .widget<GlassSwitch>(find.byKey(const Key('supporter-christmas-switch')))
            .value,
        isTrue);
    expect(find.text(L10n.supporterChristmasHintOn), findsOneWidget,
        reason: '打开后说明文案要换成「已打开」');
    // 场景卡在开关下面，超出首屏，要滚下去才会被构建。
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    // v0.14.31 起贺卡里有常驻落雪（独立 Ticker），不能 pumpAndSettle：
    // 有界推进到暖窗点亮（durSceneLight）跑完即可。
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    expect(find.byType(ChristmasScene), findsOneWidget,
        reason: '打开后场景卡出现，而且只出现一次');
    final sp = await SharedPreferences.getInstance();
    expect(sp.getBool('christmasTheme'), isTrue,
        reason: '下个版本的外观层要读这个键，拨了不写等于开关是摆设');
  });
}
