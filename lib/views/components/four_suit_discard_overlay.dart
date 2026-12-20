import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/card_label.dart';
import 'card_face.dart';
import 'global_overlay.dart';
import 'skill_stage_frame.dart';

/// 一张明牌（双方手牌都可见）。
class FourSuitCard {
  const FourSuitCard({
    required this.cardId,
    required this.name,
    this.typeKey = '',
    this.suit = '',
    this.point = '',
  });

  final String cardId;
  final String name;
  final String typeKey;

  /// 花色：`SPADE / HEART / CLUB / DIAMOND`（也接受中文花色或 ♠♥♣♦）。
  final String suit;
  final String point;

  String get suitKey => suitKeyOf(suit);
  String get suitSymbol => suitSymbolOf(suit);
  bool get isRed => isRedSuit(suit);
  String get points => pointTextOf(point);
}

/// 一方的全部手牌（`cards` 按服务端下发顺序排列）。
class FourSuitRow {
  const FourSuitRow({
    required this.playerId,
    this.name = '',
    this.hero = '',
    required this.cards,
  });

  final String playerId;
  final String name;
  final String hero;
  final List<FourSuitCard> cards;

  String get displayHero => hero.trim().isNotEmpty ? hero.trim() : (name.trim().isNotEmpty ? name.trim() : playerId);
}

/// 选中的一张牌（带所属角色 id）。
class FourSuitPick {
  const FourSuitPick({required this.ownerId, required this.card});

  final String ownerId;
  final FourSuitCard card;

  String get key => '$ownerId|${card.cardId}';
}

/// 弃牌选择结果；`payload` 即回包串 `FOURSUIT:ownerId:cardId,ownerId:cardId,...`
/// （0 张 = `FOURSUIT:`，表示放弃）。
class FourSuitResult {
  const FourSuitResult({required this.picks});

  final List<FourSuitPick> picks;

  String get payload => 'FOURSUIT:${picks.map((FourSuitPick p) => '${p.ownerId}:${p.card.cardId}').join(',')}';

  List<String> get cardIds => picks.map((FourSuitPick p) => p.card.cardId).toList(growable: false);
}

/// `[[FOURSUIT:...]]` 内层 payload 解析结果。
class FourSuitPayload {
  const FourSuitPayload({
    required this.title,
    required this.hint,
    required this.rule,
    required this.rows,
    this.exact = false,
  });

  final String title;
  final String hint;
  final String rule;
  final List<FourSuitRow> rows;

  /// 是否必须选满 4 张不同花色才能确定（true：【栗嵩·窥机】等复用；
  /// false：【神甘宁·魄袭】等允许 0~4 张随时确定）。
  final bool exact;
}

/// 解析 `[[FOURSUIT:...]]` 内层 payload（外层标记由 `_overlayMarkerOf` 剥离）：
///
/// ```
/// 魄袭|你与目标各展示全部手牌，选 4 张不同花色弃置|弃你和他共4张不同花色的手牌，按你的弃牌数执行不同效果|p1~张绣~张绣~c1,杀,SHA,SPADE,7;c2,闪,SHAN,HEART,2|me~神甘宁~神甘宁~c9,桃,TAO,HEART,3
/// ```
///
/// - 行：`玩家id~玩家名~武将名~牌;牌…`
/// - 牌：`cardId,牌名,typeKey,花色,点数`（`typeKey` 可留空，按牌名反查；点数接受 `A~K` 或 `1~13`）
/// - 第 1 行是「目标 / 对方」的明牌（显示在上方），第 2 行是「自己」的明牌（显示在下方）。
/// - 缺少两行时返回 `null`（调用方退回文字提示）。
FourSuitPayload? parseFourSuitPayload(String raw) {
  final String body = raw
      .trim()
      .replaceFirst(RegExp(r'^\[\[FOURSUIT:'), '')
      .replaceFirst(RegExp(r'\]\]$'), '');
  final List<String> parts = body.split('|');
  if (parts.length < 5) return null;
  final String title = parts[0].trim();
  final String hint = parts[1].trim();
  final String rule = parts[2].trim();
  final List<FourSuitRow> rows = <FourSuitRow>[];
  for (int i = 3; i < parts.length && rows.length < 2; i++) {
    final FourSuitRow? row = _parseFourSuitRow(parts[i]);
    if (row != null) rows.add(row);
  }
  if (rows.length < 2) return null;
  // 可选扩展位：payload 第 6 段写 `EXACT` 表示「必须选满 4 张不同花色才能确定」
  // （【栗嵩·窥机】复用）；未写时标题含「窥机」也按必须选满处理。
  final bool exactFlag =
      parts.skip(3).any((String s) => s.trim().toUpperCase() == 'EXACT');
  final String titleOut = title.isEmpty ? '弃置四色牌' : title;
  return FourSuitPayload(
    title: titleOut,
    hint: hint,
    rule: rule.isEmpty ? '弃你和他共 4 张不同花色的手牌，按你的弃牌数执行不同效果' : rule,
    rows: rows,
    exact: exactFlag || titleOut.contains('窥机'),
  );
}

