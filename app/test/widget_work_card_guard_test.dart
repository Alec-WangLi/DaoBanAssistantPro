// app/test/widget_work_card_guard_test.dart
//
// 第 4 张固定卡「工资 / 工时」的结构护栏（v0.15.14）。Kotlin 在这个仓库里没有可跑
// 的测试目标，所以与 `widget_fixed_cards_guard_test.dart` / `widget_today_card_guard_test.dart`
// 同一套路：剥注释后扫源码，把编译器管不着的约定钉住。
//
// 钉的东西：
//   ① 布局 id 与渲染器引用一致（findViewById 拿不到 id 在宿主侧是静默空操作）；
//   ② 倒计时走 Chronometer + setChronometerCountDown（RemoteViews 的 setCountDown
//      没有直接方法，得用 API 24+ 的 setChronometerCountDown），且时基用
//      SystemClock.elapsedRealtime() 换算 —— 写成当前毫秒时间会让倒计时显示成 1970 年起的秒数；
//   ③ 字号一律 dp + applyScale（跟系统字号脱开，见 widget_font_scale_guard_test）；
//   ④ 渲染器读的是按日烘焙的 days[] 字段（跨天右移仍正确），不是 todayCard；
//   ⑤ 文案全部来自快照 labels，Kotlin 里没有中文字面量；
//   ⑥ 新卡在 registry / manifest / variantOf 三处都注册了（漏一处就是 R8 裁掉或静默不刷）。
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

const String _ktDir = 'android/app/src/main/kotlin/com/daoban/shiftassistantpro';

