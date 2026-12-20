/// 双将名称（【十常侍·结党】等）。
///
/// 服务端可能下发 `张让·赵忠`（整串写在武将名里），也可能把副将单独放在
/// `SUBHERO:` 段或对手字段里。这里统一拆成「主将 / 副将」，牌桌名条、左侧竖排名
/// 与双拼立绘都基于它渲染；单将时 [hasSub] 为 false，渲染与旧版完全一致。
class DualHeroName {
  const DualHeroName({required this.main, this.sub = ''});

  final String main;
  final String sub;

  bool get hasSub => sub.isNotEmpty;
  bool get isEmpty => main.isEmpty && sub.isEmpty;

  /// 「张让 · 赵忠」；单将时就是武将名本身。
  String get display => hasSub ? '$main · $sub' : main;

  /// 双将分隔符（`张让·赵忠` / `张让+赵忠` / `张让/赵忠` 都认）。
  static final RegExp _separator = RegExp(r'\s*[·・•+＋&＆/／]\s*');

  /// 形态后缀不是副将：`谋诸葛亮·觉醒` 这类第二形态立绘名必须保持单将。
  static const Set<String> _formSuffixes = <String>{
    '觉醒',
    '使命',
    '变身',
    '形态',
  };

  /// 解析双将名；[subHero] 是服务端显式下发的副将名（可空，优先采用）。
  static DualHeroName of(String hero, {String subHero = ''}) {
    final String h = hero.trim();
    String explicit = subHero.trim();
    // 容忍 `·赵忠` 这类带前缀分隔符的写法
    explicit = explicit.replaceFirst(RegExp(r'^[·・•+＋&＆/／]\s*'), '').trim();

    if (explicit.isNotEmpty) {
      String main = h;
      // hero 里已经写成了「张让·赵忠」时不要再拼一遍
      final parts = h.split(_separator).map((e) => e.trim()).toList();
      if (parts.length >= 2 && parts.last == explicit) {
        main = parts.sublist(0, parts.length - 1).join('·').trim();
      }
      return DualHeroName(main: main, sub: explicit);
    }

    if (h.isEmpty) return const DualHeroName(main: '');

    final List<String> parts = h.split(_separator).map((e) => e.trim()).toList();
    if (parts.length < 2) return DualHeroName(main: h);

    final String main = parts.first;
    final String sub = parts.sublist(1).join('·');
    if (main.isEmpty || sub.isEmpty) return DualHeroName(main: h);
    // 形态后缀（觉醒/使命…）不是双将
    if (_formSuffixes.contains(sub)) return DualHeroName(main: h);
    // 副将名太长时大概率是别的东西（称号/技能名），按单将处理
    if (sub.length > 4) return DualHeroName(main: h);
    return DualHeroName(main: main, sub: sub);
  }
}
