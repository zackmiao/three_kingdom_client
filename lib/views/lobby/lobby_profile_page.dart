part of '../lobby_screen.dart';

/// 个人信息页：原 ProfileDialog 升级为右侧常驻页面。
extension _LobbyProfilePage on _LobbyScreenState {
  Widget _buildProfilePage() {
    return LayoutBuilder(
      builder: (context, box) {
        final double pad = box.maxWidth < 620 ? 16 : 28;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(pad, 24, pad, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: ValueListenableBuilder<int>(
                valueListenable: Account.instance.revision,
                builder: (context, _, __) {
                  final acc = Account.instance;
                  final String name = acc.loggedIn ? (acc.name ?? widget.playerName) : widget.playerName;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _profileHeader(acc, name, box.maxWidth),
                      const SizedBox(height: 16),
                      _profileStats(),
                      const SizedBox(height: 16),
                      _profileActions(acc),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _profileHeader(Account acc, String name, double maxWidth) {
    final bool narrow = maxWidth < 620;
    final Widget identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                name.isEmpty ? '未登录' : name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _kLobbyText,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                ),
              ),
            ),
            if (acc.beta) ...[
              const SizedBox(width: 9),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0x33D4AF37),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0x88D4AF37)),
                ),
                child: const Text(
                  '内测',
                  style: TextStyle(
                    color: Color(0xFFFFE9A8),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        _profileMetaRow('玩家 ID', widget.playerId),
        _profileMetaRow('账号', acc.loggedIn ? '已登录（${acc.name ?? ''}）' : '游客模式'),
        _profileMetaRow('测试模式', acc.beta ? '已开启' : '未开启'),
      ],
    );

    final Widget avatar = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _uploadingAvatar ? null : _uploadAvatar,
      child: Tooltip(
        message: '点击更换头像',
        waitDuration: const Duration(milliseconds: 400),
        child: Stack(
          children: [
            _LobbyAvatar(name: name, bytes: acc.avatar, size: 92),
            if (_uploadingAvatar)
              const Positioned.fill(
                child: ColoredBox(
                  color: Color(0x88000000),
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: _kLobbyGold),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    final Widget buttons = Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        _LobbyButton(
          label: '修改昵称',
          icon: Icons.edit_outlined,
          primary: false,
          height: 38,
          onTap: _editNickname,
        ),
        _LobbyButton(
          label: _uploadingAvatar ? '上传中…' : '更换头像',
          icon: Icons.photo_camera_outlined,
          primary: false,
          height: 38,
          onTap: _uploadingAvatar ? null : _uploadAvatar,
        ),
      ],
    );

    return _LobbyPanel(
      padding: const EdgeInsets.all(22),
      child: narrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    avatar,
                    const SizedBox(width: 16),
                    Expanded(child: identity),
                  ],
                ),
                const SizedBox(height: 16),
                buttons,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                avatar,
                const SizedBox(width: 20),
                Expanded(child: identity),
                const SizedBox(width: 12),
                buttons,
              ],
            ),
    );
  }

  Widget _profileMetaRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 62,
            child: Text(
              label,
              style: const TextStyle(color: _kLobbyMuted, fontSize: 11),
            ),
          ),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _kLobbyText, fontSize: 11.5),
            ),
          ),
        ],
      ),
    );
  }

  /// 战绩统计占位：服务端尚未下发对局统计，先如实显示「—」。
  Widget _profileStats() {
    const List<(String, String)> items = <(String, String)>[
      ('对局数', '—'),
      ('胜场', '—'),
      ('胜率', '—'),
    ];
    return _LobbyPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _LobbySectionTitle('战绩统计'),
          LayoutBuilder(
            builder: (context, box) {
              final bool narrow = box.maxWidth < 420;
              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int i = 0; i < items.length; i++) ...[
                      if (i > 0) const SizedBox(height: 8),
                      _statCard(items[i].$2, items[i].$1),
                    ],
                  ],
                );
              }
              return Row(
                children: [
                  for (int i = 0; i < items.length; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Expanded(child: _statCard(items[i].$2, items[i].$1)),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          const Text(
            '战绩统计正在接入，当前版本仅展示占位。',
            style: TextStyle(color: _kLobbyMuted, fontSize: 10.5),
          ),
        ],
      ),
    );
  }

  Widget _statCard(String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0x4D000000),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x22D4AF37)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFFFFE9A8),
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(color: _kLobbyMuted, fontSize: 10.5),
          ),
        ],
      ),
    );
  }

  Widget _profileActions(Account acc) {
    return _LobbyPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _LobbySectionTitle('账号与设置'),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _LobbyButton(
                label: '打开设置',
                icon: Icons.settings_outlined,
                primary: false,
                height: 38,
                onTap: () => SettingsDialog.show(context),
              ),
              if (acc.loggedIn)
                _LobbyButton(
                  label: '退出登录',
                  icon: Icons.logout,
                  primary: false,
                  height: 38,
                  onTap: _signOut,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            acc.loggedIn
                ? '退出登录后会清除本机保存的账号，下次启动回到登录页。'
                : '当前为游客模式，无需登录即可与局域网内的房间对战。',
            style: const TextStyle(color: _kLobbyMuted, fontSize: 10.5, height: 1.4),
          ),
        ],
      ),
    );
  }
}
