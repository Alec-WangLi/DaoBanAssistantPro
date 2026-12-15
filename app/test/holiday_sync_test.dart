// app/test/holiday_sync_test.dart
//
// 自动更新的**行为**（不是「有这段代码」）：
//   · 自家两条（官网 → 仓库 raw）优先；覆盖到目标年（今年 + 明年）时不碰上游；
//   · 自家缺目标年时，按 holiday-cn（多镜像）→ chinese-days 的顺序补；
//   · 缺的明年只在 10 月 1 日之后的「通知窗口」里才探测上游；上游一次没拿到，
//     7 天内不重复探测（窗口外不探测，也不消耗冷却）；
//   · 上游的空壳（days: []）/ 坏数据 / 非 200 一律不认，不能当数据也不能覆盖旧表；
//   · 缓存存合并结果的规范化 schema 1 JSON —— 上游补来的年份离线也还在；
//   · 同一份内容不重复装；同一天只查一次；坏缓存不拖垮启动。
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/clock.dart';
import 'package:shiftassistantpro/core/holiday_sync.dart';
import 'package:shiftassistantpro/core/net.dart';
import 'package:shiftassistantpro/domain/holiday_table.dart';
import 'package:shiftassistantpro/domain/lunar_info.dart';

import 'support/fixed_clock.dart';

const String _govPaper =
    'https://www.gov.cn/zhengce/zhengceku/202611/content_7085102.htm';

/// schema 1 的一条年份记录：默认是元旦 1/1–1/3。
Map<String, Object?> _year(int year) => {
      'year': year,
      'spans': [
        {'name': '元旦节', 'start': '$year-01-01', 'end': '$year-01-03'},
      ],
      'makeup': <String>[],
    };

String _schema(Iterable<Map<String, Object?>> years) =>
    jsonEncode({'schema': 1, 'years': years.toList()});

/// 自家 `holidays.json` 的默认样子：覆盖 2026/2027/2028。2028 是内置表没有的，
/// 用来观察「新表真的装上了」。
String _own({Set<int> years = const {2026, 2027, 2028}}) =>
    _schema(years.map(_year));

/// holiday-cn 的按年文件（格式同上游：逐日 + isOffDay）。
String _cn(int year,
        {List<Map<String, Object?>>? days, List<String>? papers}) =>
    jsonEncode({
      'year': year,
      'papers': papers ?? <String>[_govPaper],
      'days': days ??
          [
            for (var d = 1; d <= 3; d++)
              {'name': '元旦', 'date': '$year-01-0$d', 'isOffDay': true},
          ],
    });

/// chinese-days 的按年文件。
String _cd(int year, {Map<String, String>? holidays}) => jsonEncode({
      'holidays': holidays ?? {'$year-01-01': "New Year's Day,元旦,1"},
      'workdays': <String, String>{},
      'inLieuDays': <String, String>{},
    });

bool _isHolidayCn(Uri u) => u.toString().contains('NateScarlet/holiday-cn');
bool _isChineseDays(Uri u) => u.toString().contains('chinese-days');
int? _yearOf(Uri u) {
  final m = RegExp(r'/(\d{4})\.json$').firstMatch(u.path);
  return m == null ? null : int.parse(m.group(1)!);
}

