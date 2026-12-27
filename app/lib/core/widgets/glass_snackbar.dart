import 'package:flutter/material.dart';

import '../app_motion.dart';
import '../design_tokens.dart';
import '../glass/glass.dart';
import 'app_icon.dart';

/// 液态玻璃提示条：统一所有 SnackBar 的风格。
///
/// 透明底 + `BackdropFilter` 背景模糊 + 渐变 + 顶部镜面高光 + 主色圆形图标。
/// 通过共享函数一次覆盖所有提示（切换排班 / 保存 / 重置 / 复制日志 / 更新失败等）。
///
/// [actionLabel] 与 [onAction] 是给「这条提示要能当场反悔」那一类用的（待办勾错了
/// 要能撤销）—— 两个都给了才画那颗动作，**既有调用点一个字都不用改**。
void showGlassSnack(
  BuildContext context,
  String message, {
  IconData? icon,
  Color? iconColor,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primary = Theme.of(context).colorScheme.primary;
  // 提前取一次 messenger：动作回调跑的时候那个页面可能已经不在了，到那时再
  // `ScaffoldMessenger.of(context)` 会炸；messenger 本身活得比页面久。
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        elevation: 0,
        // design-tokens-ignore: 显式 0 边距：这一侧不留白，0 不在节奏档内
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        // 带动作的那一条要留给手指够得着的工夫（2 秒是「看一眼就够」的档，不够点）；
        // 没动作的照旧 2 秒。
        duration: actionLabel == null
            ? AppMotion.durSnackShort
            : AppMotion.durSnackLong,
        content: _GlassSnackContent(
          isDark: isDark,
          icon: icon,
          iconColor: iconColor ?? primary,
          message: message,
          actionLabel: actionLabel,
          // **点完动作先把这条收掉**：不收的话它会在剩下的几秒里继续挂着
          // 「已划掉 · 撤销」，而用户刚刚做的正是**撤销** —— 一条说着反话的提示条。
          // （Material 的 `SnackBarAction` 自带这个行为；这颗是自绘的，得自己来。）
          onAction: onAction == null
              ? null
              : () {
                  messenger.hideCurrentSnackBar();
                  onAction();
                },
        ),
      ),
    );
}

class _GlassSnackContent extends StatelessWidget {
  const _GlassSnackContent({
    required this.isDark,
    required this.icon,
    required this.iconColor,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final bool isDark;
  final IconData? icon;
  final Color iconColor;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final primary = Theme.of(context).colorScheme.primary;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppTokens.radiusL),
      child: GlassBlur(
        sigma: 18,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radiusL),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: AppTokens.glassTint(isDark, true),
            ),
            border: Border.all(color: AppTokens.glassBorder(isDark)),
            boxShadow: [AppTokens.glassShadow(isDark)],
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radiusL),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.center,
              colors: AppTokens.glassHighlight(isDark),
              stops: const [0.0, 0.28],
            ),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: iconColor.withValues(alpha: 0.14),
                    border: Border.all(color: iconColor.withValues(alpha: 0.35)),
                  ),
                  child: AppIcon(icon!,
                      size: AppTokens.iconMd, color: iconColor),
                ),
                const SizedBox(width: AppTokens.gapIconTextLg),
              ],
              Expanded(
                child: Text(
                  message,
                  style: AppTokens.rowPrimary.copyWith(color: onSurface),
                ),
              ),
              // 动作走**主色文字**：底是玻璃面，`onSolid` 那套（黑白二选一）在这儿
              // 用不上；与「排班管理」页那些行内动作是同一个配方。字号取 13/w600 的
              // `labelSecondary` —— 它得压得住这条提示，但又不该跟正文一样重。
              if (actionLabel != null) ...[
                const SizedBox(width: AppTokens.gapIconTextLg),
                InkWell(
                  onTap: onAction,
                  borderRadius: BorderRadius.circular(AppTokens.radiusS),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.spaceSm,
                        vertical: AppTokens.spaceXs),
                    child: Text(
                      actionLabel!,
                      style:
                          AppTokens.labelSecondary.copyWith(color: primary),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
