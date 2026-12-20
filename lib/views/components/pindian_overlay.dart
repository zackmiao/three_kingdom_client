import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/card_model.dart';
import '../../models/pindian_data.dart';
import 'card_face.dart';
import 'global_overlay.dart';

/// 拼点展台所处阶段。
enum _PindianPhase {
  /// 选择拼点牌（我在手牌区点一张）。
  pick,

  /// 已出牌，等待对方出牌（我方牌面亮出 / 对方牌背 + 规则提示）。
  waiting,

  /// 双方同步揭牌 + 赢 / 没赢 盖章。
  reveal,

  /// 平滑收起，两张拼点牌移入中央弃牌区。
  closing,
}

/// 全局拼点状态桥：把「拼点揭牌 / 拼点取消」广播异步送进已经打开的拼点展台。
///
/// 展台自己负责三阶段演出（出牌等待 → 同步揭牌 → 签约盖章 → 收起弃牌）；
/// `game_room_state.dart` 的 `_parseBroadcastLog` 解析到拼点播报时调
/// [applyReveal] / [cancelRound] 即可推进，不依赖任何页面级 setState。
class PindianStage extends ChangeNotifier {
  PindianStage._();

  static final PindianStage instance = PindianStage._();

  /// 拼点展台当前是否打开。
  bool open = false;

  /// 最近一次揭牌结果；新一轮开始时清空。
  PindianReveal? reveal;

  /// 拼点是否被取消 / 无法进行。
  bool cancelled = false;

  /// 我在底部真实手牌区点选的拼点牌（只用于展台「我方牌槽」展示）。
  CardModel? picked;

  /// 我是否已经按下【确定】把拼点牌回包给服务端。
  bool submitted = false;

  /// 事件序号（每轮 / 每次事件自增）。
  int serial = 0;

  /// 底部真实手牌区点选 / 取消选中：同步到展台，展台不内嵌任何自己的手牌。
  void setPicked(CardModel? card) {
    picked = card;
    submitted = false;
    serial++;
    if (open) notifyListeners();
  }

  /// 已点【确定】回包：展台进入「等待对方出牌」。
  void markSubmitted() {
    submitted = true;
    serial++;
    if (open) notifyListeners();
  }

  /// 新一轮拼点开始（展台 initState 调用；不发通知）。
  void beginRound() {
    reveal = null;
    cancelled = false;
    picked = null;
    submitted = false;
    serial++;
  }

  /// 收到揭牌广播。
  void applyReveal(PindianReveal r) {
    reveal = r;
    cancelled = false;
    serial++;
    if (open) notifyListeners();
  }

  /// 拼点取消 / 无法进行：让展台收起。
  void cancelRound() {
    cancelled = true;
    serial++;
    if (open) notifyListeners();
  }

  /// 展台销毁：复位。
  void endRound() {
    open = false;
    reveal = null;
    cancelled = false;
    picked = null;
    submitted = false;
  }
}

/// 全局拼点界面（【义争】【谣诼】【除害】【推弑】【筹伐】等共用）。
///
/// 三阶段演出：
/// 1. **出牌等待**：玩家在底部**真实手牌区**点选一张拼点牌（高亮上浮），
///    展台只展示我方牌槽 / 对手牌背 / 规则与【确定】【取消】，绝不内嵌一份手牌；
///    点【确定】回包后我方牌面亮出，对手侧显示古风牌背，等待对方出牌；
/// 2. **同步揭牌**：双方拼点牌同时亮出真实 5:7 牌面（点数 / 花色 / 牌画）；
/// 3. **胜负盖章**：点数大的一方牌面中央叠印绿色「赢」，点数小的一方叠印暗红「没赢」
///    （平局双方均「没赢」），停留约 1.2 秒后平滑收起，两张牌移入中央弃牌区。
///
/// 展台只占牌桌上半部（`scrim:false`，点击穿透），底部 26% 的手牌区完全露出。
/// 返回 Future 在展台收起时完成；选牌通过 [onConfirm] 回调（由调用方发送服务端应答）。
class PindianOverlay extends StatefulWidget {
  const PindianOverlay({
    super.key,
    required this.title,
    required this.onConfirm,
    required this.onCancel,
    this.rule = '',
    this.prompt = '',
    this.myName = '',
    this.seconds,
    this.totalSeconds = 0,
  });

