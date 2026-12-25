// app/lib/domain/salary_ai_parsing.dart
//
// `salary_ai_assistant.dart` 的 part：答案提取（字段行 / 说明 / 无效行）、
// 值解析（金额 / 数值 / 布尔 / 枚举 / 按月补发）与展示文本。
// 拆 part 是为了守住 E14 的单文件 800 行上限（纯函数，和主文件同一个库）。
part of 'salary_ai_assistant.dart';

class _Extracted {
  _Extracted(this.entries, this.notes, this.invalid);
  final List<MapEntry<String, dynamic>> entries;
  final List<String> notes;
  final List<String> invalid;
}

/// 从回答里抽出字段键值对、说明行与无效行；顺序保持原文顺序。
///
/// 分类规则：
///   · 英文键（`[A-Za-z][A-Za-z0-9_\- ]*`）一律当字段候选（未知键由调用方进
///     `ignored`，方便发现拼写错误）；
///   · 中文键里，说明 / 假设 / 备注等长句进 `notes`（不再冒充「无效值」）；
///     像「基本工资：4610」这种短中文键进 `invalid`，提醒用户改用英文键；
///   · 没有分隔符的整行文字进 `notes`；围栏、标题、表格分隔线跳过。
_Extracted _extractEntries(String text) {
  final cleaned = text.replaceAll('\uFEFF', '').trim();
  if (cleaned.isEmpty) {
    return _Extracted(const [], const [], const []);
  }

  // ① 整段 JSON（或夹在说明文字里的一个 JSON 对象）。
  final jsonEntries = _tryJson(cleaned);
  if (jsonEntries != null && jsonEntries.isNotEmpty) {
    return _Extracted(jsonEntries, const [], const []);
  }

  // ② 一行一项的 key=value / key: value，以及说明段落。
  final out = <MapEntry<String, dynamic>>[];
  final notes = <String>[];
  final invalid = <String>[];
  final asciiKey = RegExp(r'^[A-Za-z][A-Za-z0-9_\- ]*$');
  final tableRule = RegExp(r'^\|?[\s:\-|]+\|?$');
  for (final rawLine in cleaned.split(RegExp(r'\r?\n'))) {
    var line = rawLine.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('```')) continue;
    if (line.startsWith('#')) continue;
    if (tableRule.hasMatch(line) && line.contains('-')) continue;
    line = line.replaceFirst(RegExp(r'^[-*•+]\s+'), '').trim();
    if (line.isEmpty) continue;
    // 去掉包裹的反引号 / 星号。
    line = line.replaceAll('`', '').replaceAll('**', '').trim();
    line = _stripQuotes(line);
    if (line.isEmpty) continue;

    final sep = _firstSeparator(line);
    if (sep == null) {
      notes.add(line);
      continue;
    }
    final rawKey = _stripQuotes(line.substring(0, sep));
    var value = line.substring(sep + 1).trim();
    value = _stripQuotes(value);
    if (rawKey.isEmpty) continue;
    if (asciiKey.hasMatch(rawKey)) {
      final key = _normKey(rawKey);
      if (key.isEmpty || value.isEmpty) continue;
      out.add(MapEntry<String, dynamic>(key, value));
      continue;
    }
    // 非英文键：长句 / 带说明标记的当作 AI 的说明，短的当无效字段行。
    if (_looksLikeProse(rawKey, value)) {
      notes.add(line);
    } else {
      invalid.add('$rawKey=$value');
    }
  }
  return _Extracted(out, notes, invalid);
}

bool _looksLikeProse(String rawKey, String value) {
  final k = rawKey.trim();
  if (k.isEmpty) return true;
  const markers = [
    '假设', '说明', '备注', '注意', '理由', '结论', '解释', '依据', //
    '计算', '自查', '无法', '未能', '未输出', '省略', '需要', '提示',
  ];
  for (final m in markers) {
    if (k.startsWith(m)) return true;
  }
  if (k.length > 10) return true;
  if (value.length > 40) return true;
  if (RegExp(r'[；。]').hasMatch(value)) return true;
  if (value.contains('，') && value.length > 20) return true;
  if (RegExp(r'[（(）)\[\]【】]').hasMatch(k)) return true;
  return false;
}

String _stripQuotes(String s) {
  var t = s.trim();
  if (t.length >= 2) {
    final a = t[0], b = t[t.length - 1];
    if ((a == '"' && b == '"') || (a == "'" && b == "'")) {
      t = t.substring(1, t.length - 1).trim();
    }
  }
  return t;
}

