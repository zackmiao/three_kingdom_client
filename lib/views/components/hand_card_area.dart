import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../models/card_model.dart';
import 'card_face.dart';

/// 手牌横条（扇形自适应版）：
///
/// * 每张牌固定 130×182（5:7 标准扑克比例），任何状态（可打出 / 置暗 /
///   酒伤害+1 / 两仪 / 潜龙 / 视为X）都用**同一外框**，绝不因角标而缩放；
/// * 角标一律用最外层 Stack 的 Positioned 悬浮叠加，不参与内部排版；
/// * ≤6 张时以 10px 舒适间距居中展示；>6 张时自动算负边距重叠，整体不超出可用宽度；
/// * 悬停或选中的牌放大 1.1 倍、上浮 22px，并在绘制顺序上置顶（不会被右侧邻牌压住）。
class HandCardArea extends StatefulWidget {
  final List<CardModel> handCards;
  final Set<int> selectedIndices;
  final int maxHandCards;
  final bool enabled;
  final Function(CardModel card) onCardTap;
  final Function(Offset globalPosition, CardModel card)? onCardDragging;
  final VoidCallback? onCardDragEnd;

  /// 按住卡牌开始拖拽（Draggable 真正起拖时触发）：用于画目标指示线。
  final ValueChanged<CardModel>? onCardDragStart;

  /// 返回 false 的牌会被置暗（当前询问下不能用来响应的牌）。
  final bool Function(CardModel card)? isPlayable;

  /// 身上有【酒】加成时，手牌里的【杀】右上角标注「伤害+1」
  final bool shaBonus;

  /// 多选场景（弃牌阶段等）：按住并横向滑动时，滑过的手牌会被加入选择。
  /// 参数是该牌的 `CardModel.index`。
  final ValueChanged<int>? onSlideSelect;

  /// 技能转化时（如武圣）被选中手牌中央的铭牌文案（「殺 / 雷殺 / 火殺」）。
  final String? conversionLabel;

  /// 唯一可声明牌型（模式二）：不给中央面板，改为在每张可转化手牌下半部分
  /// 贴一枚横向铭牌（如红底「閃」），引导玩家直接点牌。
  final String? conversionBadge;

  /// 被动转化铭牌（如谋黄忠【烈弓①】无武器时的「殺」）：
  /// 命中的手牌卡面中央常驻淡黄色古风长条，与技能转化铭牌同款材质。
  final String? passiveConversionLabel;

  /// 被动转化铭牌的底部出处小字（如「烈弓 · 谋黄忠」）。
  final String? passiveConversionSource;

  /// 判断某张手牌是否被被动转化（返回 false 的牌不贴铭牌）。
  final bool Function(CardModel card)? passiveConversionTest;

  /// 带「不限手牌上限」角标的牌（cardId 集合，如傅佥【破降】摸到的 3 张）：
  /// 卡面右下角贴一枚小巧的专属角标，回合结束时由上层清空集合自动消失。
  final Set<int>? limitFreeCardIds;

  /// 上面那枚角标的文字（如「破降」）。
  final String? limitFreeLabel;

  /// 「星」扩展栏里的牌（谋诸葛亮【观星】/【看破】）：除交互与普通手牌完全一致外，
  /// 右上角贴一枚醒目的「星」字金底铭牌，一眼区分。
  final bool starBadge;

  /// 手动理牌（横向拖拽换位）回传的新顺序：cardId 列表，左→右。
  /// 为空表示不支持理牌；弃牌阶段（onSlideSelect 非空）时横向拖动仍归「滑动多选」。
  final ValueChanged<List<int>>? onReorderCards;

  /// 空列表时的占位文案（搜索/分类过滤后无匹配可用“没有符合条件的手牌”）。
  final String emptyText;

  const HandCardArea({
    super.key,
    required this.handCards,
    required this.selectedIndices,
    required this.onCardTap,
    this.maxHandCards = 0,
    this.enabled = true,
    this.onCardDragging,
    this.onCardDragEnd,
    this.onCardDragStart,
    this.isPlayable,
    this.shaBonus = false,
    this.onSlideSelect,
    this.conversionLabel,
    this.conversionBadge,
    this.passiveConversionLabel,
    this.passiveConversionSource,
    this.limitFreeCardIds,
    this.limitFreeLabel,
    this.starBadge = false,
    this.passiveConversionTest,
    this.onReorderCards,
    this.emptyText = '手牌区空空如也',
  });

