import 'dart:async';

import 'package:flutter/material.dart';

import '../components/card_face.dart';
import '../components/global_overlay.dart';

/// 一帧判定数据（服务端 `SHOW_JUDGE_RESULT` payload）：
/// `玩家|锦囊名|判定牌描述|牌类型KEY|花色KEY|点数|判定含义`
class JudgeFrame {
  const JudgeFrame({
    required this.playerName,
    required this.trick,
    required this.cardLabel,
    required this.typeKey,
    required this.suitKey,
    required this.point,
    required this.effect,
  });

  final String playerName;
  final String trick;
  final String cardLabel;
  final String typeKey;
  final String suitKey;
  final String point;
  final String effect;

  /// 连续判定（【慧识】/【广材】）：同一展台常驻，逐帧追加到左侧历史牌列。
  bool get isChain => trick.contains('慧识') || trick.contains('广材');

  /// ✓（绿）= 生效 / 成功；×（红）= 失效 / 失败 / 终止。
  bool get success {
    if (effect.contains('终止') ||
        effect.contains('失效') ||
        effect.contains('失败')) {
      return false;
    }
    return effect.contains('生效') ||
        effect.contains('视为') ||
        effect.contains('成功');
  }

  static const Map<String, String> _suitSymbol = {
    'SPADE': '♠',
    'HEART': '♥',
    'CLUB': '♣',
    'DIAMOND': '♦',
  };

  String get suitSymbol => _suitSymbol[suitKey] ?? '';

  String get suitName => const {
        'SPADE': '黑桃',
        'HEART': '红桃',
        'CLUB': '草花',
        'DIAMOND': '方片',
      }[suitKey] ??
      '';

  bool get isRed => suitKey == 'HEART' || suitKey == 'DIAMOND';
}

/// 判定展台的全局会话状态。
///
/// 单次判定（乐不思蜀 / 兵粮寸断 / 闪电 / 八卦阵…）：清空历史牌列，展示一帧后自动收起。
/// 连续判定（神郭嘉【慧识】）：上一帧并入左侧历史，中间区域无缝切换为新翻出的牌，
/// 展台保持常驻，直到花色重复（打红叉）或玩家停止才收起。
class JudgeStage extends ChangeNotifier {
  JudgeStage._();

  static final JudgeStage instance = JudgeStage._();

  JudgeFrame? current;
  final List<JudgeFrame> history = <JudgeFrame>[];
  int serial = 0;
  Timer? _dismissTimer;

  /// 服务端是否正等待「是否继续下一次判定」的应答（【慧识】常驻展台）。
  /// 为 true 时展台底部直接渲染可点击的【✓ 继续】/【✕ 停止】按钮，
  /// 点击后通过 [onRespond] 回包（ASK_RESPONSE → RESPOND_CARD），
  /// 不再依赖被展台压住的底部提示条。
  bool awaitingContinue = false;

  /// 由对局页注入：把应答直接回包给服务端（值为 "1" 继续 / "0" 停止）。
  void Function(String answer)? onRespond;

  static const Duration singleDismissDelay = Duration(milliseconds: 3800);
  static const Duration chainStopDelay = Duration(milliseconds: 2600);

  bool get _overlayPresent =>
      GlobalOverlays.instance.entries.any((e) => e.name == 'judge');

  /// 服务端发来「继续判定？」询问：亮出展台内的继续 / 停止按钮。
  void markAwaitingContinue() {
    if (awaitingContinue) return;
    awaitingContinue = true;
    notifyListeners();
  }

  /// 玩家在展台内点了【✓ 继续】或【✕ 停止】：清掉等待态并回包给服务端。
  void respond(String answer) {
    if (!awaitingContinue) return;
    awaitingContinue = false;
    notifyListeners();
    onRespond?.call(answer);
  }

  /// 展示一帧判定。
  void apply(JudgeFrame frame) {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    awaitingContinue = false;
    if (!frame.isChain) {
      history.clear();
      current = frame;
      serial++;
      _ensureOpen();
      _dismissTimer = Timer(singleDismissDelay, dismiss);
    } else {
      final JudgeFrame? prev = current;
      if (prev != null && prev.isChain) history.add(prev);
      current = frame;
      serial++;
      _ensureOpen();
      if (!frame.success) {
        // 花色重复 / 终止：红叉停留片刻后收起
        _dismissTimer = Timer(chainStopDelay, dismiss);
      }
    }
    notifyListeners();
  }

