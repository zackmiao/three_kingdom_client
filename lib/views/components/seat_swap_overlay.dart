import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/hero_model.dart';
import 'global_overlay.dart';
import 'hero_portrait.dart';

/// 座次调整弹窗中的一个席位。
///
/// 供【神鲁肃·榻谟】【司马师·败移】等涉及座次变化的技能统一复用。
class SeatSwapSeat {
  const SeatSwapSeat({
    required this.seat,
    required this.id,
    this.name = '',
    this.hero = '',
    this.force = '',
    this.locked = false,
  });

  /// 位次号（1 号位起）。
  final int seat;

  /// 玩家 id —— 回传协议（`SEAT_ORDER` / `SWAP_SEATS`）时使用的唯一标识。
  final String id;

  /// 玩家名（卡面副标题）。
  final String name;

  /// 武将名（立绘 / 势力 / 体力来源）。
  final String hero;

  /// 势力（可空；缺省时由武将池反查）。
  final String force;

  /// 锁定席位（如身份场主公、斗地主 3 号位）：不能拖出，也不能被拖入。
  final bool locked;

  SeatSwapSeat copyWith({int? seat, bool? locked}) {
    return SeatSwapSeat(
      seat: seat ?? this.seat,
      id: id,
      name: name,
      hero: hero,
      force: force,
      locked: locked ?? this.locked,
    );
  }
}

/// 座次调整结果。
class SeatSwapResult {
  const SeatSwapResult({required this.order, required this.changedIds});

  /// 调整后的座次（按位次升序；[SeatSwapSeat.seat] 已重排为 1..N）。
  final List<SeatSwapSeat> order;

  /// 位次发生变化的玩家 id（按新位次升序）。
  final List<String> changedIds;

  /// 只交换了两个人 → `SWAP_SEATS:a,b`；其余情况 → `SEAT_ORDER:id1,id2,...`（第 1 项即 1 号位）。
  bool get isSimpleSwap => changedIds.length == 2;

  String get payload => isSimpleSwap
      ? 'SWAP_SEATS:${changedIds.join(',')}'
      : 'SEAT_ORDER:${order.map((s) => s.id).join(',')}';
}

/// 通用座次调整 / 拖拽换位浮层。
///
/// 交互：按住一张武将卡拖到另一张武将卡上释放 → 立即交换两者的位次并在弹窗内预览；
/// 锁定席位带金色小锁，既不能拖出也不能被拖入；底部【重置】【取消】【确定】。
/// 点击【确定】后通过 [onConfirm] 回传 [SeatSwapResult]（`payload` 可直接作为回包数据）。
class SeatSwapOverlay extends StatefulWidget {
  const SeatSwapOverlay({
    super.key,
    required this.seats,
    this.title = '调整座次',
    this.hint,
    required this.onConfirm,
    this.onCancel,
  });

  /// 当前场上全部席位（顺序无关，内部按 [SeatSwapSeat.seat] 升序重排）。
  final List<SeatSwapSeat> seats;

  final String title;
  final String? hint;

  /// 点击【确定】：回传最终座次结果。
  final ValueChanged<SeatSwapResult> onConfirm;

  /// 点击【取消】/关闭：放弃本次调整。
  final VoidCallback? onCancel;

  /// 浮层栈名称。阶段推进清理过期浮层时按此名保留（座次面板正等着玩家应答）。
  static const String overlayName = 'skill:座次调整';

  /// 以浮层方式打开，返回最终结果（取消返回 null）。
  ///
  /// 调用方拿到结果后把 [SeatSwapResult.payload] 作为回包数据发给服务端即可。
  static Future<SeatSwapResult?> show(
    BuildContext context, {
    required List<SeatSwapSeat> seats,
    String title = '调整座次',
    String? hint,
  }) {
    return GlobalOverlays.instance.push<SeatSwapResult>(
      (_) => SeatSwapOverlay(
        seats: seats,
        title: title,
        hint: hint,
        onConfirm: (r) => GlobalOverlays.instance.pop<SeatSwapResult>(r),
        onCancel: () => GlobalOverlays.instance.pop<SeatSwapResult>(null),
      ),
      name: overlayName,
      scrim: true,
    );
  }

  @override
  State<SeatSwapOverlay> createState() => _SeatSwapOverlayState();
}

