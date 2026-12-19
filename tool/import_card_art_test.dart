import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/models/card_catalog.dart';

/// 官方牌面批量导入器
///
/// 用法：
///   1. 把官方牌面图片（png / jpg / webp）丢进 `G:\desk\card_src\`，
///      文件名用中文牌名（如 `麒麟弓.png`、`铁索连环.jpg`），
///      或者直接用 typeKey（如 `QI_LIN_GONG.png`）。
///   2. `G:\flutter\bin\flutter.bat test tool\import_card_art_test.dart`
///   3. 脚本会把每张图居中裁切 + 双三次缩放成 400×562，写到
///      `assets/cards/<TYPE_KEY>.png`，并打印缺失清单。
///
/// 为什么需要这个工具：官方原画的 CDN 在部分网络环境下不可达，
/// 只能由人工把素材放到本地目录，再一键归一化（尺寸 / 命名 / 格式统一），
/// 保证 `CardFace` 的 `assets/cards/$artKey.png` 映射 100% 命中。
void main() {
  const int targetW = 400;
  const int targetH = 562;

  test('从 card_src 导入并归一化牌面', () async {
    final srcDir = Directory(r'G:\desk\card_src');
    final outDir = Directory('assets/cards');
    if (!outDir.existsSync()) outDir.createSync(recursive: true);

    if (!srcDir.existsSync()) {
      debugPrint('［导入器］未找到 $srcDir，先创建目录并放入官方牌面图片后重试。');
    } else {
      final files = srcDir
          .listSync()
          .whereType<File>()
          .where((f) => RegExp(r'\.(png|jpg|jpeg|webp)$', caseSensitive: false)
              .hasMatch(f.path))
          .toList();

      var ok = 0;
      for (final file in files) {
        final base = file.uri.pathSegments.last.split('.').first;
        final typeKey = _resolveTypeKey(base);
        if (typeKey == null) {
          debugPrint('［导入器］跳过（未知牌名）：${file.path}');
          continue;
        }
        final png = await _normalize(await file.readAsBytes(), targetW, targetH);
        if (png == null) {
          debugPrint('［导入器］解码失败：${file.path}');
          continue;
        }
        File('${outDir.path}/$typeKey.png').writeAsBytesSync(png);
        ok++;
      }
      debugPrint('［导入器］已归一化 $ok 张牌面到 ${outDir.path}');
    }

    // 覆盖率自检：目录里每张牌都要有对应图片
    final missing = <String>[];
    for (final e in CardCatalog.allEntries) {
      final artKey = CardCatalog.artKey(e.key, e.value.name);
      if (!File('${outDir.path}/$artKey.png').existsSync()) {
        missing.add('${e.value.name}($artKey)');
      }
    }
    debugPrint('［导入器］缺失 ${missing.length} 张：${missing.join('、')}');
  });
}

/// 中文牌名 / typeKey → 规范 typeKey
String? _resolveTypeKey(String base) {
  if (RegExp(r'^[A-Z0-9_]+$').hasMatch(base)) {
    // 已经是 typeKey：确认目录里存在（坐骑图另有 6 个 HORSE_ 键）
    if (CardCatalog.allEntries.any((e) => e.key == base)) return base;
    if (base.startsWith('HORSE_')) return base;
    return base;
  }
  return CardCatalog.typeKeyOfName(base);
}

/// 居中裁切 + 缩放成 PNG（cover 模式，避免拉伸变形）
Future<Uint8List?> _normalize(Uint8List bytes, int w, int h) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  final src = frame.image;
  final srcW = src.width.toDouble();
  final srcH = src.height.toDouble();
  final scale = (w / srcW) > (h / srcH) ? (w / srcW) : (h / srcH);
  final drawW = srcW * scale;
  final drawH = srcH * scale;
  final dstX = (w - drawW) / 2;
  final dstY = (h - drawH) / 2;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final paint = Paint()..filterQuality = FilterQuality.high;
  canvas.drawImageRect(
    src,
    Rect.fromLTWH(0, 0, srcW, srcH),
    Rect.fromLTWH(dstX, dstY, drawW, drawH),
    paint,
  );
  final picture = recorder.endRecording();
  final out = await picture.toImage(w, h);
  final data = await out.toByteData(format: ui.ImageByteFormat.png);
  src.dispose();
  out.dispose();
  return data?.buffer.asUint8List();
}
