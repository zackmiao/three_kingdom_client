import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/card_catalog.dart';
import '../../models/card_label.dart';
import 'card_face.dart';
import 'global_overlay.dart';
import 'skill_stage_frame.dart';

/// 移动场上牌的固定槽位顺序：武器、防具、-1 马、+1 马、3 个延时锦囊槽。
const List<String> moveFieldZoneOrder = <String>[
  'WEAPON',
  'ARMOR',
  'OFFENSIVE_HORSE',
  'DEFENSIVE_HORSE',
  'JUDGE1',
  'JUDGE2',
  'JUDGE3',
];

const List<String> _equipZones = <String>[
  'WEAPON',
  'ARMOR',
  'OFFENSIVE_HORSE',
  'DEFENSIVE_HORSE',
];

/// 槽位中文名（空槽位中央显示）。
String moveFieldZoneLabel(String zone) {
  switch (zone) {
    case 'WEAPON':
      return '武器牌';
    case 'ARMOR':
      return '防具牌';
    case 'OFFENSIVE_HORSE':
      return '-1马';
    case 'DEFENSIVE_HORSE':
      return '+1马';
  }
  return '延时锦囊';
}

bool _isJudgeZone(String zone) => zone.startsWith('JUDGE');

/// 场上一个槽位（装备槽或延时锦囊槽）。
class MoveFieldSlot {
  const MoveFieldSlot({
    required this.zone,
    this.cardId = '',
    this.name = '',
    this.typeKey = '',
    this.suit = '',
    this.point = '',
  });

  /// `WEAPON / ARMOR / OFFENSIVE_HORSE / DEFENSIVE_HORSE / JUDGE1..3`。
  final String zone;
  final String cardId;
  final String name;
  final String typeKey;
  final String suit;
  final String point;

  bool get hasCard => cardId.trim().isNotEmpty || name.trim().isNotEmpty;
  String get suitSymbol => suitSymbolOf(suit);
  bool get isRed => isRedSuit(suit);
  String get points => pointTextOf(point);
  String get artTypeKey =>
      typeKey.trim().isNotEmpty ? typeKey.trim() : (CardCatalog.typeKeyOfName(name) ?? '');
  String get zoneLabel => moveFieldZoneLabel(zone);

  MoveFieldSlot copyWith({String? zone}) => MoveFieldSlot(
        zone: zone ?? this.zone,
        cardId: cardId,
        name: name,
        typeKey: typeKey,
        suit: suit,
        point: point,
      );
}

/// 一行角色及其 7 个槽位（`slots` 始终按 [moveFieldZoneOrder] 归一化为 7 项）。
class MoveFieldRow {
  MoveFieldRow({
    required this.playerId,
    this.name = '',
    this.hero = '',
    required List<MoveFieldSlot> slots,
  }) : slots = _normalizeSlots(slots);

  final String playerId;
  final String name;
  final String hero;
  final List<MoveFieldSlot> slots;

  String get displayHero => hero.trim().isNotEmpty ? hero.trim() : (name.trim().isNotEmpty ? name.trim() : playerId);
}

List<MoveFieldSlot> _normalizeSlots(List<MoveFieldSlot> raw) {
  final Map<String, MoveFieldSlot> equip = <String, MoveFieldSlot>{};
  final List<MoveFieldSlot> judges = <MoveFieldSlot>[];
  for (final MoveFieldSlot s in raw) {
    final String z = s.zone.toUpperCase();
    if (z.startsWith('JUDGE')) {
      judges.add(s);
      continue;
    }
    if (_equipZones.contains(z)) {
      equip.putIfAbsent(z, () => s.copyWith(zone: z));
    }
  }
  final List<MoveFieldSlot> out = <MoveFieldSlot>[];
  for (final String z in _equipZones) {
    out.add(equip[z] ?? MoveFieldSlot(zone: z));
  }
  for (int i = 0; i < 3; i++) {
    final MoveFieldSlot? s = i < judges.length ? judges[i] : null;
    out.add(s == null ? MoveFieldSlot(zone: 'JUDGE${i + 1}') : s.copyWith(zone: 'JUDGE${i + 1}'));
  }
  return out;
}

