import 'dart:io';

import 'package:flutter/services.dart';

/// 武将立绘视频（mp4）支持。
///
/// 设计取舍：
/// Windows 端**没有**可用的“零依赖内嵌视频”方案 —— `video_player_win` 与
/// `media_kit_libs_windows_video` 都会在 CMake 阶段联网拉 NuGet / libmpv 预编译包，
/// 一旦构建机断网就会直接编译失败（本项目曾因此踩坑）。
/// 因此这里采用“资源发现 + 系统播放器”的稳妥实现：
///   1. 启动后读取 `AssetManifest`，登记 `assets/heroes/*.mp4`；
///   2. 有视频的武将，立绘右下角显示 ▶ 角标；
///   3. 点击/长按立绘，用系统默认播放器播放该 mp4（影视级画质，不占 Flutter 渲染线程）。
///
/// 若后续构建机可稳定访问 GitHub/NuGet，只需把 [HeroVideoSupport.open] 换成
/// 内嵌播放器（media_kit / video_player_win）即可，调用点无需改动。
class HeroVideoSupport {
  HeroVideoSupport._();

  /// `assets/heroes/xxx.mp4` 形式的资源键集合。
  static Set<String>? _mp4Assets;
  static Future<void>? _loading;

  static const String _dir = 'assets/heroes/';

  /// 读取资源清单（进程内只做一次）。失败时视为没有任何 mp4。
  static Future<void> ensureLoaded() {
    return _loading ??= () async {
      try {
        final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
        _mp4Assets = manifest
            .listAssets()
            .where((k) =>
                k.startsWith(_dir) && k.toLowerCase().endsWith('.mp4'))
            .toSet();
      } catch (_) {
        _mp4Assets = <String>{};
      }
    }();
  }

  /// 该武将是否有 mp4 立绘。
  static bool has(String assetId) =>
      _mp4Assets?.contains('$_dir$assetId.mp4') ?? false;

  static String keyOf(String assetId) => '$_dir$assetId.mp4';

  /// 用系统默认播放器打开打包内的 mp4。
  ///
  /// [assetKey] 形如 `assets/heroes/mou_guanyu.mp4`；真实路径是
  /// `<exe 目录>/data/flutter_assets/<assetKey>`（release 与 debug 一致）。
  static Future<bool> open(String assetKey) async {
    if (!Platform.isWindows) return false;
    final exe = File(Platform.resolvedExecutable);
    final base = exe.parent.path;
    final candidates = <String>[
      '$base\\data\\flutter_assets\\${assetKey.replaceAll('/', '\\')}',
      // `flutter run` 时 assets 位于 build 目录的 debug bundle 中，上面那条同样成立
    ];
    for (final path in candidates) {
      if (!File(path).existsSync()) continue;
      try {
        await Process.start(
          'cmd',
          <String>['/c', 'start', '', path],
          mode: ProcessStartMode.detached,
        );
        return true;
      } catch (_) {
        return false;
      }
    }
    return false;
  }
}
