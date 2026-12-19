import 'package:flutter/material.dart';
import '../../models/card_model.dart';
import '../components/card_face.dart';
import '../components/global_overlay.dart';

class PinDianDialog {
  static void show(
    BuildContext context,
    String prompt,
    List<CardModel> handCards,
    Function(int selectedIndex) onSelected,
  ) {
    // 全局浮层（非路由 Dialog）
    GlobalOverlays.instance.push<void>(
      (ctx) {
        return OverlayShell(
          title: '拼点',
          subtitle: '请挑选一张手牌参与拼点（点数大者胜）',
          width: 860,
          height: 340,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (prompt.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(prompt,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: kOverlayGold,
                          fontSize: 13,
                          fontWeight: FontWeight.bold)),
                ),
              Expanded(
                child: Scrollbar(
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: handCards.map((card) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              onTap: () {
                                GlobalOverlays.instance.pop<void>();
                                onSelected(card.index);
                              },
                              child: CardFace(
                                typeKey: card.typeKey,
                                name: card.name,
                                suitSymbol: card.suitSymbol,
                                points: card.points,
                                isRed: card.isRed,
                                index: card.index,
                                showIndex: false,
                                width: 114,
                                height: 160,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
      barrierDismissible: false,
      name: 'pindian',
    );
  }
}
