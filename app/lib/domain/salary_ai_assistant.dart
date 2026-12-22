// app/lib/domain/salary_ai_assistant.dart
//
// 「AI 填写助手」的纯逻辑（v0.15.7）：拼提示词、把 AI 的回答解析回 SalaryConfig。
//
// 设计约束：
//   · 纯 Dart、不联网、不读 prefs —— App 只负责把提示词放到剪贴板、把用户粘回来
//     的文字解析成配置；真正的「把工资条发给 AI」由用户自己完成。
//   · **只认提示词里约定的字段键**（见 `../core/l10n.dart` 的 `_salaryAiPromptZh`）。
//     认不出的键、非法的值一律进 `ignored`，绝不悄悄吞掉、也不猜。
//   · 解析结果只是「建议」：由设置页预览（`changes`）后用户点「应用」才会写进
//     表单，保存仍由用户按「保存」完成。
import 'dart:convert';

import '../core/l10n.dart';
import 'salary_config.dart';
import 'salary_model.dart' show formatYuan, parseYuanToCents;

/// 预览里的一行：哪个字段、从什么变成什么（都是已经格式化好的展示文本）。
class SalaryAiChange {
  const SalaryAiChange({
    required this.label,
    required this.oldValue,
    required this.newValue,
  });

  final String label;
  final String oldValue;
  final String newValue;
}

/// AI 回答的解析结果。
class SalaryAiImportResult {
  const SalaryAiImportResult({
    required this.config,
    required this.changes,
    required this.ignored,
  });

  /// 以当前配置为底、叠加 AI 给出的字段之后的新配置。
  final SalaryConfig config;

  /// 与当前配置不同的字段（顺序 = AI 回答里出现的顺序）。
  final List<SalaryAiChange> changes;

  /// 没认出的键或非法的值（给用户看的原文片段）。
  final List<String> ignored;

  bool get hasChanges => changes.isNotEmpty;
}

/// 生成发给 AI 的提示词（跟随当前语言；不含任何用户数字）。
String buildSalaryAiPrompt() => L10n.salaryAiPrompt;

class _Touched {
  _Touched(this.label, this.oldValue);
  final String label;
  final String oldValue;
  String newValue = '';
}

