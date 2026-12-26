import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/models/card_model.dart';
import 'package:three_kingdom_client/models/hero_model.dart';
import 'package:three_kingdom_client/views/components/card_face.dart';

void main() {
  test('HeroModel 解析 HPTEXT 与 SHIELD 可选元数据', () {
    final hero = HeroModel.parse(
        '神甘宁#神#6#标准#奇袭:PASSIVE:描述~奋威:PASSIVE:描述#HPTEXT:？/？#SHIELD:0');
    expect(hero, isNotNull);
    expect(hero!.hp, 6);
    expect(hero.hpDisplay, '？/？');
    expect(hero.hasSpecialHp, isTrue);
    expect(hero.initialShield, 0);

    final shieldHero = HeroModel.parse(
        '谋曹仁#魏#4#谋攻篇-能包#据守:PASSIVE:描述#HPTEXT:？/？#SHIELD:1');
    expect(shieldHero!.initialShield, 1);
    expect(shieldHero.hpDisplay, '？/？');

    final plain = HeroModel.parse('谋张飞#蜀#4#谋攻篇-能包#咆哮:PASSIVE:描述');
    expect(plain!.hpDisplay, '4');
    expect(plain.hasSpecialHp, isFalse);
    expect(plain.initialShield, 0);
  });

  test('HeroModel 技能描述含 ~ 时不会被误拆成伪技能', () {
    final hero = HeroModel.parse(
        '谋曹操#魏#4#谋攻篇#奸雄:ACTIVE:获得造成伤害的牌，摸0~2张牌；然后你可以移除【治世】标记~护驾:TRIGGER:主公技，其他魏势力角色可代打【闪】');
    expect(hero, isNotNull);
    expect(hero!.skills.length, 2);
    expect(hero.skills[0].name, '奸雄');
    expect(hero.skills[0].type, 'ACTIVE');
    expect(hero.skills[0].desc, '获得造成伤害的牌，摸0~2张牌；然后你可以移除【治世】标记');
    expect(hero.skills[1].name, '护驾');
    expect(hero.skills[1].desc, '主公技，其他魏势力角色可代打【闪】');
  });

  test('CardModel 解析 copied 与 treatAsPointTwo 尾段', () {
    final card = CardModel.parse('3#SHA#SPADE#2#42#杀#NONE#0#0#0#1#1')!;
    expect(card.copied, isTrue);
    expect(card.treatAsPointTwo, isTrue);
    expect(card.index, 3);
    expect(card.points, '2');

    final oldToken = CardModel.parse('4#SHA#SPADE#3#43#杀#NONE#0#0#0')!;
    expect(oldToken.copied, isFalse);
    expect(oldToken.treatAsPointTwo, isFalse);
  });

  testWidgets('复制牌与视为2牌面渲染', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Center(
          child: CardFace(
            typeKey: 'SHA',
            name: '杀',
            suitSymbol: '♠',
            points: '2',
            isRed: false,
            index: 0,
            copied: true,
            treatAsPointTwo: true,
          ),
        ),
      ),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('复制'), findsOneWidget);
    // 视为 2：左上角点数改由虚线画笔绘制，不再直接渲染点数 Text。
    expect(find.text('2'), findsNothing);
    expect(
      find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter.runtimeType.toString().contains('DashedTwo')),
      findsOneWidget,
    );

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Center(
          child: CardFace(
            typeKey: 'SHA',
            name: '杀',
            suitSymbol: '♠',
            points: '2',
            isRed: false,
            index: 0,
          ),
        ),
      ),
    ));
    await tester.pump();
    expect(find.text('复制'), findsNothing);
    expect(find.text('2'), findsOneWidget);
  });
}
