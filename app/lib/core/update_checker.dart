import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'net.dart';

/// 更新信息：版本号 + 下载直链 + 是否测试版（预发布）+ APK 资源文件名。
class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.url,
    required this.isPrerelease,
    this.assetName,
  });

  final String version;
  final String url;
  final bool isPrerelease;

  /// GitHub Release 资产的 APK 文件名（仅用于本地保存命名）。
  final String? assetName;
}

/// 更新检查结果：最新正式版 + 最新测试版。
class UpdateCheckResult {
  const UpdateCheckResult({
    this.latestStable,
    this.latestPrerelease,
    this.error = false,
  });

  final UpdateInfo? latestStable;
  final UpdateInfo? latestPrerelease;
  final bool error;
}

/// 检查最新正式版（0.X.0）与最新测试版（预发布）。
///
/// 三条通道，按国内可访问性从好到差排：
/// 1. **官网清单**（Cloudflare Pages 上的 `latest.json`，由 `scripts/release.ps1`
///    第 9 步调用 `scripts/build_site.py` 生成并部署）。APK 也在同一个域上，
///    国内不必碰 `github.com`；
/// 2. **仓库清单**（`raw.githubusercontent.com` 静态直读，不占限额，由
///    `scripts/release.ps1` 同步到 main）；
/// 3. **GitHub API**（`/releases`）。
///
/// 官网排第一是因为它才是国内用户的快通道 —— 以前 github 那条先试，
/// 国内往往要等满 8 秒超时才能回退。海外的代价只是一次几百毫秒的小请求。
///
/// 为什么 API 垫底：未认证的 `/releases` 限 60 次/小时/IP，共享出口很容易
/// 耗尽（实测常年 403），拿它当主通道等于大部分时间都在走回退。三条通道还在
/// **三个不同的域名**上 —— 只被墙了一个的网络也是有的，都留着才兜得住。
class UpdateChecker {
  UpdateChecker._();

  static const _owner = 'Alec-WangLi';
  static const _repo = 'DaoBanAssistantPro';
  static const _timeout = Duration(seconds: 8);

  /// 官网根地址。**域名只有这一处出处**：`release.ps1` 用正则从本文件读它，
  /// `build_site.py --base` 再把清单里的相对地址拼成绝对地址。改这里就是改整站。
  static const siteBase = 'https://daoban-shift.pages.dev';

  /// 仓库与「关于」页用的三个外链。与 [_owner] / [_repo] 同源，不在界面里重抄。
  static const repoUrl = 'https://github.com/$_owner/$_repo';
  static const issuesUrl = '$repoUrl/issues';
  static const licenseUrl = '$repoUrl/blob/main/LICENSE';


  static final _siteManifestUri = Uri.parse('$siteBase/latest.json');
  static final _manifestUri = repoRaw('latest.json');
  static final _releasesUri = Uri.parse(
      'https://api.github.com/repos/$_owner/$_repo/releases?per_page=100');

  /// 仓库 raw 地址（main 分支）。**owner / repo 只在这一处写死** ——
  /// `latest.json` 与 `holidays.json` 都从这里拼。
  static Uri repoRaw(String path) =>
      Uri.parse('https://raw.githubusercontent.com/$_owner/$_repo/main/$path');

  /// 取数的接缝：测试换成假的就能完全脱离网络。返回 null 表示网络异常。
  @visibleForTesting
  static Future<({int status, String body})?> Function(
      Uri uri, Duration timeout) fetch = _httpGetText;

  /// 检查最新版本：官网清单 → 仓库清单 → GitHub API，谁先通就用谁。
  static Future<UpdateCheckResult> checkUpdates() async {
    final viaSite = await _checkManifestAt(_siteManifestUri);
    if (!viaSite.error) return viaSite;
    final viaManifest = await _checkManifestAt(_manifestUri);
    if (!viaManifest.error) return viaManifest;
    return _checkViaApi();
  }

  /// 读一份发布清单。官网与仓库用的是同一种格式，只有地址不同。
  static Future<UpdateCheckResult> _checkManifestAt(Uri uri) async {
    final body = await _fetchBody(uri);
    if (body == null) return const UpdateCheckResult(error: true);
    try {
      return parseManifest(body);
    } catch (_) {
      return const UpdateCheckResult(error: true);
    }
  }

