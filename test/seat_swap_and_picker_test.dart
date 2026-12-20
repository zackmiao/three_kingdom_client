import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:three_kingdom_client/models/hero_model.dart';
import 'package:three_kingdom_client/views/components/hero_skill_picker_overlay.dart';
import 'package:three_kingdom_client/views/components/seat_swap_overlay.dart';

void main() {
  setUp(() {
    // 测试用武将池：名字刻意避开 assets/heroes 的立绘表，走 HeroPortrait 的文字兜底，
    // 这样 widget 测试里不会触发真实的资源加载。
    HeroCatalog.instance.update(
      '甲将#魏#4#测试包#冲锋:ACTIVE:对目标造成 1 点伤害~铁壁:PASSIVE:锁定技，防止伤害;'
      '乙将#蜀#3#测试包#武圣:ACTIVE:将红色牌当【杀】使用',
    );
  });

  test('SeatSwapResult：两人互换走 SWAP_SEATS，其余走 SEAT_ORDER', () {
    const a = SeatSwapSeat(seat: 1, id: 'p1', name: '甲', hero: '甲将');
    const b = SeatSwapSeat(seat: 2, id: 'p2', name: '乙', hero: '乙将');
    const c = SeatSwapSeat(seat: 3, id: 'p3', name: '丙', hero: '乙将');

    const swap = SeatSwapResult(order: <SeatSwapSeat>[b, a], changedIds: <String>['p2', 'p1']);
    expect(swap.isSimpleSwap, isTrue);
    expect(swap.payload, 'SWAP_SEATS:p2,p1');

    const order = SeatSwapResult(order: <SeatSwapSeat>[b, c, a], changedIds: <String>['p2', 'p3', 'p1']);
    expect(order.isSimpleSwap, isFalse);
    expect(order.payload, 'SEAT_ORDER:p2,p3,p1');
  });

  testWidgets('SeatSwapOverlay：渲染位次/锁定席位，拖拽换位后确定回传新座次', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SeatSwapResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SeatSwapOverlay(
            seats: const <SeatSwapSeat>[
              SeatSwapSeat(seat: 1, id: 'p1', name: '张三', hero: '甲将'),
              SeatSwapSeat(seat: 2, id: 'p2', name: '李四', hero: '乙将'),
              SeatSwapSeat(seat: 3, id: 'p3', name: '王五', hero: '甲将', locked: true),
            ],
            onConfirm: (SeatSwapResult r) => result = r,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('1号位'), findsOneWidget);
    expect(find.text('2号位'), findsOneWidget);
    expect(find.text('3号位'), findsOneWidget);
    expect(find.text('张三'), findsOneWidget);
    // p1 / p3 都是甲将，p2 是乙将
    expect(find.text('甲将'), findsNWidgets(2));
    expect(find.text('乙将'), findsOneWidget);
    // 锁定席位：金色小锁（卡面 1 枚 + 顶部图例「1 个锁定席位」1 枚）
    expect(find.byIcon(Icons.lock), findsNWidgets(2));
    // 未调整时【重置】是禁用的（onTap 为空 → 文字变灰仍可见）
    expect(find.text('重置'), findsOneWidget);

    // 把 1 号位的卡拖到 2 号位的卡上 → 互换
    final Offset from = tester.getCenter(find.byKey(const ValueKey<String>('seat-slot-p1')));
    final Offset to = tester.getCenter(find.byKey(const ValueKey<String>('seat-slot-p2')));
    final TestGesture gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 120));
    await gesture.moveTo(to);
    await tester.pump(const Duration(milliseconds: 160));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('确定'));
    await tester.pump();

    expect(result, isNotNull);
    expect(result!.changedIds, <String>['p2', 'p1']);
    expect(result!.payload, 'SWAP_SEATS:p2,p1');

    // 让高亮定时器收尾
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('SeatSwapOverlay：锁定席位既不能拖出也不能被拖入', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SeatSwapResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SeatSwapOverlay(
            seats: const <SeatSwapSeat>[
              SeatSwapSeat(seat: 1, id: 'p1', name: '张三', hero: '甲将'),
              SeatSwapSeat(seat: 2, id: 'p2', name: '李四', hero: '乙将', locked: true),
            ],
            onConfirm: (SeatSwapResult r) => result = r,
          ),
        ),
      ),
    );
    await tester.pump();

    final Offset from = tester.getCenter(find.byKey(const ValueKey<String>('seat-slot-p1')));
    final Offset to = tester.getCenter(find.byKey(const ValueKey<String>('seat-slot-p2')));
    final TestGesture gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 120));
    await gesture.moveTo(to);
    await tester.pump(const Duration(milliseconds: 160));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('确定'));
    await tester.pump();

    expect(result, isNotNull);
    expect(result!.changedIds, isEmpty);
    expect(result!.payload, 'SEAT_ORDER:p1,p2');

    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('HeroSkillPickerOverlay：HERO 模式点选武将后确定提交 key', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    HeroPickResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HeroSkillPickerOverlay(
            mode: HeroPickMode.hero,
            title: '追思',
            candidates: const <HeroPickCandidate>[
              HeroPickCandidate(key: 'd1', hero: '甲将', extra: '张三'),
              HeroPickCandidate(key: 'd2', hero: '乙将', extra: '李四'),
            ],
            onConfirm: (HeroPickResult r) => result = r,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('追思'), findsOneWidget);
    expect(find.text('甲将'), findsOneWidget);
    expect(find.text('乙将'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('hero-pick-d2')));
    await tester.pump(const Duration(milliseconds: 160));
    await tester.tap(find.text('确定'));
    await tester.pump();

    expect(result, isNotNull);
    expect(result!.mode, HeroPickMode.hero);
    expect(result!.key, 'd2');
    expect(result!.payload, 'd2');
  });

  testWidgets('HeroSkillPickerOverlay：SKILL 模式先选武将，下方展开技能，确定提交技能名',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    HeroPickResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HeroSkillPickerOverlay(
            mode: HeroPickMode.skill,
            title: '擅立',
            candidates: const <HeroPickCandidate>[
              HeroPickCandidate(key: 'h1', hero: '甲将'),
              HeroPickCandidate(key: 'h2', hero: '乙将'),
            ],
            onConfirm: (HeroPickResult r) => result = r,
          ),
        ),
      ),
    );
    await tester.pump();

    // 还没选武将：技能区是提示文案
    expect(find.textContaining('请先在上方选择一名武将'), findsOneWidget);
    expect(find.text('铁壁'), findsNothing);

    // 选武将 → 展开其技能卡片
    await tester.tap(find.byKey(const ValueKey<String>('hero-pick-h1')));
    await tester.pump(const Duration(milliseconds: 160));
    expect(find.text('【甲将】的技能'), findsOneWidget);
    expect(find.text('冲锋'), findsOneWidget);
    expect(find.text('铁壁'), findsOneWidget);
    expect(find.textContaining('锁定技，防止伤害'), findsOneWidget);

    // 选技能 → 确定
    await tester.tap(find.byKey(const ValueKey<String>('skill-pick-铁壁')));
    await tester.pump(const Duration(milliseconds: 160));
    await tester.tap(find.text('确定'));
    await tester.pump();

    expect(result, isNotNull);
    expect(result!.mode, HeroPickMode.skill);
    expect(result!.skill, '铁壁');
    expect(result!.payload, '铁壁');
  });
}