void main() {
  test('布局有全部 id、Chronometer 在、字号全是 dp（没有 sp）', () {
    final xml = _stripXmlComments(
        _read('android/app/src/main/res/layout/widget_work_card.xml'));
    for (final id in [
      'wg_wc_root',
      'wg_wc_status',
      'wg_wc_chrono',
      'wg_wc_hours_label',
      'wg_wc_hours',
      'wg_wc_salary_row',
      'wg_wc_payday',
      'wg_wc_salary',
    ]) {
      expect(xml.contains('@+id/$id'), true, reason: '$id 不在布局里');
    }
    expect(xml.contains('<Chronometer'), true,
        reason: '倒计时必须是原生 Chronometer（宿主每秒自己走，不靠 App 定时刷新）');
    expect(RegExp(r'textSize="[0-9.]+sp"').hasMatch(xml), false,
        reason: '卡片尺寸编译期定死，字号写 sp 会被系统字号放大撑爆（改用 dp + applyScale）');
  });

  test('渲染器：Chronometer 时基 / 按日字段 / 缩放 / 文案来源 / 双向隐藏', () {
    final kt = _stripKotlinComments(_read('$_ktDir/WidgetRenderer.kt'));
    final start = kt.indexOf('private fun workCard(');
    expect(start, greaterThanOrEqualTo(0), reason: 'WidgetRenderer 里没有 workCard');
    final end = kt.indexOf('private fun renderTodayCard(');
    expect(end, greaterThan(start), reason: '没截出 workCard');
    final body = kt.substring(start, end);
    expect(body.length, greaterThan(800), reason: 'workCard 截得太短，护栏可能没对上源码');

    // 时基：setChronometerCountDown + setChronometer + elapsedRealtime 换算。
    expect(body.contains('setChronometerCountDown'), true,
        reason: '倒计时必须走 setChronometerCountDown(true)（API 24+）');
    expect(body.contains('setChronometer('), true,
        reason: '要用 setChronometer(id, base, format, started) 把目标时刻交给宿主');
    expect(body.contains('SystemClock.elapsedRealtime()'), true,
        reason: 'Chronometer.setBase 吃的是 elapsedRealtime 时基，不是 epoch 毫秒');
    expect(RegExp(r'setChronometer\(\s*R\.id\.wg_wc_chrono,\s*[^,]*elapsedRealtime')
            .hasMatch(body),
        true,
        reason: 'setChronometer 的 base 必须由 elapsedRealtime 换算出来');

    // 读的是按日烘焙的 days[] 字段。
    expect(body.contains('.workStartMs'), true, reason: '读按日烘焙的 workStartMs');
    expect(body.contains('.workEndMs'), true, reason: '读按日烘焙的 workEndMs');
    expect(body.contains('.workMinutes'), true, reason: '读按日烘焙的 workMinutes');
    expect(body.contains('.paydayInDays'), true, reason: '读按日烘焙的 paydayInDays');
    expect(body.contains('workCard'), true, reason: '应读取快照顶层 workCard 的 labels');

    // 字号：每个文字 id 都 applyScale，基准 dp 与布局初值一致由这里只钉「有调用」。
    for (final (id, base) in [
      ('wg_wc_status', '13f'),
      ('wg_wc_chrono', '24f'),
      ('wg_wc_hours_label', '12f'),
      ('wg_wc_hours', '15f'),
      ('wg_wc_payday', '12f'),
      ('wg_wc_salary', '12f'),
    ]) {
      expect(
          RegExp('applyScale\\(v, R\\.id\\.$id, $base, s\\)').hasMatch(body), true,
          reason: '$id 没按可用高缩放（基准 $base）');
    }

    // 两个方向都设满：宿主 reapply 只重放新动作，漏设的一边会留上一次状态。
    for (final id in [
      'wg_wc_chrono',
      'wg_wc_payday',
      'wg_wc_salary',
      'wg_wc_salary_row',
    ]) {
      expect(body.contains('R.id.$id, android.view.View.GONE'), true,
          reason: '$id 少了「隐藏」那一支');
      expect(body.contains('R.id.$id, android.view.View.VISIBLE'), true,
          reason: '$id 少了「显示」那一支');
    }

    // 主题：中性色走 themedColor，不裸 setTextColor（widget_theme_follow_test 也扫全文件）。
    expect(body.contains('themedColor('), true);
    expect(body.contains('.setTextColor('), false,
        reason: '工资工时卡的中性字色必须走 themedColor（日夜双值）');

    // 不写中文字面量：文案全由 Dart 快照下发。
    final cjk = RegExp(r'[\u4e00-\u9fff]');
    expect(cjk.hasMatch(body), false,
        reason: 'workCard 里出现中文字面量 —— 文案必须来自快照 labels（Dart L10n）');

    // 未配置/未开启时 payday 与 salaryText 为 null，渲染端必须容忍 null。
    expect(body.contains('salaryText'), true);
    expect(body.contains('isNullOrEmpty()'), true,
        reason: 'salaryText 为 null / 空时应当隐藏工资行，不能印出 "null"');
  });

  test('WidgetStore 解析新字段：可空字段先 isNull，缺键不崩', () {
    final store = _stripKotlinComments(_read('$_ktDir/WidgetStore.kt'));
    for (final k in ['workStartMs', 'workEndMs', 'paydayInDays']) {
      expect(store.contains('isNull("$k")'), true,
          reason: '$k 是可空字段，必须先 isNull 判（否则 JSON null 会读成字面 "null"）');
    }
    expect(store.contains('optInt("workMinutes"'), true);
    expect(store.contains('workCard'), true, reason: '顶层 workCard 没解析');
    expect(store.contains('salaryText'), true);
    expect(store.contains('salaryMonth'), true);
    expect(store.contains('labels'), true);
  });

  test('第 4 张卡在 registry / variantOf / manifest / info.xml 全部注册', () {
    final widgets = _stripKotlinComments(_read('$_ktDir/ShiftWidgets.kt'));
    expect(widgets.contains('WorkWidgetProvider::class.java'), true,
        reason: 'ShiftWidgets.PROVIDERS 没登记第 4 张卡 —— refreshAll / hasAnyInstance 会漏掉它');
    expect(widgets.contains('WidgetVariant.WORK'), true,
        reason: 'variantOf 没把 WorkWidgetProvider 映到 WidgetVariant.WORK');

    final variant = _stripKotlinComments(_read('$_ktDir/WidgetVariant.kt'));
    expect(variant.contains('WORK'), true, reason: 'WidgetVariant 没有 WORK');

    final provider =
        _stripKotlinComments(_read('$_ktDir/WorkWidgetProvider.kt'));
    expect(provider.contains('WidgetVariant.WORK'), true);

    final manifest = _read('android/app/src/main/AndroidManifest.xml');
    expect(manifest.contains('android:name=".WorkWidgetProvider"'), true,
        reason: 'release 开 R8，只被代码引用的 provider 会被裁掉');
    expect(manifest.contains('@xml/widget_work_info'), true);
    expect(manifest.contains('@string/widget_work_name'), true);

    final info = _stripXmlComments(
        _read('android/app/src/main/res/xml/widget_work_info.xml'));
    expect(info.contains('android:resizeMode="none"'), true);
    expect(info.contains('android:targetCellWidth="4"'), true);
    expect(info.contains('android:targetCellHeight="2"'), true);
    expect(info.contains('android:minWidth="250dp"'), true);
    expect(info.contains('android:minHeight="110dp"'), true);
    expect(info.contains('@layout/widget_preview_work'), true);
    expect(info.contains('@drawable/widget_preview_work_img'), true);

    // 预览资源真的在（小米/HyperOS 不认 previewLayout，只认 previewImage）。
    expect(
        File('android/app/src/main/res/layout/widget_preview_work.xml')
            .existsSync(),
        true);
    expect(
        File('android/app/src/main/res/drawable/widget_preview_work_img.xml')
            .existsSync(),
        true);

    // 卡名中英各一份。
    expect(
        _read('android/app/src/main/res/values/strings.xml')
            .contains('widget_work_name'),
        true);
    expect(
        _read('android/app/src/main/res/values-en/strings.xml')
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
