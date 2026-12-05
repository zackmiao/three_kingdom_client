import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/views/components/ancient_choice_overlay.dart';

/// 回归测试：谋曹丕【行殇】/【放逐】面板曾在两列布局下崩溃
/// —— `Cannot hit test a render box with no size`（Row + stretch 在无界纵向里撑成无限高）
/// 与 `mouse_tracker.dart: '!_debugDuringDeviceUpdate'`（在指针事件里同步销毁浮层）。
void main() {
  Widget host(Widget child) => MaterialApp(
        home: Scaffold(
          body: SizedBox(width: 800, height: 600, child: child),
        ),
      );

  testWidgets('两列布局（奇数选项）不会有 0 尺寸 RenderBox，也不抛异常', (tester) async {
    await tester.pumpWidget(host(const AncientChoiceOverlay(
      title: '行殇',
      twoColumn: true,
      hint: '当前「颂」4 / 9',
      options: [
        AncientChoiceOption(key: '2', label: '令其选择：摸 3 张牌，或复原武将牌', cost: '2 颂'),
        AncientChoiceOption(key: '3', label: '回复 1 点体力并 +1 体力上限', cost: '3 颂'),
        AncientChoiceOption(key: '4', label: '追思一名已阵亡角色', cost: '4 颂', locked: true),
      ],
      onPick: _noop,
    )));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 每个选项都必须有非零尺寸，任何命中测试都不该断言失败
    for (final label in ['令其选择：摸 3 张牌，或复原武将牌', '回复 1 点体力并 +1 体力上限', '追思一名已阵亡角色']) {
      final size = tester.getSize(find.text(label));
      expect(size.width, greaterThan(0), reason: label);
      expect(size.height, greaterThan(0), reason: label);
    }

    // 空位占位符（IgnorePointer + 8x8）不得参与命中，点它不会崩
    await tester.tapAt(const Offset(790, 20));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('点选可用项会回传 key，锁住的项不可点', (tester) async {
    final picked = <String>[];
    await tester.pumpWidget(host(AncientChoiceOverlay(
      title: '放逐',
      twoColumn: true,
      options: const [
        AncientChoiceOption(key: '2', label: '其不能使用除基本牌以外的手牌', cost: '2 颂', locked: true),
        AncientChoiceOption(key: '4', label: '其不可响应另一名角色使用的牌', cost: '4 颂'),
      ],
      onPick: picked.add,
    )));
    await tester.pumpAndSettle();

    await tester.tap(find.text('其不能使用除基本牌以外的手牌'));
    await tester.pumpAndSettle();
    expect(picked, isEmpty);

    await tester.tap(find.text('其不可响应另一名角色使用的牌'));
    await tester.pumpAndSettle();
    expect(picked, ['4']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('面板内不再生成【取消】大按钮，点空白处回传取消', (tester) async {
    var cancelled = false;
    await tester.pumpWidget(host(AncientChoiceOverlay(
      title: '行殇 · 追思',
      options: const [AncientChoiceOption(key: '刘备', label: '刘备')],
      onPick: _noop,
      onCancel: () => cancelled = true,
    )));
    await tester.pumpAndSettle();

    // 取消统一复用底部操作栏，中央面板里不得再出现遮挡的取消框
    expect(find.text('取消'), findsNothing);
    expect(find.byKey(const ValueKey('ancient-choice-cancel')), findsNothing);

    // 面板居中，点左上角空白（暗角层）应触发取消
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(cancelled, isTrue);
    expect(tester.takeException(), isNull);
  });
}

void _noop(String _) {}
