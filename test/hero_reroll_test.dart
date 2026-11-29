import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/models/hero_model.dart';
import 'package:three_kingdom_client/views/dialogs/hero_draw_dialog.dart';

HeroModel hero(String name) => HeroModel(
      name: name,
      force: '蜀',
      hp: 4,
      pack: '标准',
      skills: [HeroSkillModel(name: '武圣', type: 'ACTIVE', desc: '测试')],
    );

void main() {
  Widget host(Widget child) => MaterialApp(home: Scaffold(body: Center(child: child)));

  testWidgets('每张候选武将右上角都有「换」按钮，点击回调该武将', (tester) async {
    final picked = <String>[];
    final notifier = ValueNotifier<List<HeroModel>>([hero('刘备'), hero('曹操'), hero('孙权')]);
    addTearDown(notifier.dispose);

    await tester.pumpWidget(host(HeroDrawDialog(
      candidates: notifier,
      currentHero: '',
      title: '选择出战武将',
      dismissible: false,
      onPick: (_) {},
      onRerollHero: (h) => picked.add(h.name),
    )));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('换'), findsNWidgets(3));

    await tester.tap(find.text('换').first);
    await tester.pump(const Duration(milliseconds: 50));
    expect(picked, ['刘备']);
  });

  testWidgets('未提供 onRerollHero 时不显示「换」按钮（房间级抽将保持原样）', (tester) async {
    final notifier = ValueNotifier<List<HeroModel>>([hero('刘备'), hero('曹操')]);
    addTearDown(notifier.dispose);

    await tester.pumpWidget(host(HeroDrawDialog(
      candidates: notifier,
      currentHero: '',
      onPick: (_) {},
    )));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('换'), findsNothing);
  });
}
