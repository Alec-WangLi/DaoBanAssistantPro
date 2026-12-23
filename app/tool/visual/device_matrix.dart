// app/tool/visual/device_matrix.dart
//
// **设备矩阵的唯一来源**：逻辑尺寸（dp）、DPR、系统栏（viewPadding）、
// 输入法 insets、默认 locale / 亮度 / 字号档，以及每条档位的来源出处。
//
// 为什么收成数据：此前尺寸散在 `visual_harness.dart`、`render_screens_test.dart`、
// `text_fit_guard_test.dart`、`visual_screens.dart` 四处手工枚举 —— 加一个宽度
// 要改四处，漏一处就等于「这一档在某个护栏里结构性地不存在」（v0.14.7 的教训）。
// 现在新增 / 调整设备只改这一个文件，`device_matrix_test.dart` 守门（缺项、非法、
// 无来源、重复、物理像素与 dp 换算不一致都会红）。
//
// 口径说明（别宣传过头）：
// - Flutter 视觉工装覆盖的是 **App 自管字号四档**（`AppFontSize` → 根部
//   `MediaQuery(textScaler: TextScaler.linear(fontSize.scale))`）与中 / 英、浅 / 深；
//   v0.11.12 起根部的 `MediaQuery` 会把平台报上来的 `textScaler` 整个换掉，
//   所以这里**不覆盖 Android 系统字号**。系统字号缩放与原生小组件由 Android
//   JVM 层（`app/android/app/src/test/**`，Robolectric / Roborazzi）负责。
// - 逻辑尺寸来自 Android 像素分辨率 ÷ density（dp = px / (dpi / 160)）。
//   主流「取整」档（393×873、411×891）按真机上报的整数 dp 取整，物理像素由
//   `逻辑 dp × DPR` 反算（浮点精确值），测试里断言 `physicalSize / devicePixelRatio`
//   与逻辑尺寸一致 —— 不靠错算蒙混。
// - 折叠外屏（424×820）沿用 2026-11-30 入档的既有工装常量口径，未在本次
//   重新真机实测，来源字段里如实标注。

import 'dart:ui' show Brightness, Size;

import 'package:shiftassistantpro/state/app_settings.dart' show AppFontSize;

/// 本矩阵所有来源与换算的复核日期（ISO 日期）。
const String kDeviceMatrixReviewedOn = '2026-12-23';

/// 档位类别：仅用于阅读 / 分组，不参与布局判断。
enum DeviceClass {
  phone,
  smallWindow,
  landscape,
  foldOpen,
  foldCover,
  tablet,
  wide,
  car,
}

/// 逻辑像素的四边内边距（系统栏 / 安全区 / 输入法 insets 共用）。
class DeviceInsets {
  const DeviceInsets({
    this.left = 0,
    this.top = 0,
    this.right = 0,
    this.bottom = 0,
  });

  final double left;
  final double top;
  final double right;
  final double bottom;

  static const DeviceInsets zero = DeviceInsets();

  bool get isZero => left == 0 && top == 0 && right == 0 && bottom == 0;
}

/// 一套设备档位。所有长度单位是**逻辑 dp**，[dpr] 是设备像素比。
class DeviceProfile {
  const DeviceProfile({
    required this.id,
    required this.label,
    required this.size,
    required this.dpr,
    required this.source,
    required this.kind,
    this.padding = DeviceInsets.zero,
    this.viewInsets = DeviceInsets.zero,
    this.locale = 'zh',
    this.brightness = Brightness.light,
    this.fontSize = AppFontSize.standard,
  });

  /// snake_case 唯一标识（出图后缀 / 测试配置名沿用旧名之外的新键）。
  final String id;

  /// 人看的短名（含逻辑尺寸）。
  final String label;

  /// 逻辑尺寸（dp）。
  final Size size;

  /// 设备像素比（px / dp）。
  final double dpr;

  /// 系统栏 / 安全区（viewPadding = padding，无输入法时）。
  final DeviceInsets padding;

  /// 输入法 / 弹层占用的 insets（viewInsets）。
  final DeviceInsets viewInsets;

  /// 来源出处：分辨率、density、换算或既有档位说明。
  final String source;

  final DeviceClass kind;

  /// 该档默认 locale（'zh' / 'en'）；矩阵交叉时会被覆盖。
  final String locale;

  /// 该档默认亮度；矩阵交叉时会被覆盖。
  final Brightness brightness;

  /// 该档默认字号档（App 自管四档之一）；矩阵交叉时会被覆盖。
  final AppFontSize fontSize;

  /// 物理像素尺寸 = 逻辑 dp × DPR。
  Size get physicalSize => Size(size.width * dpr, size.height * dpr);

