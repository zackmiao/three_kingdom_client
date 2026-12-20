import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:three_kingdom_client/views/components/ancient_choice_overlay.dart';
import 'package:three_kingdom_client/views/components/global_overlay.dart';
import 'package:three_kingdom_client/views/dialogs/judge_result_dialog.dart';

void main() {
  setUp(() {
    GlobalOverlays.instance.clearAll();
    JudgeStage.instance.reset();
  });

  tearDown(() {
    GlobalOverlays.instance.clearAll();
    JudgeStage.instance.onRespond = null;
    JudgeStage.instance.reset();
  });

  testWidgets('慧识展台：等待继续时在面板内渲染可点击的【✓ 继续】/【✕ 停止】并回包',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final List<String> answers = <String>[];
    JudgeStage.instance.onRespond = answers.add;

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: GlobalOverlayLayer())),
    );

    // 慧识第一帧（生效）
    JudgeStage.instance.apply(const JudgeFrame(
      playerName: '神郭嘉',
      trick: '慧识',
      cardLabel: '♠A 殺',
      typeKey: 'SHA',
      suitKey: 'SPADE',
      point: 'A',
      effect: '生效',
    ));
    await tester.pump();
    expect(find.text('【慧识】判定结果'), findsOneWidget);
    // 未在等待应答时，不显示按钮
    expect(find.text('✓ 继续'), findsNothing);

    // 服务端询问「是否继续判定」→ 面板内亮出按钮
    JudgeStage.instance.markAwaitingContinue();
    await tester.pump();
    expect(find.text('✓ 继续'), findsOneWidget);
    expect(find.text('✕ 停止'), findsOneWidget);

    // 让翻牌动画与计时器走完（避免测试结束时仍有 pending timer）
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));

    // 点击【✓ 继续】→ 直接回包 "1"
    await tester.tap(find.text('✓ 继续'));
    await tester.pump();
    expect(answers, <String>['1']);
    // 回包后等待态清除，按钮收起
    expect(find.text('✓ 继续'), findsNothing);

    // 再来一帧 + 询问，点【✕ 停止】→ 回包 "0"
    JudgeStage.instance.apply(const JudgeFrame(
      playerName: '神郭嘉',
      trick: '慧识',
      cardLabel: '♥2 閃',
      typeKey: 'SHAN',
      suitKey: 'HEART',
      point: '2',
      effect: '生效',
    ));
    await tester.pump();
    JudgeStage.instance.markAwaitingContinue();
    await tester.pump();
    await tester.tap(find.text('✕ 停止'));
    await tester.pump();
    expect(answers, <String>['1', '0']);

    // 收尾：清掉展台内部计时器
    JudgeStage.instance.dismiss();
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('AncientChoiceOverlay：BEISHUI 选项渲染徽章式「背水」并可选', (WidgetTester tester) async {
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AncientChoiceOverlay(
            title: '讨灭',
            hint: '背水：同时执行两项效果',
            options: const [
              AncientChoiceOption(key: '0', label: '常规选项'),
              AncientChoiceOption(
                key: '1',
                label: '讨灭',
                subtitle: '背水：弃置两张牌并造成伤害',
                style: 'BEISHUI',
              ),
            ],
            onPick: (String k) => picked = k,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('背水'), findsOneWidget);
    expect(find.text('背水：弃置两张牌并造成伤害'), findsOneWidget);
    expect(find.text('常规选项'), findsOneWidget);

    await tester.tap(find.text('背水'));
    await tester.pump();
    expect(picked, '1');
  });

  testWidgets('AncientChoiceOverlay：奇正相生 奇兵/正兵 两列 + 效果副标题', (WidgetTester tester) async {
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AncientChoiceOverlay(
            title: '奇正相生',
            twoColumn: true,
            options: const [
              AncientChoiceOption(
                  key: '0', label: '奇兵', subtitle: '目标未打出【杀】则受到 1 点伤害'),
              AncientChoiceOption(
                  key: '1', label: '正兵', subtitle: '目标未打出【闪】则你获得其一张牌'),
            ],
            onPick: (String k) => picked = k,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('奇兵'), findsOneWidget);
    expect(find.text('正兵'), findsOneWidget);
    await tester.tap(find.text('正兵'));
    await tester.pump();
    expect(picked, '1');
  });
}
