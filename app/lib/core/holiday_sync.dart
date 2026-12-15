// app/lib/core/holiday_sync.dart
//
// 法定节假日数据的「自动更新」：拉远程数据 → 校验 → 缓存 → 装进
// `lunar_info.dart` 的生效表。
//
// 通道（按顺序，取到能用的就停 / 缺年补位）：
//   1. 自家官网 `holidays.json`（Cloudflare Pages，国内快通道）；
//   2. 自家仓库 raw `holidays.json`（GitHub main）；
//   3. holiday-cn（NateScarlet/holiday-cn，MIT，每日自动抓 gov.cn）—— 仅当自家
//      数据没覆盖到目标年（按年打 4 个镜像：jsDelivr 三域名 → GitHub raw）；
//   4. chinese-days（vsme/chinese-days，MIT，npm 包）—— holiday-cn 也拿不到时
//      再试（jsDelivr npm / unpkg → npmmirror，后者要先查版本号）。
//
// 为什么加 3/4（2026-12-15，issue #19 引发的「停更后怎么办」）：
//   自家 `holidays.json` 是作者手维护的 —— 项目一停，旧安装就永远停在旧年份。
//   这两条开源上游有自动更新流水线，App 直接去拉就能自己续上；而且**只有自家
//   缺目标年（今年 / 明年）时才请求**，作者正常维护时零额外请求。
//
// 上游探测的频率闸（v0.14.21）：
//   · **通知窗口**：只对「上一年 10 月 1 日之后」的缺年请求上游 —— 国务院通知历年
//     都在 11 月上旬发布，之前上游只有 404 / 空壳，问了也白问；
//   · **7 天冷却**：探测一次后不论成没成，7 天内不再探测（既拦「关于」页连点，
//     也让停更年份的日探测从约 9 个小请求降到每周一次）。自有 `holidays.json`
//     仍每天查一次（3.4 KB、小到忽略，且能及时收到作者更新）。
//
// 三条硬约束（每一条都对应一个真实的失败模式）：
//   1. **不拖启动**：启动时只读本地缓存（同步、零网络），联网刷新在后台跑。
//      离线 / 被墙 / 服务器挂了，界面一切照旧走内置表 —— 本 App 是离线优先的。
//   2. **坏数据不许进**：解析失败、日期越界、区间重叠、空壳文件 → 整份丢弃，
//      保留旧的（校验在 `HolidayTable.parse` 与两个上游适配器里，这里只管
//      「不覆盖好数据」）。缓存里的年份也不会被一次失败的刷新冲掉。
//   3. **换了数据要让界面知道**：`LunarInfo` 带缓存，装新表时会清；界面侧听
//      [holidayDataRevision] 重建（日历 + 桌面小组件快照）。
//
// 缓存存**合并结果的规范化 schema 1 JSON**（`HolidayTable.toSchemaJson`）：
// 上游补来的年份同样写进缓存，下次冷启动离线也还在。
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/chinese_days.dart';
import '../domain/holiday_cn.dart';
import '../domain/holiday_table.dart';
import '../domain/lunar_info.dart';
import 'clock.dart';
import 'net.dart';
import 'update_checker.dart';

/// 节假日表换了之后 +1。日历与桌面小组件听它重建。
///
/// **用 ValueNotifier 而不是通知整个 App 重建**：换数据一年只有一两次，
/// 但一旦发生，读 `lunarOf()` 的每一处都得重新算一遍。挂在页面级监听上
/// （`calendar_screen.dart` / `home_shell.dart`）比在根部重建整棵树便宜，
/// 也不会把正在编辑的表单掀掉。
final ValueNotifier<int> holidayDataRevision = ValueNotifier<int>(0);

/// 一次刷新的结果（界面与日志据此说人话）。
enum HolidayRefreshResult {
  /// 拿到了新数据并已装上。
  updated,

  /// 通道通了、数据没变（或远程数据比本地旧）。
  unchanged,

  /// 所有通道都没拿到，或者拿到的数据不能信。
  failed,
}

/// 节假日数据的同步与缓存。
class HolidaySync {
  HolidaySync._();

  static const _cacheKey = 'holidayTable.v1';
  static const _checkedDayKey = 'holidayTableCheckedDay';
  static const _upstreamCheckedDayKey = 'holidayTableUpstreamCheckedDay';