  /// 单张手牌标准外框（全项目共用，禁止在特殊状态分支里改尺寸）
  static const double cardW = CardFace.handW;
  static const double cardH = CardFace.handH;

  /// 少牌时的舒适间距
  static const double comfortGap = 10;

  /// 最多这么多张以内保持舒适间距，超过则自动重叠
  static const int comfortLimit = 6;

  /// 悬停/选中时的放大倍数与上浮距离
  static const double hoverScale = 1.08;
  static const double hoverRise = 20;

  /// 排序换位（按类型/按点数、摸牌补位）时的滑行动画时长与曲线。
  static const Duration motionDuration = Duration(milliseconds: 260);
  static const Curve motionCurve = Curves.easeOutCubic;

  /// 理牌拖拽时邻牌让位的动画时长。
  static const Duration reorderShiftDuration = Duration(milliseconds: 160);

  /// 横向拖拽理牌时被拖动牌卡的放大倍数。
  static const double reorderDragScale = 1.06;

  @override
  State<HandCardArea> createState() => _HandCardAreaState();
}

class _HandCardAreaState extends State<HandCardArea> {
  /// 当前悬停手牌的 `card.index`（按牌而不是按槽位记录，换位后不会错位）。
  int? _hoveredKey;

  /// ===== 手动理牌（横向拖拽换位）=====
  /// 正在拖拽的牌（cardId）；为空表示未在理牌。
  int? _dragCardId;

  /// 拖拽过程中的预览顺序（cardId 列表，左→右）；松手提交给父级后由父级顺序接管。
  List<int>? _orderIds;

  /// 拖拽累计横向位移（相对起始槽位）。
  double _dragDx = 0;

  /// 拖拽起始槽位的 left（相对 Stack 左缘）。
  double _dragStartSlotLeft = 0;

  /// 最近一次布局几何：首槽 left / 槽距 / 手牌数。
  double _geomOriginLeft = 0;
  double _geomStep = 0;

  bool get _canReorder =>
      widget.onReorderCards != null &&
      widget.onSlideSelect == null &&
      widget.handCards.length > 1;

  /// 按本地预览顺序映射出显示用的手牌列表（父级未给新顺序前保持稳定）。
  List<CardModel> _ordered(List<CardModel> cards) {
    final ids = _orderIds;
    if (ids == null) return cards;
    final byId = <int, CardModel>{for (final c in cards) c.cardId: c};
    final out = <CardModel>[];
    for (final id in ids) {
      final c = byId.remove(id);
      if (c != null) out.add(c);
    }
    out.addAll(cards.where((c) => byId.containsKey(c.cardId)));
    return out;
  }

