// app/lib/features/profile/about_section.dart
//
// 「我的 → 关于」与「我的 → 支持」两张卡。
//
// 从 `profile_screen.dart` 抽出来，有两个原因：
//   1. 新加的「关于倒班助手Pro」入口要有位置，而 `profile_screen.dart` 已在
//      E14 的超 800 行台账里，不能再往上堆；
//   2. 检查更新与查看日志本来就只属于「关于」这一块，搬出去之后 profile 只留
//      外观 / 排班与桌面 / 闹钟 / 数据 / 权限摘要 / 关于与支持。
//      2026-12-03 起 `bare: true` 可让两节装进同一张玻璃卡（「我的」页就是这么用的）。
import 'package:flutter/material.dart';

import '../../core/app_info.dart';
import '../../core/glass/glass.dart';
import '../../core/l10n.dart';
import '../../core/update_checker.dart';
import '../../core/widgets/glass_pressable.dart';
import '../../core/widgets/glass_snackbar.dart';
import 'about_screen.dart';
import 'app_dialogs.dart';
import 'donate_sheet.dart';
import 'help_center_screen.dart';
import 'supporter_screen.dart';
import 'supporter_store.dart';

/// 「关于」卡：关于页入口 + 检查更新 + 使用帮助。
///
/// 「更新日志」与「查看日志」在 2026-12-03 搬进了《关于倒班助手Pro》整页 ——
/// 「我的」页那 5 行里有 2 行是一年看不了几次的内容，而整页本来就是这类东西
/// 的归宿。搬走之后这一卡只剩 3 行，并与「支持」共用一张玻璃卡。
class AboutSection extends StatefulWidget {
  const AboutSection({super.key, this.bare = false});

  /// true = 不套自己的 `GlassTile`，由调用方把几节装进同一张卡（「我的」页）。
  final bool bare;

  @override
  State<AboutSection> createState() => _AboutSectionState();
}

class _AboutSectionState extends State<AboutSection> {
  /// 检查更新请求在路上 —— 防连点：慢网下一次检查能转好几秒，连点会叠出
  /// 两三个请求、弹两层结果弹窗。与 `_HolidayDataRowState._busy` 同一写法。
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      children: [
        GlassPressable(
          child: ListTile(
            leading: const Icon(Icons.info_outlined),
            title: Text(L10n.aboutApp),
            subtitle: Text(L10n.aboutAppSubtitle(appVersion)),
            trailing: const Icon(Icons.chevron_right_outlined,
                key: Key('profile-chevron-about')),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AboutScreen()),
            ),
          ),
        ),
        const Divider(height: 1),
        GlassPressable(
          child: ListTile(
            leading: const Icon(Icons.system_update_outlined),
            title: Text(L10n.checkUpdate),
            subtitle: Text(L10n.checkUpdateSubtitle),
            trailing: const Icon(Icons.chevron_right_outlined,
                key: Key('profile-chevron-update')),
            onTap: _checkUpdate,
          ),
        ),
        const Divider(height: 1),
        GlassPressable(
          child: ListTile(
            leading: const Icon(Icons.help_outlined),
            title: Text(L10n.usageGuide),
            subtitle: Text(L10n.usageGuideSubtitle),
            trailing: const Icon(Icons.chevron_right_outlined,
                key: Key('profile-chevron-help')),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const HelpCenterScreen()),
            ),
          ),
        ),
      ],
    );
    if (widget.bare) return content;
    return GlassTile(
      translucentFill: false,
      padding: EdgeInsets.zero,
      child: content,
    );
  }

  Future<void> _checkUpdate() async {
    if (_busy) return;
    _busy = true;
    try {
      final r = await UpdateChecker.checkUpdates();
      if (!mounted) return;
      if (r.error) {
        showUpdateFailedDialog(context);
        return;
      }
      showUpdateDialog(context, r);
    } finally {
      _busy = false;
    }
  }
}

/// 「支持」卡：打赏入口 + 支持者专属入口。
///
/// 支持者专属当前是「打赏后自报解锁」：个人收款码没有支付回调，App 不可能
/// 知道钱到没到账，所以只认用户在打赏弹层里点的「我已完成支付」。这是有意
/// 的取舍 —— 打赏是自愿的，未支付也不影响任何功能，这一行只决定显示锁还是信。
class SupportSection extends StatefulWidget {
  const SupportSection({super.key, this.bare = false});

  /// true = 不套自己的 `GlassTile`，与 [AboutSection] 共用一张卡。
  final bool bare;

  @override
  State<SupportSection> createState() => _SupportSectionState();
}

class _SupportSectionState extends State<SupportSection> {
  bool _unlocked = false;

  /// 打赏弹层开着 / 刚解锁正在推信 —— 防止连点叠两层。
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final unlocked = await readSupporterUnlocked();
    if (!mounted) return;
    setState(() => _unlocked = unlocked);
  }

  Future<void> _openDonate() async {
    if (_opening) return;
    _opening = true;
    try {
      final unlocked = await showDonateSheet(context);
      if (!mounted) return;
      await _load();
      if (unlocked != true || !mounted) return;
      showGlassSnack(context, L10n.donateUnlocked,
          icon: Icons.favorite_outline);
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const SupporterScreen()),
      );
    } finally {
      _opening = false;
    }
  }

  void _openSupporter() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SupporterScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = Column(
      children: [
        GlassPressable(
          child: ListTile(
            leading: const Icon(Icons.local_cafe_outlined),
            title: Text(L10n.supportDeveloper),
            subtitle: Text(L10n.supportDeveloperSubtitle),
            trailing: const Icon(Icons.chevron_right_outlined,
                key: Key('profile-chevron-donate')),
            onTap: _openDonate,
          ),
        ),
        const Divider(height: 1),
        GlassPressable(
          child: ListTile(
            leading: Icon(_unlocked
                ? Icons.workspace_premium_outlined
                : Icons.lock_outline),
            title: Text(L10n.supporterOnly),
            subtitle: Text(_unlocked
                ? L10n.supportUnlockedHint
                : L10n.supportUnlockHint),
            trailing: const Icon(Icons.chevron_right_outlined,
                key: Key('profile-chevron-supporter')),
            onTap: _unlocked ? _openSupporter : _openDonate,
          ),
        ),
      ],
    );
    if (widget.bare) return content;
    return GlassTile(
      translucentFill: false,
      padding: EdgeInsets.zero,
      child: content,
    );
  }
}
