import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/l10n.dart';
import 'core/layout.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/christmas_celebration.dart';
import 'features/home/home_shell.dart';
import 'state/app_settings.dart';

class ShiftAssistantApp extends ConsumerWidget {
  const ShiftAssistantApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // **只订阅真正参与渲染的三项**（主题档 / 主色 / 语言）。
    //
    // 全量 `watch` 的话，拨一下触觉或液态玻璃开关也会把**整个 App** 重建一遍 ——
    // 那两项不参与主题、不参与语言，什么都不影响渲染。
    // 用具名记录：`==` 是逐字段的，且 `settings.themeMode` 这类读法一字不用改。
    // `settings_select_test.dart` 钉着这条（反向验证过：换回全量 watch 立刻红）。
    final settings = ref.watch(appSettingsProvider.select((s) => (
          themeMode: s.themeMode,
          accentColor: s.accentColor,
          language: s.language,
          fontSize: s.fontSize,
          // 圣诞外观虽然只改底层令牌（AppTokens.christmasLook），但那一改要
          // 让 MaterialApp 的 scaffoldBackgroundColor 跟着换，所以必须进订阅。
          christmasTheme: s.christmasTheme,
        )));
    L10n.locale = settings.language;
    return MaterialApp(
      title: L10n.appName,
      debugShowCheckedModeBanner: false,
      // 系统栏内边距先过一道体检再用：小米小窗会把 viewPadding.top 报成整个
      // 窗口的高度，SafeArea 会因此把整页吃掉（见 sanitizeSystemInsets）。
      // 放在这里是为了覆盖全应用 —— 每一页的 SafeArea 都读到同一份修好的值。
      //
      // 状态栏图标那一层**必须挂在根部、而且每一帧都在**：`MaterialApp` 自己是
      // **命令式**发那一发的（只在它 rebuild 时发），而某一页挂上来的
      // `AnnotatedRegion`（AppBar、响铃页）会在它离开树之后**没有东西接手** ——
      // `RenderView._updateSystemChrome` 一份声明都找不到就直接早退，于是那一页的
      // 样式留在屏幕上（荣耀那条「进排班管理变白、退回来也不恢复」就是这么来的）。
      // 根部挂一层之后，任何一页的声明离开树，下一帧立刻被这一层顶回来。
      // `SystemChrome.setSystemUIOverlayStyle` 按值去重，同值不会重复跨端。
      // 字号公式（D13，批次 4b）：`min(fontScaleMax, 系统字号倍率 × App 档)`。
      // 系统字号先按 14sp 取样近似线性化（Android 14 起非线性）；总倍率夹到 1.5×，
      // 图标靠 `AppIcon.applyTextScaling` 吃同一份 textScaler 同比例放大。
      // 由 `app_font_size_test.dart` 钉着。
      builder: (context, child) {
        final double systemScale =
            MediaQuery.textScalerOf(context).scale(14) / 14;
        final double effective = settings.fontSize.effectiveScale(systemScale);
        return MediaQuery(
          data: sanitizeSystemInsets(MediaQuery.of(context))
              .copyWith(textScaler: TextScaler.linear(effective)),
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: statusBarStyleFor(Theme.of(context).brightness),
            // 圣诞过场层常驻根部、盖在 Navigator 之上：idle 时零节点；打开圣诞
            // 外观那一刻播一遍烟花 + 「圣诞快乐」（`IgnorePointer` 不挡点击、
            // 不新增路由）。`AnnotatedRegion` 仍在最外，任何页离开后样式照旧顶回来。
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                child!,
                const ChristmasCelebrationLayer(),
              ],
            ),
          ),
        );
      },
      locale: Locale(settings.language),
      supportedLocales: const [Locale('zh'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: buildLightTheme(seed: settings.accentColor),
      darkTheme: buildDarkTheme(seed: settings.accentColor),
      themeMode: switch (settings.themeMode) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark => ThemeMode.dark,
      },
      home: const HomeShell(),
    );
  }
}