  /// 上游探测冷却（天）与通知窗口起始月份：某年的通知最早在上一年 10 月 1 日
  /// 之后才可能出现（历年都是 11 月上旬发布，10 月留了余量）。
  static const _upstreamRetryDays = 7;
  static const _noticeWindowMonth = 10;

  /// 5 秒：比更新检查的 8 秒短 —— 它只是后台锦上添花，不该在弱网下久占。
  static const timeout = Duration(seconds: 5);

  /// 整次刷新（自家 + 上游）的时间预算：弱网 / 断网时「关于」页手动刷新最多
  /// 转圈这么久；每条请求再取它与 [timeout] 的较小值。30 秒 = 自家两条各 5 秒
  /// + holiday-cn 四个镜像各 5 秒的最坏情况 —— 保证镜像链不会因为预算抢先耗尽
  /// 而「没轮到」；后台冷启动不受影响（本来就在首帧之后静默跑，用户看不到）。
  static const _totalBudget = Duration(seconds: 30);

  static final siteUri = Uri.parse('${UpdateChecker.siteBase}/holidays.json');
  static final repoUri = UpdateChecker.repoRaw('holidays.json');

  /// holiday-cn 的镜像（上游 README 推荐的形态）。国内优先 jsDelivr 系，
  /// GitHub raw 垫底 —— 2026-11-15 真机实测国内 raw 的 DNS 能卡一分钟以上。
  static const List<String> _holidayCnMirrors = <String>[
    'https://cdn.jsdelivr.net/gh/NateScarlet/holiday-cn@master',
    'https://fastly.jsdelivr.net/gh/NateScarlet/holiday-cn@master',
    'https://gcore.jsdelivr.net/gh/NateScarlet/holiday-cn@master',
    'https://raw.githubusercontent.com/NateScarlet/holiday-cn/master',
  ];

  /// chinese-days 的数据只在 npm 产物里（GitHub 仓库没有 dist JSON）。
  static const List<String> _chineseDaysMirrors = <String>[
    'https://cdn.jsdelivr.net/npm/chinese-days/dist/years',
    'https://unpkg.com/chinese-days/dist/years',
  ];

  /// npmmirror 的文件路径必须带版本号：先查 latest，再拼
  /// `{base}/{version}/files/dist/years/{year}.json`。
  static final Uri _chineseDaysLatestUri =
      Uri.parse('https://registry.npmmirror.com/chinese-days/latest');
  static const String _npmmirrorPackageBase =
      'https://registry.npmmirror.com/chinese-days';
  static final RegExp _semver = RegExp(r'^\d+\.\d+\.\d+$');

  /// 取数的接缝：测试换成假的就能完全脱离网络。
  @visibleForTesting
  static Future<({int status, String body})?> Function(
      Uri uri, Duration timeout) fetch = httpGetText;

  /// 启动时调：把上次缓存下来的远程数据装上去（**同步、不联网**）。
  ///
  /// 缓存坏了就当没有 —— 下次刷新会覆盖它，不必在这里报错。
  static void installCached(SharedPreferences sp) {
    final body = sp.getString(_cacheKey);
    if (body == null) return;
    try {
      installHolidayTable(
          builtinHolidayTable.mergedWith(HolidayTable.parse(body)));
    } catch (e) {
      debugPrint('HolidaySync: 本地缓存的节假日数据不可用：$e');
    }
  }

  /// 启动后调：同一天最多刷一次（与更新检查同一套「一天一次」的口径）。
  static Future<HolidayRefreshResult> refreshIfStale(
      SharedPreferences sp) async {
    final now = appNow();
    final today = now.year * 10000 + now.month * 100 + now.day;
    if (sp.getInt(_checkedDayKey) == today) return HolidayRefreshResult.unchanged;
    // 先落标记再请求：网络差的时候一天重试几十次没有意义。
    await sp.setInt(_checkedDayKey, today);
    return refresh(sp);
  }