  void _ensureOpen() {
    if (_overlayPresent) return;
    GlobalOverlays.instance.push<void>(
      (_) => const _JudgeStageHost(),
      scrim: false,
      name: 'judge',
    );
  }

  /// 收起展台并清空会话（离开房间 / 连续判定结束 / 玩家停止时调用）。
  void dismiss() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    awaitingContinue = false;
    final bool present = _overlayPresent;
    current = null;
    history.clear();
    if (present && GlobalOverlays.instance.topName == 'judge') {
      GlobalOverlays.instance.pop<void>();
    }
    notifyListeners();
  }

  /// 不触发界面刷新，仅清状态（对局结束、离开房间时兜底）。
  void reset() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    awaitingContinue = false;
    current = null;
    history.clear();
  }
}

/// 判定展台入口：解析 `SHOW_JUDGE_RESULT` 并交给 [JudgeStage]。
class JudgeResultDialog {
  static void show(BuildContext context, String rawData) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      final parts = rawData.split('|');
      if (parts.length < 3) return;
      JudgeStage.instance.apply(JudgeFrame(
        playerName: parts[0].trim(),
        trick: parts[1].trim(),
        cardLabel: parts[2].trim(),
        typeKey: parts.length > 3 ? parts[3].trim() : '',
        suitKey: parts.length > 4 ? parts[4].trim() : '',
        point: parts.length > 5 ? parts[5].trim() : '',
        effect: parts.length > 6 ? parts[6].trim() : '',
      ));
    });
  }
}

/// 展台定位宿主：把展台整体抬到底部提示条（ActionPromptBar）上方。
///
/// 底部手牌区占屏高 26%（clamp 212~312），提示条悬浮在手牌区正上方约 90px 高；
/// 旧版用 `Center` 居中会把展台下沿压到提示条上，展台自身的 Container 会吞掉
/// 那块区域的点击 → 底部【确定】/【取消】点不动。这里按同一公式预留底部空间，
/// 并用 `FittedBox(scaleDown)` 保证小窗口下也不溢出。
class _JudgeStageHost extends StatelessWidget {
  const _JudgeStageHost();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final double total = box.maxHeight.isFinite ? box.maxHeight : 800.0;
        // 手机横屏（~360dp 高）：固定下限 212 + 140 会超过屏高把展台压成 0 高，
        // 这里改为按屏高比例预留；桌面端（total≥560）分支与改版前完全一致。
        final bool shortScreen = total < 560;
        final double bottomH = (total * 0.26)
            .clamp(shortScreen ? total * 0.30 : 212.0, 312.0)
            .toDouble();
        // 底部预留 = 手牌区 + 提示条（按钮行 46 + 横幅约 60~90） + 余量
        final double bottomReserve = (bottomH + (shortScreen ? 70 : 140))
            .clamp(0.0, total * (shortScreen ? 0.46 : 0.55))
            .toDouble();
        final double topPad = shortScreen
            ? (total * 0.03).clamp(6.0, 16.0).toDouble()
            : 50.0;
        return Padding(
          padding: EdgeInsets.only(top: topPad, bottom: bottomReserve),
          child: const Align(
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.center,
              child: _JudgeStageView(),
            ),
          ),
        );
      },
    );
  }
}

