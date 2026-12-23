// app/test/widget_work_card_guard_test.dart
//
// 「工作 / 工时 / 发薪 / 预计工资」那一块的护栏。
//
// v0.15.14 时这里守的是第 4 张 4×2「工资 / 工时」卡；桌面小组件整改批次 2
// （2026-12-23）把 4×2 并入今日卡（同批 4×3 → 4×4）并下线 4×2（WorkWidgetProvider 不再注册，
// 旧文件与 workCard 死代码保留待主会话清理），护栏整体改守今日卡里的新块。
// 文件名保留（主会话以后可重命名）。
//
// Kotlin 在这个仓库里没有可跑的测试目标，所以与 `widget_fixed_cards_guard_test.dart`
// / `widget_today_card_guard_test.dart` 同一套路：剥注释后扫源码，把编译器管不着的
// 约定钉住。
//
// 钉的东西：
//   ① 布局 id 与渲染器引用一致（findViewById 拿不到 id 在宿主侧是静默空操作）；
//   ② 倒计时走 Chronometer + setChronometerCountDown，时基用
//      SystemClock.elapsedRealtime() 换算（写成 epoch 毫秒会显示成 1970 年起的秒数）；
//   ③ 字号一律 dp + applyScale（跟系统字号脱开）；
//   ④ 读的是按日烘焙的 days[] 字段与快照顶层 workCard，不挂在 todayCard 的跨天门控下；
//   ⑤ 工资闸门：salaryText 为空 / salaryMonth 不是当月就隐藏，旧快照回退；
//   ⑥ 双向显隐（宿主 reapply 只重放新动作）；文案全部来自快照，没有中文字面量；
//   ⑦ 4×2 已下线：注册表 / manifest / 渲染落实按三张卡，旧死文件仍在。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) {
  final f = File(path);
  expect(f.existsSync(), true,
      reason: '找不到 $path —— 测试的工作目录应当是 app/');
  return f.readAsStringSync();
}

/// XML 注释剥成等长空格（行号不变）。
String _stripXmlComments(String s) => s.replaceAllMapped(
      RegExp(r'<!--.*?-->', dotAll: true),
      (m) => m.group(0)!.replaceAll(RegExp(r'[^\n]'), ' '),
    );

/// Kotlin 注释剥成等长空格（字符串字面量原样留着）。
String _stripKotlinComments(String s) {
  final out = StringBuffer();
  var i = 0;
  while (i < s.length) {
    if (s[i] == '"') {
      out.write('"');
      i++;
      while (i < s.length && s[i] != '"') {
        if (s[i] == '\\' && i + 1 < s.length) {
          out.write(s[i]);
          i++;
        }
        out.write(s[i]);
        i++;
      }
      if (i < s.length) {
        out.write('"');
        i++;
      }
      continue;
    }
    if (i + 1 < s.length && s[i] == '/' && s[i + 1] == '/') {
      while (i < s.length && s[i] != '\n') {
        out.write(' ');
        i++;
      }
      continue;
    }
    if (i + 1 < s.length && s[i] == '/' && s[i + 1] == '*') {
      while (i < s.length && !(s[i] == '*' && i + 1 < s.length && s[i + 1] == '/')) {
        out.write(s[i] == '\n' ? '\n' : ' ');
        i++;
      }
      if (i < s.length) {
        out.write('  ');
        i += 2;
      }
      continue;
    }
    out.write(s[i]);
    i++;
  }
  return out.toString();
}

/// 某个 id 那个视图上写的 `android:textSize="…dp"`。
double? _textSizeDp(String xml, String id) {
  // 必须带结尾的 `"`：`wg_tc_work_hours` 是 `wg_tc_work_hours_label` 的前缀，
  // 不带引号会先命中 label 那一块、把 12dp 当成 hours 的字号。
  final i = xml.indexOf('@+id/$id"');
  if (i < 0) return null;
  final end = xml.indexOf('/>', i);
  final block = xml.substring(i, end < 0 ? xml.length : end);
  final m = RegExp(r'android:textSize="([0-9.]+)dp"').firstMatch(block);
  return m == null ? null : double.parse(m.group(1)!);
}

const String _ktDir = 'android/app/src/main/kotlin/com/daoban/shiftassistantpro';

