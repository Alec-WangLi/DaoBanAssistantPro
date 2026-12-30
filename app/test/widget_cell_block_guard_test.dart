// app/test/widget_cell_block_guard_test.dart
//
// 桌面小组件那几张卡底的**结构不变量**。Kotlin 在这个仓库里没有可跑的测试目标
// （真机是唯一的眼睛），所以这一族护栏只能**扫源码**：它们证明不了「画出来好不好
// 看」，只证明「该在的东西都在、该成对的都成对、两个方向的状态都设满了」。
//
// 与 `widget_fixed_cards_guard_test.dart` 同一套路、同一份家法。
//
// ⚠️ 这一族是**分任务长大**的（见实施计划）：本文件在任务 1 只守资源，
// 任务 2 加月历格那三条，任务 3 扩到周条并把下界提到 6，任务 4 提到 7。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/theme/app_colors.dart';

/// 读一个相对 `app/` 的文件（Dart 测试的工作目录就是 `app/`）。
String _read(String rel) {
  final f = File(rel);
  expect(f.existsSync(), true,
      reason: '$rel 不存在 —— 要么实现还没做，要么这条护栏自己跟源码对不上了');
  return f.readAsStringSync();
}

/// XML 注释**剥成等长空格**（保留行号与索引）—— 注释里写一句
/// `android:padding="8dp"` 是在解释「为什么不许那么写」，不该算违规；
/// 不剥的话这条护栏会逼着后人不敢在注释里举反例。
/// 与 `widget_font_scale_guard_test.dart` 里那个剔除注释的做法同一套。
String _stripXmlComments(String s) => s.replaceAllMapped(
      RegExp(r'<!--.*?-->', dotAll: true),
      (m) => m.group(0)!.replaceAll(RegExp(r'[^\n]'), ' '),
    );

/// 只把 Kotlin 的 `//` 与 `/* */` 注释**剥成等长空格**（保留字符串字面量）。
///
/// 为什么不用 `support/source_scan.dart` 的 `blankNonCode`：它会把字符串内容也
/// 一起剥掉，而下面这条护栏要核对 `setFloat(..., "setAlpha", ...)` 的**方法名
/// 字面量** —— 剥掉就什么都匹配不到了。
///
/// ⚠️ `WidgetRenderer.kt` 的代码里没有含 `//` 或 `/*` 的字符串（字面量只有资源名、
/// 文案键名与方法名）—— 若将来有人在字符串里写 URL，这里需要按词法跳过字符串。
String _stripKtComments(String s) {
  final out = s.split('');
  void blank(int from, int to) {
    for (var k = from; k < to && k < out.length; k++) {
      if (out[k] != '\n') out[k] = ' ';
    }
  }

  var i = 0;
  while (i < s.length) {
    if (s.startsWith('//', i)) {
      final nl = s.indexOf('\n', i);
      final stop = nl < 0 ? s.length : nl;
      blank(i, stop);
      i = stop;
    } else if (s.startsWith('/*', i)) {
      var depth = 1;
      var j = i + 2;
      while (j < s.length && depth > 0) {
        if (s.startsWith('/*', j)) {
          depth++;
          j += 2;
        } else if (s.startsWith('*/', j)) {
          depth--;
          j += 2;
        } else {
          j++;
        }
      }
      blank(i, j);
      i = j;
    } else {
      i++;
    }
  }
  return out.join();
}

