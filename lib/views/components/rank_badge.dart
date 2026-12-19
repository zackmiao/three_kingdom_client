import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/skill_rarity.dart';

/// 品阶徽章：普通 → 永恒 七阶「古风牌匾 / 神印」视觉体系。
///
/// 设计要点（与 ARCHITECTURE_STANDARDS 的 UI 原语一致）：
///  * **去矩形化**：左右内凹切角 + 四角斜切，配双层内缩描边与左右对称菱形角饰；
///  * **书法感文字**：楷/行楷回退 + letterSpacing 1.5 + 1px 深色浮雕投影；
///  * **渐进材质**：从素石青灰（普通）一路到紫微星海黑金（永恒），
///    越高阶越华丽：外发光、四角金饰、扫光、星芒、流光边框、微光粒子；
///  * **性能**：整枚徽章只有 1 个 CustomPaint；只有传说/神话/永恒才驱动动画，
///    其余六阶完全静态（不会因为列表里几十个徽章把帧率拖死）。
///
/// 使用位置（刻意收敛，避免牌桌主战场被堆砌）：
///  * 选将界面武将卡标题旁；
///  * 武将图鉴列表 / 图鉴技能条目；
///  * 局内长按或悬停查看技能详情时的技能标题旁。
///   **牌桌席位武将头像框上不放品阶徽章。**
class RankBadge extends StatefulWidget {
  const RankBadge({
    super.key,
    required this.rarity,
    this.label,
    this.compact = false,
    this.animate = true,
  });

  final SkillRarity rarity;

  /// 自定义文字（默认用品阶中文名）。
  final String? label;

  /// 紧凑尺寸（列表 / 技能条目里用）。
  final bool compact;

  /// 是否允许动画（传说及以上才有；静态场景可关掉）。
  final bool animate;

  @override
  State<RankBadge> createState() => _RankBadgeState();
}

class _RankBadgeState extends State<RankBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
  );

  bool get _needsAnim =>
      widget.animate && _styleOf(widget.rarity).animated;

  @override
  void initState() {
    super.initState();
    if (_needsAnim) _c.repeat();
  }

  @override
  void didUpdateWidget(covariant RankBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_needsAnim && !_c.isAnimating) {
      _c.repeat();
    } else if (!_needsAnim && _c.isAnimating) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = _styleOf(widget.rarity);
    final text = widget.label ?? widget.rarity.label;
    final fontSize = widget.compact ? 10.5 : 12.0;
    final textStyle = _textStyle(fontSize);

    final probe = TextPainter(
      text: TextSpan(text: text, style: textStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    final width = probe.width + (widget.compact ? 26 : 34);
    final height = widget.compact ? 21.0 : 25.0;

    return RepaintBoundary(
      child: SizedBox(
        width: width,
        height: height,
        child: _needsAnim
            ? AnimatedBuilder(
                animation: _c,
                builder: (_, __) => CustomPaint(
                  painter: _RankBadgePainter(
                    style: style,
                    text: text,
                    textStyle: textStyle,
                    phase: _c.value,
                  ),
                ),
              )
            : CustomPaint(
                painter: _RankBadgePainter(
                  style: style,
                  text: text,
                  textStyle: textStyle,
                  phase: 0.0,
                ),
              ),
      ),
    );
  }
}

TextStyle _textStyle(double fontSize) => TextStyle(
      fontSize: fontSize,
      height: 1.0,
      fontWeight: FontWeight.w900,
      letterSpacing: 1.5,
      // 系统里没有自定义字体时，回退到楷体 / 行楷 / 仿宋，保证「书法感」
      fontFamilyFallback: const ['KaiTi', 'STKaiti', 'SimSun', 'FangSong'],
      shadows: const [
        Shadow(offset: Offset(0, 1), blurRadius: 2, color: Color(0xCC000000)),
      ],
    );

// ── 七阶材质表 ────────────────────────────────────────────────────────────
class _RankStyle {
  const _RankStyle({
    required this.bg,
    required this.border,
    required this.borderInner,
    required this.text,
    this.glow,
    this.textGradient,
    this.sheen = false,
    this.cornerGems = false,
    this.starRing = false,
    this.particles = false,
    this.breath = false,
    this.animated = false,
  });

  /// 牌匾底色渐变（左上 → 右下）。
  final List<Color> bg;
  final Color border;
  final Color borderInner;

  /// 文字主色（无渐变时使用）。
  final Color text;

  /// 文字渐变（传了就用渐变覆盖 text）。
  final List<Color>? textGradient;

  /// 外发光色。
  final Color? glow;

  final bool sheen; // 斜向扫光
  final bool cornerGems; // 四角金饰
  final bool starRing; // 八角星芒 / 悬浮金环
  final bool particles; // 微光粒子
  final bool breath; // 呼吸光晕
  final bool animated; // 是否需要持续动画
}

