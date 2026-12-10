// app/lib/core/design_tokens.dart
import 'package:flutter/material.dart';

/// 设计令牌单一事实来源。所有组件的颜色/圆角/间距/动效/玻璃配方/排版一律引用这里，
/// 禁止在 feature 层内联 magic number。
class AppTokens {
  AppTokens._();

  // ── 颜色：中性背景 + 文字（明/暗各一套） ──
  static const Color bgLight = Color(0xFFF5F6FA);
  static const Color bgDark = Color(0xFF0B0B10);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceDark = Color(0xFF16161E);
  static const Color inkLight = Color(0xFF111118);
  static const Color inkDark = Color(0xFFF2F2F7);
  static const Color inkMutedLight = Color(0xFF6E6E82);
  static const Color inkMutedDark = Color(0xFF9A9AB0);

  // ── 语义色 ──
  static const Color danger = Color(0xFFE53935);
  static const Color success = Color(0xFF4ADE80);
  static const Color holiday = Color(0xFFE53935);

  /// 「这天有备注」的格子角标（v0.14.14）。
  ///
  /// 用户 2026-12-11 拍板：**深蓝**，不要红色（「红色感觉太显眼了」）。
  /// 写成固定角色色、不用 `colorScheme.primary`：主色调是用户可换的
  /// （橙 / 青 / 玫红都在盘里），而这个标记该在任何主题下都是同一个蓝。
  /// 取值与默认主色 `AppColors.primary` 相同。
  static const Color noteMark = Color(0xFF4F5BE8);

  // ── 统计图表（v0.13.17，v0.13.19 精修） ──
  //
  // 「上班」用主题主色、「休息」用 `inkMuted`，跟着主题走；这四颗是只在图表里
  // 出现的语义色：加班（紫）、请假（暖）、无班次（中性深）、未排班（中性浅）。
  // 写进令牌而不是在 `features/stats` 里内联 `Color(0x…)`（D1）。
  static const Color chartOvertime = Color(0xFF7B6CF6);
  static const Color chartLeave = Color(0xFFF2A93B);
  static const Color chartBlank = Color(0xFF8A8FA3);
  static const Color chartUnscheduled = Color(0xFFB9BDCC);

  /// 环形图的环宽。与 132 的外径配着看（内径约 100，中间足够放两行字）。
  static const double chartRing = 16;

  /// 环形图段与段之间**肉眼可见**的缝隙（逻辑 px）。
  ///
  /// 圆头描边各自向端点外长半个环宽，所以角间隙要按 `(chartRing + 它) ÷ 半径`
  /// 算，少了这一项两个圆头正好相切、「呼吸」实际是 0（2026-11-23 评审抓出）。
  static const double chartSegmentGap = 4;

  /// 图表底轨 / 网格线：派生收在这一处，界面层不必写 `onSurface.withValues`（D2）。
  static Color chartTrack(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08);

  /// 数字等宽：指标值、图例百分比、月工时在翻月 / 翻年时不会左右跳位。
  static const List<FontFeature> tabularFigures = [FontFeature.tabularFigures()];

  // ── 圆角 ──
  static const double radiusS = 12;
  static const double radiusM = 16;
  static const double radiusL = 22;
  static const double radiusXL = 28;

  /// 胶囊圆角：高度的一半。用于导航胶囊、开关轨道、分段滑块，以及
  /// 信息卡左侧那根 6dp 色条这类「细长条」。
  static BorderRadius pillOf(double height) =>
      BorderRadius.all(Radius.circular(height / 2));

  // ── 间距：两套刻度 ──
  //
  // 「节奏」用于分隔两个**板块**：页面留白、区块间距、卡片内边距、列表行。
  // 4px 栅格。判据是「这个间距在分隔板块，还是在贴合一个控件内部的两个元素」。
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 20;
  static const double space2xl = 24;
  static const double space3xl = 32;

  // 「光学」用于**一个控件内部**两个元素的贴合：图标与文字之间、小胶囊的
  // 上下内边距。硬套 4px 会让图标显得脱开、胶囊显得臃肿，所以单独留四档。
  static const double gapHair = 2;
  static const double padChipV = 3;
  static const double gapIconText = 6;
  static const double gapIconTextLg = 10;

  // ── 玻璃模糊 sigma ──
  static const double blurCard = 18;
  static const double blurPanel = 24;

  /// 底栏那枚玻璃胶囊的模糊半径（逻辑像素）。
  ///
  /// **比 [blurPanel] 小一半是有意的**：胶囊边缘要做真折射，而折射只有在背景
  /// **还有结构**时才看得见 —— 模糊半径一旦接近或超过折射带宽度，背景先被糊成
  /// 一张平色纸，位移上去等于没位移（v0.12.8 实测底栏带内最大差只有 10/255）。
  /// 底栏底下本来就有内容穿过（滚动时那圈边缘会把它们掰弯），这一档把它留住。
  static const double navRefractSigma = 12;

  // ── 时长（非弹簧过渡） ──
  static const Duration durFast = Duration(milliseconds: 120);
  static const Duration durMed = Duration(milliseconds: 220);
  static const Duration durSlow = Duration(milliseconds: 340);

  /// 响铃界面的**入场动画**时长：一次性控制器（`alarm_ringing_screen.dart` 里
  /// `_enter.forward()`），驱动 FadeTransition / ScaleTransition 的淡入与放大。
  ///
  /// 注意它**不是**背景光晕的循环周期 —— 真正的光晕循环是
  /// `core/theme/animated_background.dart` 里另一个 26s 的 `repeat()`，
  /// 本轮未纳入令牌（范围外）。
  static const Duration durRingEnter = Duration(milliseconds: 650);

  /// 玻璃浮层的**入场 / 退场**时长（`showGlassDialog` / `showGlassSheet` 用）。
  ///
  /// **两条分开是有意的。** `showDialog` 自带的 `DialogRoute` 只有一个 150ms：
  /// 进场读不出「从模糊里凝出来」，退场又嫌它拖。进场要够从容才看得清那一下，
  /// 退场快一点免得挡路。
  static const Duration durGlassIn = Duration(milliseconds: 300);
  static const Duration durGlassOut = Duration(milliseconds: 200);

  // ── Q 弹弹簧 + 缩放 ──
  static const SpringDescription qSpring =
      SpringDescription(mass: 1, stiffness: 400, damping: 16);
  static const double pressScale = 0.96;
  static const double pillGrow = 1.06;

