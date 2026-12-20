part of '../lobby_screen.dart';

/// 右侧内容区顶部精简状态栏：页面标题 / 版本徽章 / 检查更新 / 设置 / 网络状态。
class _LobbyTopBar extends StatelessWidget {
  const _LobbyTopBar({
    required this.title,
    required this.checking,
    required this.onCheckUpdate,
    required this.onSettings,
    required this.online,
  });

  final String title;
  final bool checking;
  final VoidCallback? onCheckUpdate;
  final VoidCallback onSettings;
  final ValueListenable<bool> online;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      decoration: const BoxDecoration(
        color: Color(0x990A0705),
        border: Border(bottom: BorderSide(color: _kLobbyGoldLine)),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final bool compact = box.maxWidth < 700;
          return Row(
            children: [
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _kLobbyText,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2.2,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              _versionBadge(compact: compact),
              const Spacer(),
              _checkUpdateButton(compact: compact),
              const SizedBox(width: 10),
              _LobbyIconButton(
                icon: Icons.settings_outlined,
                tooltip: '设置',
                onTap: onSettings,
                size: 17,
              ),
              const SizedBox(width: 10),
              _onlinePill(),
            ],
          );
        },
      ),
    );
  }

  Widget _versionBadge({required bool compact}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 7 : 9, vertical: compact ? 3 : 4),
      decoration: BoxDecoration(
        color: const Color(0x1AD4AF37),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0x44D4AF37)),
      ),
      child: Text(
        AppConfig.displayVersion,
        style: TextStyle(
          color: const Color(0xFFD9C48A),
          fontSize: compact ? 9.5 : 10.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  /// 检查更新：窄宽度下只留图标（Tooltip 提示），避免顶栏拥挤。
  Widget _checkUpdateButton({required bool compact}) {
    final bool busy = checking;
    if (compact) {
      return Tooltip(
        message: '检查更新',
        waitDuration: const Duration(milliseconds: 350),
        child: MouseRegion(
          cursor: busy ? SystemMouseCursors.basic : SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: busy ? null : onCheckUpdate,
            child: Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0x14D4AF37),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: const Color(0x33D4AF37)),
              ),
              child: busy
                  ? const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.8,
                        color: _kLobbyGold,
                      ),
                    )
                  : const Icon(Icons.system_update_alt, size: 15, color: _kLobbyGold),
            ),
          ),
        ),
      );
    }
    return MouseRegion(
      cursor: busy ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: busy ? null : onCheckUpdate,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: const Color(0x14D4AF37),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: const Color(0x33D4AF37)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy)
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.8,
                    color: _kLobbyGold,
                  ),
                )
              else
                const Icon(Icons.system_update_alt, size: 14, color: _kLobbyGold),
              const SizedBox(width: 6),
              const Text(
                '检查更新',
                style: TextStyle(
                  color: _kLobbyText,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _onlinePill() {
    return ValueListenableBuilder<bool>(
      valueListenable: online,
      builder: (context, on, _) {
        return Tooltip(
          message: on ? '已连接服务器' : '未连接服务器',
          waitDuration: const Duration(milliseconds: 400),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0x66000000),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: on ? const Color(0x553CB371) : const Color(0x55C0392B),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: on ? const Color(0xFF4CD964) : const Color(0xFFC0392B),
                    boxShadow: on
                        ? const <BoxShadow>[
                            BoxShadow(color: Color(0x884CD964), blurRadius: 6),
                          ]
                        : null,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  on ? '已连接' : '未连接',
                  style: TextStyle(
                    color: on
                        ? const Color(0xCC9FE0A8)
                        : const Color(0xCCE3A29A),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
