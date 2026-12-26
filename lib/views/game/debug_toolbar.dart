part of '../game_room_screen.dart';

/// 强力测试模式工具箱（`DebugToolbarOverlay`）。
///
/// 显示条件：本会话已通过管理员认证（`AdminConfigStore.isAdmin`）**且** 服务端
/// `testModeEnabled == true`；两者任一关闭时自动隐藏（不占位、不拦截点击）。
/// 平时是牌桌左边缘的一枚半透明小图标，点击展开轻量抽屉；抽屉里的每个按钮
/// 都直接向服务端发一条 `DEBUG_*` 指令（仅管理员 + 测试模式放行）：
///
/// | 指令 | data 格式 |
/// |---|---|
/// | DEBUG_GIVE_CARD | `playerId:cardType[:suit:points]` |
/// | DEBUG_DAMAGE | `playerId:amount[:NORMAL|FIRE|THUNDER]` |
/// | DEBUG_LOSE_HP | `playerId:amount` |
/// | DEBUG_RECOVER_HP | `playerId:amount` |
/// | DEBUG_SET_HP | `playerId:hp` |
/// | DEBUG_ADD_ARMOR | `playerId:amount`（负数为减少） |
/// | DEBUG_DRAW | `playerId:count` |
/// | DEBUG_TURN_OVER | `playerId` |
/// | DEBUG_ADD_MARK | `playerId:markName[:count]`（负数为减少） |
/// | DEBUG_SKIP_PHASE | `playerId[:PLAY|DRAW|BOTH]` |
/// | DEBUG_SET_HERO | `playerId:heroName` |
class DebugToolbarOverlay extends StatefulWidget {
  const DebugToolbarOverlay({super.key, required this.host});

  /// 宿主对局状态（私有类型，动态持有避免把 `_GameRoomScreenState` 暴露到公开 API）。
  final dynamic host;

  @override
  State<DebugToolbarOverlay> createState() => _DebugToolbarOverlayState();
}

class _DebugToolbarOverlayState extends State<DebugToolbarOverlay> {
  _GameRoomScreenState get _host => widget.host as _GameRoomScreenState;

  static const Color _gold = Color(0xFFD4AF37);
  static const Color _text = Color(0xFFF0E3C2);
  static const Color _muted = Color(0xFFA2947A);
  static const Color _bg = Color(0xF014100A);

  static const List<(String, String)> _cardTypes = <(String, String)>[
    ('SHA', '杀'),
    ('FIRE_SHA', '火杀'),
    ('THUNDER_SHA', '雷杀'),
    ('SHAN', '闪'),
    ('TAO', '桃'),
    ('JIU', '酒'),
    ('WU_XIE_KE_JI', '无懈可击'),
    ('HUO_GONG', '火攻'),
    ('SHUN_SHOU_QIAN_YANG', '顺手牵羊'),
    ('GUO_HE_CHAI_QIAO', '过河拆桥'),
    ('DUEL', '决斗'),
    ('NAN_MAN_RU_QIN', '南蛮入侵'),
    ('WAN_JIAN_QI_FA', '万箭齐发'),
    ('WU_ZHONG_SHENG_YOU', '无中生有'),
    ('LE_BU_SI_SHU', '乐不思蜀'),
    ('BING_LIANG_CUN_DUAN', '兵粮寸断'),
    ('SHAN_DIAN', '闪电'),
    ('TIE_SUO_LIAN_HUAN', '铁索连环'),
  ];
  static const List<(String, String)> _suits = <(String, String)>[
    ('SPADE', '♠ 黑桃'),
    ('HEART', '♥ 红桃'),
    ('CLUB', '♣ 梅花'),
    ('DIAMOND', '♦ 方片'),
  ];
  static const List<(String, String)> _natures = <(String, String)>[
    ('NORMAL', '普通'),
    ('FIRE', '火焰'),
    ('THUNDER', '雷电'),
  ];
  static const List<(int, String)> _pointItems = <(int, String)>[
    (1, 'A'), (2, '2'), (3, '3'), (4, '4'), (5, '5'), (6, '6'), (7, '7'),
    (8, '8'), (9, '9'), (10, '10'), (11, 'J'), (12, 'Q'), (13, 'K'),
  ];

