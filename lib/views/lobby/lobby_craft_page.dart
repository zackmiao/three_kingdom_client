part of '../lobby_screen.dart';

/// 制作武将页：仅入口与古风占位，不实现积木式编辑器逻辑。
extension _LobbyCraftPage on _LobbyScreenState {
  Widget _buildCraftPage() {
    return LayoutBuilder(
      builder: (context, box) {
        final double pad = box.maxWidth < 620 ? 16 : 28;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(pad, 24, pad, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: _LobbyPanel(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 42),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: <Color>[Color(0xFF6A4B12), Color(0xFF2A1D07)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(color: _kLobbyGold, width: 1.3),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(color: Color(0x55D4AF37), blurRadius: 18),
                        ],
                      ),
                      child: const Icon(
                        Icons.auto_awesome,
                        size: 30,
                        color: Color(0xFFFFE9A8),
                      ),
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      '敬请期待',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFFF5E6BE),
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      '可视化积木式自制武将编辑器筹备中',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _kLobbyMuted, fontSize: 12.5, height: 1.5),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      height: 1,
                      width: 180,
                      color: const Color(0x33D4AF37),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      '未来将支持拖拽技能积木、自定义体力与势力、一键同步到局域网房间。\n'
                      '当前版本暂不提供编辑功能，武将图鉴与对局中已实装的武将均可正常使用。',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0x88A2947A), fontSize: 11, height: 1.7),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
