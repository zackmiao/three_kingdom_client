part of '../lobby_screen.dart';

/// 管理员口令认证浮层（未认证管理员点击左侧栏【管理员面板】时弹出）。
///
/// 返回用户输入的口令文本（取消返回 null）；口令校验与管理员身份标记都由服务端
/// `ADMIN_LOGIN` → `ADMIN_LOGIN_RESULT` 完成（见 [AdminService.login]）。
Future<String?> showAdminLoginOverlay() {
  return GlobalOverlays.instance.push<String>(
    (_) => const _AdminLoginPane(),
    name: 'admin:login',
    barrierDismissible: true,
    scrim: true,
  );
}

class _AdminLoginPane extends StatefulWidget {
  const _AdminLoginPane();

  @override
  State<_AdminLoginPane> createState() => _AdminLoginPaneState();
}

class _AdminLoginPaneState extends State<_AdminLoginPane> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    GlobalOverlays.instance.pop<String>(_ctrl.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return OverlayShell(
      title: '管理员认证',
      subtitle: '口令由服务端配置（admin_overrides.json 的 adminPassword / 环境变量 TK_ADMIN_PASSWORD）',
      width: 460,
      height: 330,
      accent: kOverlayGold,
      actions: <Widget>[
        OverlayButton(
          label: '取消',
          width: 110,
          onTap: () => GlobalOverlays.instance.pop<String>(),
        ),
        OverlayButton(
          label: '认证',
          primary: true,
          icon: Icons.verified_user_outlined,
          width: 130,
          onTap: _submit,
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TextField(
            controller: _ctrl,
            autofocus: true,
            obscureText: true,
            onSubmitted: (_) => _submit(),
            style: const TextStyle(color: kOverlayText, fontSize: 14),
            decoration: InputDecoration(
              labelText: '管理员口令',
              labelStyle: const TextStyle(color: kOverlayMuted),
              prefixIcon: const Icon(Icons.key_outlined, color: kOverlayGoldDim, size: 18),
              hintText: '输入口令后点【认证】',
              hintStyle: const TextStyle(color: Color(0xFF7E6F55), fontSize: 12),
              filled: true,
              fillColor: const Color(0xAA0E0A06),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0x55D4AF37)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: kOverlayGold, width: 1.4),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '认证通过后会显示金色「管理员」徽章，并解锁：动态强度/品阶覆盖、测试模式开关与局内强化测试工具箱。'
            '管理员身份随本次连接失效（断线/重连需重新认证）。',
            style: TextStyle(color: kOverlayMuted, fontSize: 12, height: 1.55),
          ),
        ],
      ),
    );
  }
}

/// 左侧栏管理员面板：测试模式总开关 + 武将强度评级覆盖 + 技能七阶品阶覆盖。
///
/// 修改先留在草稿里（本地预览），点【保存并同步】后写入 [AdminConfigStore]
/// 并发送 `ADMIN_UPDATE_CONFIG`；服务端落盘 `admin_overrides.json` 后通过
/// `ADMIN_CONFIG_SYNC` 广播到所有在线客户端（图鉴 / 选将 / 局内技能按钮立即生效）。
class _AdminSidebarPanel extends StatefulWidget {
  const _AdminSidebarPanel({required this.onClose});

  final VoidCallback onClose;

  @override
  State<_AdminSidebarPanel> createState() => _AdminSidebarPanelState();
}

class _AdminSidebarPanelState extends State<_AdminSidebarPanel> {
  final Map<String, String> _tiers = <String, String>{};
  final Map<String, String> _rarities = <String, String>{};
  bool _testMode = false;
  bool _dirty = false;
  String _hero = '';
  String _skillHero = '';
  String _msg = '';
  StreamSubscription<Packet>? _resultSub;

  @override
  void initState() {
    super.initState();
    _syncFromStore();
    AdminConfigStore.instance.addListener(_onStoreChanged);
    _resultSub = SocketService().packetStream.listen((Packet p) {
      if (p.command != Command.ADMIN_RESULT || !mounted) return;
      final String text = p.data.startsWith('FAIL|')
          ? '保存失败：${p.data.substring(5)}'
          : (p.data.startsWith('OK|') ? p.data.substring(3) : p.data);
      setState(() => _msg = text);
    });
  }

  @override
  void dispose() {
    AdminConfigStore.instance.removeListener(_onStoreChanged);
    _resultSub?.cancel();
    super.dispose();
  }

  void _syncFromStore() {
    final AdminConfigStore store = AdminConfigStore.instance;
    _tiers
      ..clear()
      ..addAll(store.heroTiers);
    _rarities
      ..clear()
      ..addAll(store.skillRarities);
    _testMode = store.testModeEnabled;
    _dirty = false;
  }

