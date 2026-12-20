import 'dart:async';

import 'package:flutter/material.dart';

import 'card_face.dart';
import 'global_overlay.dart';

/// 一次【连续判定】的判定牌（慧识等「一直判定，直到出现花色相同」的技能复用）。
class ChainJudgeCard {
  const ChainJudgeCard({
    required this.typeKey,
    required this.name,
    required this.suitSymbol,
    required this.points,
    this.isRed = false,
  });

  /// 牌面类型键（如 SHA / SHAN / TAO / JIU …），用于取 `assets/cards/<typeKey>.png`
  final String typeKey;

  /// 牌名（如 殺 / 閃 / 桃）
  final String name;

  /// 花色符号：♠ ♥ ♣ ♦
  final String suitSymbol;

  /// 点数：A 2 … K
  final String points;

  final bool isRed;

  /// 花色同一性（判定是否「花色相同」只认这个）
  String get suitKey => suitSymbol;

  @override
  String toString() => '$suitSymbol$points $name';
}

/// 连续判定的终止计算结果：生效牌列 + 终止牌（花色与前面重复的那张，可能没有）。
({List<ChainJudgeCard> effective, ChainJudgeCard? terminator}) chainJudgeSplit(
    List<ChainJudgeCard> cards) {
  final Set<String> suits = <String>{};
  final List<ChainJudgeCard> effective = <ChainJudgeCard>[];
  for (final ChainJudgeCard c in cards) {
    if (suits.add(c.suitKey)) {
      effective.add(c);
    } else {
      return (effective: effective, terminator: c);
    }
  }
  return (effective: effective, terminator: null);
}

/// 【连续判定】展示面板（古风金边黑底卡片，展示 GlobalOverlays 体系）。
///
/// 布局：
///   - 顶部：技能名标题 + 右侧规则提示
///   - 左侧：本轮已生效、花色互不相同的判定结果牌列（横向）
///   - 中间：竖向分隔条「判定结果」
///   - 右侧：当前最新翻出的判定牌；花色与左侧重复（判定终止）时叠印红色大叉
///
/// 用法（慧识等）：
/// ```dart
/// ChainJudgeOverlay.show(
///   skillName: '慧识',
///   rule: '可一直判定，直到出现花色相同',
///   cards: candidates.map((c) => ChainJudgeCard(...)).toList(),
/// );
/// ```
class ChainJudgeOverlay extends StatefulWidget {
  const ChainJudgeOverlay({
    super.key,
    required this.skillName,
    required this.cards,
    this.rule = '可一直判定，直到出现花色相同',
    this.stepDuration = const Duration(milliseconds: 760),
    this.onContinue,
    this.onStop,
  });

  /// 技能名（标题展示为「慧识 ▾」）
  final String skillName;

  /// 按「翻出的先后顺序」排列的全部判定牌
  final List<ChainJudgeCard> cards;

  /// 顶部右侧的规则提示
  final String rule;

  /// 单张判定牌在右侧停留多久后再并入左侧
  final Duration stepDuration;

  /// 面板内【✓ 继续】按钮回调（为 null 时不显示该按钮）。
  final VoidCallback? onContinue;

  /// 面板内【✕ 停止】按钮回调（为 null 时不显示该按钮）。
  final VoidCallback? onStop;

  /// 打开面板（全局唯一金边黑底浮层）。
  static Future<void> show({
    required String skillName,
    required List<ChainJudgeCard> cards,
    String rule = '可一直判定，直到出现花色相同',
    Duration stepDuration = const Duration(milliseconds: 760),
    bool barrierDismissible = true,
    VoidCallback? onContinue,
    VoidCallback? onStop,
  }) {
    return GlobalOverlays.instance.push<void>(
      (_) => ChainJudgeOverlay(
        skillName: skillName,
        cards: cards,
        rule: rule,
        stepDuration: stepDuration,
        onContinue: onContinue,
        onStop: onStop,
      ),
      barrierDismissible: barrierDismissible,
      name: 'judge:chain',
    );
  }

