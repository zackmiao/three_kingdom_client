// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:flutter/material.dart';
import 'card_face.dart';

/// 一张正在结算展示的牌
class PlayedCard {
  final String name;
  final String? typeKey;
  final String sourceName;
  final List<String> targetNames;
  final String? points;
  final String? suit;

  /// 牌面下半部分的半透明黑底白字水印（例如「某某 火攻展示」）
  final String? watermark;

  /// 技能转化牌的「转换后牌名」（殺/雷殺/火殺/閃/桃/酒）：
  /// 非空时在牌面正中央叠加横向古风铭牌，底部仍保留「武圣 · 某某」出处小字。
  final String? convertedName;

  /// 进入中央结算区的时间：主视图据此在 3000ms 后自动淡出移除（含响应牌）
  final DateTime createdAt;

  PlayedCard({
    required this.name,
    this.typeKey,
    required this.sourceName,
    this.targetNames = const [],
    this.points,
    this.suit,
    this.watermark,
    this.convertedName,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
}

/// 中央结算区：横向排开的牌流（可同时展示多张，如【杀】与响应的【闪】），
/// 牌下方压印「来源 对 目标」水印。
///
/// 所有牌（含响应牌）统一标准牌面尺寸；超出上限时最早的一张向左平滑淡出。
class CenterStageView extends StatefulWidget {
  final List<PlayedCard> cards;

  const CenterStageView({super.key, required this.cards});

  // 中央结算台牌面：由 128×180 下调 ~12.5% 到 112×156.8（仍严格 5:7），
  // 让结算台与上方对手将面之间留出更舒展的呼吸感。
  static const double cardW = 112;
  static const double cardH = 112 * 7 / 5;

  @override
  State<CenterStageView> createState() => _CenterStageViewState();
}

class _CenterStageViewState extends State<CenterStageView> {
  /// 正在向左淡出的旧牌（从 cards 里被挤出去的那些）
  final List<PlayedCard> _leaving = <PlayedCard>[];
  List<PlayedCard> _prev = const <PlayedCard>[];

  @override
  void initState() {
    super.initState();
    _prev = List<PlayedCard>.of(widget.cards);
  }

  @override
  void didUpdateWidget(covariant CenterStageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final current = widget.cards;
    if (current.length < _prev.length) {
      final removed = _prev
          .where((c) => !current.any((x) => identical(x, c)))
          .toList(growable: false);
      if (removed.isNotEmpty) {
        final gone = removed.first;
        _leaving.add(gone);
        Future.delayed(const Duration(milliseconds: 280), () {
          if (mounted) setState(() => _leaving.remove(gone));
        });
      }
    }
    _prev = List<PlayedCard>.of(current);
  }

  @override
  Widget build(BuildContext context) {
    final cards = widget.cards;
    if (cards.isEmpty && _leaving.isEmpty) {
      return SizedBox(
        width: 230,
        height: 150,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 150,
              height: 150,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [Color(0x33FFB300), Colors.transparent]),
              ),
            ),
            const Text('三 国 杀',
                style: TextStyle(
                    color: Color(0x33FFE0B2),
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 7)),
          ],
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // 最早的一张：向左平移并淡出
        for (final gone in _leaving)
          _LeavingCard(key: ObjectKey(gone), card: gone),
        for (int i = 0; i < cards.length; i++)
          Padding(
            padding: EdgeInsets.only(left: (i == 0 && _leaving.isEmpty) ? 0 : 14),
            child: _CardWithWatermark(card: cards[i], index: i),
          ),
      ],
    );
  }
}

/// 被挤出去的旧牌：向左滑出 + 渐隐，动画结束后由父级移除。
class _LeavingCard extends StatelessWidget {
  final PlayedCard card;

