import '../../core/l10n.dart';

/// 《使用帮助》第二层（「遇到问题怎么解决」）的全部内容。
///
/// 三条规矩，改之前先读：
///
/// 1. **按用户的诉求排，不按功能块排。** 用户是带着一句话来的
///    （「我这个月跟下个月不一样」），不是带着模块名来的 —— 按模块分的目录
///    装不下这类问题（「每月排班不一样」的答案一半在编辑页、一半在排班管理页）。
/// 2. **问句用用户的说法，不用我们的术语。** 「零点班配 23:00，到底响在哪天」
///    是用户会问的；「`alarmDayAnchor` 的落点档位」不是。
/// 3. **每条自己把话说完，不许互相指路**（「详见『临时改班』那一条」这种）。
///    互相指路会把一份清单变成一张网，点两下就迷路。
///
/// **文案为什么用 `L10nText` 而不是 `L10n.xxx` getter**：这是一整块内容、
/// 三十来条，写成 getter 是六十多个只有一行的方法；而 `L10nText` 本来就是仓库
/// 为「数据层持有文案」准备的东西（见 `domain/shift_templates.dart` 的用法）。
///
/// 条目里出现数字的（闹钟条数、天数、档位），一律对着实现常量核 ——
/// `test/help_content_test.dart` 里有一条用例钉着闹钟那个（它真漂过）。
typedef HelpFaqItem = ({L10nText question, L10nText answer});

/// 一组里的一个小节；`heading` 为 null 时不画小节标题（「它不对劲」那一组
/// 不分小节）。
typedef HelpFaqSection = ({L10nText? heading, List<HelpFaqItem> items});

/// 页面级的一组。顺序即渲染顺序。
typedef HelpFaqGroup = ({L10nText title, List<HelpFaqSection> sections});

