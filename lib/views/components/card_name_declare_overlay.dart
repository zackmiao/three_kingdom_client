// 【牌名声明多选面板】CardNameDeclareOverlay
//
// 供【看破】等「声明一个/多个牌名」的技能复用；挂入 GlobalOverlays 统一浮层体系
// （金边黑底卡片 = OverlayShell；无 Intrinsic / 无模糊 / 固定安全区 / 单一滚动区）。
//
// 布局：
//   - 顶部：已选 X / 剩余额度 Y
//   - 左侧：基本牌固定纵向（杀 / 闪 / 桃 / 酒）
//   - 右侧：普通锦囊 + 延时锦囊的网格
// 交互：
//   - 同一牌名可多次点击叠加次数角标（×2、×3…），总量不超过额度；
//   - lockedNames（上次已记录过的牌名）压暗锁死，点不动；
//   - 长按已选牌名可减 1；
//   - 点【确定】回传选中的牌名列表（按 typeKey 展开：如 ['SHA', 'WU_XIE_KE_JI']；
//     同一牌名选 2 次则出现 2 次）。
//
// 回调 / 返回值统一用 typeKey（与 ConversionSpec 同一套键），
// 需要中文名时用 CardCatalog.of(key, key).name。
import 'package:flutter/material.dart';

import '../../models/card_catalog.dart';
import 'global_overlay.dart';

/// 左侧固定纵向的基本牌牌名（按需求只放 杀 / 闪 / 桃 / 酒 四项）。
const List<String> kDeclareBasicTypeKeys = <String>['SHA', 'SHAN', 'TAO', 'JIU'];

class CardNameDeclareOverlay extends StatefulWidget {
  const CardNameDeclareOverlay({
    super.key,
    required this.limit,
    this.remaining = 0,
    this.initialNames = const <String>[],
    this.lockedNames = const <String>{},
    this.allowedNames,
    this.extraNames = const <String>[],
    this.title = '声明牌名',
    this.subtitle,
    this.name = 'declare:cardname',
    this.cancellable = true,
    this.onDone,
  });

  /// 本次最多可声明的牌名总次数（额度）。
  final int limit;

  /// 顶部展示的「剩余额度」；为 0 时自动用 limit - 已选数。
  final int remaining;

  /// 初始已选（比如技能允许继承上一次声明）。
  final List<String> initialNames;

  /// 已经记录过、本次不允许再选的牌名（typeKey），压暗锁死。
  final Set<String> lockedNames;

  /// 允许选择的牌名（typeKey）；为 null 时用默认全集（基本 4 + 全部锦囊）。
  final Set<String>? allowedNames;

  /// 额外追加到右侧网格的牌名（如 火杀 / 雷杀）。
  final List<String> extraNames;

  final String title;
  final String? subtitle;
  final String name;

  /// false 时点遮罩不可关闭（必须点取消 / 确定）。
  final bool cancellable;

  /// 直接内嵌使用时（不 push）的结果回调。
  final ValueChanged<List<String>>? onDone;

  /// 通过 GlobalOverlays 打开：返回选中牌名列表（typeKey 展开），取消返回 null。
  static Future<List<String>?> open({
    int limit = 1,
    int remaining = 0,
    List<String> initialNames = const <String>[],
    Iterable<String> lockedNames = const <String>[],
    Iterable<String>? allowedNames,
    Iterable<String> extraNames = const <String>[],
    String title = '声明牌名',
    String? subtitle,
    bool cancellable = true,
  }) {
    return GlobalOverlays.instance.push<List<String>>(
      (BuildContext ctx) => CardNameDeclareOverlay(
        limit: limit,
        remaining: remaining,
        initialNames: initialNames,
        lockedNames: lockedNames.toSet(),
        allowedNames: allowedNames?.toSet(),
        extraNames: extraNames.toList(),
        title: title,
        subtitle: subtitle,
        cancellable: cancellable,
        onDone: (List<String> picked) => GlobalOverlays.instance.pop<List<String>>(picked),
      ),
      name: 'declare:cardname',
      barrierDismissible: cancellable,
    );
  }

  @override
  State<CardNameDeclareOverlay> createState() => _CardNameDeclareOverlayState();
}

class _CardNameDeclareOverlayState extends State<CardNameDeclareOverlay> {
  /// typeKey → 次数
  final Map<String, int> _counts = <String, int>{};
  late final List<String> _basicKeys;
  late final List<String> _trickKeys;

