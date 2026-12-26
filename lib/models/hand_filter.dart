import 'card_catalog.dart';
import 'card_model.dart';

/// 手牌区检索/分类视图的快捷分类。
enum HandFilterKind {
  all('全部'),
  sha('杀'),
  shan('闪'),
  taoJiu('桃/酒'),
  trick('锦囊'),
  equip('装备'),
  red('红牌'),
  black('黑牌');

  const HandFilterKind(this.label);

  final String label;
}

/// 手牌检索/分类过滤的纯函数（独立于 UI，便于单元测试）。
class HandFilter {
  HandFilter._();

  /// 转化牌按最终牌名归类（如红牌【武圣】当【杀】）；否则沿用原牌。
  static String effectiveTypeKey(CardModel card) {
    final transformed = card.asTransformed;
    if (transformed.isNotEmpty && transformed != 'NONE') {
      final key = CardCatalog.typeKeyOfName(transformed);
      if (key != null) return key;
    }
    return card.typeKey;
  }

  static String effectiveName(CardModel card) {
    final key = effectiveTypeKey(card);
    return CardCatalog.of(key, card.name).name;
  }

  static bool _isShaType(String key) =>
      key == 'SHA' || key == 'FIRE_SHA' || key == 'THUNDER_SHA';

  static bool matchesKind(CardModel card, HandFilterKind kind) {
    if (kind == HandFilterKind.all) return true;
    switch (kind) {
      case HandFilterKind.sha:
        return _isShaType(effectiveTypeKey(card));
      case HandFilterKind.shan:
        return effectiveTypeKey(card) == 'SHAN';
      case HandFilterKind.taoJiu:
        final key = effectiveTypeKey(card);
        return key == 'TAO' || key == 'JIU';
      case HandFilterKind.trick:
        return CardCatalog.of(effectiveTypeKey(card), card.name).category.contains('锦囊');
      case HandFilterKind.equip:
        return CardCatalog.isEquip(effectiveTypeKey(card));
      case HandFilterKind.red:
        return card.isRed;
      case HandFilterKind.black:
        return !card.isRed;
      case HandFilterKind.all:
        return true;
    }
  }

  /// 中文花色全名（用于关键字搜索，如 “黑桃7”）。
  static String suitCn(String suitKey) {
    switch (suitKey.toUpperCase()) {
      case 'SPADE':
      case '黑桃':
        return '黑桃';
      case 'HEART':
      case '红桃':
        return '红桃';
      case 'CLUB':
      case '梅花':
      case '草花':
        return '梅花';
      case 'DIAMOND':
      case '方块':
      case '方片':
        return '方块';
      default:
        return '';
    }
  }

  /// 关键字匹配：牌名片段 / 点数 / 花色（符号或中文）/ 红黑颜色，支持组合如 “黑桃7”“♠K”。
  static bool matchesQuery(CardModel card, String query) {
    final raw = query.trim().toLowerCase();
    if (raw.isEmpty) return true;

    final key = effectiveTypeKey(card);
    final name = CardCatalog.of(key, card.name).name.toLowerCase();
    if (name.contains(raw) || card.name.toLowerCase().contains(raw)) return true;

    final norm = raw.replaceAll(RegExp(r'\s+'), '');
    final symbol = card.suitSymbol;
    final cn = suitCn(card.suitKey);
    final points = card.points.toLowerCase();

    if (norm == '红' || norm == '红色') return card.isRed;
    if (norm == '黑' || norm == '黑色') return !card.isRed;

    final hitSuit = (cn.isNotEmpty && norm.contains(cn)) ||
        norm.contains(symbol) ||
        (symbol == '♣' && norm.contains('梅花')) ||
        (symbol == '♦' && (norm.contains('方块') || norm.contains('方片')));
    if (hitSuit) {
      final rest = norm
          .replaceAll(cn, '')
          .replaceAll(symbol, '')
          .replaceAll('梅花', '')
          .replaceAll('方块', '')
          .replaceAll('方片', '');
      if (rest.isEmpty || rest == points) return true;
    }

    // 纯点数（A/2..10/J/Q/K）或纯花色符号
    if (points == norm) return true;
    if (symbol == norm) return true;
    return false;
  }

  /// 按分类 + 关键字过滤（保持原顺序，保留 card.index）。
  static List<CardModel> apply(
    List<CardModel> cards,
    HandFilterKind kind,
    String query,
  ) {
    if (kind == HandFilterKind.all && query.trim().isEmpty) return cards;
    return [
      for (final c in cards)
        if (matchesKind(c, kind) && matchesQuery(c, query)) c,
    ];
  }
}