void main() {
  test('今日卡布局有工作块的全部 id、Chronometer 在、字号全是 dp，且排在「本月统计」下方', () {
    final xml = _stripXmlComments(
        _read('android/app/src/main/res/layout/widget_today_card.xml'));
    for (final id in [
      'wg_tc_work_block',
      'wg_tc_work_status',
      'wg_tc_work_chrono',
      'wg_tc_work_hours_label',
      'wg_tc_work_hours',
      'wg_tc_work_pay_row',
      'wg_tc_work_payday',
      'wg_tc_work_salary',
    ]) {
      expect(xml.contains('@+id/$id'), true, reason: '$id 不在布局里');
    }
    expect(xml.contains('wg_wc_'), false,
        reason: '今日卡里混进了旧 4×2 卡的 wg_wc_* id —— 新块一律用 wg_tc_work_* 前缀');
    expect(xml.contains('<Chronometer'), true,
        reason: '倒计时必须是原生 Chronometer（宿主每秒自己走，不靠 App 定时刷新）');
    expect(RegExp(r'textSize="[0-9.]+sp"').hasMatch(xml), false,
        reason: '字号写 sp 会被系统字号放大撑爆（改用 dp + applyScale）');
    final tallyAt = xml.indexOf('@+id/wg_tc_tally');
    final blockAt = xml.indexOf('@+id/wg_tc_work_block');
    expect(tallyAt, greaterThanOrEqualTo(0));
    expect(blockAt, greaterThan(tallyAt),
        reason: '工作块应当排在「本月统计」下方（今日卡底部）');
  });

  test('渲染器：工作块在 renderTodayCard 内且落在护栏截取区间，Chronometer 时基 / 双向显隐', () {
    final kt = _stripKotlinComments(_read('$_ktDir/WidgetRenderer.kt'));
    final start = kt.indexOf('private fun renderTodayCard(');
    expect(start, greaterThanOrEqualTo(0), reason: 'WidgetRenderer 里没有 renderTodayCard');
    final end = kt.indexOf('private fun todayStandalone(');
    expect(end, greaterThan(start), reason: '没截出 renderTodayCard 区间');
    final body = kt.substring(start, end);
    expect(body.length, greaterThan(2000),
        reason: 'renderTodayCard 区间截得太短，护栏可能没对上源码');
    expect(body.contains('R.id.wg_tc_work_block'), true,
        reason: '工作块不在 renderTodayCard 到 todayStandalone 之间 —— 护栏会静默截不到');

    // 时基：setChronometerCountDown + setChronometer + elapsedRealtime 换算。
    expect(body.contains('setChronometerCountDown'), true,
        reason: '倒计时必须走 setChronometerCountDown(id, true)（API 24+）');
    expect(body.contains('setChronometer('), true,
        reason: '要用 setChronometer(id, base, format, started) 把目标时刻交给宿主');
    expect(body.contains('SystemClock.elapsedRealtime()'), true,
        reason: 'Chronometer.setBase 吃的是 elapsedRealtime 时基，不是 epoch 毫秒');
    expect(
        RegExp(r'setChronometer\(\s*R\.id\.wg_tc_work_chrono,\s*[^,]*elapsedRealtime')
            .hasMatch(body),
        true,
        reason: 'setChronometer 的 base 必须由 elapsedRealtime 换算出来');

    // 读的是按日烘焙的 days[] 字段与顶层 workCard。
    expect(body.contains('.workStartMs'), true, reason: '读按日烘焙的 workStartMs');
    expect(body.contains('.workEndMs'), true, reason: '读按日烘焙的 workEndMs');
    expect(body.contains('.workMinutes'), true, reason: '读按日烘焙的 workMinutes');
    expect(body.contains('.paydayInDays'), true, reason: '读按日烘焙的 paydayInDays');
    expect(body.contains('snap.workCard'), true,
        reason: '应读取快照顶层 workCard 的 labels / salaryText / salaryMonth');

    // 字号：每个文字 id 都 applyScale，基准 dp 与布局初值一致。
    // 批次 3 统一字阶：状态 13 / 倒计时 18 粗 / 工时标签 12 / 工时值 16 粗 /
    // 发薪 12 / 预计工资 13（见 docs/decisions/widget.md 字阶表）。
    for (final (id, baseLit, base) in [
      ('wg_tc_work_status', '13f', 13.0),
      ('wg_tc_work_chrono', '18f', 18.0),
      ('wg_tc_work_hours_label', '12f', 12.0),
      ('wg_tc_work_hours', '16f', 16.0),
      ('wg_tc_work_payday', '12f', 12.0),
      ('wg_tc_work_salary', '13f', 13.0),
    ]) {
      expect(
          RegExp('applyScale\\(v, R\\.id\\.$id, $baseLit, s\\)').hasMatch(body),
          true,
          reason: '$id 没按可用高缩放（基准 $baseLit）');
      final xml = _stripXmlComments(
          _read('android/app/src/main/res/layout/widget_today_card.xml'));
      expect(_textSizeDp(xml, id), base,
          reason: '$id 的布局 dp 初值与 applyScale 基准对不上');
    }

    // 两个方向都设满：宿主 reapply 只重放新动作，漏设的一边会留上一次状态。
    for (final id in [
      'wg_tc_work_block',
      'wg_tc_work_chrono',
      'wg_tc_work_pay_row',
      'wg_tc_work_payday',
      'wg_tc_work_salary',
    ]) {
      expect(body.contains('R.id.$id, android.view.View.GONE'), true,
          reason: '$id 少了「隐藏」那一支');
      expect(body.contains('R.id.$id, android.view.View.VISIBLE'), true,
          reason: '$id 少了「显示」那一支');
    }

    // 主题：工作块的中性色走 themedColor，不裸 setTextColor（旧徽章/备注那几处
    // 主色字是既有的纯色直设，不归这条管）。
    expect(body.contains('themedColor('), true);
    expect(RegExp(r'setTextColor\(\s*R\.id\.wg_tc_work_').hasMatch(body), false,
        reason: '工作块的中性字色必须走 themedColor（日夜双值）');

    // 不写中文字面量：文案全由 Dart 快照下发。
    final cjk = RegExp(r'[\u4e00-\u9fff]');
    expect(cjk.hasMatch(body), false,
        reason: '工作块里出现中文字面量 —— 文案必须来自快照 labels（Dart L10n）');

    // 工资闸门：salaryText 为空 / salaryMonth 不是当月就隐藏；旧快照 workCard null 整块隐藏。
    expect(body.contains('salaryText'), true);
    expect(body.contains('salaryText.isNullOrEmpty()'), true,
        reason: 'salaryText 为 null / 空时应当隐藏工资行，不能印出 "null"');
    expect(body.contains('salaryMonth'), true,
        reason: '跨月后旧估算不能再当本月显示（要比对 salaryMonth）');
    expect(RegExp(r'salaryMonth\s*==\s*\w+\.year\s*\*\s*100\s*\+\s*\w+\.monthValue')
            .hasMatch(body),
        true,
        reason: '预计工资必须校验 salaryMonth == 当前 yyyyMM');
    expect(body.contains('work == null'), true,
        reason: '旧快照没有 workCard 时整块必须隐藏');
  });

  test('WidgetStore 解析主班次新字段：可空字段先 isNull，旧快照回退旧字段', () {
    final store = _stripKotlinComments(_read('$_ktDir/WidgetStore.kt'));
    for (final k in [
      'workStartMs',
      'workEndMs',
      'paydayInDays',
      'mainShiftName',
      'mainShiftAbbr',
      'mainShiftNote',
      'mainTimeRange',
      'mainIsRest',
      'extraLabel',
    ]) {
      expect(store.contains('isNull("$k")'), true,
          reason: '$k 是可空字段，必须先 isNull 判（否则 JSON null 会读成字面 "null"）');
    }
    expect(store.contains('optInt("workMinutes"'), true);
    expect(store.contains('optInt("extraLaneCount", 0)'), true,
        reason: 'extraLaneCount 缺省必须是 0');
    expect(store.contains('workCard'), true, reason: '顶层 workCard 没解析');
    expect(store.contains('salaryText'), true);
    expect(store.contains('salaryMonth'), true);
    expect(store.contains('labels'), true);

    // 旧快照回退：缺 main* 键时读旧的 shiftName / shiftAbbr / shiftNote / timeRange / isRest。
    expect(store.contains('mainShiftName ?: shiftName'), true,
        reason: '旧快照缺 mainShiftName 时必须回退旧 shiftName');
    expect(store.contains('mainShiftAbbr ?: shiftAbbr'), true,
        reason: '旧快照缺 mainShiftAbbr 时必须回退旧 shiftAbbr');
    expect(store.contains('if (hasMainFields) mainShiftNote else shiftNote'), true,
        reason: '旧快照缺 mainShiftNote 时回退 shiftNote；新快照的 null 是「故意没有」不许回退');
    expect(store.contains('if (hasMainFields) mainTimeRange else timeRange'), true,
        reason: '旧快照缺 mainTimeRange 时回退 timeRange');
    // 批次 3 审查遗留：resolvedIsRest 无调用方，已删除（渲染按 hasShift + 主班次名判
    // 休班/空白表）；mainIsRest 字段本身仍解析保留为协议对齐。
    expect(store.contains('resolvedIsRest'), false,
        reason: 'resolvedIsRest 是无调用方的死 getter，已删除 —— 别再加回来');
    expect(store.contains('mainIsRest = if (d.isNull("mainIsRest"))'), true,
        reason: 'mainIsRest 字段仍要解析保留（协议对齐）');
  });

  test('4×2 已下线：三张卡注册 / manifest / 渲染落实；旧文件与枚举保留待清理', () {
    final widgets = _stripKotlinComments(_read('$_ktDir/ShiftWidgets.kt'));
    final provStart = widgets.indexOf('private val PROVIDERS');
    expect(provStart, greaterThanOrEqualTo(0), reason: '找不到 PROVIDERS');
    final provEnd = widgets.indexOf(')', provStart);
    final prov = widgets.substring(provStart, provEnd);
    expect(RegExp(r'::class\.java').allMatches(prov).length, 3,
        reason: 'PROVIDERS 必须正好三张卡（4×2 工资工时已并入今日卡）');
    expect(prov.contains('WorkWidgetProvider'), false,
        reason: '4×2 WorkWidgetProvider 不能再留在 PROVIDERS 里');
    expect(widgets.contains('WidgetVariant.WORK'), false,
        reason: 'variantOf 不再把任何 provider 映射到已下线的 WORK');

    final manifest = _read('android/app/src/main/AndroidManifest.xml');
    expect(manifest.contains('.WorkWidgetProvider'), false,
        reason: '4×2 receiver 必须从 manifest 移除（否则选择器里还有第 4 张卡）');
    expect(manifest.contains('widget_work_info'), false);
    expect(manifest.contains('widget_work_name'), false);

    // 旧文件不得删除（本批由主会话清理）：组件、布局、info.xml、枚举、renderer 死代码。
    final variant = _stripKotlinComments(_read('$_ktDir/WidgetVariant.kt'));
    expect(variant.contains('WORK'), true, reason: 'WidgetVariant.WORK 保留以维持编译');
    expect(_stripKotlinComments(_read('$_ktDir/WorkWidgetProvider.kt'))
            .contains('WidgetVariant.WORK'),
        true);
    expect(File('android/app/src/main/res/xml/widget_work_info.xml').existsSync(),
        true);
    expect(File('android/app/src/main/res/layout/widget_work_card.xml').existsSync(),
        true);
    expect(File('android/app/src/main/res/layout/widget_preview_work.xml').existsSync(),
        true);
    expect(
        File('android/app/src/main/res/drawable/widget_preview_work_img.xml')
            .existsSync(),
        true);
    final renderer = _stripKotlinComments(_read('$_ktDir/WidgetRenderer.kt'));
    expect(renderer.contains('private fun workCard('), true,
        reason: 'workCard 死代码本批保留，由主会话清理');
    expect(renderer.contains('WORK_CARD_DESIGN_H'), true);
    // 渲染落实：WORK 分支不再调用 workCard。
    final renderStart = renderer.indexOf('fun render(');
    final renderEnd = renderer.indexOf('private fun weekStrip(');
    expect(renderEnd, greaterThan(renderStart));
    final dispatch = renderer.substring(renderStart, renderEnd);
    expect(dispatch.contains('workCard('), false,
        reason: '4×2 渲染入口已下线：render() 的 WORK 分支不许再调 workCard');

    // 卡名死资源保留（不删）。
    expect(_read('android/app/src/main/res/values/strings.xml')
            .contains('widget_work_name'),
        true);
    expect(_read('android/app/src/main/res/values-en/strings.xml')
            .contains('widget_work_name'),
        true);
  });

  test('预览布局里没有 sp 字号（静态缩略图，随 widget_font_scale_guard 一起豁免）', () {
    final xml = _stripXmlComments(
        _read('android/app/src/main/res/layout/widget_preview_work.xml'));
    expect(RegExp(r'textSize=').hasMatch(xml), false,
        reason: '缩略图只画形状、不放假文字');
  });
}
