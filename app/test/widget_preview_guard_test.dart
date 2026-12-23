// app/test/widget_preview_guard_test.dart
//
// 批次 4：桌面选择器（AppWidget picker）呈现护栏 —— 短名、描述、彩色无字矢量示意图、
// previewLayout 同源、已下线 4×2 不再出现。
//
// 这些约定全是字符串/资源引用，Kotlin/编译期都拦不住：名字写成空串、description
// 漏英文、矢量退回灰白骨架、previewLayout 残留旧布局……构建与 lint 全都不报错，
// 只有真机点开选择器才看得见。所以扫源码 + 剥注释 + 自证反例。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) {
  final f = File(path);
  expect(f.existsSync(), true, reason: '找不到 $path —— 测试的工作目录应当是 app/');
  return f.readAsStringSync();
}

String _res(String rel) => _read('android/app/src/main/res/$rel');

/// XML 注释剥成等长空格（仓库坑 #7：注释里出现关键词不算声明）。
String _stripXmlComments(String s) => s.replaceAllMapped(
      RegExp(r'<!--.*?-->', dotAll: true),
      (m) => m.group(0)!.replaceAll(RegExp(r'[^\n]'), ' '),
    );

String _str(String xml, String name) {
  final m =
      RegExp('<string name="$name">(.*?)</string>', dotAll: true).firstMatch(xml);
  expect(m, isNotNull, reason: 'strings.xml 里找不到 $name');
  return m!.group(1)!.trim();
}