void main() {
  test('四张资源成对存在：格子卡底与页面底，浅深各一', () {
    for (final base in ['widget_cell', 'widget_page']) {
      for (final tier in ['light', 'dark']) {
        final f = File('android/app/src/main/res/drawable/${base}_$tier.xml');
        expect(f.existsSync(), true,
            reason: '${base}_$tier.xml 不在 —— 少一张就是**某一档静默没有底**'
                '（另一档看不出来，真机上只有把系统切过去才会现形）');
      }
    }
  });

  test('页面底必须不透明（97% 会跌破 AA）', () {
    for (final tier in ['light', 'dark']) {
      final src = _read('android/app/src/main/res/drawable/widget_page_$tier.xml');
      final colors = RegExp(r'#([0-9A-Fa-f]{8})')
          .allMatches(src)
          .map((m) => m.group(1)!.toUpperCase())
          .toList();
      // 自证：扫不到色值时这条护栏是句空话，必须红。
      expect(colors.length, greaterThanOrEqualTo(2),
          reason: '页面底应当有渐变的两端色 —— 只扫到 ${colors.length} 个 8 位色值，'
              '要么资源被改回了单色，要么这条正则跟源码对不上了');
      for (final c in colors) {
        expect(c.substring(0, 2), 'FF',
            reason: '页面底 $tier 档有一个半透明端（#$c）—— 叠黑壁纸时 wg_muted '
                '只有 4.33:1，跌破 AA 4.5。这个数在 spec §5 里算过，别改成 97%');
      }
    }
  });

  test('两张 cell 布局都有「今天」那块 ImageView，且 id 与 Kotlin 引用逐字一致', () {
    void check(String layout, String id) {
      final kt = _read(
          'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt');
      final xml = _read('android/app/src/main/res/layout/$layout.xml');
      expect(RegExp('android:id="\\@\\+id/$id"').hasMatch(xml), true,
          reason: '$layout.xml 里没有 $id —— 块画不出来，而且**不报错**');
      // 两个方向都要设满：只 setImageViewBitmap 不 setViewVisibility(GONE)，
      // 翻月 / 翻周之后非今天那一格会挂着上一次的块（宿主 reapply 只重放新动作）。
      expect(kt.contains('R.id.$id'), true,
          reason: 'WidgetRenderer.kt 里没引用 $id —— 布局改了、Kotlin 没跟');
      expect(kt.contains('R.id.$id, android.view.View.GONE'), true,
          reason: '$id 没有显式 GONE 那一支 —— 块会残留到别的格子上');
    }

    check('widget_month_cell', 'wg_mc_block');
    check('widget_strip_cell', 'wg_sc_block');
  });

  test('「今天」块的位图尺寸来自 AppWidgetOptions，不是写死的', () {
    final kt = _read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt');
    expect(kt.contains('WidgetChip.block('), true, reason: '一处都没用上块原语');
    // 2026-12-31：options 统一由 cardSizeDp → resolvedSize 读一次（含缺省回退），
    // monthCellPx / stripCellPx 改为吃同一份 CardSize —— 这里守「options 只在一个地方读、
    // 格尺寸函数必须从 CardSize 取宽高」。
    for (final fn in ['monthCellPx', 'stripCellPx']) {
      final i = kt.indexOf('private fun $fn');
      expect(i, greaterThanOrEqualTo(0), reason: '$fn 不见了');
      final body = kt.substring(i, kt.indexOf('\n    }', i));
      expect(body.contains('sz.w') && body.contains('sz.h'), true,
          reason: '$fn 没从 CardSize 取宽高 —— 尺寸写死的话，5 行月与 6 行月'
              '（格子高差约 18%）里必有一档的圆角被拉变形、四角露出白卡的角尖');
    }
    final sizeFn = kt.indexOf('private fun cardSizeDp(');
    expect(sizeFn, greaterThanOrEqualTo(0), reason: 'cardSizeDp 不见了');
    final sizeBody = kt.substring(sizeFn, kt.indexOf('\n    }', sizeFn));
    expect(sizeBody.contains('OPTION_APPWIDGET_MIN_WIDTH'), true,
        reason: 'cardSizeDp 没读 AppWidgetOptions');
    expect(sizeBody.contains('OPTION_APPWIDGET_MIN_HEIGHT'), true,
        reason: '同上，高度那一路');
  });

  test('「今天」那格/那列的字**不许**走 onSolidInk（块是半透明的浅底）', () {
    // 2026-10-15 月历先反转、2026-10-16 周条跟上：那枚块从实心改回**半透明**之后，
    // 块上字走 `onSolidInk` 就会在 teal / orange 上给白字 —— 白压浅底读不出来，
    // 而且是**静默**的（默认那颗蓝选出来是对的，只有换到浅主色才现形）。
    final kt = _read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt');
    final monthCard = kt.substring(
      kt.indexOf('private fun monthCard('),
      kt.indexOf('private fun stripCellPx('),
    );
    expect(monthCard.length, greaterThan(500), reason: '没截出 monthCard —— 护栏自己跟源码对不上了');
    expect(monthCard.contains('onSolidInk(context,'), false,
        reason: 'monthCard 里还有 onSolidInk 的调用 —— 半透明块是浅底，那会给白字');
    expect(monthCard.contains('glassBlock'), true, reason: '块没换成半透明那一支');

    // 周条那一列同一条规矩（2026-10-16 同步）。
    final weekStrip = kt.substring(
      kt.indexOf('private fun weekStrip('),
      kt.indexOf('internal fun monthCovered('),
    );
    expect(weekStrip.length, greaterThan(500), reason: '没截出 weekStrip —— 护栏自己跟源码对不上了');
    expect(weekStrip.contains('onSolidInk(context,'), false,
        reason: '周条今天那列的块也改半透明了，块上字不能走 onSolidInk（浅底上会白字）');
    expect(weekStrip.contains('glassBlock'), true,
        reason: '周条今天那列还是实心块 —— 与月历不一致（两张卡并排看会露馅）');
    expect(weekStrip.contains('snap.weekdays'), true,
        reason: '周标题没换成单字 —— 快照顶层 weekdays 已是单字（与月历表头同一份）');
    expect(weekStrip.contains('chipWidthPx'), true,
        reason: '周条胶囊还是定值宽度（会像月历那样顶满列宽）');

    // 整个渲染侧现在只剩今日卡的「今天」药丸那一处要它 —— 那勾是**白字压实心主色**，
    // 与半透明块不是一回事。
    final uses = RegExp(r'onSolidInk\(context, ').allMatches(kt).length;
    expect(uses, greaterThanOrEqualTo(1),
        reason: 'onSolidInk 一处都不剩了？今日卡的「今天」药丸仍然要它（白字压主色）');
  });

  test('半透明块上的字：五种主色下 ink 都过 AA，而白字都过不了', () {
    // Review Focus 第 2 条（规格 §5）：今天那格的块从实心改成半透明之后，
    // 块上字改走中性 `ink`。这条把「为什么必须改」也算出来 —— 旧代码走
    // `onSolidInk(accent)`（黑/白二选一），而对 **teal** 它会选白字，白字压在
    // 「白卡 + 22% teal」这种浅底上根本读不出来。
    //
    // 这是**静默**的：默认那颗蓝选出来是对的，只有换到浅主色才现形。
    for (final accent in AppColors.accentPalette) {
      // 块的最深那一端（22%）叠在白卡上 —— 那是对深字最不利的一档。
      final blockOverCard =
          Color.alphaBlend(accent.withValues(alpha: 56 / 255), Colors.white);
      const ink = Color(0xFF111118); // wg_ink_light
      expect(AppTokens.contrastRatio(ink, blockOverCard), greaterThanOrEqualTo(4.5),
          reason: '$accent 下 ink 压在半透明块上只有 '
              '${AppTokens.contrastRatio(ink, blockOverCard).toStringAsFixed(2)}:1');

      // 自证这条判据有鉴别力：**白字**压在同一块上过不了 AA。
      // （旧做法走 `onSolidInk(accent)` —— 那是「按**实心主色**在黑/白里二选一」，
      //  而半透明块是浅底，两者的底色根本不是一回事。它今天恰好没选中白色，
      //  但那是巧合，不是保证 —— 所以块上字改成写死的中性 `ink`。）
      expect(AppTokens.contrastRatio(Colors.white, blockOverCard), lessThan(4.5),
          reason: '$accent 下白字居然过得去？那这条判据就抓不住「选错字色」这一类');
    }
  });

  test('页面底的**每一个**端色都要让 muted 过 AA', () {
    // 这条是补一个真实的漏：判「不透明」只查了 alpha 是不是 FF，
    // 于是渐变**暗端** #F1F3F8 上 muted 只有 4.487:1（差 0.013 就不过 AA）也没人报。
    // 现在按端色逐个真算对比度。
    final colors = _read('android/app/src/main/res/values/widget_colors.xml');
    int token(String name) {
      // ⚠️ 收 6 位与 8 位两种写法：`widget_colors.xml` 里两种都有
      // （`wg_muted_light` 是 `#6E6E82`，格子卡底是 `#FFFFFFFF`）。
      final m = RegExp('<color name="$name">#([0-9A-Fa-f]{6,8})</color>')
          .firstMatch(colors);
      expect(m, isNotNull, reason: '$name 不见了');
      final hex = m!.group(1)!;
      return int.parse(hex.length == 6 ? 'FF$hex' : hex, radix: 16);
    }

    for (final tier in ['light', 'dark']) {
      final src = _read('android/app/src/main/res/drawable/widget_page_$tier.xml');
      final ends = RegExp(r'#([0-9A-Fa-f]{8})')
          .allMatches(src)
          .map((m) => int.parse(m.group(1)!, radix: 16))
          .toList();
      expect(ends.length, greaterThanOrEqualTo(2),
          reason: '页面底 $tier 档扫不到两端色 —— 正则跟源码对不上了');
      final ink = Color(token('wg_muted_$tier'));
      for (final e in ends) {
        final r = AppTokens.contrastRatio(ink, Color(e));
        expect(r, greaterThanOrEqualTo(4.5),
            reason: '页面底 $tier 档的端色 #${e.toRadixString(16)} 上，'
                'muted 只有 ${r.toStringAsFixed(3)}:1 —— 跌破 AA 4.5');
      }
    }
  });

  test('「今天」块的尺寸在循环**外**算，且行数来自 monthGridRows', () {
    final kt = _read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt');
    // ① 尺寸不能放在 42 格的循环里：`getAppWidgetOptions` 是一次 binder IPC，
    //    一格一次就是每次渲染 42 次。
    // ⚠️ 取**最后**一个 42 格循环：`monthGridRows` 自己也有一个「数 42 个槽位」的
    // 循环，而它排在 `monthCard` **前面** —— 拿 `indexOf` 会对着那个比，结论正好相反
    // （这条护栏第一版就是这么错的：它报「在循环里」，而代码其实已经提到了循环外）。
    final loop = kt.lastIndexOf('for (slot in 0 until 42)');
    expect(loop, greaterThanOrEqualTo(0), reason: '月历那个 42 格循环不见了');
    // 2026-12-31：monthCellPx 拆成「读 options 的 wrapper」+「吃 CardSize 的重载」，
    // monthCard 每次渲染只解析一次尺寸（cardSizeDp）并把同一份喂给格位图与字号 plan。
    // 出现次数 = 定义 2 次 + 调用 1 次（wrapper 里转发 1 次 + monthCard 1 次 = 3 处调用）。
    final calls = RegExp(r'monthCellPx\(').allMatches(kt).toList();
    expect(calls.length, 2,
        reason: 'monthCellPx 出现了 ${calls.length} 次（应当是「定义 1 次 + 调用 1 次」）');
    // 调用在 42 格循环外（取 monthCard 里那次调用 = 最后一次出现）
    final callAt = calls.last.start;
    expect(callAt, lessThan(loop),
        reason: 'monthCellPx 的调用落在 42 格循环**里面**了 —— 一格一次 binder IPC，'
            '应当提到循环外（`stripCellPx` 就是这么做的）');
    // ② 行数必须真的喂进去：写死 rows = 6 的话，5 行月那格会偏矮、四角露白尖。
    final m = RegExp(r'monthCellPx\(context, monthSize, (\w+)\)').firstMatch(kt);
    expect(m, isNotNull,
        reason: 'monthCellPx 的第三个实参不是变量 —— 行数写死就失去了「按真实行数反推」的意义');
    final arg = m!.group(1)!;
    expect(kt.contains('val $arg = monthGridRows('), true,
        reason: '传给 monthCellPx 的 $arg 不是 monthGridRows(...) 算出来的');
    // ③ 尺寸每次渲染只解析一次：monthCard 里 cardSizeDp 只出现 1 次（旧写法与 monthCellPx
    //    各读一次 options，多一次 binder IPC，两次之间 options 变了位图与字号还会对不上）。
    final monthCard = kt.substring(kt.indexOf('private fun monthCard('),
        kt.indexOf('private fun stripCellPx('));
    expect(RegExp(r'cardSizeDp\(context, widgetId,').allMatches(monthCard).length, 1,
        reason: 'monthCard 每次渲染只能解析一次卡尺寸');
    expect(monthCard.contains('monthCellPx(context, monthSize, cellRows)'), true,
        reason: '月历格位图必须用与字号 plan 同一份 CardSize');
  });

  test('两张 cell 布局里，块排在内容**之前**（后画的盖在上面）', () {
    // 层序反了 = 块盖住日期与胶囊，而「id 存在」「有 GONE 分支」两条照样绿 ——
    // 与 `AGENTS.md` 里 `removeAllViews` 那条「只查出现过、不查顺序」是同一类缺口。
    for (final entry in {
      'widget_month_cell': 'wg_mc_block',
      'widget_strip_cell': 'wg_sc_block',
    }.entries) {
      final xml = _read('android/app/src/main/res/layout/${entry.key}.xml');
      final block = xml.indexOf('android:id="@+id/${entry.value}"');
      final content = xml.indexOf('<LinearLayout');
      expect(block, greaterThanOrEqualTo(0), reason: '${entry.key} 里没有 ${entry.value}');
      expect(content, greaterThanOrEqualTo(0), reason: '${entry.key} 里没有内容层');
      expect(block, lessThan(content),
          reason: '${entry.value} 排在了内容**之后** —— 那一层会盖住日期与胶囊，'
              '而真机上看起来就是「格子里什么都没有」');
    }
  });

  test('月历胶囊：**文字**驱动宽度、位图贴上去（不是位图驱动尺寸）', () {
    // 2026-10-16 反转。上一版（v0.11.23）是「位图驱动尺寸、宽度写死 40dp × 缩放」——
    // 那在格子小的时候会把胶囊顶到格边：真机量到占格宽 **95.5%**，而 App 里同一颗
    // 只有 **81%**（用户原话：「跟里边班次的胶囊又重合了……APP 里边其实不重合，有点间隙」）。
    // 现在反过来：**TextView 按简称现量**决定宽度，位图贴满它。
    final xml = _read('android/app/src/main/res/layout/widget_month_cell.xml');
    expect(xml.contains('android:layout_width="40dp"'), false,
        reason: '胶囊盒子还写着 40dp —— 那是个定值，格子一小就顶满格宽');
    final pill = xml.indexOf('android:id="@+id/wg_mc_pill"');
    final abbr = xml.indexOf('android:id="@+id/wg_mc_abbr"');
    expect(pill, greaterThanOrEqualTo(0), reason: '没有 wg_mc_pill');
    expect(abbr, greaterThanOrEqualTo(0), reason: '没有 wg_mc_abbr');
    expect(pill, lessThan(abbr), reason: '胶囊底要排在简称之前（后画的在上面）');

    // 位图那层只负责贴满：两个方向都 match_parent
    final pillBlock = xml.substring(pill, abbr);
    expect(pillBlock.contains('layout_width="match_parent"'), true,
        reason: 'wg_mc_pill 不是 match_parent —— 它贴不满 TextView 量出来的宽度');
    expect(pillBlock.contains('layout_height="match_parent"'), true);

    // 简称那层是**宽度驱动者**：wrap_content + 居中 + 左右内边距（与 Kotlin 侧那 4dp 对齐）
    // ⚠️ 拿 `/>` 当右界 —— 这个文件里的 TextView 都是自闭合的，找 `</TextView>` 会返回 -1。
    final abbrBlock = xml.substring(abbr, xml.indexOf('/>', abbr));
    expect(abbrBlock.contains('layout_width="wrap_content"'), true,
        reason: 'wg_mc_abbr 不是 wrap_content —— 那它就不是宽度的驱动者');
    expect(abbrBlock.contains('layout_gravity="center"'), true,
        reason: '简称没有在（可能比它宽的）位图里居中');
    expect(abbrBlock.contains('paddingHorizontal="4dp"'), true,
        reason: '简称没有左右内边距 —— 文字会贴着胶囊边');
  });

  test('周条胶囊那层的高度**写死**，没班次时不许塌（一周七列高度恒定）', () {
    // 空白表方案下「没班次」那两行会被渲染侧设成 GONE（不画胶囊）。外层那个
    // FrameLayout 若跟着塌，一周七列的高度就会随有班/没班跳动 —— 那份布局开头
    // 那条注释刻意守住的就是这件事。宽度塌成 0 无所谓（那一维没这个不变量）。
    final xml = _read('android/app/src/main/res/layout/widget_strip_cell.xml');
    final pill = xml.indexOf('android:id="@+id/wg_sc_pill"');
    expect(pill, greaterThanOrEqualTo(0), reason: '没有 wg_sc_pill');
    final frame = xml.lastIndexOf('<FrameLayout', pill);
    expect(frame, greaterThanOrEqualTo(0));
    final block = xml.substring(frame, pill);
    expect(block.contains('layout_height="wrap_content"'), false,
        reason: '胶囊外层的高度是 wrap_content —— 没班次那两行一 GONE 它就塌成 0，'
            '一周七列的高度会随有班/没班跳动');
    expect(RegExp(r'layout_height="[0-9]+dp"').hasMatch(block), true,
        reason: '胶囊外层的高度不是固定 dp');
  });

  test('胶囊位图宽度来自**文字现量**，不是写死的比例', () {
    final kt = _read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt');
    expect(kt.contains('measureText'), true,
        reason: '胶囊宽度没按简称现量 —— 定值宽度在格子小的时候会顶满格宽，'
            '与格子重合（实测占 95.5%，App 只有 81%）');

    final monthCard = kt.substring(
      kt.indexOf('private fun monthCard('),
      kt.indexOf('private fun stripCellPx('),
    );
    expect(monthCard.length, greaterThan(500), reason: '没截出 monthCard');
    expect(monthCard.contains('chipWidthPx'), true,
        reason: 'monthCard 还在用写死的胶囊宽度');
    expect(monthCard.contains('40f * cellScale'), false,
        reason: '月历胶囊宽度还是「40dp × 缩放」那个定值');
  });

  test('周条：「今天」那块占满它那一格 —— 布局让掉多少，stripCellPx 就得减掉多少', () {
    // 块是 `fitXY` 拉伸的：布局里让出的边距与 `stripCellPx` 反推的尺寸必须同源，
    // 否则块的宽高比与它真正占的那一格不一致、圆角被拉成椭圆 —— **什么都不报**。
    //
    // 2026-10-16 改过一次纵向：用户真机反馈「周几和下边的班次离遮罩边缘太近」，
    // 块从 59dp 长到约 70dp（卡纵向内边距 8 → 3dp、块纵向外边距 2 → 0dp），
    // 横向一个数没动。这条把三个数绑在一起：谁改了都必须回来改另两个。
    double attr(String xml, String pattern, String where) {
      final m = RegExp(pattern).firstMatch(xml);
      expect(m, isNotNull, reason: '$where 上找不到 $pattern —— 护栏自己跟源码对不上了');
      return double.parse(m!.group(1)!);
    }

    final card = _stripXmlComments(
        _read('android/app/src/main/res/layout/widget_week_strip.xml'));
    final cell = _stripXmlComments(
        _read('android/app/src/main/res/layout/widget_strip_cell.xml'));
    final kt = _read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt');

    // ⚠️ 内边距**逐个方向**写（`paddingLeft`/`paddingTop`/…），不用四个方向一起定的
    // `android:padding` —— 这一版里横向与纵向是**故意不同**的（横向 8 不许动、
    // 纵向 3 才是这一轮要的），合并写法表达不了。
    final padL = attr(card, r'android:paddingLeft="([0-9.]+)dp"', '周条外壳');
    final padR = attr(card, r'android:paddingRight="([0-9.]+)dp"', '周条外壳');
    final padT = attr(card, r'android:paddingTop="([0-9.]+)dp"', '周条外壳');
    final padB = attr(card, r'android:paddingBottom="([0-9.]+)dp"', '周条外壳');
    expect(card.contains('android:padding="'), false,
        reason: '别退回合并的 `android:padding` —— 那会把四个方向一次定死，'
            '而纵向与横向在这一版里是**故意不同**的（见布局头注）');
    // 块那一层：从它的 id 起截到自闭合为止，免得匹配到别的视图上的同名属性。
    final blockStart = cell.indexOf('@+id/wg_sc_block');
    expect(blockStart, greaterThanOrEqualTo(0), reason: '没有 wg_sc_block');
    final block = cell.substring(blockStart, cell.indexOf('/>', blockStart));
    final marginL = attr(block, r'android:layout_marginLeft="([0-9.]+)dp"', 'wg_sc_block');
    final marginR = attr(block, r'android:layout_marginRight="([0-9.]+)dp"', 'wg_sc_block');
    final marginT = attr(block, r'android:layout_marginTop="([0-9.]+)dp"', 'wg_sc_block');
    final marginB = attr(block, r'android:layout_marginBottom="([0-9.]+)dp"', 'wg_sc_block');

    final body = kt.substring(kt.indexOf('private fun stripCellPx('));
    expect(body.length, greaterThan(200), reason: '没截出 stripCellPx');
    final wPad = attr(body, r'\(wDp - ([0-9.]+)\)', 'stripCellPx 的宽度算式');
    final wMargin = attr(body, r'/ 7f\) - ([0-9.]+)f\)', 'stripCellPx 的宽度算式');
    final hPad = attr(body, r'\(hDp - ([0-9.]+)\) \* density', 'stripCellPx 的高度算式');

    expect(wPad, padL + padR,
        reason: '宽度算式减掉的 $wPad 与外壳左右内边距 $padL + $padR 对不上');
    expect(wMargin, marginL + marginR,
        reason: '宽度算式减掉的 $wMargin 与块左右外边距 $marginL + $marginR 对不上');
    expect(hPad, padT + padB + marginT + marginB,
        reason: '高度算式减掉的 $hPad 与「外壳上下内边距 $padT + $padB + 块上下外边距 '
            '$marginT + $marginB」对不上 —— 块会被 fitXY 拉成与那一格不同的宽高比');

    // 自证这条判据有鉴别力：把纵向那两个数改回上一版的「内边距 8 + 外边距 2」
    // 必须报红。写在这里而不是「心里知道」—— 三个数一起改的护栏，最怕的是它恒真。
    expect(hPad == 2 * 8 + 2 * 2, false,
        reason: '纵向那两个数又变回「内边距 8 + 外边距 2」了？那是块贴住字的旧配置'
            '（真机上块里的字离上下沿只剩 3.7 / 5.3dp）');
  });

  test('多轨标记：周条与月历格各有一枚极小圆点，双向显隐、走缓存位图', () {
    // 批次 2：附加排班不再拼进胶囊，但要让用户看得出「这天还有别的班」。
    // 标记用一枚 5dp 圆点（snap.accent，同一张位图按颜色+尺寸缓存复用 42 格），
    // 不放进胶囊内部 —— 那会改变胶囊几何、顶破 cell 的宽度预算。
    final kt = _stripKtComments(_read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt'));
    void check(String xmlName, String id, String sliceFrom, String sliceTo) {
      final xml = _stripXmlComments(
          _read('android/app/src/main/res/layout/$xmlName.xml'));
      final i = xml.indexOf('@+id/$id');
      expect(i, greaterThanOrEqualTo(0), reason: '$xmlName.xml 里没有 $id');
      final block = xml.substring(xml.lastIndexOf('<ImageView', i), xml.indexOf('/>', i));
      expect(block.contains('layout_width="5dp"'), true,
          reason: '$id 不是 5dp 的极小圆点');
      expect(block.contains('layout_height="5dp"'), true);
      expect(block.contains('layout_gravity="top|end"'), true,
          reason: '$id 应当贴在格子右上角，不参与内容列排版（不改胶囊几何）');

      final slice = kt.substring(kt.indexOf(sliceFrom), kt.indexOf(sliceTo));
      expect(slice.contains('extraLaneCount > 0'), true,
          reason: '$xmlName 的渲染没按 extraLaneCount 判多轨');
      expect(slice.contains('R.id.$id, android.view.View.VISIBLE'), true,
          reason: '$id 少了「显示」那一支');
      expect(slice.contains('R.id.$id, android.view.View.GONE'), true,
          reason: '$id 少了「隐藏」那一支（宿主 reapply 只重放新动作）');
      expect(
          RegExp('WidgetChip\\.circle\\(snap\\.accent, dpToPx\\(context, 5\\)\\)')
              .hasMatch(slice),
          true,
          reason: '$id 应走 WidgetChip.circle 缓存位图（主色 5dp），不要按格造唯一位图');
    }

    check('widget_strip_cell', 'wg_sc_extra_dot', 'private fun weekStrip(',
        'internal fun monthCovered(');
    check('widget_month_cell', 'wg_mc_extra_dot', 'private fun monthCard(',
        'private fun stripCellPx(');
  });

  test('相邻月的格整体再淡一档：胶囊走视图 alpha、简称走 muted，两个方向都设满', () {
    // 2026-12-18 用户反馈：相邻月的日数字已经变灰，但胶囊颜色跟本月一样鲜，
    // 分不出上月 / 当月 / 下月。整格最抢眼的就是那颗胶囊 —— 相邻月压视图 alpha、
    // 简称走 muted；本月保持 1f / ink。
    final kt = _stripKtComments(_read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt'));
    final monthCard = kt.substring(
      kt.indexOf('private fun monthCard('),
      kt.indexOf('private fun stripCellPx('),
    );
    expect(monthCard.length, greaterThan(500),
        reason: '没截出 monthCard —— 护栏自己跟源码对不上了');

    // ① 胶囊位图的强度：本月 1f、相邻月压到 ADJACENT_PILL_ALPHA —— 写在同一个
    //    `when` 里。必须**两个方向都设**：宿主 reapply 只重放新动作，
    //    漏写某一支会把上一次的淡度留在需求翻转的格子上（与可见性同一条纪律）。
    // 批次 5 起同一处还叠了周末档（`isWeekend && !isToday -> 0.85f`），仍是
    // `when` 里三分支各自显式设满，不能漏掉本月 1f 那一支。
    // 2026-12-23 P0 修正：API<31 的 `View.setAlpha(float)` 不是 @RemotableViewMethod，
    // 31+ 仍 `setFloat("setAlpha", pillAlpha)`，26–30 改 `setInt("setImageAlpha", round(pillAlpha*255))`。
    expect(
      RegExp(r'val pillAlpha = when \{\s*!inMonth -> ADJACENT_PILL_ALPHA\s*'
              r'isWeekend && !isToday -> ([0-9.]+)f\s*else -> 1f\s*\}')
          .hasMatch(monthCard),
      true,
      reason: '相邻月胶囊没有压 alpha（或只压了一个方向）—— 它跟本月一样鲜，'
          '用户分不出上月 / 当月 / 下月（2026-12-18 反馈）；周末档与本月 1f 也须显式设满',
    );
    expect(
      RegExp(r'c\.setFloat\(\s*R\.id\.wg_mc_pill,\s*"setAlpha",\s*pillAlpha,?\s*\)')
          .hasMatch(monthCard),
      true,
      reason: 'API 31+ 应保留 setFloat("setAlpha") 路径',
    );
    expect(
      RegExp(r'c\.setInt\(\s*R\.id\.wg_mc_pill,\s*"setImageAlpha",\s*'
              r'Math\.round\(pillAlpha \* 255f\),?\s*\)')
          .hasMatch(monthCard),
      true,
      reason: 'API 26–30 应走 setImageAlpha(int) 兼容路径（round(pillAlpha×255)）',
    );
    final wk = RegExp(r'isWeekend && !isToday -> ([0-9.]+)f').firstMatch(monthCard);
    expect(wk, isNotNull, reason: '找不到周末胶囊 alpha');
    expect(double.parse(wk!.group(1)!), inInclusiveRange(0.75, 0.95),
        reason: '周末胶囊 alpha 应只比本月淡一小档（0.75~0.95），不能和相邻月一样淡');
    final m = RegExp(r'ADJACENT_PILL_ALPHA\s*=\s*([0-9.]+)f').firstMatch(kt);
    expect(m, isNotNull, reason: '找不到 ADJACENT_PILL_ALPHA 常量');
    final v = double.parse(m!.group(1)!);
    expect(v, inInclusiveRange(0.35, 0.6),
        reason: '相邻月胶囊 alpha=$v —— >0.6 看不太出变淡，<0.35 几乎看不见'
            '（用户说的是「变淡的效果不够」，不是「藏起来」）');

    // ② 简称字色：本月 ink、相邻月 muted（两者压在白卡上都过 AA）。
    expect(
      RegExp(r'themedColor\(\s*c,\s*R\.id\.wg_mc_abbr,\s*system,\s*dark,\s*'
              r'if \(useInk\) inkLight else mutedLight,\s*'
              r'if \(useInk\) inkNight else mutedNight,?\s*\)')
          .hasMatch(monthCard),
      true,
      reason: '相邻月的简称还走 ink —— 胶囊淡了字还亮着，整格退不到后景',
    );
  });
}
