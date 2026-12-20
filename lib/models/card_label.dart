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