  /// 兜底通道：拉取所有 Release。
  static Future<UpdateCheckResult> _checkViaApi() async {
    final body = await _fetchBody(_releasesUri);
    if (body == null) return const UpdateCheckResult(error: true);
    try {
      return parseReleases(body);
    } catch (_) {
      return const UpdateCheckResult(error: true);
    }
  }

  /// 取 [uri] 的正文；网络异常、非 200 或取回途中出错都返回 null。
  ///
  /// **外层 `.timeout(_timeout)` 必须有**（与 `holiday_sync.dart` 的 `_get` 同源）：
  /// `httpGetText` 里的 `connectionTimeout` 只管 TCP 建连，管不住 DNS 解析卡死
  /// （2026-11-15 真机实测国内 raw 解析卡一分钟以上）。不套的话一次检查能转圈很久。
  static Future<String?> _fetchBody(Uri uri) async {
    ({int status, String body})? res;
    try {
      res = await fetch(uri, _timeout).timeout(_timeout);
    } catch (_) {
      return null;
    }
    if (res == null || res.status != HttpStatus.ok) return null;
    return res.body;
  }

  /// 真实取数：GET [uri]，返回状态码与正文。
  ///
  /// 实现搬到 `core/net.dart`：节假日数据那条通道也要用，失败口径必须一致。
  static Future<({int status, String body})?> _httpGetText(
          Uri uri, Duration timeout) =>
      httpGetText(uri, timeout);

  /// 解析发布清单：`stable` / `prerelease` 两个节点各取版本号、直链与资产名。
  ///
  /// 通道身份由**它在哪个键下面**决定，不看节点里的 `prerelease` 字段。
  /// 节点缺失或版本号为空一律当「该通道暂无」，不算错误 —— 清单是发布脚本
  /// 写的，取不到内容才是错误。
  @visibleForTesting
  static UpdateCheckResult parseManifest(String body) {
    final m = jsonDecode(body) as Map<String, dynamic>;
    return UpdateCheckResult(
      latestStable: _manifestChannel(m['stable'], prerelease: false),
      latestPrerelease: _manifestChannel(m['prerelease'], prerelease: true),
    );
  }

  static UpdateInfo? _manifestChannel(Object? node,
      {required bool prerelease}) {
    if (node is! Map<String, dynamic>) return null;
    final v = (node['version'] as String?) ?? '';
    if (v.isEmpty) return null;
    return UpdateInfo(
      version: v,
      url: (node['url'] as String?) ?? '',
      isPrerelease: prerelease,
      assetName: _manifestAsset(node),
    );
  }

  /// 解析 `/releases` 列表：跳过草稿，按语义版本号自己算出两个「最新」，
  /// 不依赖 latest 标志（避免缓存/滞后）。
  @visibleForTesting
  static UpdateCheckResult parseReleases(String body) {
    final list = jsonDecode(body) as List<dynamic>;
    UpdateInfo? stable;
    UpdateInfo? prerelease;
    for (final item in list) {
      final m = item as Map<String, dynamic>;
      if (m['draft'] == true) continue;
      final tag = (m['tag_name'] as String?) ?? '';
      final version = tag.startsWith('v') ? tag.substring(1) : tag;
      if (version.isEmpty) continue;
      final isPre = m['prerelease'] == true;
      final (url, assetName) = _apkAsset(m);
      final info = UpdateInfo(
        version: version,
        url: url,
        isPrerelease: isPre,
        assetName: assetName,
      );
      if (isPre) {
        if (prerelease == null ||
            compareVersion(version, prerelease.version) > 0) {
          prerelease = info;
        }
      } else {
        if (stable == null || compareVersion(version, stable.version) > 0) {
          stable = info;
        }
      }
    }
    return UpdateCheckResult(
      latestStable: stable,
      latestPrerelease: prerelease,
    );
  }

  /// 从清单节点取 APK 资产名（非空字符串才返回）。
  static String? _manifestAsset(Map<String, dynamic> node) {
    final a = node['asset'];
    return a is String && a.isNotEmpty ? a : null;
  }