  /// 逻辑尺寸宽高（dp）。
  double get width => size.width;
  double get height => size.height;

  /// App 自管字号倍率（不是 Android 系统字号）。
  double get textScale => fontSize.scale;
}

// ---------------------------------------------------------------------------
// 单一尺寸常量（既有名字继续由 visual_harness.dart re-export）
// ---------------------------------------------------------------------------

const Size kPhone320Size = Size(320, 640);
const Size kPhone360Size = Size(360, 780);
const Size kPhone393Size = Size(393, 873);
const Size kPhone411Size = Size(411, 891);
const Size kPhone420Size = Size(420, 900);
const Size kSmallWindowSize = Size(200, 400);
const Size kWorkLandscapeSize = Size(780, 360);
const Size kLandscape900Size = Size(900, 420);
const Size kFoldOpenSize = Size(701, 841);
const Size kFoldCoverSize = Size(424, 820);
const Size kTabletSize = Size(800, 1280);
const Size kWideSize = Size(1280, 800);
const Size kCarSize = Size(1920, 720);

/// 既有基准画布 420×900（别名，保持旧调用点常量名）。
const Size kVisualSize = kPhone420Size;

// ---------------------------------------------------------------------------
// 来源字段（每条都可追溯；更新时同步 kDeviceMatrixReviewedOn）
// ---------------------------------------------------------------------------

const String _src320 =
    '720×1440 px @360dpi（2.25x，Android 密度中间档）→ 320×640 dp；'
    '720/2.25=320、1440/2.25=640（复核 2026-12-23）';
const String _src360 =
    '1080×2340 px @480dpi（3.0x，Android xxhdpi 480 分桶）→ 360×780 dp；'
    '既有 360×780 窄屏档（复核 2026-12-23）';
const String _src393 =
    '1080×2400 px @440dpi（2.75x）→ 392.7×872.7 dp，按真机上报取整为 '
    '393×873 dp（主流 1080p 中置挖孔机型逻辑宽度；复核 2026-12-23）';
const String _src411 =
    '1080×2340 px @420dpi（2.625x，Android 420 分桶常见档）→ 411.4×891.4 dp，'
    '按真机上报取整为 411×891 dp（Pixel / 三星 1080p 档常见逻辑尺寸；复核 2026-12-23）';
const String _src420 =
    '1260×2700 px @480dpi（3.0x）→ 420×900 dp；既有基准 kVisualSize，'
    'K90 Pro Max 一类 6.8 寸机型量级（复核 2026-12-23）';
const String _srcSmall =
    '真机 adb dumpsys（Redmi K90 Pro Max 1200×2608 @480dpi）freeform '
    'mCurrentConfig sw200dp w200dp h400dp；既有 visualVariants 小窗档（复核 2026-12-23）';
const String _srcWorkLandscape =
    '既有 workLandscape 780×360 dp（2340×1080 px @480dpi/3.0x），加横屏系统栏 '
    'top 24 / bottom 48 dp（2026-12-02 真机反馈档）；复核 2026-12-23';
const String _srcLandscape900 =
    '900×420 dp（2700×1260 px @480dpi/3.0x，由 420×900 竖屏旋转）；'
    '既有 visualVariants landscape 档（复核 2026-12-23）';
const String _srcFoldOpen =
    'Pixel Fold 内屏 2208×1840 px @420dpi（2.625x）→ 841.1×700.9 dp，'
    '竖持取既有 kFoldOpenSize 701×841 dp（复核 2026-12-23）';
const String _srcFoldCover =
    '既有 kFoldCoverSize 424×820 dp（2026-11-30 折叠外屏档，Pixel Fold 一类口径）；'
    '沿用入档常量，本次未重新实测，待真机 dumpsys 复核';
const String _srcTablet =
    '10 寸平板 1600×2560 px @320dpi（2.0x）→ 800×1280 dp；'
    '既有 kTabletSize 平板竖持档（复核 2026-12-23）';
const String _srcWide =
    '宽屏 1280×800 dp（2560×1600 px @320dpi/2.0x）；既有 wide 档（复核 2026-12-23）';
const String _srcCar =
    '车机 1920×720 dp（既有 car 档，2026-10-13 车机反馈尺寸）；'
    '工装 DPR 沿用 2.0x 约定（复核 2026-12-23）';

// ---------------------------------------------------------------------------
// 矩阵（顺序即展示顺序）
// ---------------------------------------------------------------------------

const DeviceProfile kDevicePhone320 = DeviceProfile(
  id: 'phone_320',
  label: '320×640',
  size: kPhone320Size,
  dpr: 2.25,
  kind: DeviceClass.phone,
  source: _src320,
);