  /// 居中标题的技能名（如「义争」「除害」「拼点」）。
  final String title;

  /// 拼点规则提示（展台下方一行）。
  final String rule;

  /// 服务端发来的原始询问文本（用于识别我是否为目标的副标题 / 对手名）。
  final String prompt;

  /// 我的玩家名（用于竖排名牌）。
  final String myName;

  /// 房间倒计时（ValueNotifier），只驱动读条自身，不重建整棵树。
  final ValueListenable<int>? seconds;

  /// 倒计时总秒数（测试模式为 0 时不启用读条）。
  final int totalSeconds;

  /// 已点【确定】：由调用方把底部手牌区选中的拼点牌回包给服务端。
  final VoidCallback onConfirm;

  /// 放弃拼点（点【放弃拼点】或倒计时归零）。
  final VoidCallback onCancel;

  /// 全局浮层栈中的名字（供 `_pinnedOverlay` 保护，避免被 stale purge 清掉）。
  static const String overlayName = 'skill:拼点';

  static Future<void> show(
    BuildContext context, {
    required String title,
    required VoidCallback onConfirm,
    required VoidCallback onCancel,
    String rule = '',
    String prompt = '',
    String myName = '',
    ValueListenable<int>? seconds,
    int totalSeconds = 0,
  }) {
    return GlobalOverlays.instance.push<void>(
      (_) => PindianOverlay(
        title: title,
        rule: rule,
        prompt: prompt,
        myName: myName,
        seconds: seconds,
        totalSeconds: totalSeconds,
        onConfirm: onConfirm,
        onCancel: onCancel,
      ),
      name: overlayName,
      // 不铺全屏遮罩：底部真实手牌区必须保持可点，玩家直接在手牌区选牌。
      scrim: false,
      barrierDismissible: false,
    );
  }

  @override
  State<PindianOverlay> createState() => _PindianOverlayState();
}

class _PindianOverlayState extends State<PindianOverlay> {
  _PindianPhase _phase = _PindianPhase.pick;
  PindianReveal? _reveal;
  CardModel? _myCard;
  bool _showStamp = false;

  /// 本展台创建的延时任务（拆台时全部取消，避免整场越打越卡）。
  final Set<Timer> _timers = <Timer>{};
  Timer? _guardTimer;

  bool get _iAmTarget =>
      widget.prompt.contains('对你发起拼点') || widget.prompt.contains('对你发动');

  String get _opponentNameBeforeReveal {
    final RegExpMatch? m =
        RegExp(r'【[^】]*】\s*(.+?)\s*(?:对你发起拼点|对你发动【)').firstMatch(widget.prompt);
    final String n = m?.group(1)?.trim() ?? '';
    return n.isEmpty ? '对手' : n;
  }

  @override
  void initState() {
    super.initState();
    PindianStage.instance.open = true;
    PindianStage.instance.beginRound();
    PindianStage.instance.addListener(_onStage);
    widget.seconds?.addListener(_onSeconds);
  }

  @override
  void dispose() {
    widget.seconds?.removeListener(_onSeconds);
    PindianStage.instance.removeListener(_onStage);
    PindianStage.instance.endRound();
    for (final Timer t in _timers) {
      t.cancel();
    }
    _timers.clear();
    _guardTimer?.cancel();
    super.dispose();
  }

  void _at(int ms, VoidCallback fn) {
    late final Timer timer;
    timer = Timer(Duration(milliseconds: ms), () {
      _timers.remove(timer);
      if (!mounted) return;
      fn();
    });
    _timers.add(timer);
  }

