// app/test/supporter_christmas_test.dart
//
// 支持者专属圣诞外观开关的三件事：
//   1. 默认关 —— 不替用户静默打开一个还没上线的外观。
//   2. 打开后写进 SharedPreferences，重建 notifier 仍是开的（跨启动记住）。
//   3. 「清空重置」回默认 —— 它与其余外观项同一组，不属于要保留的支持者身份。
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('默认关', () async {
    final n = AppSettingsNotifier();
    await pumpEventQueue();
    expect(n.state.christmasTheme, isFalse);
    n.dispose();
  });

  test('打开后持久化；重建仍开；清空重置回关', () async {
    final n = AppSettingsNotifier();
    await pumpEventQueue();
    await n.setChristmasTheme(true);
    expect(n.state.christmasTheme, isTrue);

    final sp = await SharedPreferences.getInstance();
    expect(sp.getBool('christmasTheme'), isTrue, reason: '要能跨启动记住');
    n.dispose();

    // 重建一个 notifier（模拟下次启动）。
    final n2 = AppSettingsNotifier();
    await pumpEventQueue();
    expect(n2.state.christmasTheme, isTrue, reason: '启动时要读回上次的选择');

    n2.resetToDefaults();
    expect(n2.state.christmasTheme, isFalse,
        reason: '清空重置 = 外观整组回默认；支持者身份另由 supporterUnlocked 保留');
    n2.dispose();
  });
}
