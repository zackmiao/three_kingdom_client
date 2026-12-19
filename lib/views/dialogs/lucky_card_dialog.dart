import 'package:flutter/material.dart';

import '../../models/card_model.dart';
import '../components/card_face.dart';
import '../components/global_overlay.dart';

/// 手气卡弹窗：开局阶段展示当前起手牌，最多可换 4 次。
///
/// 返回 "1" = 换一副新起手牌，"0" = 确定开局。
class LuckyCardDialog extends StatefulWidget {
  final int remaining;
  final List<CardModel> hand;

  const LuckyCardDialog({super.key, required this.remaining, required this.hand});

  static Future<String?> show(
    BuildContext context, {
    required int remaining,
    required List<CardModel> hand,
  }) {
    // 全局浮层（非路由 Dialog）：固定安全区尺寸，牌桌零重建
    return GlobalOverlays.instance.push<String>(
      (_) => LuckyCardDialog(remaining: remaining, hand: hand),
      barrierDismissible: false,
      name: 'lucky',
    );
  }

  @override
  State<LuckyCardDialog> createState() => _LuckyCardDialogState();
}

class _LuckyCardDialogState extends State<LuckyCardDialog> {
  @override
  Widget build(BuildContext context) {
    return OverlayShell(
      title: '手气卡',
      subtitle: '剩余 ${widget.remaining} 次换牌机会 · 当前起手牌 ${widget.hand.length} 张',
      width: 760,
      height: 480,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('不满意可以换一副新的起手牌，换牌会把这手牌全部洗回牌堆。',
              style: TextStyle(color: kOverlayMuted, fontSize: 12)),
          const SizedBox(height: 14),
          // 单一滚动区（横向）
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final c in widget.hand)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: CardFace(
                        typeKey: c.typeKey,
                        name: c.name,
                        suitSymbol: c.suitSymbol,
                        points: c.points,
                        isRed: c.isRed,
                        index: c.index,
                        showIndex: false,
                        width: 104,
                        height: 148,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      actions: <Widget>[
        OverlayButton(
          label: widget.remaining > 0 ? '换一副起手牌' : '已用完',
          width: 190,
          onTap: widget.remaining > 0
              ? () => GlobalOverlays.instance.pop<String>('1')
              : null,
        ),
        OverlayButton(
          label: '就用这手牌，开始对局',
          width: 210,
          primary: true,
          onTap: () => GlobalOverlays.instance.pop<String>('0'),
        ),
      ],
    );
  }
}