_RankStyle _styleOf(SkillRarity r) {
  switch (r) {
    case SkillRarity.common: // 素石青灰
      return const _RankStyle(
        bg: [Color(0xFF3B424D), Color(0xFF22262C)],
        border: Color(0xFF64748B),
        borderInner: Color(0x5564748B),
        text: Color(0xFFCBD5E1),
      );
    case SkillRarity.rare: // 翠玉墨绿
      return const _RankStyle(
        bg: [Color(0xFF1B4D3E), Color(0xFF0F2E25)],
        border: Color(0xFF34D399),
        borderInner: Color(0x5534D399),
        text: Color(0xFFDCFCE7),
      );
    case SkillRarity.uncommon: // 深海靛蓝 + 外金内蓝
      return const _RankStyle(
        bg: [Color(0xFF1E3A8A), Color(0xFF172554)],
        border: Color(0xFFC9A227),
        borderInner: Color(0xFF60A5FA),
        text: Color(0xFFDBEAFE),
        glow: Color(0x663B82F6),
        cornerGems: true,
      );
    case SkillRarity.epic: // 暗紫檀 + 亮金双层
      return const _RankStyle(
        bg: [Color(0xFF581C87), Color(0xFF3B0764)],
        border: Color(0xFFEAB308),
        borderInner: Color(0xAAEAB308),
        text: Color(0xFFFEF08A),
        glow: Color(0x66A855F7),
        cornerGems: true,
        breath: true,
      );
    case SkillRarity.legendary: // 赤金朱砂 + 扫光
      return const _RankStyle(
        bg: [Color(0xFF991B1B), Color(0xFF450A0A)],
        border: Color(0xFFFACC15),
        borderInner: Color(0xFFB45309),
        text: Color(0xFFFFF7D6),
        textGradient: [Color(0xFFFFFFFF), Color(0xFFFDE68A)],
        glow: Color(0x77F59E0B),
        sheen: true,
        cornerGems: true,
        animated: true,
      );
    case SkillRarity.mythic: // 曜金绯红 + 星光 + 流光
      return const _RankStyle(
        bg: [Color(0xFFD97706), Color(0xFF991B1B), Color(0xFF311042)],
        border: Color(0xFFFFD24D),
        borderInner: Color(0xFFFF8A65),
        text: Color(0xFFFFF3C4),
        textGradient: [Color(0xFFFFF9E6), Color(0xFFFFC94D)],
        glow: Color(0x88F97316),
        sheen: true,
        cornerGems: true,
        starRing: true,
        breath: true,
        animated: true,
      );
    case SkillRarity.eternal: // 紫微星海黑金 + 金环 + 粒子
      return const _RankStyle(
        bg: [Color(0xFF1E1B4B), Color(0xFF6B21A8), Color(0xFFB45309)],
        border: Color(0xFFFFE066),
        borderInner: Color(0xFFE0AAFF),
        text: Color(0xFFFFFDF5),
        textGradient: [Color(0xFFFFFFFF), Color(0xFFF5D0FE), Color(0xFFFFD24D)],
        glow: Color(0x99A855F7),
        sheen: true,
        cornerGems: true,
        starRing: true,
        particles: true,
        breath: true,
        animated: true,
      );
  }
}

// ── 牌匾绘制 ──────────────────────────────────────────────────────────────
class _RankBadgePainter extends CustomPainter {
  _RankBadgePainter({
    required this.style,
    required this.text,
    required this.textStyle,
    required this.phase,
  });

  final _RankStyle style;
  final String text;
  final TextStyle textStyle;

  /// 0..1 循环相位（静态时为 0）。
  final double phase;

  /// 古风牌匾轮廓：四角斜切 + 左右内凹切角（去矩形化）。
  Path _plaquePath(Size s) {
    final w = s.width;
    final h = s.height;
    final cut = math.min(h * 0.34, 9.0); // 四角斜切
    final notch = h * 0.13; // 左右内凹深度
    final p = Path()
      ..moveTo(cut, 0)
      ..lineTo(w - cut, 0)
      ..lineTo(w, cut)
      ..lineTo(w, h / 2 - notch)
      ..lineTo(w - notch * 0.8, h / 2)
      ..lineTo(w, h / 2 + notch)
      ..lineTo(w, h - cut)
      ..lineTo(w - cut, h)
      ..lineTo(cut, h)
      ..lineTo(0, h - cut)
      ..lineTo(0, h / 2 + notch)
      ..lineTo(notch * 0.8, h / 2)
      ..lineTo(0, h / 2 - notch)
      ..lineTo(0, cut)
      ..close();
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = _plaquePath(size);
    final breath = style.breath
        ? 0.5 + 0.5 * math.sin(phase * 2 * math.pi)
        : 0.0;

    // ① 外发光（呼吸 / 常亮）
    if (style.glow != null) {
      final g = Paint()
        ..color = style.glow!.withValues(
            alpha: (style.glow!.a * (0.55 + 0.45 * breath)).clamp(0.0, 1.0))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 + 3 * breath);
      canvas.drawPath(path, g);
    }