  /// 立即刷新（手动入口也走这里）。
  static Future<HolidayRefreshResult> refresh(SharedPreferences sp) async {
    final clock = Stopwatch()..start();

    final cachedBody = sp.getString(_cacheKey);
    HolidayTable? cached;
    if (cachedBody != null) {
      try {
        cached = HolidayTable.parse(cachedBody);
      } catch (e) {
        debugPrint('HolidaySync: 本地缓存的节假日数据不可用：$e');
      }
    }

    final own = await _fetchOwn(clock);

    // 目标年 = 今年 + 明年。
    final now = appNow();
    final targetYears = <int>{now.year, now.year + 1};
    final missing = targetYears.difference(own?.table.years ?? const <int>{});
    HolidayTable? upstream;
    if (missing.isNotEmpty) {
      final eligible = missing.where((y) => _noticeWindowOpen(y, now)).toSet();
      final today = now.year * 10000 + now.month * 100 + now.day;
      if (eligible.isNotEmpty && _upstreamAllowed(sp, now)) {
        // 先落标记再请求：中途卡死 / 被杀也不会在同一天反复触发镜像链。
        await sp.setInt(_upstreamCheckedDayKey, today);
        upstream = await _fetchUpstream(eligible, clock);
      }
    }

    // 合并优先级：自家（本次拉到的）> 上游（本次新拉的）> 缓存（上次的好数据）。
    // 缓存也并进来：上游今天临时挂了，不能把昨天已经补到的年份从缓存里冲掉。
    HolidayTable? combined = cached;
    if (upstream != null) {
      combined = combined == null ? upstream : combined.mergedWith(upstream);
    }
    if (own != null) {
      combined =
          combined == null ? own.table : combined.mergedWith(own.table);
    }
    if (combined == null) return HolidayRefreshResult.failed;

    final canonical = combined.toSchemaJson();
    if (canonical == cachedBody) return HolidayRefreshResult.unchanged;

    await sp.setString(_cacheKey, canonical);
    installHolidayTable(builtinHolidayTable.mergedWith(combined));
    holidayDataRevision.value++;
    return HolidayRefreshResult.updated;
  }

  /// 自家两条通道（官网 → 仓库 raw），取第一份解析得通的。
  ///
  /// ⚠️ 判据必须是「解析得通」，不能只看 200：Cloudflare Pages 对不存在的路径
  /// 会回 `200 + index.html`（2026-11-15 真机实测踩到 —— 站点还没重新部署时，
  /// 官网通道回来的是一整页 HTML）。只看状态码的话，第一条通道就把后面那条
  /// 兜底通道挡死了，而且报出来的错是「数据不合法」，指向错误的方向。
  static Future<({String body, HolidayTable table})?> _fetchOwn(
      Stopwatch clock) async {
    for (final uri in <Uri>[siteUri, repoUri]) {
      final res = await _get(uri, clock);
      if (res == null) continue;
      try {
        return (body: res.body, table: HolidayTable.parse(res.body));
      } catch (e) {
        debugPrint('HolidaySync: $uri 的内容不可用，换下一条通道：$e');
      }
    }
    return null;
  }

  /// 取文本：网络异常 / 非 200 / 空正文一律当「没拿到」。
  ///
  /// **外层 `timeout` 必须有**：`httpGetText` 里那个 `connectionTimeout` 只管
  /// TCP 建连，管不住 DNS 解析（2026-11-15 国内 raw 解析卡一分钟以上）。传出去
  /// 的超时取 [timeout] 与剩余总预算的较小值，保证手动刷新的转圈有上限。
  static Future<({int status, String body})?> _get(
      Uri uri, Stopwatch clock) async {
    final left = _totalBudget - clock.elapsed;
    if (left <= Duration.zero) return null;
    final t = left < timeout ? left : timeout;
    try {
      final res = await fetch(uri, t).timeout(t);
      if (res == null || res.status != 200 || res.body.trim().isEmpty) {
        return null;
      }
      return res;
    } catch (_) {
      // 网络失败就是「这条通道不通」——调用方继续试下一条，最终退回缓存 / 内置表。
      return null;
    }
  }

  /// 某年的放假通知最早可能出现的日期：上一年 10 月 1 日。
  /// 在那之前上游只会给 404 / 空壳，不必去问。
  static bool _noticeWindowOpen(int year, DateTime now) =>
      !now.isBefore(DateTime(year - 1, _noticeWindowMonth, 1));

  /// 上游探测冷却：距上次探测（不论成没成）不满 7 天就不探。
  /// 用 UTC 日期算天数差，避免夏令时把 24 小时差算成 23 小时；
  /// 时钟往回调（存的是「未来」日期）不卡死，直接放行。
  static bool _upstreamAllowed(SharedPreferences sp, DateTime now) {
    final last = sp.getInt(_upstreamCheckedDayKey);
    if (last == null) return true;
    final lastDate = DateTime.utc(
        last ~/ 10000, (last ~/ 100) % 100, last % 100);
    final today = DateTime.utc(now.year, now.month, now.day);
    final days = today.difference(lastDate).inDays;
    return days < 0 || days >= _upstreamRetryDays;
  }

