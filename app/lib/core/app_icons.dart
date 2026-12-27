// app/lib/core/app_icons.dart
//
// 图标语义名册（D18，批次 3 落地）：产品层只写 `AppIcons.<角色>`，`Icons.*` 只许出现在
// 本文件（守门见 `app/test/app_icon_guard_test.dart`）。
//
// 规矩：
//   - 全部 `static const IconData`（保 release 图标摇树）。
//   - 按用途命名，不按外观；不缩写。
//   - 默认 `_outlined` 一代；`_outline` / `_rounded` 为禁词（2026-12-28 换代时清零）。
//   - 无后缀的 Material 默认形态（`check` / `close` / `expand_more` / `expand_less` /
//     `keyboard_arrow_*` / `more_time` / `park` 以外的 23 种）原样保留、不换码点。
//   - 不写 `fill:` / `weight:` / `grade:` / `opticalSize:`。
import 'package:flutter/material.dart';

/// 图标语义名册：角色 → Material Icons 码点。
class AppIcons {
  AppIcons._();

  // ── 导航与通用动作 ──
  /// 返回上一月 / 上一页。
  static const IconData chevronPrevious = Icons.chevron_left_outlined;

  /// 进入下一层 / 下一月。
  static const IconData chevronNext = Icons.chevron_right_outlined;

  /// 向导下一步 / 继续。
  static const IconData arrowForward = Icons.arrow_forward_outlined;

  /// 展开（Material 无后缀默认形态，保留不换）。
  static const IconData expandMore = Icons.expand_more;

  /// 收起（Material 无后缀默认形态，保留不换）。
  static const IconData expandLess = Icons.expand_less;

  /// 折叠段展开（编辑页「班组设置」可折叠标题）。
  static const IconData sectionExpand = Icons.expand_more_outlined;

  /// 折叠段收起（编辑页「班组设置」可折叠标题）。
  static const IconData sectionCollapse = Icons.expand_less_outlined;

  /// 归档区展开（Material 无后缀默认形态，保留不换）。
  static const IconData archiveExpanded = Icons.keyboard_arrow_up;

  /// 归档区收起（Material 无后缀默认形态，保留不换）。
  static const IconData archiveCollapsed = Icons.keyboard_arrow_down;

  /// 上移一行 / 响铃页「上滑关闭」提示箭头。
  static const IconData chevronUp = Icons.keyboard_arrow_up_outlined;

  /// 下移一行。
  static const IconData chevronDown = Icons.keyboard_arrow_down_outlined;

  /// 添加 / 加号。
  static const IconData add = Icons.add_outlined;

  /// 添加一项（圆圈加号）。
  static const IconData addCircle = Icons.add_circle_outline_outlined;

  /// 移除 / 减号。
  static const IconData remove = Icons.remove_outlined;

  /// 移除一项（圆圈减号）。
  static const IconData removeCircle = Icons.remove_circle_outline_outlined;

  /// 保存 / 确认（对勾）。
  static const IconData confirm = Icons.check_outlined;

  /// 选中 / 已选标记（Material 无后缀默认形态，保留不换）。
  static const IconData selected = Icons.check;

  /// 关闭弹窗 / 清空颜色或日期。
  static const IconData close = Icons.close_outlined;

  /// 清空输入框 / 清除覆盖（Material 无后缀默认形态，保留不换）。
  static const IconData clear = Icons.close;

  /// 未选中的单选项（空心圆）。
  static const IconData unselected = Icons.circle_outlined;

  /// 搜索。
  static const IconData search = Icons.search;

  /// 刷新 / 重试。
  static const IconData refresh = Icons.refresh;

  /// 恢复默认 / 重置。
  static const IconData restart = Icons.restart_alt;

  /// 重置为出厂 / 恢复默认（提示条）。
  static const IconData reset = Icons.restore_outlined;

  /// 清空重置（危险动作入口）。
  static const IconData clearReset = Icons.delete_sweep_outlined;

  /// 删除。
  static const IconData delete = Icons.delete_outlined;

  /// 复制。
  static const IconData copy = Icons.copy_outlined;

  /// 复制全部。
  static const IconData copyAll = Icons.copy_all_outlined;

  /// 复制日志内容。
  static const IconData contentCopy = Icons.content_copy_outlined;

  /// 编辑。
  static const IconData edit = Icons.edit_outlined;

  /// 编辑备注 / 文本。
  static const IconData editNote = Icons.edit_note_outlined;

  /// 编辑排班 / 日历。
  static const IconData editCalendar = Icons.edit_calendar_outlined;

  /// 设置。
  static const IconData settings = Icons.settings_outlined;

  /// 调整 / 自定义（排班管理、工资覆盖、自定义模板）。
  static const IconData tune = Icons.tune_outlined;

