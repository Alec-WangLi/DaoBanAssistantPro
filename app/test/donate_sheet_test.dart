// app/test/donate_sheet_test.dart
//
// 打赏弹层的金额与两个入口。二维码图片走真实 asset（pubspec 里已挂），
// 所以这里同时验证「图能加载、弹窗能出来」。
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/features/profile/donate_sheet.dart';
import 'package:shiftassistantpro/features/profile/supporter_store.dart';

const _settingsChannel = MethodChannel('com.daoban.shiftassistantpro/settings');

Future<void> _pumpSheet(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: DonateSheet())),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => L10n.locale = 'zh');

  testWidgets('默认 ¥5，点微信弹出二维码并写当前金额', (tester) async {
    // 点「微信」先走 saveImageToGallery；不 mock 的话真实通道在测试环境里没有响应，
    // 弹窗永远出不来。这里只求它能返回，不关心成功失败（保存失败的回落另有用例）。
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_settingsChannel, (call) async {
      if (call.method == 'saveImageToGallery') {
        return 'content://media/external/images/media/1';
      }
      return null;
    });
    addTearDown(
        () => messenger.setMockMethodCallHandler(_settingsChannel, null));

    await _pumpSheet(tester);
    expect(find.text(L10n.donateAmountLabel(5)), findsOneWidget);

    await tester.tap(find.text(L10n.donateWechat));
    await tester.pumpAndSettle();

    expect(find.text(L10n.donateScanTitle), findsOneWidget);
    expect(find.text(L10n.donateAmountHint(5)), findsOneWidget);
  });

  testWidgets('自定义金额 88 会带到二维码弹窗', (tester) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_settingsChannel, (call) async {
      if (call.method == 'saveImageToGallery') {
        return 'content://media/external/images/media/1';
      }
      return null;
    });
    addTearDown(
        () => messenger.setMockMethodCallHandler(_settingsChannel, null));

    await _pumpSheet(tester);

    await tester.tap(find.text(L10n.donateCustom));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '88');
    await tester.tap(find.text(L10n.confirm));
    await tester.pumpAndSettle();

    await tester.tap(find.text(L10n.donateWechat));
    await tester.pumpAndSettle();
    expect(find.text(L10n.donateAmountHint(88)), findsOneWidget);
  });

  testWidgets('自定义金额 0 留在弹窗里提示，不关窗', (tester) async {
    await _pumpSheet(tester);
    await tester.tap(find.text(L10n.donateCustom));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '0');
    await tester.tap(find.text(L10n.confirm));
    await tester.pumpAndSettle();

    expect(find.text(L10n.donateCustomInvalid), findsOneWidget);
    expect(find.text(L10n.donateCustomTitle), findsOneWidget);
  });

  testWidgets('支付宝走 alipays scheme，收款链接取自二维码内容', (tester) async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_settingsChannel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(
        () => messenger.setMockMethodCallHandler(_settingsChannel, null));

    await _pumpSheet(tester);
    await tester.tap(find.text(L10n.donateAlipay));
    await tester.pumpAndSettle();

    expect(calls, isNotEmpty);
    expect(calls.last.method, 'openUrl');
    final url = (calls.last.arguments as Map)['url'] as String;
    expect(url, startsWith('alipays://platformapi/startapp?saId=10000007&qrcode='));
    expect(url, contains(Uri.encodeComponent(alipayQrContent)));
  });

  testWidgets('支付宝唤起失败时回落到二维码', (tester) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_settingsChannel, (call) async {
      if (call.method == 'openUrl') {
        throw PlatformException(code: 'OPEN_URL_FAILED');
      }
      return null;
    });
    addTearDown(
        () => messenger.setMockMethodCallHandler(_settingsChannel, null));

    await _pumpSheet(tester);
    await tester.tap(find.text(L10n.donateAlipay));
    await tester.pumpAndSettle();

    expect(find.text(L10n.donateScanTitle), findsOneWidget);
    expect(find.text(L10n.donateAmountHint(5)), findsOneWidget);
  });

  testWidgets('我已完成支付后写入解锁状态并关掉弹层', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const Scaffold(body: DonateSheet()),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text(L10n.donatePaidUnlock));
    await tester.pumpAndSettle();
    await tester.tap(find.text(L10n.donateUnlockConfirm));
    await tester.pumpAndSettle();

    expect(await readSupporterUnlocked(), isTrue);
    // 弹层这一层已经关掉，回到宿主。
    expect(find.text('open'), findsOneWidget);
  });

  // ── 微信收款码保存到相册（2027-01-02） ────────────────────────────────────
  //
  // 微信经营收款码没有公开的「唤起付款页」接口，只能走「微信 → 扫一扫 → 相册」。
  // 所以点「微信」时先把二维码写进系统相册（MediaStore，走 settings 通道的
  // `saveImageToGallery`），成功才把弹窗文案换成「已保存到相册」并给出「打开微信」
  // （`weixin://`）；保存失败回落到旧的「截图后相册识别」文案并提示。

  testWidgets('点微信先把二维码字节存到相册，成功时弹窗给出「已保存」文案与「打开微信」',
      (tester) async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_settingsChannel, (call) async {
      calls.add(call);
      if (call.method == 'saveImageToGallery') {
        return 'content://media/external/images/media/42';
      }
      return null;
    });
    addTearDown(
        () => messenger.setMockMethodCallHandler(_settingsChannel, null));

    await _pumpSheet(tester);
    await tester.tap(find.text(L10n.donateWechat));
    await tester.pumpAndSettle();

    final saveCalls =
        calls.where((c) => c.method == 'saveImageToGallery').toList();
    expect(saveCalls, hasLength(1));
    final args = (saveCalls.single.arguments as Map).cast<String, Object?>();
    final bytes = args['bytes'] as Uint8List;
    // 真实的 assets/donate/wechat.png（约 122 KB），不是占位字节：钉 PNG 魔数
    // 再跟 asset 逐字节比 —— alipay.png 也过 1024 与魔数，只有全等才分得出换错码。
    expect(bytes.sublist(0, 8),
        equals([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
        reason: '传过去的应是 PNG 图片');
    final expected =
        (await rootBundle.load('assets/donate/wechat.png')).buffer.asUint8List();
    expect(bytes, equals(expected), reason: '存的必须是微信收款码那张图');
    expect(args['name'] as String, endsWith('.png'));
    expect(args['mime'], 'image/png');

    expect(find.text(L10n.donateScanTitle), findsOneWidget);
    expect(find.text(L10n.donateScanWechatSaved), findsOneWidget);
    expect(find.text(L10n.donateOpenWechat), findsOneWidget);
    expect(find.text(L10n.donateScanWechat), findsNothing);
  });

  testWidgets('保存到相册失败：回落旧文案、没有「打开微信」、并提示保存失败',
      (tester) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_settingsChannel, (call) async {
      if (call.method == 'saveImageToGallery') {
        throw PlatformException(code: 'SAVE_IMAGE_FAILED');
      }
      return null;
    });
    addTearDown(
        () => messenger.setMockMethodCallHandler(_settingsChannel, null));

    await _pumpSheet(tester);
    await tester.tap(find.text(L10n.donateWechat));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull,
        reason: '保存失败不抛给界面，只回落文案并提示');
    expect(find.text(L10n.donateScanTitle), findsOneWidget);
    expect(find.text(L10n.donateScanWechat), findsOneWidget);
    expect(find.text(L10n.donateScanWechatSaved), findsNothing);
    expect(find.text(L10n.donateOpenWechat), findsNothing);
    expect(find.text(L10n.donateSaveWechatFailed), findsOneWidget);
  });

  testWidgets('保存成功后点「打开微信」走 weixin:// 并先关掉二维码弹窗',
      (tester) async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_settingsChannel, (call) async {
      calls.add(call);
      if (call.method == 'saveImageToGallery') {
        return 'content://media/external/images/media/42';
      }
      return null;
    });
    addTearDown(
        () => messenger.setMockMethodCallHandler(_settingsChannel, null));

    await _pumpSheet(tester);
    await tester.tap(find.text(L10n.donateWechat));
    await tester.pumpAndSettle();
    await tester.tap(find.text(L10n.donateOpenWechat));
    await tester.pumpAndSettle();

    expect(find.text(L10n.donateScanTitle), findsNothing,
        reason: '弹窗先关掉，再拉起微信');
    final openCalls = calls.where((c) => c.method == 'openUrl').toList();
    expect(openCalls, hasLength(1));
    final url = ((openCalls.single.arguments as Map)['url']) as String;
    expect(url, startsWith('weixin://'));
  });

  testWidgets('「打开微信」失败：提示打不开微信', (tester) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_settingsChannel, (call) async {
      if (call.method == 'saveImageToGallery') {
        return 'content://media/external/images/media/42';
      }
      if (call.method == 'openUrl') {
        throw PlatformException(code: 'OPEN_URL_FAILED');
      }
      return null;
    });
    addTearDown(
        () => messenger.setMockMethodCallHandler(_settingsChannel, null));

    await _pumpSheet(tester);
    await tester.tap(find.text(L10n.donateWechat));
    await tester.pumpAndSettle();
    await tester.tap(find.text(L10n.donateOpenWechat));
    await tester.pumpAndSettle();

    expect(find.text(L10n.donateOpenWechatFailed), findsOneWidget);
  });
}
