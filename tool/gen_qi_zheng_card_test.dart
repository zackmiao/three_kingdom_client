// 生成【奇正相生】高清牌面：assets/cards/QI_ZHENG_XIANG_SHENG.png
//
// 用法（在 Three_Kingdom_Client 目录下）：
//   G:\flutter\bin\flutter.bat test tool\gen_qi_zheng_card_test.dart
//
// 设计说明：
//  - 尺寸 400×562（= 既有 200×281 牌面的 2 倍，缩放显示更清晰）；
//  - 锦囊牌配色：墨绿底 + 双线描金边框 + 云纹角饰；
//  - 主体为阴阳鱼（奇正相生＝奇正相生、阴阳互变），下方水墨山峦剪影；
//  - 牌名「奇正相生」竖排于左侧，用行楷字体（C:\Windows\Fonts\STXINGKA.TTF）；
//  - 左上角（花色/点数）与右下角（序号）刻意留空，避免与 CardFace 叠加的文字重影。
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const double kCardW = 400;
const double kCardH = 562;

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void _textCentered(Canvas canvas, String s, Offset center, double size,
    Color color, {String family = 'XingKai', bool bold = false}) {
  final tp = TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(
        fontFamily: family,
        fontSize: size,
        height: 1.0,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        color: color,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
}

void _cornerFlourish(Canvas canvas, Offset o, double sx, double sy, Paint p) {
  // 简单的云纹角饰：三段同心弧
  for (var i = 0; i < 3; i++) {
    final r = 18.0 + i * 9;
    final rect = Rect.fromCircle(center: o, radius: r);
    canvas.drawArc(rect, sx > 0 ? (sy > 0 ? 0 : -math.pi / 2) : (sy > 0 ? math.pi / 2 : math.pi), math.pi / 2, false, p);
  }
}

void _drawCard(Canvas canvas) {
  const w = kCardW;
  const h = kCardH;
  const gold = Color(0xFFD8B45A);
  const goldSoft = Color(0x88D8B45A);

  // ── 底色：墨绿到近黑的竖向渐变 ────────────────────────────────
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, w, h),
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        const Offset(0, h),
        const [Color(0xFF2A3A26), Color(0xFF17231A), Color(0xFF0B120D)],
        const [0.0, 0.55, 1.0],
      ),
  );

  // ── 纸纹：随机淡点 + 两道斜向笔触 ─────────────────────────────
  final rnd = math.Random(20240612);
  final grain = Paint()..color = const Color(0x0AFFFFFF);
  for (var i = 0; i < 1400; i++) {
    canvas.drawCircle(
      Offset(rnd.nextDouble() * w, rnd.nextDouble() * h),
      rnd.nextDouble() * 1.4 + 0.3,
      grain,
    );
  }

  // ── 双线描金边框 ──────────────────────────────────────────────
  canvas.drawRRect(
    RRect.fromRectAndRadius(
        const Rect.fromLTWH(9, 9, w - 18, h - 18), const Radius.circular(16)),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..color = gold,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
        const Rect.fromLTWH(22, 22, w - 44, h - 44), const Radius.circular(11)),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = goldSoft,
  );

  // ── 四角云纹 ──────────────────────────────────────────────────
  final flourish = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..color = goldSoft;
  _cornerFlourish(canvas, const Offset(44, 44), 1, 1, flourish);
  _cornerFlourish(canvas, const Offset(w - 44, 44), -1, 1, flourish);
  _cornerFlourish(canvas, const Offset(44, h - 44), 1, -1, flourish);
  _cornerFlourish(canvas, const Offset(w - 44, h - 44), -1, -1, flourish);

  // ── 水墨山峦（底部剪影） ──────────────────────────────────────
  final hills = Path()
    ..moveTo(26, 496)
    ..quadraticBezierTo(92, 414, 152, 480)
    ..quadraticBezierTo(206, 538, 272, 462)
    ..quadraticBezierTo(324, 404, 374, 486)
    ..lineTo(374, 528)
    ..lineTo(26, 528)
    ..close();
  canvas.drawPath(hills, Paint()..color = const Color(0x66000000));
  final hills2 = Path()
    ..moveTo(26, 520)
    ..quadraticBezierTo(120, 470, 210, 516)
    ..quadraticBezierTo(300, 556, 374, 512)
    ..lineTo(374, 534)
    ..lineTo(26, 534)
    ..close();
  canvas.drawPath(hills2, Paint()..color = const Color(0x99000000));

  // ── 阴阳鱼（奇正相生） ────────────────────────────────────────
  const c = Offset(262, 286);
  const r = 92.0;
  const ivory = Color(0xFFEADCB6);
  const inkDark = Color(0xFF121C15);
  canvas.drawCircle(c, r, Paint()..color = ivory);
  final half = Path()
    ..addArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, math.pi)
    ..close();
  canvas.drawPath(half, Paint()..color = inkDark);
  canvas.drawCircle(c + const Offset(0, -r / 2), r / 2, Paint()..color = inkDark);
  canvas.drawCircle(c + const Offset(0, r / 2), r / 2, Paint()..color = ivory);
  canvas.drawCircle(c + const Offset(0, -r / 2), r / 6.5, Paint()..color = ivory);
  canvas.drawCircle(c + const Offset(0, r / 2), r / 6.5, Paint()..color = inkDark);
  canvas.drawCircle(
    c,
    r,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4
      ..color = gold,
  );
  canvas.drawCircle(
    c,
    r + 10,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = goldSoft,
  );

  // ── 牌名：竖排「奇正相生」 ────────────────────────────────────
  const title = ['奇', '正', '相', '生'];
  var y = 152.0;
  for (final ch in title) {
    _textCentered(canvas, ch, Offset(96, y + 34), 68, const Color(0xFFF6E7BC));
    y += 74;
  }

  // ── 朱印「谋」 ────────────────────────────────────────────────
  const sealRect = Rect.fromLTWH(72, 462, 50, 50);
  canvas.drawRRect(
    RRect.fromRectAndRadius(sealRect, const Radius.circular(5)),
    Paint()..color = const Color(0xFF9E2B22),
  );
  _textCentered(canvas, '谋', sealRect.center, 32, const Color(0xFFF3E4C8),
      family: 'Kai', bold: true);

  // ── 类别标注 ──────────────────────────────────────────────────
  _textCentered(canvas, '锦 囊 牌', const Offset(262, 452), 22,
      const Color(0xCCD8B45A), family: 'Kai');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('生成【奇正相生】高清牌面', () async {
    await _loadFont('XingKai', r'C:\Windows\Fonts\STXINGKA.TTF');
    await _loadFont('Kai', r'C:\Windows\Fonts\simkai.ttf');

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, kCardW, kCardH));
    _drawCard(canvas);
    final picture = recorder.endRecording();
    final image = await picture.toImage(kCardW.toInt(), kCardH.toInt());
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    expect(data, isNotNull);

    final out = File('assets/cards/QI_ZHENG_XIANG_SHENG.png');
    out.writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('WROTE ${out.path} ${out.lengthSync()} bytes');
    expect(out.lengthSync(), greaterThan(30000));
  });
}
