import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_sizes.dart';
import '../core/design_tokens.dart';
import '../core/glass/glass.dart';
import '../core/haptics.dart';
import '../core/l10n.dart';
import '../core/theme/app_colors.dart';
import '../features/profile/supporter_store.dart';

/// 叠加排班表开关的 SharedPreferences 键（只在支持者解锁后才有效）。
const String kOverlaySchedulesKey = 'overlaySchedules';

/// 支持者专属「工资计算」开关的 prefs 键（只在解锁后才有效）。
const String kSalaryEnabledKey = 'salaryEnabled';

/// 工资配置（JSON，见 `SalaryConfig.toJson`）。独立一个键：关掉功能 / 清空重置
/// 不清配置以外的其它东西，备份时随 prefs.json 一起走。
const String kSalaryConfigKey = 'salaryConfig';

/// 工资计算的逐日日期性质覆盖（JSON，见 `salaryDayOverridesToJson`）。
/// 与配置分开放：模板 / 备份 / 清空重置各自独立，不会互相带走。
const String kSalaryDayOverridesKey = 'salaryDayOverrides';

/// 发薪后对账的月度实际收入（JSON，见 `salaryMonthlyActualsToJson`）：
/// `{"YYYYMM": 实际应发（分）}`。与配置分开，清空重置 / 改配置不带走。
const String kSalaryMonthlyActualsKey = 'salaryMonthlyActuals';

/// 年度对账的个税 App 全年收入（JSON，见 `salaryAnnualActualsToJson`）：
/// `{"YYYY": 全年收入（分）}`。
const String kSalaryAnnualActualsKey = 'salaryAnnualActuals';

/// 桌面「工资 / 工时」卡是否显示本月预计工资（隐私开关，默认关）。
/// 与工资配置分开放：它只是桌面显示开关，清空 / 改配置不带走它。
const String kShowSalaryOnWidgetKey = 'showSalaryOnWidget';

/// 当前进程里「工资计算」是否真的生效（支持者解锁 && 开关打开）。
///
/// 与 [overlayFeatureActive] 同一条模式：非 Riverpod 路径读模块级标志，界面走
/// [AppSettings.salaryFeatureActive]。
bool salaryFeatureActive = false;

/// 当前进程里「叠加排班表」是否真的生效（支持者解锁 && 开关打开）。
///
/// 与 `liquidGlassEnabled` 同一条模式：非 Riverpod 的路径（闹钟重排、仓库装配、
/// 桌面快照）读这个模块级标志，界面走 [AppSettings.overlayFeatureActive]。
/// 启动时 `_load()` 读 prefs 刷新，拨开关 / 解锁 / 清空重置时同步落值。
bool overlayFeatureActive = false;

enum AppThemeMode { system, light, dark }

/// 字号档位 —— **只由 App 自己决定，系统那一维被挡在门外**（设计 §3）。
///
/// 为什么不让系统说了算：Android 14 起系统字号最高 **200%**，而且是**非线性**的
/// —— ≤12sp 吃满倍率、≥30sp 根本不放大，而本 App 的界面几乎全建在 12–15sp 上，
/// 正好是吃满的那一档。用户 2026-10-13 在真机上验过：主流第三方 App（微信、酷安）
/// 都不跟系统字号，各自给一个自己的「字体大小」。
///
/// 于是天花板回到我们手里：**每一档都是设计过、量过的**，不存在「系统调到 2.0
/// 之后卡片吃掉半个屏、网格只剩三行」那种形态。
///
/// **代价（有意付出）**：把系统调到 150%~200% 的人拿不到那个大小，最多到「特大」。
enum AppFontSize {
  small,
  standard,
  large,
  extraLarge;

  /// 相对标准档的倍率。
  ///
  /// ⚠️ **「特大」最终取哪一档由出图与断言共同决定**（设计 §5）：收不住就降到
  /// 1.25 或 1.2 —— 宁可档位小，也不许在任何一屏留一处省略号。
  double get scale => switch (this) {
        AppFontSize.small => 0.9,
        AppFontSize.standard => 1.0,
        AppFontSize.large => 1.1,
        AppFontSize.extraLarge => 1.2,
      };

  /// D13 生效倍率：`min(fontScaleMax, 系统字号倍率 × 本档)`。系统调小时尊重系统（不设下限）。
  double effectiveScale(double systemScale) {
    final double total = systemScale * scale;
    return total > AppSizes.fontScaleMax ? AppSizes.fontScaleMax : total;
  }
}

