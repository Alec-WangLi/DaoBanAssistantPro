// app/tool/visual/device_matrix_test.dart
//
// 守门：设备矩阵（device_matrix.dart）是唯一来源 —— 缺项 / 非法 / 无来源 /
// 重复 / 物理像素与 dp 换算不一致会红；合成非法矩阵自证校验函数抓得住。
//
// 同时确认矩阵确实被工装消费（visualVariants 的尺寸都在矩阵里、pumpScreen
// 按档位把 physicalSize / DPR / viewPadding / viewInsets / AppFontSize 落到
// TestFlutterView 与 MediaQuery），并扫 tool/visual 源码不许再手写尺寸枚举。

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

import '../../test/support/source_scan.dart';
import '../../test/support/fixed_clock.dart';
import 'visual_harness.dart';
import 'visual_screens.dart';

void main() {
  // 固定时钟：2026-10-15（kAnchor，5 行月）—— 视觉截图 / 基线 / 金样不随墙钟漂移。
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
    await initializeDateFormatting('en');
    await ensureVisualFonts();
  });
  setUp(setUpVisualPrefs);

  test('真矩阵通过全部结构校验', () {
    expect(validateDeviceMatrix(kDeviceMatrix), isEmpty);
  });

  test('覆盖必选档位（含主流 393×873 / 411×891 与全部既有档位）', () {
    final Set<Size> present =
        kDeviceMatrix.map((p) => p.size).toSet();
    for (final required in kRequiredMatrixSizes) {
      expect(present, contains(required),
          reason: '设备矩阵缺档位 $required —— 既有覆盖不许丢，主流宽度不许缺');
    }
    // 主流新宽度必须各自独立成档（不是复用 420）。
    expect(kDeviceMatrixById['phone_393']?.size, const Size(393, 873));
    expect(kDeviceMatrixById['phone_411']?.size, const Size(411, 891));
    // 工作机横屏必须带系统栏（否则 24+48 的可用高判档就测不到）。
    final work = deviceProfile('work_landscape');
    expect(work.padding.top, 24);
    expect(work.padding.bottom, 48);
    expect(work.size, const Size(780, 360));
  });

  test('既有常量与矩阵同源', () {
    expect(kVisualSize, deviceProfile('phone_420').size);
    expect(kFoldOpenSize, deviceProfile('fold_open').size);
    expect(kFoldCoverSize, deviceProfile('fold_cover').size);
    expect(kTabletSize, deviceProfile('tablet').size);
    expect(kPhone393Size, deviceProfile('phone_393').size);
    expect(kPhone411Size, deviceProfile('phone_411').size);
  });

  test('复核日期是合法 ISO 日期', () {
    expect(RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(kDeviceMatrixReviewedOn), isTrue);
    expect(DateTime.tryParse(kDeviceMatrixReviewedOn), isNotNull);
  });

  test('自证：缺项 / 非法 / 无来源 / 重复都会被抓到', () {
    DeviceProfile clone(
      DeviceProfile base, {
      String? id,
      String? source,
      Size? size,
      double? dpr,
      DeviceInsets? padding,
      DeviceInsets? viewInsets,
      String? locale,
    }) =>
        DeviceProfile(
          id: id ?? base.id,
          label: base.label,
          size: size ?? base.size,
          dpr: dpr ?? base.dpr,
          source: source ?? base.source,
          kind: base.kind,
          padding: padding ?? base.padding,
          viewInsets: viewInsets ?? base.viewInsets,
          locale: locale ?? base.locale,
        );

    final DeviceProfile ok = kDevicePhone393;
    expect(validateDeviceMatrix(<DeviceProfile>[ok]), isEmpty);

    // 空矩阵。
    expect(validateDeviceMatrix(const <DeviceProfile>[]), isNotEmpty);
    // 非法 id。
    expect(validateDeviceMatrix(<DeviceProfile>[clone(ok, id: 'Bad-Id')]),
        isNotEmpty);
    // 重复 id。
    expect(validateDeviceMatrix(<DeviceProfile>[ok, clone(ok)]), isNotEmpty);
    // 重复档位（不同 id、同尺寸/DPR/insets）。
    expect(
        validateDeviceMatrix(
            <DeviceProfile>[ok, clone(ok, id: 'phone_393_copy')]),
        isNotEmpty);
    // 零 / 负 / 非有限尺寸。
    expect(validateDeviceMatrix([clone(ok, size: const Size(0, 873))]),
        isNotEmpty);
    expect(validateDeviceMatrix([clone(ok, size: const Size(-393, 873))]),
        isNotEmpty);
    expect(
        validateDeviceMatrix(
            [clone(ok, size: const Size(double.nan, 873))]),
        isNotEmpty);
    // 非法 DPR。
    expect(validateDeviceMatrix([clone(ok, dpr: 0)]), isNotEmpty);
    expect(validateDeviceMatrix([clone(ok, dpr: double.infinity)]), isNotEmpty);
    // 无来源 / 占位来源。
    expect(validateDeviceMatrix([clone(ok, source: '')]), isNotEmpty);
    expect(validateDeviceMatrix([clone(ok, source: 'TODO 以后补')]), isNotEmpty);
    expect(validateDeviceMatrix([clone(ok, source: '随便写的尺寸')]), isNotEmpty);
    // 负 padding / 超出屏幕的 padding。
    expect(
        validateDeviceMatrix(
            [clone(ok, padding: const DeviceInsets(top: -1))]),
        isNotEmpty);
    expect(
        validateDeviceMatrix([
          clone(ok,
              padding: const DeviceInsets(top: 500, bottom: 500)),
        ]),
        isNotEmpty);
    // 非法 locale。
    expect(validateDeviceMatrix([clone(ok, locale: 'fr')]), isNotEmpty);
  });

  testWidgets('pumpScreen 按设备档位落入 TestFlutterView 与 MediaQuery', (tester) async {
    // 合成一个带键盘 insets 的档位，验证 viewInsets / viewPadding / 字号落点。
    const DeviceProfile custom = DeviceProfile(
      id: 'custom_inset_probe',
      label: '合成探针',
      size: Size(393, 873),
      dpr: 2.75,
      kind: DeviceClass.phone,
      padding: DeviceInsets(top: 24, bottom: 48),
      viewInsets: DeviceInsets(bottom: 280),
      source: '合成探针（仅测试 viewInsets 管道；非真实设备档位）',
      fontSize: AppFontSize.large,
    );
    Size? mqSize;
    EdgeInsets? mqPadding;
    EdgeInsets? mqViewPadding;
    EdgeInsets? mqViewInsets;
    double? scaledTen;
    await pumpScreen(
      tester,
      home: Builder(builder: (context) {
        final mq = MediaQuery.of(context);
        mqSize = mq.size;
        mqPadding = mq.padding;
        mqViewPadding = mq.viewPadding;
        mqViewInsets = mq.viewInsets;
        scaledTen = mq.textScaler.scale(10);
        return const SizedBox.shrink();
      }),
      overrides: const [],
      device: custom,
      fontSize: custom.fontSize,
      padding: fakePadding(custom.padding),
    );
    expect(mqSize, custom.size);
    expect(mqPadding, const EdgeInsets.only(top: 24, bottom: 48));
    expect(mqViewPadding, const EdgeInsets.only(top: 24, bottom: 48));
    expect(mqViewInsets, const EdgeInsets.only(bottom: 280));
    // App 自管字号 = TextScaler.linear(fontSize.scale)，不是系统字号。
    expect(scaledTen, closeTo(10 * AppFontSize.large.scale, 1e-6));
    await teardownVisual(tester);
  });

  testWidgets('新档位 393 / 411 走真实 View 管道：物理像素 ↔ dp 换算正确',
      (tester) async {
    for (final DeviceProfile p in <DeviceProfile>[
      kDevicePhone393,
      kDevicePhone411,
      kDevicePhone360,
      kDevicePhone420,
      kDeviceWorkLandscape,
      kDeviceFoldOpen,
      kDeviceFoldCover,
    ]) {
      await pumpScreen(
        tester,
        home: const SizedBox.shrink(),
        overrides: const [],
        device: p,
      );
      // pumpScreen 内部已调 expectViewMatchesDevice；这里再独立算一次逆换算。
      final view = tester.view;
      expect(view.physicalSize.width / view.devicePixelRatio,
          closeTo(p.size.width, 1e-6),
          reason: '${p.id} 逻辑宽');
      expect(view.physicalSize.height / view.devicePixelRatio,
          closeTo(p.size.height, 1e-6),
          reason: '${p.id} 逻辑高');
      expect(view.viewPadding.bottom / view.devicePixelRatio,
          closeTo(p.padding.bottom, 1e-6),
          reason: '${p.id} 底部安全区 dp');
      await teardownVisual(tester);
    }
  });

  test('visualVariants 的每个尺寸都来自矩阵', () {
    final Set<Size> matrixSizes = kDeviceMatrix.map((p) => p.size).toSet();
    for (final v in visualVariants) {
      expect(matrixSizes, contains(v.size),
          reason: 'visualVariants ${v.suffix} 尺寸 ${v.size} 不在设备矩阵里');
    }
  });

  test('源码守卫：tool/visual 下不许再手写尺寸枚举（device_matrix.dart 除外）', () {
    final RegExp literalSize = RegExp(r'\bSize\(\s*\d+(?:\.\d+)?\s*,');
    final List<String> offenders = <String>[];
    for (final entity in Directory('tool/visual').listSync()) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final name = entity.path.replaceAll(r'\', '/').split('/').last;
      if (name == 'device_matrix.dart' ||
          name == 'device_matrix_test.dart') {
        continue; // 唯一来源 + 自带合成反例的守门测试
      }
      final code = blankNonCode(entity.readAsStringSync());
      final lines = code.split('\n');
      for (var i = 0; i < lines.length; i++) {
        if (literalSize.hasMatch(lines[i])) {
          offenders.add('$name:${i + 1} ${lines[i].trim()}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: '设备尺寸只能写在 device_matrix.dart；这些手写 Size(x, y) 请改成矩阵常量/档位：\n'
            '  ${offenders.join('\n  ')}');
  });
}
