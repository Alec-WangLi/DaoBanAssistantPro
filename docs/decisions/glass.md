# 决策与坑 · 液态玻璃与共享玻璃件（着色器 / 折射 / 组件行为）

> 从 `AGENTS.md`「关键决策与坑」原样拆出（2026-11-05），顺序与原文一致，正文一字未改。
> 只读你需要的那一节；改完代码要新增教训时，**加在对应文件的末尾**，不要往 `AGENTS.md` 里堆。
> 原文里凡是写「详见「关键决策与坑」」的，指的就是本目录；写「详见「最近改动」」的，指的就是 `docs/changelog/`。
> 原文里凡是写「详见「关键决策与坑」」的，指的就是本目录；写「详见「最近改动」」的，指的就是 `docs/changelog/`。

- **`GlassPill` 的宽度由调用点决定，别指望它自己收缩**：它里面那个 `Container` 带了 `alignment: center`，**拿到有限宽度就会铺满** —— 放在 `ListView` / `Column` 这种横向紧约束里，它会长成一条跟卡片一样的横条（v0.11.4 的待办折叠区第一版出图就是这个样子，看着像多了一条待办）。要「胶囊只占内容那么宽」得套一层 `IntrinsicWidth`（或放进横向无界的 `Row` 里）。

## 原文留档 · v0.12.8：`ImageFilter.shader` 的 uniform 0 不是你的

> 这条原先只活在 `AGENTS.md`「版本号规则·最近历史」那一行里，删除那段之前先落到这里。
> 一句话：**引擎会把第 0 个 vec2 uniform 覆写成「输入纹理尺寸」**，而滤镜链上游的高斯模糊会对称外扩纹理 —— 于是「按容器尺寸归一化」的着色器把「容器 + 外扩」当成容器，折射带整条落在容器外，全部走 early return，**真机上等于纯模糊，一个像素都没弯过**，而本地 `flutter test` 走 Skia 根本渲不出来。修法：容器尺寸另立 `uniform vec2 uContainer`（Dart 灌 floats 8/9），几何在容器空间、采样在纹理空间。

