// app/test/backup_io_temp_test.dart
//
// 临时文件的生命周期：走系统「保存到」的导出（诊断包 / 统计 CSV）都要经过
// `BackupIo.saveTempFile` —— 无论成功、取消还是失败，落盘用的临时文件都必须删掉，
// 不能在缓存目录里越积越多。
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shiftassistantpro/features/backup/backup_io.dart';

const MethodChannel _settings =
    MethodChannel('com.daoban.shiftassistantpro/settings');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('backup_io_temp_test');
  });

  tearDown(() async {
    messenger.setMockMethodCallHandler(_settings, null);
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  Future<File> makeTemp([String name = 'x.zip']) async {
    final f = File(p.join(temp.path, name));
    await f.writeAsBytes(<int>[1, 2, 3]);
    return f;
  }

  test('保存成功：返回 uri，且临时文件被删掉', () async {
    final f = await makeTemp();
    messenger.setMockMethodCallHandler(_settings, (call) async {
      if (call.method == 'saveBackupFile') {
        // 原生侧此刻复制源文件 —— 源文件必须还在。
        expect(File((call.arguments as Map)['sourcePath'] as String).existsSync(),
            isTrue);
        return <String, Object>{'uri': 'content://saved/x.zip'};
      }
      return null;
    });

    final uri = await BackupIo.saveTempFile(
      suggestedName: 'x.zip',
      sourcePath: f.path,
      mime: 'application/zip',
    );

    expect(uri, 'content://saved/x.zip');
    expect(f.existsSync(), isFalse, reason: '保存完不删临时文件会一直占缓存');
  });

  test('用户取消（原生返回 null）：也删临时文件', () async {
    final f = await makeTemp('y.csv');
    messenger.setMockMethodCallHandler(_settings, (call) async => null);

    final uri = await BackupIo.saveTempFile(
      suggestedName: 'y.csv',
      sourcePath: f.path,
      mime: 'text/csv',
    );

    expect(uri, isNull);
    expect(f.existsSync(), isFalse, reason: '取消导出同样不能留下临时文件');
  });

  test('保存抛异常（PlatformException）：异常照常上抛，临时文件仍被删掉', () async {
    final f = await makeTemp('z.zip');
    messenger.setMockMethodCallHandler(_settings, (call) async {
      throw PlatformException(code: 'SAVE_BACKUP_FAILED');
    });

    await expectLater(
      BackupIo.saveTempFile(
          suggestedName: 'z.zip', sourcePath: f.path, mime: 'application/zip'),
      throwsA(isA<PlatformException>()),
    );
    expect(f.existsSync(), isFalse, reason: '失败路径也要在 finally 里清理');
  });
}