/// 移动结果；`payload` 即回包串 `MOVE_CARD:cardId:fromPlayerId:toPlayerId:zone`。
class MoveFieldResult {
  const MoveFieldResult({
    required this.cardId,
    required this.fromPlayerId,
    required this.toPlayerId,
    required this.zone,
  });

  final String cardId;
  final String fromPlayerId;
  final String toPlayerId;
  final String zone;

  String get payload => 'MOVE_CARD:$cardId:$fromPlayerId:$toPlayerId:$zone';
}

/// `[[MOVEFIELD:...]]` 内层 payload 解析结果。
class MoveFieldPayload {
  const MoveFieldPayload({required this.title, required this.hint, required this.rows});

  final String title;
  final String hint;
  final List<MoveFieldRow> rows;
}

/// 解析 `[[MOVEFIELD:...]]` 内层 payload（外层标记由 `_overlayMarkerOf` 剥离）：
///
/// ```
/// 让节|点击或拖动一张牌到另一名角色的对应空槽位，再点【确定】|p1~骆统~骆统~DEFENSIVE_HORSE,12,的卢,DEFENSIVE_HORSE,SPADE,5;WEAPON,7,青龙偃月刀,WEAPON,SPADE,5|p2~神陆逊~神陆逊~
/// ```
///
/// - 行：`玩家id~玩家名~武将名~槽位;槽位…`
/// - 槽位：`zone,cardId,牌名,typeKey,花色,点数`（空槽位可省略，也可写 `WEAPON,,,,,`）
/// - 花色接受 `SPADE / HEART / CLUB / DIAMOND`、中文花色或 ♠♥♣♦；点数接受 `A~K` 或 `1~13`。
/// - 缺少两行时返回 `null`（调用方退回文字提示）。
MoveFieldPayload? parseMoveFieldPayload(String raw) {
  final String body = raw
      .trim()
      .replaceFirst(RegExp(r'^\[\[MOVEFIELD:'), '')
      .replaceFirst(RegExp(r'\]\]$'), '');
  final List<String> parts = body.split('|');
  if (parts.length < 4) return null;
  final String title = parts[0].trim();
  final String hint = parts[1].trim();
  final List<MoveFieldRow> rows = <MoveFieldRow>[];
  for (int i = 2; i < parts.length && rows.length < 2; i++) {
    final MoveFieldRow? row = _parseMoveFieldRow(parts[i]);
    if (row != null) rows.add(row);
  }
  if (rows.length < 2) return null;
  return MoveFieldPayload(title: title.isEmpty ? '移动场上牌' : title, hint: hint, rows: rows);
}

MoveFieldRow? _parseMoveFieldRow(String token) {
  final List<String> segs = token.split('~');
  if (segs.length < 2) return null;
  final String id = segs[0].trim();
  if (id.isEmpty) return null;
  final String name = segs[1].trim();
  final String hero = segs.length > 2 ? segs[2].trim() : '';
  final String slotBlob = segs.length > 3 ? segs.sublist(3).join('~').trim() : '';
  final List<MoveFieldSlot> slots = <MoveFieldSlot>[];
  if (slotBlob.isNotEmpty) {
    for (final String rawSlot in slotBlob.split(';')) {
      final MoveFieldSlot? s = _parseMoveFieldSlot(rawSlot);
      if (s != null) slots.add(s);
    }
  }
  return MoveFieldRow(playerId: id, name: name, hero: hero, slots: slots);
}

MoveFieldSlot? _parseMoveFieldSlot(String token) {
  final String t = token.trim();
  if (t.isEmpty) return null;
  final List<String> f = t.split(',');
  if (f.length < 2) return null;
  final String zone = f[0].trim().toUpperCase();
  if (zone.isEmpty) return null;
  final String cardId = f.length > 1 ? f[1].trim() : '';
  final String name = f.length > 2 ? f[2].trim() : '';
  final String typeKey = f.length > 3 ? f[3].trim() : '';
  final String suit = f.length > 4 ? f[4].trim() : '';
  final String point = f.length > 5 ? f[5].trim() : '';
  if (cardId.isEmpty && name.isEmpty) return MoveFieldSlot(zone: zone);
  return MoveFieldSlot(
    zone: zone,
    cardId: cardId,
    name: name,
    typeKey: typeKey,
    suit: suit,
    point: point,
  );
}