int? _firstSeparator(String line) {
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (c == '=' || c == ':' || c == '：' || c == '＝') return i;
  }
  return null;
}

String _normKey(String raw) => raw
    .trim()
    .toLowerCase()
    .replaceAll(RegExp(r'[\s\-_]+'), '');

List<MapEntry<String, dynamic>>? _tryJson(String text) {
  final start = text.indexOf('{');
  final end = text.lastIndexOf('}');
  if (start < 0 || end <= start) return null;
  Object? decoded;
  try {
    decoded = jsonDecode(text.substring(start, end + 1));
  } catch (_) {
    return null;
  }
  if (decoded is! Map) return null;
  final out = <MapEntry<String, dynamic>>[];
  for (final e in decoded.entries) {
    final key = _normKey('${e.key}');
    if (key.isEmpty) continue;
    if (key == 'monthadjust' &&
        (e.value is Map || e.value is List)) {
      if (e.value is Map) {
        for (final m in (e.value as Map).entries) {
          out.add(MapEntry<String, dynamic>(key, '${m.key}:${m.value}'));
        }
      } else {
        for (final v in (e.value as List)) {
          out.add(MapEntry<String, dynamic>(key, '$v'));
        }
      }
    } else if ((key == 'monthlybonus' || key == 'yearendbonus') &&
        e.value is Map) {
      // JSON 里的 {"2026-11": 800} 拆成按月多行。
      for (final m in (e.value as Map).entries) {
        out.add(MapEntry<String, dynamic>(key, '${m.key}:${m.value}'));
      }
    } else if ((key == 'monthlybonus' || key == 'yearendbonus') &&
        e.value is List) {
      for (final v in (e.value as List)) {
        out.add(MapEntry<String, dynamic>(key, '$v'));
      }
    } else {
      out.add(MapEntry<String, dynamic>(key, e.value));
    }
  }
  return out;
}

String? _parseText(Object? raw) {
  if (raw == null) return null;
  final s = '$raw'.trim();
  return s.isEmpty ? null : s;
}

int? _parseYuan(Object? raw) {
  if (raw is int) return raw * 100;
  if (raw is double) return (raw * 100).round();
  final s = _parseText(raw);
  if (s == null) return null;
  var t = s
      .replaceAll(',', '')
      .replaceAll('¥', '')
      .replaceAll('￥', '')
      .replaceAll('元', '')
      .replaceAll('/小时', '')
      .replaceAll('/时', '')
      .replaceAll('/天', '')
      .replaceAll('/日', '')
      .replaceAll('/班', '')
      .replaceAll('/月', '')
      .replaceAll('/件', '')
      .replaceAll(' ', '');
  if (t.startsWith('+')) t = t.substring(1);
  return parseYuanToCents(t);
}

double? _parseNum(Object? raw) {
  if (raw is num) return raw.toDouble();
  final s = _parseText(raw);
  if (s == null) return null;
  final t = s
      .replaceAll('%', '')
      .replaceAll(',', '')
      .replaceAll('小时', '')
      .replaceAll('h', '')
      .replaceAll('天', '')
      .replaceAll('日', '')
      .replaceAll(' ', '')
      .trim();
  final v = double.tryParse(t);
  if (v == null || v.isNaN || v.isInfinite || v < 0) return null;
  return v;
}

bool? _parseBool(Object? raw) {
  if (raw is bool) return raw;
  final s = _parseText(raw)?.toLowerCase();
  if (s == null) return null;
  switch (s) {
    case 'true':
    case 'yes':
    case '1':
    case 'on':
    case '是':
    case '开':
    case '打开':
      return true;
    case 'false':
    case 'no':
    case '0':
    case 'off':
    case '否':
    case '关':
    case '关闭':
      return false;
  }
  return null;
}

SalaryPayMode? _parseMode(Object? raw) {
  final s = _parseText(raw)?.toLowerCase();
  if (s == null) return null;
  for (final m in SalaryPayMode.values) {
    if (m.name == s) return m;
  }
  if (s.contains('月薪')) return SalaryPayMode.monthly;
  if (s.contains('时薪')) return SalaryPayMode.hourly;
  if (s.contains('日薪')) return SalaryPayMode.daily;
  if (s.contains('计件')) return SalaryPayMode.piece;
  if (s.contains('month')) return SalaryPayMode.monthly;
  if (s.contains('hour')) return SalaryPayMode.hourly;
  if (s.contains('daily') || s.contains('day')) return SalaryPayMode.daily;
  if (s.contains('piece')) return SalaryPayMode.piece;
  return null;
}

