import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';
import '../../models/card_catalog.dart';

/// 真实牌面渲染（贴近实体三国杀卡面）：
///
/// ```
/// ┌──────────────────┐
/// │ ♥   【杀】        │  ← 左上角竖排花色+点数（8px 安全内边距）
/// │ K                │     顶部居中大号宋体/楷体牌名
/// │                  │
/// │    卡面插画        │  ← 官方牌面图等比铺满，不横向挤压
/// │                  │
/// │ ╭──────────────╮ │
/// │ │ 半透明羊皮纸效果简述 │ │  ← 深棕色小字，不遮挡插画
/// │ ╰──────────────╯ │
/// └──────────────────┘
/// ```
///
/// 尺寸铁律：**所有**调用方共用固定外框（默认 130×182，5:7 标准扑克比例），
/// 高一律由宽推导（`width * 1.4`），任何角标（伤害+1 / 两仪 / 潜龙 / 视为X）
/// 都只做 `Positioned` 悬浮叠加，绝不参与内部的 Column 高度分配 —— 这是之前
/// 「喝了酒之后【杀】看起来小一圈」的根因。
class CardFace extends StatelessWidget {
  final String typeKey;
  final String name;
  final String suitSymbol;
  final String points;
  final bool isRed;
  final int index;
  final bool selected;
  final bool showIndex;
  final double width;

  /// 兼容参数：为保证全项目比例一致，实际高度一律按 [heightFor] 由宽度推导
  final double height;

  final String? asTransformed;

  /// 是否显示左上角花色点数（结算区的牌可能没有花色信息）
  final bool showCorner;

  /// 服务端下发的「复制牌」标记（如武·诸葛亮【智哲】）。
  final bool copied;

  /// 「点数视为 2」标记（如武·关羽【绝武】获得他人牌后的手牌）：
  /// 左上角点数改用虚线描边数字 2，花色与原牌面主图保持不变。
  final bool treatAsPointTwo;

  const CardFace({
    super.key,
    required this.typeKey,
    required this.name,
    required this.suitSymbol,
    required this.points,
    required this.isRed,
    required this.index,
    this.selected = false,
    this.showIndex = true,
    this.width = handW,
    this.height = handH,
    this.asTransformed,
    this.showCorner = true,
    this.copied = false,
    this.treatAsPointTwo = false,
  });

  /// 手牌标准尺寸：118×165（宽高比 5:7，标准扑克牌比例）。
  /// 从 130×182 下调约 9%：给中央牌桌与上方操作栏腾出呼吸空间（手牌区不挤压牌桌）。
  static const double handW = 110;
  static const double handH = 154;

  /// 5:7 标准卡牌比例
  static const double cardAspect = 5 / 7;

  /// 由宽度推导出的牌高（130 → 182）
  static double heightFor(double width) => width / cardAspect;

  static bool hasArt(String typeKey) => _known.contains(typeKey);

  static const Set<String> _known = {
    'SHA', 'FIRE_SHA', 'THUNDER_SHA', 'SHAN', 'TAO', 'JIU',
    'GUO_HE_CHAI_QIAO', 'SHUN_SHOU_QIAN_YANG', 'WU_ZHONG_SHENG_YOU', 'DUEL',
    'WU_XIE_KE_JI', 'NAN_MAN_RU_QIN', 'WAN_JIAN_QI_FA', 'TAO_YUAN_JIE_YI',
    'WU_GU_FENG_DENG', 'JIE_DAO_SHA_REN', 'HUO_GONG', 'TIE_SUO_LIAN_HUAN', 'QI_ZHENG_XIANG_SHENG',
    'LE_BU_SI_SHU', 'BING_LIANG_CUN_DUAN', 'SHAN_DIAN',
    'ZHU_GE_LIAN_NU', 'ZHANG_BA_SHE_MAO', 'QING_GANG_JIAN', 'GUAN_SHI_FU',
    'BA_GUA_ZHEN', 'REN_WANG_DUN', 'BAI_YIN_SHI_ZI', 'TENG_JIA', 'TAI_PING_YAO_SHU',
    'HAN_BING_JIAN', 'CI_XIONG_SHUANG_GU_JIAN', 'FANG_TIAN_HUA_JI',
    'QI_LIN_GONG', 'GU_DING_DAO', 'QING_LONG_YAN_YUE_DAO', 'ZHU_QUE_YU_SHAN',
    'DEFENSIVE_HORSE', 'OFFENSIVE_HORSE',
    'HORSE_CHITU', 'HORSE_DILU', 'HORSE_JUYING', 'HORSE_ZHUAHUANG',
    'HORSE_ZIXING', 'HORSE_DAYUAN',
  };

