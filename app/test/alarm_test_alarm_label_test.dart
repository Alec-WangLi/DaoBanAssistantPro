// app/test/alarm_test_alarm_label_test.dart
//
// 「测试闹钟」走到原生那一刻的标题：英文界面不许再把中文「测试闹钟」传给通知。
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/features/alarm/alarm_service.dart';

import 'support/fixed_clock.dart';

const MethodChannel _settings =
    MethodChannel('com.daoban.shiftassistantpro/settings');
const MethodChannel _notifications =
    MethodChannel('dexterous.com/flutter/local_notifications');

void main() {
  useFixedNow();
  TestWidgetsFlutterBinding.ensureInitialized();

  test('测试闹钟的标题走 L10n：英文界面传 Test alarm，中文界面传 测试闹钟', () async {
    final labels = <Object?>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_settings, (call) async {
      if (call.method == 'scheduleNativeAlarm') {
        labels.add((call.arguments as Map)['label']);
      }
      return null;
    });
    messenger.setMockMethodCallHandler(_notifications, (call) async => null);
    addTearDown(() {
      messenger.setMockMethodCallHandler(_settings, null);
      messenger.setMockMethodCallHandler(_notifications, null);
      L10n.locale = 'zh';
    });

    L10n.locale = 'en';
    await AlarmService.testAlarm();
    expect(labels, ['Test alarm']);

    labels.clear();
    L10n.locale = 'zh';
    await AlarmService.testAlarm();
    expect(labels, ['测试闹钟']);
  });
}