/// 三栏判定展台：
///  左：连续判定已翻出的牌列（+ 竖向「判定结果」分隔条）
///  中：当前判定牌（放大）+ 判定结束后叠印 ✓ / ×
///  右：不同花色对应的效果说明（慧识时为动态的「哪些花色会终止」提示）
class _JudgeStageView extends StatelessWidget {
  const _JudgeStageView();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: JudgeStage.instance,
      builder: (context, _) {
        final JudgeFrame? frame = JudgeStage.instance.current;
        if (frame == null) return const SizedBox.shrink();
        final List<JudgeFrame> history =
            List<JudgeFrame>.of(JudgeStage.instance.history);
        final bool chain = frame.isChain;
        final List<(String, String)> rules = _rulesFor(frame, history);
        final Color accent = frame.success
            ? const Color(0xFF2ECC71)
            : const Color(0xFFE74C3C);
        return Container(
          width: 880,
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF241B10), Color(0xFF120C07)],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xCCD4AF37), width: 1.6),
            boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 26)],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(frame.playerName,
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 14, letterSpacing: 1)),
                  const SizedBox(width: 10),
                  Text('【${frame.trick}】判定结果',
                      style: const TextStyle(
                          color: Color(0xFFFFD54F),
                          fontSize: 18,
                          fontWeight: FontWeight.bold)),
                  if (chain) ...[
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0x33D4AF37),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: const Color(0x88D4AF37)),
                      ),
                      child: const Text('连续判定',
                          style: TextStyle(
                              color: Color(0xFFFFE082), fontSize: 11)),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (chain && history.isNotEmpty) ...[
                    _HistoryColumn(frames: history),
                    const _VerdictDivider(),
                  ],
                  _JudgeCard(
                    key: ValueKey<int>(JudgeStage.instance.serial),
                    frame: frame,
                    serial: JudgeStage.instance.serial,
                  ),
                  const SizedBox(width: 18),
                  _RuleColumn(frame: frame, rules: rules, history: history),
                ],
              ),
              const SizedBox(height: 12),
              if (frame.effect.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: accent.withValues(alpha: 0.6)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(frame.success ? '✓ ' : '× ',
                          style: TextStyle(
                              color: accent,
                              fontSize: 17,
                              fontWeight: FontWeight.w900)),
                      Flexible(
                        child: Text(frame.effect,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: accent,
                                fontSize: 14,
                                fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
              if (chain)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: JudgeStage.instance.awaitingContinue
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _JudgeActionButton(
                              label: '✓ 继续',
                              caption: frame.trick.contains('慧识')
                                  ? '加 1 点体力上限并再判一次'
                                  : '再判定一次（继续判定）',
                              color: const Color(0xFF2ECC71),
                              onTap: () => JudgeStage.instance.respond('1'),
                            ),
                            const SizedBox(width: 16),
                            _JudgeActionButton(
                              label: '✕ 停止',
                              caption: '结束判定，把生效判定牌交给一名角色',
                              color: const Color(0xFFE74C3C),
                              onTap: () => JudgeStage.instance.respond('0'),
                            ),
                          ],
                        )
                      : Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            frame.success ? '判定继续中…' : '花色重复，判定终止（本牌不生效）',
                            style: const TextStyle(
                                color: Colors.white54, fontSize: 12),
                          ),
                        ),
                ),
            ],
          ),
        );
      },
    );
  }

  static List<(String, String)> _rulesFor(
      JudgeFrame frame, List<JudgeFrame> history) {
    if (frame.isChain) {
      final Set<String> used = <String>{};
      for (final JudgeFrame h in history) {
        if (h.suitSymbol.isNotEmpty) used.add(h.suitSymbol);
      }
      final String contDesc = frame.trick.contains('慧识')
          ? '生效：加 1 点体力上限并继续判定'
          : '生效：可继续判定';
      if (used.isEmpty) {
        return [
          ('任意花色', contDesc),
          ('与已出现花色相同', '花色重复 → 判定终止（×）'),
        ];
      }
      return [
        (used.join(' '), '再出现这些花色 → 判定终止（×）'),
        ('其它花色', contDesc),
      ];
    }
    switch (frame.trick) {
      case '八卦阵':
        return const [
          ('♥ ♦', '视为打出一张【闪】'),
          ('♣ ♠', '判定失败，需自行打出一张【闪】'),
        ];
      case '乐不思蜀':
        return const [
          ('♥', '判定失效，可正常出牌'),
          ('♣ ♠ ♦', '判定生效，跳过出牌阶段'),
        ];
      case '兵粮寸断':
        return const [
          ('♣', '判定生效，跳过摸牌阶段'),
          ('♥ ♠ ♦', '判定失效，可正常摸牌'),
        ];
      case '闪电':
        return const [
          ('♠ 2~9', '判定生效，受到 3 点雷电伤害'),
          ('其余', '判定失效，闪电移给下家'),
        ];
    }
    return const [];
  }
}

