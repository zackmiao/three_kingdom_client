import 'package:flutter/material.dart';

/// 选项条目：`key` 是回给服务端的值，`label` 是文案，`locked` 表示当前不可选。
class AncientChoiceOption {
  final String key;
  final String label;
  final bool locked;
  final String? cost;

  const AncientChoiceOption({
    required this.key,
    required this.label,
    this.locked = false,
    this.cost,
  });
}

/// 《三国杀移动版》风格的古风选项面板：
/// 通透暗角背景 + 金色技能艺术字标题「技能名 ▾」 + 宣纸/竹简质感横幅选项，自适应宽度不截断文字。
class AncientChoiceOverlay extends StatelessWidget {
  const AncientChoiceOverlay({
    super.key,
    required this.title,
    required this.options,
    required this.onPick,
    this.onCancel,
    this.hint,
    this.twoColumn = false,
    this.maxWidth = 720,
  });

  final String title;
  final List<AncientChoiceOption> options;
  final ValueChanged<String> onPick;
  final VoidCallback? onCancel;
  final String? hint;
  final bool twoColumn;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    if (twoColumn) {
      for (var i = 0; i < options.length; i += 2) {
        rows.add(Padding(
          padding: const EdgeInsets.only(bottom: 10),
          // IntrinsicHeight 必须存在：Row 在纵向滚动容器里高度无界，
          // 直接 CrossAxisAlignment.stretch 会把子项高度撑成 infinity，
          // 触发「Cannot hit test a render box with no size」
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _buildOption(i)),
                const SizedBox(width: 12),
                Expanded(
                  // 占位必须给最小尺寸并屏蔽指针命中，避免 0×0 RenderBox 被 hitTest 断言
                  child: i + 1 < options.length
                      ? _buildOption(i + 1)
                      : const IgnorePointer(child: SizedBox(width: 8, height: 8)),
                ),
              ],
            ),
          ),
        ));
      }
    } else {
      for (var i = 0; i < options.length; i++) {
        rows.add(Padding(padding: const EdgeInsets.only(bottom: 10), child: _buildOption(i)));
      }
    }

    return Stack(
      children: [
        // 全屏极淡暗角 + 点空白关闭：必须显式占满全屏且尺寸确定
        // （0 尺寸容器会让桌面端 hitTest 直接断言失败）
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onCancel,
            child: const SizedBox.expand(child: _ChoiceVignette()),
          ),
        ),
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 金色艺术字标题
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xB3120B03),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xE6000000), width: 2.0),
                      boxShadow: const [
                        BoxShadow(color: Color(0x66FFC107), blurRadius: 18),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: Color(0xFFFFD54F),
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 5,
                            shadows: [Shadow(color: Colors.black, blurRadius: 6)],
                          ),
                        ),
                        if (options.length > 1)
                          const Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: Icon(Icons.expand_more, color: Color(0xFFFFD54F), size: 22),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  ...rows,
                  if (hint != null && hint!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        hint!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFD9C08A),
                          fontSize: 12.5,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (onCancel != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      // 用 GestureDetector 取代 TextButton/InkWell：
                      // InkWell 自带 MouseRegion，悬停期间销毁会与设备更新冲突
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onCancel,
                        child: Container(
                          key: const ValueKey('ancient-choice-cancel'),
                          constraints: const BoxConstraints(minWidth: 96, minHeight: 36),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0x33FF5252),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0x66FF8A80)),
                          ),
                          child: const Text('取消',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFFF8A80))),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOption(int index) {
    final o = options[index];
    final enabled = !o.locked;
    final gradient = enabled
        ? const [Color(0xF2FBEFD0), Color(0xF2D9BE86)]
        : const [Color(0xCC3A2E1C), Color(0xCC241B0F)];
    final textColor = enabled ? const Color(0xFF5A1114) : const Color(0xFF8D7A57);
    final borderColor = enabled ? const Color(0xFFFFC107) : const Color(0x66000000);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? () => onPick(o.key) : null,
      child: ConstrainedBox(
        // 任何一帧排版都必须有非零尺寸，否则桌面端 hitTest 会断言
        constraints: const BoxConstraints(minWidth: 160, minHeight: 48),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: gradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: borderColor, width: enabled ? 1.8 : 1.2),
          boxShadow: enabled
              ? const [BoxShadow(color: Color(0x66FFC107), blurRadius: 12, spreadRadius: 0.5)]
              : null,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                o.label,
                style: TextStyle(
                  color: textColor,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  height: 1.3,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            if (o.cost != null && o.cost!.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(left: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: enabled ? const Color(0xCC8E1B1B) : const Color(0xCC2A1A12),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: const Color(0x99FFCDD2), width: 0.8),
                ),
                child: Text(
                  o.cost!,
                  style: const TextStyle(
                    color: Color(0xFFFFE0E0),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            if (o.locked)
              const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Icon(Icons.lock, size: 15, color: Color(0xFFD7CCC8)),
              ),
          ],
        ),
        ),
      ),
    );
  }

  /// 以透明路由弹出（不遮挡牌桌、不需要确认按钮）。
  static Future<void> show(
    BuildContext context, {
    required String title,
    required List<AncientChoiceOption> options,
    required ValueChanged<String> onPick,
    VoidCallback? onCancel,
    String? hint,
    bool twoColumn = false,
  }) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: onCancel != null,
      barrierLabel: 'ancient-choice',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (ctx, _, __) => AncientChoiceOverlay(
        title: title,
        options: options,
        onPick: (k) {
          // 桌面端约束：绝不能在指针事件回调里同步销毁浮层（会命中
          // mouse_tracker 的 !_debugDuringDeviceUpdate 断言），延到本帧结束再 pop
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (ctx.mounted) Navigator.of(ctx).pop();
            onPick(k);
          });
        },
        onCancel: onCancel == null
            ? null
            : () {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  onCancel();
                });
              },
        hint: hint,
        twoColumn: twoColumn,
      ),
      transitionBuilder: (_, anim, __, child) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: Tween<double>(begin: 0.96, end: 1).animate(anim), child: child),
      ),
    );
  }
}

class _ChoiceVignette extends StatelessWidget {
  const _ChoiceVignette();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0x66000000),
            Color(0x14000000),
            Color(0x00000000),
            Color(0x14000000),
            Color(0x66000000),
          ],
          stops: [0.0, 0.26, 0.5, 0.74, 1.0],
        ),
      ),
      child: SizedBox.expand(),
    );
  }
}