  /// APK 下载的**空闲超时**：等响应头、以及两块数据之间的最长静默。
  ///
  /// 不用「整包总时长」：25MB 在慢网下几分钟是正常的，按总时长卡会把正常下载
  /// 掐死；但连上了却一直不回、或下载中途不再来数据，都必须有限度 ——
  /// 原来只设了 `connectionTimeout`（只管建连），DNS 卡死或服务端挂住会无限等。
  /// 测试里缩到 120ms 来验超时路径。
  @visibleForTesting
  static Duration downloadIdleTimeout = const Duration(seconds: 30);

  /// 直接下载 APK 的 `browser_download_url`（公开仓库无需鉴权）到临时目录，
  /// 返回文件（失败返回 null）。
  ///
  /// [onProgress] 回传 0–100 的百分比；无法得知总量时回传 -1（表示不确定进度）。
  ///
  /// 失败（含超时）时会**删掉半截临时文件**，不在缓存目录里留坏包。
  static Future<File?> downloadApk(
    UpdateInfo info, {
    void Function(int percent)? onProgress,
  }) async {
    final url = info.url;
    if (url.isEmpty) return null;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    File? file;
    IOSink? sink;
    try {
      final req = await client
          .getUrl(Uri.parse(url))
          .timeout(downloadIdleTimeout);
      req.headers.set(HttpHeaders.userAgentHeader, 'DaoBanAssistantPro');
      final res = await req.close().timeout(downloadIdleTimeout);
      if (res.statusCode != HttpStatus.ok) {
        await res.drain<void>().timeout(downloadIdleTimeout);
        return null;
      }

      final total = res.contentLength;
      if (total <= 0) onProgress?.call(-1);

      final dir = await getTemporaryDirectory();
      // 资产名只取 basename，剔除路径分隔/父目录，防恶意资产名造成路径穿越。
      final raw = (info.assetName ?? 'update-${info.version}.apk')
          .split(RegExp(r'[/\\]'))
          .last;
      final name = (raw.isEmpty || raw == '.' || raw == '..')
          ? 'update-${info.version}.apk'
          : raw;
      file = File('${dir.path}/$name');
      sink = file.openWrite();
      var received = 0;
      var lastPct = -1;
      try {
        // `Stream.timeout` 是**空闲超时**：每来一块就重新计时，卡住才抛。
        await for (final chunk in res.timeout(downloadIdleTimeout)) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) {
            final pct = ((received * 100) ~/ total).clamp(0, 100).toInt();
            if (pct != lastPct) {
              lastPct = pct;
              onProgress?.call(pct);
            }
          }
        }
      } finally {
        await sink.close();
        sink = null;
      }
      return file;
    } catch (_) {
      // 任何失败（超时、断流、写盘）都不留半截文件。
      try {
        await sink?.close();
      } catch (_) {}
      try {
        if (file != null && await file.exists()) await file.delete();
      } catch (_) {}
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// 优先返回 APK 的下载直链与资产文件名，否则回退到 Release 页面。
  static (String url, String? assetName) _apkAsset(Map<String, dynamic> m) {
    var url = (m['html_url'] as String?) ?? '';
    String? assetName;
    final assets = m['assets'] as List<dynamic>? ?? const [];
    for (final a in assets) {
      final am = a as Map<String, dynamic>;
      final name = (am['name'] as String?) ?? '';
      if (name.toLowerCase().endsWith('.apk')) {
        url = (am['browser_download_url'] as String?) ?? url;
        assetName = name;
        break;
      }
    }
    return (url, assetName);
  }

  /// 语义版本比较（X.Y.Z）：a>b 正数、相等 0、a<b 负数。
  static int compareVersion(String a, String b) {
    final pa = _parse(a);
    final pb = _parse(b);
    for (var i = 0; i < 3; i++) {
      final d = pa[i] - pb[i];
      if (d != 0) return d;
    }
    return 0;
  }

  static List<int> _parse(String v) {
    final parts = v.split('.');
    final out = <int>[0, 0, 0];
    for (var i = 0; i < 3 && i < parts.length; i++) {
      out[i] = int.tryParse(parts[i]) ?? 0;
    }
    return out;
  }
}