FourSuitRow? _parseFourSuitRow(String token) {
  final List<String> segs = token.split('~');
  if (segs.length < 2) return null;
  final String id = segs[0].trim();
  if (id.isEmpty) return null;
  final String name = segs[1].trim();
  final String hero = segs.length > 2 ? segs[2].trim() : '';
  final String cardBlob = segs.length > 3 ? segs.sublist(3).join('~').trim() : '';
  final List<FourSuitCard> cards = <FourSuitCard>[];
  if (cardBlob.isNotEmpty) {
    for (final String rawCard in cardBlob.split(';')) {
      final FourSuitCard? card = _parseFourSuitCard(rawCard);
      if (card != null) cards.add(card);
    }
  }
  return FourSuitRow(playerId: id, name: name, hero: hero, cards: cards);
}

FourSuitCard? _parseFourSuitCard(String token) {
  final String t = token.trim();
  if (t.isEmpty) return null;
  final List<String> f = t.split(',');
  if (f.length < 2) return null;
  final String cardId = f[0].trim();
  if (cardId.isEmpty) return null;
  final String name = f[1].trim();
  final String typeKey = f.length > 2 ? f[2].trim() : '';
  final String suit = f.length > 3 ? f[3].trim() : '';
  final String point = f.length > 4 ? f[4].trim() : '';
  return FourSuitCard(cardId: cardId, name: name, typeKey: typeKey, suit: suit, point: point);
}

/// 【双人看手牌 · 选 4 张不同花色弃置】通用弹窗（供【神甘宁·魄袭】【栗嵩·窥机】等复用）。
///
/// 上行显示目标角色的全部手牌，下行显示自己的全部手牌；点击选牌亮金边。
/// 规则校验：总数为 4 且 ♠♥♣♦ 各不相同；同花色已被选中时，
/// 其余同花色牌会降亮提示，点击它则替换已选中的同花色牌。
/// 【确定】在「4 张不同花色」或「0 张（放弃）」时亮起。
class FourSuitDiscardOverlay extends StatefulWidget {
  const FourSuitDiscardOverlay({
    super.key,
    required this.title,
    required this.rows,
    this.hint = '',
    this.rule = '',
    required this.onConfirm,
    required this.onCancel,
    this.seconds,
    this.totalSeconds = 0,
    this.requireExactFour = false,
  });

  final String title;
  final List<FourSuitRow> rows;
  final String hint;
  final String rule;
  final ValueChanged<FourSuitResult> onConfirm;
  final VoidCallback onCancel;
  final ValueListenable<int>? seconds;
  final int totalSeconds;

  /// `true`：必须选满 4 张且花色各不相同【确定】才亮起（【栗嵩·窥机】复用）；
  /// `false`（默认，如【神甘宁·魄袭】）：0~4 张不同花色随时可确定。
  final bool requireExactFour;

