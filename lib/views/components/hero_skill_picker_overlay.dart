import 'package:flutter/material.dart';

import '../../models/changshi.dart';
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

/// 选将 / 选副将负载（`[[HEROPICK:...]]` 与 `Command.ASK_PICK_HERO` 共用）。
///
/// 结构化格式（推荐，服务端 2 号对接用）：
/// `HERO|结党|主将：张让（滔乱）|<key>~<武将>~<副标题>~<技能1,技能2>;...`
/// 自由文本格式（兼容）：
/// `主将：张让（滔乱）|候选：赵忠,毕岚,段珪,郭胜`
class HeroPickPayload {
  const HeroPickPayload({
    required this.mode,
    this.title = '',
    this.hint = '',
    this.mainHero = '',
    this.mainHeroSkills = const <String>[],
    this.candidates = const <HeroPickCandidate>[],
  });

  final HeroPickMode mode;
  final String title;
  final String hint;

  /// 双将（【十常侍·结党】）已翻出的主将名。为空表示普通选将 / 选技。
  final String mainHero;

  /// 主将技能名（弹窗顶部把主将将面与技能一并展示）。
  final List<String> mainHeroSkills;

  final List<HeroPickCandidate> candidates;

  /// 是否双将选副将（顶部要展示主将将面）。
  bool get isDualPick => mainHero.isNotEmpty;
}

/// 剥掉 `[[HEROPICK:...]]` 外壳（若存在），返回内部负载。
String _heroPickBody(String raw) {
  final int i = raw.indexOf('HEROPICK:');
  if (i < 0) return raw.trim();
  String s = raw.substring(i + 'HEROPICK:'.length);
  final int end = s.indexOf(']]');
  if (end >= 0) s = s.substring(0, end);
  return s.trim();
}

