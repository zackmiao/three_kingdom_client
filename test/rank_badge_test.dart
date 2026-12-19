import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/models/skill_rarity.dart';
import 'package:three_kingdom_client/views/components/rank_badge.dart';

void main() {
  testWidgets('七阶品阶徽章都能绘制且不抛异常', (tester) async {
    for (final r in SkillRarity.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: const Color(0xFF101014),
            body: Center(child: RankBadge(rarity: r)),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.byType(RankBadge), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('compact 与自定义 label 生效', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: RankBadge(
              rarity: SkillRarity.eternal,
              compact: true,
              label: '永恒 · 神技',
              animate: false,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 20));
    // 文字由 CustomPainter 绘制，这里校验控件本体尺寸合理且无异常
    final size = tester.getSize(find.byType(RankBadge));
    expect(size.width, greaterThan(20));
    expect(size.height, greaterThan(8));
    expect(tester.takeException(), isNull);
  });

  testWidgets('动画品阶持续 pump 不崩溃', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: RankBadge(rarity: SkillRarity.mythic)),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(tester.takeException(), isNull);
  });
}
