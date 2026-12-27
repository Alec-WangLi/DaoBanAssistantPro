// app/test/app_icon_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/app_sizes.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/widgets/app_icon.dart';

Future<Icon> _pumpIcon(WidgetTester tester,
    {double textScale = 1, double size = AppTokens.iconMd}) async {
  await tester.pumpWidget(MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(
          size: const Size(400, 400), textScaler: TextScaler.linear(textScale)),
      child: Center(child: AppIcon(Icons.alarm_outlined, size: size)),
    ),
  ));
  return tester.widget<Icon>(find.byType(Icon));
}

void main() {
  testWidgets('AppIcon 渲染给定 size，并开启 applyTextScaling（D13/D18）', (tester) async {
    final icon = await _pumpIcon(tester, size: AppTokens.iconLg);
    expect(icon.size, AppTokens.iconLg);
    expect(icon.icon, Icons.alarm_outlined);
    expect(icon.applyTextScaling, isTrue,
        reason: '图标随环境 textScaler 同比例放大（= 根部的有效字号倍率）');
  });

  testWidgets('倍率 1.0：实际渲染尺寸 = 基础档；倍率 1.5：= 基础档 × 1.5', (tester) async {
    final Size base = await _pumpIcon(tester, textScale: 1).then((_) =>
        tester.getSize(find.byType(Icon)));
    expect(base, const Size.square(AppTokens.iconMd),
        reason: '1.0× 时图标不变');

    await _pumpIcon(tester, textScale: AppSizes.fontScaleMax);
    final Size scaled = tester.getSize(find.byType(Icon));
    expect(scaled,
        const Size.square(AppTokens.iconMd * AppSizes.fontScaleMax),
        reason: '最大倍率 1.5× 时图标 = 20 × 1.5 = 30');
  });

  test('D18 三档尺寸令牌值不变', () {
    expect(AppTokens.iconSm, 16);
    expect(AppTokens.iconMd, 20);
    expect(AppTokens.iconLg, 24);
    expect(AppSizes.iconXl, 48);
  });
}