  @override
  State<ChainJudgeOverlay> createState() => _ChainJudgeOverlayState();
}

class _ChainJudgeOverlayState extends State<ChainJudgeOverlay> {
  List<ChainJudgeCard> _effective = const <ChainJudgeCard>[];
  ChainJudgeCard? _terminator;

  /// 已经并入左侧的生效牌数量
  int _leftCount = 0;

  /// 右侧当前展示的生效牌下标（-1 表示无）
  int _revealIndex = -1;

  /// 右侧是否正在展示终止牌（花色重复 → 红叉）
  bool _showTerminator = false;

  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final plan = chainJudgeSplit(widget.cards);
    _effective = plan.effective;
    _terminator = plan.terminator;
    _advance();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _advance() {
    if (_leftCount < _effective.length) {
      // 把下一张生效牌亮到右侧
      setState(() => _revealIndex = _leftCount);
      _timer = Timer(widget.stepDuration, () {
        if (!mounted) return;
        setState(() {
          _leftCount++;
          _revealIndex = -1;
        });
        // 给「右侧 → 左侧」的位移留一点时间再做下一张
        _timer = Timer(const Duration(milliseconds: 220), () {
          if (!mounted) return;
          _advance();
        });
      });
      return;
    }
    // 生效牌全部并入了：有终止牌就亮红叉，否则结束
    if (_terminator != null && !_showTerminator) {
      setState(() => _showTerminator = true);
    }
    _timer = null;
  }