const List<HelpFaqGroup> helpFaqGroups = [
  (
    title: L10nText('我想办一件事', 'I want to…'),
    sections: [
      (
        heading: L10nText('排班', 'Shifts'),
        items: [
          (
            question: L10nText('我这个月跟下个月不一样', 'This month is not the same as next month'),
            answer: L10nText(
              '编辑排班页最上面那个分段器切到「按月」，然后按当月排；也可以去「我的 → 排班管理 → 排班时段」给不同的月份指定不同的班表。',
              'Switch the segmented control at the top of the schedule editor to "By month", then set the month up day by day. Or open Me → Schedule management → Schedule timeline and give different months different schedules.',
            ),
          ),
          (
            question: L10nText('我们跟着法定节假日休，没有固定轮转',
                'We follow the public holidays, there is no fixed rotation'),
            answer: L10nText(
              '编辑排班页最下面打开「跟随法定节假日（无班次）」。这样日历上只画日期和农历，法定节假日照旧标红。',
              'Turn on "Follow legal holidays (no shifts)" at the bottom of the schedule editor. The calendar then shows only dates and lunar days; public holidays are still marked in red.',
            ),
          ),
          (
            question: L10nText('我们上 12 休 24 这种不规则的',
                'Our pattern is uneven, like 12 hours on and 24 off'),
            answer: L10nText(
              '用「周期设置」，一天一天把班排出来。周期长度可以拉到 60 天，什么样的轮法都排得下。',
              'Use Cycle and lay the shifts out day by day. A cycle can be up to 60 days long, so any rotation fits.',
            ),
          ),
          (
            question: L10nText('想给班次换个颜色', 'I want a different colour for a shift'),
            answer: L10nText(
              '编辑排班页上，班次卡里那个色点点一下就是颜色盘：16 颗现成的颜色，也可以自己调 —— 拖色相条和方盘，或者直接填十六进制，下面两颗日历小样会跟着变；选好点「确定」。',
              'On a shift card in the schedule editor, tap the colour dot to open the palette: 16 ready-made colours, or mix your own by dragging the hue bar and the square, or typing a hex value. The two little calendar samples update as you go — tap Done when it looks right.',
            ),
          ),
          (
            question: L10nText('我们班组从哪天开始、怎么跟别的班组错开',
                'When does my crew start, and how do the crews offset each other'),
            answer: L10nText(
              '「班组设置」里填每个班组从哪天起算。填的起始日跟周期长度对不上时会提示「撞班」，那里有一个按钮可以按周期长度自动均分。',
              'Under "Crews" set the day each crew starts from. If a start date does not line up with the cycle length the app warns about clashing days, and there is a button to spread the crews evenly across the cycle.',
            ),
          ),
          (
            question: L10nText('我想看别的班组那天上什么班',
                'I want to see what the other crews are on'),
            answer: L10nText(
              '也是在「班组设置」里给每个班组起个名字，日历那一栏就会把它们列出来。',
              'Also under "Crews" — give each crew a name and the calendar will list them for the day you are looking at.',
            ),
          ),
          (
            question: L10nText('我这套排班只用一段时间，之后换另一套',
                'One schedule only covers a stretch of time, then another takes over'),
            answer: L10nText(
              '「我的 → 排班管理 → 排班时段」加两段，各指定用哪套班表。',
              'Open Me → Schedule management → Schedule timeline and add two periods, each naming the schedule it uses.',
            ),
          ),
          (
            question: L10nText('这套排班我以后还要用', 'I will want this schedule again later'),
            answer: L10nText(
              '编辑排班页右上角那个书签按钮，「存为模板」。下次新建排班时它排在最前面的「我的模板」里。',
              'Use the bookmark button at the top right of the schedule editor — "Save as template". Next time you create a schedule it sits at the top, under "My templates".',
            ),
          ),
          (
            question: L10nText('我还有一份兼职（或另一个排班），想在同一天一起显示',
                'I have a second job (or another schedule) that runs on the same days'),
            answer: L10nText(
              '在「我的 → 支持者 → 支持者功能」打开「附加排班」，再到「我的 → 排班管理 → 附加排班」添加：选一套排班表，可设显示名称、显示颜色和生效日期。同一天会同时显示主排班与附加排班的班次，闹钟各自提醒，也能在日历顶栏筛选只看其中一套。',
              'Turn on Additional schedules under Me → Supporter → Supporter features, then add one under Me → Schedule management → Additional schedules: pick a schedule and optionally set a display name, colour and active dates. Both the main schedule and the additional schedule show their shifts on the same day, each with its own alarms, and the calendar bar lets you filter to one of them.',
            ),
          ),
        ],
      ),
      (
        heading: L10nText('临时改班', 'One-off changes'),
        items: [
          (
            question: L10nText('这天我请假、或者跟同事换了班',
                'I am taking a day off, or swapping with a colleague'),
            answer: L10nText(
              '在日历上点底栏那张信息卡里的班次那一行：弹出的「调整班次」面板里可以换一个班次，也可以选「请假」「加班」并填时长。要改连着好几天，就长按某一天往旁边拖，把一段日子圈出来。',
              'In the calendar, tap the shift row on the info card at the bottom: the Adjust shift sheet lets you pick another shift, or choose Leave / Overtime and set the duration. To change several days in a row, long-press one day and drag sideways to ring a stretch of dates.',
            ),
          ),
          (
            question: L10nText('改错了想改回去', 'I changed the wrong day and want it back'),
            answer: L10nText(
              '再点一次那几天，在「调整班次」面板最下面点「恢复轮转」——只恢复班次，当天写的备注会保留；要删备注，把备注清空后点「保存备注」。',
              'Tap those days again — "Restore rotation" is at the bottom of the Adjust shift sheet. It only restores the shift and keeps the note for that day; to delete a note, clear it and tap Save note.',
            ),
          ),
          (
            question: L10nText('某天临时替班、额外加一班', 'A one-off cover shift on a single day'),
            answer: L10nText(
              '先开启「我的 → 支持者 → 支持者功能 → 附加排班」。之后在日历选中那一天，点信息卡上的班次行（或长按选中这一天），在「调整班次」面板里选「临时加一班」：填名称、起止时间、颜色和上下班提醒即可，不影响主排班与附加排班。',
              'First turn on Additional schedules under Me → Supporter → Supporter features. Then select that day in the calendar, tap the shift row on the info card (or long-press the day) and choose Add one-off shift in the Adjust shift sheet: set its name, times, colour and start/end reminders. The main and additional schedules stay untouched.',
            ),
          ),
        ],
      ),
      (
        heading: L10nText('统计', 'Statistics'),
        items: [
          (
            question: L10nText('我想看这个月上了多少小时',
                'I want to see how many hours I worked this month'),
            answer: L10nText(
              '点日历右上角那颗统计按钮，默认打开本月：实际上班工时、正常工时、平均每班、上班与休息天数，往下还有请假、加班、法定节假日上班、夜班天数与最长连班 / 连休。上面切到「年」可以看全年和 12 个月，点一行就跳到那个月。请假与加班在「调整班次」里记，记完会自动算进去。',
              'Tap the statistics button at the top right of the calendar. It opens this month by default: actual hours worked, regular hours, average per shift, and work / rest days, followed by leave, overtime, holiday work, night shifts and the longest work / rest streaks. Switch to Year at the top for the whole year and all 12 months; tap a row to jump to that month. Leave and overtime are recorded in "Adjust shift" and counted automatically.',
            ),
          ),
          (
            question: L10nText('夜班天数一直是 0', 'The night-shift count stays at 0'),
            answer: L10nText(
              '夜班是班次上的一个标记，不是按名字猜的。去「我的 → 排班管理」打开那套班表，在班次卡里把「夜班」开关打开，统计就会跟上。',
              'Night shift is a marker on the shift rather than something guessed from its name. Open the schedule under Me → Schedule management and turn on the "Night shift" switch on that shift card; the statistics will follow.',
            ),
          ),
          (
            question: L10nText('想把出勤表拿去算工资',
                'I want to take the attendance table to payroll'),
            answer: L10nText(
              '统计页右上角「导出」：选起止日期，勾上要的字段（日期、班次、工时、请假类型、请假时长、加班、备注等），生成一份 CSV，Excel 直接打开。跨午夜的班次会标「次日」。也可以直接用内置的「工资计算」（支持者功能）：在支持者页打开开关后，统计页顶部会出现入口，支持月薪 / 时薪 / 日薪 / 计件，能算加班、请假、社保公积金与个税，并导出工资明细 CSV。',
              'Tap Export at the top right of Statistics: pick the date range, tick the columns you want (date, shift, hours, leave type, leave hours, overtime, note and more) and it writes a CSV that Excel opens directly. Shifts that cross midnight get a " (+1d)" suffix on the time range. You can also use the built-in Pay calculator (a supporter feature): turn it on from the supporter page and an entry appears at the top of Statistics — it covers monthly / hourly / daily / piece work, overtime, leave, social insurance, housing fund and income tax, and exports a payroll CSV.',
            ),
          ),
        ],
      ),
      (
        heading: L10nText('工资计算', 'Pay calculator'),
        items: [
          (
            question: L10nText('工资条上的项目该填到设置页哪里？',
                'Where does each payslip line go in the settings?'),
            answer: L10nText(
              '不用一项项对。先在设置页或工资页空态点「用模板快速设置」：选最像您工资条的模板（标准月薪 / 工厂计时 / 综合工时 / 绩效+津贴；工厂计时还要选非全日制、劳务派遣或平台零工，综合工时须单位已获批），填最少 1 项金额就能开始算。之后在设置页「我的工资条有这些项目」里勾选您工资条上有的项：没勾的不显示、已填金额不丢；常见项（岗位工资、工龄工资、全勤奖、餐补、交通补贴、高温津贴、中班津贴、护龄津贴）可点一下快加为自定义加减项，名称和金额都能改。其余低频项收在「高级设置」里。固定补贴（岗位、技能、工龄等）每月固定；月度补贴（交通、餐补、通讯等）按月发；月度奖金 / 绩效按当月实际；夜班津贴按班或按小时。设置页顶部还有一份虚构的「示例对照」可以展开看。',
              'You do not need to map every field. Tap "Quick setup with a template" on the settings page or the empty pay page: pick the template closest to your payslip (Standard monthly / Factory hourly / Comprehensive hours / Performance + allowances; factory hourly also asks part-time, dispatch or gig, and comprehensive hours requires employer approval), then fill just one amount to start. On the settings page tick the items your payslip has under "My payslip includes": unticked items are hidden and their amounts kept; common items (post pay, seniority pay, attendance bonus, meal, transport, heat allowance, mid-shift pay, nurse seniority) can be quick-added as custom add / deduct items with editable name and amount. The rest of the low-frequency fields live under Advanced. Fixed allowance (post, skill, seniority, etc.) repeats monthly; monthly allowance (transport, meals, phone, etc.) is paid monthly; monthly bonus / performance follows the actual month; night allowance is per shift or per hour. There is also a fictional worked example at the top of the settings page.',
            ),
          ),
          (
            question: L10nText('工资设置太复杂了，能不能按工资条来？',
                'Pay settings are overwhelming - can I just follow my payslip?'),
            answer: L10nText(
              '可以。用「用模板快速设置（约 30 秒）」三步就能开始：①选模板（标准月薪 / 工厂计时 / 综合工时 / 绩效+津贴）；②填核心金额（最少只填 1 项，如基本工资或时薪）；③预览本月预计应发与到手，点「保存并开始」。保存后设置页只显示模板常用的项目；用「我的工资条有这些项目」勾掉没有的项目即可隐藏（不会删掉金额），「常见项快加」可把岗位工资、全勤奖、餐补等加为自定义加项；自定义减项适合食宿、水电、工装、商业保险等税后扣款。太细的口径（月计薪天数、加班次月发放、基数上下限、企业年金、此前已预扣等）都在「高级设置」折叠里。随时可以点「更换模板」，金额会保留。',
              'Yes. "Quick setup with a template" takes three steps: (1) pick a template (standard monthly / factory hourly / comprehensive hours / performance + allowances); (2) fill the key amounts (as little as one field, such as basic salary or hourly rate); (3) preview this month estimated gross and net, then tap Save and start. Afterwards the settings page shows the items the template usually needs; untick anything your payslip does not have under "My payslip includes" to hide it (amounts are kept), and use Quick add to add post pay, attendance bonus, meal allowance and more as custom additions; custom deductions suit after-tax items such as lodging, utilities, uniforms and insurance. Fine-grained rules (paid days, overtime paid next month, base floors and caps, enterprise annuity, tax already withheld) stay folded under Advanced. Tap Change template anytime; amounts are kept.',
            ),
          ),
          (
            question: L10nText('工资条上的加班费跟这个月排班对不上',
                'Overtime on my payslip does not match this month'),
            answer: L10nText(
              '先看是不是「加班费次月发放」：公司本月发的是上个月排班的加班费时，在设置页「加班」分组打开同名开关，加班费就按上月排班算，本月的出勤工时不变。综合工时制还要看月标准工时口径：公司按当月法定工作日 × 8 小时算时，在「工时」分组把口径改成「当月法定工作日 × 日标准」，每月标准工时会跟着当月日历自动变，不用再手改。',
              'First check whether overtime is paid one month later: if this month pays overtime from last month, turn on "Overtime paid next month" under Overtime — overtime then follows the previous schedule while this month worked hours stay the same. For comprehensive working hours also check the monthly standard: if the company uses the month statutory workdays × 8 h, pick "Workdays × hours/day" under Hours and the monthly standard follows each calendar month automatically.',
            ),
          ),
          (
            question: L10nText('不想一项项查，能不能让 AI 帮我对照工资条填设置？',
                'Can an AI map my payslip to the settings for me?'),
            answer: L10nText(
              '可以。先在设置页顶部「AI 填写助手」里点「填写我的工资资料」（可选）：按工资条、个税 App、排班与口径三组填好您手上有的信息（第三组「排班与口径」会按当前排班、本月统计与工资设置自动带入，可修改或清空；切换工资条月份会按该月重算排班方式、每班时长与班数，也可点「重新带入」恢复），生成固定格式的资料文本（只保存在填写页内存与剪贴板里，不写入手机，返回即清空；留空的项不会写入）。再点「复制提示词和我的资料」发给豆包等 AI → 把 AI 的回答整段粘回本页 → 点「解析预览」：逐项勾选要采用的字段（默认全选；会把已有数值改成 0 或关闭的行会有红字提醒），展开看 AI 的说明 / 假设以及「和当前设置相同」的字段 → 点「应用到设置」→ 回到设置页核对并点「保存」。App 本身不联网，提示词里只有字段说明和虚构示例、不含工资数字；工资条属于个人隐私，请只发给可信的 AI 服务。AI 没提到或格式不对的字段会原样保留。',
              'Yes. First open "AI setup helper" at the top of the settings page and tap Fill my pay details (optional): fill in the three groups - payslip, tax app, schedule and conventions - with what you have (group 3, schedule and conventions, is filled in from your current schedule, this month stats and pay settings and can be edited or cleared; changing the payslip month recalculates the shift pattern, shift length and shift counts for that month, and Refill restores them), and generate a fixed-format text (kept only in the page memory and clipboard, never saved to the phone, cleared when you leave; blank fields are omitted). Then tap Copy prompt + my details and send it to an AI such as Doubao. Paste the whole reply back, tap Preview, tick the fields you want to keep (all ticked by default; rows that would set an existing value to 0 or turn it off show a red warning), expand the AI notes and the fields already matching your settings, tap Apply to settings, then review and tap Save on the settings page. The app itself never goes online and the prompt contains only field descriptions and a fictional example, no salary figures; a payslip is private, so only send it to an AI service you trust. Fields the AI omits or formats wrongly are left as they are.',
            ),
          ),
          (
            question: L10nText('社保、公积金和个税 App 上的数怎么对应？',
                'How do social insurance, housing fund and the tax app numbers map?'),
            answer: L10nText(
              '工资条上养老、医疗、失业、公积金各有一笔个人扣款：用工资金额 ÷ 缴费比例能反推缴费基数，基数常和社保不同就选「手动」填基数；公积金基数可单独填（留空 = 同社保基数），社保与公积金的基数下限 / 上限在「高级设置」里填。个税 App 里的专项附加扣除照抄到「专项附加扣除」；「本期其他扣除」里去掉企业年金的剩余部分填到「其他税前扣除」；企业年金个人部分填在社保分组里的「企业年金」。年中才开始用时，可把年初到上月已经预扣的个税填到「此前已预扣税额」。个税口径默认工资薪金累计预扣；平台零工等劳务关系可在「个税口径」里切到劳务报酬预扣。',
              'Each of pension, medical, unemployment and housing fund shows an employee deduction: deduction ÷ rate gives the contribution base; if the bases differ, pick Manual and enter them — the housing fund base can be set separately (leave it empty to match the social base), and base floors and caps live under Advanced. Copy special deductions from the tax app into Special deductions; take the other deductions in the tax app, remove the enterprise annuity, and enter the rest as Other pre-tax deduction; enter the employee enterprise annuity under Enterprise annuity. If you start mid-year, put the tax already withheld earlier this year into Tax already withheld. Income tax defaults to salary cumulative withholding; gig or service relationships can switch Income tax method to labor remuneration withholding.',
            ),
          ),
          (
            question: L10nText('奖金每月不固定、还有年终奖，怎么填？',
                'My bonus varies each month and there is a year-end bonus - how do I enter them?'),
            answer: L10nText(
              '设置页工资分组里的奖金是每月固定的默认值（每月固定才填）。某个月的奖金或绩效不一样，就到工资页月视图的「本月变动与对账」里把「本月奖金 / 绩效」设成当月金额（可以是 0，只影响该月，点「恢复默认」还原），不用改默认值；也可以用「按月补发 / 补扣」记差额。年终奖在同一张卡片里按月单列填写。让 AI 填写时：每月固定写 bonus=金额，某月浮动写 monthlyBonus=YYYY-MM:金额，年终奖写 yearEndBonus=YYYY-MM:金额。年终奖计税在个税分组里选「并入综合所得」或「单独计税」（单独计税按年终奖 ÷ 12 定档、不并入累计预扣；政策延续至 2027-12-31；默认并入综合所得）。',
              'The bonus field in the pay settings is the fixed monthly default (fill it only if paid every month). When a month bonus or performance pay differs, set Monthly bonus / performance on the This month changes & reconcile card in the month view of the pay page (it may be 0, affects that month only, and Use default restores it) without changing the default; you can also record the difference with monthly back pay / deduction. Year-end bonus is entered per month on the same card. When asking an AI: write bonus=amount for a fixed monthly bonus, monthlyBonus=YYYY-MM:amount for a variable month, and yearEndBonus=YYYY-MM:amount for a year-end bonus. Under Income tax pick Combined income or Separate for the year-end bonus (separate uses bonus ÷ 12 to pick the bracket and stays outside cumulative withholding; the policy runs through 2027-12-31; combined is the default).',
            ),
          ),
          (
            question: L10nText('发工资后发现 App 估的数和工资条对不上，怎么办？',
                'After payday the app estimate does not match my payslip - what now?'),
            answer: L10nText(
              '到工资页月视图的「本月变动与对账」里点「发薪后对账」，填工资条应发合计（或个税 App 的本期收入），会自动显示与 App 估算应发的差额。差额为 0 记为「已对上」；不为 0 时可以一键选「记入本月奖金 / 绩效」（把差额加到本月奖金覆盖值，结果小于 0 时不可用）、「记入补发 / 补扣」（差额写入该月按月补发补扣）或「只记实际收入，不改计算」。年视图的「年度对账」汇总全年应发、已录与未录月份，还能填个税 App 全年收入来对比。实际收入只保存在本机，不上传。',
              'Open This month changes & reconcile in the month view of the pay page and tap Paycheck reconcile, then enter the payslip gross (or the current income from the tax app): the difference from the app estimate appears right away. A zero difference is saved as Matched; otherwise pick in one tap Add to this month bonus / performance (adds the difference to this month bonus override, unavailable if the result would be negative), Add to back pay / deduction (writes the difference into that month monthly back pay / deduction), or Record actual only, keep calculation. Yearly reconcile in the year view summarises the full-year gross, months entered and missing, and accepts an optional tax-app full-year income to compare. Actual income is stored on your phone only and never uploaded.',
            ),
          ),
        ],
      ),
      (
        heading: L10nText('闹钟', 'Alarms'),
        items: [
          (
            question: L10nText('一个班想响两次（起床一次、出门一次）',
                'I want two alarms for one shift'),
            answer: L10nText(
              '在编辑排班页那一班的卡片里，点「添加闹钟」。一个班最多配 10 条，每条可以起名字。',
              'On that shift\'s card in the schedule editor, tap "Add alarm". A shift can carry up to 10 alarms, and each one can have a name.',
            ),
          ),
          (
            question: L10nText('夜班要提前叫我', 'The night shift needs an earlier wake-up'),
            answer: L10nText(
              '也是在那张卡片里，把闹钟的钟点填成你要的时间就行。',
              'Same card — just set the alarm\'s time to whatever you want.',
            ),
          ),
          (
            question: L10nText('零点班配 23:00，到底响在哪天',
                'A midnight shift with a 23:00 alarm — which day does it ring on'),
            answer: L10nText(
              '列表里写着「前一天」或「次日」，那是按上班时间算出来的，不用自己判断。',
              'The list says "day before" or "next day" — that is worked out from the shift times, so you do not have to reason about it.',
            ),
          ),
          (
            question: L10nText('想只在某个班次那天提醒（比如每次大休早上出门）',
                'Remind me only on certain shifts (e.g. my days off)'),
            answer: L10nText(
              '闹钟页点「新建闹钟」，把重复切成「按班次」并勾上班次（休班也能选），还能填个标题；到这些班次那天会按与班次闹钟同一套落点规则响。',
              'Tap "New alarm" on the alarm page, switch Repeat to "By shift" and pick shifts (rest shifts included); you can also add a title. It rings on those shifts using the same timing rules as shift alarms.',
            ),
          ),
          (
            question: L10nText('哪天我不想被吵', 'I do not want to be woken on a particular day'),
            answer: L10nText(
              '闹钟页列着未来 30 天，每一天都能单独关掉。',
              'The alarm page lists the next 30 days, and each day can be switched off on its own.',
            ),
          ),
          (
            question: L10nText('早上想多躺十分钟', 'I want ten more minutes in the morning'),
            answer: L10nText(
              '「我的 → 闹钟 → 贪睡时长」，1 / 5 / 10 / 15 / 20 / 30 分钟。',
              'Me → Alarm → Snooze length — 1, 5, 10, 15, 20 or 30 minutes.',
            ),
          ),
          (
            question: L10nText('想用自己手机里的歌、或者只想要震动',
                'I want my own music as the alarm, or just vibration'),
            answer: L10nText(
              '「我的 → 闹钟 → 闹钟铃声」，可以选内置、系统铃声，或者从手机里挑一首；不想出声就选「仅震动」。',
              'Me → Alarm → Alarm ringtone — pick a built-in or system ringtone, or choose a track from your phone. For no sound at all, pick "Vibrate only".',
            ),
          ),
          (
            question: L10nText('闹钟一响太大声，想让它慢慢变响',
                'The alarm starts too loud — I want it to build up'),
            answer: L10nText(
              '「我的 → 闹钟 → 渐响」打开它，响铃时音量会在 20 秒内从无声升到你设定的音量。它不会超过系统的闹钟音量 —— 想更响就把手机侧边的闹钟音量调高。',
              'Turn on "Me → Alarm → Fade in" and the ringtone rises from silence to your set volume over 20 seconds. It never exceeds the system alarm volume — raise that with the side buttons if you want it louder.',
            ),
          ),
          (
            question: L10nText('睡前想确认明天几点响', 'I want to check tonight what time it rings tomorrow'),
            answer: L10nText(
              '闹钟页最上面那份「未来 30 天」的列表，按天列着。',
              'The "Shift alarms in next 30 days" list at the top of the alarm page lays it out day by day.',
            ),
          ),
        ],
      ),
      (
        heading: L10nText('待办', 'Todo'),
        items: [
          (
            question: L10nText('明天交班要提醒我', 'Remind me about the handover tomorrow'),
            answer: L10nText(
              '待办页右下角新建一条，填上时间，再把「提醒」设成提前多久。到点会弹通知。',
              'Add one from the button at the bottom right of the todo page, set its time, then set "Remind" to how far ahead you want. You get a notification at that moment.',
            ),
          ),
          (
            question: L10nText('每周三开会，不想每周手填一遍',
                'A meeting every Wednesday — I do not want to type it in each week'),
            answer: L10nText(
              '新建待办时把「重复」选上，可以按天、按星期几（能多选，比如周一三五）、按每月哪几天（比如 1 号和 15 号）、或者按班次（比如每次上夜班）自动出现。建好之后想改：待办页右上角的「重复待办」，点那一条就能改标题和规则。',
              'When you create the todo, turn on "Repeating" — it can repeat daily, on any chosen weekdays, on several days of the month (say the 1st and 15th), or on chosen shifts (say every night shift). To change one later: open "Repeating" at the top right of the todo page and tap it.',
            ),
          ),
          (
            question: L10nText('每次上夜班都要提醒我带工牌',
                'Remind me to bring my badge on every night shift'),
            answer: L10nText(
              '新建待办时把「重复」选到「按班次」，勾上夜班（可以多选）。它按班次名字匹配：换了排班表，只要新表里还有同名班次就继续生效；名字对不上时，「重复待办」面板会明确写出来。提醒时刻落在班次的值班时间里（比如夜班的凌晨 0 点）时，会按值班时间排在次日；钟点晚于上班时间、又不在值班窗口里（下班之后）时，落在前一天（也就是班次开始之前）；早于上班时间时，按离上班还是离下班近来定。',
              'Choose "By shift" as the repeat, then tick the night shift (several allowed). It matches by shift name — after switching schedules it keeps working as long as the new one has the same name; if not, the Repeating panel says so. A reminder moment inside the shift\'s working window (say midnight during a night shift) lands on the next day; otherwise it goes to whichever side of the shift it is nearer.',
            ),
          ),
          (
            question: L10nText('到点只想要通知、不要全屏闹钟',
                'I want a notification, not a full-screen alarm'),
            answer: L10nText(
              '那条待办里的「联动闹钟」关掉就行；开着的话它会像班次闹钟一样全屏响。',
              'Turn off "Linked alarm" on that todo. With it on, it rings full-screen exactly like a shift alarm.',
            ),
          ),
          (
            question: L10nText('做完的不想在列表里碍眼', 'Done items clutter the list'),
            answer: L10nText(
              '勾掉之后它会自己收进列表最下面那个「已完成 N 条」里。',
              'Tick one off and it drops into the "completed" section at the bottom of the list by itself.',
            ),
          ),
        ],
      ),
      (
        heading: L10nText('外观与设置', 'Look and settings'),
        items: [
          (
            question: L10nText('字太小', 'The text is too small'),
            answer: L10nText(
              '「我的 → 外观设置 → 字体大小」，四档，在系统字号基础上再放大或缩小，最终不超过系统字号的 1.5 倍。',
              'Me → Appearance settings → Text size. Four steps that scale on top of the system font size, capped at 1.5× the system size.',
            ),
          ),
          (
            question: L10nText('想换深色 / 主题色 / 想用英文',
                'I want dark mode, another accent colour, or English'),
            answer: L10nText(
              '主题与主色调在「我的 → 外观」，语言在「我的 → 外观设置」。',
              'Theme and accent colour are under Me → Appearance; language is under Me → Appearance settings.',
            ),
          ),
          (
            question: L10nText('手机发热、费电', 'The phone gets warm and the battery drains'),
            answer: L10nText(
              '「我的 → 外观设置」里把「液态玻璃」关掉。那个效果是最好看也最费电的一项。',
              'Under Me → Appearance settings, turn "Liquid glass" off. It is the nicest-looking effect and also the most expensive one.',
            ),
          ),
          (
            question: L10nText('圣诞外观在哪里打开、怎么关',
                'Where is the Christmas look, and how do I turn it off'),
            answer: L10nText(
              '解锁支持者后，在「我的 → 支持者 → 专属外观」或「我的 → 外观设置 → 圣诞外观」里打开或关闭，开关就在那一页。1 月 6 日之后开着时，外观设置里会提示圣诞季已过、可随时关闭，不会替您自动关掉。',
              'After unlocking Supporter, turn it on or off in Me → Supporter → Supporter looks, or via Me → Appearance settings → Christmas look; the switch is on that page. After January 6, Appearance settings notes that Christmas is over and you can turn it off anytime — it is never switched off for you.',
            ),
          ),
          (
            question: L10nText('想从头来一遍', 'I want to start over'),
            answer: L10nText(
              '「我的 → 数据 → 清空重置」，会回到刚装好的样子。',
              'Me → Data → Clear & reset takes the app back to how it looked when you first installed it.',
            ),
          ),
          (
            question: L10nText('换了手机，怎么把排班搬过去',
                'I got a new phone — how do I move my schedule over'),
            answer: L10nText(
              '「我的 → 数据备份 → 导出」，存成一个 .dshbackup 文件（可以放到网盘或电脑）。在新手机上装好 App，同一条路径选「导入」，选那个文件、确认覆盖，App 会自己重启一次，排班、待办、模板、闹钟、外观设置和你保存的铃声都回来了。',
              'Open Me → Backup → Export and save the .dshbackup file somewhere (a cloud drive or your computer). Install the app on the new phone, pick Import on the same screen, choose that file and confirm; the app restarts itself and your schedules, todos, templates, alarms, appearance settings and saved ringtones are all back.',
            ),
          ),
        ],
      ),
    ],
  ),
  (
    title: L10nText('它不对劲', 'Something looks wrong'),
    sections: [
      (
        heading: null,
        items: [
          (
            question: L10nText('闹钟到点只响、不弹响铃界面',
                'The alarm rings but no full-screen alarm appears'),
            answer: L10nText(
              '去「我的 → 权限」逐项开齐。小米手机还要单独开「后台弹出界面」和「锁屏显示」这两项，不开的话系统会拦掉响铃界面。三星手机要看「休眠应用」那一项。',
              'Open Me → Permissions and turn everything on. On Xiaomi phones also turn on "Background pop-up (MIUI)" and "Show on Lock screen (MIUI)" — without those the system blocks the alarm screen. On Samsung phones check "Sleeping apps".',
            ),
          ),
          (
            question: L10nText('重启手机后闹钟没恢复', 'Alarms did not come back after a restart'),
            answer: L10nText(
              '「我的 → 权限」里的「自启动」没开。开着它，重启后闹钟才排得回来。',
              '"Auto-start" under Me → Permissions is off. With it on, the alarms are scheduled again after a restart.',
            ),
          ),
          (
            question: L10nText('闹钟偶尔有一两次不响',
                'An alarm now and then does not go off'),
            answer: L10nText(
              '多半是厂商的省电策略把 App 的闹钟取消了，不是 App 自己漏排。'
                  '三星：设置 → 电池 → 后台使用限制，把「倒班助手Pro」从「睡眠应用」和「深度休眠应用」里去掉；'
                  '小米：我的 → 权限 → 自启动，并把「电池优化」设为不限制；'
                  '一加 / OPPO：我的 → 权限 → 自启动 / 后台运行，把「允许自启动」和「允许后台运行」都打开。'
                  '还是漏的话，去「我的 → 关于倒班助手Pro → 查看日志」看漏响那一刻：先找那次启动的「启动快照（重排前）」——'
                  '「系统下一跳」和「清单最早」对得上（哪怕是个已经过期的时间）就是广播被拦了下来，'
                  '对不上就是系统把那条记录删了；紧跟着的「上次退出原因」会写明是被强行停止 / 一键清理，'
                  '还是被系统的冻结器杀掉。'
                  '日志页底部可以一键「导出诊断包」—— 日志、设备与权限、已排闹钟清单、未来 7 天计划打个包，发给作者最快。',
              'Usually the vendor power-saving policy cancels the app\'s alarms — not the app skipping them. '
                  'Samsung: Settings → Battery → Background usage limits, remove the app from "Sleeping apps" and "Deep sleeping apps". '
                  'Xiaomi: Me → Permissions → Auto-start, and set Battery optimization to Unrestricted. '
                  'OnePlus / OPPO: Me → Permissions → Auto-launch, and turn on both "Allow auto-launch" and "Allow background activity". '
                  'If it still happens, open Me → About Shift Assistant Pro → View log at that time and find the "startup snapshot (before rescheduling)" line: '
                  'if the system\'s next alarm and the earliest entry in our list are the same moment (even one already past), the broadcast was blocked; '
                  'if they differ, the system deleted the record. The "last exit reason" line right after it says whether the app was force-stopped / cleaned up or killed by the system freezer. '
                  'The button at the bottom of the log page exports a diagnostics bundle — logs, device and permissions, the scheduled alarm list and the next 7 days of plan, zipped up for the author.',
            ),
          ),
          (
            question: L10nText('桌面小组件还是升级前的样子',
                'The home-screen widget still shows the old thing'),
            answer: L10nText(
              '打开一次 App 就好。卡片上的班次是上次打开 App 时算好的。',
              'Open the app once. The shifts on the card were worked out the last time the app ran.',
            ),
          ),
          (
            question: L10nText('今日卡底部的工作 / 工资块怎么设置发薪日 / 预计工资',
                'How do I set the payday or estimated pay in the Today widget\'s work block'),
            answer: L10nText(
              '在「工资设置 → 桌面小组件」里填每月发薪日（1–31，留空不显示；当月没有这一天按月末算）。预计工资默认隐藏，打开同一处的「在桌面小组件显示预计工资」才会显示本月预计应发；发薪日与预计工资需要先打开支持者的「工资计算」开关并填好工资配置，未开启时今日卡底部只显示今日工作倒计时与本月累计工时（本月工时按天更新）。',
              'Open Pay settings → Home-screen widget and set the monthly payday (1–31; leave empty to hide; months without that day use the last day). Estimated pay is hidden by default - turn on Show estimated pay on the widget in the same section. Both need the supporter Pay calculator switch on and pay settings filled in; otherwise the bottom block of the Today widget shows only the work countdown and hours so far this month.',
            ),
          ),
          (
            question: L10nText('小米桌面找不到小组件在哪加',
                'Can\'t find where to add the widget on a Xiaomi phone'),
            answer: L10nText(
              '长按桌面空白处 → 添加小部件 → 「支持小部件的应用」→「安卓小部件」。小米把它们藏在二级分类里。',
              'Long-press an empty spot on the home screen → Add widgets → "Apps that support widgets" → "Android widgets". Xiaomi hides them one level down.',
            ),
          ),
          (
            question: L10nText('日历上整月没有班次 / 某几天突然没了',
                'A whole month shows no shifts, or a few days suddenly went empty'),
            answer: L10nText(
              '去「我的 → 排班管理 → 排班时段」，看那几天归哪套班表。也可能是那段日子被设成了「无」。',
              'Open Me → Schedule management → Schedule timeline and see which schedule covers those days. It may also be that those dates were set to "none".',
            ),
          ),
          (
            question: L10nText('横屏、平板、车机上日历变成了左右两栏',
                'On a tablet, car screen or in landscape the calendar splits into two columns'),
            answer: L10nText(
              '这是正常的：屏幕够宽时左边是日期网格、右边是当天详情；只有又窄又矮的小窗（比如 200×400）才只显示当天那张卡，因为那个尺寸下网格看不清。手机横屏时闹钟页也会分成左右两栏，「新建闹钟」在标题行右上角。',
              'That is intended: on a wide screen the month grid sits on the left and the day\'s details on the right. Only a window that is both narrow and short (200×400, say) shows just the day card, because the grid is unreadable at that size. In phone landscape the alarm page also splits into two columns, with New alarm at the top right.',
            ),
          ),
        ],
      ),
    ],
  ),
];
