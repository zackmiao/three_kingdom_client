part of '../game_room_screen.dart';

/// 牌桌内的「本地身份标记」交互。
///
/// 身份场的非主公身份由服务端以 `HIDDEN` 下发，客户端只做玩家自己的猜测标记，
/// 不参与任何结算；真正的选将 / 抢地主流程在独立的 `HeroSelectScreen` 里完成。
extension _GameRoomRolesExt on _GameRoomScreenState {
  /// 本地身份标记：HIDDEN 的玩家点击角标在 未知 → 忠 → 反 → 内 之间循环
  void _cycleRoleMark(String playerId) {
    const order = ['', '忠', '反', '内'];
    final cur = _roleMarks[playerId] ?? '';
    final next = order[(order.indexOf(cur) + 1) % order.length];
    _refresh(() {
      if (next.isEmpty) {
        _roleMarks.remove(playerId);
      } else {
        _roleMarks[playerId] = next;
      }
    });
  }
}