  /// 液态档透镜的弹簧：**三条分开**，因为它们各自要的手感不同。
  ///
  /// 提起与落下用的是 **Apple 自己的数字**（UIKitCore 逆向出来的：Lift ζ=0.625 /
  /// response 0.27s，Unlift ζ=0.7 / response 0.5s；`ω = 2π / response`）。
  /// **两条方向不同是有意的** —— 提起要跟手、落下要从容，苹果自己也是这么分的。
  /// 用户 2026-10-01 的原话是「点按吸附过去太快、不够优雅」，而在此之前我用的是
  /// 一条 ω=38（≈快一倍）的弹簧。
  ///
  /// 位置那条（点按换页时滑过去）取 ω=26 / ζ=0.68：落回约 200ms，是用户挑的档。
  ///
  /// ⚠️ **别拿连续解的理论公式去调**：按 16ms 一帧的半隐式欧拉跑出来阻尼比理论重
  /// 得多（照公式填的 ζ=0.72 过冲实测是 0.00%）。这几个数是在**与实现同一套离散
  /// 格式**上扫出来的，护栏在 `test/liquid_lens_test.dart`。
  static const double lensLiftOmega = 23.3; // 2π / 0.27s（Apple Lift）
  static const double lensLiftZeta = 0.625;
  static const double lensDropOmega = 12.6; // 2π / 0.50s（Apple Unlift）
  static const double lensDropZeta = 0.70;
  static const double lensSlideOmega = 26.0;
  static const double lensSlideZeta = 0.68;

  /// 形变强度那条弹簧。
  ///
  /// **形变不能直接用瞬时速度。** 瞬时速度是一根毛刺，直接拿它当形变，观感就是
  /// 「起步啪一下到满、停下啪一下归零」—— 机械感的全部来源。过一条弹簧，形变就有
  /// 惯性和回弹：起步时冲一点、停下时拖一条尾巴，那才读作「Q 弹」。
  ///
  /// ω=30 / ζ=0.62：过冲约 9.5%，包络衰减到 2% 约 210ms —— 尾够长但不拖沓。
  /// ζ 取 0.62 而不是临界阻尼 1.0，正是为了留下那点过冲。
  static const double lensStretchOmega = 30.0;
  static const double lensStretchZeta = 0.62;

  /// 图标的「被透镜边缘挤过去」有多少：横向压扁 / 纵向拉长各这么多（峰在边缘）。
  static const double lensIconPinch = 0.20;

  /// 图标被朝远离透镜中心的方向推多少（逻辑 px，峰在边缘）。
  static const double lensIconPush = 5.0;

  /// 边缘权重的高斯宽度（以「到透镜边缘的距离 ÷ 半宽」为单位）。
  ///
  /// **峰值在边缘、不在中心** —— 厚透镜中间是平的、只有边缘那圈曲率在折光，
  /// 所以图标躺在透镜正中时几乎不变形（用户 2026-10-01 指出的）。
  /// 0.45 让「有值」的范围落在 t ∈ [0.55, 1.45]，也就是透镜边缘那一圈。
  static const double lensIconRingSigma = 0.45;

  /// 光谱环的线宽（与压在它上面的白芯）。
  ///
  /// **4.5 → 2.4**（2026-10-01）：它原来是一条**等宽**的彩色描边，而用户的原话是
  /// 「现在给我的感觉就像在这个滑块的边缘加了一层彩带一样。我们想要的是加一层
  /// 折射的光晕」。等宽 + 硬边正是「彩带」读感的来源，所以这条收细、让位给
  /// 底下那两层光晕（见 [lensHaloWidth]）。
  static const double lensRingWidth = 2.4;
  static const double lensRingCoreWidth = 1.0;

  /// **折射光晕**：同一条扫掠渐变，画得又宽又糊。
  ///
  /// 这一层是消掉「彩带」读感的关键 —— 一条等宽、带硬边的彩色描边读作「贴在表面
  /// 的彩带」；**从边缘往里化开、没有硬边**的一层才读作「光在玻璃里」。
  ///
  /// 它挂在本体那层 `ClipPath` 底下（`LiquidLens` 的 `body`），所以外半边被裁掉，
  /// **只往轮廓里面散**；往外那一份由 [lensGlowWidth] 那层单独负责。
  ///
  /// 两层、色相各偏一点（−30° 与 +22°）：真色散会把光谱**摊开**，同一处边缘能
  /// 看到相邻的两个色调。一层的话仍然只是「一个颜色一个位置」。
  static const double lensHaloWidth = 10;
  static const double lensHaloBlur = 3;
  static const double lensHaloInnerWidth = 6;
  static const double lensHaloInnerBlur = 2;

  /// **外溢光晕**：画在裁剪**之外**那一层，往外也散一点。
  ///
  /// 本体画不到轮廓外面（那正是「只往内散」的实现方式），所以要单开一层 ——
  /// 与浮起阴影同一层位。用户 2026-10-01：「往外也散一点」。
  ///
  /// 代价是那枚水滴的轮廓会被一圈很淡的颜色裹住 —— 那是**有意**的，真的折射也会
  /// 在玻璃边外侧留下一条亮边。
  static const double lensGlowWidth = 8;
  static const double lensGlowBlur = 3;

  /// 彩边与光晕「**亮起来**」那条弹簧。
  ///
  /// 用户 2026-10-01：「彩边出现得太突然了。我的手不动它时没有，一动它就突然
  /// 出来了。能不能给它加个过渡动画，或者让它渐变出来？以及咱们手停下来的时候，
  /// 也得有点过渡，不要突然就没了。」
  ///
  /// 所以亮度也**不能直接跟瞬时速度走** —— 那是个「在不在动」的开关，一两帧就
  /// 跨过去了。过一条弹簧才有渐入渐出。
  ///
  /// **亮起与熄灭是两条**（和「提起 / 落下」同一条老规矩，Apple 也是这么分的）：
  ///   亮起 ω=26 / ζ=0.72 —— 上升约 90ms（跟手，不拖沓）；
  ///   熄灭 ω=12 / ζ=0.85 —— 包络 τ ≈ 100ms，约 320ms 淡尽（从容，不「啪」地断）。
  static const double lensLitOmega = 26.0;
  static const double lensLitZeta = 0.72;
  static const double lensUnlitOmega = 12.0;
  static const double lensUnlitZeta = 0.85;

