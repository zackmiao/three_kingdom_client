import 'card_catalog.dart';
import 'card_label.dart';
import 'card_model.dart';

/// 拼点牌的数据（由广播里的牌标签「杀【黑桃7】」解析，也可直接由手牌 [CardModel] 构造）。
///
/// 牌面渲染统一复用 `CardFace`：真实 5:7 牌面（含点数、花色、牌画）。
class PindianCardData {
  const PindianCardData({
    required this.label,
    required this.name,
    this.typeKey,
    this.suitSymbol = '♠',
    this.pointText = '',
    this.isRed = false,
  });

  /// 原始牌标签（如 `杀【黑桃7】`）。
  final String label;

  /// 牌名（如 `杀` / `桃` / `决斗`）。
  final String name;

  /// 牌面素材键（未知时为 null，CardFace 会画兜底牌面）。
  final String? typeKey;

  /// 花色符号（♠♥♣♦）。
  final String suitSymbol;

  /// 点数文本（A / 2..10 / J / Q / K）。
  final String pointText;

  final bool isRed;

  bool get hasCard => name.isNotEmpty;

  /// 拼点点数（A=1 … K=13）。
  int get points => pindianPointValue(pointText);

  /// 空牌位（未出牌 / 牌背）。
  static const PindianCardData empty = PindianCardData(label: '', name: '');

  /// 解析 `HandlerUtil.cardLabel` 标签（如 `杀【黑桃7】`）。
  static PindianCardData parse(String raw) {
    final String label = raw.trim();
    final parsed = parseCardLabel(label);
    if (parsed == null) {
      // 认不出的标签（如「未出牌」）保留名字兜底，不抛异常。
      return PindianCardData(label: label, name: label);
    }
    final (String name, String suitSymbol, String pointText, bool isRed) = parsed;
    return PindianCardData(
      label: label,
      name: name,
      typeKey: CardCatalog.typeKeyOfName(name),
      suitSymbol: suitSymbol,
      pointText: pointText,
      isRed: isRed,
    );
  }

  /// 由手牌模型构造（选择拼点牌时用，牌面与手牌完全一致）。
  static PindianCardData of(CardModel card) => PindianCardData(
        label: '${card.name}【${card.suitSymbol}${card.points}】',
        name: card.name,
        typeKey: card.typeKey,
        suitSymbol: card.suitSymbol,
        pointText: card.points,
        isRed: card.isRed,
      );
}

/// 点数文本 → 拼点点数（A=1 / J=11 / Q=12 / K=13，无法识别为 0）。
int pindianPointValue(String pointText) {
  final String t = pointText.trim().toUpperCase();
  switch (t) {
    case 'A':
      return 1;
    case 'J':
      return 11;
    case 'Q':
      return 12;
    case 'K':
      return 13;
  }
  return int.tryParse(t) ?? 0;
}

/// 拼点一侧（发起者或目标）。
class PindianSide {
  const PindianSide({
    required this.name,
    required this.card,
    required this.points,
    this.bonus = 0,
  });

  /// 角色展示名（玩家名）。
  final String name;

  /// 拼点牌（真实牌面）。
  final PindianCardData card;

  /// 生效总点数（装备修正后）。
  final int points;

  /// 装备修正（如【除害】的 -1 马修正），仅展示用。
  final int bonus;
}

/// 一次拼点揭牌的结果（服务端广播里解析）。
class PindianReveal {
  const PindianReveal({
    required this.skill,
    required this.left,
    required this.right,
    required this.raw,
  });

  /// 技能名（义争 / 谣诼 / 除害 / 推弑 / 筹伐）。
  final String skill;

  /// 左侧（广播里的先手一方）。
  final PindianSide left;

  /// 右侧（广播里的后手一方）。
  final PindianSide right;

  /// 原始广播文本。
  final String raw;

  /// -1：左侧胜；1：右侧胜；0：平局（双方均「没赢」）。
  int get winner => left.points > right.points ? -1 : (right.points > left.points ? 1 : 0);

  bool get leftWin => winner == -1;

  bool get rightWin => winner == 1;
}

