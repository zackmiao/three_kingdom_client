import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/models/card_model.dart';
import 'package:three_kingdom_client/models/pindian_data.dart';
import 'package:three_kingdom_client/views/components/four_suit_discard_overlay.dart';
import 'package:three_kingdom_client/views/components/pindian_overlay.dart';

/// 【拼点展台】与【窥机 · 必须选满 4 张不同花色】的回归：
/// 1) `parsePindianReveal` 覆盖义争/谣诼、除害（含装备修正）、推弑、筹伐四种服务端播报格式；
/// 2) `PindianOverlay`：选牌 → 亮我方牌 + 对方牌背等待 → 揭牌 → 盖章（赢 / 没赢）→ 弃牌区收起；
/// 3) `FourSuitDiscardOverlay(requireExactFour: true)`：0 张不可确定，必须 4 张不同花色。
void main() {
  group('parsePindianReveal', () {
    test('义争 / 谣诼格式：全角括号 + 牌标签 + 点数', () {
      final PindianReveal? r = parsePindianReveal(
          '⚔【义争】张三（杀【黑桃7】，点数 7）与 李四（闪【红桃J】，点数 11）拼点。');
      expect(r, isNotNull);
      expect(r!.skill, '义争');
      expect(r.left.name, '张三');
      expect(r.left.card.name, '杀');
      expect(r.left.card.suitSymbol, '♠');
      expect(r.left.card.pointText, '7');
      expect(r.left.points, 7);
      expect(r.right.name, '李四');
      expect(r.right.card.name, '闪');
      expect(r.right.card.suitSymbol, '♥');
      expect(r.right.card.pointText, 'J');
      expect(r.right.points, 11);
      expect(r.winner, 1);
      expect(r.rightWin, isTrue);
      expect(r.leftWin, isFalse);

      // 谣诼同构。
      final PindianReveal? yao =
          parsePindianReveal('⚔【谣诼】张三（杀【黑桃K】，点数 13）与 李四（闪【红桃2】，点数 2）拼点。');
      expect(yao, isNotNull);
      expect(yao!.skill, '谣诼');
      expect(yao.leftWin, isTrue);
      expect(yao.winner, -1);
    });

    test('除害格式：`点数:N+装备修正=M` 生效点数与装备修正', () {
      final PindianReveal? r = parsePindianReveal(
          '【拼点结算】张三 青釭剑【黑桃6】(点数:6+装备修正=8) VS 李四 闪【红桃J】(点数:11)');
      expect(r, isNotNull);
      expect(r!.skill, '除害');
      expect(r.left.card.name, '青釭剑');
      expect(r.left.points, 8);
      expect(r.left.bonus, 2);
      expect(r.right.points, 11);
      expect(r.right.bonus, 0);
      expect(r.winner, 1);

      // 装备修正后反超：生效总点数 9 > 8。
      final PindianReveal? r2 = parsePindianReveal(
          '【拼点结算】张三 杀【黑桃7】(点数:7+装备修正=9) VS 李四 闪【红桃8】(点数:8)');
      expect(r2!.left.points, 9);
      expect(r2.winner, -1);
    });

    test('推弑 / 筹伐格式：`(点数 N)` 无冒号', () {
      final PindianReveal? tui = parsePindianReveal(
          '【推弑·拼点】张三 杀【黑桃9】(点数 9) VS 李四 闪【红桃J】(点数 11)');
      expect(tui, isNotNull);
      expect(tui!.skill, '推弑');
      expect(tui.left.points, 9);
      expect(tui.right.points, 11);
      expect(tui.winner, 1);

      final PindianReveal? chou = parsePindianReveal(
          '【筹伐·拼点】张三 杀【黑桃Q】(点数 12) VS 李四 闪【红桃3】(点数 3)');
      expect(chou, isNotNull);
      expect(chou!.skill, '筹伐');
      expect(chou.left.points, 12);
      expect(chou.winner, -1);
    });

    test('平局双方均没赢；非拼点日志返回 null', () {
      final PindianReveal? tie =
          parsePindianReveal('⚔【义争】张三（杀【黑桃7】，点数 7）与 李四（闪【红桃7】，点数 7）拼点。');
      expect(tie, isNotNull);
      expect(tie!.winner, 0);
      expect(tie.leftWin, isFalse);
      expect(tie.rightWin, isFalse);
      expect(parsePindianReveal('★ 谋诸葛亮 发动【看破】。'), isNull);
      expect(parsePindianReveal(''), isNull);
    });

    test('选牌询问取技能名 / 规则提示 / 牌标签解析', () {
      expect(pindianSkillOf('【义争】请选择一张手牌拼点|CAND|12~杀【黑桃7】'), '义争');
      expect(pindianSkillOf('【除害拼点】请选择一张手牌参与拼点（不选则直接跳过）:'), '除害');
      expect(pindianSkillOf('【拼点】张三 对你发起拼点，请选择一张手牌:'), '拼点');
      expect(pindianRuleOf('义争'), contains('摸牌'));
      expect(pindianRuleOf('谣诼'), contains('弃置 2 张'));
      expect(pindianRuleOf('除害'), contains('除害'));
      expect(pindianRuleOf('推弑'), contains('决斗'));
      expect(pindianRuleOf('筹伐'), contains('展示'));

      final PindianCardData c = PindianCardData.parse('闪【红桃J】');
      expect(c.name, '闪');
      expect(c.suitSymbol, '♥');
      expect(c.pointText, 'J');
      expect(c.points, 11);
      expect(c.isRed, isTrue);
    });
  });

  testWidgets('PindianOverlay：底部真实手牌区点选 → 展台【确定】 → 等待对手 → 揭牌 → 赢/没赢盖章 → 弃牌区收起',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    PindianStage.instance.endRound();

    CardModel? picked;
    int confirms = 0;
    int cancels = 0;
    final CardModel sha = CardModel(
        index: 0, typeKey: 'SHA', suitKey: 'SPADE', points: '7', cardId: 11, name: '杀');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PindianOverlay(
            title: '义争',
            rule: pindianRuleOf('义争'),
            prompt: '【义争】请选择一张手牌拼点|CAND|11~杀【黑桃7】,12~闪【红桃J】',
            myName: '张三',
            onConfirm: () {
              confirms++;
              picked = PindianStage.instance.picked;
              if (picked != null) PindianStage.instance.markSubmitted();
            },
            onCancel: () => cancels++,
          ),
        ),
      ),
    );
    await tester.pump();

    // 出牌等待阶段：标题、规则、操作按钮；**展台内绝不内嵌自己手牌**。
    expect(find.text('义争'), findsOneWidget);
    expect(find.textContaining('摸牌阶段'), findsOneWidget);
    expect(find.text('确定'), findsOneWidget);
    expect(find.text('取消'), findsOneWidget);
    expect(find.textContaining('请在下方手牌区点选一张牌'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('pindian-hand-11')), findsNothing);
    expect(find.text('请选择拼点牌'), findsOneWidget);

    // 未选牌时点【确定】不生效。
    await tester.tap(find.text('确定'));
    await tester.pump();
    expect(confirms, 0);

    // 底部真实手牌区选中一张牌（高亮上浮）→ 展台我方牌槽亮出该牌，【确定】可点。
    PindianStage.instance.setPicked(sha);
    await tester.pump();
    expect(find.text('请选择拼点牌'), findsNothing);

    // 点【确定】回包 → 进入等待对手（我方亮牌、对方牌背）。
    await tester.tap(find.text('确定'));
    await tester.pump();
    expect(confirms, 1);
    expect(picked, isNotNull);
    expect(picked!.cardId, 11);
    expect(find.text('等待对方出牌…'), findsOneWidget);
    expect(find.text('确定'), findsNothing);

    // 揭牌广播 → 双方真实牌面 + 550ms 后盖章（右方 11 > 左方 7：左「没赢」、右「赢」）。
    final PindianReveal r =
        parsePindianReveal('⚔【义争】张三（杀【黑桃7】，点数 7）与 李四（闪【红桃J】，点数 11）拼点。')!;
    PindianStage.instance.applyReveal(r);
    await tester.pump();
    expect(find.text('赢'), findsNothing);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('赢'), findsOneWidget);
    expect(find.text('没赢'), findsOneWidget);

    // 再停留 1.2 秒进入收起（弃牌区），随后平滑收起。
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.text('弃牌区'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    expect(cancels, 0);
    PindianStage.instance.endRound();
  });

  testWidgets('PindianOverlay：取消按钮触发 onCancel（放弃拼点）', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    PindianStage.instance.endRound();

    int cancels = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PindianOverlay(
            title: '除害',
            rule: pindianRuleOf('除害'),
            prompt: '【除害拼点】请选择一张手牌参与拼点（不选则直接跳过）:',
            onConfirm: () {},
            onCancel: () => cancels++,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('取消'));
    await tester.pump();
    expect(cancels, 1);
  });

  testWidgets('FourSuitDiscardOverlay：requireExactFour 必须选满 4 张不同花色才可确定', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    FourSuitResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FourSuitDiscardOverlay(
            title: '窥机',
            rule: '弃你和他共 4 张不同花色的手牌',
            requireExactFour: true,
            rows: const <FourSuitRow>[
              FourSuitRow(playerId: 'p1', name: '张三', hero: '张三', cards: <FourSuitCard>[
                FourSuitCard(cardId: 'a1', name: '杀', suit: 'SPADE', point: '1'),
                FourSuitCard(cardId: 'a2', name: '闪', suit: 'HEART', point: '2'),
              ]),
              FourSuitRow(playerId: 'me', name: '李四', hero: '李四', cards: <FourSuitCard>[
                FourSuitCard(cardId: 'b1', name: '桃', suit: 'CLUB', point: '3'),
                FourSuitCard(cardId: 'b2', name: '酒', suit: 'DIAMOND', point: '4'),
              ]),
            ],
            onConfirm: (FourSuitResult r) => result = r,
            onCancel: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    // 0 张：严格模式下【确定】置灰不可用（与魄袭的 0 张放弃不同）。
    expect(find.text('窥机'), findsOneWidget);
    await tester.tap(find.text('确定'));
    await tester.pump();
    expect(result, isNull);

    // 只选 2 张也不能确定。
    await tester.tap(find.byKey(const ValueKey<String>('four-suit-card-0-a1')));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.byKey(const ValueKey<String>('four-suit-card-0-a2')));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.text('确定'));
    await tester.pump();
    expect(result, isNull);

    // 凑齐 4 张且花色各不相同（♠♥♣♦）→ 确定可点并回传。
    await tester.tap(find.byKey(const ValueKey<String>('four-suit-card-1-b1')));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.byKey(const ValueKey<String>('four-suit-card-1-b2')));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.text('确定'));
    await tester.pump();
    expect(result, isNotNull);
    expect(result!.cardIds, <String>['a1', 'a2', 'b1', 'b2']);
    expect(result!.payload, 'FOURSUIT:p1:a1,p1:a2,me:b1,me:b2');
  });

  test('parseFourSuitPayload：可选 `EXACT` 位与标题含「窥机」都标记 exact', () {
    const String rows = 'p1~张三~张三~a1,杀,SHA,SPADE,1|me~李四~李四~b1,闪,SHAN,HEART,2';
    final FourSuitPayload? plain = parseFourSuitPayload('魄袭|提示|规则|$rows');
    expect(plain, isNotNull);
    expect(plain!.exact, isFalse);

    final FourSuitPayload? exactFlag = parseFourSuitPayload('任意技能|提示|规则|$rows|EXACT');
    expect(exactFlag, isNotNull);
    expect(exactFlag!.exact, isTrue);

    final FourSuitPayload? kuiJi = parseFourSuitPayload('窥机|提示|规则|$rows');
    expect(kuiJi, isNotNull);
    expect(kuiJi!.exact, isTrue);
  });
}
