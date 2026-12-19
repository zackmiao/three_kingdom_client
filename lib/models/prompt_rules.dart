/// 服务端「询问应答」提示串的判定规则。
///
/// 服务端提示统一为自然语言，不再出现 PASS / 编号等协议字样：
/// - 南蛮入侵：`【南蛮入侵】请打出一张【杀】抵抗（不选则直接跳过）:`
/// - 决斗：    `【决斗】A 对你发起决斗，请打出 1 张【杀】回应（不选则直接跳过）:`
/// - 万箭齐发：`【万箭齐发】请打出一张【闪】抵挡（不选则直接跳过）:`
/// - 普通杀：  `【响应阶段】A 对你使用了【杀】，请打出一张【闪】响应（1/1，不打出请点【取消】）:`
/// - 火攻：    `【火攻】请弃置一张【红桃】手牌以造成 1 点火焰伤害（不选则直接跳过）:`
///
/// 早期客户端只认 `打出【杀】` / `一张【杀】` / `视为【杀】` 三种写法，
/// 导致决斗提示（`请打出 1 张【杀】回应`）没被识别，响应阶段手牌全亮、误点即判失败。
/// 因此这里同时接受「回应 / 响应 / 抵抗 / 抵挡 / 打出」等动词。
library;

/// 该提示是否要求「打出一张【杀】」。
bool promptAsksSha(String prompt) {
  if (!prompt.contains('【杀】')) return false;
  // 「视为【杀】」优先：龙胆/武圣的转换提示里可能同时出现【闪】
  if (prompt.contains('视为【杀】')) return true;
  if (prompt.contains('【闪】')) return false;
  return prompt.contains('打出') ||
      prompt.contains('抵抗') ||
      prompt.contains('回应') ||
      prompt.contains('响应');
}

/// 该提示是否要求「打出一张【闪】」。
bool promptAsksShan(String prompt) {
  if (!prompt.contains('【闪】')) return false;
  return prompt.contains('打出') ||
      prompt.contains('抵挡') ||
      prompt.contains('回应') ||
      prompt.contains('响应');
}