  bool _open = false;
  String _targetId = '';
  String _cardType = 'SHA';
  String _suit = 'SPADE';
  int _points = 7;
  int _damage = 1;
  String _nature = 'NORMAL';
  int _hpValue = 1;
  int _markDelta = 1;
  final TextEditingController _markCtrl = TextEditingController(text: '道心');
  final TextEditingController _heroCtrl = TextEditingController();
  String _last = '';
  StreamSubscription<Packet>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = SocketService().packetStream.listen((Packet p) {
      if (p.command != Command.ADMIN_RESULT || !mounted) return;
      final String text = p.data.startsWith('OK|')
          ? p.data.substring(3)
          : (p.data.startsWith('FAIL|') ? '✗ ${p.data.substring(5)}' : p.data);
      setState(() => _last = text);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _markCtrl.dispose();
    _heroCtrl.dispose();
    super.dispose();
  }

  void _send(Command command, String data) {
    AdminService.instance.debug(command, data);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        AdminConfigStore.instance,
        _host._boardRev,
      ]),
      builder: (BuildContext context, Widget? _) {
        final AdminConfigStore store = AdminConfigStore.instance;
        // 仅管理员 + 测试模式开启 + 当前为「测试模式」房间时显示；
        // 普通身份场 / 2v2 / 斗地主即使管理员已认证也不挂载局内测试工具箱。
        if (!store.isAdmin || !store.testModeEnabled || _host._gameMode != 'TEST') {
          return const SizedBox.shrink();
        }
        if (!_open) return _collapsedIcon();
        return _panel();
      },
    );
  }

  Widget _collapsedIcon() {
    final double side = ScreenLayout.isPortraitMobile(context) ? 40 : 34;
    return Tooltip(
      message: '管理 · 测试工具箱（点击展开）',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _open = true),
        child: Container(
          width: side,
          height: side,
          decoration: BoxDecoration(
            color: const Color(0xCC0E0A06),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0x99D4AF37), width: 1.2),
            boxShadow: const <BoxShadow>[
              BoxShadow(color: Color(0x6600E676), blurRadius: 8),
            ],
          ),
          child: const Icon(Icons.bug_report_outlined, size: 19, color: Color(0xFF8FE3A5)),
        ),
      ),
    );
  }

  Widget _panel() {
    final _GameRoomScreenState host = _host;
    final List<(String, String)> targets = <(String, String)>[
      (
        host.widget.playerId,
        '我 · ${host._heroName.isEmpty ? host.widget.playerName : host._heroName}',
      ),
      for (final OpponentModel o in host._opponents)
        if (o.alive) (o.id, '${o.name} · ${o.hero}'),
    ];
    if (!targets.any(((String, String) t) => t.$1 == _targetId)) {
      _targetId = targets.first.$1;
    }
    final String pid = _targetId;

    return Container(
      width: 252,
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x99D4AF37), width: 1.1),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.bug_report_outlined, size: 15, color: Color(0xFF8FE3A5)),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  '测试工具箱',
                  style: TextStyle(color: _text, fontSize: 12.5, fontWeight: FontWeight.w800, letterSpacing: 1),
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _open = false),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.close, size: 15, color: _muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text('目标角色（场上存活）', style: TextStyle(color: _muted, fontSize: 10)),
          const SizedBox(height: 3),
          _dropdown<String>(
            value: pid,
            items: targets,
            onChanged: (String v) => setState(() => _targetId = v),
          ),
          const SizedBox(height: 8),
          const Text('获得指定牌', style: TextStyle(color: _muted, fontSize: 10)),
          const SizedBox(height: 3),
          Row(
            children: <Widget>[
              Expanded(
                flex: 5,
                child: _dropdown<String>(
                  value: _cardType,
                  items: _cardTypes,
                  onChanged: (String v) => setState(() => _cardType = v),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                flex: 4,
                child: _dropdown<String>(
                  value: _suit,
                  items: _suits,
                  onChanged: (String v) => setState(() => _suit = v),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                flex: 3,
                child: _dropdown<int>(
                  value: _points,
                  items: _pointItems,
                  onChanged: (int v) => setState(() => _points = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          _action('发牌', () => _send(
                Command.DEBUG_GIVE_CARD,
                'DEBUG_GIVE_CARD:$pid:$_cardType:$_suit:$_points',
              )),
          const SizedBox(height: 8),
          const Text('伤害（走完整 applyDamage 管道）', style: TextStyle(color: _muted, fontSize: 10)),
          const SizedBox(height: 3),
          Row(
            children: <Widget>[
              Expanded(
                flex: 4,
                child: _dropdown<int>(
                  value: _damage,
                  items: <(int, String)>[
                    for (int i = 1; i <= 5; i++) (i, '$i 点'),
                  ],
                  onChanged: (int v) => setState(() => _damage = v),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                flex: 5,
                child: _dropdown<String>(
                  value: _nature,
                  items: _natures,
                  onChanged: (String v) => setState(() => _nature = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              Expanded(
                flex: 5,
                child: _action(
                  '造成伤害',
                  () => _send(Command.DEBUG_DAMAGE,
                      'DEBUG_DAMAGE:$pid:$_damage:$_nature'),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                flex: 4,
                child: _action(
                  '流失体力',
                  () => _send(Command.DEBUG_LOSE_HP, 'DEBUG_LOSE_HP:$pid:1'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text('常用测试', style: TextStyle(color: _muted, fontSize: 10)),
          const SizedBox(height: 3),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: <Widget>[
              _smallButton(
                '回血+1',
                () => _send(Command.DEBUG_RECOVER_HP, 'DEBUG_RECOVER_HP:$pid:1'),
              ),
              _smallButton(
                '设血量 $_hpValue',
                () => _send(Command.DEBUG_SET_HP, 'DEBUG_SET_HP:$pid:$_hpValue'),
              ),
              _smallButton(
                '血量切换',
                () => setState(() => _hpValue = _hpValue == 1 ? 0 : (_hpValue == 0 ? 2 : 1)),
              ),
              _smallButton(
                '摸牌+2',
                () => _send(Command.DEBUG_DRAW, 'DEBUG_DRAW:$pid:2'),
              ),
              _smallButton(
                '护甲+1',
                () => _send(Command.DEBUG_ADD_ARMOR, 'DEBUG_ADD_ARMOR:$pid:1'),
              ),
              _smallButton(
                '护甲-1',
                () => _send(Command.DEBUG_ADD_ARMOR, 'DEBUG_ADD_ARMOR:$pid:-1'),
              ),
              _smallButton(
                '翻面',
                () => _send(Command.DEBUG_TURN_OVER, 'DEBUG_TURN_OVER:$pid'),
              ),
              _smallButton(
                '跳过阶段',
                () => _send(Command.DEBUG_SKIP_PHASE, 'DEBUG_SKIP_PHASE:$pid'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text('增减标记', style: TextStyle(color: _muted, fontSize: 10)),
          const SizedBox(height: 3),
          Row(
            children: <Widget>[
              Expanded(
                child: Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xAA0E0A06),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0x55D4AF37)),
                  ),
                  child: TextField(
                    controller: _markCtrl,
                    style: const TextStyle(color: _text, fontSize: 11.5),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: '标记名（如 道心）',
                      hintStyle: TextStyle(color: Color(0x887E6F55), fontSize: 10.5),
                      contentPadding: EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              _smallButton(
                '标记+$_markDelta',
                () => _send(
                  Command.DEBUG_ADD_MARK,
                  'DEBUG_ADD_MARK:$pid:${_markCtrl.text.trim()}:$_markDelta',
                ),
              ),
              const SizedBox(width: 4),
              _smallButton(
                '±',
                () => setState(() => _markDelta = _markDelta == 1 ? -1 : 1),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text('切将（输入武将名）', style: TextStyle(color: _muted, fontSize: 10)),
          const SizedBox(height: 3),
          Row(
            children: <Widget>[
              Expanded(
                child: Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xAA0E0A06),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0x55D4AF37)),
                  ),
                  child: TextField(
                    controller: _heroCtrl,
                    style: const TextStyle(color: _text, fontSize: 11.5),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: '武将名（如 谋关羽）',
                      hintStyle: TextStyle(color: Color(0x887E6F55), fontSize: 10.5),
                      contentPadding: EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              _smallButton(
                '切将',
                () {
                  final String name = _heroCtrl.text.trim();
                  if (name.isEmpty) return;
                  _send(Command.DEBUG_SET_HERO, 'DEBUG_SET_HERO:$pid:$name');
                },
              ),
            ],
          ),
          if (_last.isNotEmpty) ...<Widget>[
            const SizedBox(height: 7),
            Text(
              _last,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFF9FD8A8), fontSize: 10.5, height: 1.35),
            ),
          ],
        ],
      ),
    );
  }

  Widget _dropdown<T>({
    required T value,
    required List<(T, String)> items,
    required ValueChanged<T> onChanged,
  }) {
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: const Color(0xAA0E0A06),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0x55D4AF37)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isDense: true,
          isExpanded: true,
          dropdownColor: const Color(0xFF1E170E),
          icon: const Icon(Icons.arrow_drop_down, size: 16, color: _gold),
          style: const TextStyle(color: _text, fontSize: 11.5),
          items: <DropdownMenuItem<T>>[
            for (final (T v, String label) in items)
              DropdownMenuItem<T>(
                value: v,
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _text, fontSize: 11.5)),
              ),
          ],
          onChanged: (T? v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }

  Widget _action(String label, VoidCallback onTap) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: <Color>[Color(0xFF6A4B12), Color(0xFF3E2C0C)],
          ),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFFD4AF37), width: 0.9),
        ),
        child: Text(
          label,
          style: const TextStyle(color: Color(0xFFFFE9A8), fontSize: 11.5, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _smallButton(String label, VoidCallback onTap) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 7),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xAA2A1F10),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0x88D4AF37), width: 0.8),
        ),
        child: Text(
          label,
          style: const TextStyle(color: _text, fontSize: 10.5, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
