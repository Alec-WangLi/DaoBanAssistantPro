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

## 底栏圣诞挂件与透镜挤压（v0.14.30）

- **为什么挂件不搬进 `LiquidTrack`**：底栏液态档的「折射」是胶囊背后 backdrop 的 20dp 边缘弯曲（`GlassRefract`），「扭曲」是内容层纯 Dart 仿射 `lensIconWarp`（`LensWarpedCell`）。挂件画在整棵树之上的一层 `Stack` 里：塞到 `GlassRefract` 之前会被 σ=12 的模糊糊掉再被透镜本体盖住；塞进内容层仍不折射、还会被 `ClipRRect` 裁掉上沿。所以**位置不动**，只把 `_lens` 接进挂件层。
- **做法**：`_withSeasonalOrnaments(..., lens: _lens)` 给三簇（雪帽 / 左右帽簇）各包一层 `LensWarpedOrnament`（`core/widgets/lens_warped_cell.dart`）。纯函数 `ornamentLensWarp`（`core/glass/liquid_lens.dart`）与图标共用 `lensRimWeight` 同一条钟形，但：① **门控 `max(motion, dragging)`** —— 图标立在格中心、t≈0 本来就见底，挂件挂在格与格之间（420 屏雪帽中心 186，中间两格透镜中心 141 / 231，静止也落在半宽里），不门控会被永久压扁；静止 / 长按不动为 0（一层 `Transform` 都不套），拖动与换页滑行才有值。② 强度 0.85（`ornamentLensStrength`，接近图标的 20%）、顶起 1.5dp（`ornamentLensLift`）、冷暖色散错位 2.4dp（`ornamentLensDispersion`）。③ 色散是纯 Canvas 的冷暖两道鬼影 + 朝透镜一侧的径向高光，权重 < 0.01 当恒等（弹簧渐近回落不残留 `Transform`）。
- **不动的东西**：`LiquidTrack` / `GlassRefract` / `LiquidLens` / `LensWarpedCell` 的既有路径一个字不改；`lensIconWarp` 抽出 `lensRimWeight` 后输出逐位不变（`liquid_lens_test` 原有用例不动仍绿）。标准档不传 `lens`，挂件层不套任何变换。`LensWarpedOrnament` 不读 `liquidGlassActive`、不出现挂件类型名（守门名单不变）。护栏：`christmas_ornament_test`（静止恒等 / 拖动中有 Transform 且权重 > 0.3 / 松手复原 / 标准档无）与 `liquid_lens_test` 的 `ornamentLensWarp` 纯函数组。