NightAllowanceMode? _parseNightMode(Object? raw) {
  final s = _parseText(raw)?.toLowerCase();
  if (s == null) return null;
  if (s.contains('hour') || s.contains('小时') || s.contains('时')) {
    return NightAllowanceMode.perHour;
  }
  if (s.contains('shift') || s.contains('班')) {
    return NightAllowanceMode.perShift;
  }
  return null;
}

OvertimeBaseMode? _parseOtBase(Object? raw) {
  final s = _parseText(raw)?.toLowerCase();
  if (s == null) return null;
  for (final m in OvertimeBaseMode.values) {
    if (m.name.toLowerCase() == s) return m;
  }
  if (s.contains('plus') || s.contains('固定') || s.contains('basic+')) {
    return OvertimeBaseMode.basicPlusFixed;
  }
  if (s.contains('custom') || s.contains('自定义') || s.contains('手填')) {
    return OvertimeBaseMode.custom;
  }
  if (s.contains('basic') || s.contains('基本')) {
    return OvertimeBaseMode.basic;
  }
  return null;
}

SocialBaseMode? _parseSocialBase(Object? raw) {
  final s = _parseText(raw)?.toLowerCase();
  if (s == null) return null;
  if (s == 'manual' || s.contains('手动') || s.contains('手填')) {
    return SocialBaseMode.manual;
  }
  if (s == 'gross' || s.contains('应发')) return SocialBaseMode.gross;
  return null;
}

MonthlyStandardMode? _parseStdMode(Object? raw) {
  final s = _parseText(raw)?.toLowerCase();
  if (s == null) return null;
  for (final m in MonthlyStandardMode.values) {
    if (m.name.toLowerCase() == s) return m;
  }
  if (s.contains('workday') || s.contains('法定') || s.contains('当月')) {
    return MonthlyStandardMode.statutoryWorkdays;
  }
  if (s.contains('fixed') || s.contains('固定') || s.contains('手填')) {
    return MonthlyStandardMode.fixed;
  }
  return null;
}

String? _parseTemplateId(Object? raw) {
  final s = _parseText(raw);
  if (s == null) return null;
  final t = s.trim().toLowerCase();
  if (kSalaryTemplateIds.contains(t)) return t;
  if (s.contains('标准月薪')) return 'standard';
  // 「综合工时」要先于「计时」判：「综合工时（按计时算）」这类短语属于综合工时。
  if (s.contains('综合工时')) return 'comprehensive';
  if (s.contains('工厂计时') || s.contains('计时')) return 'timed';
  if (s.contains('绩效')) return 'performance';
  return null;
}

SalaryEmploymentType? _parseEmploymentType(Object? raw) {
  final s = _parseText(raw);
  if (s == null) return null;
  final t = s.trim().toLowerCase();
  for (final m in SalaryEmploymentType.values) {
    if (m.name.toLowerCase() == t) return m;
  }
  final n = t.replaceAll(RegExp(r'[\s\-_]+'), '');
  if (n == 'parttime' || s.contains('非全日制')) {
    return SalaryEmploymentType.partTime;
  }
  if (n == 'dispatch' || s.contains('劳务派遣') || s.contains('派遣')) {
    return SalaryEmploymentType.dispatch;
  }
  if (n == 'gig' ||
      s.contains('零工') ||
      s.contains('日结') ||
      s.contains('劳务关系')) {
    return SalaryEmploymentType.gig;
  }
  if (s.contains('未指定') || t == '无') return SalaryEmploymentType.none;
  return null;
}

YearEndBonusTaxMode? _parseYearEndTaxMode(Object? raw) {
  final s = _parseText(raw);
  if (s == null) return null;
  final t = s.trim().toLowerCase();
  if (t == 'separate' || s.contains('单独')) return YearEndBonusTaxMode.separate;
  if (t == 'combined' || s.contains('并入') || s.contains('综合所得')) {
    return YearEndBonusTaxMode.combined;
  }
  return null;
}

SalaryIncomeTaxMode? _parseTaxMode(Object? raw) {
  final s = _parseText(raw);
  if (s == null) return null;
  final t = s.trim().toLowerCase();
  if (t == 'labor' || s.contains('劳务')) return SalaryIncomeTaxMode.labor;
  if (t == 'wage' ||
      t == 'salary' ||
      s.contains('工资薪金') ||
      s.contains('薪金') ||
      s.contains('累计预扣')) {
    return SalaryIncomeTaxMode.wage;
  }
  return null;
}