  @override
  void didUpdateWidget(covariant HandCardArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_dragCardId != null) return;
    final ids = _orderIds;
    if (ids == null) return;
    final now = widget.handCards.map((c) => c.cardId).toList();
    var same = now.length == ids.length;
    for (var i = 0; same && i < now.length; i++) {
      if (now[i] != ids[i]) same = false;
    }
    // 父级/服务端已给出与预览一致的新顺序 → 交还父级；否则（摸牌、出牌、自动排序）
    // 也以新的父级顺序为准，避免预览顺序覆盖服务端结算结果。
    _orderIds = null;
  }

  void _startReorder(CardModel card, double slotLeft) {
    final cards = _ordered(widget.handCards);
    setState(() {
      _orderIds = cards.map((c) => c.cardId).toList();
      _dragCardId = card.cardId;
      _dragDx = 0;
      _dragStartSlotLeft = slotLeft;
      _hoveredKey = null;
    });
  }

  void _updateReorder(DragUpdateDetails d) {
    if (_dragCardId == null) return;
    setState(() {
      _dragDx += d.delta.dx;
      final n = _orderIds?.length ?? 0;
      if (n <= 1 || _geomStep <= 0) return;
      final draggedLeft = _dragStartSlotLeft + _dragDx;
      final target =
          ((draggedLeft - _geomOriginLeft) / _geomStep).round().clamp(0, n - 1);
      final cur = _orderIds!.indexOf(_dragCardId!);
      if (cur < 0 || cur == target) return;
      // 越过相邻手牌中心线 → 立即换到新槽位，其余手牌平滑让位
      final id = _orderIds!.removeAt(cur);
      _orderIds!.insert(target.clamp(0, _orderIds!.length), id);
    });
  }

  void _endReorder() {
    if (_dragCardId == null) return;
    final ids = _orderIds == null ? null : List<int>.from(_orderIds!);
    setState(() {
      _dragCardId = null;
      _dragDx = 0;
    });
    if (ids != null) widget.onReorderCards?.call(ids);
  }

  void _cancelReorder() {
    if (_dragCardId == null) return;
    setState(() {
      _dragCardId = null;
      _orderIds = null;
      _dragDx = 0;
    });
  }

  bool _isSha(CardModel c) =>
      c.typeKey == 'SHA' ||
      c.typeKey == 'FIRE_SHA' ||
      c.typeKey == 'THUNDER_SHA';

  /// 该手牌是否带「不限手牌上限」角标（如傅佥【破降】摸到的 3 张），返回徽标文字。
  String? _limitFreeLabelOf(CardModel card) {
    final Set<int>? ids = widget.limitFreeCardIds;
    final String? label = widget.limitFreeLabel;
    if (ids == null || label == null || label.isEmpty) return null;
    return ids.contains(card.cardId) ? label : null;
  }

  /// 卡牌本体 + 所有悬浮角标（外框尺寸恒定，角标不参与排版）
  Widget _cardView(CardModel card, bool isSelected, bool playable, double unit) {
    final bool showShaBonus = widget.shaBonus && _isSha(card);

    Widget face = CardFace(
      typeKey: card.typeKey,
      name: card.name,
      suitSymbol: card.suitSymbol,
      points: card.points,
      isRed: card.isRed,
      index: card.index,
      selected: isSelected,
      width: HandCardArea.cardW,
      height: HandCardArea.cardH,
      copied: card.copied,
      treatAsPointTwo: card.treatAsPointTwo,
      asTransformed:
          (card.asTransformed == 'NONE' || card.asTransformed.isEmpty)
              ? null
              : card.asTransformed,
    );

    if (!playable) {
      // 不可用/不可选的牌：保留牌面可读性，只做「去色 + 轻微压暗」，
      // 不再使用 0.34 的高透明度（用户反馈「暗着的牌太透明了」）。
      face = Opacity(
        opacity: 0.86,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix(<double>[
            0.42, 0.42, 0.42, 0, 0, //
            0.42, 0.42, 0.42, 0, 0, //
            0.42, 0.42, 0.42, 0, 0, //
            0, 0, 0, 1, 0, //
          ]),
          child: face,
        ),
      );
    }

    final String? limitFreeLabel = _limitFreeLabelOf(card);
    final badges = <Widget>[
      // 手牌特殊标识（【观星】的「星」、【破降】的不限手牌上限等）：
      // 统一收口到同一个 Positioned 锚点（左上角 3,3）+ 同一个徽章组件，
      // 保证不同技能的特殊手牌标识位置与视觉完全一致。
      if (widget.starBadge || limitFreeLabel != null)
        Positioned(
          left: 3,
          top: 3,
          child: IgnorePointer(
            child: _HandCornerBadge(
              text: widget.starBadge ? '星' : limitFreeLabel!,
              unit: unit,
            ),
          ),
        ),
      // 酒：伤害+1（右上角悬浮，不挤占牌名与插画）
      if (showShaBonus)
        Positioned(
          top: 4,
          right: 4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFF7043), Color(0xFFD84315)],
              ),
              borderRadius: BorderRadius.circular(5),
              boxShadow: const [
                BoxShadow(color: Color(0x996B4A00), blurRadius: 8),
              ],
            ),
            child: Text('伤害+1',
                style: TextStyle(
                    fontSize: 9.5 * unit,
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.4)),
          ),
        ),
      // 两仪牌 / 潜龙牌（左侧中部悬浮，避开右上角与底部效果条）
      if (card.liangYi)
        Positioned(
          left: 4,
          bottom: 40,
          child: _SpecialTag(
            text: '两仪×2',
            unit: unit,
            colors: const [Color(0xFFFFD54F), Color(0xFFB8860B)],
          ),
        ),
      if (card.qianLongLevel > 0)
        Positioned(
          left: 4,
          bottom: card.liangYi ? 62 : 40,
          child: _SpecialTag(
            text: '潜龙+${card.qianLongLevel}',
            unit: unit,
            colors: const [Color(0xFFBA68C8), Color(0xFF6A1B9A)],
          ),
        ),
      // 【司马师·景略】「死士」牌：牌面左下角暗紫徽章（使用无效，弃置 / 回合结束会被司马师收走）
      if (card.deadSoldier)
        Positioned(
          left: 4,
          bottom: 18,
          child: _SpecialTag(
            text: '死士',
            unit: unit,
            colors: const [Color(0xFF8E24AA), Color(0xFF4A148C)],
          ),
        ),
      // 被动转化铭牌（烈弓①）：命中的手牌常驻中央「殺」长条，不依赖选中状态
      if (widget.passiveConversionLabel != null &&
          (widget.passiveConversionTest?.call(card) ?? false))
        Positioned.fill(
          child: IgnorePointer(
            child: Center(
              child: _ConversionNamePlate(
                text: widget.passiveConversionLabel!,
                caption: widget.passiveConversionSource,
                unit: unit,
              ),
            ),
          ),
        ),
      // 「不限手牌上限」专属角标（傅佥【破降】摸到的 3 张）：已与「星」收口到
      // 同一个左上角锚点 + `_HandCornerBadge` 渲染（见 badges 开头），此处不再单独绘制。
      // 技能转化铭牌：贴在选中手牌卡面正中央（阶段二收起中央选项后的唯一指示）
      if (isSelected && widget.conversionLabel != null)
        Positioned.fill(
          child: IgnorePointer(
            child: Center(
              child: _ConversionNamePlate(
                text: widget.conversionLabel!,
                unit: unit,
              ),
            ),
          ),
        ),
      // 模式二（唯一可声明牌型）：所有可转化的手牌下半部分贴横向铭牌，
      // 玩家一眼看出「这张牌会被当成什么」，无需中央面板。
      if (!isSelected && playable && widget.conversionBadge != null)
        Positioned(
          left: 10,
          right: 10,
          bottom: 12,
          child: IgnorePointer(
            child: _ConversionBottomBadge(
              text: widget.conversionBadge!,
              unit: unit,
            ),
          ),
        ),
    ];

    return SizedBox(
      width: HandCardArea.cardW,
      height: HandCardArea.cardH,
      child: Stack(
        clipBehavior: Clip.none,
        children: [face, ...badges],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.handCards.isEmpty) {
      return Center(
        child: Text(widget.emptyText,
            style: const TextStyle(color: Colors.white24, fontSize: 12)),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final cards = _ordered(widget.handCards);
        final int n = cards.length;
        const double unit = HandCardArea.cardW / CardFace.handW; // = 1
        final double avail = (constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : MediaQuery.of(context).size.width) -
            12;
        final double needed =
            n * HandCardArea.cardW + (n - 1) * HandCardArea.comfortGap;

        final bool overlap =
            n > HandCardArea.comfortLimit || needed > avail;
        final double step = n <= 1
            ? HandCardArea.cardW
            : overlap
                ? ((avail - HandCardArea.cardW) / (n - 1))
                    .clamp(26.0, HandCardArea.cardW + HandCardArea.comfortGap)
                : HandCardArea.cardW + HandCardArea.comfortGap;

        final double totalW =
            (n - 1) * step + HandCardArea.cardW + HandCardArea.hoverRise;
        final bool scrollable = step <= 27 && totalW > avail;
        final double contentW = math.max(totalW, avail);
        final double originLeft = (contentW - totalW) / 2;
        _geomOriginLeft = originLeft;
        _geomStep = step;

        final bool dragging = _dragCardId != null;
        final bool canReorder = _canReorder;

        int? hoveredIdx;
        if (!dragging && _hoveredKey != null) {
          for (var i = 0; i < n; i++) {
            if (cards[i].index == _hoveredKey) {
              hoveredIdx = i;
              break;
            }
          }
        }

        bool raisedAt(int i) =>
            !dragging &&
            (i == hoveredIdx ||
                widget.selectedIndices.contains(cards[i].index));

        // 悬停/选中的牌最后绘制 → 始终压在其他牌之上；拖拽中的牌永远最顶。
        final List<int> order = List<int>.generate(n, (i) => i);
        order.sort((a, b) {
          final int da = cards[a].cardId == _dragCardId ? 1 : 0;
          final int db = cards[b].cardId == _dragCardId ? 1 : 0;
          if (da != db) return da.compareTo(db);
          final bool ra = raisedAt(a);
          final bool rb = raisedAt(b);
          if (ra == rb) return a.compareTo(b);
          return ra ? 1 : -1;
        });

        // 悬停时左右相邻手牌微微向两侧推开（Push-away 避让）。
        const double pushAway = 6;

        const double stackH =
            HandCardArea.cardH + HandCardArea.hoverRise + 8;

        Widget stack = SizedBox(
          width: contentW,
          height: stackH,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (final i in order)
                AnimatedPositioned(
                  // 唯一稳定 Key：按 cardId 定位（同名同花色牌各有独立 cardId），
                  // 排序/摸牌/出牌时由 Flutter 复用同一 Element，才能平滑滑到新槽位。
                  key: ValueKey<int>(cards[i].cardId),
                  duration: _dragCardId == cards[i].cardId
                      ? Duration.zero
                      : (dragging
                          ? HandCardArea.reorderShiftDuration
                          : HandCardArea.motionDuration),
                  curve: dragging ? Curves.easeOut : HandCardArea.motionCurve,
                  left: _dragCardId == cards[i].cardId
                      ? _dragStartSlotLeft + _dragDx
                      : originLeft +
                          i * step +
                          (hoveredIdx == null || i == hoveredIdx
                              ? 0
                              : (i < hoveredIdx ? -pushAway : pushAway)),
                  bottom: 0,
                  child: _FanCard(
                    hovered: i == hoveredIdx,
                    dragging: _dragCardId == cards[i].cardId,
                    selected: widget.selectedIndices.contains(cards[i].index),
                    onHover: (v) {
                      if (v) {
                        if (_hoveredKey != cards[i].index) {
                          setState(() => _hoveredKey = cards[i].index);
                        }
                      } else if (_hoveredKey == cards[i].index) {
                        setState(() => _hoveredKey = null);
                      }
                    },
                    child: Listener(
                      onPointerMove: (event) {
                        if (widget.onCardDragging != null) {
                          widget.onCardDragging!(event.position, cards[i]);
                        }
                      },
                      child: Draggable<CardModel>(
                        // 只响应纵向拖拽（向上拖出牌桌 = 原有出牌/指人）；
                        // 横向拖拽交给内层 GestureDetector 做理牌换位。
                        affinity: Axis.vertical,
                        data: cards[i],
                        onDragStarted: () => widget.onCardDragStart?.call(cards[i]),
                        feedback: Material(
                          color: Colors.transparent,
                          child: Opacity(
                            opacity: 0.9,
                            child: _cardView(cards[i], true, true, unit),
                          ),
                        ),
                        childWhenDragging: Opacity(
                          opacity: 0.3,
                          child: _cardView(
                            cards[i],
                            false,
                            widget.isPlayable == null ||
                                widget.isPlayable!(cards[i]),
                            unit,
                          ),
                        ),
                        onDragEnd: (_) => widget.onCardDragEnd?.call(),
                        child: GestureDetector(
                          onTap: () => widget.onCardTap(cards[i]),
                          onHorizontalDragStart: canReorder
                              ? (_) => _startReorder(
                                  cards[i], originLeft + i * step)
                              : null,
                          onHorizontalDragUpdate:
                              canReorder ? _updateReorder : null,
                          onHorizontalDragEnd:
                              canReorder ? (_) => _endReorder() : null,
                          onHorizontalDragCancel:
                              canReorder ? _cancelReorder : null,
                          child: _cardView(
                            cards[i],
                            widget.selectedIndices.contains(cards[i].index),
                            widget.isPlayable == null ||
                                widget.isPlayable!(cards[i]),
                            unit,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );

        if (scrollable) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: _withSlideSelect(stack, cards, step, totalW, avail),
          );
        }
        return Center(child: _withSlideSelect(stack, cards, step, totalW, avail));
      },
    );
  }

  /// 给手牌区套上「按住滑动多选」：横向拖过哪张牌，就把哪张牌加入选择。
  Widget _withSlideSelect(
    Widget child,
    List<CardModel> cards,
    double step,
    double totalW,
    double avail,
  ) {
    if (widget.onSlideSelect == null) return child;

    void slideAt(Offset localPosition) {
      if (cards.isEmpty) return;
      final double left = (math.max(totalW, avail) - totalW) / 2;
      final double dx = localPosition.dx - left;
      int i = step <= 0 ? 0 : (dx / step).floor();
      if (i < 0) i = 0;
      if (i > cards.length - 1) i = cards.length - 1;
      widget.onSlideSelect!(cards[i].index);
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (d) => slideAt(d.localPosition),
      onPanUpdate: (d) => slideAt(d.localPosition),
      child: child,
    );
  }
}

/// 单张手牌的悬停/选中动效：
/// * 悬停：100ms 内上浮 20px + 放大 1.08 倍；
/// * 选中：沿 Curves.easeOutBack 弹性上浮并亮起金色描边，取消选中干脆回落。
class _FanCard extends StatelessWidget {
  final Widget child;
  final bool hovered;
  final bool selected;

  /// 正在横向拖拽理牌：微微放大到 1.06（并已由父级排到最顶层）。
  final bool dragging;
  final ValueChanged<bool> onHover;

  const _FanCard({
    required this.child,
    required this.hovered,
    required this.selected,
    this.dragging = false,
    required this.onHover,
  });

  @override
  Widget build(BuildContext context) {
    final bool raised = !dragging && (hovered || selected);
    // 选中比悬停再高一点，金色描边在弹性上浮过程中一起亮起。
    final double rise = selected
        ? HandCardArea.hoverRise + 8
        : (hovered && !dragging ? HandCardArea.hoverRise : 0);
    final Duration motion = dragging
        ? const Duration(milliseconds: 100)
        : (selected
            ? const Duration(milliseconds: 180)
            : Duration(milliseconds: hovered ? 100 : 150));
    final Curve curve = selected ? Curves.easeOutBack : Curves.easeOut;
    final double targetScale = dragging
        ? HandCardArea.reorderDragScale
        : (raised ? HandCardArea.hoverScale : 1.0);
    return MouseRegion(
      onEnter: (_) => onHover(true),
      onExit: (_) => onHover(false),
      child: AnimatedSlide(
        offset: Offset(0, -rise / HandCardArea.cardH),
        duration: motion,
        curve: curve,
        child: AnimatedScale(
          scale: targetScale,
          alignment: Alignment.bottomCenter,
          duration: motion,
          curve: curve,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: selected
                    ? const Color(0xFFFFD54F)
                    : Colors.transparent,
                width: 2,
              ),
              boxShadow: selected
                  ? const [
                      BoxShadow(
                        color: Color(0x99FFC107),
                        blurRadius: 16,
                        spreadRadius: 1,
                      ),
                    ]
                  : const [],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// 两仪 / 潜龙 等状态角标（金/紫渐变，白字加粗 + 光晕）
/// 技能转化铭牌：横向古风牌名（殺 / 雷殺 / 火殺），贴在选中的手牌卡面中央。
class _ConversionNamePlate extends StatelessWidget {
  final String text;

  /// 铭牌下方的出处小字（如「烈弓 · 谋黄忠」），无则为空。
  final String? caption;
  final double unit;

  const _ConversionNamePlate({required this.text, required this.unit, this.caption});

  @override
  Widget build(BuildContext context) {
    final plate = Container(
      padding: EdgeInsets.symmetric(horizontal: 10 * unit, vertical: 3 * unit),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xF2FBEFD0), Color(0xF2D9BE86)],
        ),
        borderRadius: BorderRadius.circular(4 * unit),
        border: Border.all(color: const Color(0xFFFFC107), width: 1.6),
        boxShadow: const [
          BoxShadow(color: Color(0xAAFFC107), blurRadius: 12, spreadRadius: 1),
          BoxShadow(color: Color(0x88000000), blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 21 * unit,
          fontWeight: FontWeight.w900,
          letterSpacing: 2,
          height: 1.0,
          color: const Color(0xFF5A1114),
          shadows: const [Shadow(color: Colors.white70, blurRadius: 6)],
        ),
      ),
    );
    if (caption == null || caption!.isEmpty) return plate;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        plate,
        SizedBox(height: 2 * unit),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 5 * unit, vertical: 1 * unit),
          decoration: BoxDecoration(
            color: const Color(0xCC3A2A14),
            borderRadius: BorderRadius.circular(2 * unit),
          ),
          child: Text(
            caption!,
            maxLines: 1,
            overflow: TextOverflow.clip,
            style: TextStyle(
              fontSize: 8 * unit,
              height: 1.0,
              letterSpacing: 0.6,
              fontWeight: FontWeight.w700,
              color: const Color(0xFFF3E3B8),
            ),
          ),
        ),
      ],
    );
  }
}

