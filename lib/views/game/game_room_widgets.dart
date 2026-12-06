// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_brace_in_string_interps
part of '../game_room_screen.dart';


/// 席位飘字（掉血 / 回复 / 护甲），坐标是舞台内的绝对位置
class _SeatFloat {
  final int seq;
  final Offset pos;
  final String text;
  final Color color;

  const _SeatFloat({
    required this.seq,
    required this.pos,
    required this.text,
    required this.color,
  });
}

/// 选中/拖动【杀】时从主武将卡拉出的动态准星线
class _AimLinePainter extends CustomPainter {
  final Offset from;
  final Offset to;
  final Color color;

  const _AimLinePainter({
    required this.from,
    required this.to,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final delta = to - from;
    final len = delta.distance;
    if (len < 8) return;

    // 外发光
    canvas.drawLine(
      from,
      to,
      Paint()
        ..color = color.withValues(alpha: 0.32)
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    // 虚线主束
    final dashPaint = Paint()
      ..color = color.withValues(alpha: 0.95)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    const dash = 11.0;
    const gap = 7.0;
    var travelled = 0.0;
    final unit = delta / len;
    while (travelled < len) {
      final end = (travelled + dash).clamp(0.0, len);
      canvas.drawLine(
        from + unit * travelled,
        from + unit * end,
        dashPaint,
      );
      travelled += dash + gap;
    }

    // 准星端点
    canvas.drawCircle(
      to,
      15,
      Paint()
        ..color = color.withValues(alpha: 0.20)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawCircle(
      to,
      8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color.withValues(alpha: 0.95),
    );
    canvas.drawCircle(
      to,
      2.6,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _AimLinePainter old) =>
      old.from != from || old.to != to || old.color != color;
}

/// 一个爆点光团（火攻命中 / 属性传导）
class _Burst {
  final int seq;
  final Offset pos;
  final Color color;

  const _Burst({required this.seq, required this.pos, required this.color});
}

/// 通用【伤害免疫】护体特效（服务端 SHOW_EFFECT|IMMUNE 触发）
class _ImmuneFx {
  final int seq;
  final Offset pos;
  final String label;

  const _ImmuneFx({required this.seq, required this.pos, required this.label});
}

/// 一张正在飞行的牌（摸牌时 typeKey 为 null → 画牌背）
class _FlyingCard {
  final int seq;
  final Offset from;
  final Offset to;
  final String? typeKey;
  final String name;
  final String suitSymbol;
  final String points;
  final bool isRed;
  final double width;
  final double height;
  final int delayMs;
  final double arc;

  const _FlyingCard({
    required this.seq,
    required this.from,
    required this.to,
    this.typeKey,
    this.name = '',
    this.suitSymbol = '',
    this.points = '',
    this.isRed = true,
    this.width = 76,
    this.height = 107,
    this.delayMs = 0,
    this.arc = 30,
  });
}

class _FlightCardBack extends StatelessWidget {
  final double width;
  final double height;

  const _FlightCardBack({required this.width, required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF6D2B1F), Color(0xFF2E1108)],
        ),
        border: Border.all(color: const Color(0xFFFFD54F), width: 1.4),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 8)],
      ),
      child: Center(
        child: Text('三',
            style: TextStyle(
                color: const Color(0xFFFFD54F).withValues(alpha: 0.75),
                fontSize: height * 0.28,
                fontWeight: FontWeight.w900)),
      ),
    );
  }
}

/// 扣置于武将牌上的牌（【弑龙】【成务】产生），用于成务选牌弹窗
class _ExiledCardInfo {
  final String ownerId; // 扣置在哪名角色的武将牌上
  final String typeKey;
  final String name;
  final String suitKey; // SPADE / HEART / CLUB / DIAMOND
  final String point;
  final int cardId;

  const _ExiledCardInfo({
    required this.ownerId,
    required this.typeKey,
    required this.name,
    required this.suitKey,
    required this.point,
    required this.cardId,
  });
}