/// 外观设置（主题模式 + 主色调 + 语言），持久化到 SharedPreferences。
class AppSettings {
  const AppSettings({
    this.themeMode = AppThemeMode.system,
    this.accentIndex = 0,
    this.language = 'zh',
    this.liquidGlass = false,
    this.hapticsEnabled = true,
    this.christmasTheme = false,
    this.supporterUnlocked = false,
    this.overlaySchedules = false,
    this.salaryEnabled = false,
    this.salaryConfigJson = '',
    this.salaryDayOverridesJson = '',
    this.salaryMonthlyActualsJson = '',
    this.salaryAnnualActualsJson = '',
    this.showSalaryOnWidget = false,
    this.fontSize = AppFontSize.standard,
    this.customLeaveTypes = const <String>[],
  });

  final AppThemeMode themeMode;

  /// 指向 AppColors.accentPalette 的下标。
  final int accentIndex;

  /// 'zh' 或 'en'。
  final String language;

  /// 液态玻璃：true=边缘光 + 跟随滑块的透镜（默认关，且低内存机器一律不给）。
  ///
  /// **默认为关是有意的**：这个档会增加合成开销，不能让从没选过它的人静默吃上。
  /// 旧名「高级材质」（true=真实背景模糊）的键留在 prefs 里不管 ——
  /// 换新键天然就是「一次性重置」，不必另加标记（加标记才容易踩到「每次启动都重置」）。
  final bool liquidGlass;

  /// 触觉反馈：true=状态改变与不可逆动作时轻微震动（默认），false=完全不震。
  final bool hapticsEnabled;

  /// 支持者专属的圣诞外观开关。
  ///
  /// 支持者专属圣诞外观（v0.14.16 起生效）。`AppTokens.christmasLook` 与之
  /// 同步（开 → `christmasDefaultLook`，关 → `off`）；`app.dart` 订阅它，
  /// 拨动开关时整棵树重建，配色立刻反映到画面。
  final bool christmasTheme;

  /// 本地支持者解锁状态（打赏弹层自报，prefs 键 `supporterUnlocked`）。
  final bool supporterUnlocked;

  /// 支持者专属的「叠加排班表」功能开关（prefs 键 [kOverlaySchedulesKey]）。
  ///
  /// 默认关；第一次打赏解锁后也仍需要用户自己拨开（与圣诞外观同一条：
  /// 不替用户静默打开一个会改变排班 / 闹钟的开关）。
  final bool overlaySchedules;

  /// 真正生效的叠加排班 = 已解锁支持者 && 用户打开了开关。
  bool get overlayFeatureActive => supporterUnlocked && overlaySchedules;

  /// 支持者专属的「工资计算」功能开关（prefs 键 [kSalaryEnabledKey]）。
  /// 默认关；关掉只隐藏入口，**配置保留**。
  final bool salaryEnabled;

  /// 工资配置的 JSON 原文（prefs 键 [kSalaryConfigKey]）；空串 = 默认配置。
  /// 存原文而不是解析后的对象：`AppSettings` 保持纯数据、copyWith 不动它，
  /// 解析与容错交给 `SalaryConfig.fromJson`。
  final String salaryConfigJson;

  /// 逐日日期性质覆盖的 JSON 原文（prefs 键 [kSalaryDayOverridesKey]）。
  final String salaryDayOverridesJson;

  /// 月度实际收入的 JSON 原文（prefs 键 [kSalaryMonthlyActualsKey]）。
  final String salaryMonthlyActualsJson;

  /// 年度实际收入（个税 App 全年收入）的 JSON 原文
  /// （prefs 键 [kSalaryAnnualActualsKey]）。
  final String salaryAnnualActualsJson;

  /// 桌面「工资 / 工时」卡是否显示本月预计工资（prefs 键 [kShowSalaryOnWidgetKey]）。
  /// **默认关**：桌面上默认只有发薪日天数，金额要用户自己在工资设置页打开。
  final bool showSalaryOnWidget;

  /// 真正生效的工资计算 = 已解锁支持者 && 用户打开了开关。
  bool get salaryFeatureActive => supporterUnlocked && salaryEnabled;

  /// 字号档位（见 [AppFontSize]）。**系统字号不参与换算。**
  final AppFontSize fontSize;

  /// 用户自己起的请假类型名（按添加顺序）。内置五类不在这里，见
  /// `domain/day_extra.dart` 的 `kBuiltInLeaveKindKeys`。
  ///
  /// 存 SharedPreferences 而不是新开一张表：它只是「选择条上有哪些名字」，
  /// 每条请假记录里已经带着当时的名字（`custom:<名字>`），删掉这里的一条**不会**
  /// 动历史记录。备份里 prefs.json 本来就会带上它。
  final List<String> customLeaveTypes;