  /// 楷体/宋体优先，缺字时回落到系统默认
  static const List<String> _cnFonts = <String>[
    'KaiTi',
    'STKaiti',
    'SimSun',
    'Songti SC',
  ];

  @override
  Widget build(BuildContext context) {
    final double w = width;
    final double h = heightFor(w);
    // 所有内部字号/间距都按宽度等比缩放，改尺寸不会破坏排版
    final double unit = w / handW;
    final info = CardCatalog.of(typeKey, name);
    // 坐骑按马名取专属牌面，其余按 typeKey 取图
    final String artKey = CardCatalog.artKey(typeKey, name);
    final accent = info.accent;
    final Color cornerColor = isRed ? const Color(0xFFFF8A80) : const Color(0xFFF5F5F5);

    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8 * unit),
        border: Border.all(
          color: selected
              ? const Color(0xFFFFC94D)
              : (copied ? const Color(0xCC7FF0E0) : accent),
          width: selected ? 3 : (copied ? 2.0 : 1.4),
        ),
        boxShadow: [
          BoxShadow(
            color: selected
                ? const Color(0xCCFFC94D)
                : (copied ? const Color(0x996FE7D8) : Colors.black54),
            blurRadius: selected ? 18 : (copied ? 12 : 7),
            offset: Offset(0, selected ? -4 : 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ---------- 1. 卡面插画（完整铺满，不叠加任何遮罩） ----------
          Image.asset(
            'assets/cards/$artKey.png',
            fit: BoxFit.cover,
            filterQuality: FilterQuality.high,
            gaplessPlayback: true,
            errorBuilder: (context, error, stack) =>
                _drawnFallback(info, accent, unit),
          ),

          // ---------- 1.5 复制牌：半透明青金幻影描边（不改动原牌面主图） ----------
          if (copied)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(7 * unit),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0x2278E6D6),
                        Color(0x00000000),
                        Color(0x22FFD54F),
                      ],
                    ),
                    border: Border.all(
                      color: const Color(0xAA6FE7D8),
                      width: 1.8 * unit,
                    ),
                  ),
                ),
              ),
            ),

          // ---------- 2. 左上角：花色 + 点数竖排（8px 安全内边距） ----------
          if (showCorner && (suitSymbol.isNotEmpty || points.isNotEmpty))
            Positioned(
              left: 8 * unit,
              top: 8 * unit,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    suitSymbol,
                    style: TextStyle(
                      fontSize: 16 * unit,
                      height: 1.0,
                      fontWeight: FontWeight.w900,
                      color: cornerColor,
                      shadows: const [
                        Shadow(color: Colors.black, blurRadius: 5),
                        Shadow(color: Colors.black, blurRadius: 2),
                      ],
                    ),
                  ),
                  const SizedBox(height: 1),
                  if (treatAsPointTwo)
                    SizedBox(
                      width: 20 * unit,
                      height: 22 * unit,
                      child: CustomPaint(
                        painter: _DashedTwoPainter(color: cornerColor, unit: unit),
                      ),
                    )
                  else
                    Text(
                      points,
                      style: TextStyle(
                        fontSize: 18 * unit,
                        height: 1.0,
                        fontWeight: FontWeight.w900,
                        color: cornerColor,
                        shadows: const [
                          Shadow(color: Colors.black, blurRadius: 5),
                          Shadow(color: Colors.black, blurRadius: 2),
                        ],
                      ),
                    ),
                ],
              ),
            ),

          // ---------- 2.5 复制牌角标（底部居中，避开左上点数与右下序号） ----------
          if (copied)
            Positioned(
              left: 0,
              right: 0,
              bottom: 4 * unit,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    padding: EdgeInsets.symmetric(
                        horizontal: 6 * unit, vertical: 1.6 * unit),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF3FC7B5), Color(0xFFC9A227)],
                      ),
                      borderRadius: BorderRadius.circular(4 * unit),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0x996FE7D8),
                          blurRadius: 6 * unit,
                        ),
                      ],
                    ),
                    child: Text(
                      '复制',
                      style: TextStyle(
                        fontSize: 8.5 * unit,
                        height: 1.1,
                        fontWeight: FontWeight.w900,
                        color: const Color(0xFF07201C),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          // ---------- 5. 右上角：视为X 转化角标（悬浮，不占排版） ----------
          if (asTransformed != null && asTransformed!.isNotEmpty)
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                padding: EdgeInsets.symmetric(
                    horizontal: 5 * unit, vertical: 2 * unit),
                decoration: BoxDecoration(
                  color: const Color(0xE6E65100),
                  borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(8 * unit)),
                ),
                child: Text('视为$asTransformed',
                    style: TextStyle(
                        fontSize: 8.5 * unit,
                        color: Colors.white,
                        fontWeight: FontWeight.bold)),
              ),
            ),

          // ---------- 6. 右下角：手牌序号（悬浮，不占排版） ----------
          if (showIndex)
            Positioned(
              right: 4 * unit,
              bottom: 3 * unit,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 3 * unit),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(3 * unit),
                ),
                child: Text('$index',
                    style: TextStyle(
                        fontSize: 8.5 * unit, color: Colors.white70)),
              ),
            ),
        ],
      ),
    );
  }

  /// 缺图时的绘制牌面（原来的样式，作为兜底）
  Widget _drawnFallback(CardInfo info, Color accent, double unit) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFBEF), Color(0xFFE9D9B4)],
        ),
      ),
      child: Column(
        children: [
          Container(
            height: 16 * unit,
            padding: EdgeInsets.symmetric(horizontal: 5 * unit),
            color: accent,
            child: Row(children: [
              Expanded(
                child: Text(info.category,
                    style: TextStyle(
                        fontSize: 9 * unit,
                        color: Colors.white,
                        fontWeight: FontWeight.bold)),
              ),
            ]),
          ),
          Expanded(
            child: Center(
              child: Text(name,
                  style: TextStyle(
                      fontFamily: _cnFonts.first,
                      fontFamilyFallback: _cnFonts.sublist(1),
                      fontSize: 22 * unit,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF2B1B12))),
            ),
          ),
          SizedBox(height: 8 * unit),
        ],
      ),
    );
  }
}

/// 「点数视为 2」的虚线数字 2：用路径 + 虚线笔触绘制，
/// 不需要额外字体或资源，随牌面尺寸等比缩放。
class _DashedTwoPainter extends CustomPainter {
  const _DashedTwoPainter({required this.color, required this.unit});

  final Color color;
  final double unit;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Path path = Path()
      ..moveTo(w * 0.18, h * 0.28)
      ..cubicTo(w * 0.20, h * 0.02, w * 0.82, h * 0.00, w * 0.80, h * 0.28)
      ..cubicTo(w * 0.78, h * 0.46, w * 0.52, h * 0.64, w * 0.18, h * 0.88)
      ..lineTo(w * 0.86, h * 0.88);

    // 先画一遍整体暗影，保证在亮色牌面上也清晰可读
    final Paint shadow = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2 * unit
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2 * unit);
    canvas.drawPath(path, shadow);

    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6 * unit
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final double dash = 3.0 * unit;
    final double gap = 1.8 * unit;
    for (final PathMetric metric in path.computeMetrics()) {
      double d = 0;
      while (d < metric.length) {
        final double e = math.min(d + dash, metric.length);
        canvas.drawPath(metric.extractPath(d, e), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedTwoPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.unit != unit;
}