  static const String overlayName = 'skill:四花色弃牌';

  /// 打开选牌面板；返回 `null` 表示取消（回包空串）。
  static Future<FourSuitResult?> show(
    BuildContext context, {
    required String title,
    required List<FourSuitRow> rows,
    String hint = '',
    String rule = '',
    ValueListenable<int>? seconds,
    int totalSeconds = 0,
    bool requireExactFour = false,
  }) {
    return GlobalOverlays.instance.push<FourSuitResult>(
      (_) => FourSuitDiscardOverlay(
        title: title,
        rows: rows,
        hint: hint,
        rule: rule,
        seconds: seconds,
        totalSeconds: totalSeconds,
        requireExactFour: requireExactFour,
        onConfirm: (FourSuitResult r) => GlobalOverlays.instance.pop<FourSuitResult>(r),
        onCancel: () => GlobalOverlays.instance.pop<FourSuitResult>(null),
      ),
      name: overlayName,
      scrim: true,
      barrierDismissible: false,
    );
  }

  @override
  State<FourSuitDiscardOverlay> createState() => _FourSuitDiscardOverlayState();
}

class _FourSuitDiscardOverlayState extends State<FourSuitDiscardOverlay> {
  final List<FourSuitPick> _picks = <FourSuitPick>[];
  String _tip = '';

  bool get _canConfirm {
    final bool four = _picks.length == 4 && _distinctSuits == 4;
    // 严格模式（【窥机】等）：必须选满 4 张且花色各不相同才允许确定；
    // 普通模式（【魄袭】等）：0 张（放弃）或 4 张不同花色都随时可确定。
    if (widget.requireExactFour) return four;
    return _picks.isEmpty || four;
  }

  int get _distinctSuits => _picks.map((FourSuitPick p) => p.card.suitKey).where((String s) => s.isNotEmpty).toSet().length;

  bool _isPicked(String ownerId, String cardId) =>
      _picks.any((FourSuitPick p) => p.ownerId == ownerId && p.card.cardId == cardId);

  Set<String> get _pickedSuits => _picks.map((FourSuitPick p) => p.card.suitKey).where((String s) => s.isNotEmpty).toSet();

  void _toggle(FourSuitRow row, FourSuitCard card) {
    final int existing = _picks.indexWhere((FourSuitPick p) => p.ownerId == row.playerId && p.card.cardId == card.cardId);
    if (existing >= 0) {
      setState(() {
        _picks.removeAt(existing);
        _tip = '';
      });
      return;
    }
    final String suit = card.suitKey;
    final int sameSuit = suit.isEmpty
        ? -1
        : _picks.indexWhere((FourSuitPick p) => p.card.suitKey == suit);
    if (sameSuit < 0 && _picks.length >= 4) {
      setState(() => _tip = '已选满 4 张，请先取消一张再选');
      return;
    }
    setState(() {
      if (sameSuit >= 0) _picks.removeAt(sameSuit);
      _picks.add(FourSuitPick(ownerId: row.playerId, card: card));
      _tip = '';
    });
  }

  void _confirm() {
    if (!_canConfirm) return;
    widget.onConfirm(FourSuitResult(picks: List<FourSuitPick>.unmodifiable(_picks)));
  }

  @override
  Widget build(BuildContext context) {
    return SkillStageFrame(
      title: widget.title,
      hint: _tip.isNotEmpty ? _tip : widget.hint,
      rule: widget.rule,
      seconds: widget.seconds,
      totalSeconds: widget.totalSeconds,
      confirmEnabled: _canConfirm,
      onConfirm: _confirm,
      onCancel: widget.onCancel,
      body: Column(
        children: <Widget>[
          Expanded(child: _rowView(0)),
          const SizedBox(height: 10),
          Expanded(child: _rowView(1)),
        ],
      ),
    );
  }