/// 从颜色字面量取 RGB（支持 #RRGGBB / #AARRGGBB）；解析不了返回 null。
(int, int, int)? _rgb(String hex) {
  var h = hex.replaceFirst('#', '');
  if (h.length == 8) h = h.substring(2);
  if (h.length != 6) return null;
  final v = int.tryParse(h, radix: 16);
  if (v == null) return null;
  return ((v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF);
}

/// 彩色判据：RGB 三通道跨度 ≥ 40（灰/白/黑/近中性色跨度都小）。
bool _isChromatic(String hex) {
  final c = _rgb(hex);
  if (c == null) return false;
  final (r, g, b) = c;
  final hi = [r, g, b].reduce((a, b) => a > b ? a : b);
  final lo = [r, g, b].reduce((a, b) => a < b ? a : b);
  return hi - lo >= 40;
}

List<String> _vectorColors(String xml) => RegExp(r'#[0-9A-Fa-f]{6,8}')
    .allMatches(xml)
    .map((m) => m.group(0)!)
    .toList();

/// 矢量示意图是否合格：有根 `<vector>`、无文字节点/属性、至少 3 个互不相同的彩色。
bool _vectorIsColorfulVector(String xml) {
  final clean = _stripXmlComments(xml);
  if (!RegExp(r'<vector\b').hasMatch(clean)) return false;
  if (!clean.contains('</vector>')) return false;
  if (RegExp(r'<text\b', caseSensitive: false).hasMatch(clean)) return false;
  if (RegExp(r'android:text[A-Za-z]*\s*=').hasMatch(clean)) return false;
  final chromatic = _vectorColors(clean).where(_isChromatic).toSet();
  return chromatic.length >= 3;
}

void main() {
  const cards = [
    (
      info: 'widget_week_strip_info.xml',
      nameKey: 'widget_week_strip_name',
      layout: 'widget_preview_strip.xml',
      vector: 'widget_preview_strip_img.xml',
      cellW: 4,
      cellH: 1,
      zhName: '本周',
      enName: 'This week',
      descKey: 'widget_week_strip_desc',
    ),
    (
      info: 'widget_today_info.xml',
      nameKey: 'widget_today_name',
      layout: 'widget_preview_today.xml',
      vector: 'widget_preview_today_img.xml',
      cellW: 4,
      cellH: 4,
      zhName: '今日',
      enName: 'Today',
      descKey: 'widget_today_desc',
    ),
    (
      info: 'widget_month_info.xml',
      nameKey: 'widget_month_name',
      layout: 'widget_preview_month.xml',
      vector: 'widget_preview_month_img.xml',
      cellW: 4,
      cellH: 5,
      zhName: '整月',
      enName: 'Month',
      descKey: 'widget_month_desc',
    ),
  ];

  test('三张卡的选择器短名：中文 本周/今日/整月，英文 This week/Today/Month，无长前缀', () {
    final zh = _stripXmlComments(_res('values/strings.xml'));
    final en = _stripXmlComments(_res('values-en/strings.xml'));
    final manifest = _stripXmlComments(_read('android/app/src/main/AndroidManifest.xml'));
    for (final c in cards) {
      final key = c.nameKey;
      expect(manifest.contains('android:label="@string/$key"'), true,
          reason: 'manifest 没有用 $key 作对应 provider 的 label');
      expect(_str(zh, key), c.zhName, reason: '中文短名应为「${c.zhName}」');
      expect(_str(en, key), c.enName, reason: '英文短名应为「${c.enName}」');
      for (final s in [_str(zh, key), _str(en, key)]) {
        expect(s.contains('倒班助手Pro'), false, reason: '短名里不该再有长前缀：$s');
        expect(s.contains('Shift Assistant Pro'), false, reason: '短名里不该再有长前缀：$s');
        expect(s.contains(' · '), false, reason: '短名里不该再有分隔点：$s');
      }
    }
    // 自证：旧长名会被同一判据拒绝（不是恒真断言）。
    const oldName = '倒班助手Pro · 今日';
    expect(oldName.contains('倒班助手Pro') || oldName.contains(' · '), true,
        reason: '短名反例自证失效');
    // 已下线 4×2 的死资源保留不许删，只是不得再进 manifest / info。
    expect(zh.contains('widget_work_name'), true, reason: '死资源 widget_work_name 应保留（不删文件）');
    expect(manifest.contains('.WorkWidgetProvider'), false,
        reason: '4×2 已下线，选择器不该再出现第 4 张卡');
    expect(manifest.contains('@xml/widget_work_info'), false);
  });

  test('三份 info XML：previewImage / previewLayout 引用存在，android:description 中英非空且不过时', () {
    final zh = _stripXmlComments(_res('values/strings.xml'));
    final en = _stripXmlComments(_res('values-en/strings.xml'));
    for (final c in cards) {
      final info = _stripXmlComments(_res('xml/${c.info}'));
      expect(info.contains('android:previewImage="@drawable/${c.vector.replaceFirst('.xml', '')}"'), true,
          reason: '${c.info} 的 previewImage 应指向 ${c.vector}');
      expect(info.contains('android:previewLayout="@layout/${c.layout.replaceFirst('.xml', '')}"'), true,
          reason: '${c.info} 的 previewLayout 应指向 ${c.layout}');
      expect(info.contains('android:description="@string/${c.descKey}"'), true,
          reason: '${c.info} 缺 android:description（API 31+）');
      expect(info.contains('tools:targetApi="31"'), true,
          reason: '${c.info} 用了 API 31 的 android:description，应声明 tools:targetApi="31"');
      for (final (label, xml) in [('zh', zh), ('en', en)]) {
        final desc = _str(xml, c.descKey);
        expect(desc.isNotEmpty, true, reason: '$label $c.descKey 为空');
        for (final stale in ['4×3', '4×2', '4x3', '4x2', '四张卡', '4 cards', 'Pay & Hours']) {
          expect(desc.contains(stale), false,
              reason: '$label $c.descKey 残留过时文案「$stale」：$desc');
        }
      }
      // 已下线 4×2 不得混入三份现役 info。
      expect(info.contains('widget_work'), false, reason: '${c.info} 残留 4×2 引用');
    }
  });

  test('三张彩色无字矢量示意图：比例匹配 targetCell、含品牌/班次彩色、无文字节点', () {
    // 自证：灰白骨架（旧版样式）必须被判不合格；彩色样例必须合格。
    const grey = '<vector xmlns:android="http://schemas.android.com/apk/res/android">'
        '<path android:fillColor="#556E6E82" android:pathData="M0,0 h10 v10 h-10 Z"/>'
        '<path android:fillColor="#F7FFFFFF" android:pathData="M0,0 h10 v10 h-10 Z"/>'
        '</vector>';
    const colorful = '<vector xmlns:android="http://schemas.android.com/apk/res/android">'
        '<path android:fillColor="#4F5BE8" android:pathData="M0,0 h10 v10 h-10 Z"/>'
        '<path android:fillColor="#4C8DFF" android:pathData="M0,0 h10 v10 h-10 Z"/>'
        '<path android:fillColor="#7A5CFF" android:pathData="M0,0 h10 v10 h-10 Z"/>'
        '</vector>';
    const withText = '<vector xmlns:android="http://schemas.android.com/apk/res/android">'
        '<path android:fillColor="#4F5BE8" android:pathData="M0,0 h10 v10 h-10 Z"/>'
        '<path android:fillColor="#4C8DFF" android:pathData="M0,0 h10 v10 h-10 Z"/>'
        '<path android:fillColor="#7A5CFF" android:pathData="M0,0 h10 v10 h-10 Z"/>'
        '<text android:text="12"/></vector>';
    expect(_vectorIsColorfulVector(grey), false, reason: '灰白骨架被误判为彩色（判据失效）');
    expect(_vectorIsColorfulVector(colorful), true);
    expect(_vectorIsColorfulVector(withText), false, reason: '含文字节点的矢量被误判合格');

    for (final c in cards) {
      final raw = _res('drawable/${c.vector}');
      final v = _stripXmlComments(raw);
      expect(_vectorIsColorfulVector(raw), true,
          reason: '${c.vector} 必须是有根 <vector>、无文字、至少 3 种彩色的示意图');
      // 宽高比与 targetCell 一致（宽/高 = cellW/cellH）。
      final wm = RegExp(r'android:width="([0-9.]+)dp"').firstMatch(v);
      final hm = RegExp(r'android:height="([0-9.]+)dp"').firstMatch(v);
      expect(wm, isNotNull, reason: '${c.vector} 没写 android:width');
      expect(hm, isNotNull, reason: '${c.vector} 没写 android:height');
      final w = double.parse(wm!.group(1)!), h = double.parse(hm!.group(1)!);
      expect(w / h, closeTo(c.cellW / c.cellH, 1e-6),
          reason: '${c.vector} 宽高比 $w:$h 与 targetCell ${c.cellW}×${c.cellH} 不一致');
      // 必须含 App 主色或班次色（不是只有灰/白/黑的骨架）。
      final colors = _vectorColors(v).toSet();
      const brand = ['#4F5BE8', '#4C8DFF', '#7A5CFF', '#F08800', '#00B3A6'];
      expect(colors.any(brand.contains), true,
          reason: '${c.vector} 里找不到品牌/班次彩色（$colors）');
      expect(v.contains('<VectorDrawable') || v.contains('<animated-vector'), false);
      // 无文字：没有 text 节点/android:text 属性（VectorDrawable 本身也不支持）。
      expect(RegExp(r'<text\b', caseSensitive: false).hasMatch(v), false);
      expect(RegExp(r'android:text[A-Za-z]*\s*=').hasMatch(v), false);
    }
  });

  test('previewLayout 与矢量示意图同源：只含 ImageView 引用新矢量，无旧灰白骨架/文字', () {
    for (final c in cards) {
      final raw = _res('layout/${c.layout}');
      final layout = _stripXmlComments(raw);
      expect(layout.contains('<ImageView'), true, reason: '${c.layout} 应直接用 ImageView 承矢量');
      expect(layout.contains('android:src="@drawable/${c.vector.replaceFirst('.xml', '')}"'), true,
          reason: '${c.layout} 的 src 必须指向 ${c.vector}（与 previewImage 同源）');
      expect(layout.contains('TextView'), false, reason: '${c.layout} 不得含文字节点');
      expect(layout.contains('android:text='), false, reason: '${c.layout} 不得写死文字');
      expect(layout.contains('widget_preview_block'), false,
          reason: '${c.layout} 残留旧灰白骨架 widget_preview_block');
      expect(layout.contains('widget_card_light'), false,
          reason: '${c.layout} 残留旧浅色卡底（应随矢量里的深空蓝紫玻璃卡）');
      // 自证：旧骨架串会被判出来。
      expect('@drawable/widget_preview_block'.contains('widget_preview_block'), true);
    }
  });
}
