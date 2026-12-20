import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:three_kingdom_client/models/global_aura.dart';
import 'package:three_kingdom_client/models/player_mark.dart';
import 'package:three_kingdom_client/views/components/player_mark_badge.dart';

void main() {
  group('GlobalAura', () {
    test('解析 AURAS 段（名称^说明，多条用逗号分隔）', () {
      final list = GlobalAura.parseList('向死存魏^全场【闪】【桃】【酒】已移出游戏');
      expect(list.length, 1);
      expect(list.first.name, '向死存魏');
      expect(list.first.description, '全场【闪】【桃】【酒】已移出游戏');
    });

    test('只有名称时使用默认说明，且去重', () {
      final list = GlobalAura.parseList('向死存魏,向死存魏,空段^');
      expect(list.map((a) => a.name).toList(), <String>['向死存魏', '空段']);
      expect(list.first.description, '全场【闪】【桃】【酒】已移出游戏');
      expect(list.last.description, isEmpty);
    });

    test('空串返回空列表', () {
      expect(GlobalAura.parseList('   '), isEmpty);
    });
  });

  group('PlayerMarkBadge 高数值进度', () {
    test('parseProgress 只认「数字/数字」且上限 > 0', () {
      expect(PlayerMarkBadge.parseProgress('20/99'), (20, 99));
      expect(PlayerMarkBadge.parseProgress(' 7 / 9 '), (7, 9));
      expect(PlayerMarkBadge.parseProgress('3'), isNull);
      expect(PlayerMarkBadge.parseProgress('20/0'), isNull);
      expect(PlayerMarkBadge.parseProgress(''), isNull);
    });

    testWidgets('道心 20/99 完整显示读数并画出进度条', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: PlayerMarkBadge(
                mark: const PlayerMark(name: '道心', count: '20/99'),
                onTap: () {},
              ),
            ),
          ),
        ),
      );
      expect(find.text('道心 20/99'), findsOneWidget);
      expect(find.byType(FractionallySizedBox), findsOneWidget);
      final FractionallySizedBox bar = tester.widget(find.byType(FractionallySizedBox));
      expect(bar.widthFactor, closeTo(20 / 99, 1e-6));
    });

    testWidgets('普通计数标记不画进度条', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: PlayerMarkBadge(
                mark: PlayerMark(name: '协力', count: '2'),
              ),
            ),
          ),
        ),
      );
      expect(find.text('协力 2'), findsOneWidget);
      expect(find.byType(FractionallySizedBox), findsNothing);
    });
  });
}
