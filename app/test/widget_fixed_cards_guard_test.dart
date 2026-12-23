// 固定卡的结构护栏 —— 扫源码，把「编译期没有保护」的三处约定钉住。
// （2026-12-23 桌面小组件整改批次 2 起回到三张卡：4×2「工资 / 工时」并入今日卡并下线，
// 不再注册；后续清理已删除其 provider / 布局 / 预览 / info / 字符串。下面的名单与尺寸表同步去掉它。）
//
// 为什么需要它：这一版把「尺寸分档」换成了「各自注册的固定卡」，而三处关键约定
// 都是字符串/数字，编译器一点忙都帮不上：
//   ① 月历 42 个槽位的 id 是 `wg_m_slot1..42`，Kotlin 侧靠
//      `getIdentifier("wg_m_slot${i + 1}")` 拼名字 —— 差一个下标就**静默**空掉一格，
//      编译、构建、logcat 全都不报错（`getIdentifier` 返回 0 时 setViewVisibility
//      静默失败）。这一条是审查专门点名的推理陷阱：**「构建过了」不能证明槽位 id 齐全**。
//   ② manifest 里必须有三张卡的 receiver + 一个刷新广播落点，少一张那张卡在 release（开 R8）里整个消失。
//   ③ 三份 `*_info.xml` 的 `minWidth`/`minHeight` 必须与 `targetCellWidth/Height`
//      同源（Android 12 以下只认前者，折算公式 `70n - 30`）。
//
// 上一版的同类护栏（`widget_tier_thresholds_test.dart`）随 `WidgetTier.kt` 一起删掉了，
// 这一份是它的等价物：同样走「扫源码 + 在 Dart 里重跑同一套判定」的套路
// （仓库里 `widget_layout_whitelist_test.dart` 是这套路的先例）。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) {
  final f = File(path);
  expect(f.existsSync(), true, reason: '找不到 $path —— 测试的工作目录应当是 app/');
  return f.readAsStringSync();
}

/// Android 12 以下的折算公式：n 个格子对应 `70n - 30` dp。
int _cellsToDp(int n) => 70 * n - 30;

/// XML 注释剥成等长空格（行号不变）。仓库坑 #7：`contains` 断言必须先剥注释，
/// 否则注释里提一句 `WorkWidgetProvider` 就能把「已下线」断言喂红/喂绿。
String _stripXmlComments(String s) => s.replaceAllMapped(
      RegExp(r'<!--.*?-->', dotAll: true),
      (m) => m.group(0)!.replaceAll(RegExp(r'[^\n]'), ' '),
    );

