// 安卓竖屏适配回归测试（390×844 手机逻辑尺寸）。
// 验证：
// 1. 登录页在竖屏与软键盘弹起后不溢出，且可以滚动到【登录并进入】按钮；
// 2. 战局界面使用竖屏三段式布局（不经过 ScaledStage），手牌区与通用确认浮层无溢出；
// 3. 大厅手机端使用底部导航（无左侧常驻边栏），切换标签页不报错。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/main.dart';
import 'package:three_kingdom_client/views/components/ancient_choice_overlay.dart';
import 'package:three_kingdom_client/views/components/global_overlay.dart';
import 'package:three_kingdom_client/views/components/hand_card_area.dart';
import 'package:three_kingdom_client/views/components/skill_conversion_overlay.dart';
import 'package:three_kingdom_client/views/game_room_screen.dart';
import 'package:three_kingdom_client/views/lobby_screen.dart';

const Size _portraitPhone = Size(390, 844);

void _usePortraitPhone(WidgetTester tester) {
  tester.view.physicalSize = _portraitPhone;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('390×844 登录页：无溢出，软键盘弹起后可滚动到【登录并进入】', (tester) async {
    _usePortraitPhone(tester);
    await tester.pumpWidget(const ThreeKingdomApp());
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull);

    expect(find.text('三国杀 · 局域网联机'), findsOneWidget);
    expect(find.text('登录并进入'), findsOneWidget);

    // 设置入口应位于右上安全区内，不超出屏幕。
    final Rect settings = tester.getRect(find.byTooltip('设置'));
    expect(settings.right, lessThanOrEqualTo(_portraitPhone.width + 0.5));
    expect(settings.top, greaterThanOrEqualTo(0));
    expect(settings.height, greaterThanOrEqualTo(40));

    // 模拟软键盘弹起（逻辑像素 300 高），页面仍应可滚动、无溢出。
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('登录并进入'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    final Rect login = tester.getRect(find.text('登录并进入'));
    expect(login.top, greaterThanOrEqualTo(-0.5));
    expect(login.bottom, lessThanOrEqualTo(_portraitPhone.height + 0.5));
  });

  testWidgets('390×844 战局：竖屏三段式布局无溢出，手牌区与确认浮层正常', (tester) async {
    _usePortraitPhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        builder: (BuildContext context, Widget? child) => Stack(
          children: [
            child ?? const SizedBox.shrink(),
            const GlobalOverlayLayer(),
          ],
        ),
        home: const GameRoomScreen(playerId: 'p1', playerName: '测试员'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull);

    // 竖屏使用手机布局：手牌区占满底部宽度，且完整落在屏幕内。
    final Rect hand = tester.getRect(find.byType(HandCardArea));
    expect(hand.width, greaterThan(100));
    expect(hand.left, greaterThanOrEqualTo(-0.5));
    expect(hand.right, lessThanOrEqualTo(_portraitPhone.width + 0.5));
    expect(hand.bottom, lessThanOrEqualTo(_portraitPhone.height + 0.5));

    // 窄屏 OverlayShell：按钮与标题不溢出，并可正常点击。
    bool? answer;
    GlobalOverlays.instance
        .confirm(title: '退出对局', message: '确定要退出当前对局吗？')
        .then((bool? v) => answer = v);
    await tester.pump(const Duration(milliseconds: 260));
    expect(tester.takeException(), isNull);
    expect(find.text('确定'), findsOneWidget);
    await tester.tap(find.text('确定'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(answer, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('390×844 古风选项浮层：多选项无溢出且可点选', (tester) async {
    _usePortraitPhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        builder: (BuildContext context, Widget? child) => Stack(
          children: [
            child ?? const SizedBox.shrink(),
            const GlobalOverlayLayer(),
          ],
        ),
        home: const Scaffold(body: SizedBox.expand()),
      ),
    );
    String? picked;
    GlobalOverlays.instance
        .choose(
          title: '登锋',
          twoColumn: true,
          options: const [
            AncientChoiceOption(key: '0', label: '选择其装备区里至多两张牌，令其获得之'),
            AncientChoiceOption(key: '1', label: '你从牌堆中获得一张【杀】'),
            AncientChoiceOption(key: '2', label: '背水：失去1点体力'),
          ],
        )
        .then((String? v) => picked = v);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('你从牌堆中获得一张【杀】'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(picked, '1');
  });

  testWidgets('390×844 技能转化浮层：多列自动退化为单列、不溢出', (tester) async {
    _usePortraitPhone(tester);
    int? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: SkillConversionOverlay(
              title: '滔乱',
              options: const [
                '殺',
                '雷殺',
                '火殺',
                '閃',
                '桃',
                '酒',
                '無懈可擊',
                '決鬥',
                '過河拆橋',
                '順手牽羊',
              ],
              selectedIndex: 0,
              columns: 3,
              width: 660,
              onCancel: () {},
              onSelect: (int i) => selected = i,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(SkillConversionOverlay)).width,
      lessThanOrEqualTo(370.5),
    );
    await tester.tap(find.text('雷殺'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(selected, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('360×740 最窄手机：登录页与战局均无溢出', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ThreeKingdomApp());
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull);
    expect(find.text('登录并进入'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        builder: (BuildContext context, Widget? child) => Stack(
          children: [
            child ?? const SizedBox.shrink(),
            const GlobalOverlayLayer(),
          ],
        ),
        home: const GameRoomScreen(playerId: 'p1', playerName: '测试员'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull);
    final Rect hand = tester.getRect(find.byType(HandCardArea));
    expect(hand.width, greaterThan(80));
    expect(hand.right, lessThanOrEqualTo(360.5));
    expect(hand.bottom, lessThanOrEqualTo(740.5));
  });

  testWidgets('390×844 大厅：底部导航与页面切换无溢出', (tester) async {
    _usePortraitPhone(tester);
    await tester.pumpWidget(
      const MaterialApp(
        home: LobbyScreen(playerId: 'TEST', playerName: '测试玩家'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);

    // 手机端保留完整功能入口（底部 4 个标签 + 顶栏问题反馈/设置/管理员入口）。
    expect(find.text('对战大厅'), findsWidgets);
    expect(find.text('武将图鉴'), findsWidgets);
    expect(find.byTooltip('问题反馈'), findsOneWidget);
    expect(find.byTooltip('设置'), findsOneWidget);

    await tester.tap(find.text('个人信息').last);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('账号与设置'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 清掉进大厅后的静默检查与在线轮询定时器。
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
