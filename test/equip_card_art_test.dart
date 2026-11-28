import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/views/components/card_face.dart';

/// 装备牌的牌面素材是否真的能被渲染出来：
/// 逐张渲染 CardFace，检查内部 Image 的 asset 名与资源是否可加载，
/// 确保 10 张装备牌都走官方牌面素材，不会退回手绘牌面（errorBuilder）。
void main() {
  const keys = <String, String>{
    'ZHU_GE_LIAN_NU': '诸葛连弩',
    'ZHANG_BA_SHE_MAO': '丈八蛇矛',
    'QING_GANG_JIAN': '青釭剑',
    'GUAN_SHI_FU': '贯石斧',
    'BA_GUA_ZHEN': '八卦阵',
    'REN_WANG_DUN': '仁王盾',
    'BAI_YIN_SHI_ZI': '白银狮子',
    'TENG_JIA': '藤甲',
    'DEFENSIVE_HORSE': '+1马',
    'OFFENSIVE_HORSE': '-1马',
  };

  testWidgets('10 张装备牌都使用官方牌面素材', (tester) async {
    for (final entry in keys.entries) {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: CardFace(
              typeKey: entry.key,
              name: entry.value,
              suitSymbol: '♠',
              points: '5',
              isRed: false,
              index: 0,
              width: 130,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final images = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(images.length, 1, reason: '${entry.value} 应该有且只有一张牌面插画');
      final provider = images.first.image as AssetImage;
      expect(provider.assetName, 'assets/cards/${entry.key}.png',
          reason: '${entry.value} 的素材名不对');

      final data = await rootBundle.load(provider.assetName);
      expect(data.lengthInBytes, greaterThan(20000),
          reason: '${entry.value} 的素材加载失败或过小');
    }
  });
}