  /// 拼点广播到达：取消 → 直接收起；揭牌 → 进入揭幕盖章阶段。
  ///
  /// 底部真实手牌区的点选 / 取消选中 / 【确定】回包都通过 [PindianStage] 同步过来，
  /// 展台自身不持有任何可点击手牌。
  void _onStage() {
    if (!mounted) return;
    final PindianStage stage = PindianStage.instance;
    if (stage.cancelled) {
      _closeOverlay();
      return;
    }
    final bool submittedNow = stage.submitted && _phase == _PindianPhase.pick && stage.picked != null;
    if (stage.picked != _myCard || submittedNow) {
      setState(() {
        _myCard = stage.picked;
        if (submittedNow) {
          _phase = _PindianPhase.waiting;
        }
      });
      if (submittedNow) {
        _guardTimer?.cancel();
        _guardTimer = Timer(const Duration(seconds: 25), _closeOverlay);
      }
    }
    final PindianReveal? r = stage.reveal;
    if (r != null && (_phase == _PindianPhase.pick || _phase == _PindianPhase.waiting)) {
      _startReveal(r);
    }
  }

  /// 选牌阶段倒计时归零：自动收起（服务端超时会按 PASS 处理）。
  void _onSeconds() {
    if (!mounted) return;
    if (_phase != _PindianPhase.pick) return;
    if (widget.totalSeconds <= 0) return;
    final int left = widget.seconds?.value ?? widget.totalSeconds;
    if (left <= 0) _closeOverlay();
  }

  void _closeOverlay() {
    if (!mounted) return;
    if (GlobalOverlays.instance.topName == PindianOverlay.overlayName) {
      GlobalOverlays.instance.pop<void>();
    }
  }

  /// 【确定】：把底部真实手牌区已选中的牌回包（由调用方发送），随后展台等待对方出牌。
  void _confirmPick() {
    if (_phase != _PindianPhase.pick) return;
    if (PindianStage.instance.picked == null) return;
    widget.onConfirm();
  }

  void _cancelPick() {
    if (_phase != _PindianPhase.pick) return;
    widget.onCancel();
    _closeOverlay();
  }