    // ② 底色渐变
    final shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: style.bg,
    ).createShader(rect);
    canvas.drawPath(
      path,
      Paint()
        ..shader = shader
        ..isAntiAlias = true,
    );

    // ③ 顶部高光（一层极淡的釉面）
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height * 0.46),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x22FFFFFF), Color(0x00FFFFFF)],
        ).createShader(rect),
    );
    canvas.restore();

    // ④ 双层内缩描边
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = style.border,
    );
    final inner = _plaquePath(
      Size(size.width - 4, size.height - 4),
    ).transform(
      Matrix4.translationValues(2, 2, 0).storage,
    );
    canvas.drawPath(
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = style.borderInner,
    );

    // ⑤ 左右对称菱形角饰（高阶再加四角金点）
    _diamond(canvas, Offset(3.5, size.height / 2), 3.0, style.border);
    _diamond(canvas, Offset(size.width - 3.5, size.height / 2), 3.0, style.border);
    if (style.cornerGems) {
      const r = 1.8;
      for (final o in <Offset>[
        const Offset(6, 5),
        Offset(size.width - 6, 5),
        Offset(6, size.height - 5),
        Offset(size.width - 6, size.height - 5),
      ]) {
        canvas.drawCircle(o, r, Paint()..color = style.border);
      }
    }

    // ⑥ 斜向扫光（传说：每 3 秒一次；神话/永恒：持续流转）
    if (style.sheen) {
      canvas.save();
      canvas.clipPath(path);
      final t = style.animated ? phase : 0.0;
      final x = -size.width * 0.6 + t * size.width * 2.2;
      final band = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x00FFFFFF), Color(0x66FFFFFF), Color(0x00FFFFFF)],
        ).createShader(
            Rect.fromLTWH(x, 0, size.width * 0.5, size.height));
      canvas.save();
      canvas.rotate(-0.42);
      canvas.drawRect(
        Rect.fromLTWH(x, -size.height, size.width * 0.5, size.height * 3),
        band,
      );
      canvas.restore();
      canvas.restore();
    }

    // ⑦ 星芒 / 微光粒子（神话、永恒）
    if (style.starRing) {
      _starRing(canvas, size, breath);
    }
    if (style.particles) {
      _particles(canvas, size);
    }

    // ⑧ 文字（渐变 + 浮雕投影）
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: style.textGradient == null
            ? textStyle.copyWith(color: style.text)
            : textStyle.copyWith(
                foreground: Paint()
                  ..shader = LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: style.textGradient!,
                  ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
              ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    tp.paint(
      canvas,
      Offset((size.width - tp.width) / 2, (size.height - tp.height) / 2),
    );
  }

  void _diamond(Canvas canvas, Offset c, double r, Color color) {
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..lineTo(c.dx + r, c.dy)
      ..lineTo(c.dx, c.dy + r)
      ..lineTo(c.dx - r, c.dy)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  /// 八角星芒 + 悬浮金环（永恒 / 神话）
  void _starRing(Canvas canvas, Size size, double breath) {
    final center = Offset(size.width / 2, size.height / 2);
    final gold = Paint()
      ..color = style.border.withValues(alpha: 0.30 + 0.35 * breath)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    final rx = size.width / 2 - 1.2;
    final ry = size.height / 2 - 1.2;
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 + phase * 2 * math.pi;
      final o = Offset(center.dx + math.cos(a) * rx, center.dy + math.sin(a) * ry);
      final len = (i.isEven ? 3.4 : 2.2) * (0.75 + 0.35 * breath);
      final tip = Offset(
          center.dx + math.cos(a) * (rx + len), center.dy + math.sin(a) * (ry + len));
      canvas.drawLine(o, tip, gold);
    }
    canvas.drawOval(
      Rect.fromCenter(
          center: center, width: size.width * 0.92, height: size.height * 0.68),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = style.borderInner.withValues(alpha: 0.35),
    );
  }

  void _particles(Canvas canvas, Size size) {
    final rnd = math.Random(2027);
    for (var i = 0; i < 5; i++) {
      final x = rnd.nextDouble() * size.width;
      final y = rnd.nextDouble() * size.height;
      final tw = 0.35 + 0.65 * (0.5 + 0.5 * math.sin((phase + i * 0.2) * 2 * math.pi));
      canvas.drawCircle(
        Offset(x, y),
        0.9,
        Paint()..color = const Color(0xFFFFF3C4).withValues(alpha: 0.55 * tw),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RankBadgePainter old) =>
      old.phase != phase ||
      old.text != text ||
      old.style != style;
}
