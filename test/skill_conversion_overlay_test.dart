import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/views/components/skill_conversion_overlay.dart';

void main() {
  testWidgets('技能转化浮层渲染标题与三个牌名横幅，且不含取消按钮', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SkillConversionOverlay(
              title: '武圣',
              options: const <String>['殺', '雷殺', '火殺'],
              selectedIndex: 0,
              onCancel: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('武圣'), findsOneWidget);
    expect(find.text('殺'), findsOneWidget);
    expect(find.text('雷殺'), findsOneWidget);
    expect(find.text('火殺'), findsOneWidget);
    // 取消与提示已统一移到底部操作栏，浮层本身不再渲染
    expect(find.byKey(const ValueKey('skill-convert-cancel')), findsNothing);
  });

  testWidgets('多选项时点击横幅会回调对应下标', (tester) async {
    var picked = -1;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SkillConversionOverlay(
              title: '武圣',
              options: const <String>['殺', '雷殺', '火殺'],
              selectedIndex: 0,
              onSelect: (i) => picked = i,
              onCancel: () {},
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('火殺'));
    await tester.pumpAndSettle();
    expect(picked, 2);
  });

  testWidgets('选中手牌后 collapsed=true 时整体收起', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SkillConversionOverlay(
              title: '武圣',
              options: const <String>['殺', '雷殺', '火殺'],
              selectedIndex: 1,
              collapsed: true,
              onCancel: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('武圣'), findsNothing);
    expect(find.text('雷殺'), findsNothing);
  });
}
