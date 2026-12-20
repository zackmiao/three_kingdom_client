import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/models/hero_names.dart';
import 'package:three_kingdom_client/models/opponent_model.dart';
import 'package:three_kingdom_client/views/components/hero_skill_picker_overlay.dart';
import 'package:three_kingdom_client/views/components/table_seat_card.dart';

/// 双将（【十常侍·结党】）/ 休整（移出游戏）通用 UI 回归：
/// 1) 双将名解析（显式副将 / `主·副` 内嵌串 / 形态后缀不误拆）；
/// 2) `ASK_PICK_HERO` / `[[HEROPICK:...]]` 负载解析（结构化与自由文本两种写法）；
/// 3) 选副将浮层：顶部主将将面 + 技能，副将最多 4 张，确定回传候选 key；
/// 4) 对手字段追加（副将 / 休整 / 公开标记「休整」）；
/// 5) 席位卡：双将名展示 + 休整蒙灰印章。
void main() {
  test('DualHeroName：显式副将 / 内嵌「主·副」/ 形态后缀不误拆', () {
    final a = DualHeroName.of('张让', subHero: '赵忠');
    expect(a.hasSub, isTrue);
    expect(a.main, '张让');
    expect(a.sub, '赵忠');
    expect(a.display, '张让 · 赵忠');

    final b = DualHeroName.of('张让·赵忠');
    expect(b.hasSub, isTrue);
    expect(b.main, '张让');
    expect(b.sub, '赵忠');

    // 显式副将 + 名字里已含同一副将：不重复拼接
    expect(DualHeroName.of('张让·赵忠', subHero: '赵忠').display, '张让 · 赵忠');

    // 第二形态立绘名不是双将
    expect(DualHeroName.of('谋诸葛亮·觉醒').hasSub, isFalse);
    expect(DualHeroName.of('谋诸葛亮·觉醒').main, '谋诸葛亮·觉醒');
    expect(DualHeroName.of('张让').hasSub, isFalse);
  });

  test('parseHeroPickPayload：结构化 HERO 负载 + 主将副标题', () {
    final HeroPickPayload? p = parseHeroPickPayload(
        'HERO|结党|主将：张让（滔乱）|z1~赵忠~十二常侍~扫地,净身;b2~毕岚~十二常侍~;');
    expect(p, isNotNull);
    expect(p!.mode, HeroPickMode.hero);
    expect(p.isDualPick, isTrue);
    expect(p.title, '结党');
    expect(p.mainHero, '张让');
    expect(p.mainHeroSkills, <String>['滔乱']);
    expect(p.candidates.length, 2);
    expect(p.candidates.first.key, 'z1');
    expect(p.candidates.first.hero, '赵忠');
    expect(p.candidates.first.extra, '十二常侍');
    expect(p.candidates.first.skills, <String>['扫地', '净身']);
  });

  test('parseHeroPickPayload：自由文本「主将：张让（滔乱）|候选：…」', () {
    final HeroPickPayload? p = parseHeroPickPayload(
        '【结党】主将：张让（滔乱）|候选：赵忠,毕岚,段珪,郭胜');
    expect(p, isNotNull);
    expect(p!.isDualPick, isTrue);
    expect(p.title, '结党');
    expect(p.mainHero, '张让');
    expect(p.mainHeroSkills, <String>['滔乱']);
    expect(
      p.candidates.map((c) => c.hero).toList(),
      <String>['赵忠', '毕岚', '段珪', '郭胜'],
    );
    expect(p.candidates.first.key, '赵忠');

    // `[[HEROPICK:...]]` 外壳同样识别
    final HeroPickPayload? wrapped = parseHeroPickPayload(
        '【结党】请选择副将[[HEROPICK:HERO|结党|主将：张让（滔乱）|z1~赵忠~;;b2~毕岚~]]');
    expect(wrapped, isNotNull);
    expect(wrapped!.mainHero, '张让');
    expect(wrapped.candidates.map((c) => c.hero).toList(), <String>['赵忠', '毕岚']);

    // 无候选时返回 null，避免弹出空面板
    expect(parseHeroPickPayload('主将：张让（滔乱）'), isNull);
  });

  test('OpponentModel.parse：追加字段宽容解析副将 / 休整，公开标记「休整」也识别', () {
    const base =
        'p2#张三#张让#4#4#3#-#-#-#REBEL#1#1#0#0#0#WEI#0#0#0#2';

    final OpponentModel? plain = OpponentModel.parse(base);
    expect(plain, isNotNull);
    expect(plain!.subHero, '');
    expect(plain.resting, isFalse);

    final OpponentModel? rest = OpponentModel.parse('$base#1');
    expect(rest!.resting, isTrue);
    expect(rest.subHero, '');

    final OpponentModel? sub = OpponentModel.parse('$base#赵忠');
    expect(sub!.subHero, '赵忠');
    expect(sub.resting, isFalse);

    final OpponentModel? both = OpponentModel.parse('$base#赵忠#1');
    expect(both!.subHero, '赵忠');
    expect(both.resting, isTrue);

    // 休整以公开标记（第 9 段 marks）下发也认
    final OpponentModel? byMark = OpponentModel.parse(
        'p3#李四#赵忠#4#4#3#-#-#休整#REBEL#1#1#0#0#0#WEI#0#0#0#3');
    expect(byMark!.resting, isTrue);
  });

  testWidgets('HeroSkillPickerOverlay：顶部主将将面 + 技能，副将最多 4 张，确定回传 key',
      (WidgetTester tester) async {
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
              HeroPickCandidate(key: 'z1', hero: '赵忠'),
              HeroPickCandidate(key: 'b2', hero: '毕岚'),
              HeroPickCandidate(key: 'd3', hero: '段珪'),
              HeroPickCandidate(key: 'g4', hero: '郭胜'),
              HeroPickCandidate(key: 'x5', hero: '第五人'),
            ],
            onConfirm: (HeroPickResult r) => picked = r,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('主将'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('hero-pick-main')), findsOneWidget);
    expect(find.text('【滔乱】'), findsOneWidget);
    // 最多展示 4 张副将候选
    expect(find.byKey(const ValueKey<String>('hero-pick-z1')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('hero-pick-x5')), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey<String>('hero-pick-z1')));
    await tester.pump();
    await tester.tap(find.text('确定'));
    await tester.pump();

    expect(picked, isNotNull);
    expect(picked!.key, 'z1');
    expect(picked!.payload, 'z1');
    expect(picked!.hero, '赵忠');
  });

  testWidgets('TableSeatCard：双将名并排展示 + 休整蒙灰印章', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: TableSeatCard(
              id: 'p1',
              name: '张三',
              hero: '张让',
              subHero: '赵忠',
              resting: true,
              hp: 4,
              maxHp: 4,
              handCount: 4,
              equips: '',
              judges: <String>[],
              marks: <String>[],
              isMe: false,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('张让 · 赵忠'), findsOneWidget);
    expect(find.text('休整中（下轮回归）'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TableSeatCard：单将（非十常侍）绝不渲染残留副将', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: TableSeatCard(
              id: 'p1',
              name: '张三',
              hero: '曹髦',
              subHero: '毕岚',
              hp: 4,
              maxHp: 4,
              handCount: 4,
              equips: '',
              judges: <String>[],
              marks: <String>[],
              isMe: false,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // 严格守卫：只有【十常侍】才允许副将；其它单将即使缓存里带了 subHero 也必须按单将渲染。
    expect(find.textContaining('毕岚'), findsNothing);
    expect(find.textContaining('曹髦 · '), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TableSeatCard：十常侍仍可正常双将渲染', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: TableSeatCard(
              id: 'p1',
              name: '张三',
              hero: '十常侍',
              subHero: '毕岚',
              hp: 4,
              maxHp: 4,
              handCount: 4,
              equips: '',
              judges: <String>[],
              marks: <String>[],
              isMe: false,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('十常侍 · 毕岚'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
