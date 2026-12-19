import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/models/hero_model.dart';
import 'package:three_kingdom_client/views/components/card_face.dart';
import 'package:three_kingdom_client/views/components/center_stage_view.dart';
import 'package:three_kingdom_client/views/hero_select_screen.dart';

HeroModel _hero(String name, {String force = '魏', int hp = 4}) => HeroModel(
      name: name,
      force: force,
      hp: hp,
      pack: '谋攻篇',
      skills: [HeroSkillModel(name: '', type: 'ACTIVE', desc: '测试用技能描述')],
    );

Widget _host(Widget child) => MaterialApp(
      home: Scaffold(body: Center(child: SizedBox(width: 260, child: child))),
    );

void main() {
  testWidgets('候选武将卡：未换过显示「换将」并可回调', (tester) async {
    var rerolls = 0;
    var taps = 0;
    await tester.pumpWidget(_host(HeroPickCard(
      hero: _hero('谋曹操'),
      slot: 0,
      selected: false,
      height: 420,
      onTap: () => taps++,
      onReroll: () => rerolls++,
      rerolled: false,
    )));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('谋曹操'), findsOneWidget);
    expect(find.text('换将'), findsOneWidget);
    expect(find.text('已换'), findsNothing);

    await tester.tap(find.text('换将'));
    expect(rerolls, 1);

    await tester.tap(find.text('谋曹操'));
    expect(taps, 1);
  });

  testWidgets('候选武将卡：本轮已换过后按钮置灰显示「已换」', (tester) async {
    var rerolls = 0;
    await tester.pumpWidget(_host(HeroPickCard(
      hero: _hero('谋周瑜'),
      slot: 2,
      selected: true,
      height: 420,
      onTap: null,
      onReroll: null,
      rerolled: true,
    )));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('已换'), findsOneWidget);
    expect(find.text('换将'), findsNothing);

    await tester.tap(find.text('已换'));
    expect(rerolls, 0);
  });

  testWidgets('中央结算区：响应牌与主牌同尺寸平铺，底部标注出处', (tester) async {
    final cards = <PlayedCard>[
      PlayedCard(name: '杀', typeKey: 'SHA', sourceName: '谋吕布', targetNames: const ['我']),
      PlayedCard(
        name: '闪',
        typeKey: 'SHAN',
        sourceName: '响应 · 谋曹丕',
        targetNames: const <String>[],
      ),
    ];

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 900,
            child: CenterStageView(cards: cards),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));

    // 出处标注：主动牌是「来源 对 目标」，响应牌是「响应 · 出处」
    expect(find.text('谋吕布 对 我'), findsOneWidget);
    expect(find.text('响应 · 谋曹丕'), findsOneWidget);

    // 两张牌面尺寸一致（跟随 CenterStageView 的标准牌面尺寸，5:7）
    final sizes = tester
        .widgetList<CardFace>(find.byType(CardFace))
        .map((c) => '${c.width}x${c.height}')
        .toList();
    expect(sizes.length, 2);
    expect(sizes.toSet(), {'${CenterStageView.cardW}x${CenterStageView.cardH}'});
  });

  testWidgets('中央结算区：最多同时展示 5 张，最早的向左淡出后移除', (tester) async {
    List<PlayedCard> build(int n) => List<PlayedCard>.generate(
          n,
          (i) => PlayedCard(name: '杀', typeKey: 'SHA', sourceName: 'P$i'),
        );

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(width: 1200, child: CenterStageView(cards: build(5))),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.widgetList<CardFace>(find.byType(CardFace)).length, 5);

    // 牌数减少时：被挤出去的旧牌先向左淡出（短暂多出一张），动画结束后消失
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(width: 1200, child: CenterStageView(cards: build(3))),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.widgetList<CardFace>(find.byType(CardFace)).length, greaterThan(3));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.widgetList<CardFace>(find.byType(CardFace)).length, 3);
  });
}
