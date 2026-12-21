// app/lib/features/backup/backup_io.dart
//
// 备份文件的系统交互：保存（SAF 创建文档）、选择（SAF 打开文档）、重启 App。
// 大块字节不进 MethodChannel —— Dart 先写临时文件，原生只负责复制。

import 'dart:io';

import 'package:flutter/services.dart';

class BackupIo {
  static const MethodChannel _channel =
      MethodChannel('com.daoban.shiftassistantpro/settings');

  /// 让用户选保存位置并把 [sourcePath] 复制过去。
  /// 用户取消返回 null；失败抛 [PlatformException]。
  ///
  /// [mime] 只影响系统文件选择器的默认类型（备份是 `application/octet-stream`，
  /// 统计导出是 `text/csv`）；文件本身照原样复制。
  static Future<String?> save({
    required String suggestedName,
    required String sourcePath,
    String mime = 'application/octet-stream',
  }) async {
    final Map<dynamic, dynamic>? raw = await _channel.invokeMethod<Map>(
      'saveBackupFile',
      <String, Object?>{
        'name': suggestedName,
        'sourcePath': sourcePath,
        'mime': mime,
      },
    );
    return raw?['uri'] as String?;
  }

  /// 把临时文件 [sourcePath] 交给系统「保存到」，**无论结果如何都在 finally 里删掉它**
  /// （照抄 `backup_screen.dart` 导出那一支的写法，D4）。
  ///
  /// 诊断包（`log_screen.dart`）与统计 CSV（`stats_screen.dart`）都先写一份到
  /// 缓存目录再走 SAF —— 原生侧是在 `save` 返回前把源文件复制完的，所以这里删
  /// 不会伤到已保存的副本；不删的话每导出一次都在缓存里多留一份（诊断包可能
  /// 带用户写的待办标题与班次备注）。
  ///
  /// 返回值同 [save]：用户取消返回 null；失败照常抛 [PlatformException]；
  /// 删除失败的异常吞掉（不覆盖原本的结果）。
  static Future<String?> saveTempFile({
    required String suggestedName,
    required String sourcePath,
    String mime = 'application/octet-stream',
  }) async {
    try {
      return await save(
        suggestedName: suggestedName,
        sourcePath: sourcePath,
        mime: mime,
      );
    } finally {
      try {
        final File f = File(sourcePath);
        if (await f.exists()) await f.delete();
      } catch (_) {
        // 删临时文件失败不该盖掉导出本身的成败；缓存目录系统也会兜底清。
      }
    }
  }

  /// 让用户选一个备份文件；原生把它复制到缓存目录并返回本地路径。
  /// 用户取消返回 null；失败抛 [PlatformException]。
  static Future<String?> pick() async {
    final Map<dynamic, dynamic>? raw =
        await _channel.invokeMethod<Map>('pickBackupFile');
    return raw?['path'] as String?;
  }

  /// 冷重启 App。调用后进程会结束，导入的数据在下次 `main()` 里生效。
  static Future<void> restart() async {
    await _channel.invokeMethod<void>('restartApp');
  }
}