  @override
  void initState() {
    super.initState();
    // 初始已选（锁定的牌名不能预先带上）
    for (final String raw in widget.initialNames) {
      // 「杀」只有一种牌名：火杀 / 雷杀 一律并入统一的「杀」
      final String k = _foldShaKey(raw);
      if (_isLocked(k)) continue;
      _counts[k] = (_counts[k] ?? 0) + 1;
    }
    final Set<String> allowed = widget.allowedNames ?? <String>{};
    // 「杀」统一牌名：服务端 ALLOW 里可能给的是 FIRE_SHA / THUNDER_SHA，等价于允许声明「杀」
    bool ok(String key) =>
        !_derivedTrickKeys.contains(key) &&
        (widget.allowedNames == null ||
            allowed.contains(key) ||
            (key == 'SHA' &&
                (allowed.contains('FIRE_SHA') || allowed.contains('THUNDER_SHA'))));
    _basicKeys = kDeclareBasicTypeKeys.where(ok).toList();
    // 右侧网格：全部常规锦囊（普通 + 延时），剔除【奇正相生】等衍生 / 特殊牌名
    final List<String> tricks = <String>[];
    for (final MapEntry<String, CardInfo> e in CardCatalog.allEntries) {
      final bool isTrick = e.value.category == '锦囊牌' || e.value.category == '延时锦囊';
      if (isTrick && ok(e.key)) tricks.add(e.key);
    }
    // 额外牌名必须通过「锦囊牌」白名单：装备牌、以及已被「杀」吸收的 火杀 / 雷杀 一律不进牌池
    for (final String k in widget.extraNames) {
      if (_foldShaKey(k) == 'SHA') continue;
      if (_derivedTrickKeys.contains(k)) continue;
      final String cat = CardCatalog.of(k, k).category;
      if (cat != '锦囊牌' && cat != '延时锦囊') continue;
      if (!tricks.contains(k) && !_basicKeys.contains(k)) tricks.add(k);
    }
    _trickKeys = tricks;
  }

  // ---------- 「杀」牌名归一（CardNameDeclareOverlay 自带，纯本地 UI 语义） ----------

  static String _foldShaKey(String key) =>
      (key == 'FIRE_SHA' || key == 'THUNDER_SHA') ? 'SHA' : key;

  /// 不进牌池的衍生 / 特殊锦囊牌名。
  /// 【奇正相生】是本项目自定义衍生锦囊（由技能转化产生），不属于常规牌名，看破不能声明它。
  static const Set<String> _derivedTrickKeys = <String>{
    'QI_ZHENG_XIANG_SHENG',
  };

  /// 锁定判定：服务端上轮可能发来 SHA / FIRE_SHA / THUNDER_SHA 中的任意一个，
  /// 任一个被锁都等价于「杀」这一牌名被锁。
  bool _isLocked(String key) {
    final String folded = _foldShaKey(key);
    if (widget.lockedNames.contains(folded)) return true;
    if (folded == 'SHA') {
      return widget.lockedNames.contains('FIRE_SHA') ||
          widget.lockedNames.contains('THUNDER_SHA');
    }
    return false;
  }

  int get _pickedTotal {
    int n = 0;
    _counts.forEach((_, int v) => n += v);
    return n;
  }

  int get _remaining => widget.remaining > 0
      ? widget.remaining - _pickedTotal
      : widget.limit - _pickedTotal;

  void _onTap(String key) {
    if (_isLocked(key)) return;
    final int used = _pickedTotal;
    if (used >= widget.limit) {
      _toast('已达声明上限（${widget.limit} 个）');
      return;
    }
    setState(() => _counts[key] = (_counts[key] ?? 0) + 1);
  }

  void _onLongPress(String key) => _decrease(key);

  /// 右键（onSecondaryTap）：对应牌名数量 -1，最低到 0（与长按同义，桌面端更顺手）。
  void _onSecondaryTap(String key) => _decrease(key);

  void _decrease(String key) {
    if (_isLocked(key)) return;
    final int have = _counts[key] ?? 0;
    if (have <= 0) return;
    setState(() {
      if (have <= 1) {
        _counts.remove(key);
      } else {
        _counts[key] = have - 1;
      }
    });
  }