  const _LeavingCard({super.key, required this.card});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeInCubic,
      builder: (context, t, child) => Transform.translate(
        offset: Offset(-70 * t, 0),
        child: Opacity(opacity: (1 - t).clamp(0.0, 1.0), child: child),
      ),
      child: Padding(
        padding: const EdgeInsets.only(right: 14),
        child: _CardWithWatermark(card: card, index: 0, animateIn: false),
      ),
    );
  }
}

class _CardWithWatermark extends StatelessWidget {
  final PlayedCard card;
  final int index;

  /// false 时跳过入场缩放（用于已在淡出的旧牌，避免二次动画叠加）
  final bool animateIn;

  const _CardWithWatermark({required this.card, required this.index, this.animateIn = true});

  @override
  Widget build(BuildContext context) {
    final isRed = card.suit == 'HEART' || card.suit == 'DIAMOND';

    if (!animateIn) {
      return _content(context, isRed);
    }

    return TweenAnimationBuilder<double>(
      key: ValueKey('${card.name}-${card.sourceName}-$index'),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Transform.scale(
        scale: 0.6 + 0.4 * t,
        child: Opacity(opacity: t.clamp(0.0, 1.0), child: child),
      ),
      child: _content(context, isRed),
    );
  }

  /// 牌面 + 出处水印（入场动画与淡出动画共用）
  Widget _content(BuildContext context, bool isRed) {
    return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 使用官方牌面（带水印时牌面下半部分叠半透明黑底白字说明）
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              boxShadow: const [
                BoxShadow(color: Color(0xAA000000), blurRadius: 18, offset: Offset(0, 6)),
                BoxShadow(color: Color(0x33FFC107), blurRadius: 26, spreadRadius: 1),
              ],
            ),
            child: Stack(
              children: [
                CardFace(
                  typeKey: card.typeKey ?? '',
                  name: card.name,
                  suitSymbol: isRed ? '♥' : '♠',
                  points: card.points ?? '',
                  isRed: isRed,
                  index: 0,
                  width: CenterStageView.cardW,
                  height: CenterStageView.cardH,
                  showIndex: false,
                  showCorner: card.points != null,
                ),
                if (card.watermark != null && card.watermark!.isNotEmpty)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: CenterStageView.cardH * 0.42,
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: const BoxDecoration(
                        color: Color(0xA6000000),
                        borderRadius: BorderRadius.only(
                          bottomLeft: Radius.circular(8),
                          bottomRight: Radius.circular(8),
                        ),
                      ),
                      child: Text(
                        card.watermark!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.25,
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.6,
                          shadows: [
                            Shadow(color: Colors.black, blurRadius: 6, offset: Offset(0, 1)),
                          ],
                        ),
                      ),
                    ),
                  ),
                // 转化铭牌：原牌牌面正中央叠加横向古风铭牌
                // （殺 / 雷殺 / 火殺 / 閃 / 桃 / 酒），底部出处小字保持不变
                if (card.convertedName != null && card.convertedName!.isNotEmpty)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    bottom: 0,
                    child: IgnorePointer(
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            // 与【武圣】同款：淡黄羊皮纸底 + 暗金细边 + 深棕黑立体字
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xF7FBF3DC), Color(0xF7EEDDB6), Color(0xF7E2CE9C)],
                            ),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFF8D6E2F), width: 1.6),
                          ),
                          child: Text(
                            card.convertedName!,
                            style: const TextStyle(
                              fontSize: 34,
                              height: 1.0,
                              color: Color(0xFF3E2A16),
                              fontWeight: FontWeight.w900,
                              letterSpacing: 4,
                              shadows: [
                                Shadow(
                                    color: Color(0x66FFF6DD),
                                    blurRadius: 3,
                                    offset: Offset(0, 1)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // 水印：来源 对 目标
          Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.68),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0x88FFC107), width: 1),
            ),
            child: Text(
              card.targetNames.isEmpty
                  ? card.sourceName
                  : '${card.sourceName} 对 ${card.targetNames.join("、")}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 11, color: Color(0xFFFFE082), fontWeight: FontWeight.bold),
            ),
          ),
        ],
    );
  }
}
