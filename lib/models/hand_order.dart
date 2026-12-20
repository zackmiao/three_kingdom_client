import 'card_model.dart';

/// 手牌本地顺序工具（纯函数，供 GameRoomScreen 与回归测试复用）。
///
/// 手动理牌（横向拖拽换位）、「按类型 / 按点数」排序后，把顺序记到
/// `order`（cardId 列表，左→右）。之后收到服务端 SYNC_STATE 的新手牌列表时：
/// * 仍存在的牌保留玩家排好的相对位置；
/// * 新摸到的牌追加到右侧；
/// * 已打出 / 被弃置的牌自动移除；
/// 绝不被服务端下发的顺序粗暴覆盖。
class HandOrder {
  HandOrder._();

  /// 服务端手牌更新后调和本地顺序（原地修改 [order]）。
  static void reconcile(List<CardModel> cards, List<int> order) {
    final Set<int> ids = cards.map((CardModel c) => c.cardId).toSet();
    order.removeWhere((int id) => !ids.contains(id));
    final Set<int> known = order.toSet();
    for (final CardModel c in cards) {
      if (known.add(c.cardId)) order.add(c.cardId);
    }
  }

  /// 按本地顺序映射出展示用的手牌列表；不在 [order] 里的牌按原顺序追加到末尾。
  static List<CardModel> apply(List<CardModel> cards, List<int> order) {
    if (order.isEmpty || cards.length <= 1) return cards;
    final Map<int, CardModel> byId = <int, CardModel>{
      for (final CardModel c in cards) c.cardId: c,
    };
    final List<CardModel> out = <CardModel>[];
    final Set<int> used = <int>{};
    for (final int id in order) {
      final CardModel? c = byId[id];
      if (c != null && used.add(id)) out.add(c);
    }
    for (final CardModel c in cards) {
      if (!used.contains(c.cardId)) out.add(c);
    }
    return out;
  }
}