  /// 换一换 / 切换模板 / 调整。
  static const IconData swap = Icons.swap_horiz_outlined;

  /// 下载 / 导出。
  static const IconData download = Icons.file_download_outlined;

  /// 导出备份。
  static const IconData backupExport = Icons.save_alt_outlined;

  /// 备份。
  static const IconData backup = Icons.backup_outlined;

  /// 导入备份 / 恢复备份。
  static const IconData backupRestore = Icons.settings_backup_restore_outlined;

  /// 打开外部页面。
  static const IconData openExternal = Icons.open_in_new_outlined;

  /// 打开文件夹 / 选择本地铃声文件。
  static const IconData folderOpen = Icons.folder_open_outlined;

  /// 编号列表（段序）。
  static const IconData numberedList = Icons.format_list_numbered;

  /// 手指点按（引导：按天改班）。
  static const IconData touch = Icons.touch_app_outlined;

  // ── 状态与提示 ──
  /// 成功 / 已完成。
  static const IconData success = Icons.check_circle_outlined;

  /// 错误 / 失败。
  static const IconData error = Icons.error_outlined;

  /// 信息 / 说明。
  static const IconData info = Icons.info_outlined;

  /// 帮助。
  static const IconData help = Icons.help_outlined;

  /// 小提示 / 建议。
  static const IconData tip = Icons.lightbulb_outlined;

  /// 同步失败。
  static const IconData syncProblem = Icons.sync_problem_outlined;

  // ── 勾选 / 单选控件 ──
  /// 复选框：已勾选。
  static const IconData checkBoxChecked = Icons.check_box_outlined;

  /// 复选框：未勾选。
  static const IconData checkBoxUnchecked = Icons.check_box_outline_blank;

  /// 单选框：已选中。
  static const IconData radioChecked = Icons.radio_button_checked;

  /// 单选框：未选中。
  static const IconData radioUnchecked = Icons.radio_button_off;

  // ── 日历 / 排班 / 待办 ──
  /// 日历 / 排班方案。
  static const IconData calendar = Icons.calendar_month_outlined;

  /// 按月视图。
  static const IconData monthView = Icons.calendar_view_month_outlined;

  /// 日期区间。
  static const IconData dateRange = Icons.date_range_outlined;

  /// 今天。
  static const IconData today = Icons.today_outlined;

  /// 日期事件（周期起始日）。
  static const IconData cycleStart = Icons.event_outlined;

  /// 待办 / 记录。
  static const IconData todo = Icons.event_note_outlined;

  /// 休息日 / 请假。
  static const IconData rest = Icons.event_busy_outlined;

  /// 班次时长 / 排程。
  static const IconData schedule = Icons.schedule_outlined;

  /// 时间 / 时长。
  static const IconData time = Icons.access_time_outlined;

  /// 周期 / 重复。
  static const IconData repeat = Icons.repeat;

  /// 存为模板。
  static const IconData saveAsTemplate = Icons.bookmark_add_outlined;

  /// 模板已保存（提示条）。
  static const IconData templateSaved = Icons.bookmark_added_outlined;

  /// 手动排班（加一个班）。
  static const IconData manualShift = Icons.add_business_outlined;

  /// 法定节假日 / 庆祝。
  static const IconData holiday = Icons.celebration_outlined;

  /// 夜班。
  static const IconData nightShift = Icons.nightlight_outlined;

  // ── 闹钟 / 铃声 ──
  /// 闹钟（导航与入口）。
  static const IconData alarm = Icons.alarm_outlined;

  /// 精准闹钟可用 / 下一次响铃。
  static const IconData alarmOn = Icons.alarm_on_outlined;

  /// 精准闹钟不可用。
  static const IconData alarmOff = Icons.alarm_off_outlined;

  /// 稍后提醒。
  static const IconData snooze = Icons.snooze_outlined;

  /// 测试闹钟。
  static const IconData testAlarm = Icons.bolt_outlined;

  /// 铃声 / 音乐。
  static const IconData ringtone = Icons.music_note_outlined;

  /// 音量。
  static const IconData volumeUp = Icons.volume_up_outlined;

  /// 仅震动。
  static const IconData vibrate = Icons.vibration;

  /// 预览铃声。
  static const IconData playPreview = Icons.play_circle_outlined;

  // ── 权限 / 外观 / 小组件 ──
  /// 权限总览。
  static const IconData permissionSummary = Icons.verified_user_outlined;

  /// 权限 / 安全。
  static const IconData shield = Icons.shield_outlined;

  /// 显示悬浮窗。
  static const IconData overlayWindow = Icons.aspect_ratio_outlined;

  /// 全屏通知。
  static const IconData fullScreen = Icons.fullscreen_outlined;

