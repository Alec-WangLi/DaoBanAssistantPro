// app/lib/domain/piece_work.dart
//
// 计件工资的值类型：工序表（名称 + 单价）与逐日件数记录。纯 Dart，可直接单测。
//
// 为什么单独两张表而不是塞进 `ShiftDayExtras`：那张表一天一条、按方案记、分钟
// 数是主键的一部分；计件要「一天多条不同工序」且要能改单价后历史不跟着漂（单价
// 存在工序上，快照存在记录里 —— 见 `PieceEntry.unitPriceCents`）。

/// 一个工序：名称 + 单价（分/件）。`id` 为 null 表示还没落库。
class PieceProcess {
  const PieceProcess({
    this.id,
    required this.name,
    required this.unitPriceCents,
    this.order = 0,
  });

  final int? id;
  final String name;
  final int unitPriceCents;

  /// 选择条里的顺序。
  final int order;

  PieceProcess copyWith({int? id, String? name, int? unitPriceCents, int? order}) =>
      PieceProcess(
        id: id ?? this.id,
        name: name ?? this.name,
        unitPriceCents: unitPriceCents ?? this.unitPriceCents,
        order: order ?? this.order,
      );

  @override
  bool operator ==(Object other) =>
      other is PieceProcess &&
      other.id == id &&
      other.name == name &&
      other.unitPriceCents == unitPriceCents &&
      other.order == order;

  @override
  int get hashCode => Object.hash(id, name, unitPriceCents, order);

  @override
  String toString() => 'PieceProcess($id, $name, $unitPriceCents)';
}

/// 「某天、某工序、多少件」一条计件记录。
///
/// [processName] / [unitPriceCents] 是**写入时的快照**：用户以后改工序名或单价，
/// 历史记录仍按当时的价格算（与 `DayExtra.leaveKind` 存键不存外键是同一思路）。
class PieceEntry {
  const PieceEntry({
    this.id,
    this.processId,
    required this.day,
    required this.processName,
    required this.unitPriceCents,
    required this.count,
    this.note,
  });

  final int? id;

  /// 指向工序行；工序被删后这里可以是孤儿 id，展示用 [processName]。
  final int? processId;

  /// 自 epoch 的天数（`dayNumber` 口径）。
  final int day;

  final String processName;
  final int unitPriceCents;
  final int count;
  final String? note;

  /// 这一条的钱（分）。
  int get amountCents => unitPriceCents * count;

  /// 记录日期（UTC 纯日期，供弹层 / 列表回显）。
  DateTime get dayToDate => DateTime.fromMillisecondsSinceEpoch(
      day * Duration.millisecondsPerDay,
      isUtc: true);

  PieceEntry copyWith({int? count, String? note, bool clearNote = false}) =>
      PieceEntry(
        id: id,
        processId: processId,
        day: day,
        processName: processName,
        unitPriceCents: unitPriceCents,
        count: count ?? this.count,
        note: clearNote ? null : (note ?? this.note),
      );

  @override
  bool operator ==(Object other) =>
      other is PieceEntry &&
      other.id == id &&
      other.processId == processId &&
      other.day == day &&
      other.processName == processName &&
      other.unitPriceCents == unitPriceCents &&
      other.count == count &&
      other.note == note;

  @override
  int get hashCode => Object.hash(
      id, processId, day, processName, unitPriceCents, count, note);

  @override
  String toString() => 'PieceEntry($day, $processName, $count × $unitPriceCents)';
}
