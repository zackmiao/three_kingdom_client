import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 模块热插拔开关（客户端侧）。
///
/// 与「出牌瞬时离手」「底部选项条」这类还没完全稳定、或需要在特定版本里
/// 临时关掉的功能对应：改 `config/feature_flags.json` 里一行布尔值即可，
/// 不需要重新编译客户端。
///
/// 查找顺序（第一个存在且可读的即为数据源）：
///   1. `config/feature_flags.json`（相对工作目录，开发期 `flutter run` 常见）
///   2. `../config/feature_flags.json`（项目并列布局：sanguosha/config/…）
///   3. 可执行文件同级 `config/feature_flags.json`（安装包布局）
///   4. 打包进 `assets/config/feature_flags.json` 的内置默认值
///
/// 解析失败 / 文件缺失一律「全部开启」：开关文件绝不能挡住启动。
/// 取值时按 mtime 热重载（最多每秒查一次磁盘）。
class FeatureFlags {
  FeatureFlags._();

  static final FeatureFlags instance = FeatureFlags._();

  static const String assetsFallback = 'assets/config/feature_flags.json';

  Map<String, bool> _values = const <String, bool>{};
  String _source = '(内置默认，全部开启)';
  int _lastStamp = -1;
  int _lastCheckMs = 0;
  bool _loaded = false;

  /// 数据来源（便于设置面板/日志里显示到底读的是哪份文件）。
  String get source => _source;

  /// 当前生效的开关数量。
  int get count => _values.length;

  /// 开关是否开启；未配置的键视为开启。
  bool isEnabled(String key) {
    if (key.isEmpty) return true;
    _maybeReload();
    return _values[key] ?? true;
  }

  bool isModeEnabled(String modeKey) => isEnabled('mode.$modeKey');

  bool isFeatureEnabled(String featureKey) => isEnabled('feature.$featureKey');

  /// 启动时调用一次即可（不调用也能工作，只是首次取值为默认值）。
  Future<void> load() async {
    _loaded = true;
    await _reload();
    debugPrint('[开关] 来源=$_source 生效项=${_values.length}');
  }

  /// 强制重读（设置面板里的「重新加载开关」会用到）。
  Future<void> reload() => _reload();

  Future<void> _reload() async {
    for (final f in _candidates()) {
      try {
        if (!f.existsSync()) continue;
        _apply(f.readAsStringSync(), f.path, f.lastModifiedSync().millisecondsSinceEpoch);
        return;
      } catch (_) {
        // 换下一个候选
      }
    }
    // 文件都没找到 → 用打包内置的那份
    try {
      final text = await rootBundle.loadString(assetsFallback);
      _apply(text, 'asset:$assetsFallback', -1);
    } catch (_) {
      _values = const <String, bool>{};
      _source = '(未找到配置，全部开启)';
    }
  }

  void _apply(String text, String source, int stamp) {
    final map = <String, bool>{};
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map) {
        decoded.forEach((k, v) {
          if (v is bool) map[k.toString()] = v;
        });
      }
    } catch (_) {
      // 语法错：保留旧值，不清空
      return;
    }
    _values = map;
    _source = source;
    _lastStamp = stamp;
    _lastCheckMs = DateTime.now().millisecondsSinceEpoch;
  }

  Iterable<File> _candidates() {
    final dirs = <String>[];
    try {
      dirs.add(Directory.current.path);
    } catch (_) {}
    try {
      dirs.add(File(Platform.resolvedExecutable).parent.path);
    } catch (_) {}
    final files = <File>[];
    for (final d in dirs) {
      files.add(File('$d/config/feature_flags.json'));
      files.add(File('$d/../config/feature_flags.json'));
    }
    return files;
  }

  void _maybeReload() {
    if (!_loaded) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastCheckMs < 1000) return;
    _lastCheckMs = now;
    for (final f in _candidates()) {
      try {
        if (!f.existsSync()) continue;
        if (f.lastModifiedSync().millisecondsSinceEpoch != _lastStamp) {
          _reload();
        }
        return;
      } catch (_) {
        return;
      }
    }
  }
}