/// 主将信息：`主将：张让（滔乱）` → main=张让, skills=[滔乱]。
({String hero, List<String> skills}) _parseMainHero(String text) {
  final RegExp re = RegExp(
      r'主将\s*[：:=]\s*([^（(()）\|,，;；~\s]+)(?:\s*[（(]([^）)]*)[）)])?');
  final RegExpMatch? m = re.firstMatch(text);
  if (m == null) return (hero: '', skills: const <String>[]);
  final String hero = (m.group(1) ?? '').trim();
  final String skillText = (m.group(2) ?? '').trim();
  final List<String> skills = skillText.isEmpty
      ? const <String>[]
      : skillText
          .split(RegExp(r'[,，、/／\s]+'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
  return (hero: hero, skills: skills);
}

List<HeroPickCandidate> _parseHeroCandidateFields(String body) {
  final List<HeroPickCandidate> out = <HeroPickCandidate>[];
  for (final String chunk in body.split(';')) {
    final String t = chunk.trim();
    if (t.isEmpty) continue;
    final List<String> f = t.split('~').map((e) => e.trim()).toList();
    if (f.length < 2) continue;
    final List<String> skills = f.length > 3 && f[3].isNotEmpty
        ? f[3].split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList()
        : const <String>[];
    out.add(HeroPickCandidate(
      key: f[0],
      hero: f[1],
      extra: f.length > 2 ? f[2] : '',
      skills: skills,
    ));
  }
  return out;
}

List<HeroPickCandidate> _parseHeroNameList(String raw) {
  final List<HeroPickCandidate> out = <HeroPickCandidate>[];
  for (final String chunk in raw.split(RegExp(r'[,，、;；]'))) {
    final String t = chunk.trim();
    if (t.isEmpty) continue;
    if (t.contains('~')) {
      out.addAll(_parseHeroCandidateFields(t));
      continue;
    }
    final RegExpMatch? m = RegExp(r'^([^（(]+?)\s*(?:[（(]([^）)]*)[）)])?$').firstMatch(t);
    final String hero = (m?.group(1) ?? t).trim();
    final String extra = (m?.group(2) ?? '').trim();
    if (hero.isEmpty) continue;
    out.add(HeroPickCandidate(key: hero, hero: hero, extra: extra));
  }
  return out;
}

/// 解析 `[[HEROPICK:...]]` / `Command.ASK_PICK_HERO` 的负载；无法识别时返回 null。
HeroPickPayload? parseHeroPickPayload(String raw) {
  final String body = _heroPickBody(raw);
  if (body.isEmpty) return null;
  final List<String> parts = body.split('|').map((e) => e.trim()).toList();
  final String first = parts.first.toUpperCase();
  final bool structured = first == 'HERO' || first == 'SKILL';

  final String title;
  final String hint;
  final List<HeroPickCandidate> candidates;

  if (structured) {
    title = parts.length > 1 ? parts[1] : '';
    hint = parts.length > 2 ? parts[2] : '';
    final String candBody = parts.length > 3 ? parts.sublist(3).join('|') : '';
    candidates = _parseHeroCandidateFields(candBody);
  } else {
    String freeTitle = '';
    final RegExpMatch? titleMatch = RegExp(r'【([^】]+)】').firstMatch(body);
    if (titleMatch != null) freeTitle = titleMatch.group(1)!.trim();
    title = freeTitle;
    hint = parts.where((e) => e.isNotEmpty).join(' ');
    String candRaw = '';
    for (final String p in parts) {
      final RegExpMatch? m =
          RegExp(r'候选(?:武将|副将)?\s*[：:]\s*(.*)').firstMatch(p);
      if (m != null) {
        candRaw = m.group(1)!.trim();
        break;
      }
    }
    if (candRaw.isEmpty) {
      // 没有「候选：」关键字时，把含逗号且不是主将说明的那一段当候选名单
      for (final String p in parts) {
        if (p.contains('主将')) continue;
        if (p.contains(',') || p.contains('，') || p.contains('、')) {
          candRaw = p;
          break;
        }
      }
    }
    candidates = _parseHeroNameList(candRaw);
    if (candidates.isEmpty) return null;
  }

  final ({String hero, List<String> skills}) main = _parseMainHero(body);
  HeroPickMode mode = structured && first == 'SKILL'
      ? HeroPickMode.skill
      : HeroPickMode.hero;
  // 双将选副将永远是「选武将」模式
  if (main.hero.isNotEmpty) mode = HeroPickMode.hero;

  return HeroPickPayload(
    mode: mode,
    title: title,
    hint: hint,
    mainHero: main.hero,
    mainHeroSkills: main.skills,
    candidates: candidates,
  );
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
    this.mainHero = '',
    this.mainHeroSkills = const <String>[],
    this.mainHeroLabel = '主将',
    required this.onConfirm,
    this.onCancel,
  });

  final HeroPickMode mode;
  final List<HeroPickCandidate> candidates;
  final String? title;
  final String? hint;

  /// 双将（【十常侍·结党】）：已翻出的主将名与技能，显示在候选副将上方。
  final String mainHero;
  final List<String> mainHeroSkills;
  final String mainHeroLabel;

  final ValueChanged<HeroPickResult> onConfirm;
  final VoidCallback? onCancel;

  /// 是否双将选副将（顶部展示主将将面）。
  bool get isDualPick => mainHero.isNotEmpty;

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
    String mainHero = '',
    List<String> mainHeroSkills = const <String>[],
    String mainHeroLabel = '主将',
  }) {
    return GlobalOverlays.instance.push<HeroPickResult>(
      (_) => HeroSkillPickerOverlay(
        mode: mode,
        candidates: candidates,
        title: title,
        hint: hint,
        mainHero: mainHero,
        mainHeroSkills: mainHeroSkills,
        mainHeroLabel: mainHeroLabel,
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
        (widget.isDualPick
            ? '已翻出主将，点选一名副将后点【确定】'
            : (_skillMode ? '先点武将，再点其技能，最后点【确定】' : '点选一名武将后点【确定】'));
    // 双将（【十常侍·结党】）最多给 4 张副将候选，横向一排展示
    final List<HeroPickCandidate> visible = widget.isDualPick
        ? widget.candidates.take(4).toList()
        : widget.candidates;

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
            if (widget.isDualPick) ...<Widget>[
              _mainHeroPanel(),
              const SizedBox(height: 16),
              Container(height: 1, color: kOverlayGoldDim),
              const SizedBox(height: 12),
              const Text(
                '选择副将',
                style: TextStyle(
                  color: kOverlayGold,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                ),
              ),
              const SizedBox(height: 10),
            ],
            if (visible.isEmpty)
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
                  for (final HeroPickCandidate c in visible) _heroTile(c),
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

  /// 双将选副将时，在候选上方展示已翻出的主将将面与技能。
  Widget _mainHeroPanel() {
    final String hero = widget.mainHero;
    final HeroModel? model = HeroCatalog.instance.byName(hero);
    List<String> skills = widget.mainHeroSkills;
    if (skills.isEmpty) {
      skills = (model?.skills ?? const <HeroSkillModel>[])
          .map((s) => s.name)
          .toList();
    }
    return Container(
      key: const ValueKey<String>('hero-pick-main'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFF2A2010), Color(0xFF16110A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: kOverlayGold, width: 1.4),
        boxShadow: <BoxShadow>[
          BoxShadow(color: kOverlayGold.withValues(alpha: 0.20), blurRadius: 14),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              width: 86,
              height: 120,
              child: HeroPortrait(hero: hero),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: kOverlayGold.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: kOverlayGoldDim),
                      ),
                      child: Text(
                        widget.mainHeroLabel,
                        style: const TextStyle(
                          color: kOverlayGold,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        hero,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: kOverlayText,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    if (model != null) ...<Widget>[
                      const SizedBox(width: 8),
                      Text(
                        '${model.force} · ${model.hp} 血',
                        style: const TextStyle(
                          color: kOverlayMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                if (skills.isEmpty)
                  const Text(
                    '主将技已锁定',
                    style: TextStyle(color: kOverlayMuted, fontSize: 12),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final String name in skills)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF241A0C),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: kOverlayGold.withValues(alpha: 0.55),
                            ),
                          ),
                          child: Text(
                            '【$name】',
                            style: const TextStyle(
                              color: Color(0xFFFFE082),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroTile(HeroPickCandidate c) {
    final bool selected = _heroKey == c.key;
    final HeroModel? model = HeroCatalog.instance.byName(c.hero);
    // 十常侍【结党】候选：服务端候选的 hero 字段是常侍牌（技能）名、extra 是宦官人名。
    // 此时立绘与主名称按宦官人名展示，副标题改为【常侍牌名】，保证十常侍独立原画能正确切换。
    final bool changShiSkill = changShiSkillPersons.containsKey(c.hero.trim());
    final String person = changShiSkill ? changShiPersonOf(c.hero) : '';
    final String portraitHero = changShiSkill ? person : c.hero;
    final String tileName =
        changShiSkill ? person : (c.hero.isEmpty ? '未知武将' : c.hero);
    final String tileSub = changShiSkill ? '【${c.hero.trim()}】' : c.extra;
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
                      HeroPortrait(hero: portraitHero),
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
              tileName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFFF0E3C2),
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (tileSub.isNotEmpty) ...<Widget>[
              const SizedBox(height: 1),
              Text(
                tileSub,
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
