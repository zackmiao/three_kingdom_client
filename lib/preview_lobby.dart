// 静态预览入口（大厅/模式选择）：不连服务端也能看界面。
// 运行： flutter run -d windows -t lib/preview_lobby.dart
import 'package:flutter/material.dart';

import 'views/components/global_overlay.dart';
import 'views/lobby_screen.dart';

void main() {
  runApp(const _PreviewApp());
}

class _PreviewApp extends StatelessWidget {
  const _PreviewApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lobby Preview',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      // 与正式入口一致：把全局浮层挂在 App 根节点，预览里设置/更新弹窗同样可用。
      builder: (context, child) => Stack(
        children: [
          child ?? const SizedBox.shrink(),
          const GlobalOverlayLayer(),
        ],
      ),
      home: const _LobbyPreview(),
    );
  }
}

class _LobbyPreview extends StatelessWidget {
  const _LobbyPreview();

  @override
  Widget build(BuildContext context) {
    return const LobbyScreen(playerId: 'PREVIEW', playerName: '预览玩家');
  }
}
