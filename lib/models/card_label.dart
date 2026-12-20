/// 服务端 `HandlerUtil.cardLabel` 产出的文字标签解析：
/// 形如 `仁王盾【草花K】`、`杀【黑桃7】`、`闪【红桃J】`、`马【方片10】`。
///
/// 返回 `(牌名, 花色符号, 点数, 是否红色)`；解析失败返回 `null`。
(String, String, String, bool)? parseCardLabel(String label) {
  final m = RegExp(r'^(.*?)【(黑桃|红桃|草花|方片)(10|[2-9AJQK])】$')
      .firstMatch(label.trim());
  if (m == null) return null;
  const Map<String, String> suitChar = <String, String>{
    '黑桃': '♠',
    '红桃': '♥',
    '草花': '♣',
    '方片': '♦',
  };
  final String suit = m.group(2)!;
  return (
    m.group(1)!.trim(),
    suitChar[suit]!,
    m.group(3)!,
    suit == '红桃' || suit == '方片',
  );
}

/// 花色归一化为服务端键：`SPADE / HEART / CLUB / DIAMOND`。
///
/// 同时接受 `Suit.name()`、中文花色（黑桃…）与牌面符号（♠…）；
/// 无法识别时返回空串（调用方按黑桃兜底显示）。
String suitKeyOf(String raw) {
  final String t = raw.trim().toUpperCase();
  if (t.isEmpty) return '';
  if (t == 'SPADE' || t == '黑桃' || t == '♠') return 'SPADE';
  if (t == 'HEART' || t == '红桃' || t == '♥') return 'HEART';
  if (t == 'CLUB' || t == '梅花' || t == '草花' || t == '♣') return 'CLUB';
  if (t == 'DIAMOND' || t == '方片' || t == '方块' || t == '♦') return 'DIAMOND';
  return '';
}

/// 花色键 / 中文花色 / 符号 → 牌面符号（♠♥♣♦）。
String suitSymbolOf(String raw) {
  switch (suitKeyOf(raw)) {
    case 'SPADE':
      return '♠';
    case 'HEART':
      return '♥';
    case 'CLUB':
      return '♣';
    case 'DIAMOND':
      return '♦';
  }
  return raw.trim().isEmpty ? '♠' : raw.trim();
}

/// 是否红色花色（红桃 / 方片）。
bool isRedSuit(String raw) {
  final String k = suitKeyOf(raw);
  return k == 'HEART' || k == 'DIAMOND';
}

/// 点数文本：服务端可能给 1~13 数字，也可能直接给 A / J / Q / K。
String pointTextOf(String raw) {
  switch (raw.trim()) {
    case '1':
      return 'A';
    case '11':
      return 'J';
    case '12':
      return 'Q';
    case '13':
      return 'K';
  }
  return raw.trim();
}