  /// 光谱环「一动就满」的速度阈值（px/s）。
  ///
  /// 用户 2026-10-01：「彩色边缘不明显，还是恢复成一动就直接达到满效果吧。现在是
  /// 跟随速度越快效果才越明显，但这样几乎看不出来。本来它这个效果范围就不大。」
  ///
  /// 在此之前环的亮度是 `× clamp(|v| / lensVelocityRef)` —— 要甩到 700px/s 才满，
  /// 而常态拖动就在那个数上下，于是它长期停在半亮，等于一直是淡的。
  ///
  /// **这个数说的是「动不动」，不是「多快」**：60px/s（约合一格滑 1.5 秒）就封顶。
  /// 门因此从「速度表」换成了「开关」；留一小段斜坡只是不让慢速收尾时眨一下，
  /// 不是「越慢越淡」。
  static const double lensRingFullSpeed = 60;

  /// 弹簧一步积分允许的最大时间跨度。
  ///
  /// **它住在令牌表里不是因为它是个「时长」** —— 它是数值积分的步长上限，
  /// 与 durFast / durMed 那种过渡时长毫无关系。搬进来的唯一理由是
  /// `design_tokens_test` 会扫 `lib/core/glass/`，而它扫的是**写法**
  /// （`Duration(milliseconds: …)`），不是语义。
  ///
  /// **16ms** —— 也就是「一步最多积分一帧」。
  ///
  /// ⚠️ **别按「半隐式欧拉的失稳门槛」去定它。** 那个门槛（`dt > 2 / ω`，ω = 38
  /// 时是 53ms）只是**临界**，实际可用的步长要严得多。第一版按它取了 48ms，结果
  /// 在 40ms 一帧的测试里**弹簧直接发散**：实测速度冲到 2528 格/s（≈ 22.7 万 px/s），
  /// 透镜被甩到屏幕外几千像素去。生产上 60Hz 是 16.7ms，而**掉帧时 40ms 就会炸** ——
  /// 那正是这个封顶存在的理由。
  ///
  /// 取 16ms 之后：满载掉帧时动画走得慢一点（那正是想要的），120Hz 下完全不受影响。
  static const Duration lensMaxStep = Duration(milliseconds: 16);

  /// 透镜按住时比静止宽多少（逻辑 px）。
  ///
  /// 与 [navLensProtrude]（10，纵向）**同量级是有意的**：透镜是一枚「鼓起来的
  /// 水滴」，不是一张「被拉长成条」的贴纸 —— 纵横两个方向一起长，才读得出体积。
  static const double lensLiftWidth = 10;

  /// 拖动时形状拉伸的**归一化速度**（px/s）。
  ///
  /// 速度到这个值时拉伸达到满档（宽 +[lensStretch]、高 −[lensSquash]）；再快也不更多
  /// —— 甩得越猛形状越夸张并不是更真，只是更闹。
  ///
  /// **1500 → 700 → 900**（2026-10-01）。中间那一次 700 其实**从来没生效过**：
  /// `_onTick` 里那个 `max(dt, 16ms)` 的地板在 120Hz 上把速度算成了真实值的一半，
  /// 于是 700 在这台机器上表现为 1400。地板撤掉之后 700 才会真正落到手上，
  /// 那比用户见过的任何一版都强一倍，所以取 900 —— 约合「一格在 100ms 内划过」，
  /// 常态拖动就到得了。**这是这一版唯一一个凭手感定的数**，一改就见效。
  static const double lensVelocityRef = 900;

  /// 形变：沿运动方向拉长多少、垂直方向压扁多少（比例）。
  ///
  /// 压扁这一档 **0.12 → 0.08**（2026-10-01），因为原来的乘法顺序有个几何缺陷：
  /// 凸出被乘在压扁里面，于是速度一上来透镜就沉回胶囊（见 [navLensProtrude]）。
  /// 顺序修好之后 0.12 仍然会在满速时把凸出吃到只剩 0.88px，所以一并收小。
  static const double lensStretch = 0.20;
  static const double lensSquash = 0.08;

  /// 按住多久才算「提起」。
  ///
  /// 这一条是**交互契约的闸门**（用户 2026-10-01）：「点一下滑块自动过来、然后切页；
  /// 长按滑块自动吸附、松手才切到它最终所在的区域」。110ms 落在一次干脆的点按
  /// （约 60–90ms）与一次有意的按住之间 —— 短于它，透镜只是**滑过去**、不提起；
  /// 长于它，才吸附到手上、放大、凸出胶囊。
  ///
  /// **「凸出胶囊」因此是「按住」的专属信号** —— 这正是用户那句「应该是按住的
  /// 时候，它比胶囊大」的可执行形式。
  static const Duration lensHoldDelay = Duration(milliseconds: 110);

  // ── 排版：角色令牌 ──
  //
  // 令牌即完整样式（字号 + 字重 + 行高）。界面层只写角色名，不写 fontSize /
  // fontWeight；颜色由调用处 `copyWith(color:)` 覆盖 —— 同一个角色在不同底色上
  // （尤其班次色块）要取不同的可读色，所以颜色不进令牌。
  //
  // 名字说的是「什么时候用它」，不是「它多大」。这也是为什么不再按
  // fontLead / fontBody 那样按尺寸命名：按尺寸命名会让人挑「最像的那个大小」，
  // 12.5 / 13.5 / 14.5 / 15 / 22 就是这么来的。
  //
  // 一个角色内的个别变化走 `copyWith`，不另立令牌（格子里的「今天」加粗、
  // 选择器选中项加粗、导航标签选中态、调休日「班」标记转主色）。
  static const TextStyle ringClock =
      TextStyle(fontSize: 84, fontWeight: FontWeight.w800, height: 1.0);
  static const TextStyle pageTitle =
      TextStyle(fontSize: 28, fontWeight: FontWeight.w700);
  static const TextStyle bigNumber =
      TextStyle(fontSize: 24, fontWeight: FontWeight.w700);
  static const TextStyle dialogTitle =
      TextStyle(fontSize: 20, fontWeight: FontWeight.w600);
  static const TextStyle sectionTitle =
      TextStyle(fontSize: 18, fontWeight: FontWeight.w700);
  static const TextStyle cellDate =
      TextStyle(fontSize: 18, fontWeight: FontWeight.w600, height: 1.15);