/// 解析 AI 的回复。
///
/// 两种形态都认：
///   1. `key=value` / `key: value` 一行一项（提示词要求的格式；容忍 markdown
///      列表符号、反引号、代码块围栏、全角冒号）；
///   2. 整段 JSON 对象（AI 偶尔会把同样的键写成 JSON）。
///
/// 任何非法值只进 [SalaryAiImportResult.ignored]，不会抛异常。
SalaryAiImportResult parseSalaryAiReply(
  String text, {
  required SalaryConfig base,
}) {
  final entries = _extractEntries(text);
  var cfg = base;
  final touched = <String, _Touched>{};
  final ignored = <String>[];
  final monthAdjust = Map<int, int>.of(base.monthAdjustments);

  void track(String key, String label, String oldText, String newText) {
    final t = touched.putIfAbsent(key, () => _Touched(label, oldText));
    t.newValue = newText;
  }

  String moneyText(int cents) => formatYuan(cents);
  String pctText(int pct) => '$pct%';
  String boolText(bool v) => v ? (L10n.isEn ? 'On' : '开') : (L10n.isEn ? 'Off' : '关');

  bool setIntMoney(String key, String label, int cents) {
    track(key, label, _moneyOf(base, key), moneyText(cents));
    cfg = _copyMoney(cfg, key, cents);
    return true;
  }

  for (final e in entries) {
    final key = e.key;
    final raw = e.value;
    final display = raw is String ? raw : '$raw';
    switch (key) {
      case 'mode':
        final m = _parseMode(raw);
        if (m == null) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salaryModeTitle, _modeName(base.mode), _modeName(m));
          cfg = cfg.copyWith(mode: m);
        }
      case 'basic':
      case 'fixed':
      case 'otherallowance':
      case 'bonus':
      case 'otheradd':
      case 'otherdeduct':
      case 'night':
      case 'hourly':
      case 'daily':
      case 'overtimebasecustom':
      case 'socialbase':
      case 'socialmin':
      case 'socialmax':
      case 'taxspecial':
      case 'taxother':
      case 'annuity':
      case 'taxpriorwithheld':
        final cents = _parseYuan(raw);
        if (cents == null || cents < 0) {
          ignored.add('$key=$display');
          continue;
        }
        final meta = _moneyMeta(key);
        setIntMoney(key, meta.$1, cents);
      case 'monthadjust':
        final parsed = _parseMonthAdjust(raw);
        if (parsed == null) {
          ignored.add('$key=$display');
        } else {
          final k = parsed.$1, v = parsed.$2;
          if (v == 0) {
            monthAdjust.remove(k);
          } else {
            monthAdjust[k] = v;
          }
          final oldText = _adjustText(base.monthAdjustments);
          final newText = _adjustText(monthAdjust);
          if (oldText != newText) {
            final label = L10n.salaryMonthAdjustTitle;
            final t = touched.putIfAbsent(
                'monthadjust', () => _Touched(label, oldText));
            t.newValue = newText;
          }
        }
      case 'nightmode':
        final v = _parseNightMode(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salaryNightModeLabel,
              _nightModeName(base.nightMode), _nightModeName(v));
          cfg = cfg.copyWith(nightMode: v);
        }
      case 'overtimebasemode':
        final v = _parseOtBase(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salaryOvertimeBaseLabel,
              _otBaseName(base.overtimeBaseMode), _otBaseName(v));
          cfg = cfg.copyWith(overtimeBaseMode: v);
        }
      case 'rateworkday':
      case 'raterest':
      case 'rateholiday':
        final v = _parseNum(raw);
        if (v == null || v < 1 || v > 1000) {
          ignored.add('$key=$display');
          continue;
        }
        final pct = v.round();
        if (key == 'rateworkday') {
          track(key, L10n.salaryRateWeekday,
              pctText(base.overtimeWorkdayPercent), pctText(pct));
          cfg = cfg.copyWith(overtimeWorkdayPercent: pct);
        } else if (key == 'raterest') {
          track(key, L10n.salaryRateRest,
              pctText(base.overtimeRestPercent), pctText(pct));
          cfg = cfg.copyWith(overtimeRestPercent: pct);
        } else {
          track(key, L10n.salaryRateHoliday,
              pctText(base.overtimeHolidayPercent), pctText(pct));
          cfg = cfg.copyWith(overtimeHolidayPercent: pct);
        }
      case 'holidaytotalmode':
        final v = _parseBool(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salaryHolidayModeLabel,
              boolText(base.holidayTotalMode), boolText(v));
          cfg = cfg.copyWith(holidayTotalMode: v);
        }
      case 'dailystandardhours':
        final v = _parseNum(raw);
        final mins = v == null ? null : (v * 60).round();
        if (mins == null || mins < 60 || mins > 1440) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salaryDailyStandardLabel,
              _hoursText(base.dailyStandardMinutes), _hoursText(mins));
          cfg = cfg.copyWith(dailyStandardMinutes: mins);
        }
      case 'monthpaiddays':
        final v = _parseNum(raw);
        final centi = v == null ? null : (v * 100).round();
        if (centi == null || centi < 100 || centi > 3100) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salaryMonthPaidDaysLabel,
              _daysText(base.monthPaidDaysCenti), _daysText(centi));
          cfg = cfg.copyWith(monthPaidDaysCenti: centi);
        }
      case 'monthstandardhours':
        final v = _parseNum(raw);
        final mins = v == null ? null : (v * 60).round();
        if (mins == null || mins < 60 || mins > 744 * 60) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salaryMonthlyStandardLabel,
              _hoursText(base.monthlyStandardMinutes), _hoursText(mins));
          cfg = cfg.copyWith(monthlyStandardMinutes: mins);
        }
      case 'monthstandardmode':
        final v = _parseStdMode(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salaryMonthlyStandardModeLabel,
              _stdModeName(base.monthlyStandardMode), _stdModeName(v));
          cfg = cfg.copyWith(monthlyStandardMode: v);
        }
      case 'comprehensive':
        final v = _parseBool(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salaryComprehensive,
              boolText(base.comprehensive), boolText(v));
          cfg = cfg.copyWith(comprehensive: v);
        }
      case 'overtimenextmonth':
        final v = _parseBool(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salaryOvertimeNextMonth,
              boolText(base.overtimeNextMonth), boolText(v));
          cfg = cfg.copyWith(overtimeNextMonth: v);
        }
      case 'breakminutes':
        final v = _parseNum(raw);
        final mins = v?.round();
        if (mins == null || mins < 0 || mins > 720) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salaryBreakMinutesLabel,
              '${base.breakMinutesPerShift}', '$mins');
          cfg = cfg.copyWith(breakMinutesPerShift: mins);
        }
      case 'leaveannual':
      case 'leavepersonal':
      case 'leavesick':
      case 'leaveother':
        final v = _parseNum(raw);
        if (v == null || v < 0 || v > 100) {
          ignored.add('$key=$display');
          continue;
        }
        final pct = v.round();
        if (key == 'leaveannual') {
          track(key, L10n.salaryLeaveAnnual,
              pctText(base.leaveAnnualPercent), pctText(pct));
          cfg = cfg.copyWith(leaveAnnualPercent: pct);
        } else if (key == 'leavepersonal') {
          track(key, L10n.salaryLeavePersonal,
              pctText(base.leavePersonalPercent), pctText(pct));
          cfg = cfg.copyWith(leavePersonalPercent: pct);
        } else if (key == 'leavesick') {
          track(key, L10n.salaryLeaveSick,
              pctText(base.leaveSickPercent), pctText(pct));
          cfg = cfg.copyWith(leaveSickPercent: pct);
        } else {
          track(key, L10n.salaryLeaveOther,
              pctText(base.leaveOtherPercent), pctText(pct));
          cfg = cfg.copyWith(leaveOtherPercent: pct);
        }
      case 'socialenabled':
        final v = _parseBool(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salarySocialEnabled,
              boolText(base.socialEnabled), boolText(v));
          cfg = cfg.copyWith(socialEnabled: v);
        }
      case 'socialbasemode':
        final v = _parseSocialBase(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salarySocialBaseLabel,
              _socialBaseName(base.socialBaseMode), _socialBaseName(v));
          cfg = cfg.copyWith(socialBaseMode: v);
        }
      case 'pension':
      case 'medical':
      case 'unemployment':
      case 'housingfund':
        final v = _parseNum(raw);
        final bp = v == null ? null : (v * 100).round();
        if (bp == null || bp < 0 || bp > 10000) {
          ignored.add('$key=$display');
          continue;
        }
        final pct = _pctText(bp);
        if (key == 'pension') {
          track(key, L10n.salaryPensionLabel, _pctText(base.pensionBp), pct);
          cfg = cfg.copyWith(pensionBp: bp);
        } else if (key == 'medical') {
          track(key, L10n.salaryMedicalLabel, _pctText(base.medicalBp), pct);
          cfg = cfg.copyWith(medicalBp: bp);
        } else if (key == 'unemployment') {
          track(key, L10n.salaryUnemploymentLabel,
              _pctText(base.unemploymentBp), pct);
          cfg = cfg.copyWith(unemploymentBp: bp);
        } else {
          track(key, L10n.salaryHousingFundLabel,
              _pctText(base.housingFundBp), pct);
          cfg = cfg.copyWith(housingFundBp: bp);
        }
      case 'taxenabled':
        final v = _parseBool(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salaryTaxEnabled,
              boolText(base.taxEnabled), boolText(v));
          cfg = cfg.copyWith(taxEnabled: v);
        }
      default:
        ignored.add('$key=$display');
    }
  }

  if (monthAdjustmentsToJson(monthAdjust) !=
      monthAdjustmentsToJson(base.monthAdjustments)) {
    cfg = cfg.copyWith(monthAdjustments: Map<int, int>.unmodifiable(monthAdjust));
  }

  final changes = <SalaryAiChange>[];
  for (final t in touched.values) {
    if (t.oldValue != t.newValue) {
      changes.add(SalaryAiChange(
          label: t.label, oldValue: t.oldValue, newValue: t.newValue));
    }
  }
  return SalaryAiImportResult(
    config: cfg,
    changes: changes,
    ignored: ignored,
  );
}

