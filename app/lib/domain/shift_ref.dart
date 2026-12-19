// app/lib/domain/shift_ref.dart
//
// 「按班次」规则（自定义闹钟 / 重复待办）里的班次引用。
//
// 叠加排班表上线后，同一天可以同时有两套方案、各自都有一个叫「夜班」的班次。
// 旧规则只存班次名字，按名字匹配会同时命中两层；新规则把方案 id 也放进引用里，
// 精确限定「方案 · 班次」。
//
// 兼容：旧数据里已经存下的纯班次名（字符串）仍是**旧口径** —— 按同名匹配所有
// 轨道，不强制迁移（迁移会把「换表后同名班次继续生效」的旧承诺改成只认旧方案）；
// 用户重新在界面上选一次，就会得到带方案 id 的限定引用。
//
// 引用键在内存里是一个字符串：`\u001f<scheduleId>\u001f< Uri 编码后的班次名 >`。
// 用控制字符作分隔，用户可输入的班次名不可能撞上；JSON 编解码仍然走
// `decodeShiftNames` / `encodeShiftNames`（数组里还是字符串，存储格式不变）。
import 'shift_rotation.dart';

/// 限定引用的分隔符（Unicode Unit Separator）。
const String kShiftRefMarker = '\u001f';

/// 构造「方案 · 班次」限定引用键；[name] 去首尾空白并按 URI 编码。
String shiftRefKey(int scheduleId, String name) =>
    '$kShiftRefMarker$scheduleId$kShiftRefMarker'
    '${Uri.encodeComponent(name.trim())}';

/// 是不是带方案 id 的限定引用。旧纯名字、坏数据都返回 false。
bool isQualifiedShiftRef(String raw) {
  if (!raw.startsWith(kShiftRefMarker)) return false;
  final parts = raw.split(kShiftRefMarker);
  return parts.length == 3 && int.tryParse(parts[1]) != null;
}

/// 限定引用里的方案 id；旧纯名字 / 坏数据返回 null。
int? shiftRefScheduleId(String raw) {
  if (!isQualifiedShiftRef(raw)) return null;
  return int.tryParse(raw.split(kShiftRefMarker)[1]);
}

/// 引用对应的班次名；坏数据原样返回（不抛）。
String shiftRefName(String raw) {
  if (!isQualifiedShiftRef(raw)) return raw;
  final encoded = raw.split(kShiftRefMarker)[2];
  try {
    return Uri.decodeComponent(encoded);
  } catch (_) {
    return encoded;
  }
}

/// 一个引用键是否命中某个班次（给定班次名与所属方案 id）。
///
/// 旧纯名字（没有方案 id）按同名匹配所有层；限定引用必须方案 id 与名字都相等。
/// [scheduleId] 为 null（老调用点只有 `ShiftClass`、不知道方案）时，限定引用
/// 一律不命中 —— 宁可漏报也不要错报到另一套方案上。
bool shiftRefMatches(String key, {required String name, int? scheduleId}) {
  if (shiftRefName(key) != name) return false;
  final refScheduleId = shiftRefScheduleId(key);
  if (refScheduleId == null) return true;
  return refScheduleId == scheduleId;
}

/// 一条可选班次（带所属方案上下文），给选择器展示「方案 · 班次」并产出限定键。
class ShiftChoice {
  const ShiftChoice({
    required this.scheduleId,
    required this.scheduleName,
    required this.shift,
  });

  /// 没有方案上下文的测试 / 旧调用点：引用退回纯班次名。
  ShiftChoice.fromClass(this.shift)
      : scheduleId = null,
        scheduleName = '';

  final int? scheduleId;
  final String scheduleName;
  final ShiftClass shift;

  /// 选中后写进规则里的引用键。
  String get refKey =>
      scheduleId == null ? shift.name : shiftRefKey(scheduleId!, shift.name);

  /// 选择器 chip 上的显示名：能区分同名班次时带方案名。
  String get label => scheduleId == null || scheduleName.isEmpty
      ? shift.name
      : '$scheduleName · ${shift.name}';
}

bool _choiceMatchesRef(String key, List<ShiftChoice> choices) {
  final sid = shiftRefScheduleId(key);
  final name = shiftRefName(key);
  if (sid == null) {
    return choices.any((c) => c.shift.name == name);
  }
  return choices.any((c) => c.refKey == key);
}

/// 选中的引用里，当前排班链上已经找不到的那些（用于列表 / 弹窗的红字提示）。
List<String> shiftRefsMissing(
    Iterable<String> keys, List<ShiftChoice> choices) {
  final missing = <String>[];
  for (final key in keys) {
    if (_choiceMatchesRef(key, choices)) continue;
    final sid = shiftRefScheduleId(key);
    final label = shiftRefName(key);
    missing.add(sid == null ? label : '$label (#$sid)');
  }
  return missing;
}

/// 把选中引用转为规则文案里的班次名（旧 `everyShift` 只认名字）。
List<String> shiftRefNames(Iterable<String> keys) =>
    [for (final k in keys) shiftRefName(k)];