  /// 日历格子上「有班次」那套排布用的日期字号。
  ///
  /// 有班次时日期不再是格子里的主角 —— 班次胶囊才是，所以日期降成左上角的
  /// 定位标记，比无班次排布里的 [cellDate] 小一档。字号差别也是这排布的
  /// 一部分：日期一缩小、胶囊一放大，「这格是什么班」一眼就出来了。
  static const TextStyle cellDateSm =
      TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.15);

  /// 日历格子里班次胶囊的文字。整格内容会按格子高度等比缩放，这是基准值。
  ///
  /// 用 w700 而不是更重的字重：设计规格把 w800 留给响铃大时钟与「今天」徽章，
  /// 胶囊靠**字号 + 底色**取得分量，不靠再压一档字重。
  ///
  /// 13 是 v0.7.2 从 15 调下来的；12 是 v0.7.3 再收一档 —— 两个字时胶囊仍会
  /// 顶到格子邊（左右只剩 1.5px），连滑块一起看很挤。
  static const TextStyle cellShift =
      TextStyle(fontSize: 12, fontWeight: FontWeight.w700, height: 1.15);

  static const TextStyle titleStrong =
      TextStyle(fontSize: 16, fontWeight: FontWeight.w700);
  static const TextStyle labelStrong =
      TextStyle(fontSize: 14, fontWeight: FontWeight.w700);
  static const TextStyle rowPrimary =
      TextStyle(fontSize: 14, fontWeight: FontWeight.w500);
  static const TextStyle rowSecondary =
      TextStyle(fontSize: 13, fontWeight: FontWeight.w400);
  static const TextStyle labelSecondary =
      TextStyle(fontSize: 13, fontWeight: FontWeight.w600);
  static const TextStyle microStrong =
      TextStyle(fontSize: 12, fontWeight: FontWeight.w700, height: 1.15);
  static const TextStyle microLabel =
      TextStyle(fontSize: 12, fontWeight: FontWeight.w600);
  static const TextStyle microText =
      TextStyle(fontSize: 12, fontWeight: FontWeight.w400);
  static const TextStyle tinyLabel =
      TextStyle(fontSize: 11, fontWeight: FontWeight.w400, height: 1.15);

  /// 按比例放大/缩小一个角色令牌，其余属性（字重、行高）原样保留。
  ///
  /// 给**日历格子**用：格子的高度是按剩余空间算出来的，同一台设备上会随月份
  /// 行数、信息卡高度浮动，而字号是写死的 —— 格子长高、字不跟着长，格子里就
  /// 空出一大块，字看着就小。所以格子里的字要按格子尺寸等比缩放。
  ///
  /// 缩放系数由调用方按格子高度算好并夹住上下限，这里只做派生。字号走
  /// `t.fontSize! * s` 而不是字面量，是守门测试要求的（`fontSize:` 后跟数字
  /// 直接报红，见 `design_tokens_test.dart`）。
  static TextStyle scaled(TextStyle t, double s) =>
      t.copyWith(fontSize: t.fontSize! * s);

  // ── 图标尺寸：三档 ──
  static const double iconSm = 16;
  static const double iconMd = 20;
  static const double iconLg = 24;

  /// **实心面的主色** —— 压到「白字刚好过 AA」为止，能不动就不动。
  ///
  /// 为什么需要它：**白字/白图标压在实心主色上**的那些面（主按钮、弹窗动作钮、
  /// 导航选中、分段器滑块、待办那颗悬浮按钮、勾选块、液态档的玻璃滴）里，
  /// `teal` / `orange` 两颗主色配白字是**到不了 AA 的**（teal 2.63、orange 2.55）。
  ///
  /// ## 力度：**按需压，不搞一刀切**（v0.11.22 收的）
  ///
  /// v0.11.21 第一版是**一律**「明度 × 0.62」—— 不问原来多深都再砍四成。可默认
  /// 那颗蓝配白字本来就有 **5.26:1**，根本不需要压，被砍成 11.35:1，浅色档下
  /// 那块面看着就是一块黑（用户 2026-10-15 真机：「浅色模式下太暗了」「胶囊的颜色
  /// 之前是稍微浅一点的颜色，挺好看的」）。现在的规则是**它在定义上不可能压过头**：
  /// 本来就够的主色原样返回，不够的压到**刚过线**就停。
  ///
  /// ⚠️ **判据落在「真正画出来的那一层」** —— 渐变最浅的那一端（0.92 不透明度）
  /// 压在白底上是白字最不利的一点，线取 4.52（AA 4.5 + 8 位取整的余量）。
  ///
  /// **只用在「压着白内容」的实心面上**；主色做文字色 / 图标色 / 描边 / 淡染底
  /// （日历选中块、「今天」那一格、CapsuleRim 之类）**照旧用 `colorScheme.primary`** ——
  /// 那些地方压的不是白字，压深反而会让整套配色偏暗。
  static Color solidAccent(Color accent) {
    // **本来够就一个像素都不动**（默认那颗蓝配白字 5.26:1，根本不需要压）。
    if (_whiteFitsOnSolid(accent)) return accent;

    // 不够才压，而且**压到刚好够就停** —— 再亮一档就不够了。
    final hsl = HSLColor.fromColor(accent);
    var lightness = hsl.lightness;
    while (lightness > 0) {
      lightness -= _solidStep;
      final candidate = hsl.withLightness(lightness.clamp(0.0, 1.0)).toColor();
      if (_whiteFitsOnSolid(candidate)) return candidate;
    }
    return hsl.withLightness(0.0).toColor();
  }

  /// 实心面渐变**最浅的那一端**的不透明度（`accentGradient` 的第二端）。
  static const double _solidBottomAlpha = 0.92;

  /// 压深的搜索步长（HSL 明度）。0.004 ≈ 8 位通道上的一次跳动。
  static const double _solidStep = 0.004;

  /// 白字压在实心面上要到的线。WCAG AA 是 4.5，留 0.02 给 8 位取整。
  static const double _solidInkTarget = 4.52;

  /// 白字压在 [surface] 上过不过 AA —— 按渐变**最浅**的那一端、压在**白底**上算
  /// （白底是最坏情况：底越暗对比度越高）。
  static bool _whiteFitsOnSolid(Color surface) =>
      contrastRatio(
        Colors.white,
        Color.lerp(surface, Colors.white, 1 - _solidBottomAlpha)!,
      ) >=
      _solidInkTarget;

  /// 实心面的填充（按钮 / 导航选中 / 填充条用）：[solidAccent] 那一档主色，
  /// 顶 1.0 → 底 0.92（**按需压深**，本来就够的主色就是原色本身）。
  ///
  /// 以前是「原主色 0.85 → 0.50」的两端半透明渐变，两个问题：**① 压在白卡上，
  /// 连 primary 的渐变尽头都只有 2.1:1**（半透明的 50% 端几乎是一层淡色），
  /// ② 底下那 0.50 端让 `teal`/`orange` 这类浅主色上的白字彻底读不出来。
  /// 现在两端都接近不透明，白字在**整条渐变上**都过 AA —— 而且是**按需**过：
  /// 底色的深浅由 [solidAccent] 只压到刚好够，不再多压。
  ///
  /// ⚠️ **底端 0.92 这个半透明是刻意留的，不是漏改。** 压上去的文字色由
  /// [navForeground] / [onSolid] 按**纯 [solidAccent]** 算，实测五种主色两档主题
  /// 都过 AA（护栏在 `test/design_tokens_test.dart` 的「导航选中项的字色」与
  /// 「onSolid」两条）。曾经想把它改成「混 8% 黑」让它完全不透明 —— 那会让液态档
  /// 那枚凸出的透镜变成一块**实心色块**，`test/liquid_lens_test.dart` 的
  /// 「凸出来的应该还是玻璃」当场变红。玻璃要透，字要够黑够白，两件事分别由
  /// 这一条与 [onSolid] 负责，不要拿一条去顶另一条。
  static LinearGradient accentGradient(Color accent) {
    final solid = solidAccent(accent);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [solid, solid.withValues(alpha: 0.92)],
    );
  }

  // ── 真实饱和度：玻璃后面那层背景的处理 ──
  /// Rec.709 保亮度饱和度矩阵，s = 1.2。中性灰保持不动（三行各自加和为 1）。
  ///
  /// 玻璃**被看穿的背景**不只是变糊，还更浓、更艳 —— 这是真实液态玻璃最可辨识的
  /// 特征之一（除折射外）。以前这条是用 [glassTint] / [glassSurface] 那层白渐变
  /// **近似**的（见 `glass.dart` 的效果构成注释），现在是真的。
  ///
  /// ⚠️ **别去动 [glassTint] / [glassSurface] 的 alpha。** 一度以为「白渐变会把饱和度
  /// 抵消掉、该把 `blurOn` 那一支的 alpha 收一收」，实测**否掉了**：真正的限制因素是
  /// 背景本身近中性（本 App 的底色是刻意的极简黑白），把白收掉救不回来 ——
  /// 连 s=3.0 的对照实验也只有 6/255。而且那两个函数里 `blurOn == false` 那一支
  /// 是**省电档的观感**，动它会破坏「低内存机器行为一字不变」。
  ///
  /// 走 SDK 的 [ColorFilter.saturation] 而不是手抄那 20 个数：它的算式
  /// （`invSat * luminance + saturation`）与手抄那份**逐位相同**，但不会抄错。
  /// 不是 `const`（那是个 factory），所以只能是 `static final`。
  static final ColorFilter glassSaturation = ColorFilter.saturation(1.2);

  // ── 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） ──
  // 顶层 alpha 更高；blurOn=false（低端机/关高级材质）时整体更实。
  static List<Color> glassTint(bool isDark, bool blurOn) => isDark
      ? [
          Colors.white.withValues(alpha: blurOn ? 0.16 : 0.22),
          Colors.white.withValues(alpha: blurOn ? 0.07 : 0.12),
        ]
      : [
          Colors.white.withValues(alpha: blurOn ? 0.80 : 0.90),
          Colors.white.withValues(alpha: blurOn ? 0.45 : 0.72),
        ];

  static List<Color> glassSurface(bool isDark, bool blurOn) => isDark
      ? [
          Colors.white.withValues(alpha: blurOn ? 0.11 : 0.16),
          Colors.white.withValues(alpha: blurOn ? 0.04 : 0.08),
        ]
      : [
          Colors.white.withValues(alpha: blurOn ? 0.70 : 0.82),
          Colors.white.withValues(alpha: blurOn ? 0.34 : 0.60),
        ];

  static Color glassBorder(bool isDark) =>
      Colors.white.withValues(alpha: isDark ? 0.16 : 0.90);

  /// `GlassPill` 的**强调档**（`emphasis: true`）：期间条上那三颗可点的玻璃钮。
  ///
  /// 默认档在深色下是 0.22 → 0.06，压在近黑页面上读作一块暗灰；这一档抬到
  /// 0.30 → 0.12。**只给统计页期间条用**，默认档一个像素不动。
  static List<Color> glassTintEmphasis(bool isDark) => isDark
      ? [
          Colors.white.withValues(alpha: 0.30),
          Colors.white.withValues(alpha: 0.12),
        ]
      : [
          Colors.white.withValues(alpha: 0.98),
          Colors.white.withValues(alpha: 0.66),
        ];

  static Color glassBorderEmphasis(bool isDark) =>
      Colors.white.withValues(alpha: isDark ? 0.34 : 0.95);

  /// **紧凑芯片**档：顶部栏胶囊（`GlassPill` 默认档）与日历页那颗圆形图标钮
  /// （`calendar_screen.dart` 的 `_circleIcon`）。
  ///
  /// 与 `glassTint` 是**两套**，不是笔误：这两处面积小（40dp 级），白度要更高
  /// 才读得出「玻璃」；`glassTint` 那套是给整条胶囊 / 主按钮的。
  ///
  /// 此前这两个调用点各自手抄了一遍**完全相同**的数值（D4 记的「第四套配方」），
  /// 抄两遍的代价是一处改了另一处不动 —— 现在收敛到这里，改配方只改这一处。
  static List<Color> glassChipTint(bool isDark) => isDark
      ? [
          Colors.white.withValues(alpha: 0.22),
          Colors.white.withValues(alpha: 0.06),
        ]
      : [
          Colors.white.withValues(alpha: 0.95),
          Colors.white.withValues(alpha: 0.55),
        ];

  static Color glassChipBorder(bool isDark) =>
      Colors.white.withValues(alpha: isDark ? 0.28 : 0.95);

  static Color glassChipShadow(bool isDark) =>
      Colors.black.withValues(alpha: isDark ? 0.35 : 0.10);

  /// 压在**实心主色**芯片上的前景色（文字 / 图标）。
  ///
  /// 不是 `onSolid`：那个按底色自动选黑 / 白，用于「什么底都可能」的场合；
  /// 这里底永远是 `solidAccent`，前景永远是白（D3 的配方）。0.98 是这一档
  /// 一直在用的值，收进来只是为了让两处调用点不再各写一遍。
  static Color get glassChipInk => Colors.white.withValues(alpha: 0.98);

  /// **探针专用**：方向性边缘光的配色（顶部高光 → 底部收边）。
  ///
  /// 与 `CapsuleRimPainter` 配套，**不是产品代码**。
  ///
  /// 深浅两档**有意不同配方**，这是第一轮探针量出来的：
  /// 深色下背景暗，白色一端看得见 → 一圈「被点亮的玻璃边」，成立；
  /// 浅色下背景近白，**白的看不见、只有更暗的才看得见** —— 而更暗的用多了就变成
  /// 「一个灰框」（第一轮就是这么变差的）。所以浅色这一档只在底部轻收。
  ///
  /// ⚠️ **这两套配色的方向从 2026-10-01 起是「竖直」的，调用点必须配
  /// `Alignment.topCenter → bottomCenter`**（原来是 `topLeft → bottomRight`）。
  /// 对角线那版在**近方形的卡片**上读作「左上高光 + 右下收边」—— 它本来就是照卡片
  /// 量的；但底栏胶囊是 372×64（约 6:1），渐变轴几乎就是水平的，于是退化成
  /// **左端纯白、右端 10% 黑**。用户 2026-10-01 报的「浅色下胶囊左边很浅、几乎看
  /// 不清胶囊，右边有镜片效果」就是它：实测左缘 `rgb(251,250,251)`、右缘
  /// `rgb(203,199,204)`。左边那圈 **α=1.0 的纯白**既压在近白的底上看不见，
  /// 又把胶囊自己那条 14% 的深色轮廓线（[navBorder]）整个盖掉。
  ///
  /// 改成竖直之后 t 只跟 **y** 有关 → **左右结构性地完全一致**，且与宽高比无关
  /// （不是给 6:1 打补丁，是换掉那个依赖宽高比的模型）。浅色的白色峰值同时
  /// 从 1.0 压到 0.48：它不再盖掉轮廓线，左端轮廓因此回来。
  ///
  /// 不再掺主色：第一轮实测主色着色会把卡片洗成一块平色板，且 HIG 明确说
  /// 「实心填充会破坏液态玻璃的性格」。
  static List<Color> glassRimProbe(bool isDark) => isDark
      ? <Color>[
          Colors.white.withValues(alpha: 0.62),
          Colors.white.withValues(alpha: 0.22),
          Colors.white.withValues(alpha: 0.02),
        ]
      : <Color>[
          // 0.48 是「还读得出是一道高光」与「不把底下那条 14% 的轮廓线抹掉」的
          // 交点：0.48 白压在 14% 深的边上剩下约 `rgb(234)`，比底色（254）仍低 20 级，
          // 轮廓看得见；而原来是 1.0，压上去正好等于底色 255 —— 整条边消失。
          Colors.white.withValues(alpha: 0.48),
          // 中段**透明**：这一段让轮廓线原样透出，于是左右两个端头的中点
          // （t = 0.5，正落在这一段里）读到的值完全相同。
          Colors.white.withValues(alpha: 0.0),
          // 底部那条暗线给出「厚度」，接替原来靠右侧黑线提供的镜片读感。
          Colors.black.withValues(alpha: 0.12),
        ];

  /// 探针：边缘光的宽度。
  ///
  /// 深色那档稍宽（暗底上要看得出）。**底栏胶囊走 [compact]**：同一个宽度在小控件上
  /// 相对更显眼，第二轮出图时它那一圈明显比别处重，所以单独收窄。
  static double glassRimProbeWidth(bool isDark, {bool compact = false}) {
    if (compact) return isDark ? 1.1 : 0.9;
    return isDark ? 1.6 : 1.2;
  }

  /// 探针：凸出的透镜探出胶囊多少（逻辑 px）。
  ///
  /// 滑块原来只有 `capsuleH - 2 * _innerPad`（64 − 12 = 52）高，整个躺在胶囊里 ——
  /// 它的边是**玻璃对玻璃**，而折射只发生在「玻璃 ↔ 背景」的边界上（Apple 那条
  /// 「玻璃不能采样玻璃」说的就是这件事）。凸出来才有那条边界。
  /// 10 让透镜高 72（胶囊 64），上下各探出 4。
  ///
  /// ⚠️ **它必须加在「压扁之后」的基准上，不许乘进形变里**（2026-10-01）。
  /// 原式是 `(基准 + 2·凸出·lift) × (1 − 0.12·s)`：压扁乘在凸出上，于是
  /// lift=1 / 700px/s 时透镜高只有 63.4，而胶囊高 64 —— **透镜整个沉回胶囊里面**，
  /// 按住拖动时「一枚浮起来的玻璃滴」直接掉回「一枚躺着药丸」。
  /// 实测扫出来的（见 `test/liquid_lens_test.dart` 的折边参数扫描）。
  static const double navLensProtrude = 10;

  /// 透镜外扩 / 凸出相对胶囊高度的比例（10 ÷ 64）。
  ///
  /// **只有 `LiquidLensMetrics.forCapsule` 用它。** 底栏那两个数（`navLensProtrude` /
  /// `lensLiftWidth`）是**冻住的** —— 矮屏那一档胶囊只有 52 高，跟着比例取会变成 8.1，
  /// 横屏与小窗两档的画面就变了，而「底栏逐像素不变」是抽共享件这一路的验收。
  static const double lensLiftRatio = 0.15625;

  /// 光谱层（环 / 白芯 / 两层内晕 / 外溢）与浮起阴影的宽度，是照**这个高度的胶囊**量的。
  ///
  /// 它是 [lensHaloWidth] 那四个数的分母：`rimScale = capsuleH / 它`。不按尺寸缩放的
  /// 话，那 10px 宽、还带 3px 模糊的内晕摆到开关那枚基准高 24 的钮上**比钮本身还粗**
  /// —— 用户 2026-10-01 看到的「像两个半圆一样」就是它（那道带糊的光晕把钮从中间
  /// 劈成上下两团弧）。他更早（v0.10.8）已经说过同一条道理：「彩边范围一旦太大，
  /// 就容易造成光污染」。
  ///
  /// **底栏不走这条缩放**（它显式传 `rimScale: 1.0`）—— 矮屏那一档胶囊只有 52 高，
  /// 跟着缩会改到横屏与小窗的画面。
  static const double lensRimRefCapsuleH = 64;

  /// 「胶囊那条边被折进去」淡入所需的凸出量（逻辑 px）。
  ///
  /// 这条折线的早退条件原来写的是「**两个端头半径都**大于胶囊半高」，而速度一上来
  /// 后缘半径（`×(1 − 0.35·stretch)`）必然先掉下去 —— 于是**整条折边被一票否决**。
  /// 实测：lift=1 时只要超过约 150px/s 它就完全消失，而常态拖动是 300~1000px/s。
  /// 也就是说这个效果**只在「按住而且手指不动」时存在**，恰好是唯一不会去拖的状态。
  ///
  /// 现在门开在「至少一端够到」，并且**按凸出量连续淡入**：凸出 0 → 3px 走 0 → 满。
  /// 于是它既不会在高速下开天窗，也不会「啪」地出现或消失。
  static const double lensEdgeFade = 3;

  static List<Color> glassHighlight(bool isDark) => [
        Colors.white.withValues(alpha: isDark ? 0.18 : 0.55),
        Colors.white.withValues(alpha: 0.0),
      ];

  static double glassHighlightStop(bool isDark) => isDark ? 0.28 : 0.30;

  static BoxShadow glassShadow(bool isDark) => BoxShadow(
        color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.10),
        blurRadius: 28,
        offset: const Offset(0, 10),
      );

  // ── 底部悬浮导航胶囊（半透明磨砂玻璃：真实模糊 + 通透白 tint，内容滑过若隐若现） ──
  static List<Color> navFill(bool isDark) => isDark
      ? [
          Colors.white.withValues(alpha: 0.09),
          Colors.white.withValues(alpha: 0.035),
        ]
      : [
          Colors.white.withValues(alpha: 0.56),
          Colors.white.withValues(alpha: 0.24),
        ];

  /// 胶囊描边：亮色转深色细线勾勒轮廓（白底上白描边会隐身），暗色保持白描边。
  static Color navBorder(bool isDark) => isDark
      ? Colors.white.withValues(alpha: 0.16)
      : inkLight.withValues(alpha: 0.14);

  // ── 胶囊那一圈「厚玻璃」的边光配方（底栏那一档专用，见 `_CapsuleEdgePainter`） ──
  //
  // 这一组是**画出来的厚度**：不碰背景、只用控件自己的尺寸，于是与渲染后端无关、
  // 逐像素可测。层序由外到内：厚度暗边 → 主边光 + 它的光晕 → 冷暖两道色散细边。
  //
  // ⚠️ **渐变轴必须是竖直的（上亮下暗），不许用对角轴。** 胶囊是 6:1 的长条，
  // 对角轴在它上面会退化成「左端纯白、右端 10% 黑」—— 那条教训写在
  // `glass_tier_test.dart` 的「浅色档：胶囊左右两条边必须是同一个值」里
  // （用户 2026-10-01 真机报的「左边很浅，几乎看不清胶囊」）。
  static const double capsuleEdgeShadowDepth = 1.6;
  static const double capsuleEdgeShadowWidth = 2.4;
  static const double capsuleEdgeShadowBlur = 2.2;
  static const double capsuleEdgeRimDepth = 0.8;
  static const double capsuleEdgeRimWidth = 1.6;
  static const double capsuleEdgeGlowWidth = 3.0;
  static const double capsuleEdgeGlowBlur = 3.5;
  static const double capsuleEdgeWarmDepth = 1.5;
  static const double capsuleEdgeCoolDepth = 0.2;
  static const double capsuleEdgeFringeWidth = 0.9;

  /// 主边光在竖直轴两端的白：上端（受光面）几乎纯白、下端收掉。
  ///
  /// 亮档下端收成**深墨**而不是更淡的白 —— 白底上白线等于没画，浅色里玻璃的边
  /// 读作「一圈接触阴影 + 上面一点高光」。
  ///
  /// ⚠️ **这是底栏唯一的一层边光**（`LiquidTrack` 在 `refract` 开着时不再叠
  /// `CapsuleRimPainter` 那一圈，见那里的注释）。别再往底栏上叠第二圈 ——
  /// v0.12.9 之前两圈是叠着的：这一道白 0.92 压在那圈白 0.62 上，
  /// `1 − (1 − 0.62)(1 − 0.92) ≈ 0.97` 的白，真机实测上沿 249 压在 47 的底色上
  /// （差 202 级），用户报的就是「深色底栏边缘太亮、刺眼」。
  ///
  /// 深色上端从 0.92 收到 **0.42**。上沿与底色的落差：**202 级 → 122 级**
  /// （渲染工装 169 对 47；真机 166 对 45，差 121 —— 同一件事，差 1 级是屏幕
  /// 那边的取整，报告里统一按 **122** 说）。
  ///
  /// 浅色那端**不能用白**：0.95 的白压在本就 239 的近白底上读不出来，还把
  /// 14% 的深色轮廓线盖掉（用户：「浅色尤其上边看不清」，实测改前只有 5~11 级）。
  /// 改成 ink 0.18 的**暗线**：压暗 **85 级**（渲染工装 239−154，真机 245−158）。
  /// 浅色玻璃的边靠「接触阴影」读，不靠高光。
  ///
  /// 这两个数各有一条护栏：原料在 `test/design_tokens_test.dart`（0.42 / 0.18、
  /// 浅色必须暗于底色），合成后的像素在 `test/glass_refraction_test.dart`
  /// （122±4 / 85±4，按真组件渲出来量）。
  static List<Color> capsuleEdgeRim(bool isDark) => isDark
      ? [
          Colors.white.withValues(alpha: 0.42),
          Colors.white.withValues(alpha: 0.10),
        ]
      : [
          inkLight.withValues(alpha: 0.18),
          inkLight.withValues(alpha: 0.04),
        ];

  /// 厚度暗边（内圈那一道很淡的黑，压出「玻璃有厚度」）。
  static Color capsuleEdgeShadow(bool isDark) =>
      Colors.black.withValues(alpha: isDark ? 0.22 : 0.08);

  /// 色散：暖端偏琥珀、冷端偏青 —— 玻璃边缘把不同波长折到不同位置。
  static Color capsuleEdgeWarm(bool isDark) =>
      const Color(0xFFFFB27A).withValues(alpha: isDark ? 0.20 : 0.26);

  static Color capsuleEdgeCool(bool isDark) =>
      const Color(0xFF7AD3FF).withValues(alpha: isDark ? 0.20 : 0.22);

  /// 胶囊滑块**选中项**的前景（图标与文字）—— 由**它压着的那块底**决定。
  ///
  /// ⚠️ **判据是「压在哪块底上」，不是「现在是浅色档还是深色档」。** 老实现写的是
  /// `if (!isDark) return inkLight;`（浅色档恒近黑字），那在滑块还是**半透明**的
  /// 年代是对的：浅色下透出来是一片亮蓝，深字正好读。
  ///
  /// v0.11.21 把滑块换成不透明 + 压深之后没人动这一处 ⇒ 浅色档下变成
  /// **`#111118` 压在 `#1925AC` 上 = 1.66:1**，基本不可读。用户 2026-10-15 真机
  /// 一眼看出来（「浅色模式下黑色字怎么感觉看不清了呀」，例子就是底部导航栏）。
  /// 现在跟 `AppTokens.onSolid` 同一族：**按真正的底取**，五种主色两档主题都恒为白。
  ///
  /// 同类的地方还有一处：分段器选中项的字（`GlassSegment` 里统一给白，见那件）。
  static Color navForeground(Color accent) => onSolid(solidAccent(accent));

  /// 导航胶囊上**未选中**项的前景（图标与文字）。
  ///
  /// 与 [navForeground] 同一族的「前景色已定」情形：胶囊是磨砂玻璃、压在任意
  /// 内容之上，对比度要求与页面正文不同，所以不并入 inkMuted / inkFaint 那两档
  /// （规格 §3.3 已为这类情形留了口子）。暗色下底更透，故取值比亮色更实。
  static Color navInactiveForeground(BuildContext context,
          {required bool isDark}) =>
      Theme.of(context)
          .colorScheme
          .onSurface
          .withValues(alpha: isDark ? 0.72 : 0.55);

  // ── 文字明度：两档 ──
  //
  // 「层级只靠字号、字重、明度」里的明度就是这一层。此前它没有令牌，于是
  // 次要文字散着 0.45 / 0.5 / 0.55 / 0.6 四种 alpha —— 同一个角色被调了不同值。
  // 压在主色胶囊上的次要白字不归这两档（那是「前景色已定」的情形）。

  /// 次要文字的透明度。0.62 在浅色底上过 WCAG AA 4.5:1 —— 页面底 `#F5F6FA`
  ///（最坏浅底）**4.70:1**，卡片 `#FFFFFF` 4.83:1，连最悲观的略暗玻璃卡
  /// `#EEF0F4` 也有 4.59:1。0.55 与 0.60 都不够（最坏 3.72:1 / 4.33:1），
  /// 所以本轮从 0.55 一路提到 0.62。暗色底上 0.55 起就已过。
  ///
  /// 数字按主题**真实的** `onSurface` 算：浅色走 `ColorScheme.fromSeed` 得到
  /// **`#1A1B20`**（不是 `inkLight` `#111118`）。早前照 `#111118` 估的
  /// 「0.55=4.06 / 0.60=4.78」对本 App 不成立 —— onSurface 更亮，整条曲线下移。
  static const double inkMutedAlpha = 0.62;

  /// 更淡那档的透明度。用于**禁用态 / 占位 / 待办已完成** —— 低对比正是它的
  /// 用途（已完成的删除线承载语义），因此**有意低于 AA**（0.35 → 页面底 2.16:1），
  /// 是明确豁免而不是漏网。
  static const double inkFaintAlpha = 0.35;

  static Color inkMuted(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface
          .withValues(alpha: inkMutedAlpha);

  static Color inkFaint(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface
          .withValues(alpha: inkFaintAlpha);

  // ── 文字可读性 ──

  /// WCAG 对比度（1:1 ~ 21:1）。要求两个颜色都是不透明的，才等于屏幕上的观感。
  static double contrastRatio(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final hi = la > lb ? la : lb;
    final lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  /// 把「班次色」调成当**文字**用可读的版本：只动明度，不动色相。
  ///
  /// 班次色是给色块和圆点用的强色，直接拿来当小号文字色会明显不够看——
  /// 模板里的橙 `#FF9F0A` 压在白底上只有 2.06:1、灰 `#9AA0B4` 只有 2.60:1，
  /// 12px 的字基本读不出来（WCAG AA 对普通文字要求 4.5:1）。这两个颜色
  /// 在日历格子里就是「中」「休」两个字，等于每天都少看一档信息。
  ///
  /// 做法：在浅色底上朝黑压、在深色底上朝白提，够到 [target] 就停。所以压在
  /// 底上的字读得清，同时因为色相没动，还认得出是哪个班次。
  static Color inkFor(Color color, Color background, {double target = 4.5}) {
    // 每个格子每次 build 都算一遍的话，一屏 42 格 × 十几轮 pow 是白白烧 CPU
    // （拖动时每帧都要重算），班次色又是有限的几种，缓存掉。
    return _inkCache.putIfAbsent(
      Object.hash(color.toARGB32(), background.toARGB32(), target),
      () => _computeInk(color, background, target),
    );
  }

  static final Map<int, Color> _inkCache = {};

  static Color _computeInk(Color color, Color background, double target) {
    if (contrastRatio(color, background) >= target) return color;
    final toward =
        background.computeLuminance() > 0.5 ? Colors.black : Colors.white;
    // 一档 4%，最多到 72%：再深就基本等于纯黑/纯白，色相也留不住了。
    for (var t = 0.08; t < 0.72; t += 0.04) {
      final candidate = Color.lerp(color, toward, t)!;
      if (contrastRatio(candidate, background) >= target) return candidate;
    }
    return Color.lerp(color, toward, 0.72)!;
  }

  /// 实心色块上的可读文字色：白或黑，取对比度更高的一侧。
  ///
  /// 恒有 max(白, 黑) ≥ 4.58:1 —— 两条曲线在亮度 0.179 处交叉，交叉点上
  /// 各是 4.58。所以这个二选一对**任何**底色都能过 WCAG AA，不需要像
  /// [inkFor] 那样逐档逼近。
  ///
  /// 不能拿 [inkFor] 代劳：那个是「把一个前景色调到在给定背景上可读」，
  /// 朝黑还是朝白由**背景**明暗决定；这里是「底色已定，白黑二选一」，
  /// 方向必须由底色与黑白两色的对比度决定。拿 `inkFor(白, 橙)` 会得到
  /// 白色本身（它朝白逼近），而橙底白字只有 2.23:1。
  static Color onSolid(Color background) =>
      contrastRatio(Colors.white, background) >=
              contrastRatio(Colors.black, background)
          ? Colors.white
          : Colors.black;
}