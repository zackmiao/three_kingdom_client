import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:three_kingdom_client/views/components/chain_judge_overlay.dart';
import 'package:three_kingdom_client/views/components/global_overlay.dart';

ChainJudgeCard _card(String suit,
    {String typeKey = 'SHA', String name = '殺', String points = 'A'}) {
  return ChainJudgeCard(
    typeKey: typeKey,
    name: name,
    suitSymbol: suit,
    points: points,
    isRed: suit == '♥' || suit == '♦',
  );
}

void main() {
  setUp(() {
    GlobalOverlays.instance.clearAll();
  });

  tearDown(() {
    GlobalOverlays.instance.clearAll();
  });

  test('chainJudgeSplit：花色不重复全部生效，出现重复则记入终止牌', () {
    final distinct = chainJudgeSplit(<ChainJudgeCard>[
      _card('♠'),
      _card('♥'),
      _card('♣'),
      _card('♦'),
    ]);
    expect(distinct.effective.length, 4);
    expect(distinct.terminator, isNull);

    final repeated = chainJudgeSplit(<ChainJudgeCard>[
      _card('♠', typeKey: 'SHA', name: '殺'),
      _card('♥', typeKey: 'SHAN', name: '閃'),
      _card('♥', typeKey: 'TAO', name: '桃'),
    ]);
    expect(repeated.effective.map((c) => c.suitSymbol).toList(), <String>['♠', '♥']);
    expect(repeated.terminator?.suitSymbol, '♥');
    expect(repeated.terminator?.name, '桃');
  });

  testWidgets('ChainJudgeOverlay：逐张亮出并入左侧，重复花色时提示判定终止并叠红叉',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: GlobalOverlayLayer(),
        ),
      ),
    );

    // 不 await：面板没有按钮，靠遮罩或流程结束后由外部 clearAll 关闭
    ChainJudgeOverlay.show(
      skillName: '慧识',
      cards: <ChainJudgeCard>[
        _card('♠', typeKey: 'SHA', name: '殺'),
        _card('♥', typeKey: 'SHAN', name: '閃'),
        _card('♥', typeKey: 'TAO', name: '桃', points: '2'),
      ],
      stepDuration: const Duration(milliseconds: 100),
    );
    await tester.pump();

    // 标题 + 规则提示
    expect(find.text('慧识 ▾'), findsOneWidget);
    expect(find.text('可一直判定，直到出现花色相同'), findsOneWidget);
    expect(find.text('判定结果'), findsNothing);
    expect(find.text('判'), findsOneWidget);
    expect(find.textContaining('等待翻出'), findsOneWidget);

    // 第 1 张生效牌 → 100ms 后并入左侧；再 220ms 后亮出第 2 张
    await tester.pump(const Duration(milliseconds: 110));
    await tester.pump(const Duration(milliseconds: 230));
    expect(find.textContaining('已生效 1 张'), findsOneWidget);

    // 第 2 张并入左侧，随后亮出终止牌（花色重复）
    await tester.pump(const Duration(milliseconds: 110));
    await tester.pump(const Duration(milliseconds: 230));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('判定终止：翻出与前面相同的花色'), findsOneWidget);

    GlobalOverlays.instance.clearAll();
    await tester.pump();
  });
}
