import 'package:flutter/material.dart';

import 'ancient_choice_overlay.dart';

/// 底部横排古风按钮条：选择性技能的「选项按钮 + 取消 + 倒计时进度条」底座。
///
/// 设计目标（第十二批任务⑤）：
///   * 浮在底部手牌区正上方，与 [ActionPromptBar] 同一条暗金卡片语言（深色底板 +
///     1px 暗金描边），不抢牌桌视线；
///   * 选项按钮横排等分，超出就自动换行（[Wrap]），不做横向滚动（滚动会吞点击）；
///   * 只用纯色渐变 + 细边框 + 文本，不用阴影/模糊/Intrinsic，保证弹出零卡顿；
///   * 倒计时用一条 3px 的进度条表示，走的是调用方传入的值，组件本身不持有时钟。
///
/// 谁用它：除【谋弈】【放逐】这类必须整块中央面板的技能外的全部「单选型」技能询问。
class BottomOptionBar extends StatelessWidget {
  const BottomOptionBar({
    super.key,
    required this.title,
    required this.options,
    required this.onPick,
    this.onCancel,
    this.secondsLeft = 0,
    this.totalSeconds = 0,
    this.hint,
  });

  /// 技能名，例如「义绝」「据守」（不带书名号，组件自己加【】）
  final String title;
  final List<AncientChoiceOption> options;
  final ValueChanged<String> onPick;
  final VoidCallback? onCancel;

  /// 倒计时当前值与总值；任意一个 <= 0 时不画进度条
  final int secondsLeft;
  final int totalSeconds;
  final String? hint;

  static const Color _gold = Color(0xFFC9A227);
  static const Color _goldDim = Color(0x66C9A227);
  static const Color _ink = Color(0xF00E0B07);
  static const Color _text = Color(0xFFF0E3C2);

  @override
  Widget build(BuildContext context) {
    final double progress = (totalSeconds > 0)
        ? (secondsLeft.clamp(0, totalSeconds) / totalSeconds)
        : 0.0;

    return Container(
      constraints: const BoxConstraints(maxWidth: 980),
      padding: const EdgeInsets.fromLTRB(12, 7, 12, 8),
      decoration: BoxDecoration(
        color: _ink,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _goldDim, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                '【$title】',
                style: const TextStyle(
                  color: _gold,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  hint ?? '请选择一项后立即结算',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0x99F0E3C2), fontSize: 11.5),
                ),
              ),
              if (onCancel != null)
                _optionButton(
                  label: '取消',
                  onTap: onCancel!,
                  dim: true,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              for (final o in options)
                _optionButton(
                  label: o.label,
                  onTap: o.locked ? null : () => onPick(o.key),
                  dim: o.locked,
                  cost: o.cost,
                  beishui: o.isBeishui,
                ),
            ],
          ),
          if (totalSeconds > 0) ...<Widget>[
            const SizedBox(height: 6),
            // 倒计时进度：一条 3px 的暗金细线，走 LinearProgressIndicator 的
            // value 模式（不驱动动画控制器，所以每帧只有一次 paint）
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 3,
                backgroundColor: const Color(0x33FFFFFF),
                valueColor: AlwaysStoppedAnimation<Color>(
                  progress < 0.3 ? const Color(0xFFE57373) : _gold,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _optionButton({
    required String label,
    required VoidCallback? onTap,
    bool dim = false,
    String? cost,
    bool beishui = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 32, minWidth: 78),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12 - 4),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: beishui
                ? (dim
                    ? const <Color>[Color(0xFF1A1F2B), Color(0xFF0B0F18)]
                    : const <Color>[Color(0xFF1B2A52), Color(0xFF0D1730)])
                : (dim
                    ? const <Color>[Color(0xFF2A2620), Color(0xFF191512)]
                    : const <Color>[Color(0xFF3A2C10), Color(0xFF1E170E)]),
          ),
          borderRadius: BorderRadius.circular(beishui ? 8 : 5),
          border: Border.all(
              color: dim ? const Color(0x33C9A227) : _gold,
              width: beishui ? 1.6 : 1),
          boxShadow: beishui && !dim
              ? const <BoxShadow>[
                  BoxShadow(color: Color(0x88FFC107), blurRadius: 10),
                  BoxShadow(color: Color(0x5500B0FF), blurRadius: 16),
                ]
              : null,
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              // 【背水】徽章式艺术字标签（深蓝/暗金底 + 金边）
              if (beishui) ...<Widget>[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        Color(0xFFFFF3C4),
                        Color(0xFFD4AF37),
                        Color(0xFF8A6A12),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(4),
                    border:
                        Border.all(color: const Color(0xFFFFF3C4), width: 0.8),
                  ),
                  child: Text(
                    '背水',
                    style: TextStyle(
                      color: dim
                          ? const Color(0x882A2A2A)
                          : const Color(0xFF0B1B3A),
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                      height: 1.1,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  color: dim
                      ? const Color(0x66F0E3C2)
                      : (beishui ? const Color(0xFFFFE082) : _text),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
              if (cost != null && cost.isNotEmpty) ...<Widget>[
                const SizedBox(width: 6),
                Text(
                  cost,
                  style: const TextStyle(
                    color: Color(0xFFFF8A65),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
