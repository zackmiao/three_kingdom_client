import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/views/components/ancient_choice_overlay.dart';
import 'package:three_kingdom_client/views/components/global_overlay.dart';

/// 浮层栈回归测试：验证「全局唯一浮层入口」的栈语义、返回值语义，
/// 以及最关键的架构约束——打开/关闭浮层不会重建底层牌桌树。
///
/// 说明：GlobalOverlays.pop() 的通知刻意延迟到下一帧（避免桌面端在指针回调里
/// 同步销毁 MouseRegion 触发断言），所以每次 pop 之后要 pump 两帧：
/// 第一帧跑 post-frame 回调把 ListenableBuilder 标脏，第二帧完成重建。
class _Tracked<T> {
  T? value;
  bool done = false;
}

void main() {
  late GlobalOverlays overlays;

  setUp(() => overlays = GlobalOverlays.isolated());
  tearDown(() {
    overlays.clearAll();
    overlays.dispose();
  });

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  /// 模拟 GameRoomScreen 的顶层结构：底层「牌桌」+ 顶层浮层。
  /// onBoardBuild 用来证明底层没有跟着浮层一起 rebuild。
  Widget harness({VoidCallback? onBoardBuild}) {
    return MaterialApp(
      home: Scaffold(
        body: Stack(
          children: <Widget>[
            Positioned.fill(
              child: Builder(builder: (BuildContext ctx) {
                onBoardBuild?.call();
                return const ColoredBox(color: Color(0xFF101010));
              }),
            ),
            Positioned.fill(child: GlobalOverlayLayer(controller: overlays)),
          ],
        ),
      ),
    );
  }

  /// 收集 Future 结果（testWidgets 里直接 await 可能挂住，改成轮询断言）。
  _Tracked<T> track<T>(Future<T> future) {
    final _Tracked<T> t = _Tracked<T>();
    future.then((T v) {
      t.value = v;
      t.done = true;
    });
    return t;
  }

  testWidgets('push 压栈 / pop 出栈并回传结果，且不重建底层', (WidgetTester tester) async {
    int boardBuilds = 0;
    await tester.pumpWidget(harness(onBoardBuild: () => boardBuilds++));
    final int baseBuilds = boardBuilds;

    final Future<String?> future = overlays.push<String>(
      (BuildContext ctx) => const Center(child: Text('第一层内容')),
      name: 'test:first',
    );
    await tester.pump();

    expect(find.text('第一层内容'), findsOneWidget);
    expect(overlays.depth, 1);
    expect(overlays.topName, 'test:first');
    // 底层牌桌在浮层打开期间没有收到任何 rebuild
    expect(boardBuilds, baseBuilds);

    final _Tracked<String?> tracked = track<String?>(future);
    overlays.pop<String>('结果');
    await settle(tester);

    expect(tracked.done, true);
    expect(tracked.value, '结果');
    expect(find.text('第一层内容'), findsNothing);
    expect(overlays.isEmpty, isTrue);
    // 关闭浮层同样不重建底层
    expect(boardBuilds, baseBuilds);
  });

  testWidgets('多层浮层：后进先出，pop 只关栈顶', (WidgetTester tester) async {
    await tester.pumpWidget(harness());

    overlays.push<void>((_) => const Center(child: Text('底层')), name: 'a');
    overlays.push<void>((_) => const Center(child: Text('顶层')), name: 'b');
    await tester.pump();

    expect(overlays.depth, 2);
    expect(find.text('顶层'), findsOneWidget);
    expect(find.text('底层'), findsOneWidget);

    overlays.pop<void>();
    await settle(tester);

    expect(find.text('顶层'), findsNothing);
    expect(find.text('底层'), findsOneWidget);
    expect(overlays.topName, 'a');
  });

  testWidgets('confirm：点确认返回 true 并关闭浮层', (WidgetTester tester) async {
    await tester.pumpWidget(harness());

    final Future<bool?> future = overlays.confirm(
      title: '退出对局',
      message: '退出后将离开房间并返回大厅。',
      confirmText: '退出',
      cancelText: '再想想',
      danger: true,
    );
    final _Tracked<bool?> tracked = track<bool?>(future);
    await settle(tester);

    expect(find.text('退出'), findsOneWidget);
    expect(find.text('再想想'), findsOneWidget);

    await tester.tap(find.text('退出'));
    await settle(tester);

    expect(tracked.done, true);
    expect(tracked.value, isTrue);
    expect(overlays.isEmpty, isTrue);
  });

  testWidgets('confirm：点取消返回 false', (WidgetTester tester) async {
    await tester.pumpWidget(harness());

    final Future<bool?> future = overlays.confirm(
      title: '确认出牌',
      message: '确定要打出这张牌吗？',
      confirmText: '出牌',
      cancelText: '再想想',
    );
    final _Tracked<bool?> tracked = track<bool?>(future);
    await settle(tester);

    await tester.tap(find.text('再想想'));
    await settle(tester);

    expect(tracked.done, true);
    expect(tracked.value, isFalse);
  });

  testWidgets('choose：点选项返回对应 key', (WidgetTester tester) async {
    await tester.pumpWidget(harness());

    final Future<String?> future = overlays.choose(
      title: '选择花色',
      hint: '清正 · 弃置一种花色',
      options: const <AncientChoiceOption>[
        AncientChoiceOption(key: 'SPADE', label: '黑桃 ♠'),
        AncientChoiceOption(key: 'HEART', label: '红桃 ♥'),
      ],
    );
    final _Tracked<String?> tracked = track<String?>(future);
    await settle(tester);

    expect(find.text('红桃 ♥'), findsOneWidget);
    await tester.tap(find.text('红桃 ♥'));
    await settle(tester);

    expect(tracked.done, true);
    expect(tracked.value, 'HEART');
    expect(overlays.isEmpty, isTrue);
  });

  testWidgets('clearAll：未完成的 Future 一律返回 null', (WidgetTester tester) async {
    await tester.pumpWidget(harness());

    final _Tracked<String?> a =
        track<String?>(overlays.push<String>((_) => const Text('A')));
    final _Tracked<bool?> b =
        track<bool?>(overlays.confirm(title: 'T', message: 'M'));
    await settle(tester);
    expect(overlays.depth, 2);

    overlays.clearAll();
    await settle(tester);

    expect(a.done, true);
    expect(a.value, isNull);
    expect(b.done, true);
    expect(b.value, isNull);
    expect(overlays.isEmpty, isTrue);
    expect(find.text('A'), findsNothing);
  });

  testWidgets('popIfTop：只关栈顶，id 不匹配时不动', (WidgetTester tester) async {
    await tester.pumpWidget(harness());

    overlays.push<void>((_) => const Text('底'), name: 'bottom');
    await tester.pump();
    final int bottomId = overlays.entries.last.id;

    overlays.push<void>((_) => const Text('顶'), name: 'top');
    await tester.pump();

    // 栈顶不是 bottom，popIfTop 必须拒绝
    overlays.popIfTop(bottomId);
    await settle(tester);
    expect(overlays.depth, 2);

    overlays.popIfTop(overlays.entries.last.id);
    await settle(tester);
    expect(overlays.depth, 1);
    expect(overlays.topName, 'bottom');
  });

  testWidgets('空栈时 GlobalOverlayLayer 渲染不抛异常', (WidgetTester tester) async {
    await tester.pumpWidget(harness());
    expect(overlays.isEmpty, isTrue);
    expect(tester.takeException(), isNull);
  });
}
