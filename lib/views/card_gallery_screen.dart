import 'package:flutter/material.dart';

import '../models/card_catalog.dart';
import 'components/card_face.dart';

/// 牌库 / 牌面自检页面
///
/// 逐张渲染 [CardCatalog] 里的每一张牌，并在每张牌下方标注它的 `typeKey`。
/// 用途：
/// 1. 玩家可以一眼看出「哪几张牌的牌面不对」，并直接把 typeKey 告诉我；
/// 2. 平时也可以当「牌库图鉴」浏览全部 30 张基础牌的官方牌面与说明。
class CardGalleryScreen extends StatelessWidget {
  const CardGalleryScreen({super.key, this.startIndex = 0});

  /// 从第二个锚点进入时可直接跳到指定牌（0-based）
  final int startIndex;

  static Future<void> show(BuildContext context, {int startIndex = 0}) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CardGalleryScreen(startIndex: startIndex),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entries = CardCatalog.allEntries;
    return Scaffold(
      backgroundColor: const Color(0xFF1B1510),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2A1F16),
        foregroundColor: const Color(0xFFFFE0B2),
        title: const Text('牌库 · 牌面自检'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text('${entries.length} 张',
                  style: const TextStyle(
                      fontSize: 12, color: Color(0x99FFE0B2))),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
            color: const Color(0x1AFFC107),
            child: const Text(
              '每张牌下方的青绿色小字是它对应的素材键（typeKey）。'
              '如果某张牌显示的不是官方牌面（例如只显示浅色兜底卡），'
              '把它的 typeKey 发给我即可精确定位。',
              style: TextStyle(fontSize: 12, color: Color(0xCCFFE0B2), height: 1.5),
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 168,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: 0.56,
              ),
              itemCount: entries.length,
              itemBuilder: (context, i) {
                final e = entries[i];
                final info = e.value;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: CardFace(
                            typeKey: e.key,
                            name: info.name,
                            index: i + 1,
                            isRed: false,
                            suitSymbol: '',
                            points: '',
                            width: 120,
                            showCorner: false,
                            showIndex: false,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(info.name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFFFE0B2))),
                    Text(
                      e.key,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 10, color: Color(0xFF80CBC4)),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