  Color get accentColor => AppColors.accentPalette[accentIndex];

  AppSettings copyWith({
    AppThemeMode? themeMode,
    int? accentIndex,
    String? language,
    bool? liquidGlass,
    bool? hapticsEnabled,
    bool? christmasTheme,
    bool? supporterUnlocked,
    bool? overlaySchedules,
    bool? salaryEnabled,
    String? salaryConfigJson,
    String? salaryDayOverridesJson,
    String? salaryMonthlyActualsJson,
    String? salaryAnnualActualsJson,
    bool? showSalaryOnWidget,
    AppFontSize? fontSize,
    List<String>? customLeaveTypes,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      accentIndex: accentIndex ?? this.accentIndex,
      language: language ?? this.language,
      liquidGlass: liquidGlass ?? this.liquidGlass,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      christmasTheme: christmasTheme ?? this.christmasTheme,
      supporterUnlocked: supporterUnlocked ?? this.supporterUnlocked,
      overlaySchedules: overlaySchedules ?? this.overlaySchedules,
      salaryEnabled: salaryEnabled ?? this.salaryEnabled,
      salaryConfigJson: salaryConfigJson ?? this.salaryConfigJson,
      salaryDayOverridesJson:
          salaryDayOverridesJson ?? this.salaryDayOverridesJson,
      salaryMonthlyActualsJson:
          salaryMonthlyActualsJson ?? this.salaryMonthlyActualsJson,
      salaryAnnualActualsJson:
          salaryAnnualActualsJson ?? this.salaryAnnualActualsJson,
      showSalaryOnWidget: showSalaryOnWidget ?? this.showSalaryOnWidget,
      fontSize: fontSize ?? this.fontSize,
      customLeaveTypes: customLeaveTypes ?? this.customLeaveTypes,
    );
  }
}

/// 解析 prefs 里的自定义请假类型。脏数据 / 空串一律丢掉（一条读不懂的记录
/// 不该让整个弹层打不开）。
List<String> parseCustomLeaveTypes(String? raw) {
  if (raw == null || raw.isEmpty) return const <String>[];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const <String>[];
    final seen = <String>{};
    final out = <String>[];
    for (final v in decoded) {
      if (v is! String) continue;
      final name = v.trim();
      if (name.isEmpty || !seen.add(name)) continue;
      out.add(name);
    }
    return List<String>.unmodifiable(out);
  } catch (_) {
    return const <String>[];
  }
}

final appSettingsProvider =
    StateNotifierProvider<AppSettingsNotifier, AppSettings>((ref) {
  return AppSettingsNotifier();
});

class AppSettingsNotifier extends StateNotifier<AppSettings> {
  AppSettingsNotifier() : super(const AppSettings()) {
    supporterUnlockedMemory.addListener(_onSupporterUnlockedChanged);
    _load();
  }

  void _onSupporterUnlockedChanged() {
    if (!mounted) return;
    final unlocked = supporterUnlockedMemory.value;
    if (state.supporterUnlocked == unlocked) return;
    state = state.copyWith(supporterUnlocked: unlocked);
    overlayFeatureActive = state.supporterUnlocked && state.overlaySchedules;
    salaryFeatureActive = state.supporterUnlocked && state.salaryEnabled;
  }

