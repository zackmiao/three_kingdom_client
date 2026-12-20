import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/views/lobby_screen.dart';

/// 大厅外壳冒烟测试：左侧边栏 + 右侧内容区，窄屏与宽屏都不应溢出。
void main() {
  Future<void> pumpLobby(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: LobbyScreen(playerId: 'TEST', playerName: '测试玩家'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('宽屏 1280x800：四个导航项与模式卡片正常渲染', (tester) async {
    await pumpLobby(tester, const Size(1280, 800));

    expect(find.text('对战大厅'), findsWidgets);
    expect(find.text('身份场'), findsWidgets);
    expect(find.text('2v2 排位'), findsWidgets);
    expect(find.text('斗地主'), findsWidgets);
    expect(find.text('创建房间'), findsWidgets);
    expect(find.text('加入已有房间'), findsOneWidget);
    expect(find.text('房间列表'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 让进大厅 500ms 后的静默更新检查触发完毕（测试环境下 HTTP 被 mock 立即返回），
    // 否则测试结束时仍有一个未完成的定时器。
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('窄屏 760x600：切换导航页不报错、不溢出', (tester) async {
    await pumpLobby(tester, const Size(760, 600));

    // 个人信息页
    await tester.tap(find.text('个人信息'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('战绩统计'), findsOneWidget);
    expect(find.text('账号与设置'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 制作武将占位页
    await tester.tap(find.text('制作武将'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('敬请期待'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 武将图鉴页（无服务端数据时显示空态，不应抛异常）
    await tester.tap(find.text('武将图鉴'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);

    // 切回大厅
    await tester.tap(find.text('对战大厅').last);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('选择玩法'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('极窄屏 600x520：窗口缩放不溢出', (tester) async {
    await pumpLobby(tester, const Size(600, 520));
    expect(tester.takeException(), isNull);

    // 缩放到更窄，模拟拖拽窗口
    tester.view.physicalSize = const Size(520, 480);
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('个人信息'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('账号与设置'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