/// 展台内可点击的大按钮（【✓ 继续】/【✕ 停止】）。
///
/// 直接画在展台面板内部（最顶层），不依赖被面板压住的底部提示条，
/// 点击后由 [JudgeStage.respond] 回包给服务端。
class _JudgeActionButton extends StatelessWidget {
  const _JudgeActionButton({
    required this.label,
    required this.caption,
    required this.color,
    required this.onTap,
  });

  final String label;
  final String caption;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 252,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color.withValues(alpha: 0.94),
                Color.lerp(color, Colors.black, 0.36)!,
              ],
            ),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFFFE082), width: 1.4),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.45),
                blurRadius: 12,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                      height: 1.1)),
              const SizedBox(height: 2),
              Text(caption,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white70, fontSize: 10.5, height: 1.2)),
            ],
          ),
        ),
      ),
    );
  }
}

/// 左栏：本轮之前已判定的牌列（横向排列），每张牌右下角标 ✓ / ×。
class _HistoryColumn extends StatelessWidget {
  const _HistoryColumn({required this.frames});

  final List<JudgeFrame> frames;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 250,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('本轮已判定',
              style: TextStyle(color: Colors.white54, fontSize: 11)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final JudgeFrame f in frames) _MiniJudgeCard(frame: f),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniJudgeCard extends StatelessWidget {
  const _MiniJudgeCard({required this.frame});

  final JudgeFrame frame;

  @override
  Widget build(BuildContext context) {
    final Color accent = frame.success
        ? const Color(0xFF2ECC71)
        : const Color(0xFFE74C3C);
    return SizedBox(
      width: 60,
      height: 84,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (frame.typeKey.isNotEmpty && CardFace.hasArt(frame.typeKey))
            CardFace(
              typeKey: frame.typeKey,
              name: frame.cardLabel,
              suitSymbol: frame.suitSymbol,
              points: frame.point,
              isRed: frame.isRed,
              index: 0,
              showIndex: false,
              width: 60,
              height: 84,
            )
          else
            Container(
              width: 60,
              height: 84,
              decoration: BoxDecoration(
                color: const Color(0xFFF5E6C8),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0xFFB8860B)),
              ),
              alignment: Alignment.center,
              child: Text(frame.cardLabel,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.black87,
                      fontSize: 10,
                      fontWeight: FontWeight.bold)),
            ),
          Positioned(
            right: -4,
            bottom: -4,
            child: Text(frame.success ? '✓' : '×',
                style: TextStyle(
                    color: accent,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    shadows: const [
                      Shadow(color: Colors.black, blurRadius: 4),
                    ])),
          ),
        ],
      ),
    );
  }
}

/// 左栏与中栏之间的竖向「判定结果」分隔条。
class _VerdictDivider extends StatelessWidget {
  const _VerdictDivider();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 46,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 1, height: 40, color: const Color(0x66D4AF37)),
          const SizedBox(height: 6),
          for (final String ch in const ['判', '定', '结', '果'])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(ch,
                  style: const TextStyle(
                      color: Color(0xFFFFD54F),
                      fontSize: 14,
                      fontWeight: FontWeight.bold)),
            ),
          const SizedBox(height: 6),
          Container(width: 1, height: 40, color: const Color(0x66D4AF37)),
        ],
      ),
    );
  }
}

/// 右栏：花色效果说明。
class _RuleColumn extends StatelessWidget {
  const _RuleColumn({
    required this.frame,
    required this.rules,
    required this.history,
  });

  final JudgeFrame frame;
  final List<(String, String)> rules;
  final List<JudgeFrame> history;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 230,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: const Color(0x22FFFFFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x44D4AF37)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
              frame.isChain
                  ? (frame.trick.contains('慧识') ? '判定规则（慧识）' : '判定规则（广材）')
                  : '花色效果',
              style: const TextStyle(
                  color: Color(0xFFFFD54F),
                  fontSize: 13,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (rules.isEmpty)
            const Text('按判定牌花色结算',
                style: TextStyle(color: Colors.white60, fontSize: 12))
          else
            for (final (String suit, String desc) in rules)
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 62,
                      child: Text(suit,
                          style: TextStyle(
                              color: suit.contains('♥') || suit.contains('♦')
                                  ? const Color(0xFFFF8A80)
                                  : const Color(0xFFE0E0E0),
                              fontSize: 13,
                              fontWeight: FontWeight.bold)),
                    ),
                    Expanded(
                      child: Text(desc,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12, height: 1.3)),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

/// 中栏：放大的当前判定牌 + 翻牌动画 + 结束后的 ✓ / ×。
class _JudgeCard extends StatefulWidget {
  const _JudgeCard({super.key, required this.frame, required this.serial});