/// 模式二（唯一可声明牌型）手牌下半部分的横向铭牌：
/// 淡黄羊皮纸底 + 暗金细边 + 深棕立体字（与中央结算台的转化铭牌同一材质）。
class _ConversionBottomBadge extends StatelessWidget {
  final String text;
  final double unit;

  const _ConversionBottomBadge({required this.text, required this.unit});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8 * unit, vertical: 2.5 * unit),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xF7FBF3DC), Color(0xF7EEDDB6), Color(0xF7E2CE9C)],
        ),
        borderRadius: BorderRadius.circular(3 * unit),
        border: Border.all(color: const Color(0xFF8D6E2F), width: 1.2),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: TextStyle(
          fontSize: 15 * unit,
          fontWeight: FontWeight.w900,
          letterSpacing: 1,
          height: 1.0,
          color: const Color(0xFF3E2A16),
          shadows: const [Shadow(color: Color(0x66FFF6DD), blurRadius: 2)],
        ),
      ),
    );
  }
}

/// 手牌左上角的技能专属徽章（【观星】的「星」、【破降】的不限手牌上限…）。
///
/// 全项目统一：**所有技能特殊手牌标识**都走这一个组件、这一个锚点（左上角 3,3），
/// 新增技能标识请直接复用，不要再自写 Positioned + Container。
class _HandCornerBadge extends StatelessWidget {
  final String text;
  final double unit;

  const _HandCornerBadge({required this.text, required this.unit});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 4 * unit, vertical: 1 * unit),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFE082), Color(0xFFC08A00)],
        ),
        borderRadius: BorderRadius.circular(3 * unit),
        border: Border.all(color: const Color(0xFFFFF3C4), width: 1),
        boxShadow: const [
          BoxShadow(color: Color(0x99FFC107), blurRadius: 6),
        ],
      ),
      child: Text(
        text,
        style: TextStyle(
          color: const Color(0xFF4A3200),
          fontSize: 10 * unit,
          fontWeight: FontWeight.w900,
          height: 1.05,
        ),
      ),
    );
  }
}

class _SpecialTag extends StatelessWidget {
  final String text;
  final double unit;
  final List<Color> colors;

  const _SpecialTag({
    required this.text,
    required this.unit,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 5 * unit, vertical: 2 * unit),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors),
        borderRadius: BorderRadius.circular(5 * unit),
        boxShadow: [
          BoxShadow(color: colors.last.withValues(alpha: 0.85), blurRadius: 9),
        ],
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9 * unit,
          color: Colors.white,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}
