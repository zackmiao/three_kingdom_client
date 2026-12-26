import 'package:flutter/material.dart';

import '../models/hero_model.dart';
import '../models/hero_tier.dart';
import '../models/skill_rarity.dart';
import '../heroes/skill_rarity_table.dart';
import '../services/admin_config_store.dart';
import 'components/hero_portrait.dart';
import 'components/rank_badge.dart';

/// 武将图鉴：按强度分级展示（BOSS / 强 / 中 / 弱 / 废物），而不是按扩展包。
/// 为后续的「自制武将」「BOSS 武将」预留了档位（见 [HeroTiers.overrides]）。
///
/// 两种使用方式：
/// - 独立页面：[HeroBookScreen.show]（房间页 / 抽将弹窗里的「武将图鉴」入口）；
/// - 嵌入页面：[embedded] 为 true 时去掉 Scaffold/AppBar，直接作为
///   大厅「左侧导航 + 右侧内容区」的「武将图鉴」页内容。
class HeroBookScreen extends StatefulWidget {
  const HeroBookScreen({super.key, this.embedded = false});

  /// 嵌入模式：不套 Scaffold / AppBar，由外层（大厅内容区）负责标题与背景。
  final bool embedded;

  static Future<void> show(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const HeroBookScreen()),
    );
  }

  @override
  State<HeroBookScreen> createState() => _HeroBookScreenState();
}

/// 技能品阶：管理员动态覆盖优先，缺项回退默认品阶表。
SkillRarity _rarityOf(String heroName, String skillName) =>
    AdminConfigStore.instance.rarityOf(skillName) ?? SkillRarityTable.of(heroName, skillName);

class _HeroBookScreenState extends State<HeroBookScreen> {
  /// 强度档位筛选（null = 全部）
  HeroTier? _tier;

  /// 势力筛选（null = 全部）
  String? _force;

  /// 搜索关键字（匹配武将名 / 技能名）
  String _query = '';
  final TextEditingController _searchController = TextEditingController();

  /// 图鉴固定展示的势力顺序
  static const List<String> _forceOrder = <String>['魏', '蜀', '吴', '群', '神'];

  @override
  void initState() {
    super.initState();
    // 管理员动态覆盖（强度 / 品阶）变化后实时刷新图鉴
    AdminConfigStore.instance.addListener(_onAdminConfigChanged);
  }

  void _onAdminConfigChanged() {
    if (mounted) setState(() {});
  }

  /// 强度评级：管理员覆盖优先，缺项回退默认档位。
  HeroTier _tierOf(HeroModel h) => AdminConfigStore.instance.tierOf(h.name) ?? HeroTiers.of(h);

  @override
  void dispose() {
    AdminConfigStore.instance.removeListener(_onAdminConfigChanged);
    _searchController.dispose();
    super.dispose();
  }

  List<HeroModel> _filtered(List<HeroModel> all) {
    final q = _query.trim();
    return all.where((h) {
      if (_force != null && h.force != _force) return false;
      if (q.isEmpty) return true;
      if (h.name.contains(q)) return true;
      for (final s in h.skills) {
        if (s.name.contains(q)) return true;
      }
      return false;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final all = HeroCatalog.instance.heroes;
    final filtered = _filtered(all);
    final groups = <HeroTier, List<HeroModel>>{};
    for (final h in filtered) {
      groups.putIfAbsent(_tierOf(h), () => <HeroModel>[]).add(h);
    }
    final visibleTiers = HeroTiers.displayOrder
        .where((t) => groups[t] != null && (_tier == null || _tier == t))
        .toList();

    final Widget body;
    if (all.isEmpty) {
      body = const Center(
        child: Text('尚未获取武将数据，请确认已连接服务端',
            style: TextStyle(color: Colors.white54)),
      );
    } else {
      body = Column(
        children: [
          _filterBar(all),
          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: Text('没有符合条件的武将，换个关键字试试',
                        style: TextStyle(color: Colors.white38, fontSize: 13)),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
                    children: [
                      for (final t in visibleTiers) ...[
                        _sectionHeader(t, groups[t]!.length),
                        Wrap(
                          spacing: 14,
                          runSpacing: 14,
                          children: [
                            for (final h in groups[t]!)
                              SizedBox(
                                width: 158,
                                height: 258,
                                child: _HeroCard(hero: h, tier: t),
                              ),
                          ],
                        ),
                        const SizedBox(height: 20),
                      ],
                    ],
                  ),
          ),
        ],
      );
    }

    if (widget.embedded) return body;

    return Scaffold(
      backgroundColor: const Color(0xFF14151B),
      appBar: AppBar(
        title: Text('武将图鉴 · 共 ${all.length} 位'),
        backgroundColor: const Color(0xFF24252E),
        elevation: 0,
      ),
      body: body,
    );
  }

