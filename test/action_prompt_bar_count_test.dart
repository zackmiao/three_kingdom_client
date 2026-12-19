// 底部操作栏通用数量调节器 [-][数字][+] 与濒死求桃提示的 Widget 守卫。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/views/components/action_prompt_bar.dart';

Widget _host(Widget child) => MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(width: 1200, child: child),
        ),
      ),
    );

ActionPromptBar _bar({
  int? countMin,
  int? countMax,
  int countValue = 0,
  ValueChanged<int>? onCountChanged,
  int dyingNeed = 0,
  String prompt = '【出牌阶段】请选择要使用的牌',
}) {
  return ActionPromptBar(
    prompt: prompt,
    isResponding: false,
    selectedCount: 0,
    isZhangBaMode: false,
    isRenDeMode: false,
    isZhiHengMode: false,
    isChuHaiMode: false,
    hasZhangBaWeapon: false,
    hasRenDeSkill: false,
    hasZhiHengSkill: false,
    hasChuHaiSkill: false,
    hasTieSuoSelected: false,
    onConfirm: () {},
    onCancelSelection: () {},
    onToggleZhangBa: () {},
    onToggleRenDe: () {},
    onToggleZhiHeng: () {},
    onToggleChuHai: () {},
    onPass: () {},
    countMin: countMin,
    countMax: countMax,
    countValue: countValue,
    onCountChanged: onCountChanged,
    dyingNeed: dyingNeed,
  );
}

void main() {
  testWidgets('普通出牌没有数量询问时不显示调节器', (tester) async {
    await tester.pumpWidget(_host(_bar()));
    expect(find.text('−'), findsNothing);
    expect(find.text('+'), findsNothing);
  });

  testWidgets('带 min/max 时显示 [-][数字][+] 且能增减', (tester) async {
    final values = <int>[];
    await tester.pumpWidget(_host(_bar(
      countMin: 0,
      countMax: 2,
      countValue: 2,
      onCountChanged: values.add,
    )));

    expect(find.text('−'), findsOneWidget);
    expect(find.text('+'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('0~2'), findsOneWidget);

    // 已在上限：+ 置灰不可点，- 可点并把值回传到 1
    await tester.tap(find.text('+'));
    await tester.pump();
    expect(values, isEmpty);

    await tester.tap(find.text('−'));
    await tester.pump();
    expect(values, [1]);

    // 在下限 0 时 - 置灰
    values.clear();
    await tester.pumpWidget(_host(_bar(
      countMin: 0,
      countMax: 2,
      countValue: 0,
      onCountChanged: values.add,
    )));
    await tester.tap(find.text('−'));
    await tester.pump();
    expect(values, isEmpty);
  });

  testWidgets('濒死求桃显示还需几张桃', (tester) async {
    await tester.pumpWidget(_host(_bar(
      dyingNeed: 2,
      prompt: '【濒死求桃】谋曹操 濒死(-1/4)，还需 2 张【桃】，是否使用一张【桃】救援？',
    )));
    expect(find.textContaining('还需 2 张【桃】才能脱离濒死'), findsOneWidget);
  });

  testWidgets('非濒死时没有还需桃的提示', (tester) async {
    await tester.pumpWidget(_host(_bar()));
    expect(find.textContaining('才能脱离濒死'), findsNothing);
  });
}