void main() {
  useFixedNow(); // kAnchor = 2026-10-15 → 目标年 {2026, 2027}

  late List<Uri> fetched;
  late int fetchCount;

  /// 默认路由：官网不通、仓库 raw 返回自家数据；其余（上游）一律 null。
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    fetched = <Uri>[];
    fetchCount = 0;
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      if (uri == HolidaySync.repoUri) {
        return (status: 200, body: _own());
      }
      return null;
    };
  });

  tearDown(() {
    HolidaySync.fetch = httpGetText;
    installHolidayTable(builtinHolidayTable);
  });

  test('官网不通 → 走仓库通道；自家覆盖目标年时不碰上游；装上 2028 并写缓存', () async {
    final sp = await SharedPreferences.getInstance();
    final before = holidayDataRevision.value;

    final r = await HolidaySync.refresh(sp);

    expect(r, HolidayRefreshResult.updated);
    expect(fetchCount, 2, reason: '官网失败后只有仓库这一条要试');
    expect(fetched.first, HolidaySync.siteUri);
    expect(fetched.last, HolidaySync.repoUri);
    expect(fetched.where(_isHolidayCn), isEmpty,
        reason: '自家数据已覆盖目标年（2026/2027），不该再去请求上游');
    expect(holidayNameOf(DateTime(2028, 1, 1)), '元旦节');
    expect(sp.getString('holidayTable.v1'), isNotNull,
        reason: '不写缓存的话，下次冷启动又要等一次网络');
    expect(sp.getString('holidayTable.v1'), contains('"schema":1'));
    expect(holidayDataRevision.value, before + 1,
        reason: '界面靠它重建 —— 不 bump 就等于没更新');
  });

  test('官网回 200 但内容不是 JSON（Pages 的 index.html）→ 继续试仓库通道', () async {
    // 2026-11-15 真机实测：站点还没部署 `holidays.json` 时，Cloudflare Pages 对
    // 这个路径回的是 `200 + index.html`。只看状态码会把后面那条兜底通道挡死。
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      if (uri == HolidaySync.siteUri) {
        return (status: 200, body: '<!doctype html><html><body>404</body></html>');
      }
      if (uri == HolidaySync.repoUri) return (status: 200, body: _own());
      return null;
    };
    final sp = await SharedPreferences.getInstance();

    final r = await HolidaySync.refresh(sp);

    expect(r, HolidayRefreshResult.updated);
    expect(fetchCount, 2, reason: '第一条通道内容不可用时要接着试下一条');
    expect(holidayNameOf(DateTime(2028, 1, 1)), '元旦节');
  });

  test('同一份内容再刷一次：不重复装、不重复 bump', () async {
    final sp = await SharedPreferences.getInstance();
    await HolidaySync.refresh(sp);
    final rev = holidayDataRevision.value;
    fetchCount = 0;

    final r = await HolidaySync.refresh(sp);

    expect(r, HolidayRefreshResult.unchanged);
    expect(fetchCount, greaterThan(0));
    expect(holidayDataRevision.value, rev,
        reason: '内容没变还 bump，等于每次冷启动重建一次整页');
  });

  test('线上数据坏掉 → 保留旧表（不装、不写缓存）', () async {
    final sp = await SharedPreferences.getInstance();
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      return (status: 200, body: '{oops');
    };

    final r = await HolidaySync.refresh(sp);

    expect(r, HolidayRefreshResult.failed);
    expect(fetchCount, greaterThan(2),
        reason: '自家工厂两条坏数据之后，还得把上游通道试过');
    expect(sp.getString('holidayTable.v1'), isNull);
    expect(holidayNameOf(DateTime(2028, 1, 1)), isNull,
        reason: '坏数据不许进 —— 这张表直接决定日历哪天标红');
  });

  test('自家和上游两条通道都不通 → failed，内置表照常工作', () async {
    final sp = await SharedPreferences.getInstance();
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      return null;
    };

    final r = await HolidaySync.refresh(sp);

    expect(r, HolidayRefreshResult.failed);
    expect(holidayNameOf(DateTime(2026, 10, 1)), '国庆节');
  });

  test('refreshIfStale：同一天只查一次', () async {
    final sp = await SharedPreferences.getInstance();
    await HolidaySync.refreshIfStale(sp);
    fetchCount = 0;

    final r = await HolidaySync.refreshIfStale(sp);

    expect(r, HolidayRefreshResult.unchanged);
    expect(fetchCount, 0, reason: '一天一次的意义就在这儿：不要每次冷启动都请求');
  });

  test('启动时读缓存：不联网也能拿到上次的数据', () async {
    final sp = await SharedPreferences.getInstance();
    await HolidaySync.refresh(sp);
    // 模拟下次冷启动：先把生效表退回来，再走 installCached。
    installHolidayTable(builtinHolidayTable);
    expect(holidayNameOf(DateTime(2028, 1, 1)), isNull);
    final before = fetchCount;

    HolidaySync.installCached(sp);

    expect(holidayNameOf(DateTime(2028, 1, 1)), '元旦节');
    expect(fetchCount, before, reason: 'installCached 不许联网');
  });

  test('缓存坏掉不会拖垮启动（当没有，继续用内置表）', () async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('holidayTable.v1', 'not json');

    HolidaySync.installCached(sp);

    expect(holidayNameOf(DateTime(2026, 10, 1)), '国庆节');
  });

  test('自家缺目标年 → 用 holiday-cn 补上 2028，且只请求缺的那一年', () async {
    appNow = () => DateTime(2027, 10, 15); // 目标年 {2027, 2028}
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      if (uri == HolidaySync.repoUri) {
        return (status: 200, body: _own(years: {2027}));
      }
      if (_isHolidayCn(uri) && _yearOf(uri) == 2028) {
        return (status: 200, body: _cn(2028));
      }
      return null;
    };
    final sp = await SharedPreferences.getInstance();

    final r = await HolidaySync.refresh(sp);

    expect(r, HolidayRefreshResult.updated);
    expect(holidayNameOf(DateTime(2028, 1, 1)), '元旦节');
    expect(installedHolidayTable.latestYear, 2028);
    final cnRequests = fetched.where(_isHolidayCn).toList();
    expect(cnRequests, hasLength(1),
        reason: '自家已覆盖 2027，只缺 2028；第一条镜像通了就该停');
    expect(cnRequests.single.host, 'cdn.jsdelivr.net');
    expect(cnRequests.single.path,
        contains('/gh/NateScarlet/holiday-cn@master/2028.json'));
    expect(fetched.where(_isChineseDays), isEmpty,
        reason: 'holiday-cn 已经补齐，不该再惊动第二上游');
    final cached = jsonDecode(sp.getString('holidayTable.v1')!) as Map;
    final years = (cached['years'] as List)
        .map((y) => (y as Map)['year'])
        .toSet();
    expect(years, {2027, 2028}, reason: '缓存的是合并结果（自家 2027 + 上游 2028）');
  });

  test('holiday-cn 第一条镜像坏了 → 换 fastly；不会绕到 chinese-days', () async {
    appNow = () => DateTime(2027, 10, 15);
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      if (uri == HolidaySync.repoUri) {
        return (status: 200, body: _own(years: {2027}));
      }
      if (_isHolidayCn(uri) && _yearOf(uri) == 2028) {
        if (uri.host == 'cdn.jsdelivr.net') {
          return (status: 200, body: '<html>mirror error</html>');
        }
        if (uri.host == 'fastly.jsdelivr.net') {
          return (status: 200, body: _cn(2028));
        }
      }
      return null;
    };
    final sp = await SharedPreferences.getInstance();

    final r = await HolidaySync.refresh(sp);

    expect(r, HolidayRefreshResult.updated);
    expect(holidayNameOf(DateTime(2028, 1, 1)), '元旦节');
    final cnHosts =
        fetched.where(_isHolidayCn).map((u) => u.host).toList();
    expect(cnHosts, ['cdn.jsdelivr.net', 'fastly.jsdelivr.net']);
    expect(fetched.where(_isChineseDays), isEmpty);
  });

  test('holiday-cn 全挂且第一条回空壳 → 走 chinese-days 补上', () async {
    appNow = () => DateTime(2027, 10, 15);
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      if (uri == HolidaySync.repoUri) {
        return (status: 200, body: _own(years: {2027}));
      }
      if (_isHolidayCn(uri) && _yearOf(uri) == 2028) {
        if (uri.host == 'cdn.jsdelivr.net') {
          // 上游会给明年提前建空壳文件 —— 200 不等于有数据。
          return (status: 200, body: _cn(2028, days: <Map<String, Object?>>[]));
        }
        return null;
      }
      if (uri.toString().contains('chinese-days') &&
          uri.host == 'cdn.jsdelivr.net' &&
          _yearOf(uri) == 2028) {
        return (status: 200, body: _cd(2028));
      }
      return null;
    };
    final sp = await SharedPreferences.getInstance();

    final r = await HolidaySync.refresh(sp);

    expect(r, HolidayRefreshResult.updated);
    expect(holidayNameOf(DateTime(2028, 1, 1)), '元旦节');
    expect(fetched.where(_isHolidayCn).length, 4,
        reason: '四个 holiday-cn 镜像都试过（第一个是空壳）');
    final cdRequests = fetched.where(_isChineseDays).toList();
    expect(cdRequests, hasLength(1));
    expect(cdRequests.single.path, contains('/npm/chinese-days/dist/years/2028.json'));
  });

  test('chinese-days 的 jsDelivr/unpkg 都不通 → 先查 npmmirror 版本号再取', () async {
    appNow = () => DateTime(2027, 10, 15);
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      if (uri == HolidaySync.repoUri) {
        return (status: 200, body: _own(years: {2027}));
      }
      if (uri.host == 'registry.npmmirror.com') {
        if (uri.path == '/chinese-days/latest') {
          return (status: 200, body: '{"version":"2.0.0"}');
        }
        if (uri.path == '/chinese-days/2.0.0/files/dist/years/2028.json') {
          return (status: 200, body: _cd(2028));
        }
      }
      return null;
    };
    final sp = await SharedPreferences.getInstance();

    final r = await HolidaySync.refresh(sp);

    expect(r, HolidayRefreshResult.updated);
    expect(holidayNameOf(DateTime(2028, 1, 1)), '元旦节');
    expect(
      fetched.map((u) => u.toString()).where((s) => s.contains('npmmirror')),
      contains('https://registry.npmmirror.com/chinese-days/2.0.0/files/dist/years/2028.json'),
    );
  });

  test('空壳 days: [] 不算数据：两个上游都没真数据时不会把 2028 装上', () async {
    appNow = () => DateTime(2027, 10, 15);
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      if (uri == HolidaySync.repoUri) {
        return (status: 200, body: _own(years: {2027}));
      }
      if (_isHolidayCn(uri) && _yearOf(uri) == 2028) {
        return (status: 200,
            body: _cn(2028, days: <Map<String, Object?>>[]));
      }
      return null;
    };
    final sp = await SharedPreferences.getInstance();

    final r = await HolidaySync.refresh(sp);

    expect(r, HolidayRefreshResult.updated, reason: '自家 2027 照常装上');
    expect(installedHolidayTable.latestYear, 2027);
    expect(holidayNameOf(DateTime(2028, 1, 1)), isNull);
    expect(sp.getString('holidayTable.v1'), isNot(contains('"year":2028')));
  });

  test('自家通道全挂 → 上游补 2026 与 2027；内置 2025 仍在', () async {
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      if (_isHolidayCn(uri) && uri.host == 'cdn.jsdelivr.net') {
        final y = _yearOf(uri);
        if (y == 2026 || y == 2027) return (status: 200, body: _cn(y!));
      }
      return null;
    };
    final sp = await SharedPreferences.getInstance();

    final r = await HolidaySync.refresh(sp);

    expect(r, HolidayRefreshResult.updated);
    expect(holidayNameOf(DateTime(2026, 1, 1)), '元旦节');
    expect(holidayNameOf(DateTime(2027, 1, 1)), '元旦节');
    expect(installedHolidayTable.latestYear, 2027);
    expect(holidayNameOf(DateTime(2025, 10, 1)), '中秋节·国庆节',
        reason: '内置表覆盖的年份在装表后仍然保留');
    final cnYears = fetched.where(_isHolidayCn).map(_yearOf).toList();
    expect(cnYears, [2026, 2027]);
  });

  test('缓存里的年份不会被一次失败的上游请求冲掉（坏数据不覆盖好数据）', () async {
    appNow = () => DateTime(2027, 10, 15);
    // 第一轮：自家 2027 + holiday-cn 2028 → 缓存里有 2028。
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      if (uri == HolidaySync.repoUri) {
        return (status: 200, body: _own(years: {2027}));
      }
      if (_isHolidayCn(uri) && uri.host == 'cdn.jsdelivr.net' && _yearOf(uri) == 2028) {
        return (status: 200, body: _cn(2028));
      }
      return null;
    };
    final sp = await SharedPreferences.getInstance();
    expect(await HolidaySync.refresh(sp), HolidayRefreshResult.updated);
    final rev = holidayDataRevision.value;

    // 第二轮（7 天后，冷却已过，会真正再次探测上游）：上游全挂 / 返回 HTML，
    // 自家照旧只有 2027。缓存里的 2028 必须还在。
    appNow = () => DateTime(2027, 10, 22);
    fetched.clear();
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      if (uri == HolidaySync.repoUri) {
        return (status: 200, body: _own(years: {2027}));
      }
      if (_isHolidayCn(uri) || _isChineseDays(uri)) {
        return (status: 200, body: '<html>bad gateway</html>');
      }
      return null;
    };

    final r = await HolidaySync.refresh(sp);

    expect(fetched.where(_isHolidayCn), isNotEmpty,
        reason: '第二轮要真的重新探测过上游，这条才在考「失败不冲掉缓存」');
    expect(r, HolidayRefreshResult.unchanged);
    expect(holidayDataRevision.value, rev);
    expect(holidayNameOf(DateTime(2028, 1, 1)), '元旦节',
        reason: '缓存里的年份不能被一次失败的刷新删掉');
    expect(sp.getString('holidayTable.v1'), contains('"year":2028'));
  });

  test('上游文件里的跨年 12 月条目不会覆盖内置表里完整的一年', () async {
    appNow = () => DateTime(2027, 10, 15); // 目标年 {2027, 2028}；自家两条都不通
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      if (_isHolidayCn(uri) && uri.host == 'cdn.jsdelivr.net') {
        final y = _yearOf(uri);
        if (y == 2027) {
          // 2027 文件里带了一条属于 2026 的 12 月条目（上游按通知年份编文件）。
          return (
            status: 200,
            body: _cn(2027, days: [
              {'name': '元旦', 'date': '2026-12-31', 'isOffDay': true},
              {'name': '元旦', 'date': '2027-01-01', 'isOffDay': true},
            ]),
          );
        }
        if (y == 2028) return (status: 200, body: _cn(2028));
      }
      return null;
    };
    final sp = await SharedPreferences.getInstance();

    final r = await HolidaySync.refresh(sp);

    expect(r, HolidayRefreshResult.updated);
    expect(holidayNameOf(DateTime(2027, 1, 1)), '元旦节');
    expect(holidayNameOf(DateTime(2028, 1, 1)), '元旦节');
    expect(holidayNameOf(DateTime(2026, 10, 1)), '国庆节',
        reason: '2026 是内置表里完整的一年，不能被上游一条 2026-12-31 的残缺条目整年替换掉');
  });

  test('npmmirror 返回的版本号不合法 → 不拼 URL', () async {
    appNow = () => DateTime(2027, 10, 15);
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      if (uri.host == 'registry.npmmirror.com' &&
          uri.path == '/chinese-days/latest') {
        return (status: 200, body: '{"version":"../evil"}');
      }
      return null;
    };
    final sp = await SharedPreferences.getInstance();

    final r = await HolidaySync.refresh(sp);

    expect(r, HolidayRefreshResult.failed);
    expect(
      fetched.any((u) => u.toString().contains('/files/dist/years/')),
      isFalse,
      reason: '版本号没过 semver 校验，不许拼进文件 URL',
    );
  });

  test('上游补来的年份写进缓存：下次启动不联网也还在', () async {
    appNow = () => DateTime(2027, 10, 15);
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      if (uri == HolidaySync.repoUri) {
        return (status: 200, body: _own(years: {2027}));
      }
      if (_isHolidayCn(uri) && uri.host == 'cdn.jsdelivr.net' && _yearOf(uri) == 2028) {
        return (status: 200, body: _cn(2028));
      }
      return null;
    };
    final sp = await SharedPreferences.getInstance();
    expect(await HolidaySync.refresh(sp), HolidayRefreshResult.updated);

    installHolidayTable(builtinHolidayTable);
    expect(holidayNameOf(DateTime(2028, 1, 1)), isNull);
    final before = fetchCount;
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      return null;
    };

    HolidaySync.installCached(sp);

    expect(holidayNameOf(DateTime(2028, 1, 1)), '元旦节');
    expect(fetchCount, before, reason: 'installCached 不许联网');
  });

  test('明年还没到通知窗口（10 月 1 日前）→ 不去问上游', () async {
    // 例：2027-09-15，目标年 {2027, 2028}。2028 的通知最早也要 2027 年 10 月后
    // 才可能出 —— 此时上游必然是 404 / 空壳，问了也白问。
    appNow = () => DateTime(2027, 9, 15);
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      if (uri == HolidaySync.repoUri) {
        return (status: 200, body: _own(years: {2027}));
      }
      return null;
    };
    final sp = await SharedPreferences.getInstance();

    final r = await HolidaySync.refresh(sp);

    expect(r, HolidayRefreshResult.updated);
    expect(fetched.where(_isHolidayCn), isEmpty);
    expect(fetched.where(_isChineseDays), isEmpty);
    expect(installedHolidayTable.latestYear, 2027);
  });

  test('10 月 1 日当天 → 明年已进通知窗口，会去问上游', () async {
    appNow = () => DateTime(2027, 10, 1); // 边界：窗口从这里打开
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      if (uri == HolidaySync.repoUri) {
        return (status: 200, body: _own(years: {2027}));
      }
      if (_isHolidayCn(uri) && _yearOf(uri) == 2028) {
        return (status: 200, body: _cn(2028));
      }
      return null;
    };
    final sp = await SharedPreferences.getInstance();

    final r = await HolidaySync.refresh(sp);

    expect(r, HolidayRefreshResult.updated);
    expect(holidayNameOf(DateTime(2028, 1, 1)), '元旦节');
    expect(fetched.where(_isHolidayCn), hasLength(1));
  });

  test('上游一次没拿到 → 7 天内不重复探测，第 7 天再试', () async {
    appNow = () => DateTime(2027, 10, 15);
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      if (uri == HolidaySync.repoUri) {
        return (status: 200, body: _own(years: {2027}));
      }
      return null;
    };
    final sp = await SharedPreferences.getInstance();

    final first = await HolidaySync.refresh(sp);
    expect(first, HolidayRefreshResult.updated, reason: '自家 2027 照常装上');
    expect(
      fetched.where((u) => _isHolidayCn(u) || _isChineseDays(u)),
      isNotEmpty,
      reason: '窗口内首次刷新应当探测上游',
    );

    // 同一天再刷（比如在「关于」页手动点了一下）：不再打上游。
    fetched.clear();
    expect(await HolidaySync.refresh(sp), HolidayRefreshResult.unchanged);
    expect(
      fetched.where((u) => _isHolidayCn(u) || _isChineseDays(u)),
      isEmpty,
      reason: '冷却期内不该重复打上游',
    );

    // 第 6 天：仍在冷却期。
    appNow = () => DateTime(2027, 10, 21);
    fetched.clear();
    await HolidaySync.refresh(sp);
    expect(fetched.where((u) => _isHolidayCn(u) || _isChineseDays(u)),
        isEmpty, reason: '冷却未满 7 天');

    // 第 7 天：冷却已满，重新探测并拿到 2028。
    appNow = () => DateTime(2027, 10, 22);
    fetched.clear();
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      if (uri == HolidaySync.repoUri) {
        return (status: 200, body: _own(years: {2027}));
      }
      if (_isHolidayCn(uri) &&
          uri.host == 'cdn.jsdelivr.net' &&
          _yearOf(uri) == 2028) {
        return (status: 200, body: _cn(2028));
      }
      return null;
    };

    final r = await HolidaySync.refresh(sp);

    expect(r, HolidayRefreshResult.updated);
    expect(holidayNameOf(DateTime(2028, 1, 1)), '元旦节');
    expect(fetched.where(_isHolidayCn), hasLength(1));
  });

  test('窗口外不探测，也不消耗 7 天冷却：10 月 1 日照样能探', () async {
    appNow = () => DateTime(2027, 9, 15);
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      if (uri == HolidaySync.repoUri) {
        return (status: 200, body: _own(years: {2027}));
      }
      return null;
    };
    final sp = await SharedPreferences.getInstance();
    await HolidaySync.refresh(sp); // 9 月窗口外：不探测
    expect(fetched.where((u) => _isHolidayCn(u) || _isChineseDays(u)),
        isEmpty);

    appNow = () => DateTime(2027, 10, 1);
    HolidaySync.fetch = (uri, timeout) async {
      fetchCount++;
      fetched.add(uri);
      if (uri == HolidaySync.repoUri) {
        return (status: 200, body: _own(years: {2027}));
      }
      if (_isHolidayCn(uri) && _yearOf(uri) == 2028) {
        return (status: 200, body: _cn(2028));
      }
      return null;
    };
    fetched.clear();

    final r = await HolidaySync.refresh(sp);

    expect(r, HolidayRefreshResult.updated);
    expect(fetched.where(_isHolidayCn), hasLength(1),
        reason: '9 月那次没探测，不能留下冷却标记把 10 月 1 日挡掉');
  });
}
