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

/// 服务端询问里的一个可选项：`key` 是回传编号，`label` 是给玩家看的文案。
class PromptOption {
  final String key;
  final String label;

  const PromptOption(this.key, this.label);
}

/// 两种编号选项格式的解析（保持出现顺序、同 key 只取第一次）：
/// 1. `0 = 基本牌，1 = 锦囊牌，2 = 装备牌`（逗号/分号/右括号/换行/竖线分隔）；
/// 2. `|0~基本牌|1~锦囊牌`（竖线分段的机读载荷，如【讨灭】的选项尾串）。
List<PromptOption> parsePromptOptions(String? raw) {
  if (raw == null || raw.isEmpty) return const <PromptOption>[];
  final List<({int at, String key, String label})> hits = <({int at, String key, String label})>[];
  final RegExp eq = RegExp(r'(\d+)\s*=\s*([^，,；;))）\n|]+)');
  for (final Match m in eq.allMatches(raw)) {
    hits.add((at: m.start, key: m.group(1)!, label: m.group(2)!.trim()));
  }
  final RegExp tilde = RegExp(r'(?:^|\|)\s*(\d+)\s*~\s*([^|\n]+)');
  for (final Match m in tilde.allMatches(raw)) {
    hits.add((at: m.start, key: m.group(1)!, label: m.group(2)!.trim()));
  }
  hits.sort((a, b) => a.at.compareTo(b.at));
  final List<PromptOption> out = <PromptOption>[];
  final Set<String> seen = <String>{};
  for (final h in hits) {
    if (h.label.isEmpty || !seen.add(h.key)) continue;
    out.add(PromptOption(h.key, h.label));
  }
  return out;
}

/// 「这条选项文案是不是在描述一张**具体的牌**（牌区里的某张实体牌）」。
///
/// 只有这些才算：`手牌 · ♠5 杀` / `装备 · 青釭剑` 这类带区名分隔符的；
/// 带花色符号（♠♥♣♦）的；以及带【牌名】的。像「装备牌」「手牌」这类**牌类型 /
/// 区域名枚举**（【让节】要选 基本牌 / 锦囊牌 / 装备牌）不算具体牌，必须走
/// 可点击的文字选项条，不能被当成「去手牌区点牌」的询问。
bool isConcreteCardOptionLabel(String label) {
  final String s = label.trim();
  if (s.isEmpty) return false;
  if (RegExp(r'^(手牌|装备)\s*[·•・:：\-]').hasMatch(s)) return true;
  if (s.contains('♠') || s.contains('♥') || s.contains('♣') || s.contains('♦')) {
    return true;
  }
  if (s.contains('【')) return true;
  return false;
}

/// 询问文本是否属于「让玩家去手牌区 / 装备区点实体牌」的选牌交互。
/// 通用编号选项（0 = 基本牌，1 = 锦囊牌，2 = 装备牌）不算。
bool isCardPickPromptData(String? raw) {
  for (final PromptOption o in parsePromptOptions(raw)) {
    if (isConcreteCardOptionLabel(o.label)) return true;
  }
  return false;
}

/// 通用【背水】选项识别：文案以「背水」开头（如 `背水：同时执行【1】【2】`）。
/// 任意技能只要在服务端询问里用 `|2~背水：…` 这种格式，就会自动获得
/// AncientChoiceOption 的 BEISHUI 华丽样式，不必每个武将单独硬编码。
bool isBeishuiOptionLabel(String? label) {
  final String t = (label ?? '').trimLeft();
  return t.startsWith('背水');
}

/// 把「背水：说明」拆成主标题 `背水` 和副标题（冒号/破折号后的说明）。
/// 不认识的文案返回 null；只有「背水」两个字时 subtitle 为 null。
({String label, String? subtitle})? splitBeishuiOptionLabel(String raw) {
  final String t = raw.trim();
  if (!t.startsWith('背水')) return null;
  String rest = t.substring(2).trim();
  rest = rest.replaceFirst(RegExp(r'^[：:\-—\s]+'), '');
  return (label: '背水', subtitle: rest.isEmpty ? null : rest);
}