class _SlotRef {
  const _SlotRef(this.row, this.zone);

  final int row;
  final String zone;
}

class _MoveChoice {
  const _MoveChoice({required this.fromRow, required this.card, required this.toRow, required this.toZone});

  final int fromRow;
  final MoveFieldSlot card;
  final int toRow;
  final String toZone;
}

/// 【移动场上牌】通用弹窗（供【杨彪·让节】等技能复用）。
///
/// 双行槽位：上行为源角色、下行为目标角色；每行固定 7 槽
/// （武器、防具、-1 马、+1 马、3 个延时锦囊槽）。
/// 点击「有牌槽位」选中它，再点「另一行的合法空槽位」放下；
/// 也可以把牌直接拖到合法空槽位上。点【确定】回传 `MOVE_CARD:...`。
class MoveFieldCardOverlay extends StatefulWidget {
  const MoveFieldCardOverlay({
    super.key,
    required this.title,
    required this.rows,
    this.hint = '',
    required this.onConfirm,
    required this.onCancel,
    this.seconds,
    this.totalSeconds = 0,
  });

  final String title;
  final List<MoveFieldRow> rows;
  final String hint;
  final ValueChanged<MoveFieldResult> onConfirm;
  final VoidCallback onCancel;
  final ValueListenable<int>? seconds;
  final int totalSeconds;

  static const String overlayName = 'skill:移动场上牌';

  /// 打开移动面板；返回 `null` 表示取消（回包空串）。
  static Future<MoveFieldResult?> show(
    BuildContext context, {
    required String title,
    required List<MoveFieldRow> rows,
    String hint = '',
    ValueListenable<int>? seconds,
    int totalSeconds = 0,
  }) {
    return GlobalOverlays.instance.push<MoveFieldResult>(
      (_) => MoveFieldCardOverlay(
        title: title,
        rows: rows,
        hint: hint,
        seconds: seconds,
        totalSeconds: totalSeconds,
        onConfirm: (MoveFieldResult r) => GlobalOverlays.instance.pop<MoveFieldResult>(r),
        onCancel: () => GlobalOverlays.instance.pop<MoveFieldResult>(null),
      ),
      name: overlayName,
      scrim: true,
      barrierDismissible: false,
    );
  }

  @override
  State<MoveFieldCardOverlay> createState() => _MoveFieldCardOverlayState();
}

class _MoveFieldCardOverlayState extends State<MoveFieldCardOverlay> {
  _SlotRef? _selected;
  _MoveChoice? _move;

  MoveFieldSlot _slotAt(int rowIdx, String zone) {
    final MoveFieldSlot base = widget.rows[rowIdx].slots.firstWhere(
      (MoveFieldSlot s) => s.zone == zone,
      orElse: () => MoveFieldSlot(zone: zone),
    );
    final _MoveChoice? m = _move;
    if (m == null) return base;
    if (rowIdx == m.fromRow && zone == m.card.zone) return MoveFieldSlot(zone: zone);
    if (rowIdx == m.toRow && zone == m.toZone) return m.card.copyWith(zone: zone);
    return base;
  }

  bool _wouldAcceptDrop(String data, int rowIdx, String zone) {
    final List<String> f = data.split(':');
    if (f.length != 2) return false;
    final int fromRow = int.tryParse(f[0]) ?? -1;
    if (fromRow < 0 || fromRow == rowIdx) return false;
    final String fromZone = f[1];
    final MoveFieldSlot card = _slotAt(fromRow, fromZone);
    if (!card.hasCard) return false;
    if (_slotAt(rowIdx, zone).hasCard) return false;
    return _isJudgeZone(fromZone) ? _isJudgeZone(zone) : fromZone == zone;
  }

  void _onDropped(String data, int rowIdx, String zone) {
    if (!_wouldAcceptDrop(data, rowIdx, zone)) return;
    final List<String> f = data.split(':');
    final int fromRow = int.tryParse(f[0]) ?? -1;
    final MoveFieldSlot card = _slotAt(fromRow, f[1]);
    setState(() {
      _selected = null;
      _move = _MoveChoice(fromRow: fromRow, card: card, toRow: rowIdx, toZone: zone);
    });
  }

