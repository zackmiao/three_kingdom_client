import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 客户端武将插件“一将一插件、纯数据/配置声明”护栏。
///
/// `lib/heroes/<拼音>/<拼音>_plugin.dart` 只允许声明武将名、立绘、技能名、
/// [HeroMarkSpec]、[HeroButtonSpec]、文案与静态转化规则引用；
/// 禁止任何弹窗、Widget 树、Overlay 或专属机制 UI 代码。
/// 所有交互必须走 `lib/views/components/` 下的全局公共原语
/// （见 `reports/UNIFIED_STANDARDS_TABLE.md` 3.2 节）。
void main() {
  final pluginFiles = _heroPluginFiles();

  test('武将插件文件均为纯数据声明（const HeroPlugin）', () {
    expect(pluginFiles.length, greaterThanOrEqualTo(40));
    for (final file in pluginFiles) {
      final source = file.readAsStringSync();
      expect(
        RegExp(r'\bconst\s+HeroPlugin\s+\w+\s*=\s*HeroPlugin\s*\(')
            .hasMatch(source),
        isTrue,
        reason: '${file.path} 应只声明 const HeroPlugin 常量',
      );
      // 单个插件文件不应声明自己的类/组件。
      expect(
        RegExp(r'\bclass\s+\w+').hasMatch(source),
        isFalse,
        reason: '${file.path} 不应声明 class（弹窗/Widget 需上浮为公共原语）',
      );
    }
  });

  test('武将插件文件不得包含弹窗 / Widget / 机制 UI 代码', () {
    const banned = <String>[
      'showDialog(',
      'showModalBottomSheet(',
      'showGeneralDialog(',
      'showMenu(',
      'showSnackBar(',
      'OverlayEntry',
      'Overlay.of',
      'Overlay.',
      'GlobalOverlays',
      'Widget build(',
      'StatelessWidget',
      'StatefulWidget',
      'BuildContext',
      'Navigator.',
      'Scaffold(',
      'CustomPaint',
      'GestureDetector',
      'InkWell',
      'TextField(',
      'ElevatedButton',
      'TextButton',
      'IconButton',
      'MaterialPageRoute',
      'Container(',
      'Column(',
      'Row(',
      'Positioned(',
      'Stack(',
    ];
    final violations = <String>[];
    for (final file in pluginFiles) {
      final source = file.readAsStringSync();
      for (final token in banned) {
        if (source.contains(token)) {
          violations.add('${file.path} -> $token');
        }
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });
}

List<File> _heroPluginFiles() {
  final dir = Directory('lib/heroes');
  if (!dir.existsSync()) return <File>[];
  return dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) {
        final segs = f.path.replaceAll('\\', '/').split('/');
        // 只统计 lib/heroes/<拼音>/<拼音>_plugin.dart 这类单武将插件；
        // lib/heroes/hero_plugin.dart 是公共数据结构定义，不在此列。
        return segs.length >= 4 &&
            segs.last.endsWith('_plugin.dart') &&
            segs[segs.length - 2] != 'heroes';
      })
      .toList();
}