  Widget _rowView(int rowIdx) {
    final FourSuitRow row = widget.rows[rowIdx];
    final String roleTag = rowIdx == 0 ? '目标手牌' : '我的手牌';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          width: 30,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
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
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 2),
                child: Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: const Color(0x33D4AF37),
                        border: Border.all(color: const Color(0x66D4AF37)),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        roleTag,
                        style: const TextStyle(color: Color(0xFFE9D9B0), fontSize: 9.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${row.name.isNotEmpty ? row.name : row.playerId} · 手牌 ${row.cards.length} 张',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xFFA2947A), fontSize: 10.5),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints box) {
                    if (row.cards.isEmpty) {
                      return const Center(
                        child: Text('没有手牌', style: TextStyle(color: Color(0xFFA2947A), fontSize: 12)),
                      );
                    }
                    const double gap = 8;
                    final int n = row.cards.length;
                    double cardW = ((box.maxWidth - gap * (n - 1)) / n).clamp(48.0, 96.0).toDouble();
                    final double fitW = (box.maxHeight - 4) * 5 / 7;
                    if (fitW > 0 && fitW < cardW) cardW = fitW;
                    final double cardH = CardFace.heightFor(cardW);
                    final double contentW = n * cardW + (n - 1) * gap;
                    final Widget rowCards = Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        for (int i = 0; i < n; i++) ...<Widget>[
                          if (i > 0) const SizedBox(width: gap),
                          _cardTile(row, row.cards[i], cardW, cardH, rowIdx: rowIdx, index: i),
                        ],
                      ],
                    );
                    if (contentW <= box.maxWidth + 0.5) {
                      return Align(alignment: Alignment.centerLeft, child: rowCards);
                    }
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: box.maxHeight),
                        child: Align(alignment: Alignment.centerLeft, child: rowCards),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cardTile(FourSuitRow row, FourSuitCard card, double w, double h, {required int rowIdx, required int index}) {
    final bool picked = _isPicked(row.playerId, card.cardId);
    final bool sameSuitTaken = !picked && _pickedSuits.contains(card.suitKey) && card.suitKey.isNotEmpty;

    Widget tile = CardFace(
      typeKey: card.typeKey.trim().isNotEmpty ? card.typeKey.trim() : '',
      name: card.name,
      suitSymbol: card.suitSymbol,
      points: card.points.isEmpty ? '?' : card.points,
      isRed: card.isRed,
      index: index + 1,
      showIndex: false,
      showCorner: true,
      width: w,
      height: h,
    );
    tile = AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: picked ? const Color(0xFFFFD54F) : Colors.transparent,
          width: picked ? 2.4 : 0,
        ),
        boxShadow: picked
            ? const <BoxShadow>[
                BoxShadow(color: Color(0xAAFFC107), blurRadius: 14, spreadRadius: 1),
              ]
            : const <BoxShadow>[],
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(6), child: tile),
    );
    if (picked) {
      tile = Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          tile,
          Positioned(
            right: -4,
            top: -4,
            child: Container(
              decoration: const BoxDecoration(
                color: Color(0xFFD4AF37),
                shape: BoxShape.circle,
              ),
              padding: const EdgeInsets.all(2),
              child: const Icon(Icons.check, size: 12, color: Color(0xFF1A1206)),
            ),
          ),
        ],
      );
    }
    if (sameSuitTaken) {
      tile = Opacity(opacity: 0.45, child: tile);
    }
    return Tooltip(
      message: sameSuitTaken
          ? '该花色已选中，点击可替换'
          : (picked ? '已选中（${card.name}），再点一次取消' : '${card.name}（${card.suitSymbol}${card.points}）点击选中'),
      waitDuration: const Duration(milliseconds: 300),
      child: GestureDetector(
        key: ValueKey<String>('four-suit-card-$rowIdx-${card.cardId}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _toggle(row, card),
        child: SizedBox(width: w, height: h, child: tile),
      ),
    );
  }
}
