import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/models/changshi.dart';
import 'package:three_kingdom_client/models/player_mark.dart';
import 'package:three_kingdom_client/views/components/hero_portrait.dart';
import 'package:three_kingdom_client/views/components/hero_skill_picker_overlay.dart';
import 'package:three_kingdom_client/views/components/player_mark_badge.dart';

/// 十常侍独立原画 + 【谋大乔·流离】绿色标记回归：
/// 1) 常侍技能名 → 宦官人名；技能表 → 主/副将常侍人名；
/// 2) 立绘资源 id 解析（人名 / 技能名 / 「张让（滔乱）」组合写法）；
/// 3) 【结党】选副将浮层：候选 hero 字段是常侍技能名时，展示人名与独立立绘；
/// 4) PlayerMarkBadge：流离使用绿色配色，并带悬停/长按提示。
void main() {
  test('changShiPersonOf / changShiPersonsFromSkills：技能名 → 宦官人名', () {
    expect(changShiPersonOf('滔乱'), '张让');
    expect(changShiPersonOf('鸩咽'), '赵忠');
    expect(changShiPersonOf('妙语'), '高望');
    // 已是人名、组合写法都原样解析
    expect(changShiPersonOf('张让'), '张让');
    expect(changShiPersonOf('张让（滔乱）'), '张让');
    expect(changShiPersonOf('【滔乱】'), '张让');
    // 无关名字原样返回，调用方无需判空
    expect(changShiPersonOf('谋关羽'), '谋关羽');
    expect(changShiPersonOf(''), '');

    expect(changShiPersonsFromSkills(<String>['滔乱', '鸩咽', '放逐']),
        <String>['张让', '赵忠']);
    expect(changShiPersonsFromSkills(<String>['放逐', '放逐']), isEmpty);
    expect(changShiPersonsFromSkills(<String>['逆取', '滔乱']),
        <String>['郭胜', '张让']);
  });

  test('HeroPortrait.assetIdOf：十常侍 10 位独立原画映射', () {
    expect(HeroPortrait.assetIdOf('张让'), 'shichangshi/zhangrang');
    expect(HeroPortrait.assetIdOf('赵忠'), 'shichangshi/zhaozhong');
    expect(HeroPortrait.assetIdOf('孙璋'), 'shichangshi/sunzhang');
    expect(HeroPortrait.assetIdOf('毕岚'), 'shichangshi/bilan');
    expect(HeroPortrait.assetIdOf('夏恽'), 'shichangshi/xiayun');
    expect(HeroPortrait.assetIdOf('韩悝'), 'shichangshi/hankui');
    expect(HeroPortrait.assetIdOf('栗嵩'), 'shichangshi/lisong');
    expect(HeroPortrait.assetIdOf('段珪'), 'shichangshi/duangui');
    expect(HeroPortrait.assetIdOf('郭胜'), 'shichangshi/guosheng');
    expect(HeroPortrait.assetIdOf('高望'), 'shichangshi/gaowang');
    // 结党候选里 hero 字段是常侍牌（技能）名，也要能定位到同一张原画
    expect(HeroPortrait.assetIdOf('滔乱'), 'shichangshi/zhangrang');
    expect(HeroPortrait.assetIdOf('张让（滔乱）'), 'shichangshi/zhangrang');
    // 合绘仍是原映射；陌生名字不走立绘
    expect(HeroPortrait.assetIdOf('十常侍'), 'shichangshi');
    expect(HeroPortrait.assetIdOf('不存在的人'), isNull);
  });

  testWidgets('HeroSkillPickerOverlay：结党候选按宦官人名与独立原画展示', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    HeroPickResult? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HeroSkillPickerOverlay(
            mode: HeroPickMode.hero,
            mainHero: '张让',
            mainHeroSkills: const <String>['滔乱'],
            candidates: const <HeroPickCandidate>[
              // 服务端 jieDang 候选：key/hero/skills 都是常侍牌名，extra 是宦官人名
              HeroPickCandidate(key: '鸩咽', hero: '鸩咽', extra: '赵忠'),
              HeroPickCandidate(key: '自谋', hero: '自谋', extra: '孙璋'),
            ],
            onConfirm: (HeroPickResult r) => picked = r,
          ),
        ),
      ),
    );
    await tester.pump();

    // 候选展示宦官人名 + 【常侍牌名】副标题，而不再显示技能名当人名
    expect(find.text('赵忠'), findsOneWidget);
    expect(find.text('孙璋'), findsOneWidget);
    expect(find.text('【鸩咽】'), findsOneWidget);
    expect(find.text('鸩咽'), findsNothing);

    final List<String> portraits = tester
        .widgetList<HeroPortrait>(find.byType(HeroPortrait))
        .map((HeroPortrait p) => p.hero)
        .toList();
    expect(portraits, contains('张让'));
    expect(portraits, contains('赵忠'));
    expect(portraits, contains('孙璋'));
    expect(portraits, isNot(contains('鸩咽')));

    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey<String>('hero-pick-鸩咽')));
    await tester.pump();
    await tester.tap(find.text('确定'));
    await tester.pump();

    expect(picked, isNotNull);
    expect(picked!.payload, '鸩咽');
    expect(picked!.key, '鸩咽');
  });

  testWidgets('PlayerMarkBadge：流离绿色徽章 + 悬停/长按提示', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: PlayerMarkBadge(
              mark: PlayerMark(
                name: '流离',
                count: '1',
                desc: '当你成为【杀】的目标时，可以弃置一张牌，将此【杀】转移给你攻击范围内的一名其他角色。',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('流离 1'), findsOneWidget);

    final Tooltip tooltip = tester.widget<Tooltip>(find.byType(Tooltip));
    expect(tooltip.message, contains('流离'));
    expect(tooltip.message, contains('转移'));

    final Container container = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(PlayerMarkBadge),
            matching: find.byType(Container),
          )
          .first,
    );
    final BoxDecoration deco = container.decoration! as BoxDecoration;
    final Border border = deco.border! as Border;
    expect(border.top.color, const Color(0xFF4C9F6A).withValues(alpha: 0.75));
    final LinearGradient gradient = deco.gradient! as LinearGradient;
    expect(gradient.colors.first, const Color(0xE61D4A2E));

    // 其它标记保持默认暗褐金边，不被误染成绿色
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: PlayerMarkBadge(mark: PlayerMark(name: '义绝', count: '2')),
          ),
        ),
      ),
    );
    await tester.pump();
    final Container other = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(PlayerMarkBadge),
            matching: find.byType(Container),
          )
          .first,
    );
    final BoxDecoration otherDeco = other.decoration! as BoxDecoration;
    expect((otherDeco.border! as Border).top.color,
        const Color(0xFFC9A227).withValues(alpha: 0.75));
  });
}
