import 'dart:async';

import 'package:flutter/material.dart';

import '../design_tokens.dart';
import '../app_motion.dart';
import '../haptics.dart';
import '../motion.dart';
import '../glass/glass.dart';
import 'hit_target.dart';

/// 弹窗/底部弹层的统一玻璃操作按钮样式。
enum GlassActionVariant { primary, secondary, danger }

/// 紧凑玻璃操作按钮：用于弹窗的「取消 / 确定 / 关闭 / 删除」等动作。
/// 自带玻璃渐变 + 顶部高光 + 水波纹 + Q 弹按压，取代散落的裸 `TextButton`/`FilledButton`。
///
/// `onPressed` 返回 `Future` 时（保存类动作），**这一次动作跑完之前按钮不再响应
/// 点击** —— 见 [_GlassActionButtonState._fire]。
class GlassActionButton extends StatefulWidget {
  const GlassActionButton({
    super.key,
    required this.onPressed,
    required this.label,
    this.variant = GlassActionVariant.secondary,
    this.icon,
  });

  final FutureOr<void> Function()? onPressed;
  final String label;
  final GlassActionVariant variant;
  final Widget? icon;

  @override
  State<GlassActionButton> createState() => _GlassActionButtonState();
}

class _GlassActionButtonState extends State<GlassActionButton> {
  bool _pressed = false;

  /// 这一次动作还在跑（回调返回了 `Future`）。
  ///
  /// 保存链路是异步的（写库 + 重排提醒要过原生通道），这段窗口里按钮照旧能点，
  /// 第二次点击就会**再跑一遍整条链路**：落库两条，`pop()` 两次 —— 第二次
  /// pop 掉的是 App 唯一剩下的那层路由，Navigator 一条路由不剩 = **整屏纯黑**。
  /// v0.9.0 用户反馈的「添加待办时快速点击添加，APP 直接全部黑屏，但是没有
  /// 卡死」就是它（2026-09-21 真机复现：屏幕全黑、进程健在、无崩溃无 ANR）。
  bool _busy = false;

  Future<void> _fire() async {
    if (_busy) return;
    // 危险变体 = 破坏性确认（全 app 四处，全是删除/清空类）。
    // `commit` 表达的是「这一步不可逆」，与普通点击区分开。
    if (widget.variant == GlassActionVariant.danger) {
      Haptics.commit();
    }
    final result = widget.onPressed!();
    // 同步闭包（取消 / 关闭类）当场就做完了，没有可被抢跑的窗口，不必上锁。
    if (result is! Future) return;
    setState(() => _busy = true);
    try {
      await result;
    } finally {
      // 保存类动作通常顺手把弹窗关掉了，那时 `mounted` 已经是假 —— 不必也不能
      // 再 setState。（保住的是「回调抛异常」那条路：解锁，让用户能重试。）
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final onSurface = Theme.of(context).colorScheme.onSurface;

    final BoxDecoration decoration;
    final Color contentColor;
    switch (widget.variant) {
      case GlassActionVariant.primary:
        decoration = BoxDecoration(
          borderRadius: BorderRadius.circular(AppTokens.radiusM),
          gradient: AppTokens.accentGradient(primary),
          border: Border.all(color: primary.withValues(alpha: 0.55)),
          boxShadow: [
            BoxShadow(
              color: primary.withValues(alpha: 0.25),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        );
        contentColor = Colors.white;
        break;
      case GlassActionVariant.danger:
        // 渐变由 dangerSolid(danger) 派生（D19）：每个停靠点叠最坏底色白字 ≥4.5:1。
        final dangerSolid = AppTokens.dangerSolid(AppTokens.danger);
        decoration = BoxDecoration(
          borderRadius: BorderRadius.circular(AppTokens.radiusM),
          gradient: AppTokens.dangerGradient(isDark: isDark),
          border: Border.all(color: dangerSolid.withValues(alpha: 0.55)),
          boxShadow: [
            BoxShadow(
              color: dangerSolid.withValues(alpha: 0.30),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        );
        contentColor = AppTokens.onDanger(dangerSolid);
        break;
      case GlassActionVariant.secondary:
        decoration = BoxDecoration(
          borderRadius: BorderRadius.circular(AppTokens.radiusM),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: AppTokens.glassTint(isDark, true),
          ),
          border: Border.all(color: AppTokens.glassBorder(isDark)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.10),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        );
        contentColor = onSurface;
        break;
    }

    // `FittedBox(scaleDown)`：地方够时**逐像素不变**，挤不下时按宽缩小而不是溢出。
    // 触发它的是 200dp 小窗里卡片内宽只有 116 那一档（图标 + 「添加闹钟」比那宽
    // 1px，工装当场报出来）。降级顺序照 v0.11.12 那条：**按宽缩小优先于省略** ——
    // 按钮标签被吃掉一个字比整体缩一点难读得多。
    final content = FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.icon != null) ...[
            IconTheme(
              data: IconThemeData(
                  color: contentColor, size: AppTokens.iconMd, applyTextScaling: true),
              child: widget.icon!,
            ),
            const SizedBox(width: AppTokens.gapIconText),
          ],
          Text(
            widget.label,
            style: AppTokens.labelStrong.copyWith(color: contentColor),
          ),
        ],
      ),
    );

    // D15（批次 4b）：内容高随机标/字号缩放（small 0.9× 时 44、standard 46）< 48，
    // 用 HitTarget 不占布局地把命中区与语义矩形补到 tapTargetMin（否则
    // androidTapTargetGuideline 量语义矩形 44 报红）。必须在 QScale/Material 之外。
    return HitTarget(
      child: QScale(
        pressed: _pressed,
        scale: AppMotion.pressScale,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppTokens.radiusM),
          child: GlassBlur(
            sigma: 12,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                // `onPressed` 的类型是可空的，所以整段门住 ——
                // 直接 `widget.onPressed()` 在 null 时会崩。这是**纯防御**，不是
                // 在挡一条活路径：全仓现存调用点都传非空闭包。（`schedule_editor_
                // screen.dart` 里那句 `onPressed: _saving ? null : _save` 是
                // `FilledButton.icon`，不是本组件 —— 曾有人把它记成这里。）
                onTap: widget.onPressed == null ? null : _fire,
                borderRadius: BorderRadius.circular(AppTokens.radiusM),
                child: Listener(
                  onPointerDown: (_) => setState(() => _pressed = true),
                  onPointerUp: (_) => setState(() => _pressed = false),
                  onPointerCancel: (_) => setState(() => _pressed = false),
                  child: Ink(
                    decoration: decoration,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppTokens.spaceLg,
                          vertical: AppTokens.spaceMd),
                      child: content,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
