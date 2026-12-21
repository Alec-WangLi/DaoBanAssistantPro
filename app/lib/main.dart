import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/glass/glass.dart';
import 'core/glass/glass_refraction.dart';
import 'core/holiday_sync.dart';
import 'core/l10n.dart';
import 'features/alarm/alarm_service.dart';
import 'features/backup/backup_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 导入的备份要在**任何数据库打开之前**替换库文件（见 backup_service.dart）。
  // 失败不能拖垮启动：保留旧库，照常进入 App，用户可以在「我的 → 数据备份」重试。
  try {
    await BackupService.applyPendingRestore();
  } catch (e, s) {
    debugPrint('BackupService: 应用待恢复备份失败：$e\n$s');
  }
  // 关键：初始化 intl 中文 locale，否则 DateFormat(..., 'zh') 运行期抛异常导致整屏空白
  await initializeDateFormatting('zh');
  // 语言必须在**任何落库之前**定下来：首启播种（seedIfEmpty → defaultSchedule）
  // 会把方案名与班次名写进数据库，而这些文案是按当前语言生成的。若此时
  // L10n.locale 还是静态初值 'zh'，英文用户的第一套排班就是中文的。
  //
  // AppSettingsNotifier 稍后还会再读一次同一个键（它负责界面重建），
  // 两处取值一致，幂等。
  try {
    final sp = await SharedPreferences.getInstance();
    L10n.locale = sp.getString('language') ?? 'zh';
    // 法定节假日表：先把上次缓存的远程数据装上去（**同步、不联网**），联网刷新
    // 在首帧之后由 HomeShell 在后台做 —— 启动路径上不能多等一次网络。
    HolidaySync.installCached(sp);
  } catch (_) {
    // 读取失败就用默认中文、内置节假日表，与加这段之前的行为一致
  }
  await AlarmService.init();
  // 低端机（物理内存 < 4GB）关闭全局玻璃模糊，避免 BackdropFilter 拖垮 GPU。
  try {
    final ram = await AlarmService.getTotalRamBytes();
    if (ram > 0 && ram < 4 * 1024 * 1024 * 1024) {
      lowEndDevice = true;
    }
  } catch (_) {}
  recomputeGlassTiers();
  // 边缘折射用的 runtime effect 是异步加载的：先点着，**加载完再算一次档位**。
  // 不 await 它 —— 首帧宁可先没有折射，也不能让启动多等一次资源装载。
  GlassRefraction.warmUp().then((_) => recomputeGlassTiers());

  // 捕获 Flutter 框架错误 + 未处理异步错误，写入日志文件（「我的 → 关于倒班助手Pro → 查看日志」可看）
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    AlarmService.appendLog(
        'FLUTTER ERROR: ${details.exceptionAsString()}\n${details.stack ?? ''}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    AlarmService.appendLog('UNCAUGHT ERROR: $error\n$stack');
    return true;
  };

  runApp(const ProviderScope(child: ShiftAssistantApp()));
}