const DeviceProfile kDevicePhone360 = DeviceProfile(
  id: 'phone_360',
  label: '360×780',
  size: kPhone360Size,
  dpr: 3.0,
  kind: DeviceClass.phone,
  source: _src360,
);

const DeviceProfile kDevicePhone393 = DeviceProfile(
  id: 'phone_393',
  label: '393×873',
  size: kPhone393Size,
  dpr: 2.75,
  kind: DeviceClass.phone,
  source: _src393,
);

const DeviceProfile kDevicePhone411 = DeviceProfile(
  id: 'phone_411',
  label: '411×891',
  size: kPhone411Size,
  dpr: 2.625,
  kind: DeviceClass.phone,
  source: _src411,
);

const DeviceProfile kDevicePhone420 = DeviceProfile(
  id: 'phone_420',
  label: '420×900',
  size: kPhone420Size,
  dpr: 3.0,
  kind: DeviceClass.phone,
  source: _src420,
);

const DeviceProfile kDeviceSmallWindow = DeviceProfile(
  id: 'small_window',
  label: '小窗 200×400',
  size: kSmallWindowSize,
  dpr: 3.0,
  kind: DeviceClass.smallWindow,
  source: _srcSmall,
);

const DeviceProfile kDeviceWorkLandscape = DeviceProfile(
  id: 'work_landscape',
  label: '工作机横屏 780×360',
  size: kWorkLandscapeSize,
  dpr: 3.0,
  kind: DeviceClass.landscape,
  padding: DeviceInsets(top: 24, bottom: 48),
  source: _srcWorkLandscape,
);

const DeviceProfile kDeviceLandscape900 = DeviceProfile(
  id: 'landscape_900',
  label: '横屏 900×420',
  size: kLandscape900Size,
  dpr: 3.0,
  kind: DeviceClass.landscape,
  source: _srcLandscape900,
);

const DeviceProfile kDeviceFoldOpen = DeviceProfile(
  id: 'fold_open',
  label: '折叠展开 701×841',
  size: kFoldOpenSize,
  dpr: 2.625,
  kind: DeviceClass.foldOpen,
  source: _srcFoldOpen,
);

const DeviceProfile kDeviceFoldCover = DeviceProfile(
  id: 'fold_cover',
  label: '折叠外屏 424×820',
  size: kFoldCoverSize,
  dpr: 2.625,
  kind: DeviceClass.foldCover,
  source: _srcFoldCover,
);

const DeviceProfile kDeviceTablet = DeviceProfile(
  id: 'tablet',
  label: '平板竖持 800×1280',
  size: kTabletSize,
  dpr: 2.0,
  kind: DeviceClass.tablet,
  source: _srcTablet,
);

const DeviceProfile kDeviceWide = DeviceProfile(
  id: 'wide',
  label: '宽屏 1280×800',
  size: kWideSize,
  dpr: 2.0,
  kind: DeviceClass.wide,
  source: _srcWide,
);

const DeviceProfile kDeviceCar = DeviceProfile(
  id: 'car',
  label: '车机 1920×720',
  size: kCarSize,
  dpr: 2.0,
  kind: DeviceClass.car,
  source: _srcCar,
);

/// 全部档位（顺序即展示顺序）。
const List<DeviceProfile> kDeviceMatrix = <DeviceProfile>[
  kDevicePhone320,
  kDevicePhone360,
  kDevicePhone393,
  kDevicePhone411,
  kDevicePhone420,
  kDeviceSmallWindow,
  kDeviceWorkLandscape,
  kDeviceLandscape900,
  kDeviceFoldOpen,
  kDeviceFoldCover,
  kDeviceTablet,
  kDeviceWide,
  kDeviceCar,
];

final Map<String, DeviceProfile> kDeviceMatrixById = <String, DeviceProfile>{
  for (final DeviceProfile p in kDeviceMatrix) p.id: p,
};

/// 按 id 取档位；找不到直接抛（报出可用 id，避免静默退化）。
DeviceProfile deviceProfile(String id) {
  final DeviceProfile? p = kDeviceMatrixById[id];
  if (p == null) {
    throw ArgumentError.value(id, 'id',
        '设备矩阵里没有这个 id；可用：${kDeviceMatrixById.keys.join(', ')}');
  }
  return p;
}

/// 按逻辑尺寸取唯一档位（矩阵里每个尺寸只允许出现一次，见校验函数）。
DeviceProfile deviceForSize(Size size) {
  for (final DeviceProfile p in kDeviceMatrix) {
    if (p.size == size) return p;
  }
  throw ArgumentError.value(size, 'size', '设备矩阵里没有这个逻辑尺寸');
}

