import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:three_kingdom_client/views/components/global_overlay.dart';

/// 回归：设置界面（Slider / Tooltip）红屏 "No Overlay widget found"。
///
/// 根因：GlobalOverlayLayer 挂在 MaterialApp.builder 里，位于 Navigator 自带
/// Overlay 之外；Slider 的拖动气泡 / Tooltip 走 OverlayPortal，向上找不到 Overlay。
/// 修复：GlobalOverlayLayer 内部自建一个轻量 Overlay 作为 OverlayPortal 的宿主。
void main() {
  Widget host(Widget home) {
    return MaterialApp(
      builder: (BuildContext context, Widget? child) {
        return Stack(
          children: <Widget>[
            child ?? const SizedBox.shrink(),
            const GlobalOverlayLayer(),
          ],
        );
      },
      home: home,
    );
  }

  testWidgets('全局浮层里放 Slider：没有 Overlay 祖先断言', (WidgetTester tester) async {
    await tester.pumpWidget(host(const Scaffold(body: Center(child: Text('大厅')))));

    // 模拟「设置面板」：OverlayShell 内一个 Slider。
    GlobalOverlays.instance.push<void>((BuildContext ctx) {
      return OverlayShell(
        title: '设置',
        subtitle: '音效 · 音乐 · 动画 · 界面',
        width: 580,
        height: 620,
        child: StatefulBuilder(
          builder: (BuildContext c, StateSetter setState) {
            double v = 0.6;
            return Column(
              children: <Widget>[
                Slider(
                  value: v,
                  onChanged: (double nv) => setState(() => v = nv),
                ),
                const Text('背景音乐'),
              ],
            );
          },
        ),
        actions: <Widget>[
          OverlayButton(label: '关闭', primary: true, onTap: () => GlobalOverlays.instance.pop<void>()),
        ],
      );
    }, name: 'settings');

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(tester.takeException(), isNull,
        reason: 'OverlayPortal（Slider/Tooltip）必须能在全局浮层里找到 Overlay');
    expect(find.text('设置'), findsOneWidget);
    expect(find.byType(Slider), findsOneWidget);

    // 拖动滑块不应抛异常（拖动中会弹出 OverlayPortal 气泡）。
    await tester.drag(find.byType(Slider), const Offset(60, 0));
    await tester.pump();
    expect(tester.takeException(), isNull);

    GlobalOverlays.instance.clearAll();
    await tester.pump();
    await tester.pump();
  });

  testWidgets('OverlayShell 有最小宽度：过窄的宽度会被抬到 kOverlayMinWidth', (WidgetTester tester) async {
    await tester.pumpWidget(host(
      const Scaffold(
        body: OverlayShell(
          title: '技能详情',
          width: 200,
          height: 240,
          child: Text('短文案'),
        ),
      ),
    ));
    await tester.pump();

    final SizedBox sized = tester.widget<SizedBox>(
      find
          .descendant(of: find.byType(OverlayShell), matching: find.byType(SizedBox))
          .first,
    );
    expect(sized.width, greaterThanOrEqualTo(kOverlayMinWidth - 0.01));
    expect(kOverlayMinWidth, greaterThanOrEqualTo(380));
    expect(tester.takeException(), isNull);
  });
}
