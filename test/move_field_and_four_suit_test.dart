import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/views/components/four_suit_discard_overlay.dart';
import 'package:three_kingdom_client/views/components/move_field_card_overlay.dart';

/// 【移动场上牌】与【双人看手牌 · 选 4 张不同花色弃牌】两个通用原语的回归：
/// 1) `[[MOVEFIELD:...]]` / `[[FOURSUIT:...]]` 负载解析（7 槽归一、花色符号、点数）；
/// 2) MoveFieldCardOverlay：选牌 → 落位到另一行对应空槽 → 确定回传 `MOVE_CARD:...`；
/// 3) FourSuitDiscardOverlay：选满 4 张不同花色才可确定、同花色替换、0 张可放弃。
void main() {
  group('parseMoveFieldPayload', () {
    test('双行 7 槽归一 + 牌面字段解析', () {
      final MoveFieldPayload? p = parseMoveFieldPayload(
          '让节|拖动一张牌到另一名角色的对应空槽位|'
          'p1~骆统~骆统~WEAPON,7,青龙偃月刀,WEAPON,SPADE,5;'
          'DEFENSIVE_HORSE,12,的卢,DEFENSIVE_HORSE,CLUB,5;'
          'JUDGE1,33,乐不思蜀,LE_BU_SI_SHU,HEART,1|'
          'p2~神陆逊~神陆逊~');
      expect(p, isNotNull);
      expect(p!.title, '让节');
      expect(p.hint, '拖动一张牌到另一名角色的对应空槽位');
      expect(p.rows.length, 2);
      expect(p.rows[0].playerId, 'p1');
      expect(p.rows[0].displayHero, '骆统');
      expect(p.rows[0].slots.length, moveFieldZoneOrder.length);
      expect(p.rows[0].slots[0].name, '青龙偃月刀');
      expect(p.rows[0].slots[0].suitSymbol, '♠');
      expect(p.rows[0].slots[0].isRed, isFalse);
      expect(p.rows[0].slots[3].name, '的卢');
      expect(p.rows[0].slots[3].suitSymbol, '♣');
      // 第 4 个延时锦囊槽落在 JUDGE1，点数 1 显示为 A。
      expect(p.rows[0].slots[4].name, '乐不思蜀');
      expect(p.rows[0].slots[4].zone, 'JUDGE1');
      expect(p.rows[0].slots[4].suitSymbol, '♥');
      expect(p.rows[0].slots[4].isRed, isTrue);
      expect(p.rows[0].slots[4].points, 'A');
      // 空槽位也归一为 7 项。
      expect(p.rows[1].slots.length, moveFieldZoneOrder.length);
      expect(p.rows[1].slots.every((MoveFieldSlot s) => !s.hasCard), isTrue);
      // 槽位中文名。
      expect(moveFieldZoneLabel('WEAPON'), '武器牌');
      expect(moveFieldZoneLabel('DEFENSIVE_HORSE'), '+1马');
      expect(moveFieldZoneLabel('JUDGE2'), '延时锦囊');
    });

    test('缺少两行 / 行内没有玩家 id 时返回 null', () {
      expect(parseMoveFieldPayload('让节|提示|p1~骆统~骆统~'), isNull);
      expect(parseMoveFieldPayload('让节|提示|p1~骆统~骆统~|~无名~'), isNull);
      expect(parseMoveFieldPayload('让节|提示|~|p2~神陆逊~神陆逊~'), isNull);
      expect(const MoveFieldResult(cardId: 'c9', fromPlayerId: 'p1', toPlayerId: 'p2', zone: 'WEAPON').payload,
          'MOVE_CARD:c9:p1:p2:WEAPON');
    });
  });

  testWidgets('MoveFieldCardOverlay：点选源码位 → 点目标空槽 → 确定回传 MOVE_CARD', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    MoveFieldResult? result;
    int cancels = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MoveFieldCardOverlay(
            title: '让节',
            rows: <MoveFieldRow>[
              MoveFieldRow(playerId: 'p1', name: '骆统', hero: '骆统', slots: const <MoveFieldSlot>[
                MoveFieldSlot(
                    zone: 'WEAPON', cardId: 'c7', name: '青龙偃月刀', typeKey: 'WEAPON', suit: 'SPADE', point: '5'),
                MoveFieldSlot(
                    zone: 'DEFENSIVE_HORSE', cardId: 'c12', name: '的卢', typeKey: 'DEFENSIVE_HORSE', suit: 'CLUB', point: '5'),
              ]),
              MoveFieldRow(playerId: 'p2', name: '神陆逊', hero: '神陆逊', slots: const <MoveFieldSlot>[]),
            ],
            onConfirm: (MoveFieldResult r) => result = r,
            onCancel: () => cancels++,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('让节'), findsOneWidget);
    // 空槽位显示中文槽位名（两行各自 7 槽）。
    expect(find.text('+1马'), findsOneWidget); // p2 的 +1 马空槽（p1 的该槽有牌）

    // 未移动前【确定】不可用：点它不会回传。
    await tester.tap(find.text('确定'));
    await tester.pump();
    expect(result, isNull);

    // 点选 p1 的 +1 马（的卢）。
    final Finder source = find.byWidgetPredicate(
        (Widget w) => w is Draggable<String> && w.data == '0:DEFENSIVE_HORSE');
    expect(source, findsOneWidget);
    await tester.tap(source);
    await tester.pump(const Duration(milliseconds: 150));

    // 点 p2 的 +1 马空槽，完成落位。
    await tester.tap(find.text('+1马'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('待移动'), findsOneWidget);

    await tester.tap(find.text('确定'));
    await tester.pump();
    expect(result, isNotNull);
    expect(result!.cardId, 'c12');
    expect(result!.fromPlayerId, 'p1');
    expect(result!.toPlayerId, 'p2');
    expect(result!.zone, 'DEFENSIVE_HORSE');
    expect(result!.payload, 'MOVE_CARD:c12:p1:p2:DEFENSIVE_HORSE');
    expect(cancels, 0);
  });

  testWidgets('MoveFieldCardOverlay：拖拽到另一行对应槽位 + 取消回调', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    MoveFieldResult? result;
    int cancels = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MoveFieldCardOverlay(
            title: '让节',
            rows: <MoveFieldRow>[
              MoveFieldRow(playerId: 'p1', name: '骆统', hero: '骆统', slots: const <MoveFieldSlot>[
                MoveFieldSlot(
                    zone: 'OFFENSIVE_HORSE', cardId: 'h1', name: '赤兔', typeKey: 'OFFENSIVE_HORSE', suit: 'HEART', point: 'K'),
              ]),
              MoveFieldRow(playerId: 'p2', name: '神陆逊', hero: '神陆逊', slots: const <MoveFieldSlot>[]),
            ],
            onConfirm: (MoveFieldResult r) => result = r,
            onCancel: () => cancels++,
          ),
        ),
      ),
    );
    await tester.pump();

    final Finder source = find.byWidgetPredicate(
        (Widget w) => w is Draggable<String> && w.data == '0:OFFENSIVE_HORSE');
    expect(source, findsOneWidget);
    // 另一行（p2）的「-1马」空槽。
    final Finder target = find.text('-1马');
    expect(target, findsOneWidget);

    final TestGesture gesture = await tester.startGesture(tester.getCenter(source));
    await tester.pump(const Duration(milliseconds: 60));
    final Offset targetCenter = tester.getCenter(target);
    await gesture.moveTo(targetCenter);
    await tester.pump(const Duration(milliseconds: 120));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 100));

    // 拖拽落位后【确定】亮起，可回传。
    await tester.tap(find.text('确定'));
    await tester.pump();
    expect(result, isNotNull);
    expect(result!.payload, 'MOVE_CARD:h1:p1:p2:OFFENSIVE_HORSE');

    // 取消按钮回调。
    result = null;
    await tester.tap(find.text('取消'));
    await tester.pump();
    expect(cancels, 1);
  });

  group('parseFourSuitPayload', () {
    test('双行明牌 + 花色/点数解析', () {
      final FourSuitPayload? p = parseFourSuitPayload(
          '魄袭|你与目标各展示全部手牌，选 4 张不同花色弃置|'
          '弃你和他共4张不同花色的手牌，按你的弃牌数执行不同效果|'
          'p1~张绣~张绣~c1,杀,SHA,SPADE,7;c2,闪,SHAN,HEART,1;c3,桃,TAO,CLUB,K|'
          'me~神甘宁~神甘宁~c9,酒,JIU,DIAMOND,9');
      expect(p, isNotNull);
      expect(p!.title, '魄袭');
      expect(p.rule, contains('4张不同花色'));
      expect(p.rows.length, 2);
      expect(p.rows[0].playerId, 'p1');
      expect(p.rows[0].displayHero, '张绣');
      expect(p.rows[0].cards.length, 3);
      expect(p.rows[0].cards[0].suitSymbol, '♠');
      expect(p.rows[0].cards[1].suitSymbol, '♥');
      expect(p.rows[0].cards[1].isRed, isTrue);
      expect(p.rows[0].cards[1].points, 'A');
      expect(p.rows[0].cards[2].suitSymbol, '♣');
      expect(p.rows[0].cards[2].points, 'K');
      expect(p.rows[1].cards.single.suitSymbol, '♦');

      // 缺少两行返回 null。
      expect(parseFourSuitPayload('魄袭|提示|规则|p1~张绣~张绣~c1,杀,SHA,SPADE,7'), isNull);
      expect(parseFourSuitPayload('魄袭|提示|规则|p1~张绣~张绣~c1|'), isNull);
    });
  });

  testWidgets('FourSuitDiscardOverlay：4 张不同花色才可确定，回传 FOURSUIT 负载', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    FourSuitResult? result;
    int cancels = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FourSuitDiscardOverlay(
            title: '魄袭',
            rule: '弃你和他共4张不同花色的手牌，按你的弃牌数执行不同效果',
            rows: const <FourSuitRow>[
              FourSuitRow(playerId: 'p1', name: '张绣', hero: '张绣', cards: <FourSuitCard>[
                FourSuitCard(cardId: 'c1', name: '杀', typeKey: 'SHA', suit: 'SPADE', point: '7'),
                FourSuitCard(cardId: 'c2', name: '闪', typeKey: 'SHAN', suit: 'HEART', point: '2'),
              ]),
              FourSuitRow(playerId: 'me', name: '神甘宁', hero: '神甘宁', cards: <FourSuitCard>[
                FourSuitCard(cardId: 'c3', name: '桃', typeKey: 'TAO', suit: 'CLUB', point: '3'),
                FourSuitCard(cardId: 'c4', name: '酒', typeKey: 'JIU', suit: 'DIAMOND', point: '9'),
                FourSuitCard(cardId: 'c5', name: '杀', typeKey: 'SHA', suit: 'SPADE', point: 'K'),
              ]),
            ],
            onConfirm: (FourSuitResult r) => result = r,
            onCancel: () => cancels++,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('魄袭'), findsOneWidget);
    expect(find.text('目标手牌'), findsOneWidget);
    expect(find.text('我的手牌'), findsOneWidget);

    // 0 张 = 放弃，【确定】可点 → 回传空 FOURSUIT:。
    await tester.tap(find.text('确定'));
    await tester.pump();
    expect(result, isNotNull);
    expect(result!.payload, 'FOURSUIT:');
    result = null;

    Future<void> pick(String key) async {
      await tester.tap(find.byKey(ValueKey<String>(key)));
      await tester.pump(const Duration(milliseconds: 80));
    }

    // 未选满 4 张时点【确定】无效果。
    await pick('four-suit-card-0-c1');
    await tester.tap(find.text('确定'));
    await tester.pump();
    expect(result, isNull);

    // 同花色（c5 也是 ♠）点击会替换已选中的 c1，而不是多占一张。
    await pick('four-suit-card-1-c5');
    // 继续选满不同花色：♥ c2、♣ c3、♦ c4。
    await pick('four-suit-card-0-c2');
    await pick('four-suit-card-1-c3');
    await pick('four-suit-card-1-c4');
    await tester.tap(find.text('确定'));
    await tester.pump();

    expect(result, isNotNull);
    expect(result!.picks.length, 4);
    expect(result!.cardIds, <String>['c5', 'c2', 'c3', 'c4']);
    expect(result!.payload, 'FOURSUIT:me:c5,p1:c2,me:c3,me:c4');

    // 取消回调。
    await tester.tap(find.text('取消'));
    await tester.pump();
    expect(cancels, 1);
  });

  testWidgets('FourSuitDiscardOverlay：选满 4 张后再点新花色给出提示且不替换', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    FourSuitResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FourSuitDiscardOverlay(
            title: '窥机',
            rows: const <FourSuitRow>[
              FourSuitRow(playerId: 'p1', name: '张三', hero: '张三', cards: <FourSuitCard>[
                FourSuitCard(cardId: 'a1', name: '杀', suit: 'SPADE', point: '1'),
                FourSuitCard(cardId: 'a2', name: '闪', suit: 'HEART', point: '2'),
                FourSuitCard(cardId: 'a3', name: '桃', suit: 'CLUB', point: '3'),
                FourSuitCard(cardId: 'a4', name: '酒', suit: 'DIAMOND', point: '4'),
              ]),
              FourSuitRow(playerId: 'me', name: '李四', hero: '李四', cards: <FourSuitCard>[
                FourSuitCard(cardId: 'b1', name: '杀', suit: '', point: '5'),
              ]),
            ],
            onConfirm: (FourSuitResult r) => result = r,
            onCancel: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    for (final String id in <String>['a1', 'a2', 'a3', 'a4']) {
      await tester.tap(find.byKey(ValueKey<String>('four-suit-card-0-$id')));
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(find.text('已选满 4 张，请先取消一张再选'), findsNothing);

    // 第 5 张花色未知（无法凑成四色）→ 给出提示「已选满」，不改变选择。
    await tester.tap(find.byKey(const ValueKey<String>('four-suit-card-1-b1')));
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('已选满 4 张，请先取消一张再选'), findsOneWidget);

    await tester.tap(find.text('确定'));
    await tester.pump();
    expect(result, isNotNull);
    expect(result!.cardIds, <String>['a1', 'a2', 'a3', 'a4']);
  });
}