  void _onSlotTap(int rowIdx, String zone) {
    final _MoveChoice? m = _move;
    if (m != null) {
      if (rowIdx == m.fromRow && zone == m.card.zone) {
        // 点一下「刚被移走的那张牌」原来的空槽 → 撤销这次移动。
        setState(() => _move = null);
        return;
      }
      if (rowIdx == m.toRow && zone == m.toZone) {
        setState(() => _move = null);
        return;
      }
    }
    final MoveFieldSlot slot = _slotAt(rowIdx, zone);
    if (slot.hasCard) {
      setState(() {
        _move = null;
        _selected = _SlotRef(rowIdx, zone);
      });
      return;
    }
    final _SlotRef? src = _selected;
    if (src == null) return;
    if (!_isLegalDestination(src, rowIdx, zone)) return;
    final MoveFieldSlot card = _slotAt(src.row, src.zone);
    if (!card.hasCard) return;
    setState(() {
      _selected = null;
      _move = _MoveChoice(fromRow: src.row, card: card, toRow: rowIdx, toZone: zone);
    });
  }

  bool _isLegalDestination(_SlotRef src, int rowIdx, String zone) {
    if (rowIdx == src.row) return false;
    if (_slotAt(rowIdx, zone).hasCard) return false;
    final MoveFieldSlot card = _slotAt(src.row, src.zone);
    if (!card.hasCard) return false;
    return _isJudgeZone(src.zone) ? _isJudgeZone(zone) : src.zone == zone;
  }

  void _confirm() {
    final _MoveChoice? m = _move;
    if (m == null) return;
    widget.onConfirm(
      MoveFieldResult(
        cardId: m.card.cardId,
        fromPlayerId: widget.rows[m.fromRow].playerId,
        toPlayerId: widget.rows[m.toRow].playerId,
        zone: m.toZone,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SkillStageFrame(
      title: widget.title,
      hint: widget.hint,
      seconds: widget.seconds,
      totalSeconds: widget.totalSeconds,
      confirmEnabled: _move != null,
      onConfirm: _confirm,
      onCancel: widget.onCancel,
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          const double stripW = 30;
          const double gap = 8;
          final double availW = box.maxWidth - stripW - 4 - gap * 6;
          double tileW = (availW / 7).clamp(28.0, 96.0).toDouble();
          final double rowH = (box.maxHeight - 8) / 2;
          final double fitW = (rowH - 4) * 5 / 7;
          if (fitW > 0 && fitW < tileW) tileW = fitW;
          final double tileH = CardFace.heightFor(tileW);
          return Column(
            children: <Widget>[
              Expanded(child: _row(rowIdx: 0, tileW: tileW, tileH: tileH, stripW: stripW, gap: gap)),
              const SizedBox(height: 8),
              Expanded(child: _row(rowIdx: 1, tileW: tileW, tileH: tileH, stripW: stripW, gap: gap)),
            ],
          );
        },
      ),
    );
  }

