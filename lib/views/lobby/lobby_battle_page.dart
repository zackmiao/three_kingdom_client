part of '../lobby_screen.dart';

/// 对战大厅页：模式卡片 / 创建房间 / 加入房间 / 房间列表。
extension _LobbyBattlePage on _LobbyScreenState {
  Widget _buildBattlePage() {
    return LayoutBuilder(
      builder: (context, box) {
        final bool wide = box.maxWidth >= 1060;
        final double pad = box.maxWidth < 620 ? 16 : 28;
        final Widget left = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _modeSection(),
            const SizedBox(height: 16),
            _createSection(),
          ],
        );
        final Widget right = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _joinSection(),
            const SizedBox(height: 16),
            _roomListSection(),
          ],
        );
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(pad, 24, pad, 28),
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 11, child: left),
                    const SizedBox(width: 20),
                    Expanded(flex: 10, child: right),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    left,
                    const SizedBox(height: 16),
                    right,
                  ],
                ),
        );
      },
    );
  }

  Widget _modeSection() {
    return _LobbyPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _LobbySectionTitle(
            '选择玩法',
            trailing: Text(
              '${_curMode.seatLabel} · 当前 ${_curMode.title}',
              style: const TextStyle(color: _kLobbyMuted, fontSize: 10.5),
            ),
          ),
          LayoutBuilder(
            builder: (context, box) {
              const double gap = 12;
              final int cols = box.maxWidth >= 520 ? 2 : 1;
              final double w = (box.maxWidth - gap * (cols - 1)) / cols;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final m in _visibleModes)
                    SizedBox(
                      width: w,
                      child: _ModeCard(
                        info: m,
                        selected: m.key == _mode,
                        onTap: () => _pickMode(m.key),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _createSection() {
    final bool identity = _mode == 'IDENTITY';
    return _LobbyPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _LobbySectionTitle(
            '创建房间',
            trailing: Text(
              _curMode.title,
              style: const TextStyle(color: _kLobbyMuted, fontSize: 10.5),
            ),
          ),
          TextField(
            controller: _roomNameController,
            style: const TextStyle(color: _kLobbyText, fontSize: 13),
            decoration: _lobbyFieldDecoration('房间名称'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _maxPlayersController,
                  enabled: identity,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: _kLobbyText, fontSize: 13),
                  decoration: _lobbyFieldDecoration(
                    identity ? '人数（2~8）' : '人数（由玩法固定）',
                    dense: true,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 4,
                child: TextField(
                  controller: _roomIdController,
                  style: const TextStyle(color: _kLobbyText, fontSize: 13),
                  decoration: _lobbyFieldDecoration('房间号（留空自动分配）', dense: true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            identity
                ? '身份场支持 2~8 人，主公随机产生。'
                : '${_curMode.title}固定 ${_curMode.seatLabel}，人数无需调整。',
            style: const TextStyle(color: _kLobbyMuted, fontSize: 10.5, height: 1.4),
          ),
          const SizedBox(height: 14),
          _LobbyButton(
            label: _busy ? '创建中…' : '创建房间',
            icon: Icons.add_box_outlined,
            onTap: _busy ? null : _createRoom,
            expand: true,
          ),
        ],
      ),
    );
  }

  Widget _joinSection() {
    return _LobbyPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _LobbySectionTitle('加入已有房间'),
          TextField(
            controller: _joinRoomIdController,
            style: const TextStyle(color: _kLobbyText, fontSize: 13),
            onSubmitted: (_) => _joinRoom(),
            decoration: _lobbyFieldDecoration('输入房间号（留空自动匹配）'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _LobbyButton(
                  label: '加入房间',
                  icon: Icons.login,
                  onTap: _busy ? null : () => _joinRoom(),
                  expand: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _LobbyButton(
                  label: '快速加入',
                  icon: Icons.bolt_outlined,
                  primary: false,
                  onTap: _busy ? null : () => _joinRoom(''),
                  expand: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _roomListSection() {
    final int total = _rooms.length;
    return _LobbyPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _LobbySectionTitle(
            '房间列表',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '共 $total 个房间',
                  style: const TextStyle(color: _kLobbyMuted, fontSize: 10.5),
                ),
                const SizedBox(width: 8),
                _LobbyIconButton(
                  icon: Icons.refresh,
                  tooltip: '刷新房间列表',
                  onTap: _refreshRooms,
                  size: 14,
                ),
              ],
            ),
          ),
          if (total == 0)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 26),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0x33000000),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0x22D4AF37)),
              ),
              child: const Text(
                '暂无房间，先创建一个吧',
                style: TextStyle(color: _kLobbyMuted, fontSize: 12),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: Material(
                type: MaterialType.transparency,
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  itemCount: total,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => _roomRow(_rooms[i]),
                ),
              ),
            ),
          if (_status.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              _status,
              style: const TextStyle(color: _kLobbyMuted, fontSize: 11, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }

  Widget _roomRow(_RoomInfo r) {
    final bool full = r.state == 'PLAYING' || r.players >= r.maxPlayers;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: const Color(0x4D000000),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x2ED4AF37)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0x1AD4AF37),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0x44D4AF37)),
            ),
            child: Text(
              r.id.length > 2 ? r.id.substring(0, 2) : r.id,
              maxLines: 1,
              style: const TextStyle(
                color: _kLobbyGold,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  r.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _kLobbyText,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${r.modeLabel} · ${r.players}/${r.maxPlayers} 人 · 房间号 ${r.id}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _kLobbyMuted, fontSize: 10),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (full)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0x33C0392B),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0x66C0392B)),
              ),
              child: const Text(
                '已满',
                style: TextStyle(color: Color(0xCCE3A29A), fontSize: 10.5),
              ),
            )
          else
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _busy ? null : () => _joinRoom(r.id),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0x33D4AF37),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0x88D4AF37)),
                  ),
                  child: const Text(
                    '加入',
                    style: TextStyle(
                      color: Color(0xFFFFE9A8),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 模式卡片：选中时金色高亮边框 + 勾，未选中暗金描边。
class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.info,
    required this.selected,
    required this.onTap,
  });

  final _ModeInfo info;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color c = info.color;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: selected
                  ? <Color>[
                      c.withValues(alpha: 0.30),
                      const Color(0xCC120E07),
                    ]
                  : const <Color>[Color(0xCC1A1409), Color(0xCC0E0B06)],
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? _kLobbyGold : const Color(0x33D4AF37),
              width: selected ? 1.5 : 1,
            ),
            boxShadow: selected
                ? const <BoxShadow>[BoxShadow(color: Color(0x44D4AF37), blurRadius: 16)]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: c.withValues(alpha: 0.45)),
                    ),
                    child: Icon(info.icon, size: 15, color: c),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      info.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _kLobbyText,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  if (selected)
                    const Icon(Icons.check_circle, size: 15, color: _kLobbyGold),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                info.desc,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _kLobbyMuted, fontSize: 10.5, height: 1.35),
              ),
              const SizedBox(height: 7),
              Text(
                info.seatLabel,
                style: TextStyle(color: c.withValues(alpha: 0.9), fontSize: 10),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
