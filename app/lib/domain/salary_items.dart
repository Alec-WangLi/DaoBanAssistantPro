// app/lib/domain/salary_items.dart
//
// 工资通用模板的「工资条勾项」与自定义加 / 减项（纯 Dart，可单测）。
//
// 勾项 `shownItems` 只控制设置页 / 工资页显示哪些分区（空 = 旧配置全部显示），
// 不存金额；自定义加减项存规范 JSON 字符串进 `salaryConfig`，不新增 Drift 表。
// 所有编解码都容错：坏 JSON / 缺键 / 空名 / 零金额一律降级或丢弃，绝不抛异常。

import 'dart:convert' show jsonDecode, jsonEncode;

import 'package:characters/characters.dart';

/// 「对着工资条勾项」的 12 个合法 id（顺序即规范化顺序）。
const List<String> kSalaryItemIds = [
  'fixed',
  'bonus',
  'allowance',
  'night',
  'overtime',
  'hours',
  'leave',
  'social',
  'tax',
  'customAdd',
  'customDeduct',
  'monthAdjust',
];

/// 最多保留的自定义项条数（防止脏数据把设置页撑爆）。
const int kMaxSalaryCustomItems = 30;

/// 自定义项名称最长字符数。
const int kMaxSalaryCustomItemLabelChars = 40;

/// 金额上限（分），与 `monthAdjustments` 的 99,999,999.99 元一致。
const int kMaxSalaryCustomItemCents = 9999999999;

/// 一条自定义加项 / 减项：名称 + 金额（分）。
class SalaryCustomItem {
  const SalaryCustomItem({
    required this.id,
    required this.label,
    required this.amountCents,
  });

  final String id;
  final String label;
  final int amountCents;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'label': label,
        'amountCents': amountCents,
      };

  @override
  bool operator ==(Object other) =>
      other is SalaryCustomItem &&
      other.id == id &&
      other.label == label &&
      other.amountCents == amountCents;

  @override
  int get hashCode => Object.hash(id, label, amountCents);

  @override
  String toString() => 'SalaryCustomItem($id, $label, $amountCents)';
}

List<SalaryCustomItem> _normalizeCustomItems(Iterable<Object?> raw) {
  final out = <SalaryCustomItem>[];
  final usedIds = <String>{};
  var index = 0;
  for (final e in raw) {
    final i = index++;
    if (out.length >= kMaxSalaryCustomItems) break;
    if (e is! Map) continue;
    final rawLabel = e['label'];
    if (rawLabel is! String) continue;
    var label = rawLabel.trim();
    if (label.isEmpty) continue;
    if (label.characters.length > kMaxSalaryCustomItemLabelChars) {
      // 按字素簇截断，别从代理对中间劈开留下半个 emoji / 生僻字。
      label =
          label.characters.take(kMaxSalaryCustomItemLabelChars).toString();
    }
    final rawAmount = e['amountCents'];
    // 非有限数（JSON `1e999` → Infinity）与 NaN 直接丢弃，别让 round() 抛异常
    // 把整份配置拖回默认值。
    if (rawAmount is! num || !rawAmount.isFinite || rawAmount <= 0) continue;
    final cents = rawAmount >= kMaxSalaryCustomItemCents
        ? kMaxSalaryCustomItemCents
        : rawAmount.round();
    if (cents <= 0) continue;
    final rawId = e['id'];
    var id = rawId is String ? rawId.trim() : '';
    if (id.isEmpty) id = 'item${i + 1}';
    if (usedIds.contains(id)) {
      var n = 2;
      while (usedIds.contains('${id}_$n')) {
        n++;
      }
      id = '${id}_$n';
    }
    usedIds.add(id);
    out.add(SalaryCustomItem(id: id, label: label, amountCents: cents));
  }
  return out;
}

/// 清洗自定义项：空名 / 零金额 / 负数丢弃，label trim 且 ≤40 字符，金额夹到
/// `[0, 9999999999]`，id 为空补 `item{序号}` 并去重，最多 30 条。
///
/// 计算与编码共用这一份清洁规则（E19），保证「直接构造的配置」与「JSON 读回的
/// 配置」口径一致。
List<SalaryCustomItem> normalizeSalaryCustomItems(
    Iterable<SalaryCustomItem> items) {
  return _normalizeCustomItems(items.map((e) => e.toJson()));
}

/// 自定义加减项列表 → 规范 JSON 字符串（数组，对象键 `id/label/amountCents`）。
String salaryCustomItemsToJson(List<SalaryCustomItem> items) =>
    jsonEncode([for (final e in normalizeSalaryCustomItems(items)) e.toJson()]);

/// 容错解析自定义加减项：接受 JSON 字符串或原生 List，坏值降级为空表。
List<SalaryCustomItem> salaryCustomItemsFromJson(Object? raw) {
  Object? decoded = raw;
  if (raw is String) {
    if (raw.trim().isEmpty) return const <SalaryCustomItem>[];
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return const <SalaryCustomItem>[];
    }
  }
  if (decoded is! List) return const <SalaryCustomItem>[];
  return _normalizeCustomItems(decoded);
}

/// 勾项列表 → 规范 JSON 字符串：去重、丢未知 id、按 [kSalaryItemIds] 排序。
String shownItemsToJson(List<String> items) {
  final set = items.where(kSalaryItemIds.contains).toSet();
  return jsonEncode(<String>[
    for (final id in kSalaryItemIds)
      if (set.contains(id)) id,
  ]);
}

/// 容错解析勾项：接受 JSON 字符串或原生 List；未知 id / 非字符串丢弃并按标准
/// 顺序规范化。空表 = 旧配置（全部显示）。
List<String> shownItemsFromJson(Object? raw) {
  Object? decoded = raw;
  if (raw is String) {
    if (raw.trim().isEmpty) return const <String>[];
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return const <String>[];
    }
  }
  if (decoded is! List) return const <String>[];
  final set = <String>{
    for (final e in decoded)
      if (e is String && kSalaryItemIds.contains(e)) e,
  };
  return <String>[
    for (final id in kSalaryItemIds)
      if (set.contains(id)) id,
  ];
}