  Widget _row({required int rowIdx, required double tileW, required double tileH, required double stripW, required double gap}) {
    final MoveFieldRow row = widget.rows[rowIdx];
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: stripW,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final String ch in row.displayHero.characters.take(5))
                  Text(
                    ch,
                    style: const TextStyle(
                      color: Color(0xFFFFE082),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      height: 1.08,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          for (int i = 0; i < moveFieldZoneOrder.length; i++) ...<Widget>[
            if (i > 0) SizedBox(width: gap),
            _slotWidget(rowIdx, moveFieldZoneOrder[i], tileW, tileH),
          ],
        ],
      ),
    );
  }

  Widget _slotWidget(int rowIdx, String zone, double w, double h) {
    final MoveFieldSlot slot = _slotAt(rowIdx, zone);
    final bool selectedSrc = _selected != null && _selected!.row == rowIdx && _selected!.zone == zone;
    final bool droppedHere = _move != null && _move!.toRow == rowIdx && _move!.toZone == zone;
    final bool canDrop = _selected != null && _isLegalDestination(_selected!, rowIdx, zone);
    final bool freedHere = _move != null && _move!.fromRow == rowIdx && _move!.card.zone == zone;

    Widget tile;
    if (slot.hasCard) {
      tile = _cardTile(slot, w, h, highlight: selectedSrc || droppedHere, dropped: droppedHere);
    } else {
      tile = _emptyTile(zone, w, h, highlight: canDrop || freedHere);
    }

    Widget body = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _onSlotTap(rowIdx, zone),
      child: tile,
    );

    if (slot.hasCard) {
      body = Draggable<String>(
        data: '$rowIdx:$zone',
        onDragStarted: () {
          setState(() {
            _move = null;
            _selected = _SlotRef(rowIdx, zone);
          });
        },
        onDraggableCanceled: (Velocity v, Offset o) {
          if (!mounted) return;
          setState(() => _selected = null);
        },
        onDragEnd: (DraggableDetails d) {
          if (!mounted || d.wasAccepted) return;
          setState(() => _selected = null);
        },
        feedback: Material(
          color: Colors.transparent,
          child: SizedBox(width: w, height: h, child: _cardTile(slot, w, h, highlight: true, dropped: false)),
        ),
        childWhenDragging: Opacity(opacity: 0.32, child: tile),
        child: body,
      );
    }

    return DragTarget<String>(
      onWillAcceptWithDetails: (DragTargetDetails<String> d) => _wouldAcceptDrop(d.data, rowIdx, zone),
      onAcceptWithDetails: (DragTargetDetails<String> d) => _onDropped(d.data, rowIdx, zone),
      builder: (BuildContext context, List<String?> candidate, List<dynamic> rejected) {
        final bool hovering = candidate.isNotEmpty;
        return SizedBox(
          width: w,
          height: h,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              boxShadow: hovering
                  ? const <BoxShadow>[
                      BoxShadow(color: Color(0x99FFD54F), blurRadius: 14, spreadRadius: 1),
                    ]
                  : const <BoxShadow>[],
            ),
            child: body,
          ),
        );
      },
    );
  }

  Widget _cardTile(MoveFieldSlot slot, double w, double h, {bool highlight = false, bool dropped = false}) {
    final Widget face = CardFace(
      typeKey: slot.artTypeKey,
      name: slot.name,
      suitSymbol: slot.suitSymbol,
      points: slot.points.isEmpty ? '?' : slot.points,
      isRed: slot.isRed,
      index: 0,
      showIndex: false,
      showCorner: true,
      width: w,
      height: h,
    );
    final Widget framed = AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: highlight ? const Color(0xFFFFD54F) : Colors.transparent,
          width: highlight ? 2 : 0,
        ),
        boxShadow: highlight
            ? const <BoxShadow>[
                BoxShadow(color: Color(0x99FFC107), blurRadius: 14, spreadRadius: 1),
              ]
            : const <BoxShadow>[],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: face,
      ),
    );
    return SizedBox(
      width: w,
      height: h,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          framed,
          if (dropped)
            Positioned(
              top: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xE61C1408),
                  border: Border.all(color: const Color(0xFFD4AF37)),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  '待移动',
                  style: TextStyle(color: Color(0xFFFFE082), fontSize: 9, fontWeight: FontWeight.w800),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _emptyTile(String zone, double w, double h, {bool highlight = false}) {
    final double fontSize = (w * 0.135).clamp(8.0, 12.0).toDouble();
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: const Color(0x38000000),
        borderRadius: BorderRadius.circular(7),
      ),
      child: CustomPaint(
        painter: _DashedBorderPainter(
          color: highlight ? const Color(0xFFFFD54F) : const Color(0x66C9B48A),
          radius: 7,
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              moveFieldZoneLabel(zone),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: highlight ? const Color(0xFFFFE082) : const Color(0x99C9B48A),
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 空槽位的虚线边框（不依赖第三方包，不用 ImageFilter 模糊）。
class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, this.radius = 7});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    const double dash = 5;
    const double gap = 4;
    final Path path = Path()..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final metric in path.computeMetrics()) {
      double d = 0;
      while (d < metric.length) {
        final double end = (d + dash).clamp(0.0, metric.length).toDouble();
        canvas.drawPath(metric.extractPath(d, end), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
