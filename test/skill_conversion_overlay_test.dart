import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/views/components/skill_conversion_overlay.dart';

void main() {
  testWidgets('技能转化浮层渲染标题、虚拟牌横幅与提示，取消可回调', (tester) async {
    var cancelled = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SkillConversionOverlay(
              title: '武圣',
              options: const <String>['殺'],
              selectedIndex: 0,
              hint: '你可发动武圣，将 1 张手牌当【杀】使用（点手牌 → 点目标席位）',
              onCancel: () => cancelled = true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('武圣'), findsOneWidget);
    expect(find.text('殺'), findsOneWidget);
    expect(find.textContaining('将 1 张手牌当【杀】使用'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('skill-convert-cancel')));
    await tester.pumpAndSettle();
    expect(cancelled, isTrue);
  });

  testWidgets('多选项时点击横幅会回调对应下标', (tester) async {
    var picked = -1;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SkillConversionOverlay(
              title: '龙胆',
              options: const <String>['殺', '閃'],
              selectedIndex: 0,
              hint: '可将 1 张手牌当【杀】或【闪】使用',
              onSelect: (i) => picked = i,
              onCancel: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('殺'), findsOneWidget);
    expect(find.text('閃'), findsOneWidget);

    await tester.tap(find.text('閃'));
    await tester.pumpAndSettle();
    expect(picked, 1);
  });
}