  void _startReveal(PindianReveal r) {
    _guardTimer?.cancel();
    _guardTimer = null;
    setState(() {
      _reveal = r;
      _phase = _PindianPhase.reveal;
      _showStamp = false;
    });
    // 揭牌后 550ms 盖章（停留 1.2s），再 480ms 平滑收起。
    _at(550, () {
      if (!mounted) return;
      setState(() => _showStamp = true);
    });
    _at(550 + 1200, () {
      if (!mounted) return;
      setState(() => _phase = _PindianPhase.closing);
    });
    _at(550 + 1200 + 480, _closeOverlay);
  }

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);
    final double w = screen.width * 0.94 > 1080 ? 1080 : screen.width * 0.94;
    // 只占牌桌上半部：底部 26% 的真实手牌区必须完整露出，供玩家直接点选拼点牌。
    final double fraction = screen.height < 600 ? 0.5 : 0.58;
    final double h = (screen.height * fraction).clamp(220.0, 640.0).toDouble();
    final bool picking = _phase == _PindianPhase.pick;
    final bool canConfirm = picking && _myCard != null;

    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: SizedBox(
          width: w,
          height: h,
          child: Container(
            decoration: BoxDecoration(
              color: kOverlayInk,
              border: Border.all(color: kOverlayGold, width: 1.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // 顶部居中技能名标题（`技能名 ▾`）
                SizedBox(
                  height: 44,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: kOverlayGold,
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(Icons.arrow_drop_down, color: kOverlayGold, size: 24),
                    ],
                  ),
                ),
                Container(height: 1, color: kOverlayGoldDim),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
                    child: Column(
                      children: <Widget>[
                        Expanded(
                          child: LayoutBuilder(
                            builder: (BuildContext context, BoxConstraints box) =>
                                _buildArena(box),
                          ),
                        ),
                        if (picking) ...<Widget>[
                          const SizedBox(height: 4),
                          const Text(
                            '请在下方手牌区点选一张牌（高亮上浮），再点【确定】拼点',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: kOverlayMuted, fontSize: 12),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (_phase == _PindianPhase.waiting)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(24, 2, 24, 0),
                    child: Text(
                      '等待对方出牌…',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: kOverlayMuted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                if (widget.rule.isNotEmpty && _phase != _PindianPhase.closing)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
                    child: Text(
                      widget.rule,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: kOverlayText, fontSize: 12.5),
                    ),
                  ),
                if (picking)
                  _PindianCountdownStrip(
                    seconds: widget.seconds,
                    totalSeconds: widget.totalSeconds,
                  ),
                if (picking)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 6, 24, 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        OverlayButton(
                          label: '取消',
                          width: 112,
                          danger: true,
                          onTap: _cancelPick,
                        ),
                        const SizedBox(width: 12),
                        OverlayButton(
                          label: '确定',
                          width: 132,
                          primary: true,
                          onTap: canConfirm ? _confirmPick : null,
                        ),
                      ],
                    ),
                  )
                else
                  const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildArena(BoxConstraints box) {
    final double W = box.maxWidth.isFinite ? box.maxWidth : 720.0;
    final double H = box.maxHeight.isFinite ? box.maxHeight : 320.0;
    // 两侧布局：[竖排武将名 24] + 8 + 牌 + [VS 62] + [竖排武将名 24] + 8 + 牌
    const double nameW = 24.0;
    const double gap = 8.0;
    const double vsW = 62.0;
    double cardH = (H - 12).clamp(56.0, 300.0).toDouble();
    double cardW = cardH * 5 / 7;
    final double availW = W - 2 * nameW - 2 * gap - vsW;
    if (2 * cardW > availW) {
      cardW = (availW / 2).clamp(40.0, cardW);
      cardH = cardW * 7 / 5;
    }
    final bool closing = _phase == _PindianPhase.closing;

    final Widget arena = Stack(
      alignment: Alignment.center,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(
              child: Center(child: _buildFighter(left: true, cardW: cardW, cardH: cardH)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                'VS',
                style: TextStyle(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.85),
                  fontSize: (cardH * 0.16).clamp(14.0, 30.0).toDouble(),
                  fontWeight: FontWeight.w900,
                  fontStyle: FontStyle.italic,
                  letterSpacing: 1.5,
                ),
              ),
            ),
            Expanded(
              child: Center(child: _buildFighter(left: false, cardW: cardW, cardH: cardH)),
            ),
          ],
        ),
        if (closing) _buildDiscardZone(),
      ],
    );

    return AnimatedOpacity(
      opacity: closing ? 0.0 : 1.0,
      duration: const Duration(milliseconds: 440),
      curve: Curves.easeInCubic,
      child: AnimatedScale(
        scale: closing ? 0.72 : 1.0,
        duration: const Duration(milliseconds: 440),
        curve: Curves.easeInCubic,
        child: arena,
      ),
    );
  }

  Widget _buildFighter({required bool left, required double cardW, required double cardH}) {
    final PindianReveal? reveal = _reveal;
    final bool preReveal = reveal == null;
    final PindianSide? side = preReveal ? null : (left ? reveal.left : reveal.right);
    final bool mine = left ? !_iAmTarget : _iAmTarget;

    final String name = preReveal
        ? (mine ? (widget.myName.isEmpty ? '你' : widget.myName) : _opponentNameBeforeReveal)
        : (side?.name ?? '');
    final bool isMe = preReveal && mine;

    PindianCardData? face;
    if (preReveal) {
      if (mine && _myCard != null) face = PindianCardData.of(_myCard!);
    } else if (side != null && side.card.hasCard) {
      face = side.card;
    }
    final bool showBack = preReveal && _phase == _PindianPhase.waiting && !mine;
    final bool showStamp = !preReveal && _showStamp && _phase == _PindianPhase.reveal;
    final bool stampedWin = reveal != null && reveal.winner == (left ? -1 : 1);

    final Widget slot;
    if (face != null) {
      slot = Stack(
        alignment: Alignment.center,
        children: <Widget>[
          _face(face, cardW, cardH),
          if (showStamp) _stamp(stampedWin),
        ],
      );
    } else if (showBack) {
      slot = _cardBack(cardW, cardH);
    } else {
      final String label = preReveal
          ? (mine ? '请选择拼点牌' : '对方待出牌')
          : '未出牌';
      slot = _emptySlot(cardW, cardH, label);
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        _nameColumn(name, highlight: isMe),
        const SizedBox(width: 8),
        slot,
      ],
    );
  }

  Widget _nameColumn(String name, {required bool highlight}) {
    final List<String> chars = name.isEmpty ? const <String>['？'] : name.split('');
    return SizedBox(
      width: 24,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          for (final String ch in chars.take(6))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1.5),
              child: Text(
                ch,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: highlight ? const Color(0xFFFFE9A8) : kOverlayText,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 真实拼点牌牌面（含点数 / 花色 / 牌画）。
  Widget _face(PindianCardData card, double w, double h) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x77000000), blurRadius: 10, offset: Offset(0, 4)),
        ],
      ),
      child: CardFace(
        typeKey: card.typeKey ?? '',
        name: card.name,
        suitSymbol: card.suitSymbol,
        points: card.pointText,
        isRed: card.isRed,
        index: 0,
        showIndex: false,
        width: w,
        height: h,
      ),
    );
  }

  /// 古风牌背（对手未揭牌时）。
  Widget _cardBack(double w, double h) {
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF4A2412), Color(0xFF2A1409), Color(0xFF3A1B0D)],
        ),
        border: Border.all(color: kOverlayGold, width: 1.6),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 4)),
        ],
      ),
      child: Center(
        child: Container(
          width: w * 0.56,
          height: w * 0.56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0x33140A04),
            border: Border.all(color: const Color(0x99D4AF37), width: 1.4),
          ),
          child: Text(
            '拼',
            style: TextStyle(
              color: const Color(0xFFE9D9B0),
              fontSize: w * 0.3,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }

  /// 空牌槽（未选牌 / 未出牌）。
  Widget _emptySlot(double w, double h, String label) {
    return Container(
      width: w,
      height: h,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: const Color(0x2A000000),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0x66D4AF37), width: 1.2),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: kOverlayMuted, fontSize: 11.5, fontWeight: FontWeight.w600),
      ),
    );
  }

  /// 赢 / 没赢 印章。
  Widget _stamp(bool win) {
    final Color color = win ? const Color(0xFF3DDC84) : const Color(0xFFC0584A);
    return Transform.rotate(
      angle: -0.18,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: win ? 12 : 8, vertical: win ? 4 : 3),
        decoration: BoxDecoration(
          color: const Color(0xCC1A0F08),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color, width: 2),
          boxShadow: <BoxShadow>[
            BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 12, spreadRadius: 1),
          ],
        ),
        child: Text(
          win ? '赢' : '没赢',
          style: TextStyle(
            color: color,
            fontSize: win ? 34 : 22,
            fontWeight: FontWeight.w900,
            letterSpacing: win ? 2 : 1,
            height: 1.05,
          ),
        ),
      ),
    );
  }

  /// 中央弃牌区（收起阶段出现）。
  Widget _buildDiscardZone() {
    return IgnorePointer(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xE614100A),
              border: Border.all(color: kOverlayGold, width: 1.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.recycling, color: kOverlayGold, size: 16),
                SizedBox(width: 6),
                Text(
                  '弃牌区',
                  style: TextStyle(
                    color: kOverlayGold,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

}

/// 拼点展台底部倒计时读条（只订阅 `ValueListenable<int>`）。
class _PindianCountdownStrip extends StatelessWidget {
  const _PindianCountdownStrip({this.seconds, this.totalSeconds = 0});

  final ValueListenable<int>? seconds;
  final int totalSeconds;

  @override
  Widget build(BuildContext context) {
    final ValueListenable<int>? vn = seconds;
    if (vn == null || totalSeconds <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(26, 8, 26, 0),
      child: ValueListenableBuilder<int>(
        valueListenable: vn,
        builder: (BuildContext context, int secs, Widget? _) {
          final double ratio = (secs / totalSeconds).clamp(0.0, 1.0);
          final Color color = secs <= 5 ? const Color(0xFFFF6E40) : const Color(0xFFC9A227);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: SizedBox(
                  height: 4,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      const ColoredBox(color: Color(0x33FFFFFF)),
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: ratio,
                        child: ColoredBox(color: color),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '剩余 $secs 秒',
                style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
            ],
          );
        },
      ),
    );
  }
}
