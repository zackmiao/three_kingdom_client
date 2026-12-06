// 通用【伤害免疫】护体特效：金色六边形护盾 + 涟漪扩散 + 技能名飘字。
//
// 由服务端 `SHOW_EFFECT|IMMUNE|<目标玩家ID>|<技能名>` 触发（例如谋关羽【义绝】
// 在 `DamageResolver` 扣血前拦截伤害成功时下发），道场也用于后续其它免伤/护体技能。
//
// 视觉约定（《三国杀移动版》风格的「护体」表现）：
//   · 目标武将卡正中央绽放金色六边形能量护盾（描边 + 内发光 + 缓慢旋转）
//   · 两层金色涟漪向外扩散并渐隐
//   · 上方浮现金色描边飘字「义绝 · 伤害免疫」
//   · 总时长 1200ms，结束后整体淡出
import 'dart:math' as math;

import 'package:flutter/material.dart';

class DamageImmuneOverlay extends StatelessWidget {
  const DamageImmuneOverlay({
    super.key,
    required this.label,
    this.size = 108,
    this.duration = const Duration(milliseconds: 1200),
  });

  /// 触发免疫的技能名（如「义绝」），显示为「<技能名> · 伤害免疫」
  final String label;

  /// 护盾直径（跟随武将卡尺寸缩放）
  final double size;

  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final text = label.isEmpty ? '伤害免疫' : '$label · 伤害免疫';
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.0, end: 1.0),
        duration: duration,
        curve: Curves.easeOut,
        builder: (ctx, t, child) {
          // 进场 0~0.18 快速展开，0.72 后开始整体淡出
          final grow = (t / 0.18).clamp(0.0, 1.0);
          final fade = t < 0.72 ? 1.0 : (1.0 - (t - 0.72) / 0.28).clamp(0.0, 1.0);
          return Opacity(
            opacity: fade,
            child: SizedBox(
              width: size * 1.9,
              height: size * 1.9,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // 两层涟漪（错开扩散）
                  for (final phase in const [0.0, 0.35])
                    _Ripple(progress: ((t - phase) / 0.65).clamp(0.0, 1.0), size: size),
                  // 六边形护盾
                  Transform.scale(
                    scale: 0.55 + 0.45 * grow,
                    child: CustomPaint(
                      size: Size.square(size),
                      painter: _HexShieldPainter(
                        pulse: 0.85 + 0.15 * math.sin(t * math.pi * 2),
                        opacity: fade,
                      ),
                    ),
                  ),
                  // 飘字：从护盾上方浮起
                  Positioned(
                    top: size * 0.06,
                    child: Transform.translate(
                      offset: Offset(0, -18 * t),
                      child: Text(
                        text,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                          color: Color(0xFFFFE082),
                          shadows: [
                            Shadow(color: Color(0xCC3A2400), blurRadius: 6, offset: Offset(0, 1)),
                            Shadow(color: Color(0xB3FFC107), blurRadius: 14),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Ripple extends StatelessWidget {
  const _Ripple({required this.progress, required this.size});

  final double progress;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (progress <= 0) return const SizedBox.shrink();
    final s = size * (0.6 + 0.9 * progress);
    return Opacity(
      opacity: (1.0 - progress).clamp(0.0, 1.0) * 0.75,
      child: Container(
        width: s,
        height: s,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFFFD54F), width: 2.0),
          boxShadow: const [
            BoxShadow(color: Color(0x66FFC107), blurRadius: 12, spreadRadius: 2),
          ],
        ),
      ),
    );
  }
}

class _HexShieldPainter extends CustomPainter {
  _HexShieldPainter({required this.pulse, required this.opacity});

  final double pulse;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2;
    final path = Path();
    for (var i = 0; i < 6; i++) {
      final angle = -math.pi / 2 + i * math.pi / 3;
      final p = Offset(center.dx + radius * math.cos(angle), center.dy + radius * math.sin(angle));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();

    // 内发光填充
    canvas.drawPath(
      path,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFF3C4).withValues(alpha: 0.42 * opacity),
            const Color(0xFFFFC94D).withValues(alpha: 0.20 * opacity),
            const Color(0x00000000),
          ],
          stops: const [0.0, 0.62, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );

    // 双层描边（外粗内细）
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2 * pulse
        ..color = const Color(0xFFFFE082).withValues(alpha: 0.95 * opacity),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = const Color(0xFFFFF8E1).withValues(alpha: 0.85 * opacity),
    );

    // 中心十字光点
    canvas.drawCircle(
      center,
      4.0 * pulse,
      Paint()..color = const Color(0xFFFFFDE7).withValues(alpha: 0.9 * opacity),
    );
  }

  @override
  bool shouldRepaint(covariant _HexShieldPainter old) =>
      old.pulse != pulse || old.opacity != opacity;
}