void main() {
  test('月历 42 个槽位 id 齐全、连续、唯一，且与 Kotlin 拼名规则逐字一致', () {
    final xml = _read('android/app/src/main/res/layout/widget_month_card.xml');
    final ids = RegExp(r'@\+id/wg_m_slot(\d+)')
        .allMatches(xml)
        .map((m) => int.parse(m.group(1)!))
        .toList()
      ..sort();
    expect(ids.length, 42, reason: '月历是 6 行 × 7 列 = 42 格');
    expect(ids.toSet().length, 42, reason: '槽位 id 有重复');
    expect(ids, List.generate(42, (i) => i + 1));

    final kt = _read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt');
    // 这条检查**故意**脆：循环变量一改名（i → slot）它就会红，而那是假警报 ——
    // 拼名规则没变，只是承接它的字面量换了写法。**不要**改成宽容的正则去消这个红：
    // `"wg_m_slot${i + 1}"` 是它与布局 `wg_m_slot1..42` 逐字对齐的唯一凭据。
    expect(kt.contains(r'"wg_m_slot${i + 1}"'), true,
        reason: 'Kotlin 的槽位名拼法必须与布局里的 id 逐字一致');

    final m = RegExp(r'REQ_SLOTS_PER_WIDGET\s*=\s*(\d+)').firstMatch(kt);
    expect(m, isNotNull, reason: 'WidgetRenderer.kt 里找不到 REQ_SLOTS_PER_WIDGET');
    expect(int.parse(m!.group(1)!), greaterThanOrEqualTo(43),
        reason: 'Root + 42 格 = 43 个槽位；基数不够时末格会进位撞上下一个实例的 Root');
  });

  test('三张卡的 provider 与刷新广播都在 manifest 里显式声明，4×2 已移除', () {
    // 先剥 XML 注释再断言（仓库坑 #7）；自证：注释里出现 WorkWidgetProvider 不算。
    expect(
        _stripXmlComments('<!-- .WorkWidgetProvider @xml/widget_work_info -->')
            .contains('WorkWidgetProvider'),
        false,
        reason: '_stripXmlComments 没把注释剥掉 —— 后面的 manifest 断言就是假的');
    final rawManifest = _read('android/app/src/main/AndroidManifest.xml');
    expect(rawManifest.contains('<!--'), true, reason: 'manifest 没有注释？护栏自证失效');
    final manifest = _stripXmlComments(rawManifest);
    for (final cls in [
      '.WeekStripWidgetProvider',
      '.TodayCardWidgetProvider',
      '.MonthWidgetProvider',
      '.WidgetRefreshReceiver',
    ]) {
      expect(manifest.contains('android:name="$cls"'), true,
          reason: 'release 开 R8，只被代码引用的类会被裁掉 —— $cls 必须显式声明');
    }
    for (final info in [
      'widget_week_strip_info',
      'widget_today_info',
      'widget_month_info',
    ]) {
      expect(manifest.contains('@xml/$info'), true,
          reason: '缺 $info 的 meta-data 时那张卡拿不到 appwidget-provider 声明');
    }
    // 4×2 工资工时卡已下线（并入今日卡）：manifest 里不许再出现它的 receiver / 资源。
    expect(manifest.contains('.WorkWidgetProvider'), false,
        reason: '4×2 WorkWidgetProvider 已下线，选择器里不该再出现第 4 张卡');
    expect(manifest.contains('@xml/widget_work_info'), false);
    // 用户授权清理后的死文件必须已不存在（防止被误恢复）。
    for (final gone in [
      'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WorkWidgetProvider.kt',
      'android/app/src/main/res/xml/widget_work_info.xml',
      'android/app/src/main/res/layout/widget_work_card.xml',
      'android/app/src/main/res/layout/widget_preview_work.xml',
      'android/app/src/main/res/drawable/widget_preview_work_img.xml',
      'android/app/src/main/res/drawable/widget_preview_block.xml',
    ]) {
      expect(File(gone).existsSync(), false, reason: '$gone 已随 4×2 清理删除');
    }
  });

  test('三份 info.xml：不可拉伸，且 min 尺寸与 targetCell 同源（70n-30）', () {
    // (文件, 格宽, 格高)；2026-12-23 批次 2 起三张卡，今日卡因并入工作/工资块升到 4×4
    // （真机最坏组合在 4×3 装不下，见 docs/decisions/widget.md 批次 2）。
    const cards = [
      ('widget_week_strip_info.xml', 4, 1),
      ('widget_today_info.xml', 4, 4),
      ('widget_month_info.xml', 4, 5),
    ];
    for (final (file, w, h) in cards) {
      // 剥注释后再断言（同上，仓库坑 #7）：注释里解释尺寸公式不算声明。
      final xml = _stripXmlComments(_read('android/app/src/main/res/xml/$file'));
      expect(xml.contains('android:resizeMode="none"'), true,
          reason: '$file 必须是固定尺寸 —— 这是本轮重做的核心');
      expect(xml.contains('android:targetCellWidth="$w"'), true,
          reason: '$file 的 targetCellWidth 应当是 $w');
      expect(xml.contains('android:targetCellHeight="$h"'), true,
          reason: '$file 的 targetCellHeight 应当是 $h');
      expect(xml.contains('android:minWidth="${_cellsToDp(w)}dp"'), true,
          reason: '$file 的 minWidth 应当是 ${_cellsToDp(w)}dp（Android 12 以下只认它）');
      expect(xml.contains('android:minHeight="${_cellsToDp(h)}dp"'), true,
          reason: '$file 的 minHeight 应当是 ${_cellsToDp(h)}dp');
    }
  });

  // 这条是 2026-09-29 用户反馈的护栏：把「前夜改成休班之后，桌面小组件的字**重影**」
  // （OPPO / vivo 等机型，开发机上复现不出来）。
  //
  // 根因在宿主的 **reapply** 路径：桌面收到同一个布局 id 的 RemoteViews 时，不会重新
  // inflate，而是把整串动作在**已经在的那棵视图树**上重放一遍，而 `AppWidgetHostView`
  // **不会**替你清空子视图。于是每渲染一次就往同一个容器里再 addView 一个格子，
  // 分子视图在 FrameLayout / LinearLayout 里**叠在一起**（格子根是 match_parent，
  // 不是把后者挤开）。内容一样时看不出来（只是稍微糊一点、胶囊深一档），一旦某格的
  // 内容变了 —— 比如按天改班把「前夜」改成「休班」—— 旧层的字就露出来了。
  //
  // 为什么只有部分机型中招：新一些的 AOSP / 启动器会**回收**已加进去的子视图
  // （`canRecycleView`，Android 12 起进了 CTS），刚好把这个缺陷盖住；旧框架与厂商
  // 分叉会老老实实再加一个。所以「开发机上没问题」**不能**当作这条不存在。
  //
  // `RemoteViews.addView` 的官方文档写的就是这条：宿主可能回收布局，
  // 要用 `removeAllViews(int)` 清掉已有的子视图。
  test('每处 addView 的容器都先被 removeAllViews 清过', () {
    final kt = _read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt');
    // 取每处 `addView(<容器>, ...)` 的第一个实参（容器表达式）。
    final containers = RegExp(r'addView\(([^,]+),\s')
        .allMatches(kt)
        .map((m) => m.group(1)!.trim())
        .toList();
    // 先确认这条护栏自己没瞎：扫不到东西时它必须红，而不是静默通过。
    expect(containers.length, greaterThanOrEqualTo(4),
        reason: '只扫到 ${containers.length} 处 addView —— 要么渲染器被重构了，'
            '要么这条正则匹配不到新的写法，两种情况都要人来重新对一遍');
    for (final c in containers) {
      final add = kt.indexOf('addView($c,');
      final clear = kt.indexOf('removeAllViews($c)');
      expect(add, greaterThanOrEqualTo(0),
          reason: '正则取到的容器名 $c 在文件里找不到对应的 addView 调用 —— '
              '这条护栏自己跟源码对不上了，先修它');
      // **顺序是这条不变量的一半，别只查「出现过」。** 先加后清同样是坏的：
      // 那会把刚填进去的子视图又清掉，槽位渲染成空的。而且写成「顺序反了」时
      // 「文件里出现过 removeAllViews(x)」照样成立 —— 那种检查抓不到它。
      expect(clear, greaterThanOrEqualTo(0),
          reason: '容器 $c 被 addView 塞了子视图，却从没被 removeAllViews 清过 —— '
              '宿主 reapply 时每刷一次就叠一层，症状是内容变化后出现重影');
      expect(clear, lessThan(add),
          reason: '容器 $c 的 removeAllViews 出现在了它的 addView **之后** —— '
              '先加后清会把刚填进去的那份又清掉，槽位渲染成空的');
    }
  });
  // 锚点是**每个实例一份**的落盘状态（「这张卡现在翻到哪个月」）。它的失效方式是
  // **静默**的：删卡时不清，系统把 widgetId 复用给下一张卡，新卡一上来就停在上一张
  // 卡翻到的月份上 —— 不报错、不崩，只是「我的小组件怎么是 11 月？」。
  //
  // 这条只能扫源码：Kotlin 在这个仓库里没有可跑的测试目标（真机是唯一的眼睛，
  // 所以它同时出现在实施计划的真机清单里）。
  test('翻月锚点：删卡要清、键名只有一处拼', () {
    final base = _read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/ShiftWidgetBase.kt');
    expect(base.contains('clearMonthAnchors'), true,
        reason: 'ShiftWidgetBase.onDeleted 必须清掉被删实例的月份锚点 —— '
            'widgetId 会被系统复用，不清就是「新卡片继承上一张卡的月份」');

    final store = _read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetStore.kt');
    expect(store.contains(r'"month_$widgetId"'), true,
        reason: '锚点的键名必须由一处拼出来（month_<widgetId>），'
            '读写各拼一遍迟早会出现「写的和读的不是一个键」这种静默失效');
  });
  // 标题行的两枚箭头靠 **id 拼名 + 一个跨语言的常量** 接起来：id 在布局里、
  // 取它在 Kotlin 里、action 字符串在发送端与接收端各写一遍（Kotlin 之间没有共享通道
  // 的检查）。这三处任意一处歪掉都是静默的：箭头画出来但点了没反应、或者点了没人接。
  test('翻月箭头：id 齐全、action 两边一致、requestCode 落在广播池空段', () {
    final xml = _read('android/app/src/main/res/layout/widget_month_card.xml');
    for (final id in ['wg_m_prev', 'wg_m_title', 'wg_m_next']) {
      expect(xml.contains('@+id/$id'), true, reason: '布局里缺 $id');
    }

    final kt = _read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt');
    for (final id in ['wg_m_prev', 'wg_m_next']) {
      expect(kt.contains('R.id.$id'), true, reason: '渲染器没有往 $id 上挂东西');
    }

    // action：**字面量只许出现在接收端**（它是这条广播的线上格式，值钉在下面），
    // 发送端必须引用那个常量。
    //
    // 别改成「两边各写字面量再比对」：实现上发送端引用的是同一个 `const val`，
    // 编译器管得着这种引用 —— 唯一会静默失效的写法是**有人在渲染器里手抄一遍字符串**，
    // 所以这里钉的正是「它是引用、不是手抄」。
    final rx = _read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRefreshReceiver.kt');
    expect(rx.contains('WIDGET_MONTH_STEP'), true, reason: '接收端没有处理翻月 action');
    expect(rx.contains('com.daoban.shiftassistantpro.WIDGET_MONTH_STEP'), true,
        reason: 'action 的线上值不许悄悄改');
    expect(kt.contains('WidgetRefreshReceiver.ACTION_MONTH_STEP'), true,
        reason: '渲染器必须引用接收端那个常量，不许把 action 字符串再手抄一遍');

    // requestCode：新基数必须落在既有广播池占用**之上**。已知占用（AGENTS 的
    // 「requestCode 池」那条）：班次闹钟 0..600、自定义闹钟 10000..11000、
    // 待办提醒 20000..39999、重复待办 40000..41999、选铃声 40071、刷新闹钟 40081。
    final m = RegExp(r'WIDGET_MONTH_REQ_BASE\s*=\s*([\d_]+)').firstMatch(kt);
    expect(m, isNotNull, reason: 'WidgetRenderer.kt 里找不到 WIDGET_MONTH_REQ_BASE');
    final base = int.parse(m!.group(1)!.replaceAll('_', ''));
    expect(base, greaterThan(42000),
        reason: '基数 $base 落在既有广播池的号段里 —— 撞号的症状是「点这张卡的箭头、'
            '那张卡翻页」（Intent.filterEquals 不比 extras）');
    expect(RegExp(r'WIDGET_MONTH_REQ_BASE\s*\+\s*widgetId\s*\*\s*\d+\s*\+')
            .hasMatch(kt), true,
        reason: '编号必须逐实例、逐方向展开（形如 BASE + widgetId * 步长 + 方向），'
            '两个实例共用一个 requestCode 就会互相翻页');
  });
}
