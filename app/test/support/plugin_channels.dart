// app/test/support/plugin_channels.dart
//
// 把插件通道挂上空实现。
//
// 测试环境没有原生侧，没人接的 `MethodChannel` 会抛 `MissingPluginException`；
// 而权限请求这类调用多半是在 `initState` 里 fire-and-forget 出去的（主壳就是这样：
// `home_shell.dart` 首帧后调 `AlarmService.requestPermissions()`），异常没有调用者
// 去接，就成了未处理异步错误 —— `flutter_test` 直接判整个用例失败，报的还是
// 「Multiple exceptions were detected」这种与真因隔了三层的消息。
//
// 统一返回 null 等价于「权限一个都没给」，界面落在一个确定的状态上。
//
// 原本长在 `tool/visual/visual_harness.dart` 里。`test/` 下凡是要 pump 主壳的用例
// 都需要它（主壳首帧后必请求权限），所以抽到这里共用 —— 与 `source_scan.dart`
// 同一条理由：抄一份的话，两份迟早走偏，而走偏的表现是「某个用例突然开始报一个
// 与它无关的错」。
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// 需要挂桩的通道。以后主壳首帧后再调什么原生侧，往这里加。
const List<String> kStubbedChannels = <String>[
  'dexterous.com/flutter/local_notifications',
  'com.daoban.shiftassistantpro/settings',
];

/// 按通道覆盖的假实现：key = 通道名，value = 该通道的 handler。
typedef PluginChannelHandler = Future<Object?> Function(MethodCall call);

/// 装一次即可，登记在 `TestDefaultBinaryMessengerBinding` 上，整个用例有效。
///
/// **必须在 `testWidgets` 体里调**（要 binding 已初始化）—— 放 `setUpAll` 里
/// 有些顺序下 binding 还没起来。
///
/// [overrides] 按通道名替换默认的恒 null 桩（例：导出用例要让
/// `com.daoban.shiftassistantpro/settings` 的 `saveBackupFile` 返回结果）；
/// 不在 [kStubbedChannels] 里的通道（如 `plugins.flutter.io/path_provider`）
/// 只有显式给了 override 才挂桩。注意：页面 helper 内部会以无参方式再调一次
/// 本函数把通道重置成恒 null —— 需要接管某通道的用例请在 pump 之后用
/// [stubPluginChannel] 覆盖。
void stubPluginChannels({
  Map<String, PluginChannelHandler> overrides = const <String,
      PluginChannelHandler>{},
}) {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  for (final name in kStubbedChannels) {
    messenger.setMockMethodCallHandler(
        MethodChannel(name), overrides[name] ?? (call) async => null);
  }
  for (final entry in overrides.entries) {
    if (kStubbedChannels.contains(entry.key)) continue;
    messenger.setMockMethodCallHandler(
        MethodChannel(entry.key), entry.value);
  }
}

/// 在页面已挂好空桩之后接管单个通道（或传 null 撤销 mock）。
void stubPluginChannel(String name, PluginChannelHandler? handler) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(MethodChannel(name), handler);
}
