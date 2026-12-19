import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/views/components/global_overlay.dart';

/// 浮层「秒开」量化：push 到第一帧绘制完成的耗时必须远低于 100ms 的目标。
///
/// 这里测量的是纯 UI 路径（不含真实 GPU 上屏），能捕捉到的回归包括：
/// - 打开瞬间做同步 IO / 同步枚举设备 / 同步读大文件；
/// - 浮层内部引入 IntrinsicHeight / 嵌套滚动导致的多遍布局；
/// - push 时同步触发音频设备初始化。
void main() {
  testWidgets('设置类浮层 push 到首帧 < 100ms', (tester) async {
    final overlays = GlobalOverlays.isolated();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GlobalOverlayLayer(controller: overlays),
        ),
      ),
    );

    final sw = Stopwatch()..start();
    overlays.push<void>(
      (_) => OverlayShell(
        title: '设置',
        subtitle: '音效 · 音乐 · 动画 · 界面',
        width: 580,
        height: 620,
        child: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('游戏音效'),
              Text('背景音乐'),
              Text('动画速度'),
              Text('界面缩放'),
              Text('手牌自动排序'),
            ],
          ),
        ),
        actions: [OverlayButton(label: '关闭', onTap: () {})],
      ),
      name: 'settings',
    );
    await tester.pump();
    sw.stop();

    expect(overlays.depth, 1);
    expect(find.text('设置'), findsOneWidget);
    // 断言用宽松阈值（CI 机器抖动），实测值打印在失败信息里
    expect(sw.elapsedMilliseconds, lessThan(100),
        reason: '浮层首帧耗时 ${sw.elapsedMilliseconds}ms');

    overlays.clearAll();
  });

  testWidgets('同名浮层防重：连续两次 push 只保留一层', (tester) async {
    final overlays = GlobalOverlays.isolated();
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: GlobalOverlayLayer(controller: overlays))),
    );

    overlays.push<void>(
        (_) => const OverlayShell(
            title: '确认', child: SizedBox.shrink(), actions: []),
        name: 'confirm:x');
    overlays.push<void>(
        (_) => const OverlayShell(
            title: '确认', child: SizedBox.shrink(), actions: []),
        name: 'confirm:x');
    await tester.pump();

    expect(overlays.depth, 1);
    overlays.clearAll();
  });

  testWidgets('关闭浮层后不残留任何 layer', (tester) async {    final overlays = GlobalOverlays.isolated();
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: GlobalOverlayLayer(controller: overlays))),
    );

    overlays.push<void>(
        (_) => const OverlayShell(
            title: '甲', child: SizedBox.shrink(), actions: []),
        name: 'a');
    await tester.pump();
    expect(find.text('甲'), findsOneWidget);

    overlays.pop<void>();
    await tester.pump();
    await tester.pump();
    expect(find.text('甲'), findsNothing);
    expect(overlays.isEmpty, isTrue);
  });

  testWidgets('popAllExcept 只清理过期浮层，保留 judge / settings', (tester) async {
    final overlays = GlobalOverlays.isolated();
    await tester.pumpWidget(
      MaterialApp(
          home: Scaffold(body: GlobalOverlayLayer(controller: overlays))),
    );

    overlays.push<void>(
        (_) => const OverlayShell(
            title: '判定', child: SizedBox.shrink(), actions: []),
        name: 'judge');
    overlays.push<void>(
        (_) => const OverlayShell(
            title: '设置', child: SizedBox.shrink(), actions: []),
        name: 'settings');
    overlays.push<void>(
        (_) => const OverlayShell(
            title: '旧选项', child: SizedBox.shrink(), actions: []),
        name: 'choice:清正');
    overlays.push<void>(
        (_) => const OverlayShell(
            title: '旧选牌', child: SizedBox.shrink(), actions: []),
        name: 'show:hand');
    await tester.pump();
    expect(overlays.depth, 4);

    final removed = overlays.popAllExcept(const <String>['judge', 'settings']);
    await tester.pump();

    expect(removed, 2);
    expect(overlays.depth, 2);
    expect(overlays.topName, 'settings');
  });

  testWidgets('popAllExcept 支持前缀保留（choice 保住 choice:x）', (tester) async {
    final overlays = GlobalOverlays.isolated();
    await tester.pumpWidget(
      MaterialApp(
          home: Scaffold(body: GlobalOverlayLayer(controller: overlays))),
    );
    overlays.push<void>(
        (_) => const OverlayShell(
            title: 'A', child: SizedBox.shrink(), actions: []),
        name: 'choice:甲');
    overlays.push<void>(
        (_) => const OverlayShell(
            title: 'B', child: SizedBox.shrink(), actions: []),
        name: 'mark:detail');
    await tester.pump();

    final removed = overlays.popAllExcept(const <String>['choice']);
    expect(removed, 1);
    expect(overlays.depth, 1);
    expect(overlays.topName, 'choice:甲');
  });
}
