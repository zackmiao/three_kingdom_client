// 【双行控顶拖拽面板】StarOrderOverlay
//
// 供【观星】等「排列牌堆顶 / 星」的技能复用；挂入 GlobalOverlays 统一浮层体系
// （金边黑底卡片 = OverlayShell；无 Intrinsic / 无模糊 / 固定安全区）。
//
// 布局：
//   - 上方一行：牌堆顶（从左到右 = 从顶到底，越靠左越先被摸到）
//   - 下方一行：星（暂存在武将牌上的牌）
// 交互：
//   - 点击一张牌：在「牌堆顶 / 星」两行之间移动；
//   - 拖拽一张牌到另一张牌上：插入到那张牌之前（可跨行，可横向调序）；
//   - 拖拽到某一行空白处：追加到该行末尾；
//   - 底部一行实时提示当前操作规则；
//   - 点【确定】回传 topOrder 与 starOrder（都是 cardId 的顺序列表，首项 = 最上面）。
import 'package:flutter/material.dart';

import '../../models/card_model.dart';
import 'card_face.dart';
import 'global_overlay.dart';

/// 控顶面板的返回值。
class StarOrderResult {
  const StarOrderResult({required this.topOrder, required this.starOrder});

  /// 牌堆顶顺序：首项在最上面（最先被摸到）。
  final List<int> topOrder;

  /// 「星」的顺序。
  final List<int> starOrder;
}

class StarOrderOverlay extends StatefulWidget {
  const StarOrderOverlay({
    super.key,
    required this.cards,
    this.topIds = const <int>[],
    this.starIds = const <int>[],
    this.topLimit,
    this.starLimit,
    this.title = '牌堆顶排序',
    this.subtitle,
    this.hint = '点击卡牌在「牌堆顶 / 星」两行之间移动；拖拽到某张牌上可插到它前面',
    this.onDone,
  });

  /// 候选牌（通常来自服务端下发的牌堆顶若干张）。
  final List<CardModel> cards;

  /// 初始已在「牌堆顶」行的牌（cardId）；为空时默认全部在牌堆顶。
  final List<int> topIds;

  /// 初始已在「星」行的牌（cardId）。
  final List<int> starIds;

  /// 牌堆顶最多可放几张（null = 不限）。
  final int? topLimit;

  /// 「星」最多可放几张（null = 不限）。
  final int? starLimit;

  final String title;
  final String? subtitle;
  final String hint;

  /// 内嵌使用时的结果回调。
  final ValueChanged<StarOrderResult>? onDone;

  /// 通过 GlobalOverlays 打开；取消返回 null。
  static Future<StarOrderResult?> open({
    required List<CardModel> cards,
    List<int> topIds = const <int>[],
    List<int> starIds = const <int>[],
    int? topLimit,
    int? starLimit,
    String title = '牌堆顶排序',
    String? subtitle,
    String hint = '点击卡牌在「牌堆顶 / 星」两行之间移动；拖拽到某张牌上可插到它前面',
    bool cancellable = true,
  }) {
    return GlobalOverlays.instance.push<StarOrderResult>(
      (BuildContext ctx) => StarOrderOverlay(
        cards: cards,
        topIds: topIds,
        starIds: starIds,
        topLimit: topLimit,
        starLimit: starLimit,
        title: title,
        subtitle: subtitle,
        hint: hint,
        onDone: (StarOrderResult r) =>
            GlobalOverlays.instance.pop<StarOrderResult>(r),
      ),
      name: 'order:star',
      barrierDismissible: cancellable,
    );
  }

  @override
  State<StarOrderOverlay> createState() => _StarOrderOverlayState();
}

class _StarOrderOverlayState extends State<StarOrderOverlay> {
  final List<int> _top = <int>[];
  final List<int> _star = <int>[];
  late final Map<int, CardModel> _byId;

  @override
  void initState() {
    super.initState();
    _byId = <int, CardModel>{for (final CardModel c in widget.cards) c.cardId: c};
    final Set<int> topSet = widget.topIds.toSet();
    final Set<int> starSet = widget.starIds.toSet();
    for (final CardModel c in widget.cards) {
      if (starSet.contains(c.cardId)) {
        _star.add(c.cardId);
      } else if (topSet.contains(c.cardId) || widget.topIds.isEmpty) {
        _top.add(c.cardId);
      } else {
        _star.add(c.cardId);
      }
    }
  }

  bool _inTop(int id) => _top.contains(id);
  bool _inStar(int id) => _star.contains(id);

  void _moveBetweenRows(int id) {
    if (_inTop(id)) {
      if (widget.starLimit != null && _star.length >= widget.starLimit!) {
        _toast('「星」最多只能放 ${widget.starLimit} 张');
        return;
      }
      setState(() {
        _top.remove(id);
        _star.add(id);
      });
    } else if (_inStar(id)) {
      if (widget.topLimit != null && _top.length >= widget.topLimit!) {
        _toast('「牌堆顶」最多只能放 ${widget.topLimit} 张');
        return;
      }
      setState(() {
        _star.remove(id);
        _top.add(id);
      });
    }
  }