/// 矩阵必须覆盖的逻辑尺寸（短边 × 长边按 profile.size 精确匹配，横屏单独列出）。
/// 新增 / 删除档位时这里同步 —— 删了「主流 393 / 411」或任一既有档位会红。
const List<Size> kRequiredMatrixSizes = <Size>[
  kPhone320Size,
  kPhone360Size,
  kPhone393Size,
  kPhone411Size,
  kPhone420Size,
  kSmallWindowSize,
  kWorkLandscapeSize,
  kLandscape900Size,
  kFoldOpenSize,
  kFoldCoverSize,
  kTabletSize,
  kWideSize,
  kCarSize,
];

/// 纯校验函数（给守门测试用，也能拿合成矩阵正反自证）。
List<String> validateDeviceMatrix(List<DeviceProfile> matrix) {
  final List<String> errors = <String>[];
  if (matrix.isEmpty) {
    errors.add('矩阵为空');
    return errors;
  }
  final Set<String> ids = <String>{};
  final Set<String> shapes = <String>{};
  final RegExp idPattern = RegExp(r'^[a-z][a-z0-9_]*$');
  for (final DeviceProfile p in matrix) {
    final String tag = p.id.isEmpty ? '<空 id>' : p.id;
    if (!idPattern.hasMatch(p.id)) {
      errors.add('$tag：id 必须是 snake_case');
    }
    if (!ids.add(p.id)) {
      errors.add('$tag：重复 id');
    }
    if (p.label.trim().isEmpty) {
      errors.add('$tag：缺 label');
    }
    final bool sizeValid = p.size.width.isFinite &&
        p.size.height.isFinite &&
        p.size.width > 0 &&
        p.size.height > 0 &&
        p.size.width <= 4096 &&
        p.size.height <= 4096;
    if (!sizeValid) {
      errors.add('$tag：逻辑尺寸非法 ${p.size}');
    }
    if (!p.dpr.isFinite || p.dpr <= 0 || p.dpr > 8) {
      errors.add('$tag：DPR 非法 ${p.dpr}');
    } else if (sizeValid) {
      // 物理像素 ↔ 逻辑 dp 往返必须一致（浮点误差内）。
      final Size phys = p.physicalSize;
      final double backW = phys.width / p.dpr;
      final double backH = phys.height / p.dpr;
      if ((backW - p.size.width).abs() > 1e-6 ||
          (backH - p.size.height).abs() > 1e-6 ||
          !phys.width.isFinite ||
          !phys.height.isFinite) {
        errors.add('$tag：物理像素/DPR 往返不等于逻辑尺寸 '
            '(${phys.width}×${phys.height} / ${p.dpr})');
      }
    }
    void checkInsets(String name, DeviceInsets i) {
      if (!i.left.isFinite ||
          !i.top.isFinite ||
          !i.right.isFinite ||
          !i.bottom.isFinite ||
          i.left < 0 ||
          i.top < 0 ||
          i.right < 0 ||
          i.bottom < 0) {
        errors.add('$tag：$name 非法（须为非负有限数）');
        return;
      }
      if (i.left + i.right > p.size.width) {
        errors.add('$tag：$name 横向合计超过逻辑宽');
      }
      if (i.top + i.bottom > p.size.height) {
        errors.add('$tag：$name 纵向合计超过逻辑高');
      }
    }

    checkInsets('padding', p.padding);
    checkInsets('viewInsets', p.viewInsets);
    if (p.source.trim().length < 12 ||
        (!p.source.contains('dp') && !p.source.contains('px')) ||
        p.source.contains('TODO') ||
        p.source.contains('待补')) {
      errors.add('$tag：缺可追溯来源（须写分辨率/密度换算或既有档位出处）');
    }
    if (p.locale != 'zh' && p.locale != 'en') {
      errors.add('$tag：locale 只允许 zh / en，得到 ${p.locale}');
    }
    if (!(p.fontSize.scale > 0)) {
      errors.add('$tag：字号倍率非法');
    }
    final String shape =
        '${p.size.width}x${p.size.height}@${p.dpr}'
        '|p=${p.padding.left},${p.padding.top},${p.padding.right},${p.padding.bottom}'
        '|i=${p.viewInsets.left},${p.viewInsets.top},${p.viewInsets.right},${p.viewInsets.bottom}';
    if (!shapes.add(shape)) {
      errors.add('$tag：重复档位（尺寸/DPR/insets 与已有项相同）');
    }
  }
  return errors;
}
