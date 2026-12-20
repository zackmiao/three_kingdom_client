import 'package:flutter/material.dart';

import '../../models/hero_model.dart';
import 'global_overlay.dart';
import 'hero_portrait.dart';

/// 选将 / 选技能弹窗的两种模式（由服务端 `mode=HERO|SKILL` 决定）。
enum HeroPickMode { hero, skill }

/// 候选条目：一名武将（HERO 模式下即"可选武将"，SKILL 模式下即"技能所属武将"）。
class HeroPickCandidate {
  const HeroPickCandidate({
    required this.key,
    required this.hero,
    this.extra = '',
    this.force = '',
    this.skills = const <String>[],
  });

  /// 回传值（HERO 模式：武将 id / 角色 id；SKILL 模式：分组 key，不参与回传）。
  final String key;

  /// 武将名（立绘与技能池的来源）。
  final String hero;

  /// 副标题（如玩家名 / 阵亡角色名）。
  final String extra;

  /// 势力（可空；缺省时由武将池反查）。
  final String force;

  /// 该武将允许选择的技能名（可空；缺省时取武将池中的全部技能）。
  final List<String> skills;
}

/// 选将 / 选技能结果。
class HeroPickResult {
  const HeroPickResult({
    required this.mode,
    required this.key,
    required this.hero,
    this.skill,
  });

  final HeroPickMode mode;

  /// 选中的候选条目 key（HERO 模式即提交值）。
  final String key;

  /// 选中的武将名。
  final String hero;

  /// SKILL 模式选中的技能名。
  final String? skill;

  /// 回传数据：HERO → 武将 key；SKILL → 技能名。
  String get payload => mode == HeroPickMode.skill ? (skill ?? '') : key;
}

/// 通用「选武将 / 选武将技能」浮层。
///
/// 供【追思】【司马师·擅立】等一切"选一名武将"或"选其一个技能"的技能复用：
/// * [HeroPickMode.hero]：网格卡片展示候选武将（立绘 / 名称 / 势力 / 体力上限），
///   点选金边高亮，底部【确定】提交该武将的 [HeroPickCandidate.key]。
/// * [HeroPickMode.skill]：先点上方武将将面，下方动态展开其技能卡片（技能名 + 简要说明），
///   点选技能后【确定】提交技能名。
class HeroSkillPickerOverlay extends StatefulWidget {
  const HeroSkillPickerOverlay({
    super.key,
    required this.mode,
    required this.candidates,
    this.title,
    this.hint,
    required this.onConfirm,
    this.onCancel,
  });

  final HeroPickMode mode;
  final List<HeroPickCandidate> candidates;
  final String? title;
  final String? hint;
  final ValueChanged<HeroPickResult> onConfirm;
  final VoidCallback? onCancel;

  /// 浮层栈名称：阶段推进清理过期浮层时按此名保留（选将/选技面板正等着玩家应答）。
  static String overlayNameFor({required HeroPickMode mode, String? title}) =>
      'skill:${title ?? (mode == HeroPickMode.skill ? '选择技能' : '选择武将')}';

  /// 以浮层方式打开，返回最终结果（取消返回 null）。
  ///
  /// 调用方拿到结果后把 [HeroPickResult.payload] 作为回包数据发给服务端即可。
  static Future<HeroPickResult?> show(
    BuildContext context, {
    required HeroPickMode mode,
    required List<HeroPickCandidate> candidates,
    String? title,
    String? hint,
  }) {
    return GlobalOverlays.instance.push<HeroPickResult>(
      (_) => HeroSkillPickerOverlay(
        mode: mode,
        candidates: candidates,
        title: title,
        hint: hint,
        onConfirm: (r) => GlobalOverlays.instance.pop<HeroPickResult>(r),
        onCancel: () => GlobalOverlays.instance.pop<HeroPickResult>(null),
      ),
      name: overlayNameFor(mode: mode, title: title),
      scrim: true,
    );
  }

  @override
  State<HeroSkillPickerOverlay> createState() => _HeroSkillPickerOverlayState();
}

class _HeroSkillPickerOverlayState extends State<HeroSkillPickerOverlay> {
  static const double _heroW = 142;
  static const double _heroH = 196;

  String? _heroKey;
  String? _skill;

  bool get _skillMode => widget.mode == HeroPickMode.skill;

  HeroPickCandidate? get _selected {
    for (final c in widget.candidates) {
      if (c.key == _heroKey) return c;
    }
    return null;
  }

  bool get _canConfirm => _heroKey != null && (!_skillMode || _skill != null);

  void _pickHero(HeroPickCandidate c) {
    setState(() {
      if (_heroKey == c.key) {
        if (!_skillMode) _heroKey = null;
        return;
      }
      _heroKey = c.key;
      _skill = null; // 换武将后原技能失效
    });
  }

  void _confirm() {
    final HeroPickCandidate? c = _selected;
    if (c == null) return;
    if (_skillMode && (_skill == null || _skill!.isEmpty)) return;
    widget.onConfirm(HeroPickResult(
      mode: widget.mode,
      key: c.key,
      hero: c.hero,
      skill: _skillMode ? _skill : null,
    ));
  }