  final JudgeFrame frame;
  final int serial;

  @override
  State<_JudgeCard> createState() => _JudgeCardState();
}

class _JudgeCardState extends State<_JudgeCard> {
  static const Duration revealDelay = Duration(milliseconds: 1200);
  bool _revealed = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _scheduleReveal();
  }

  @override
  void didUpdateWidget(covariant _JudgeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.serial != widget.serial) {
      _timer?.cancel();
      _revealed = false;
      _scheduleReveal();
    }
  }

  void _scheduleReveal() {
    _timer = Timer(revealDelay, () {
      if (mounted) setState(() => _revealed = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final JudgeFrame frame = widget.frame;
    final Color accent = frame.success
        ? const Color(0xFF2ECC71)
        : const Color(0xFFE74C3C);
    const double w = 170;
    const double h = 238;
    return SizedBox(
      width: w,
      height: h,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (!_revealed)
            const _Judging(w: w, h: h)
          else
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutBack,
              builder: (_, double v, Widget? child) => Transform.scale(
                scale: 0.7 + 0.3 * v.clamp(0.0, 1.0),
                child: Opacity(opacity: v.clamp(0.0, 1.0), child: child),
              ),
              child: frame.typeKey.isNotEmpty && CardFace.hasArt(frame.typeKey)
                  ? CardFace(
                      typeKey: frame.typeKey,
                      name: frame.cardLabel,
                      suitSymbol: frame.suitSymbol,
                      points: frame.point,
                      isRed: frame.isRed,
                      index: 0,
                      showIndex: false,
                      width: w,
                      height: h,
                    )
                  : Container(
                      width: w,
                      height: h,
                      decoration: BoxDecoration(
                        color: Colors.amber[50],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.amber, width: 2.5),
                      ),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(frame.cardLabel,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: Colors.black87,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14)),
                        ),
                      ),
                    ),
            ),
          // 判定结束后叠印的大号 ✓ / ×
          if (_revealed)
            IgnorePointer(
              child: Container(
                width: w,
                height: h,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 380),
                  curve: Curves.elasticOut,
                  builder: (_, double v, Widget? child) =>
                      Transform.scale(scale: 0.5 + 0.5 * v.clamp(0.0, 1.4), child: child),
                  child: Text(frame.success ? '✓' : '×',
                      style: TextStyle(
                          color: accent,
                          fontSize: 104,
                          fontWeight: FontWeight.w900,
                          height: 1.0,
                          shadows: const [
                            Shadow(color: Colors.black, blurRadius: 8),
                            Shadow(
                                color: Colors.black,
                                blurRadius: 3,
                                offset: Offset(0, 2)),
                          ])),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 判定中的转场：牌堆呼吸 + 「牌堆翻牌中」
class _Judging extends StatelessWidget {
  const _Judging({this.w = 170, this.h = 238});

  final double w;
  final double h;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: w,
      height: h,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.85, end: 1.08),
            duration: const Duration(milliseconds: 520),
            curve: Curves.easeInOut,
            builder: (_, double v, Widget? child) =>
                Transform.scale(scale: v, child: child),
            child: Container(
              width: w * 0.82,
              height: h * 0.8,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF5D2222), Color(0xFF2A1010)],
                ),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0x99FFC107), width: 1.6),
                boxShadow: const [
                  BoxShadow(
                      color: Color(0x66FFC107), blurRadius: 20, spreadRadius: 2),
                ],
              ),
              child: const Center(
                child: Text('三',
                    style: TextStyle(
                        color: Color(0xFFFFD54F),
                        fontSize: 40,
                        fontWeight: FontWeight.bold)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text('牌堆翻牌中…',
              style: TextStyle(color: Colors.white54, fontSize: 12)),
        ],
      ),
    );
  }
}
