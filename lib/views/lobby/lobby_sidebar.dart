part of '../lobby_screen.dart';

/// 左侧常驻导航边栏：品牌徽章 + 4 项导航 + 底部登录玩家迷你名片。
///
/// 边栏只在 [_tab] 变化时刷新导航选中态，玩家名片单独监听账号 revision，
/// 因此切换标签时边栏其余部分完全不动。
class _LobbySidebar extends StatelessWidget {
  const _LobbySidebar({
    required this.tab,
    required this.onSelect,
    required this.fallbackName,
    required this.online,
    required this.width,
    required this.onAdmin,
    required this.adminOpen,
    required this.onFeedback,
  });

  final ValueListenable<int> tab;
  final ValueChanged<int> onSelect;
  final String fallbackName;
  final ValueListenable<bool> online;
  final double width;

  /// 点击【管理员面板】（未认证时弹口令框，认证后展开面板）。
  final VoidCallback onAdmin;

  /// 管理面板当前是否展开（用于选中态）。
  final bool adminOpen;

  /// 点击【问题反馈】（入口位于「制作武将」正下方），打开反馈面板。
  final VoidCallback onFeedback;

  static const List<_LobbyNavData> _items = <_LobbyNavData>[
    _LobbyNavData('对战大厅', Icons.sports_esports_outlined),
    _LobbyNavData('武将图鉴', Icons.menu_book_outlined),
    _LobbyNavData('个人信息', Icons.person_outline),
    _LobbyNavData('制作武将', Icons.handyman_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      decoration: const BoxDecoration(
        color: Color(0xE60C0906),
        border: Border(right: BorderSide(color: _kLobbyGoldLine)),
      ),
      child: Column(
        children: [
          _brand(),
          const SizedBox(height: 4),
          Expanded(
            child: ValueListenableBuilder<int>(
              valueListenable: tab,
              builder: (context, selected, _) {
                return ListView(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  children: [
                    for (int i = 0; i < _items.length; i++)
                      _LobbyNavItem(
                        data: _items[i],
                        selected: selected == i,
                        onTap: () => onSelect(i),
                      ),
                    // 问题反馈入口：紧跟在「制作武将」正下方（不影响 _tab 选中态）
                    _LobbyNavItem(
                      data: const _LobbyNavData('问题反馈', Icons.feedback_outlined),
                      selected: false,
                      onTap: onFeedback,
                    ),
                    Container(
                      height: 1,
                      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      color: const Color(0x22D4AF37),
                    ),
                    // 管理员入口：未认证时带小锁，认证后显示金色「管理员」徽章
                    AnimatedBuilder(
                      animation: AdminConfigStore.instance,
                      builder: (context, _) {
                        final bool admin = AdminConfigStore.instance.isAdmin;
                        return _LobbyNavItem(
                          data: const _LobbyNavData('管理员面板', Icons.admin_panel_settings_outlined),
                          selected: adminOpen,
                          onTap: onAdmin,
                          trailing: admin
                              ? Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: <Color>[Color(0xFFFFF3C4), Color(0xFFD4AF37)],
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: const Color(0xFF8A6A12), width: 0.8),
                                  ),
                                  child: const Text(
                                    '管理员',
                                    style: TextStyle(
                                      color: Color(0xFF1C1408),
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                )
                              : const Icon(Icons.lock_outline, size: 13, color: _kLobbyMuted),
                        );
                      },
                    ),
                  ],
                );
              },
            ),
          ),
          _playerCard(),
        ],
      ),
    );
  }

  Widget _brand() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 18, 12, 8),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: <Color>[Color(0xFF6A4B12), Color(0xFF2A1D07)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(color: _kLobbyGold, width: 1.2),
              boxShadow: const <BoxShadow>[
                BoxShadow(color: Color(0x55D4AF37), blurRadius: 10),
              ],
            ),
            child: const Text(
              '杀',
              style: TextStyle(
                color: Color(0xFFFFE9A8),
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '三国杀',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Color(0xFFF5E6BE),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2.4,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'LAN · 局域网对战',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Color(0x99A2947A), fontSize: 9.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _playerCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 14),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0x22D4AF37))),
      ),
      child: ValueListenableBuilder<int>(
        valueListenable: Account.instance.revision,
        builder: (context, _, __) {
          final acc = Account.instance;
          final String name = acc.loggedIn ? acc.name! : fallbackName;
          return Row(
            children: [
              _LobbyAvatar(name: name, bytes: acc.avatar, size: 34),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name.isEmpty ? '未登录' : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _kLobbyText,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    ValueListenableBuilder<bool>(
                      valueListenable: online,
                      builder: (context, on, _) {
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: on
                                    ? const Color(0xFF4CD964)
                                    : const Color(0xFFC0392B),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              on ? '在线' : '离线',
                              style: TextStyle(
                                color: on
                                    ? const Color(0xAA7BD88F)
                                    : const Color(0xAAE07A6A),
                                fontSize: 10,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LobbyNavData {
  const _LobbyNavData(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// 单个导航项：选中态金色高亮竖条 + 微亮底，悬停微亮。
class _LobbyNavItem extends StatefulWidget {
  const _LobbyNavItem({
    required this.data,
    required this.selected,
    required this.onTap,
    this.trailing,
  });

  final _LobbyNavData data;
  final bool selected;
  final VoidCallback onTap;

  /// 右侧附加徽章/小锁（管理员入口用）。
  final Widget? trailing;

  @override
  State<_LobbyNavItem> createState() => _LobbyNavItemState();
}

class _LobbyNavItemState extends State<_LobbyNavItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final bool sel = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 44,
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: sel
                ? const Color(0x2ED4AF37)
                : (_hover ? const Color(0x14D4AF37) : Colors.transparent),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: sel ? const Color(0x66D4AF37) : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                width: 3,
                height: sel ? 22 : 0,
                decoration: BoxDecoration(
                  color: _kLobbyGold,
                  borderRadius: BorderRadius.circular(2),
                  boxShadow: sel
                      ? const <BoxShadow>[
                          BoxShadow(color: Color(0x99D4AF37), blurRadius: 6),
                        ]
                      : null,
                ),
              ),
              const SizedBox(width: 11),
              Icon(
                widget.data.icon,
                size: 18,
                color: sel
                    ? _kLobbyGold
                    : (_hover ? _kLobbyText : _kLobbyMuted),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.data.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: sel
                        ? const Color(0xFFFFE9A8)
                        : (_hover ? _kLobbyText : _kLobbyMuted),
                    fontSize: 13,
                    fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              if (widget.trailing != null) ...[
                const SizedBox(width: 4),
                widget.trailing!,
              ],
              const SizedBox(width: 6),
            ],
          ),
        ),
      ),
    );
  }
}