  /// 把 [id] 放到 [rowTop] 这一行的 [beforeId] 之前（beforeId == null 表示追加到末尾）。
  void _dropInto(int id, {required bool rowTop, int? beforeId}) {
    if (!_byId.containsKey(id)) return;
    if (beforeId == id) return;
    final List<int> from = _inTop(id) ? _top : _star;
    final List<int> to = rowTop ? _top : _star;
    final bool crossRow = from != to;
    if (crossRow) {
      if (rowTop && widget.topLimit != null && _top.length >= widget.topLimit!) {
        _toast('「牌堆顶」最多只能放 ${widget.topLimit} 张');
        return;
      }
      if (!rowTop && widget.starLimit != null && _star.length >= widget.starLimit!) {
        _toast('「星」最多只能放 ${widget.starLimit} 张');
        return;
      }
    }
    setState(() {
      from.remove(id);
      final int at = beforeId == null ? to.length : to.indexOf(beforeId);
      to.insert(at < 0 ? to.length : at, id);
    });
  }

  void _toast(String msg) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 1)),
    );
  }

  void _confirm() {
    final StarOrderResult result = StarOrderResult(
      topOrder: List<int>.unmodifiable(_top),
      starOrder: List<int>.unmodifiable(_star),
    );
    final ValueChanged<StarOrderResult>? cb = widget.onDone;
    if (cb != null) {
      cb(result);
      return;
    }
    GlobalOverlays.instance.pop<StarOrderResult>(result);
  }

  @override
  Widget build(BuildContext context) {
    return OverlayShell(
      title: widget.title,
      subtitle: widget.subtitle ??
          '牌堆顶 ${_top.length} 张 · 星 ${_star.length} 张',
      width: kOverlayMaxWidth,
      height: kOverlayMaxHeight,
      actions: <Widget>[
        OverlayButton(
          label: '取消',
          width: 88,
          onTap: () => GlobalOverlays.instance.pop<StarOrderResult>(null),
        ),
        OverlayButton(
          label: '确定',
          width: 116,
          primary: true,
          onTap: _confirm,
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(child: _buildRow(rowTop: true)),
          const SizedBox(height: 8),
          Container(height: 1, color: kOverlayGoldDim),
          const SizedBox(height: 8),
          Expanded(child: _buildRow(rowTop: false)),
          const SizedBox(height: 6),
          // 底部实时操作提示（固定高度，不参与测量）
          SizedBox(
            height: 22,
            child: Text(
              widget.hint,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: kOverlayMuted, fontSize: 11.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow({required bool rowTop}) {
    final List<int> ids = rowTop ? _top : _star;
    final String label = rowTop ? '牌堆顶（越靠左越先摸到）' : '星（暂存在武将牌上）';
    final int? limit = rowTop ? widget.topLimit : widget.starLimit;
    return DragTarget<int>(
      onWillAcceptWithDetails: (DragTargetDetails<int> d) => _byId.containsKey(d.data),
      onAcceptWithDetails: (DragTargetDetails<int> d) =>
          _dropInto(d.data, rowTop: rowTop),
      builder: (BuildContext context, List<int?> candidate, List<dynamic> rejected) {
        final bool hot = candidate.isNotEmpty;
        return Container(
          decoration: BoxDecoration(
            color: hot ? const Color(0x331E170E) : const Color(0x6614100A),
            border: Border.all(
              color: hot ? kOverlayGold : kOverlayGoldDim,
              width: 1.1,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SizedBox(
                height: 22,
                child: Padding(
                  padding: const EdgeInsets.only(left: 10, right: 10),
                  child: Row(
                    children: <Widget>[
                      Text(
                        label,
                        style: const TextStyle(
                          color: kOverlayGold,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        limit == null ? '${ids.length} 张' : '${ids.length}/$limit 张',
                        style: const TextStyle(color: kOverlayMuted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ids.isEmpty
                    ? const Center(
                        child: Text(
                          '（这一行还没有牌，点击或拖拽加入）',
                          style: TextStyle(color: Color(0x88B9A57A), fontSize: 11.5),
                        ),
                      )
                    : SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.only(left: 8, right: 8, bottom: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: <Widget>[
                            for (int i = 0; i < ids.length; i++)
                              _buildCardTile(ids[i], rowTop: rowTop, pos: i + 1),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCardTile(int id, {required bool rowTop, required int pos}) {
    final CardModel? card = _byId[id];
    if (card == null) return const SizedBox.shrink();
    const double cw = 76;
    final Widget face = Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CardFace(
          typeKey: card.typeKey,
          name: card.name,
          suitSymbol: card.suitSymbol,
          points: card.points,
          isRed: card.isRed,
          index: card.index,
          showIndex: false,
          width: cw,
          asTransformed: card.asTransformed.isEmpty ? null : card.asTransformed,
        ),
        SizedBox(
          height: 14,
          child: Text(
            '$pos',
            style: const TextStyle(
              color: kOverlayGold,
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: DragTarget<int>(
        onWillAcceptWithDetails: (DragTargetDetails<int> d) =>
            d.data != id && _byId.containsKey(d.data),
        onAcceptWithDetails: (DragTargetDetails<int> d) =>
            _dropInto(d.data, rowTop: rowTop, beforeId: id),
        builder: (BuildContext context, List<int?> candidate, List<dynamic> rejected) {
          final bool hot = candidate.isNotEmpty;
          return Draggable<int>(
            data: id,
            feedback: Material(
              color: Colors.transparent,
              child: SizedBox(
                width: cw,
                height: CardFace.heightFor(cw),
                child: Opacity(opacity: 0.9, child: face),
              ),
            ),
            childWhenDragging: Opacity(opacity: 0.3, child: face),
            child: GestureDetector(
              key: ValueKey<String>('star-order-${rowTop ? 'top' : 'star'}-$id'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _moveBetweenRows(id),
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: hot ? kOverlayGold : const Color(0x00000000),
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: face,
              ),
            ),
          );
        },
      ),
    );
  }
}