  void _onStoreChanged() {
    if (!mounted) return;
    // 未保存的草稿不被服务端广播覆盖；否则跟随最新配置
    if (!_dirty) _syncFromStore();
    setState(() {});
  }

  HeroTier _effectiveTier(HeroModel h) =>
      AdminConfigStore.parseTier(_tiers[h.name]) ?? HeroTiers.of(h);

  SkillRarity _effectiveRarity(HeroModel h, HeroSkillModel s) =>
      AdminConfigStore.parseRarity(_rarities[s.name]) ?? SkillRarityTable.of(h.name, s.name);

  /// 保存：把当前所有武将的强度评级与所有技能的品阶补齐为「唯一权威值」，
  /// 一并落盘 `admin_overrides.json` 并广播给全场（不再保留默认值 / 覆盖值双轨）。
  void _save() {
    final List<HeroModel> heroes = HeroCatalog.instance.heroes;
    for (final HeroModel h in heroes) {
      if (AdminConfigStore.parseTier(_tiers[h.name]) == null) {
        _tiers[h.name] = HeroTiers.of(h).tag;
      }
      for (final HeroSkillModel s in h.skills) {
        if (AdminConfigStore.parseRarity(_rarities[s.name]) == null) {
          _rarities[s.name] = SkillRarityTable.of(h.name, s.name).key;
        }
      }
    }
    AdminConfigStore.instance.updateLocal(
      heroTiers: Map<String, String>.of(_tiers),
      skillRarities: Map<String, String>.of(_rarities),
      testModeEnabled: _testMode,
    );
    AdminService.instance.saveConfig();
    setState(() {
      _dirty = false;
      _msg = '已提交保存并同步请求…评级已作为唯一权威值永久生效。';
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<HeroModel> heroes = HeroCatalog.instance.heroes;
    if (heroes.isNotEmpty) {
      if (!heroes.any((HeroModel h) => h.name == _hero)) _hero = heroes.first.name;
      if (!heroes.any((HeroModel h) => h.name == _skillHero)) _skillHero = heroes.first.name;
    }
    final HeroModel? hero = heroes.isEmpty ? null : HeroCatalog.instance.byName(_hero);
    final HeroModel? skillHero = heroes.isEmpty ? null : HeroCatalog.instance.byName(_skillHero);

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xF714100A),
        border: Border(right: BorderSide(color: _kLobbyGoldLine)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 6, 10),
            child: Row(
              children: <Widget>[
                const Icon(Icons.admin_panel_settings_outlined, color: _kLobbyGold, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    '管理面板',
                    style: TextStyle(
                      color: Color(0xFFF5E6BE),
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.6,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '退出管理员（清除本地保存的口令，下次需重新验证）',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                  icon: const Icon(Icons.logout, size: 17, color: _kLobbyMuted),
                  onPressed: () async {
                    await AdminService.instance.logout();
                    if (mounted) widget.onClose();
                  },
                ),
                IconButton(
                  tooltip: '收起管理面板',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                  icon: const Icon(Icons.close, size: 18, color: _kLobbyMuted),
                  onPressed: widget.onClose,
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0x33D4AF37)),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // ---------- 测试模式总开关 ----------
                  _sectionTitle('测试模式'),
                  Container(
                    padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
                    decoration: BoxDecoration(
                      color: const Color(0x33D4AF37).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0x33D4AF37)),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text('强化测试模式',
                                  style: TextStyle(color: _kLobbyText, fontSize: 12.5, fontWeight: FontWeight.w700)),
                              SizedBox(height: 2),
                              Text('开启后局内牌桌边缘自动浮现测试工具箱',
                                  style: TextStyle(color: _kLobbyMuted, fontSize: 10)),
                            ],
                          ),
                        ),
                        Switch(
                          value: _testMode,
                          activeThumbColor: const Color(0xFFFFE082),
                          activeTrackColor: const Color(0xFF8A6A12),
                          inactiveThumbColor: const Color(0xFF8C7B5E),
                          inactiveTrackColor: const Color(0xFF2A2016),
                          onChanged: (bool v) => setState(() {
                            _testMode = v;
                            _dirty = true;
                            _msg = '';
                          }),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ---------- 武将强度评级 ----------
                  _sectionTitle('武将强度评级'),
                  _heroDropdown(
                    value: _hero,
                    heroes: heroes,
                    onChanged: (String v) => setState(() {
                      _hero = v;
                      _msg = '';
                    }),
                  ),
                  if (hero != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      '当前：${hero.name} → ${_effectiveTier(hero).label}',
                      style: const TextStyle(color: _kLobbyMuted, fontSize: 11),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        for (final HeroTier t in HeroTiers.displayOrder)
                          _choiceChip(
                            label: '${t.label} ${t.tag}',
                            color: Color(t.colorValue),
                            selected: _effectiveTier(hero) == t,
                            onTap: () => setState(() {
                              _tiers[hero.name] = t.tag;
                              _dirty = true;
                              _msg = '';
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '保存后该评级作为此武将的唯一权威值永久生效。',
                      style: TextStyle(color: _kLobbyMuted, fontSize: 10),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // ---------- 技能七阶品阶 ----------
                  _sectionTitle('技能品阶（7 阶）'),
                  _heroDropdown(
                    value: _skillHero,
                    heroes: heroes,
                    onChanged: (String v) => setState(() {
                      _skillHero = v;
                      _msg = '';
                    }),
                  ),
                  if (skillHero != null) ...<Widget>[
                    const SizedBox(height: 8),
                    for (final HeroSkillModel s in skillHero.skills)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                s.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: _kLobbyText, fontSize: 12.5, fontWeight: FontWeight.w600),
                              ),
                            ),
                            _rarityDropdown(skillHero, s),
                          ],
                        ),
                      ),
                    if (skillHero.skills.isEmpty)
                      const Text('该武将暂无技能数据', style: TextStyle(color: _kLobbyMuted, fontSize: 11)),
                  ],
                  const SizedBox(height: 12),
                  if (_dirty)
                    const Text(
                      '有未保存的修改，点击下方【保存并同步】后全场生效',
                      style: TextStyle(color: Color(0xFFE0B54A), fontSize: 11),
                    ),
                  if (_msg.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(_msg, style: const TextStyle(color: _kLobbyMuted, fontSize: 11, height: 1.4)),
                  ],
                ],
              ),
            ),
          ),
          const Divider(height: 1, color: Color(0x33D4AF37)),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Row(
              children: <Widget>[
                OverlayButton(label: '关闭', width: 104, onTap: widget.onClose),
                const SizedBox(width: 8),
                Expanded(
                  child: OverlayButton(
                    label: '保存并同步',
                    primary: true,
                    icon: Icons.sync,
                    width: 150,
                    onTap: _save,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: <Widget>[
          Container(width: 3, height: 12, color: _kLobbyGold),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              color: Color(0xFFFFE9A8),
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroDropdown({
    required String value,
    required List<HeroModel> heroes,
    required ValueChanged<String> onChanged,
  }) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xCC1C160D),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0x55D4AF37)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: heroes.any((HeroModel h) => h.name == value) ? value : null,
          isExpanded: true,
          isDense: true,
          dropdownColor: const Color(0xFF1E170E),
          icon: const Icon(Icons.arrow_drop_down, color: _kLobbyGold),
          style: const TextStyle(color: _kLobbyText, fontSize: 12.5),
          hint: const Text('选择武将', style: TextStyle(color: _kLobbyMuted, fontSize: 12.5)),
          items: <DropdownMenuItem<String>>[
            for (final HeroModel h in heroes)
              DropdownMenuItem<String>(
                value: h.name,
                child: Text('${h.name} · ${h.force} · ${h.hp}血', overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (String? v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }

  Widget _rarityDropdown(HeroModel hero, HeroSkillModel skill) {
    final SkillRarity current = _effectiveRarity(hero, skill);
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xCC1C160D),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: current.highlight.withValues(alpha: 0.7)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<SkillRarity>(
          value: current,
          isDense: true,
          dropdownColor: const Color(0xFF1E170E),
          icon: const Icon(Icons.arrow_drop_down, color: _kLobbyGold, size: 18),
          style: TextStyle(color: current.highlight, fontSize: 12, fontWeight: FontWeight.w700),
          items: <DropdownMenuItem<SkillRarity>>[
            for (final SkillRarity r in SkillRarity.values)
              DropdownMenuItem<SkillRarity>(
                value: r,
                child: Text('${r.label}（${r.level}阶）', style: TextStyle(color: r.highlight, fontSize: 12)),
              ),
          ],
          onChanged: (SkillRarity? r) {
            if (r == null) return;
            setState(() {
              _rarities[skill.name] = r.key;
              _dirty = true;
              _msg = '';
            });
          },
        ),
      ),
    );
  }

  Widget _choiceChip({
    required String label,
    required Color color,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.28) : const Color(0x9914100A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? color : const Color(0x44D4AF37),
            width: selected ? 1.4 : 0.8,
          ),
          boxShadow: selected
              ? <BoxShadow>[BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 8)]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? color : _kLobbyText,
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