  /// 锁屏显示。
  static const IconData lockScreen = Icons.screen_lock_portrait_outlined;

  /// 自启动。
  static const IconData autoStart = Icons.power_settings_new_outlined;

  /// 电池优化 / 省电。
  static const IconData batterySaver = Icons.battery_saver_outlined;

  /// 睡眠模式。
  static const IconData sleep = Icons.bedtime_outlined;

  /// 启动加速。
  static const IconData startupSpeed = Icons.rocket_launch_outlined;

  /// 通知已开。
  static const IconData notificationsOn = Icons.notifications_active_outlined;

  /// 通知已关。
  static const IconData notificationsOff = Icons.notifications_off_outlined;

  /// 外观 / 主题配色。
  static const IconData palette = Icons.palette_outlined;

  /// 桌面小组件。
  static const IconData widgets = Icons.widgets_outlined;

  /// 系统更新 / 检查更新。
  static const IconData systemUpdate = Icons.system_update_outlined;

  /// 圣诞外观入口（圣诞树）。
  static const IconData christmasTree = Icons.park_outlined;

  /// 圣诞外观已开启徽标（实心树，Material 无后缀默认形态，保留不换）。
  static const IconData christmasTreeSolid = Icons.park;

  /// 雪花（非圣诞档的季节图标）。
  static const IconData snowflake = Icons.ac_unit;

  /// 支持者功能 / 图层。
  static const IconData layers = Icons.layers_outlined;

  /// 已解锁的支持者权益。
  static const IconData premium = Icons.workspace_premium_outlined;

  /// 锁定 / 未解锁。
  static const IconData lock = Icons.lock_outlined;

  /// 解锁 / 已付费。
  static const IconData unlocked = Icons.lock_open_outlined;

  /// 喜欢 / 赞助。
  static const IconData favorite = Icons.favorite_outlined;

  /// 请我喝杯奶茶。
  static const IconData support = Icons.local_cafe_outlined;

  /// 信笺 / 支持者页标题。
  static const IconData mail = Icons.mail_outlined;

  /// 二维码。
  static const IconData qrCode = Icons.qr_code_2_outlined;

  // ── 我的 / 关于 / 日志 ──
  /// 个人 / 我的页。
  static const IconData person = Icons.person_outlined;

  /// 运行日志。
  static const IconData log = Icons.notes_outlined;

  /// 更新日志。
  static const IconData changelog = Icons.new_releases_outlined;

  /// 开源许可。
  static const IconData license = Icons.code_outlined;

  /// 官网。
  static const IconData website = Icons.public_outlined;

  /// 源码仓库。
  static const IconData repository = Icons.source_outlined;

  /// 问题反馈。
  static const IconData bugReport = Icons.bug_report_outlined;

  /// 社区讨论（酷安）。
  static const IconData community = Icons.forum_outlined;

  /// 小红书。
  static const IconData xiaohongshu = Icons.photo_library_outlined;

  // ── 统计 ──
  /// 构成占比（百分号）。
  static const IconData percent = Icons.percent;

  /// 明细占比（环形图）。
  static const IconData donut = Icons.donut_small;

  /// 月度工时（柱状图）。
  static const IconData barChart = Icons.bar_chart_outlined;

  /// 饼图（统计入口）。
  static const IconData chartPie = Icons.pie_chart_outline_outlined;

  /// 统计事实 / 洞察。
  static const IconData insights = Icons.insights;

  /// 上班天数。
  static const IconData work = Icons.work_outlined;

  /// 休息天数 / 周末。
  static const IconData weekend = Icons.weekend_outlined;

  /// 加班时长（统计卡片，Material 无后缀默认形态，保留不换）。
  static const IconData overtimeSummary = Icons.more_time;

  /// 加班（补班动作，`_outlined` 一代）。
  static const IconData overtime = Icons.more_time_outlined;

  /// 最长连续上班。
  static const IconData trendUp = Icons.trending_up;

  /// 最长连续休息。
  static const IconData trendDown = Icons.trending_down;

  // ── 工资 ──
  /// 工资 / 工资条。
  static const IconData receipt = Icons.receipt_long_outlined;

  /// 工资钱包。
  static const IconData wallet = Icons.account_balance_wallet_outlined;

  /// 工资说明。
  static const IconData payments = Icons.payments_outlined;

  /// 计件。
  static const IconData pieceWork = Icons.inventory_2_outlined;

  /// 反推计算。
  static const IconData calculate = Icons.calculate_outlined;

  /// 核对 / 解析。
  static const IconData factCheck = Icons.fact_check_outlined;

  /// AI 助手 / 模板向导（星芒）。
  static const IconData sparkle = Icons.auto_awesome_outlined;

  /// 提交工资资料。
  static const IconData brief = Icons.description_outlined;
}