// ── 解析小件 ────────────────────────────────────────────────────────────────

/// 从回答里抽出键值对（`List<MapEntry<String, dynamic>>`）；顺序保持原文顺序。
List<MapEntry<String, dynamic>> _extractEntries(String text) {
  final cleaned = text.replaceAll('\uFEFF', '').trim();
  if (cleaned.isEmpty) return const [];

  // ① 整段 JSON（或夹在说明文字里的一个 JSON 对象）。
  final jsonEntries = _tryJson(cleaned);
  if (jsonEntries != null && jsonEntries.isNotEmpty) return jsonEntries;

  // ② 一行一项的 key=value / key: value。
  final out = <MapEntry<String, dynamic>>[];
  for (final rawLine in cleaned.split(RegExp(r'\r?\n'))) {
    var line = rawLine.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('```')) continue;
    if (line.startsWith('#')) continue;
    line = line.replaceFirst(RegExp(r'^[-*•+]\s+'), '');
    line = line.trim();
    if (line.isEmpty) continue;
    // 去掉包裹的反引号 / 星号 / 引号。
    line = line.replaceAll('`', '').replaceAll('**', '').trim();
    line = _stripQuotes(line);
    final sep = _firstSeparator(line);
    if (sep == null) continue;
    final key = _normKey(line.substring(0, sep));
    var value = line.substring(sep + 1).trim();
    value = _stripQuotes(value);
    if (key.isEmpty || value.isEmpty) continue;
    out.add(MapEntry<String, dynamic>(key, value));
  }
  return out;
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
    if (key == 'monthadjust' && e.value is Map) {
      for (final m in (e.value as Map).entries) {
        out.add(MapEntry<String, dynamic>(
            'monthadjust', '${m.key}:${m.value}'));
      }
    } else if (key == 'monthadjust' && e.value is List) {
      for (final v in (e.value as List)) {
        out.add(MapEntry<String, dynamic>('monthadjust', '$v'));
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
  if (s.contains('shift') || s.contains('班')) return NightAllowanceMode.perShift;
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

/// `2026-11:80` / `2026-11 = -40` / `2026-11 80元` → (202611, 分)。
(int, int)? _parseMonthAdjust(Object? raw) {
  if (raw is Map) {
    // JSON 里可能写成 {"month":"2026-11","amount":80}，少见但顺手兜住。
    final m = '${raw['month'] ?? ''}';
    final a = raw['amount'];
    if (m.isEmpty || a == null) return null;
    return _parseMonthAdjust('$m:$a');
  }
  final s = _parseText(raw);
  if (s == null) return null;
  final m = RegExp(
          r'^(\d{4})[-/.](\d{1,2})\s*[:=＝：]?\s*([-+]?)\s*[¥￥]?\s*([\d,]+(?:\.\d+)?)\s*元?$')
      .firstMatch(s);
  if (m == null) return null;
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

String _moneyOf(SalaryConfig c, String key) => formatYuan(switch (key) {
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
      _ => 0,
    });

(String, int) _moneyMeta(String key) => switch (key) {
      'basic' => (L10n.salaryBasicSalary, 0),
      'fixed' => (L10n.salaryFixedAllowance, 0),
      'otherallowance' => (L10n.salaryOtherAllowance, 0),
      'bonus' => (L10n.salaryBonusLabel, 0),
      'otheradd' => (L10n.salaryOtherAdd, 0),
      'otherdeduct' => (L10n.salaryOtherDeduct, 0),
      'night' => (
          L10n.salaryNightAmountShift,
          0
        ),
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
      _ => c,
    };

String _modeName(SalaryPayMode m) => switch (m) {
      SalaryPayMode.monthly => L10n.salaryModeMonthly,
      SalaryPayMode.hourly => L10n.salaryModeHourly,
      SalaryPayMode.daily => L10n.salaryModeDaily,
      SalaryPayMode.piece => L10n.salaryModePiece,
    };

String _nightModeName(NightAllowanceMode m) =>
    m == NightAllowanceMode.perHour ? L10n.salaryNightPerHour : L10n.salaryNightPerShift;

String _otBaseName(OvertimeBaseMode m) => switch (m) {
      OvertimeBaseMode.basic => L10n.salaryOvertimeBaseBasic,
      OvertimeBaseMode.basicPlusFixed => L10n.salaryOvertimeBasePlus,
      OvertimeBaseMode.custom => L10n.salaryOvertimeBaseCustom,
    };

String _socialBaseName(SocialBaseMode m) =>
    m == SocialBaseMode.manual ? L10n.salarySocialBaseManual : L10n.salarySocialBaseGross;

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
