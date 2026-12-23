// app/test/alarm_ringing_tight_layout_test.dart
//
// 响铃页在工作机横屏（780×360 − 系统栏 72 = 可用高 288）下的拥挤排布护栏：
// 带 detail 的联动闹钟（标题最多 3 行 + 说明最多 4 行）在特大字号下，标签胶囊
// 本身就可能超过顶部块留出的 120dp；时钟在 Flexible 里被压到 0 之后，内层
// Column 若没有整体收缩就会 bottom 溢出（08_ringing 工装只传 label 测不到）。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/features/alarm/alarm_ringing_screen.dart';

import 'support/plugin_channels.dart';

void main() {
  testWidgets('工作机横屏 + 联动闹钟长说明：不溢出且时钟 / 标签 / 滑块都在',
      (tester) async {
    stubPluginChannels();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(780, 360);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // 不覆盖 FlutterError.onError：widget 测试框架自己会把布局溢出记成待处理异常，
    // 这里取出来断言为空（覆盖它反而会触发 binding 的 pendingException 校验）。
    // 够长以吃满 maxLines（标题 3 行 + 说明 4 行）：780 宽下约 140 / 220 字。
    const label = '夜班装置区巡检交接班提醒' '夜班装置区巡检交接班提醒'
        '夜班装置区巡检交接班提醒' '夜班装置区巡检交接班提醒'
        '夜班装置区巡检交接班提醒' '夜班装置区巡检交接班提醒'
        '夜班装置区巡检交接班提醒' '夜班装置区巡检交接班提醒'
        '夜班装置区巡检交接班提醒' '夜班装置区巡检交接班提醒'
        '夜班装置区巡检交接班提醒' '夜班装置区巡检交接班提醒';
    const detail = '上班前把装置区巡检表与交接班记录一并带上到岗后先确认设备状态再签字有异常立即通知班长处理'
        '上班前把装置区巡检表与交接班记录一并带上到岗后先确认设备状态再签字有异常立即通知班长处理'
        '上班前把装置区巡检表与交接班记录一并带上到岗后先确认设备状态再签字有异常立即通知班长处理'
        '上班前把装置区巡检表与交接班记录一并带上到岗后先确认设备状态再签字有异常立即通知班长处理'
        '上班前把装置区巡检表与交接班记录一并带上到岗后先确认设备状态再签字有异常立即通知班长处理'
        '上班前把装置区巡检表与交接班记录一并带上到岗后先确认设备状态再签字有异常立即通知班长处理'
        '上班前把装置区巡检表与交接班记录一并带上到岗后先确认设备状态再签字有异常立即通知班长处理';

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      builder: (BuildContext context, Widget? child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            padding: const EdgeInsets.only(top: 24, bottom: 48),
            viewPadding: const EdgeInsets.only(top: 24, bottom: 48),
            textScaler: const TextScaler.linear(1.2),
          ),
          child: child!,
        );
      },
      home: const AlarmRingingScreen(label: label, detail: detail),
    ));
    for (int i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(tester.takeException(), isNull, reason: '正常工作机横屏下响铃页不应溢出');
    expect(find.text(label), findsOneWidget);
    expect(find.text(detail), findsOneWidget);
    expect(find.text('上滑关闭'), findsOneWidget);
  });
}