  /// 顶部筛选区：势力 + 搜索 + 强度档位。
  Widget _filterBar(List<HeroModel> all) {
    final Map<String, int> forceCount = <String, int>{};
    for (final h in all) {
      forceCount[h.force] = (forceCount[h.force] ?? 0) + 1;
    }
    final List<String> forces = <String>[
      ..._forceOrder,
      ...forceCount.keys.where((f) => !_forceOrder.contains(f)),
    ].where((f) => forceCount.containsKey(f)).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _factionChip('全部', null, all.length, const Color(0xFFD4AF37)),
              for (final f in forces)
                _factionChip(f, f, forceCount[f] ?? 0, HeroModel.forceColor(f)),
              SizedBox(
                width: 210,
                child: TextField(
                  controller: _searchController,
                  style: const TextStyle(color: Color(0xFFF0E3C2), fontSize: 12.5),
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: '搜索武将 / 技能',
                    hintStyle: const TextStyle(color: Color(0x66A2947A), fontSize: 12),
                    prefixIcon: const Icon(Icons.search,
                        size: 16, color: Color(0xFFD4AF37)),
                    prefixIconConstraints:
                        const BoxConstraints(minWidth: 30, minHeight: 30),
                    filled: true,
                    fillColor: const Color(0x99000000),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: const BorderSide(color: Color(0x44D4AF37)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide:
                          const BorderSide(color: Color(0xFFD4AF37), width: 1.3),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _tierChip('全部', null, _filtered(all).length, const Color(0xFFD4AF37)),
              for (final t in HeroTiers.displayOrder)
                if (all.any((h) => _tierOf(h) == t))
                  _tierChip(
                    t.label,
                    t,
                    all.where((h) => _tierOf(h) == t).length,
                    Color(t.colorValue),
                  ),
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  '共 ${_filtered(all).length} 位 · 按强度分级',
                  style: const TextStyle(color: Color(0x66A2947A), fontSize: 11.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _factionChip(String label, String? force, int count, Color color) {
    final selected = _force == force;
    return _LobbyLikeChip(
      label: '$label $count',
      selected: selected,
      color: color,
      onTap: () => setState(() => _force = force),
    );
  }

  Widget _tierChip(String label, HeroTier? tier, int count, Color color) {
    final selected = _tier == tier;
    return _LobbyLikeChip(
      label: '$label $count',
      selected: selected,
      color: color,
      onTap: () => setState(() => _tier = tier),
    );
  }

  Widget _sectionHeader(HeroTier tier, int count) {
    final color = Color(tier.colorValue);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 18,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(tier.label,
              style: TextStyle(
                  color: color, fontSize: 15, fontWeight: FontWeight.bold)),
          const SizedBox(width: 6),
          Text('${tier.tag} 级 · $count 位',
              style: const TextStyle(color: Colors.white38, fontSize: 11)),
        ],
      ),
    );
  }
}

/// 图鉴筛选用的古风小胶囊（势力 / 强度共用）。
class _LobbyLikeChip extends StatelessWidget {
  const _LobbyLikeChip({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? color.withValues(alpha: 0.26)
                : const Color(0x881A150D),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? color : const Color(0x33D4AF37),
              width: selected ? 1.3 : 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? const Color(0xFFFFF3D0) : const Color(0xFFA2947A),
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final HeroModel hero;
  final HeroTier tier;

  const _HeroCard({required this.hero, required this.tier});

  @override
  Widget build(BuildContext context) {
    final color = hero.color;
    final tierColor = Color(tier.colorValue);
    return InkWell(
      onTap: () => _showDetail(context, hero, tier),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.75), width: 1.4),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF23242E), Color(0xFF15161C)],
          ),
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(9)),
                    child: HeroPortrait(hero: hero.name),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.18),
                    borderRadius:
                        const BorderRadius.vertical(bottom: Radius.circular(9)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(hero.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold)),
                      Row(
                        children: [
                          Flexible(
                            child: Text('${hero.force} · ${hero.hpDisplay} 血',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white54, fontSize: 10)),
                          ),
                          if (hero.initialShield > 0) ...[
                            const SizedBox(width: 4),
                            const Icon(Icons.shield_rounded,
                                size: 11, color: Color(0xFF7FDFDA)),
                            Text('${hero.initialShield}',
                                style: const TextStyle(
                                    color: Color(0xFFBFF4F0),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700)),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Positioned(
              right: 6,
              top: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: tierColor.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: [
                    BoxShadow(
                        color: tierColor.withValues(alpha: 0.5), blurRadius: 8)
                  ],
                ),
                child: Text(tier.tag,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDetail(BuildContext context, HeroModel hero, HeroTier tier) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF1D1E26),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Container(
          width: 520,
          constraints: const BoxConstraints(maxHeight: 560),
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                        width: 96,
                        height: 132,
                        child: HeroPortrait(hero: hero.name)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(hero.name,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                                '${hero.force}势力 · 体力 ${hero.hpDisplay} · ${hero.pack}',
                                style: TextStyle(color: hero.color, fontSize: 13)),
                            if (hero.initialShield > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0x337FDFDA),
                                  borderRadius: BorderRadius.circular(7),
                                  border: Border.all(
                                      color: const Color(0x887FDFDA)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.shield_rounded,
                                        size: 12, color: Color(0xFF7FDFDA)),
                                    const SizedBox(width: 3),
                                    Text('初始护盾 ${hero.initialShield}',
                                        style: const TextStyle(
                                            color: Color(0xFFBFF4F0),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700)),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Color(tier.colorValue).withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text('强度：${tier.label}（${tier.tag}）',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold)),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final s in hero.skills)
                              Builder(builder: (_) {
                                final rar = _rarityOf(hero.name, s.name);
                                return Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: s.isActive
                                            ? const Color(0xCC8A5A12)
                                            : const Color(0xFF2F3140),
                                        borderRadius:
                                            BorderRadius.circular(4),
                                        border: Border.all(
                                            color: const Color(0x55D8B45A)),
                                      ),
                                      child: Text(s.name,
                                          style: const TextStyle(
                                              fontSize: 11.5,
                                              color: Colors.white)),
                                    ),
                                    const SizedBox(width: 5),
                                    // 品阶徽章：选将/图鉴/技能详情三处统一用同一枚古风牌匾
                                    RankBadge(rarity: rar, compact: true),
                                  ],
                                );
                              }),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(color: Colors.white12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final s in hero.skills)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Builder(builder: (_) {
                            final rar = _rarityOf(hero.name, s.name);
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // 品阶徽章（古风牌匾）
                                RankBadge(rarity: rar, compact: true),
                                const SizedBox(height: 4),
                                RichText(
                              text: TextSpan(
                                style: const TextStyle(
                                    fontSize: 12.5, height: 1.45),
                                children: [
                                  TextSpan(
                                    text:
                                        '【${s.name}】${s.isActive ? '主动技' : '锁定/触发技'}  ',
                                    style: const TextStyle(
                                        color: Colors.amberAccent,
                                        fontWeight: FontWeight.bold),
                                  ),
                                  TextSpan(
                                      text: s.desc,
                                      style: const TextStyle(
                                          color: Colors.white70)),
                                ],
                              ),
                            ),
                              ],
                            );
                          }),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('关闭',
                      style: TextStyle(color: Colors.amberAccent)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