```
→ 0.12.8(+183) 测试版（**液态玻璃真折射：底栏那枚胶囊的边缘开始把背后的内容弯过去一点**。改动来自一份外部交付包（`倒班助手Pro-液态玻璃交付包/`，基线是 main 的 3ffbde6）：新增 `app/shaders/glass_refraction.frag`（圆角矩形 SDF → 边缘带内 Hermite 上升 `rise²(3-2rise)` → 四点中心差分求法线 → 沿法线把采样点外推 → 三波长 `(1±uSpread)` 各采一次；容器外 / 离边远时 `fragColor = straight` 原样返回）+ `core/glass/glass_refraction.dart`（`warmUp()` / `available` / `filter()`，返回 `compose(outer: 折射, inner: 模糊)` —— **模糊必须在前**）+ `GlassRefract`（会弯的 `GlassBlur`，闸门不过时与它逐字节相同）+ `LiquidLens.spectral`（默认 true，只门控「画出来的那圈光谱」；白芯与折边有意留在门控之外）。**落地时改了两处、又抓出一条只在部分机型上发生的真崩溃**：① 交付包把 `GlassRefract` 与 `spectral: false` **无条件写进共享件 `LiquidTrack`**，而它被底栏 / 分段器 / 开关三处用 —— 折射的带 20 / 位移 8 是按底栏那枚 64 高胶囊量的，46 宽的开关上带会被 `clamp` 到 14、位移 8 ≈ 钮高 29%，那不是「边缘弯一点」是整颗钮在抖；且两个小控件会一起失去那圈边缘光。改成两个开关（`refract` 默认 `false`、`spectral` 默认 `true`），**全 app 只有 `glass_nav_bar.dart` 传 `refract: true, spectral: false`**，并立一条**扫源码**的护栏把它钉死。② **`FragmentProgram` 在 Skia 上能加载成功，而 `ui.ImageFilter.shader` 在 Skia 上直接抛 `UnsupportedError: only supported with Impeller`** —— 于是「程序就绪」不等于「这条链能用」：Android 上 Impeller 回落到 Skia 的机器（老设备 / Vulkan 不稳的机型 / `--no-enable-impeller` 的构建）平台判据过得去、程序也加载得出来，只有构造滤镜那一行炸，而它跑在 `GlassRefract.build` 里、**每帧一次** —— 底栏红屏，且本地怎么跑都看不见。`filter()` 里补 try/catch，失败与 `warmUp` 同一条纪律**粘住**（`_failed = true; _program = null`），回落纯模糊。单测 1197 → **1207**（`test/glass_refraction_test.dart` 10 条：参数不漂移 / 闸门派生规则 / **Skia 上返回 null 而不是抛** / 退化路径与 `GlassBlur` 逐字节相同 / 省电档连 backdrop 都不挂 / `LiquidTrack` 默认值 / 扫源码「只有底栏那一处」/ `spectral: false` 真关掉彩色（对照组满速 >30°、关掉 <12°）/ 关掉彩虹不等于关掉玻璃）；`flutter analyze` 0 issue。三条反向验证过：去掉 `spectral` 门控 → 量到 159° 红；把退化路径换成裸 `ImageFilter.blur` → 「不是同一个滤镜」红；给开关加 `refract: true` → 扫源码那条红。**独立审查两轮**（都在 fresh 上下文里自己跑全套，报 1 Critical / 4 Important / 8 Minor）：第一份报「真空档」—— 底栏静态 `spectral: false` 与「折射活没活着」**本来没有关系**，而折射在 Skia 上会粘性失败，于是 Impeller 回落到 Skia 的机器上拖动时「彩边没了、折射也没来」，只剩白芯与折边；改成**彩边是折射的替身**：`LiquidTrack` 里套 `ValueListenableBuilder(liquidRefractionEnabled)`、`spectral: refract ? !refractLive : spectral`（⚠️ **不能写 `spectral && !refractLive`**，`false && x` 恒 false，真空档照旧），底栏不再传 `spectral: false`；配套修掉「粘性失败后档位位永远停在 true」—— `main.dart` 的 `warmUp().then(recomputeGlassTiers)` 只跑一次，于是通知器一直骗下游「折射活着」、替身永远不顶上来，在 `_filterFor` 里 `scheduleMicrotask(recomputeGlassTiers)` 把它翻回去（微任务，避免 build 期 markNeedsBuild；翻一次就停，不会自我循环）。**第二份报的那条 Critical 是真的、也是这一版最值钱的一条**：`ImageFilter.shader` 会把**第 0 个 vec2 uniform 覆写成「输入纹理的尺寸」**（dart:ui 原文 *this will be set by the engine to the size of the bound texture*），而这条链的输入是 σ=24 的高斯模糊输出、模糊按 `ceil(√3·σ)` **对称外扩 ≈42dp/边**（Impeller `kKernelRadiusPerSigma = 1.73205080757`，且这次快照没有 coverage 上限），于是着色器把「容器 + 84dp」当成容器、`uBand = 20` 的折射带**整条落在容器外面** ⇒ 容器内每一个像素都满足 `-field >= uBand`、全部走 early return ⇒ **真机上「折射」== 纯模糊，一个像素都没弯过**；而 `flutter test` 是 Skia、`filter()` 直接返回 null，**本地 1207 条全绿也测不出来**。修法：容器尺寸另立 `uniform vec2 uContainer`（Dart 灌 floats **8/9** —— 引擎只覆写 0/1），几何在**容器空间**（`pad = (uSize-uContainer)/2`、`px = fragPx - pad`、`halfSize = uContainer * 0.5`）、采样留在**纹理空间**（`toUv(fragPx + bend …)`），无外扩时 `pad = 0`、行为与旧版一致。顺带收：`band.clamp(1.0, r)` 在 `0<r<1` 时下界>上界、会**从 build 抛** `ArgumentError`（抽成纯函数 `sanitizeGeometry` 先把上界兜住）；着色器补 GLES 的 y 翻转（`toUv()` 里 `#ifdef IMPELLER_TARGET_OPENGLES`，dart:ui 文档明写要求）；`_LensGlowPainter.shouldRepaint` 补 `spectral`（⚠️ **实测没有鉴别力** —— 光晕与本体在同一个图层，本体一重绘整幅 picture 就重录，删了也没有用例会红；写进测试文件头当「没被守的那一处」）；删掉死参数 `tint`（着色器里从来没有 `uTint`）；`_filterFor` 缓存键补 `sigma`。单测 1209 → **1211**（新增两条**源码前提**用例：「着色器把容器尺寸另立成 uContainer」「容器尺寸灌在 floats 8/9」—— C1 这一类本地渲不出来，只能守前提，两条都反向验证过）。**教训**：`ImageFilter.shader` 的 uniform 0 不是你的；滤镜链上游会改纹理尺寸，任何「按容器尺寸归一化」的写法都得把容器尺寸单独传一份。）
```

## 2026-12-07 · v0.14.12：纯白底上的「白压白」

- **事实**：`glassTint` / `glassBorder` 的浅色档是白 @0.80 / @0.90；而 `GlassPanel(solid:true)`
  （打赏、各底部弹层）和 `GlassDialog` 的底是 `colorScheme.surface` = **#FFFFFF**。白描边压纯白
  等于没画 —— 用户 2026-12-07 报「关掉液态玻璃后，打赏金额的滑道消失了」。液态档走
  `navFill` / `navBorder`（浅色下是一道深色细线），所以开着时看得见，一关才把标准档那棵树翻出来。
- **同类**（同一根因）：`GlassSwitch` 关闭态轨道、`glassInputDecoration` 未聚焦边框、
  `GlassDialog` 右上角 ✕ 的圆底。`GlassCheck` 更早就踩过这一条（`glass_check.dart` 的圆环注释
  写着「这条真犯过」），当时用的就是 `navBorder`。
- **修法**：这四处的浅色档描边改用 `AppTokens.navBorder`（浅色 = `inkLight` 14% 深线，
  深色 = 白 @0.16）。深色档 `navBorder` 与 `glassBorder` **同值**，逐像素不变；浅色档在页面
  上的变化只有「多了一道很淡的轮廓」。开关关闭态的填充同时从 `glassBorder×0.6` 换成
  `navFill.first`（浅色 0.56 ≈ 原 0.54、深色 0.09 ≈ 原 0.096）。
- **护栏**：`app/test/glass_white_on_white_test.dart` —— 白底上四处描边合成后对比 ≥ 1.15，
  并钉住深色档两值相等。
- **别再退回去**：D4 的「边框走 glassBorder」是给**半透明玻璃 / 页面底**写的；凡是坐在不透明
  纯白面上的描边，一律用 `navBorder`。

## 底栏圣诞雪檐下沉与 `LiquidTrack.underlay`（v0.14.32；取代 v0.14.30 的透镜挤压联动）

- **用户反馈（2026-12-19 真机）**：「底部导航栏的雪把滑块遮住了，应该让滑块在最上边，然后雪的宽度也没全覆盖」。v0.14.30 把三簇挂件画在整棵树之上（胶囊外上层）并随透镜挤压 / 色散，结果雪盖住滑块、雪帽只占中间 `min(0.56W, 220)` 一段。
- **新层序**（两档一致）：胶囊玻璃（含边光）→ **装饰层** → 滑块 / 液态透镜 → 图标文字。挂件永远不挡滑块，关档 `palette == null` 时标准档不套 `Stack`、液态档 `underlay == null` 不插节点（中性像素逐字节不变）。
- **标准档**：`_withNavUnderlay(capsuleH, child)` 把 `_navUnderlay` 包成 `Stack(fit: StackFit.passthrough)` 的第一层（`Positioned.fill(IgnorePointer(...))`），插进 `Container(key: nav-capsule)` 的 child 最底层。胶囊 1dp 描边会让 child 内缩 1dp，所以 `bleed: 1.0`：雪檐 `width = c.maxWidth + 2`、`left/top = -1`，由外层 `ClipRRect(capsuleH/2)` 裁到胶囊圆角，视觉上铺满外轮廓。
- **液态档**：`LiquidTrack` 新增可选 `Widget? underlay`（默认 `null` 不插节点，共享件不认识装饰类型、不读档位），插在边光（①b）之后、`LiquidLens`（②）之前，并 `ClipRRect(capsuleH/2)` + `IgnorePointer`。`glass_nav_bar` 给 `LiquidTrack(underlay: _navUnderlay(capsuleH))`。
- **几何**：`SeasonalOrnament(kind: snowCap, width: w, cornerRadius: capsuleH/2)` 铺满全宽；`paintSnowCap` 在 `cornerRadius > 0` 时 bumps `(w/24).round().clamp(6,24)`、两端 `smoothstep(0.12R,0.62R,d)` 收薄沉底、前层竖向渐变、宽 ≥220 加 ±64 暖点；`cornerRadius = 0` 走旧算式。帽簇 26×34 贴雪檐下沿 `clusterTop = snowH + 1`、左右内缩 6（`bleed` 一并偏移）；矮屏（52 高）整组 ×0.8、雪檐高 8；格宽 <80 窄屏不挂帽簇。
- **移除的东西**：`ornamentLensStrength / ornamentLensLift / ornamentLensDispersion`（`design_tokens.dart`）、`OrnamentLensOptics` / `ornamentLensWarp`（`core/glass/liquid_lens.dart`）、`LensWarpedOrnament`（`core/widgets/lens_warped_cell.dart`）、`SeasonalOrnament.lens` 与色散鬼影绘制。`LensWarpedCell` / `LensWarpedVertical` / `lensIconWarp` 等图标扭曲路径一个字不改。
- **护栏**：`christmas_ornament_test`（两档三簇、雪檐全宽尺寸 `capsule.width × 10`（矮屏 8）、DFS 绘制顺序：雪檐先于 `nav-highlight` / `LiquidLens`、`LiquidTrack.underlay` 非空且被圆角 `ClipRRect` 裁切、拖动中挂件下无 `Transform`）；`liquid_track_test`（`underlay` 默认 `null` 逐字节不变；传入时圆角外不染色、胶囊内染色；层序在 `LiquidLens` 之前）。

## 从规范层搬入的原文（2026-12-28，UI 标准化批次 1）

> 以下为 `docs/standards/design-principles.md` 的 D4 / D5 / D9 / D10 原文一字不改搬入（规范层 56 KiB 红线）；规范层原位只留一句指针。
> 现行规则见 `docs/standards/design-principles.md` 与 `docs/standards/ui-standards.md`。

### D4. 玻璃配方两档；省电档结构、布局、交互一字不变
- **原则**：胶囊/按钮走 `glassTint`、卡片/面板走 `glassSurface`、边框走 `glassBorder`；
  `glassBlurDisabled`（省电档，仅低端机）时**更实**，但结构、布局、命中区、动效节奏一字不变，
  只允许"模糊与折射不画"这一个差异。
- **落到哪**：`AppTokens.glassTint` / `glassSurface` / `glassBorder`（**定义在 `design_tokens.dart`，不在 `glass.dart`**）
  + `core/glass/glass.dart` 的 `GlassPanel`/`GlassTile`。
- **谁守门**：`glass_tier_test`——机器拦：省电档的结构断言（`GlassBlur` 不挂 `BackdropFilter`）、
  反方向的像素断言（液态关/开必须不同），以及**中性纯色底上两档逐像素相同**（模糊与饱和度
  对中性色都是恒等变换，于是「除了那层滤镜，画面没被动手脚」可以被逐字节验证）。
  盲区：只验 `GlassBlur` 那一层 —— `GlassPanel` 自己的配方差异仍归 D1 的令牌管。
- **已收（v0.14.2）**：`glass_pill.dart` 与 `calendar_screen.dart` 的 `_circleIcon` 曾逐字复制
  **第四套配方**（`0.95/0.55` + border `0.95/0.28` + black `0.35/0.10`）；现两份都改引
  `AppTokens.glassChipTint/Border/Shadow`，**配方只许一份**。改前改后 440 张出图逐像素相同。
- **例外与豁免**：底栏是唯一 `refract:true` 处（见 D10）；省电档不许用"多画一层实色"去补观感。
  **不透明纯白面上的描边走 `navBorder`，不走 `glassBorder`**（浅色白 @0.90 压 #FFFFFF 等于没画；
  v0.14.12 四处：分段器滑道 / 开关轨道 / 输入框 / 弹窗 ✕；深色档两值同值）。护栏 `glass_white_on_white_test`。
- **反模式**：动 `glassTint`/`glassSurface` 的 alpha 去"救"饱和度（实测否掉：底近中性救不回来，
  还破坏省电档观感）。

### D5. 液态档判据只许定义处 + 6 个文件；静止玻璃面不加
- **原则**：液态档的「开/关」判据只许出现在 `core/glass/glass.dart` 定义处 + 6 个文件（实测 12 处读取，`calendar_screen` 独占 8 处）
  （`features/home/`、`glass_check.dart`、`glass_segment.dart`、`glass_switch.dart`、
  `alarm_ringing_screen.dart`、`calendar_screen.dart`）。往别处搬先想：那处得有
  ①胶囊容器 ②会滑动/被按住的指示块 ③四周有空隙凸出去；**静止玻璃面不加**（静止时这套东西一个像素都不画）。
- **落到哪**：名单在 `test/liquid_scope_guard_test.dart`；四个标志各有范围表：`liquidGlassEnabled` 只在
  `state/app_settings.dart` 写、`glass.dart` 的 `recomputeGlassTiers` 读；`glassBlurDisabled` /
  `liquidRefractionEnabled` 只由 `recomputeGlassTiers` 写；其余地方只读 `.value`。
- **谁守门**：`liquid_scope_guard_test` 扫源码守名单与四张范围表——**机器拦**（各标志读取点清单都有常驻证据）。
- **例外与豁免**：`calendar_screen.dart` 有 8 处读 `.value`，全部在名单内；新增读取点=改名单=过评审。
- **反模式**：给 `enableBlur:false` 的列表行加液态光（v0.10.2 闹钟页/待办页各报一次「边缘有点丑」）。

### D9. 弹簧两条方向分开，离散格式上调
- **原则**：提起/落下、亮起/熄灭这类「去」和「回」手感不同，各一条弹簧；别拿连续解理论公式调，
  要在与实现同一套离散格式（半隐式欧拉、16ms 一帧）上扫数。
- **落到哪**：`AppTokens` 里 **6 组 12 个标量**：`lensLiftOmega/lensLiftZeta`、`lensDropOmega/lensDropZeta`、
  `lensSlideOmega/lensSlideZeta`、`lensStretchOmega/lensStretchZeta`、`lensLitOmega/lensLitZeta`、
  `lensUnlitOmega/lensUnlitZeta`（**没有 `lensLift*` 这种通配名**）+ `lensMaxStep`(16ms) 与
  `liquid_lens_controller.dart` 的方向选择。
- **谁守门**：`liquid_lens_test`——**半机器**：只钉了 `Lift vs Drop` 不对称；
  `lensLit`/`lensUnlit` 在 `test/` 与 `tool/` **零命中**。16ms 那头由 `lensMaxStep` + 帧率无关用例撑着。
- **例外与豁免**：单条弹簧（不区分"去/回"）只许出现在纯装饰、无方向语义的地方。
  **已知单条实例**：`calendar_range_band.dart:168-172` 的 `_lift` 固定 `lensLift`、从不切 `lensDrop`（`:245` 的 `_retargetRing` 才切）
  —— 属"带只提起"，必须在文件内一行注释说明，否则按缺配对处理。
- **反模式**：照公式填 ζ（照公式 0.72 实测过冲 0.00%）。

### D10. 玻璃不能采样玻璃；着色器 uniform 0 不是你的
- **原则**：折射只发生在「玻璃↔背景」边界；任何「按容器尺寸归一化」的着色器，容器尺寸要**另立 uniform**
  （引擎会把第 0 个 vec2 uniform 覆写成输入纹理尺寸，模糊还会外扩纹理）。
- **落到哪**：`app/shaders/glass_refraction.frag`（`uSize/uOrigin/uRadius/uBand/uBend/uThickness` 之后才是
  `uContainer`）+ `core/glass/glass_refraction.dart` 的 `setFloat(8, size.width*dpr)` / `setFloat(9, size.height*dpr)`。
- **谁守门**：`glass_refraction_test`（源码前提逐字钉 floats 8/9、禁 `setFloat(0/1)`、Skia 返回 null 不抛）——
  **机器拦**。"玻璃不采样玻璃"由 `glass_refraction_test.dart:369`（全仓只有底栏一处 `refract:true`）间接守。
- **例外与豁免**：新增折射点=同时改 `refract:true` 名单与这条的例外段。
- **反模式**：把折射带 20 / bend 12 套到 46 宽的开关上（clamp 成 14，整颗钮在抖）。
  bend 的实际值是 `glass_refraction.dart:206` 的 `_bendLogic = 12`；`sanitizeGeometry` **只夹 band 不夹 bend**。
