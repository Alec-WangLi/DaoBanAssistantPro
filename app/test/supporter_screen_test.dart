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

    await tester
        .tap(find.byKey(const Key('supporter-christmas-switch')));
    await tester.pumpAndSettle();

    expect(
        tester
            .widget<GlassSwitch>(find.byKey(const Key('supporter-christmas-switch')))
            .value,
        isTrue);
    expect(find.text(L10n.supporterChristmasHintOn), findsOneWidget,
        reason: '打开后说明文案要换成「已打开」');
    // 场景卡在开关下面，超出首屏，要滚下去才会被构建。
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.byType(ChristmasScene), findsOneWidget,
        reason: '打开后场景卡出现，而且只出现一次');
    final sp = await SharedPreferences.getInstance();
    expect(sp.getBool('christmasTheme'), isTrue,
        reason: '下个版本的外观层要读这个键，拨了不写等于开关是摆设');
  });
}