  @override
  Widget build(BuildContext context) {
    final String caption = _showTerminator
        ? '判定终止：翻出与前面相同的花色'
        : (_leftCount > 0 ? '已生效 $_leftCount 张（花色互不相同）' : '等待翻出第一张判定牌…');
    return OverlayShell(
      title: '${widget.skillName} ▾',
      headerTrailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Text(
          widget.rule,
          maxLines: 2,
          textAlign: TextAlign.right,
          style: const TextStyle(
            color: kOverlayMuted,
            fontSize: 11.5,
            height: 1.35,
          ),
        ),
      ),
      width: 900,
      height: 520,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(child: _buildBoard()),
          const SizedBox(height: 6),
          Text(
            caption,
            style: TextStyle(
              color: _showTerminator ? const Color(0xFFFF8A80) : kOverlayMuted,
              fontSize: 11.5,
            ),
          ),
          // 面板内按钮：画在面板最顶层，不受底部提示条 / 遮罩拦截。
          if (widget.onContinue != null || widget.onStop != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (widget.onContinue != null)
                    _ChainActionButton(
                      label: '✓ 继续',
                      color: const Color(0xFF2ECC71),
                      onTap: widget.onContinue!,
                    ),
                  if (widget.onContinue != null && widget.onStop != null)
                    const SizedBox(width: 16),
                  if (widget.onStop != null)
                    _ChainActionButton(
                      label: '✕ 停止',
                      color: const Color(0xFFE74C3C),
                      onTap: widget.onStop!,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBoard() {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        const double gap = 10;
        const double dividerW = 34;
        final double w = box.maxWidth.isFinite ? box.maxWidth : 800;
        final double h = box.maxHeight.isFinite ? box.maxHeight : 360;

        // 左侧最多 3 张生效牌 + 右侧 1 张当前牌 + 分隔条
        final double usable = w - dividerW - 18;
        final double byWidth = (usable - gap * 3) / 4;
        final double byHeight = (h - 2) * 5 / 7;
        double cardW = byWidth < byHeight ? byWidth : byHeight;
        if (cardW > 118) cardW = 118;
        if (cardW < 48) cardW = 48;
        final double cardH = cardW * 7 / 5;
        final double top = (h - cardH) / 2;
        double leftX(int i) => i * (cardW + gap);
        final double rightX = w - cardW;
        final double dividerX = rightX - 14 - dividerW;

        return Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Positioned(
              left: dividerX,
              top: 0,
              bottom: 0,
              width: dividerW,
              child: _buildDivider(),
            ),
            for (int i = 0; i < _leftCount && i < _effective.length; i++)
              AnimatedPositioned(
                key: ValueKey<int>(i),
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                left: leftX(i),
                top: top,
                width: cardW,
                height: cardH,
                child: _buildCard(_effective[i], cardW, cardH, false),
              ),
            if (_revealIndex >= 0 && _revealIndex < _effective.length)
              AnimatedPositioned(
                key: ValueKey<String>('reveal-$_revealIndex'),
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                left: rightX,
                top: top,
                width: cardW,
                height: cardH,
                child: _buildCard(_effective[_revealIndex], cardW, cardH, false),
              ),
            if (_showTerminator && _terminator != null)
              AnimatedPositioned(
                key: const ValueKey<String>('terminator'),
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                left: rightX,
                top: top,
                width: cardW,
                height: cardH,
                child: _buildCard(_terminator!, cardW, cardH, true),
              ),
          ],
        );
      },
    );
  }

  Widget _buildDivider() {
    const List<String> chars = <String>['判', '定', '结', '果'];
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Expanded(child: Container(width: 1, color: kOverlayGoldDim)),
        for (final String ch in chars)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(
              ch,
              style: const TextStyle(
                color: kOverlayGold,
                fontSize: 13,
                fontWeight: FontWeight.w900,
                height: 1.0,
              ),
            ),
          ),
        Expanded(child: Container(width: 1, color: kOverlayGoldDim)),
      ],
    );
  }

  Widget _buildCard(
      ChainJudgeCard card, double w, double h, bool terminated) {
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        CardFace(
          typeKey: card.typeKey,
          name: card.name,
          suitSymbol: card.suitSymbol,
          points: card.points,
          isRed: card.isRed,
          index: 0,
          width: w,
          height: h,
          showIndex: false,
        ),
        if (terminated)
          Positioned.fill(
            child: IgnorePointer(
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.5, end: 1.0),
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                builder: (BuildContext context, double t, Widget? child) {
                  return Opacity(
                    opacity: (t.clamp(0.0, 1.0)).toDouble(),
                    child: Transform.scale(scale: t, child: child),
                  );
                },
                child: const SizedBox.expand(
                  child: CustomPaint(painter: _RedCrossPainter()),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 面板内可点击的大按钮（【✓ 继续】/【✕ 停止】）。
class _ChainActionButton extends StatelessWidget {
  const _ChainActionButton({
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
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
          width: 180,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          alignment: Alignment.center,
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
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w900,
              letterSpacing: 1,
            ),
          ),
        ),
      ),
    );
  }
}

/// 判定终止的醒目红色大叉（两层描边：粗半透明 + 细实心，不用模糊，零开销）。
class _RedCrossPainter extends CustomPainter {
  const _RedCrossPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect r = Rect.fromLTWH(
      size.width * 0.14,
      size.height * 0.10,
      size.width * 0.72,
      size.height * 0.80,
    );
    final Paint halo = Paint()
      ..color = const Color(0x66FF1744)
      ..strokeWidth = size.width * 0.17
      ..strokeCap = StrokeCap.round;
    final Paint paint = Paint()
      ..color = const Color(0xFFFF1744)
      ..strokeWidth = size.width * 0.085
      ..strokeCap = StrokeCap.round;
    void draw(Canvas c, Paint p) {
      c.drawLine(r.topLeft, r.bottomRight, p);
      c.drawLine(r.topRight, r.bottomLeft, p);
    }

    draw(canvas, halo);
    draw(canvas, paint);
  }

  @override
  bool shouldRepaint(covariant _RedCrossPainter oldDelegate) => false;
}