  @override
  void dispose() {
    supporterUnlockedMemory.removeListener(_onSupporterUnlockedChanged);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final modeName = sp.getString('themeMode');
      final accentIndex = sp.getInt('accentIndex');
      final language = sp.getString('language') ?? 'zh';
      final liquidGlass = sp.getBool('liquidGlass') ?? false;
      final hapticsEnabled = sp.getBool('hapticsEnabled') ?? true;
      final christmasTheme = sp.getBool('christmasTheme') ?? false;
      final supporterUnlocked =
          sp.getBool(kSupporterUnlockedKey) ?? false;
      final overlaySchedules = sp.getBool(kOverlaySchedulesKey) ?? false;
      final salaryEnabled = sp.getBool(kSalaryEnabledKey) ?? false;
      final salaryConfigJson = sp.getString(kSalaryConfigKey) ?? '';
      final salaryDayOverridesJson =
          sp.getString(kSalaryDayOverridesKey) ?? '';
      final salaryMonthlyActualsJson =
          sp.getString(kSalaryMonthlyActualsKey) ?? '';
      final salaryAnnualActualsJson =
          sp.getString(kSalaryAnnualActualsKey) ?? '';
      final showSalaryOnWidget =
          sp.getBool(kShowSalaryOnWidgetKey) ?? false;
      // 工装横向对比三档时用 `christmasLook` 这个整数下标；正式设置只写
      // `christmasTheme` 布尔值，所以真机上永远落到「正式档」。
      final lookIndex = sp.getInt('christmasLook');
      AppTokens.christmasLook = lookIndex != null &&
              lookIndex >= 0 &&
              lookIndex < ChristmasLook.values.length
          ? ChristmasLook.values[lookIndex]
          : (christmasTheme
              ? AppTokens.christmasDefaultLook
              : ChristmasLook.off);
      final fontSizeName = sp.getString('fontSize');
      final customLeaveTypes =
          parseCustomLeaveTypes(sp.getString('customLeaveTypes'));
      L10n.locale = language;
      liquidGlassEnabled.value = liquidGlass;
      hapticsDisabled = !hapticsEnabled;
      supporterUnlockedMemory.value = supporterUnlocked;
      overlayFeatureActive = supporterUnlocked && overlaySchedules;
      salaryFeatureActive = supporterUnlocked && salaryEnabled;
      recomputeGlassTiers();
      state = AppSettings(
        themeMode: AppThemeMode.values.firstWhere(
          (m) => m.name == modeName,
          orElse: () => AppThemeMode.system,
        ),
        accentIndex: accentIndex ?? 0,
        language: language,
        liquidGlass: liquidGlass,
        hapticsEnabled: hapticsEnabled,
        christmasTheme: christmasTheme,
        supporterUnlocked: supporterUnlocked,
        overlaySchedules: overlaySchedules,
        salaryEnabled: salaryEnabled,
        salaryConfigJson: salaryConfigJson,
        salaryDayOverridesJson: salaryDayOverridesJson,
        salaryMonthlyActualsJson: salaryMonthlyActualsJson,
        salaryAnnualActualsJson: salaryAnnualActualsJson,
        showSalaryOnWidget: showSalaryOnWidget,
        fontSize: AppFontSize.values.firstWhere(
          (f) => f.name == fontSizeName,
          orElse: () => AppFontSize.standard,
        ),
        customLeaveTypes: customLeaveTypes,
      );
    } catch (_) {
      // 忽略读取失败，使用默认值
    }
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    final sp = await SharedPreferences.getInstance();
    await sp.setString('themeMode', mode.name);
  }

  Future<void> setAccentIndex(int index) async {
    if (index < 0 || index >= AppColors.accentPalette.length) return;
    state = state.copyWith(accentIndex: index);
    final sp = await SharedPreferences.getInstance();
    await sp.setInt('accentIndex', index);
  }

  Future<void> setLanguage(String language) async {
    L10n.locale = language;
    state = state.copyWith(language: language);
    final sp = await SharedPreferences.getInstance();
    await sp.setString('language', language);
  }

  Future<void> setLiquidGlass(bool value) async {
    liquidGlassEnabled.value = value;
    recomputeGlassTiers();
    state = state.copyWith(liquidGlass: value);
    final sp = await SharedPreferences.getInstance();
    await sp.setBool('liquidGlass', value);
  }

  Future<void> setHapticsEnabled(bool value) async {
    // **先落标志，再震动。** 打开时：`GlassSwitch.onTap` 发的那一记 `select()`
    // 跑在这一行**之前**，此刻 `hapticsDisabled` 还是 true，于是它被自己要打开的
    // 那个标志吞掉了 —— 用户测试这个新开关的那一刻反而什么也摸不到。所以标志先
    // 翻成 false，再补发一记确认震。
    //
    // 关闭时**不补**：开关自己那记 `select()` 在标志翻成 true 之前就落了地，
    // 用户感到的正是「最后一下」—— 那是对的，不必也不该再响一次。
    hapticsDisabled = !value;
    if (value) Haptics.select();
    state = state.copyWith(hapticsEnabled: value);
    final sp = await SharedPreferences.getInstance();
    await sp.setBool('hapticsEnabled', value);
  }

  /// 支持者专属的圣诞外观开关。
  Future<void> setChristmasTheme(bool value) async {
    AppTokens.christmasLook =
        value ? AppTokens.christmasDefaultLook : ChristmasLook.off;
    state = state.copyWith(christmasTheme: value);
    final sp = await SharedPreferences.getInstance();
    await sp.setBool('christmasTheme', value);
  }

  /// 打赏解锁成功之后同步内存状态（prefs 已由 `unlockSupporter` 写好）。
  void markSupporterUnlocked() {
    state = state.copyWith(supporterUnlocked: true);
    overlayFeatureActive = state.supporterUnlocked && state.overlaySchedules;
    salaryFeatureActive = state.supporterUnlocked && state.salaryEnabled;
  }

  /// 支持者专属的「叠加排班表」开关。
  Future<void> setOverlaySchedules(bool value) async {
    state = state.copyWith(overlaySchedules: value);
    overlayFeatureActive = state.supporterUnlocked && state.overlaySchedules;
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(kOverlaySchedulesKey, value);
  }

  /// 支持者专属的「工资计算」开关（关掉只隐藏入口，配置保留）。
  Future<void> setSalaryEnabled(bool value) async {
    state = state.copyWith(salaryEnabled: value);
    salaryFeatureActive = state.supporterUnlocked && state.salaryEnabled;
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(kSalaryEnabledKey, value);
  }

  /// 写入工资配置（JSON 原文）。
  Future<void> setSalaryConfigJson(String json) async {
    state = state.copyWith(salaryConfigJson: json);
    final sp = await SharedPreferences.getInstance();
    await sp.setString(kSalaryConfigKey, json);
  }

  /// 写入逐日日期性质覆盖（JSON 原文）。
  Future<void> setSalaryDayOverridesJson(String json) async {
    state = state.copyWith(salaryDayOverridesJson: json);
    final sp = await SharedPreferences.getInstance();
    await sp.setString(kSalaryDayOverridesKey, json);
  }

  /// 写入月度实际收入（JSON 原文）。
  Future<void> setSalaryMonthlyActualsJson(String json) async {
    state = state.copyWith(salaryMonthlyActualsJson: json);
    final sp = await SharedPreferences.getInstance();
    await sp.setString(kSalaryMonthlyActualsKey, json);
  }

  /// 写入年度实际收入（JSON 原文）。
  Future<void> setSalaryAnnualActualsJson(String json) async {
    state = state.copyWith(salaryAnnualActualsJson: json);
    final sp = await SharedPreferences.getInstance();
    await sp.setString(kSalaryAnnualActualsKey, json);
  }

  /// 桌面「工资 / 工时」卡是否显示本月预计工资（默认关）。
  Future<void> setShowSalaryOnWidget(bool value) async {
    state = state.copyWith(showSalaryOnWidget: value);
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(kShowSalaryOnWidgetKey, value);
  }

  Future<void> setFontSize(AppFontSize size) async {
    state = state.copyWith(fontSize: size);
    final sp = await SharedPreferences.getInstance();
    await sp.setString('fontSize', size.name);
  }

  /// 覆盖「自定义请假类型」列表。调用方负责去重与长度限制；这里再洗一遍，
  /// 是因为脏数据不该跟着写回 prefs。
  Future<void> setCustomLeaveTypes(List<String> names) async {
    final seen = <String>{};
    final cleaned = <String>[];
    for (final raw in names) {
      final name = raw.trim();
      if (name.isEmpty || !seen.add(name)) continue;
      cleaned.add(name);
    }
    state = state.copyWith(
      customLeaveTypes: List<String>.unmodifiable(cleaned),
    );
    final sp = await SharedPreferences.getInstance();
    await sp.setString('customLeaveTypes', jsonEncode(cleaned));
  }

  /// 把外观这一组**在内存里**拨回默认（跟随系统 / 首个主色调 / 中文 / 液态玻璃关 /
  /// 触觉开 / 标准字号），并同步那几个模块级标志。
  ///
  /// 仅供「清空重置 = 回到第一次安装」用（`profile_screen.dart` 的 `_confirmReset`）。
  /// **它不写 SharedPreferences**：那条链路紧接着就 `prefs.clear()` 把这一组连同
  /// 铃声、首启标记、小组件快照一起抹掉 —— 在两边各写一份键名，迟早会漏掉一个。
  void resetToDefaults({bool supporterUnlocked = false}) {
    L10n.locale = 'zh';
    liquidGlassEnabled.value = false;
    hapticsDisabled = false;
    AppTokens.christmasLook = ChristmasLook.off;
    recomputeGlassTiers();
    overlayFeatureActive = false;
    salaryFeatureActive = false;
    supporterUnlockedMemory.value = supporterUnlocked;
    state = AppSettings(supporterUnlocked: supporterUnlocked);
  }
}