/// 从拼点相关广播里解析揭牌结果；不是揭牌广播返回 null。
///
/// 支持服务端现有四种播报格式：
/// - `⚔【义争】A（杀【黑桃7】，点数 7）与 B（闪【红桃J】，点数 11）拼点。`（【谣诼】同构）
/// - `【拼点结算】A 杀【黑桃7】(点数:7+装备修正=9) VS B 闪【红桃J】(点数:11)`（【除害】）
/// - `【推弑·拼点】A 杀【黑桃7】(点数 9) VS B 闪【红桃J】(点数 11)`
/// - `【筹伐·拼点】A 杀【黑桃7】(点数 9) VS B 闪【红桃J】(点数 11)`
PindianReveal? parsePindianReveal(String log) {
  final String text = log.trim();
  if (text.isEmpty) return null;

  // 形态 A：⚔【义争】/【谣诼】：A（牌，点数 N）与 B（牌，点数 N）拼点。 —— 全角括号与逗号。
  final RegExpMatch? a = RegExp(
    r'【([^】]+)】\s*(.+?)（([^（）]+)，点数\s*(\d+)）与\s*(.+?)（([^（）]+)，点数\s*(\d+)）拼点',
  ).firstMatch(text);
  if (a != null) {
    final String skill = a.group(1)!.trim();
    final PindianSide left = PindianSide(
      name: a.group(2)!.trim(),
      card: PindianCardData.parse(a.group(3)!),
      points: int.tryParse(a.group(4)!) ?? 0,
    );
    final PindianSide right = PindianSide(
      name: a.group(5)!.trim(),
      card: PindianCardData.parse(a.group(6)!),
      points: int.tryParse(a.group(7)!) ?? 0,
    );
    return PindianReveal(skill: skill, left: left, right: right, raw: text);
  }

  // 形态 B：半角括号 + `点数`（冒号可有可无：除害/义争带冒号，推弑/筹伐是 `(点数 9)`；
  // 可能带 `+装备修正=N`，其中 N 是生效总点数）。
  final RegExpMatch? b = RegExp(
    r'【([^】]*)】\s*(.+?)\s+(.+?)\(点数\s*[:：]?\s*(\d+)(?:\s*\+\s*装备修正\s*=\s*(\d+))?\)\s*(?:VS|vs)\s*(.+?)\s+(.+?)\(点数\s*[:：]?\s*(\d+)(?:\s*\+\s*装备修正\s*=\s*(\d+))?\)',
  ).firstMatch(text);
  if (b != null) {
    final String tag = b.group(1)!.trim();
    final String skill = _pindianSkillOfTag(tag);
    if (skill.isEmpty) return null;
    final int leftBase = int.tryParse(b.group(4)!) ?? 0;
    final int? leftEff = int.tryParse(b.group(5) ?? '');
    final int rightBase = int.tryParse(b.group(8)!) ?? 0;
    final int? rightEff = int.tryParse(b.group(9) ?? '');
    final PindianSide left = PindianSide(
      name: b.group(2)!.trim(),
      card: PindianCardData.parse(b.group(3)!),
      points: leftEff ?? leftBase,
      bonus: leftEff == null ? 0 : leftEff - leftBase,
    );
    final PindianSide right = PindianSide(
      name: b.group(6)!.trim(),
      card: PindianCardData.parse(b.group(7)!),
      points: rightEff ?? rightBase,
      bonus: rightEff == null ? 0 : rightEff - rightBase,
    );
    return PindianReveal(skill: skill, left: left, right: right, raw: text);
  }
  return null;
}

/// 把「拼点结算 / 推弑·拼点 / 筹伐·拼点」这类播报标签归一到技能名；不是拼点标签返回空串。
String _pindianSkillOfTag(String tag) {
  final String t = tag.trim();
  if (t.isEmpty || !t.contains('拼点')) return '';
  if (t.contains('推弑')) return '推弑';
  if (t.contains('筹伐')) return '筹伐';
  if (t.contains('结算')) return '除害';
  final String stripped = t.replaceAll('拼点', '').replaceAll('·', '').trim();
  return stripped.isEmpty ? '拼点' : stripped;
}

/// 从拼点选牌询问里提取技能名（`【义争】…` → `义争`；`【除害拼点】…` → `除害`）。
String pindianSkillOf(String prompt) {
  String name = '';
  final RegExpMatch? m = RegExp(r'【([^】]+)】').firstMatch(prompt);
  if (m != null) name = m.group(1)!.replaceAll('拼点', '').replaceAll('·', '').trim();
  if (name.isEmpty) {
    for (final String s in const <String>['义争', '谣诼', '除害', '推弑', '筹伐']) {
      if (prompt.contains(s)) {
        name = s;
        break;
      }
    }
  }
  return name.isEmpty ? '拼点' : name;
}

/// 拼点规则提示（展台下方的简短规则行）。
String pindianRuleOf(String skill) {
  switch (skill) {
    case '义争':
      return '你赢，则对方跳过下个摸牌阶段；你没赢，则你减 1 点体力上限';
    case '谣诼':
      return '你赢，则对方跳过下一个摸牌阶段；你没赢，则你弃置 2 张手牌';
    case '除害':
      return '你赢，则对方获得【除害标记】；你没赢，则未能附加除害标记';
    case '推弑':
      return '你赢，则对方非锁定技失效并视为对其使用【决斗】；你没赢，则你受到 1 点伤害且本回合【推弑】失效';
    case '筹伐':
      return '你赢，则获得对方展示的牌；你没赢，则仅获得其一张未展示手牌';
    default:
      return '双方各亮一张手牌比点数，点数大者获胜（平局双方均没赢）';
  }
}