/// 把 JSON 原生 List 或字符串里的 JSON 数组统一成 `List<Object?>`；不是数组返回 null。
List<Object?>? _asJsonList(Object? raw) {
  if (raw is List) return List<Object?>.from(raw);
  final s = _parseText(raw);
  if (s == null) return null;
  try {
    final decoded = jsonDecode(s);
    return decoded is List ? List<Object?>.from(decoded) : null;
  } catch (_) {
    return null;
  }
}

/// shownItems：JSON 数组（`["fixed","bonus"]`）或逗号 / 顿号 / 空白分隔的 id 列表。
/// 出现任何不在 [kSalaryItemIds] 里的 id / 非字符串元素整行判非法返回 null。
List<String>? _parseShownItems(Object? raw) {
  List<Object?>? list;
  if (raw is List) {
    list = List<Object?>.from(raw);
  } else {
    final s = _parseText(raw);
    if (s == null) return null;
    if (s.trimLeft().startsWith('[')) {
      list = _asJsonList(s);
      if (list == null) return null;
    } else {
      list = s
          .split(RegExp(r'[,，、;；\s]+'))
          .map((e) => _stripQuotes(e).trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
  }
  final ids = <String>[];
  for (final e in list) {
    if (e is! String) return null;
    final id = e.trim();
    if (!kSalaryItemIds.contains(id)) return null;
    ids.add(id);
  }
  return shownItemsFromJson(ids);
}

/// 自定义加减项：JSON 数组，元素为对象 `{label, amount}`（元）或配置原生
/// `{label, amountCents}`（分）；`name` 可作 `label` 的别名，`id` 可选。
/// 名称缺失 / 金额非正 / 非对象 / 超过上限整行判非法返回 null。
List<SalaryCustomItem>? _parseCustomItems(Object? raw) {
  final list = _asJsonList(raw);
  if (list == null) return null;
  final out = <SalaryCustomItem>[];
  for (final e in list) {
    if (e is! Map) return null;
    final rawLabel = e['label'] ?? e['name'];
    if (rawLabel is! String || rawLabel.trim().isEmpty) return null;
    int? cents;
    if (e.containsKey('amountCents')) {
      final v = e['amountCents'];
      if (v is num && v.isFinite) {
        cents = v.round();
      } else if (v is String) {
        final n = double.tryParse(v.trim());
        if (n != null && n.isFinite) cents = n.round();
      }
    } else if (e.containsKey('amount')) {
      cents = _parseYuan(e['amount']);
    }
    if (cents == null || cents <= 0 || cents > kMaxSalaryCustomItemCents) {
      return null;
    }
    final rawId = e['id'];
    out.add(SalaryCustomItem(
      id: rawId is String ? rawId.trim() : '',
      label: rawLabel.trim(),
      amountCents: cents,
    ));
  }
  if (out.length > kMaxSalaryCustomItems) return null;
  return normalizeSalaryCustomItems(out);
}

/// `2026-11:80` / `2026-11 = -40` / `2026-11 80元` → (202611, 分)。
/// [allowNegative] 为 false 时负数（含 `-0`）视为非法返回 null。
(int, int)? _parseMonthAdjust(Object? raw, {bool allowNegative = true}) {
  if (raw is Map) {
    // JSON 里可能写成 {"month":"2026-11","amount":80}，少见但顺手兜住。
    final m = '${raw['month'] ?? ''}';
    final a = raw['amount'];
    if (m.isEmpty || a == null) return null;
    return _parseMonthAdjust('$m:$a', allowNegative: allowNegative);
  }
  final s = _parseText(raw);
  if (s == null) return null;
  final m = RegExp(
          r'^(\d{4})[-/.](\d{1,2})\s*[:=＝：]?\s*([-+]?)\s*[¥￥]?\s*([\d,]+(?:\.\d+)?)\s*元?$')
      .firstMatch(s);
  if (m == null) return null;
  if (!allowNegative && m.group(3) == '-') return null;
  final y = int.parse(m.group(1)!);
  final mo = int.parse(m.group(2)!);
  if (y < 2000 || y > 2100 || mo < 1 || mo > 12) return null;
  final cents = _parseYuan(m.group(4)!);
  if (cents == null) return null;
  final signed = m.group(3) == '-' ? -cents : cents;
  if (signed.abs() > 9999999999) return null;
  return (y * 100 + mo, signed);
}

// ── 展示文本 / 回写 ─────────────────────────────────────────────────────────

String _boolText(bool v) =>
    v ? (L10n.isEn ? 'On' : '开') : (L10n.isEn ? 'Off' : '关');

/// 按月补发 / 补扣的展示文本：`2026-11 +¥80、2026-12 -¥40`，空表给 `—`。
String _adjustText(Map<int, int> m) {
  if (m.isEmpty) return '—';
  final keys = m.keys.toList()..sort();
  final parts = <String>[];
  for (final k in keys) {
    final v = m[k]!;
    if (v == 0) continue;
    final y = k ~/ 100, mo = k % 100;
    final sign = v > 0 ? '+' : '-';
    parts.add('$y-${mo.toString().padLeft(2, '0')} $sign'
        '${formatYuan(v.abs())}');
  }
  return parts.isEmpty ? '—' : parts.join(L10n.isEn ? ', ' : '、');
}

/// 按月奖金覆盖 / 年终奖的展示文本：`2026-11 ¥800、2026-12 ¥0`，空表给 `—`。
String _monthBonusText(Map<int, int> m, {required bool showZero}) {
  if (m.isEmpty) return '—';
  final keys = m.keys.toList()..sort();
  final parts = <String>[];
  for (final k in keys) {
    final v = m[k]!;
    if (v == 0 && !showZero) continue;
    final y = k ~/ 100, mo = k % 100;
    parts.add('$y-${mo.toString().padLeft(2, '0')} ${formatYuan(v)}');
  }
  return parts.isEmpty ? '—' : parts.join(L10n.isEn ? ', ' : '、');
}

String _shownItemsText(List<String> items) {
  if (items.isEmpty) return L10n.salaryAiShownAll;
  return items.map(L10n.salaryItemLabel).join(L10n.isEn ? ', ' : '、');
}

String _customItemsText(List<SalaryCustomItem> items) {
  if (items.isEmpty) return '—';
  return items
      .map((e) => '${e.label} ${formatYuan(e.amountCents)}')
      .join(L10n.isEn ? ', ' : '、');
}

String _yearEndTaxName(YearEndBonusTaxMode m) =>
    m == YearEndBonusTaxMode.separate
        ? L10n.salaryYearEndTaxSeparate
        : L10n.salaryYearEndTaxCombined;

String _taxModeName(SalaryIncomeTaxMode m) =>
    m == SalaryIncomeTaxMode.labor
        ? L10n.salaryTaxModeLabor
        : L10n.salaryTaxModeWage;

int _moneyCentsOf(SalaryConfig c, String key) => switch (key) {
      'basic' => c.basicCents,
      'fixed' => c.fixedCents,
      'otherallowance' => c.otherAllowanceCents,
      'bonus' => c.bonusCents,
      'otheradd' => c.otherAddCents,
      'otherdeduct' => c.otherDeductCents,
      'night' => c.nightAllowanceCents,
      'hourly' => c.hourlyRateCents,
      'daily' => c.dailyRateCents,
      'overtimebasecustom' => c.overtimeBaseCustomCents,
      'socialbase' => c.socialBaseManualCents,
      'socialmin' => c.socialBaseMinCents,
      'socialmax' => c.socialBaseMaxCents,
      'taxspecial' => c.taxSpecialMonthlyCents,
      'taxother' => c.taxOtherMonthlyCents,
      'annuity' => c.annuityCents,
      'taxpriorwithheld' => c.taxPriorWithheldCents,
      'housingbase' => c.housingBaseManualCents,
      'housingmin' => c.housingBaseMinCents,
      'housingmax' => c.housingBaseMaxCents,
      _ => 0,
    };

String _moneyOf(SalaryConfig c, String key) =>
    formatYuan(_moneyCentsOf(c, key));

(String, int) _moneyMeta(String key) => switch (key) {
      'basic' => (L10n.salaryBasicSalary, 0),
      'fixed' => (L10n.salaryFixedAllowance, 0),
      'otherallowance' => (L10n.salaryOtherAllowance, 0),
      'bonus' => (L10n.salaryBonusLabel, 0),
      'otheradd' => (L10n.salaryOtherAdd, 0),
      'otherdeduct' => (L10n.salaryOtherDeduct, 0),
      'night' => (L10n.salaryNightAmountShift, 0),
      'hourly' => (L10n.salaryHourlyRateLabel, 0),
      'daily' => (L10n.salaryDailyRateLabel, 0),
      'overtimebasecustom' => (L10n.salaryOvertimeBaseCustomLabel, 0),
      'socialbase' => (L10n.salarySocialBaseManualLabel, 0),
      'socialmin' => (L10n.salarySocialMinLabel, 0),
      'socialmax' => (L10n.salarySocialMaxLabel, 0),
      'taxspecial' => (L10n.salaryTaxSpecialLabel, 0),
      'taxother' => (L10n.salaryTaxOtherLabel, 0),
      'annuity' => (L10n.salaryAnnuityLabel, 0),
      'taxpriorwithheld' => (L10n.salaryTaxPriorLabel, 0),
      'housingbase' => (L10n.salaryHousingBaseManualLabel, 0),
      'housingmin' => (L10n.salaryHousingBaseMinLabel, 0),
      'housingmax' => (L10n.salaryHousingBaseMaxLabel, 0),
      _ => ('', 0),
    };

SalaryConfig _copyMoney(SalaryConfig c, String key, int cents) =>
    switch (key) {
      'basic' => c.copyWith(basicCents: cents),
      'fixed' => c.copyWith(fixedCents: cents),
      'otherallowance' => c.copyWith(otherAllowanceCents: cents),
      'bonus' => c.copyWith(bonusCents: cents),
      'otheradd' => c.copyWith(otherAddCents: cents),
      'otherdeduct' => c.copyWith(otherDeductCents: cents),
      'night' => c.copyWith(nightAllowanceCents: cents),
      'hourly' => c.copyWith(hourlyRateCents: cents),
      'daily' => c.copyWith(dailyRateCents: cents),
      'overtimebasecustom' => c.copyWith(overtimeBaseCustomCents: cents),
      'socialbase' => c.copyWith(socialBaseManualCents: cents),
      'socialmin' => c.copyWith(socialBaseMinCents: cents),
      'socialmax' => c.copyWith(socialBaseMaxCents: cents),
      'taxspecial' => c.copyWith(taxSpecialMonthlyCents: cents),
      'taxother' => c.copyWith(taxOtherMonthlyCents: cents),
      'annuity' => c.copyWith(annuityCents: cents),
      'taxpriorwithheld' => c.copyWith(taxPriorWithheldCents: cents),
      'housingbase' => c.copyWith(housingBaseManualCents: cents),
      'housingmin' => c.copyWith(housingBaseMinCents: cents),
      'housingmax' => c.copyWith(housingBaseMaxCents: cents),
      _ => c,
    };

String _modeName(SalaryPayMode m) => switch (m) {
      SalaryPayMode.monthly => L10n.salaryModeMonthly,
      SalaryPayMode.hourly => L10n.salaryModeHourly,
      SalaryPayMode.daily => L10n.salaryModeDaily,
      SalaryPayMode.piece => L10n.salaryModePiece,
    };

String _nightModeName(NightAllowanceMode m) =>
    m == NightAllowanceMode.perHour
        ? L10n.salaryNightPerHour
        : L10n.salaryNightPerShift;

String _otBaseName(OvertimeBaseMode m) => switch (m) {
      OvertimeBaseMode.basic => L10n.salaryOvertimeBaseBasic,
      OvertimeBaseMode.basicPlusFixed => L10n.salaryOvertimeBasePlus,
      OvertimeBaseMode.custom => L10n.salaryOvertimeBaseCustom,
    };

String _socialBaseName(SocialBaseMode m) =>
    m == SocialBaseMode.manual
        ? L10n.salarySocialBaseManual
        : L10n.salarySocialBaseGross;

String _stdModeName(MonthlyStandardMode m) =>
    m == MonthlyStandardMode.statutoryWorkdays
        ? L10n.salaryMonthlyStandardWorkdays
        : L10n.salaryMonthlyStandardFixed;

String _pctText(int bp) {
  final v = bp / 100;
  final s = v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(2);
  return '$s%';
}

String _hoursText(int minutes) {
  final v = minutes / 60;
  final s = v == v.roundToDouble()
      ? v.round().toString()
      : v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
  return '${s.replaceFirst(RegExp(r'\.$'), '')}${L10n.salaryUnitHour}';
}

String _daysText(int centi) {
  final v = centi / 100;
  final s = v == v.roundToDouble()
      ? v.round().toString()
      : v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
  return '${s.replaceFirst(RegExp(r'\.$'), '')}${L10n.salaryUnitDay}';
}
