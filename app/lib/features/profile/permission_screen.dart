// app/lib/features/profile/permission_screen.dart
//
// 「我的 → 权限」的两副面孔：
//   · `PermissionSummaryCard` —— 留在「我的」页上的一行摘要（全部已开启 / N 项
//     待开启），下面只摊开**当前关着**的那几行；
//   · `PermissionScreen` —— 点摘要进去的整页，按「基础提醒 / 弹出响铃界面 /
//     后台与开机」分组列出全部权限（含已开启的，用来确认状态）。
//
// 为什么这么拆：权限是一次性配好的低频内容，却曾经在「我的」页上常驻 8 行
// （小米机型），把整页撑到近四屏。状态读不到的三项厂商权限（小米后台弹出 /
// 锁屏、三星休眠、一加 OPPO 自启动）只在整页里出现 —— 摘要行用
// 「N 项建议检查」把用户指进去，不静默藏起来。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_icons.dart';
import '../../core/app_sizes.dart';
import '../../core/design_tokens.dart';
import '../../core/glass/glass.dart';
import '../../core/l10n.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/centered_content.dart';
import '../../core/widgets/glass_loading.dart';
import '../../core/widgets/glass_pill.dart';
import '../../core/widgets/glass_pressable.dart';
import 'permission_status.dart';

/// 「我的」页上的权限摘要。
class PermissionSummaryCard extends ConsumerStatefulWidget {
  const PermissionSummaryCard({super.key});

  @override
  ConsumerState<PermissionSummaryCard> createState() =>
      _PermissionSummaryCardState();
}

class _PermissionSummaryCardState extends ConsumerState<PermissionSummaryCard>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 从系统设置页返回时重查 —— 与旧 `_PermissionCheck` 同一个时机。
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(permissionStatesProvider);
    }
  }

  void _openScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const PermissionScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final states = ref.watch(permissionStatesProvider).valueOrNull;
    final pending = states == null
        ? const <PermissionEntry>[]
        : buildPermissionEntries(states)
            .where((e) => e.enabled == false)
            .toList();
    final allGranted =
        states != null && states.pendingCount == 0 && states.advisoryCount == 0;
    final accent = Theme.of(context).colorScheme.primary;

    return GlassTile(
      translucentFill: false,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          GlassPressable(
            child: ListTile(
              leading: AppIcon(
                AppIcons.permissionSummary,
                size: AppTokens.iconLg,
                color: allGranted ? AppTokens.success : accent,
              ),
              title: Text(L10n.permSummaryTitle),
              subtitle: Text(states == null
                  ? L10n.permChecking
                  : L10n.permSummaryLine(
                      states.pendingCount, states.advisoryCount)),
              trailing: const Icon(AppIcons.chevronNext),
              onTap: _openScreen,
            ),
          ),
          for (final entry in pending) ...[
            const Divider(height: 1),
            permissionTile(
              context,
              entry,
              onOpen: () => permissionOpen(ref, entry),
            ),
          ],
        ],
      ),
    );
  }
}

/// 整页权限明细。
class PermissionScreen extends ConsumerStatefulWidget {
  const PermissionScreen({super.key});

  @override
  ConsumerState<PermissionScreen> createState() => _PermissionScreenState();
}

class _PermissionScreenState extends ConsumerState<PermissionScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(permissionStatesProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(permissionStatesProvider);
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(L10n.sectionPermission),
        ),
      ),
      body: CenteredContent(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTokens.spaceLg,
              AppTokens.spaceSm, AppTokens.spaceLg, AppTokens.space2xl),
          children: [
            if (async.valueOrNull == null)
              GlassTile(
                translucentFill: false,
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: GlassLoading(size: 24),
                    ),
                    const SizedBox(width: 12),
                    // 200dp 小窗 + 特大字号下「正在检测权限…」比这行宽 7.8px
                    // （text_fit_guard 量到）；让它换行，别溢出。
                    Expanded(child: Text(L10n.permChecking)),
                  ],
                ),
              )
            else
              _permissionList(context, async.valueOrNull!),
          ],
        ),
      ),
    );
  }

  Widget _permissionList(BuildContext context, PermissionStates states) {
    final entries = buildPermissionEntries(states);
    final children = <Widget>[];
    PermissionGroup? previous;
    for (final entry in entries) {
      if (entry.group != previous) {
        if (previous != null) children.add(const SizedBox(height: 4));
        children.add(_groupHeader(context, permissionGroupTitle(entry.group)));
        previous = entry.group;
      } else {
        children.add(const Divider(height: 1));
      }
      children.add(permissionTile(
        context,
        entry,
        onOpen: () => permissionOpen(ref, entry),
      ));
    }
    return GlassTile(
      translucentFill: false,
      padding: const EdgeInsets.fromLTRB(
          4, AppTokens.gapIconText, 4, AppTokens.gapIconText),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _groupHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        title,
        style: AppTokens.labelSecondary
            .copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}

/// 一行权限：标题 + 状态说明 +（未开启时）「去开启 / 去查看」胶囊。
///
/// 已开启的行没有胶囊、也不可点 —— 它只用来确认状态（与旧实现一致）。
///
/// **不用 `ListTile`**：它的高度是按行数定死的，200dp 小窗 + 特大字号下，
/// 长副标题（「不开，App 退到后台后弹不出响铃界面」）会先从 `RenderFlex`
/// 右侧溢出 7.8px、再被行高裁掉（`text_fit_guard` 抓到的就是前者）。自绘
/// 行让副标题自己换行、行高跟着长（与 `about_screen.dart` 的 `_aboutRow`
/// 同一条理由）。
Widget permissionTile(
  BuildContext context,
  PermissionEntry entry, {
  required Future<void> Function() onOpen,
}) {
  final theme = Theme.of(context);
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: Row(
      children: [
        Icon(entry.icon),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(entry.title, style: theme.textTheme.bodyLarge),
              const SizedBox(height: AppTokens.gapHair),
              Text(
                entry.subtitle,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: AppTokens.inkMuted(context)),
              ),
            ],
          ),
        ),
        if (entry.enabled != true) ...[
          const SizedBox(width: 8),
          // 外面套 `IntrinsicWidth` 是必须的：`GlassPill` 里那个 `Container` 带了
          // `alignment`、拿到有限宽度就会铺满整行（同 v0.11.4「已完成 N 条」那个坑）。
          // `height: 36` 是「紧凑入口」那一档 —— 这几项权限只有这一处入口，
          // 命中区缩到 32 不值当。
          IntrinsicWidth(
            child: GlassPill(
              onTap: onOpen,
              height: AppSizes.sizePillCompact,
              child: Text(
                entry.actionLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTokens.labelSecondary.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// 执行权限动作并重查状态。**两处都走它**：动作完不重查的话，用户从系统页
/// 回来看到的还是旧状态，会以为没生效。
Future<void> permissionOpen(
  WidgetRef ref,
  PermissionEntry entry,
) async {
  // 容器在 await 之前取好：动作打开系统设置期间这页可能已被销毁。
  final container = ProviderScope.containerOf(ref.context, listen: false);
  await entry.onOpen();
  container.invalidate(permissionStatesProvider);
}
