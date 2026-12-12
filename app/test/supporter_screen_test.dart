// app/test/supporter_screen_test.dart
//
// 支持者专属页：第一封来信 + 专属外观里的圣诞外观开关。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_switch.dart';
import 'package:shiftassistantpro/features/profile/supporter_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    L10n.locale = 'zh';
  });

  testWidgets('支持者页显示来信与圣诞外观开关，拨一下会落盘', (tester) async {
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: SupporterScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.text(L10n.supporterLetterTitle), findsOneWidget);
    expect(find.textContaining('谢谢你愿意'), findsOneWidget);

    // 这版还没有真正的圣诞外观，但开关要先能拨、能记住。
    expect(find.text(L10n.supporterChristmasTitle), findsOneWidget);
    expect(find.text(L10n.supporterChristmasHintOff), findsOneWidget);

    expect(tester.widget<GlassSwitch>(find.byType(GlassSwitch)).value, isFalse,
        reason: '默认关，不能替用户静默打开一个还没上线的外观');

    await tester.tap(find.byType(GlassSwitch));
    await tester.pumpAndSettle();

    expect(tester.widget<GlassSwitch>(find.byType(GlassSwitch)).value, isTrue);
    final sp = await SharedPreferences.getInstance();
    expect(sp.getBool('christmasTheme'), isTrue,
        reason: '下个版本的外观层要读这个键，拨了不写等于开关是摆设');
  });
}
