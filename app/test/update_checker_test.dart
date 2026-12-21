import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/update_checker.dart';

/// 发布清单（仓库根目录 latest.json）的典型内容。
const _manifestJson = '''
{
  "stable": {
    "version": "0.9.0",
    "url": "https://github.com/x/y/releases/download/v0.9.0/a.apk",
    "prerelease": false,
    "asset": "a.apk"
  },
  "prerelease": {
    "version": "0.9.3",
    "url": "https://github.com/x/y/releases/download/v0.9.3/b.apk",
    "prerelease": true,
    "asset": "b.apk"
  },
  "updatedAt": "2026-09-21T06:18:12Z"
}
''';

/// GitHub `/releases` 列表的典型内容（含一个正式版、一个预发布版）。
const _releasesJson = '''
[
  {
    "tag_name": "v0.9.3",
    "prerelease": true,
    "draft": false,
    "html_url": "https://github.com/x/y/releases/tag/v0.9.3",
    "assets": [{
      "name": "b.apk",
      "browser_download_url": "https://github.com/x/y/releases/download/v0.9.3/b.apk"
    }]
  },
  {
    "tag_name": "v0.9.0",
    "prerelease": false,
    "draft": false,
    "html_url": "https://github.com/x/y/releases/tag/v0.9.0",
    "assets": [{
      "name": "a.apk",
      "browser_download_url": "https://github.com/x/y/releases/download/v0.9.0/a.apk"
    }]
  }
]
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 被换掉的真取数函数，tearDown 里装回去。
  late Future<({int status, String body})?> Function(Uri, Duration) realFetch;
  // 每次取数命中哪个通道，用来断言「清单优先」。
  late List<String> hits;

  setUp(() {
    realFetch = UpdateChecker.fetch;
    hits = [];
  });

  tearDown(() => UpdateChecker.fetch = realFetch);

  /// 装一个假的取数接缝。传 null 表示该通道不通（网络异常）。
  void serve({
    String? site,
    String? manifest,
    String? releases,
    int siteStatus = 200,
    int manifestStatus = 200,
  }) {
    UpdateChecker.fetch = (uri, timeout) async {
      final tag = switch (uri.host) {
        'daoban-shift.pages.dev' => 'site',
        'raw.githubusercontent.com' => 'manifest',
        _ => 'api',
      };
      hits.add(tag);
      switch (tag) {
        case 'site':
          if (site == null) return null;
          return (status: siteStatus, body: site);
        case 'manifest':
          if (manifest == null) return null;
          return (status: manifestStatus, body: manifest);
        default:
          if (releases == null) return null;
          return (status: 200, body: releases);
      }
    };
  }

  group('parseManifest', () {
    test('读出两个通道的版本、直链与资产名', () {
      final r = UpdateChecker.parseManifest(_manifestJson);
      expect(r.error, isFalse);
      expect(r.latestStable?.version, '0.9.0');
      expect(r.latestStable?.url, contains('v0.9.0/a.apk'));
      expect(r.latestStable?.assetName, 'a.apk');
      expect(r.latestStable?.isPrerelease, isFalse);
      expect(r.latestPrerelease?.version, '0.9.3');
      expect(r.latestPrerelease?.isPrerelease, isTrue);
    });

    test('节点缺失只当「该通道暂无」，不算错误', () {
      final r = UpdateChecker.parseManifest('{"stable": null}');
      expect(r.error, isFalse);
      expect(r.latestStable, isNull);
      expect(r.latestPrerelease, isNull);
    });

    test('版本号为空同样当暂无', () {
      final r = UpdateChecker.parseManifest('{"stable": {"version": ""}}');
      expect(r.latestStable, isNull);
    });

    test('内容不是 JSON 就抛，由调用方兜住', () {
      expect(() => UpdateChecker.parseManifest('<html>404</html>'),
          throwsA(isA<FormatException>()));
    });
  });

  group('parseReleases', () {
    test('各取最高的正式版与测试版', () {
      final r = UpdateChecker.parseReleases(_releasesJson);
      expect(r.latestStable?.version, '0.9.0');
      expect(r.latestPrerelease?.version, '0.9.3');
    });

    test('版本高低按数值比，不是按字符串比', () {
      final r = UpdateChecker.parseReleases('''
        [{"tag_name":"v0.10.0","prerelease":false,"assets":[]},
         {"tag_name":"v0.9.9","prerelease":false,"assets":[]}]
      ''');
      expect(r.latestStable?.version, '0.10.0');
    });

    test('草稿不参与，哪怕版本号更高', () {
      final r = UpdateChecker.parseReleases('''
        [{"tag_name":"v9.9.9","prerelease":false,"draft":true,"assets":[]},
         {"tag_name":"v0.9.0","prerelease":false,"assets":[]}]
      ''');
      expect(r.latestStable?.version, '0.9.0');
    });

    test('APK 资产优先于 Release 页面链接', () {
      final r = UpdateChecker.parseReleases(_releasesJson);
      expect(r.latestStable?.url, contains('/download/'));
      expect(r.latestStable?.assetName, 'a.apk');
    });

    test('没有 APK 资产时回退到 Release 页面链接', () {
      final r = UpdateChecker.parseReleases('''
        [{"tag_name":"v0.9.0","prerelease":false,
          "html_url":"https://github.com/x/y/releases/tag/v0.9.0","assets":[]}]
      ''');
      expect(r.latestStable?.url, 'https://github.com/x/y/releases/tag/v0.9.0');
      expect(r.latestStable?.assetName, isNull);
    });

    test('空列表两个通道都是空', () {
      final r = UpdateChecker.parseReleases('[]');
      expect(r.latestStable, isNull);
      expect(r.latestPrerelease, isNull);
    });
  });

  group('checkUpdates 通道顺序', () {
    test('官网清单通就用它，不再打 GitHub', () async {
      serve(site: _manifestJson, manifest: _manifestJson, releases: _releasesJson);
      final r = await UpdateChecker.checkUpdates();
      expect(r.error, isFalse);
      expect(r.latestStable?.version, '0.9.0');
      expect(hits, ['site']);
    });

    test('官网不通回退到仓库清单', () async {
      serve(manifest: _manifestJson, releases: _releasesJson);
      final r = await UpdateChecker.checkUpdates();
      expect(r.error, isFalse);
      expect(r.latestStable?.version, '0.9.0');
      expect(hits, ['site', 'manifest']);
    });

    test('官网返回非 200 也算不通', () async {
      serve(
        site: _manifestJson,
        manifest: _manifestJson,
        siteStatus: 404,
      );
      await UpdateChecker.checkUpdates();
      expect(hits, ['site', 'manifest']);
    });

    test('官网清单内容坏掉也回退', () async {
      serve(site: '<html>', manifest: _manifestJson);
      final r = await UpdateChecker.checkUpdates();
      expect(r.error, isFalse);
      expect(hits, ['site', 'manifest']);
    });

    test('仓库清单不通才回退到 API', () async {
      serve(manifest: null, releases: _releasesJson);
      final r = await UpdateChecker.checkUpdates();
      expect(r.error, isFalse);
      expect(r.latestStable?.version, '0.9.0');
      expect(hits, ['site', 'manifest', 'api']);
    });

    test('仓库清单返回非 200 也算不通', () async {
      serve(
        manifest: _manifestJson,
        releases: _releasesJson,
        manifestStatus: 403,
      );
      await UpdateChecker.checkUpdates();
      expect(hits, ['site', 'manifest', 'api']);
    });

    test('仓库清单内容坏掉也回退到 API', () async {
      serve(manifest: '<html>', releases: _releasesJson);
      final r = await UpdateChecker.checkUpdates();
      expect(r.error, isFalse);
      expect(hits, ['site', 'manifest', 'api']);
    });

    test('三条都不通就是错误', () async {
      serve(manifest: null, releases: null);
      final r = await UpdateChecker.checkUpdates();
      expect(r.error, isTrue);
      expect(hits, ['site', 'manifest', 'api']);
    });

    test('取数抛异常也走回退，不把异常漏出去', () async {
      UpdateChecker.fetch = (uri, timeout) async => throw Exception('boom');
      final r = await UpdateChecker.checkUpdates();
      expect(r.error, isTrue);
    });

    testWidgets('取数卡住不返回：外层超时收口，继续回退到三条都试完', (tester) async {
      // 2026-11-15 真机教训：`httpGetText` 里的 connectionTimeout 只管 TCP
      // 建连，管不住 DNS 解析卡死。所以外层必须再套一层 `.timeout(_timeout)`。
      UpdateChecker.fetch = (uri, timeout) {
        hits.add(switch (uri.host) {
          'daoban-shift.pages.dev' => 'site',
          'raw.githubusercontent.com' => 'manifest',
          _ => 'api',
        });
        // 永不完成：模拟 DNS / 响应头卡死。
        return Completer<({int status, String body})?>().future;
      };
      UpdateCheckResult? result;
      UpdateChecker.checkUpdates().then((r) => result = r);

      // 三条通道各 8 秒超时，25 秒假时钟足够走完全部回退。
      await tester.pump(const Duration(seconds: 25));
      await tester.pump();

      expect(hits, ['site', 'manifest', 'api']);
      expect(result, isNotNull,
          reason: 'fetch 不返回时必须被外层 timeout 收口，不能一直等下去');
      expect(result!.error, isTrue);
    });
  });

  group('downloadApk 超时与清理', () {
    const MethodChannel pathProvider =
        MethodChannel('plugins.flutter.io/path_provider');
    late Directory tempDir;
    late HttpServer server;
    late HttpOverrides? savedOverrides;

    setUp(() async {
      // flutter_test 把全局 HttpClient 换成了永远回 400 的 mock；这里要连
      // 本机回环上的真服务，先把它摘掉（tearDown 装回去）。
      savedOverrides = HttpOverrides.current;
      HttpOverrides.global = null;
      tempDir = await Directory.systemTemp.createTemp('update_dl_test');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathProvider, (call) async {
        if (call.method == 'getTemporaryDirectory') return tempDir.path;
        return null;
      });
      // 测试里把三段超时都缩到 120ms，避免真的等半分钟。
      UpdateChecker.downloadIdleTimeout = const Duration(milliseconds: 120);
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    });

    tearDown(() async {
      UpdateChecker.downloadIdleTimeout = const Duration(seconds: 30);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathProvider, null);
      HttpOverrides.global = savedOverrides;
      await server.close(force: true);
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    UpdateInfo infoFor(String name) => UpdateInfo(
          version: '0.99.0',
          url: 'http://127.0.0.1:${server.port}/$name',
          isPrerelease: false,
          assetName: '$name.apk',
        );

    test('下载成功：文件完整落盘、进度到 100，且成功后不删文件', () async {
      final body = List<int>.generate(4000, (i) => i % 251);
      server.listen((req) async {
        req.response.contentLength = body.length;
        req.response.add(body.sublist(0, 2000));
        await req.response.flush();
        req.response.add(body.sublist(2000));
        await req.response.close();
      });

      final progress = <int>[];
      final file =
          await UpdateChecker.downloadApk(infoFor('ok'), onProgress: progress.add);

      expect(file, isNotNull);
      expect(file!.path, endsWith('ok.apk'));
      expect(await file.readAsBytes(), body);
      expect(progress.last, 100);
    });

    test('响应头一直不回：超时返回失败，不留文件', () async {
      server.listen((req) async {
        // 收到请求但不写响应头也不关闭 —— 模拟连上了却迟迟不回。
      });

      final sw = Stopwatch()..start();
      final file = await UpdateChecker.downloadApk(infoFor('hang'));

      expect(file, isNull);
      expect(sw.elapsed, lessThan(const Duration(seconds: 5)),
          reason: '响应头超时必须生效，不能挂到系统默认的几十秒');
      expect(File('${tempDir.path}/hang.apk').existsSync(), isFalse);
    });

    test('下载到一半卡住：流空闲超时返回失败，并删掉半截临时文件', () async {
      server.listen((req) async {
        try {
          req.response.contentLength = 1000;
          req.response.add(List<int>.filled(300, 65));
          await req.response.flush();
          // 之后不再发送 —— 模拟弱网卡在下载中途。
        } catch (_) {
          // 客户端超时后会强制断开，服务端写响应可能抛错，忽略即可。
        }
      });

      final file = await UpdateChecker.downloadApk(infoFor('stall'));

      expect(file, isNull);
      expect(File('${tempDir.path}/stall.apk').existsSync(), isFalse,
          reason: '失败必须删掉半截临时文件，不能留在缓存目录里');
    });
  });
}
