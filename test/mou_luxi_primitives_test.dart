import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:three_kingdom_client/models/card_model.dart';
import 'package:three_kingdom_client/views/components/card_name_declare_overlay.dart';
import 'package:three_kingdom_client/views/components/star_order_overlay.dart';

/// 【牌名声明多选面板】与【双行控顶拖拽面板】两个全局原语的行为回归。
///
/// 这两个原语供【看破】/【观星】等技能复用，这里直接验证：
/// - 牌名可重复点击叠加 ×N、达到额度后不再增加、lockedNames 锁死、确定回传列表；
/// - 控顶面板点击可换行、确定回传 topOrder / starOrder。

CardModel _card(int id, String typeKey, String suitKey, String points) {
  return CardModel(
    index: id,
    typeKey: typeKey,
    suitKey: suitKey,
    points: points,
    cardId: id,
    name: typeKey,
  );
}

void main() {
  testWidgets('牌名声明：重复点击叠 ×N，额度用尽后不再增加，锁定牌名不可点', (WidgetTester tester) async {
    List<String>? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CardNameDeclareOverlay(
            limit: 3,
            lockedNames: const <String>{'JIU'},
            initialNames: const <String>['SHA'],
            onDone: (List<String> picked) => result = picked,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 初始已选 1 个
    expect(find.textContaining('已选 1'), findsOneWidget);

    // 同名牌名重复点击 → 叠加次数
    await tester.tap(find.text('杀'));
    await tester.pump();
    expect(find.textContaining('已选 2'), findsOneWidget);

    // 锁定的【酒】点了没反应（无 onTap，故允许未命中）
    await tester.tap(find.text('酒'), warnIfMissed: false);
    await tester.pump();
    expect(find.textContaining('已选 2'), findsOneWidget);

    // 加【闪】凑到 3（达到额度）
    await tester.tap(find.text('闪'));
    await tester.pump();
    expect(find.textContaining('已选 3'), findsOneWidget);

    // 额度用尽后继续点【桃】不再增加
    await tester.tap(find.text('桃'));
    await tester.pump();
    expect(find.textContaining('已选 3'), findsOneWidget);

    // 确定 → 回传展开后的 typeKey 列表（SHA 出现两次）
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(result, isNotNull);
    expect(result!.where((String k) => k == 'SHA').length, 2);
    expect(result!.contains('SHAN'), isTrue);
    expect(result!.contains('JIU'), isFalse);
  });

  testWidgets('牌名声明：所有【杀】合并为统一牌名（不再出现火杀 / 雷杀细分选项）', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CardNameDeclareOverlay(
            limit: 4,
            allowedNames: const <String>{
              'SHA', 'FIRE_SHA', 'THUNDER_SHA', 'SHAN', 'TAO', 'JIU',
              'WU_ZHONG_SHENG_YOU',
            },
            // 上轮记录的是「火杀」→ 归一后「杀」这一牌名整体锁死
            lockedNames: const <String>{'FIRE_SHA'},
            onDone: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('火杀'), findsNothing);
    expect(find.text('雷杀'), findsNothing);
    expect(find.text('杀'), findsOneWidget);

    // 杀 已被锁定（服务端上轮记录的是火杀，同样按杀归一，不可再选）
    await tester.tap(find.text('杀'), warnIfMissed: false);
    await tester.pump();
    expect(find.textContaining('已选 0'), findsOneWidget);

    // 闪 仍可选
    await tester.tap(find.text('闪'));
    await tester.pump();
    expect(find.textContaining('已选 1'), findsOneWidget);
  });

  testWidgets('牌名声明：火杀 / 雷杀 的 ALLOW 等价于允许声明「杀」', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CardNameDeclareOverlay(
            limit: 2,
            allowedNames: const <String>{'FIRE_SHA', 'THUNDER_SHA', 'SHAN'},
            onDone: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('杀'), findsOneWidget);
    await tester.tap(find.text('杀'));
    await tester.pump();
    expect(find.textContaining('已选 1'), findsOneWidget);
  });

  testWidgets('牌名声明：左键 +1 / 右键 -1，衍生牌【奇正相生】不进牌池', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CardNameDeclareOverlay(
            limit: 3,
            extraNames: const <String>['QI_ZHENG_XIANG_SHENG'],
            onDone: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 衍生锦囊【奇正相生】不进牌池
    expect(find.text('奇正相生'), findsNothing);

    // 左键 +1 两次 → 已选 2
    await tester.tap(find.text('杀'));
    await tester.pump();
    await tester.tap(find.text('杀'));
    await tester.pump();
    expect(find.textContaining('已选 2'), findsOneWidget);
    expect(find.text('×2'), findsOneWidget);

    // 右键 -1 → 已选 1，角标回到 ×1
    await tester.tap(find.text('杀'), buttons: kSecondaryButton);
    await tester.pump();
    expect(find.textContaining('已选 1'), findsOneWidget);
    expect(find.text('×1'), findsOneWidget);

    // 右键再减到 0 后不会变负
    await tester.tap(find.text('杀'), buttons: kSecondaryButton);
    await tester.pump();
    await tester.tap(find.text('杀'), buttons: kSecondaryButton);
    await tester.pump();
    expect(find.textContaining('已选 0'), findsOneWidget);
  });

  testWidgets('控顶面板：点击在两行之间移动，确定回传 topOrder / starOrder', (WidgetTester tester) async {
    final List<CardModel> cards = <CardModel>[
      _card(1, 'SHA', 'SPADE', 'A'),
      _card(2, 'SHAN', 'HEART', '2'),
      _card(3, 'TAO', 'CLUB', '3'),
    ];
    StarOrderResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StarOrderOverlay(
            cards: cards,
            topIds: const <int>[1, 2, 3],
            onDone: (StarOrderResult r) => result = r,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 默认全部在牌堆顶
    expect(find.textContaining('牌堆顶 3 张'), findsOneWidget);

    // 点第一张（SHA，id=1）→ 移到「星」
    await tester.tap(find.byKey(const ValueKey<String>('star-order-top-1')));
    await tester.pump();
    expect(find.textContaining('牌堆顶 2 张'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('star-order-star-1')), findsOneWidget);

    // 确定回传
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(result, isNotNull);
    expect(result!.starOrder.contains(1), isTrue);
    expect(result!.topOrder.contains(1), isFalse);
    expect(result!.topOrder.length + result!.starOrder.length, 3);
  });
}