  void _confirm() {
    final List<String> out = <String>[];
    final List<String> ordered =
        <String>[..._basicKeys, ..._trickKeys, ..._counts.keys];
    final Set<String> seen = <String>{};
    for (final String k in ordered) {
      if (!seen.add(k)) continue;
      final int n = _counts[k] ?? 0;
      for (int i = 0; i < n; i++) {
        out.add(k);
      }
    }
    if (out.isEmpty) {
      _toast('请先点选要声明的牌名');
      return;
    }
    final ValueChanged<List<String>>? cb = widget.onDone;
    if (cb != null) {
      cb(out);
      return;
    }
    GlobalOverlays.instance.pop<List<String>>(out);
  }

  void _toast(String msg) {
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 1)));
  }

  @override
  Widget build(BuildContext context) {
    final int picked = _pickedTotal;
    final int remain = _remaining < 0 ? 0 : _remaining;
    return OverlayShell(
      title: widget.title,
      subtitle: widget.subtitle ?? '左键点选 +1（可重复叠加次数），右键 / 长按 -1',
      width: kOverlayMaxWidth,
      height: kOverlayMaxHeight,
      // 底部只保留一个全局【确定】按钮（不再有「清空 / 取消 / 完成」）：
      // 一次弹窗内勾完所有牌名，点【确定】统一回传；点遮罩空白处关闭 = 取消。
      actions: <Widget>[
        OverlayButton(
          label: '确定',
          width: 132,
          primary: true,
          onTap: _confirm,
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // 顶部额度条（固定 26 高，不走布局测量）
          SizedBox(
            height: 26,
            child: Row(
              children: <Widget>[
                Text(
                  '已选 $picked / 剩余额度 $remain',
                  style: TextStyle(
                    color: remain > 0 ? kOverlayGold : kOverlayDanger,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '额度 ${widget.limit} · 基本牌在左，锦囊在右',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: kOverlayMuted, fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // 左侧：基本牌固定纵向
                SizedBox(
                  width: 132,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (final String k in _basicKeys)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _buildNameTile(k, big: true),
                        ),
                    ],
                  ),
                ),
                Container(width: 1, color: kOverlayGoldDim),
                const SizedBox(width: 10),
                // 右侧：锦囊网格（单一 GridView = 单一滚动区）
                Expanded(
                  child: _trickKeys.isEmpty
                      ? const Center(
                          child: Text('没有可声明的锦囊牌名',
                              style: TextStyle(color: kOverlayMuted, fontSize: 12.5)),
                        )
                      : GridView.builder(
                          padding: EdgeInsets.zero,
                          itemCount: _trickKeys.length,
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 4,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 2.15,
                          ),
                          itemBuilder: (BuildContext context, int i) =>
                              _buildNameTile(_trickKeys[i]),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNameTile(String key, {bool big = false}) {
    final bool locked = _isLocked(key);
    final int count = _counts[key] ?? 0;
    final bool picked = count > 0;
    final CardInfo info = CardCatalog.of(key, key);
    final Color base = info.accent;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: locked ? null : () => _onTap(key),
      onLongPress: locked ? null : () => _onLongPress(key),
      // 左键 +1 / 右键 -1 / 长按 -1（桌面鼠标操作三种都支持）
      onSecondaryTap: locked ? null : () => _onSecondaryTap(key),
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: locked
              ? const LinearGradient(
                  colors: <Color>[Color(0xFF2A2A2A), Color(0xFF191919)])
              : picked
                  ? LinearGradient(colors: <Color>[
                      Color.lerp(base, kOverlayGold, 0.45)!,
                      Color.lerp(base, kOverlayInk, 0.72)!,
                    ])
                  : LinearGradient(colors: <Color>[
                      Color.lerp(base, kOverlayInk, 0.78)!,
                      Color.lerp(base, kOverlayInkDeep, 0.88)!,
                    ]),
          border: Border.all(
            color: locked
                ? const Color(0x33FFFFFF)
                : picked
                    ? kOverlayGold
                    : kOverlayGoldDim,
            width: picked ? 1.8 : 1.0,
          ),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                info.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: locked
                      ? const Color(0x66FFFFFF)
                      : picked
                          ? const Color(0xFFFFF4D6)
                          : kOverlayText,
                  fontSize: big ? 15 : 12.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: big ? 1.4 : 0.6,
                ),
              ),
            ),
            if (locked)
              const Positioned(
                right: 4,
                top: 2,
                child: Icon(Icons.lock_outline, size: 12, color: Color(0x88FFFFFF)),
              ),
            if (picked)
              Positioned(
                right: 4,
                bottom: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: const Color(0xE6FFD54F),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '×$count',
                    style: const TextStyle(
                      color: Color(0xFF2A1E05),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