class _SeatSwapOverlayState extends State<SeatSwapOverlay> {
  static const double _cardW = 148;
  static const double _cardH = 208;

  /// 初始座次（按位次升序，seat 归一化为 1..N）。
  late final List<SeatSwapSeat> _initial;

  /// 当前预览座次（按位次升序）。
  late List<SeatSwapSeat> _order;

  final Set<String> _flash = <String>{};
  Timer? _flashTimer;
  String? _draggingId;
  String? _hoverId;

  @override
  void initState() {
    super.initState();
    final sorted = [...widget.seats]..sort((a, b) => a.seat.compareTo(b.seat));
    _initial = <SeatSwapSeat>[
      for (int i = 0; i < sorted.length; i++) sorted[i].copyWith(seat: i + 1),
    ];
    _order = List<SeatSwapSeat>.of(_initial);
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    super.dispose();
  }

  bool get _dirty {
    for (int i = 0; i < _initial.length; i++) {
      if (_initial[i].id != _order[i].id) return true;
    }
    return false;
  }

  void _reset() {
    if (!_dirty) return;
    setState(() {
      _order = List<SeatSwapSeat>.of(_initial);
      _flash.clear();
    });
  }

  void _swap(String aId, String bId) {
    if (aId == bId) return;
    final int i = _order.indexWhere((s) => s.id == aId);
    final int j = _order.indexWhere((s) => s.id == bId);
    if (i < 0 || j < 0 || i == j) return;
    if (_order[i].locked || _order[j].locked) return;
    final SeatSwapSeat a = _order[i];
    final SeatSwapSeat b = _order[j];
    setState(() {
      _order[i] = b.copyWith(seat: i + 1);
      _order[j] = a.copyWith(seat: j + 1);
      _flash
        ..clear()
        ..addAll(<String>[a.id, b.id]);
    });
    _flashTimer?.cancel();
    _flashTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(_flash.clear);
    });
  }

  void _confirm() {
    final changed = <String>[];
    for (int i = 0; i < _initial.length; i++) {
      if (_initial[i].id != _order[i].id) changed.add(_order[i].id);
    }
    widget.onConfirm(SeatSwapResult(
      order: List<SeatSwapSeat>.unmodifiable(_order),
      changedIds: List<String>.unmodifiable(changed),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return OverlayShell(
      title: widget.title,
      subtitle: widget.hint ?? '拖动武将卡到另一张武将卡上交换座次，锁定席位不可调整',
      width: 900,
      height: 620,
      actions: <Widget>[
        OverlayButton(
          label: '重置',
          icon: Icons.restart_alt,
          onTap: _dirty ? _reset : null,
        ),
        OverlayButton(
          label: '取消',
          onTap: widget.onCancel,
        ),
        OverlayButton(
          label: '确定',
          icon: Icons.check,
          primary: true,
          onTap: _confirm,
        ),
      ],
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _legend(),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 14,
              runSpacing: 14,
              children: <Widget>[
                for (final s in _order)
                  KeyedSubtree(
                    key: ValueKey<String>('seat-slot-${s.id}'),
                    child: _slot(s),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _legend() {
    final int locked = _order.where((s) => s.locked).length;
    return Row(
      children: <Widget>[
        const Icon(Icons.swap_horiz, size: 15, color: kOverlayGold),
        const SizedBox(width: 6),
        const Expanded(
          child: Text(
            '按住武将卡拖到另一张武将卡上释放即可交换位次',
            style: TextStyle(color: kOverlayMuted, fontSize: 12.5),
          ),
        ),
        if (locked > 0) ...<Widget>[
          const Icon(Icons.lock, size: 13, color: kOverlayGold),
          const SizedBox(width: 4),
          Text(
            '$locked 个锁定席位',
            style: const TextStyle(color: kOverlayGold, fontSize: 12),
          ),
        ],
      ],
    );
  }

  Widget _slot(SeatSwapSeat seat) {
    final bool isDragging = _draggingId == seat.id;
    final Widget card = _SeatCard(
      seat: seat,
      highlighted: _flash.contains(seat.id),
      dragging: isDragging,
    );

    final Widget target = DragTarget<String>(
      onWillAcceptWithDetails: (DragTargetDetails<String> d) =>
          !seat.locked && d.data != seat.id,
      onMove: (DragTargetDetails<String> d) {
        if (_hoverId != seat.id) setState(() => _hoverId = seat.id);
      },
      onLeave: (String? _) {
        if (_hoverId == seat.id) setState(() => _hoverId = null);
      },
      onAcceptWithDetails: (DragTargetDetails<String> d) {
        _hoverId = null;
        _draggingId = null;
        _swap(d.data, seat.id);
      },
      builder: (BuildContext context, List<String?> candidate, List<dynamic> rejected) {
        final bool hot = candidate.isNotEmpty && !seat.locked;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          width: _cardW,
          height: _cardH,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: hot ? kOverlayGold : Colors.transparent,
              width: hot ? 1.8 : 1.4,
            ),
            boxShadow: hot
                ? <BoxShadow>[
                    BoxShadow(
                      color: kOverlayGold.withValues(alpha: 0.4),
                      blurRadius: 16,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: card,
        );
      },
    );

    if (seat.locked) return target;

    return Draggable<String>(
      data: seat.id,
      maxSimultaneousDrags: 1,
      onDragStarted: () => setState(() => _draggingId = seat.id),
      onDragEnd: (_) {
        if (_draggingId != null || _hoverId != null) {
          setState(() {
            _draggingId = null;
            _hoverId = null;
          });
        }
      },
      onDraggableCanceled: (_, __) {
        if (_draggingId != null || _hoverId != null) {
          setState(() {
            _draggingId = null;
            _hoverId = null;
          });
        }
      },
      feedback: Material(
        color: Colors.transparent,
        child: SizedBox(
          width: _cardW,
          height: _cardH,
          child: _SeatCard(seat: seat, highlighted: true, dragging: true),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: target),
      child: target,
    );
  }
}

class _SeatCard extends StatelessWidget {
  const _SeatCard({
    required this.seat,
    this.highlighted = false,
    this.dragging = false,
  });

  final SeatSwapSeat seat;
  final bool highlighted;
  final bool dragging;

  @override
  Widget build(BuildContext context) {
    final HeroModel? model = HeroCatalog.instance.byName(seat.hero);
    final String force = seat.force.isNotEmpty ? seat.force : (model?.force ?? '');
    final Color forceColor = HeroModel.forceColor(force);
    final int hp = model?.hp ?? 0;

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF2A2113), Color(0xFF17110A)],
        ),
        border: Border.all(
          color: highlighted || dragging ? kOverlayGold : kOverlayGoldDim,
          width: highlighted || dragging ? 1.8 : 1.1,
        ),
        borderRadius: BorderRadius.circular(10),
        boxShadow: <BoxShadow>[
          if (highlighted || dragging)
            BoxShadow(
              color: kOverlayGold.withValues(alpha: 0.38),
              blurRadius: 16,
              spreadRadius: 1,
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                '${seat.seat}号位',
                style: const TextStyle(
                  color: kOverlayGold,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
              const Spacer(),
              if (seat.locked)
                const Tooltip(
                  message: '锁定席位，不可调整',
                  child: Icon(Icons.lock, size: 13, color: kOverlayGold),
                )
              else
                const Icon(Icons.drag_indicator, size: 13, color: kOverlayMuted),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  if (seat.hero.isEmpty)
                    Container(
                      color: const Color(0xFF241C10),
                      alignment: Alignment.center,
                      child: const Icon(Icons.person_outline,
                          size: 32, color: kOverlayMuted),
                    )
                  else
                    HeroPortrait(hero: seat.hero),
                  if (force.isNotEmpty)
                    Positioned(
                      left: 4,
                      top: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xCC000000),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: forceColor, width: 0.9),
                        ),
                        child: Text(
                          force,
                          style: TextStyle(
                            color: forceColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  if (hp > 0)
                    Positioned(
                      right: 4,
                      bottom: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
                        decoration: BoxDecoration(
                          color: const Color(0xCC000000),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '♥ $hp',
                          style: const TextStyle(
                            color: Color(0xFFFF8A80),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            seat.hero.isEmpty ? '未知武将' : seat.hero,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFFF0E3C2),
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            seat.name.isEmpty ? '—' : seat.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: kOverlayMuted, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}
