// app/test/site_copy_test.dart
//
// 官网与仓库门面里的版本号，是发版时最容易漏的一类。
//
// 2026-11-30：这里原先只断言 `readme contains 'v$appVersion'`。README 的「📦 下载」
// 一行里其实有**两个**号（正式版 / 测试版），而 main 上 appVersion 恰好就是正式版号 ——
// 于是**测试版号写错也照样绿**：v0.14.1~v0.14.8 八版，GitHub 首页都还挂着
// 「测试版 v0.13.27」。现在改成解析这一行、逐个号判。

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/app_info.dart';

/// 「📦 下载」那一行的固定格式：
/// `最新 **正式版 v0.14.0**、**测试版 v0.14.8**，都见 [GitHub Releases](…)。`
final RegExp _downloadLine = RegExp(
  r'最新 \*\*正式版 v(\d+\.\d+\.\d+)\*\*、\*\*测试版 v(\d+\.\d+\.\d+)\*\*',
);

/// 当前是哪个分支：CI 上用 GITHUB_REF_NAME，本地读 .git/HEAD。
/// 都判断不了（游离 HEAD、worktree）就返回空串，调用方跳过分支相关的那几条。
String _branch() {
  final String ref = Platform.environment['GITHUB_REF_NAME'] ?? '';
  if (ref.isNotEmpty) return ref;
  final File head = File('../.git/HEAD');
  if (!head.existsSync()) return '';
  try {
    final String text = head.readAsStringSync().trim();
    const String prefix = 'ref: refs/heads/';
    return text.startsWith(prefix) ? text.substring(prefix.length) : '';
  } on FileSystemException {
    return '';
  }
}

void main() {
  test('官网更新日志包含当前版本', () {
    final File site = File('../site/index.html');
    expect(site.existsSync(), true, reason: '找不到 site/index.html');
    final String html = site.readAsStringSync();
    expect(
      html,
      contains('v$appVersion'),
      reason: '发版后忘了把 site/index.html 的「更新日志」补到当前版本',
    );
  });

  test('README 下载行的两个版本号都跟得上', () {
    final String readme = File('../README.md').readAsStringSync();
    final String spec = File('../PRODUCT_SPEC.md').readAsStringSync();
    expect(spec, contains('v$appVersion'),
        reason: 'PRODUCT_SPEC 的抬头忘了更新到当前版本');

    final RegExpMatch? m = _downloadLine.firstMatch(readme);
    expect(m, isNotNull,
        reason: 'README 的「📦 下载」一行认不出来（期望「最新 **正式版 vX.Y.Z**、**测试版 vA.B.C**」）');
    final String stable = m!.group(1)!;
    final String pre = m.group(2)!;

    expect(stable.endsWith('.0'), true,
        reason: '「正式版」必须是以 .0 结尾的版本，README 写的是 v$stable');
    expect(pre != stable, true,
        reason: '正式版与测试版成了同一个号 v$stable —— 两个号里有一个忘了改');
    expect(appVersion == stable || appVersion == pre, true,
        reason: 'appVersion 是 $appVersion，下载行却只有 v$stable / v$pre —— 这一行没跟着版本走');

    final String branch = _branch();
    if (branch == 'beta') {
      expect(pre, appVersion,
          reason: 'beta 上的测试版号没跟上当前版本（appVersion $appVersion）');
    } else if (branch == 'main') {
      expect(stable, appVersion,
          reason: 'main 上的正式版号没跟上当前版本（appVersion $appVersion）');
      // main 那份 latest.json 是权威值 —— release.ps1 第 8b 步把它和 README 的下载行
      // 放在**同一个提交**里落 main。只改了其中一个，这里就红。
      final Map<String, dynamic> manifest =
          jsonDecode(File('../latest.json').readAsStringSync()) as Map<String, dynamic>;
      final String manifestPre =
          (manifest['prerelease'] as Map<String, dynamic>)['version'] as String;
      expect(pre, manifestPre,
          reason: 'main 首页的测试版号必须等于 latest.json 的 prerelease —— 8b 步漏同步了');
    }
  });
}