  /// 自家缺的年份 → 依次问 holiday-cn、chinese-days。
  ///
  /// 同一自然年两条上游都有时以 holiday-cn 为准（排在前面的源优先）。
  static Future<HolidayTable?> _fetchUpstream(
      Set<int> missingYears, Stopwatch clock) async {
    final years = missingYears.toList()..sort();
    final cn = await _fetchHolidayCn(years, clock);
    HolidayTable? result = cn;
    final still =
        years.where((y) => !(result?.years.contains(y) ?? false)).toList();
    if (still.isNotEmpty) {
      final cd = await _fetchChineseDays(still, clock);
      if (cd != null) {
        // a.mergedWith(b)：b 覆盖 a 的同年份 → b 是 holiday-cn（优先）。
        result = result == null ? cd : cd.mergedWith(result);
      }
    }
    return result;
  }

  static Future<HolidayTable?> _fetchHolidayCn(
      List<int> years, Stopwatch clock) async {
    final entries = <HolidayDayEntry>[];
    for (final year in years) {
      for (final base in _holidayCnMirrors) {
        final uri = Uri.parse('$base/$year.json');
        final res = await _get(uri, clock);
        if (res == null) continue;
        try {
          final parsed = parseHolidayCn(expectedYear: year, body: res.body);
          // 只收请求年份里的条目：上游按通知年份编文件，12 月可能属于相邻年；
          // 放进来一条「只有 12 月」的残缺年份，会把自家/内置那份完整年份整年
          // 替换掉（mergedWith 是按年整年替换的）。
          entries.addAll(parsed.where((e) => years.contains(e.date.year)));
          break; // 这一年的第一份可用镜像拿到就停
        } catch (e) {
          debugPrint('HolidaySync: $uri 不可用（尝试下一镜像）：$e');
        }
      }
    }
    if (entries.isEmpty) return null;
    try {
      return buildHolidayTableFromDays(entries);
    } catch (e) {
      debugPrint('HolidaySync: holiday-cn 数据合并失败：$e');
      return null;
    }
  }

  static Future<HolidayTable?> _fetchChineseDays(
      List<int> years, Stopwatch clock) async {
    final entries = <HolidayDayEntry>[];
    final pending = <int>[];
    for (final year in years) {
      var found = false;
      for (final base in _chineseDaysMirrors) {
        final uri = Uri.parse('$base/$year.json');
        final res = await _get(uri, clock);
        if (res == null) continue;
        try {
          final parsed = parseChineseDays(expectedYear: year, body: res.body);
          entries.addAll(parsed.where((e) => years.contains(e.date.year)));
          found = true;
          break;
        } catch (e) {
          debugPrint('HolidaySync: $uri 不可用（尝试下一镜像）：$e');
        }
      }
      if (!found) pending.add(year);
    }

    // npmmirror 的文件路径必须带版本号：先查 latest 再拼，版本号不合法就不拼。
    if (pending.isNotEmpty) {
      final meta = await _get(_chineseDaysLatestUri, clock);
      if (meta != null) {
        String? version;
        try {
          final root = jsonDecode(meta.body);
          final v = root is Map ? root['version'] : null;
          if (v is String && _semver.hasMatch(v)) {
            version = v;
          } else {
            throw FormatException('版本号不合法：$v');
          }
        } catch (e) {
          debugPrint('HolidaySync: npmmirror 版本信息不可用：$e');
        }
        if (version != null) {
          for (final year in pending) {
            final uri = Uri.parse(
                '$_npmmirrorPackageBase/$version/files/dist/years/$year.json');
            final res = await _get(uri, clock);
            if (res == null) continue;
            try {
              final parsed = parseChineseDays(expectedYear: year, body: res.body);
              entries
                  .addAll(parsed.where((e) => years.contains(e.date.year)));
            } catch (e) {
              debugPrint('HolidaySync: $uri 不可用：$e');
            }
          }
        }
      }
    }

    if (entries.isEmpty) return null;
    try {
      return buildHolidayTableFromDays(entries);
    } catch (e) {
      debugPrint('HolidaySync: chinese-days 数据合并失败：$e');
      return null;
    }
  }
}
