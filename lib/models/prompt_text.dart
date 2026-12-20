/// 把服务端询问原文清洗成「给玩家看的提示文案」。
///
/// 服务端很多询问把机读载荷直接拼在人类可读句子后面，这里统一剥掉：
/// 1. `[[...]]` 结构化标记（`[[COUNT:0-2]]`、`[[CHAINJUDGE:…]]`、`[[SEATSWAP:…]]` 等）；
/// 2. 选项 / 候选载荷：`|CAND|…`、`|TRICK|…`、`|LIMIT:…`、`|LOCK:…`、`|ALLOW:…`、
///    `|ORDER:…`，以及 `|0~选项|1~选项|2~选项` 这类选项串
///    （例：【讨灭】的提示原文末尾带着整串 `|0~令此伤害 +1|1~获得…|2~背水…`，
///    选项本体已经进了古风选项面板 / 底部选项条，底部横幅只该留人类可读的那句）。
///
/// 注意：形如 `0 = 放弃，1 = 确认` 的「编号 = 说明」确认句**不在此处裁剪**
/// （那是给人看的，且 [_isConfirmAsk] 依赖它判断确认态）。
String cleanAskPrompt(String? raw) {
  if (raw == null || raw.isEmpty) return '';
  var t = raw.replaceAll(RegExp(r'\s*\[\[[^\]]*\]\]'), '');
  final m = RegExp(r'\|\s*(?:CAND|TRICK|LIMIT|LOCK|ALLOW|ORDER)\b|(?:^|\|)\s*\d+~')
      .firstMatch(t);
  if (m != null) t = t.substring(0, m.start);
  return t.replaceAll(RegExp(r'[|：:，,\s]+$'), '').trim();
}