  List<HeroSkillModel> _skillsOf(HeroPickCandidate c) {
    final HeroModel? model = HeroCatalog.instance.byName(c.hero);
    final List<HeroSkillModel> all = model?.skills ?? const <HeroSkillModel>[];
    if (c.skills.isEmpty) return all;
    final List<HeroSkillModel> out = <HeroSkillModel>[];
    for (final String name in c.skills) {
      HeroSkillModel? hit;
      for (final s in all) {
        if (s.name == name) {
          hit = s;
          break;
        }
      }
      out.add(hit ?? HeroSkillModel(name: name, type: '', desc: ''));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final String title =
        widget.title ?? (_skillMode ? '选择技能' : '选择武将');
    final String subtitle = widget.hint ??
        (_skillMode ? '先点武将，再点其技能，最后点【确定】' : '点选一名武将后点【确定】');

    return OverlayShell(
      title: title,
      subtitle: subtitle,
      width: 900,
      height: 620,
      actions: <Widget>[
        OverlayButton(label: '取消', onTap: widget.onCancel),
        OverlayButton(
          label: '确定',
          icon: Icons.check,
          primary: true,
          onTap: _canConfirm ? _confirm : null,
        ),
      ],
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (widget.candidates.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Text(
                    '没有可选择的武将',
                    style: TextStyle(color: kOverlayMuted, fontSize: 14),
                  ),
                ),
              )
            else
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 12,
                children: <Widget>[
                  for (final HeroPickCandidate c in widget.candidates)
                    _heroTile(c),
                ],
              ),
            if (_skillMode) ...<Widget>[
              const SizedBox(height: 16),
              Container(height: 1, color: kOverlayGoldDim),
              const SizedBox(height: 14),
              _skillSection(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _heroTile(HeroPickCandidate c) {
    final bool selected = _heroKey == c.key;
    final HeroModel? model = HeroCatalog.instance.byName(c.hero);
    final String force = c.force.isNotEmpty ? c.force : (model?.force ?? '');
    final Color forceColor = HeroModel.forceColor(force);
    final int hp = model?.hp ?? 0;

    return GestureDetector(
      key: ValueKey<String>('hero-pick-${c.key}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _pickHero(c),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: _heroW,
        height: _heroH,
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: selected
                ? const <Color>[Color(0xFF3A2C12), Color(0xFF1B1409)]
                : const <Color>[Color(0xFF231B10), Color(0xFF14100A)],
          ),
          border: Border.all(
            color: selected ? kOverlayGold : kOverlayGoldDim,
            width: selected ? 1.9 : 1.1,
          ),
          borderRadius: BorderRadius.circular(10),
          boxShadow: <BoxShadow>[
            if (selected)
              BoxShadow(
                color: kOverlayGold.withValues(alpha: 0.36),
                blurRadius: 14,
                spreadRadius: 1,
              ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    if (c.hero.isEmpty)
                      Container(
                        color: const Color(0xFF241C10),
                        alignment: Alignment.center,
                        child: const Icon(Icons.person_outline,
                            size: 30, color: kOverlayMuted),
                      )
                    else
                      HeroPortrait(hero: c.hero),
                    if (force.isNotEmpty)
                      Positioned(
                        left: 4,
                        top: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: const Color(0xCC000000),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: forceColor, width: 0.9),
                          ),
                          child: Text(
                            force,
                            style: TextStyle(
                              color: forceColor,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    if (hp > 0)
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 0.5),
                          decoration: BoxDecoration(
                            color: const Color(0xCC000000),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '♥ $hp',
                            style: const TextStyle(
                              color: Color(0xFFFF8A80),
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    if (selected)
                      const Positioned(
                        right: 4,
                        top: 4,
                        child: Icon(Icons.check_circle,
                            size: 18, color: kOverlayGold),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              c.hero.isEmpty ? '未知武将' : c.hero,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFFF0E3C2),
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (c.extra.isNotEmpty) ...<Widget>[
              const SizedBox(height: 1),
              Text(
                c.extra,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(color: kOverlayMuted, fontSize: 10.5),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _skillSection() {
    final HeroPickCandidate? c = _selected;
    if (c == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Center(
          child: Text(
            '请先在上方选择一名武将，再挑选要获得的技能',
            style: TextStyle(color: kOverlayMuted, fontSize: 13),
          ),
        ),
      );
    }
    final List<HeroSkillModel> skills = _skillsOf(c);
    if (skills.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Center(
          child: Text(
            '【${c.hero}】没有可选择的技能',
            style: const TextStyle(color: kOverlayMuted, fontSize: 13),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Icon(Icons.auto_awesome, size: 14, color: kOverlayGold),
            const SizedBox(width: 6),
            Text(
              '【${c.hero}】的技能',
              style: const TextStyle(
                color: kOverlayGold,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.start,
          spacing: 12,
          runSpacing: 12,
          children: <Widget>[
            for (final HeroSkillModel s in skills) _skillCard(s),
          ],
        ),
      ],
    );
  }

  Widget _skillCard(HeroSkillModel s) {
    final bool selected = _skill == s.name;
    return GestureDetector(
      key: ValueKey<String>('skill-pick-${s.name}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _skill = selected ? null : s.name),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: 268,
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF3A2C12) : const Color(0xFF1B150C),
          border: Border.all(
            color: selected ? kOverlayGold : kOverlayGoldDim,
            width: selected ? 1.7 : 1.1,
          ),
          borderRadius: BorderRadius.circular(8),
          boxShadow: <BoxShadow>[
            if (selected)
              BoxShadow(
                color: kOverlayGold.withValues(alpha: 0.3),
                blurRadius: 12,
              ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    s.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFFFE082),
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                if (s.type.isNotEmpty)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: const Color(0x33D4AF37),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      s.isActive ? '主动技' : '锁定/触发技',
                      style: const TextStyle(
                        color: kOverlayMuted,
                        fontSize: 9.5,
                      ),
                    ),
                  ),
                if (selected) ...<Widget>[
                  const SizedBox(width: 4),
                  const Icon(Icons.check_circle, size: 16, color: kOverlayGold),
                ],
              ],
            ),
            if (s.desc.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                s.desc,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFFC9BCA0),
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
