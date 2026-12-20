// 手机横屏适配回归测试（Android / 20:9 刘海拔孔屏 / 超矮横屏）。
// 验证：ScaledStage 等比舞台 + SafeArea + 悬浮胶囊触控热区后，
// 战局界面与核心浮层在手机逻辑尺寸下都不出现 RenderFlex 溢出 / 异常。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/models/card_model.dart';
import 'package:three_kingdom_client/views/components/ancient_choice_overlay.dart';
import 'package:three_kingdom_client/views/components/card_face.dart';
import 'package:three_kingdom_client/views/components/global_overlay.dart';
import 'package:three_kingdom_client/views/components/hand_card_area.dart';
import 'package:three_kingdom_client/views/components/table_seat_card.dart';
import 'package:three_kingdom_client/views/game_room_screen.dart';

/// 以「物理像素 + DPR」模拟真机屏幕，逻辑尺寸 = physical / dpr。
Future<void> _pumpPhone(
  WidgetTester tester, {
  required Size physical,
  required double dpr,
}) async {
  final Size logical = physical / dpr;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.binding.setSurfaceSize(null);
  });
  tester.view.devicePixelRatio = dpr;
  tester.view.physicalSize = physical;
  await tester.binding.setSurfaceSize(logical);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => Stack(
        children: [
          child ?? const SizedBox.shrink(),
          const GlobalOverlayLayer(),
        ],
      ),
      home: const GameRoomScreen(playerId: 'p1', playerName: '测试员'),
    ),
  );
  await tester.pump(const Duration(milliseconds: 120));
}

void main() {
  testWidgets('20:9 刘海屏 2400x1080@2.75 战局界面无溢出', (tester) async {
    await _pumpPhone(tester, physical: const Size(2400, 1080), dpr: 2.75);
    expect(tester.takeException(), isNull);

    final Size screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    final Rect hand = tester.getRect(find.byType(HandCardArea));
    expect(hand.width, greaterThan(60));
    expect(hand.bottom, lessThanOrEqualTo(screen.height + 0.5));

    // 右下角主视角将卡必须完整落在屏幕内（不被刘海/导航条裁掉）
    final mine = tester
        .widgetList<TableSeatCard>(find.byType(TableSeatCard))
        .where((c) => c.isMe)
        .toList();
    expect(mine.length, 1);
    final Rect me = tester.getRect(find.byWidget(mine.first));
    expect(me.width, greaterThan(20));
    expect(me.right, lessThanOrEqualTo(screen.width + 0.5));
    expect(me.bottom, lessThanOrEqualTo(screen.height + 0.5));
    expect(me.top, greaterThanOrEqualTo(-0.5));
  });

  testWidgets('21:9 720x312dp 超矮横屏 + 浮层确认框无溢出', (tester) async {
    await _pumpPhone(tester, physical: const Size(2160, 936), dpr: 3.0);
    expect(tester.takeException(), isNull);
    expect(find.byType(HandCardArea), findsOneWidget);

    // 短屏（逻辑高 312）下通用确认框（OverlayShell）必须完整可点，不溢出不裁切
    bool? answer;
    GlobalOverlays.instance
        .confirm(title: '退出对局', message: '确定要退出当前对局吗？')
        .then((v) => answer = v);
    await tester.pump(const Duration(milliseconds: 260));
    expect(tester.takeException(), isNull);
    expect(find.text('确定'), findsOneWidget);
    await tester.tap(find.text('确定'));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 300));
    expect(answer, isTrue);
  });

  testWidgets('21:9 短屏 + 古风选项浮层（AncientChoiceOverlay）无溢出', (tester) async {
    await _pumpPhone(tester, physical: const Size(2160, 936), dpr: 3.0);
    expect(tester.takeException(), isNull);

    String? picked;
    GlobalOverlays.instance
        .choose(
          title: '奇正相生',
          twoColumn: true,
          options: const [
            AncientChoiceOption(key: '0', label: '奇兵', subtitle: '未打出杀则受到伤害'),
            AncientChoiceOption(key: '1', label: '正兵', subtitle: '未打出闪则获得一张牌'),
          ],
        )
        .then((v) => picked = v);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.text('奇兵'), findsOneWidget);
    await tester.tap(find.text('奇兵'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(picked, '0');
  });

  testWidgets('手机窄宽下手牌 10 张：自适应重叠、不溢出、横向理牌可用', (tester) async {
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.binding.setSurfaceSize(null);
    });
    tester.view.devicePixelRatio = 2.0;
    tester.view.physicalSize = const Size(1600, 720);
    await tester.binding.setSurfaceSize(const Size(800, 360));
    final List<CardModel> cards = [
      for (int i = 0; i < 10; i++)
        CardModel(
          index: i,
          typeKey: i % 2 == 0 ? 'SHA' : 'SHAN',
          suitKey: 'SPADE',
          points: '7',
          cardId: 300 + i,
          name: i % 2 == 0 ? '杀' : '闪',
        ),
    ];
    List<int>? reordered;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: 640,
              height: 240,
              child: HandCardArea(
                handCards: cards,
                selectedIndices: const {},
                onCardTap: (_) {},
                onReorderCards: (ids) => reordered = ids,
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(CardFace), findsNWidgets(10));

    // 横向拖动第一张（杀）→ 覆盖到第三张位置，不应连出 at? 不触发出牌点击
    final TestGesture drag = await tester.startGesture(
      tester.getCenter(find.byType(CardFace).first),
    );
    await drag.moveBy(const Offset(30, 0));
    await drag.moveBy(const Offset(100, 0));
    await drag.up();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(reordered, isNotNull);
    expect(reordered!.length, 10);
  });
}
