import 'package:flutter/material.dart';

/// 技能转化浮层（两阶段动态切换）：
///
/// 阶段一（未选牌）：中央悬浮金色艺术标题 + 纵向古风横幅选项，无实心黑框，
/// 只保留极淡的上下暗角，完全不遮挡牌桌纹理与席位。
///
/// 阶段二（已选牌）：[collapsed] 为 true，整块收起隐藏，改由被选中的手牌
/// 卡面中央贴「殺/雷殺/火殺」铭牌，提示与【取消】统一放到底部操作栏。
class SkillConversionOverlay extends StatelessWidget {
  const SkillConversionOverlay({
    super.key,
    required this.title,
    required this.options,
    required this.selectedIndex,
    required this.onCancel,
    this.onSelect,
    this.collapsed = false,
    this.lockedOptions = const <String>{},
    this.width = 560,
    this.columns = 1,
  });

  /// 技能名（如「武圣」），渲染为大字标题。
  final String title;

  /// 可选声明的牌名（如 ['殺','雷殺','火殺']）。
  final List<String> options;

  /// 当前选中的声明项下标。
  final int selectedIndex;

  /// 收起状态（已选中手牌时整块隐藏）。
  final bool collapsed;

  /// 取消回调（保留给外部调用方，浮层本身不再渲染取消按钮）。
  final VoidCallback onCancel;

  final ValueChanged<int>? onSelect;

  /// 次数用尽等原因导致暂不可选的声明项（渲染为灰化 + 锁图标）。
  final Set<String> lockedOptions;

  final double width;

  /// 选项列数：默认单列纵向横幅（武圣 / 龙胆 原样）；多牌型技能（如【滔乱】18 项）
  /// 用多列网格排布，并限制最大高度可滚动，确保绝不压到屏幕底部操作栏与手牌区。
  final int columns;

  @override
  Widget build(BuildContext context) {
    // 未激活时返回裸的 0 尺寸占位，且屏蔽 pointer，避免桌面端 hitTest 断言
    if (collapsed) {
      return const IgnorePointer(ignoring: true, child: SizedBox.shrink());
    }
    // 手机竖屏：宽度不超过可视区域，多列在窄屏自动退化为单列。
    final double maxW = MediaQuery.sizeOf(context).width - 20;
    final double effW = width > maxW ? maxW : width;
    final bool narrow = effW < 420;
    final int cols = (columns > 1 && effW < columns * 206 + 8 * (columns - 1))
        ? 1
        : columns;
    Widget option(int i) => GestureDetector(
          onTap: (onSelect == null || lockedOptions.contains(options[i]))
              ? null
              : () => onSelect!(i),
          child: _BannerOption(
            text: options[i],
            active: i == selectedIndex,
            locked: lockedOptions.contains(options[i]),
          ),
        );

    final Widget optionList;
    if (cols > 1) {
      final List<Widget> rows = <Widget>[];
      for (var i = 0; i < options.length; i += cols) {
        rows.add(Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (var j = 0; j < cols; j++) ...<Widget>[
              if (j > 0) const SizedBox(width: 8),
              if (i + j < options.length)
                option(i + j)
              else
                const SizedBox(width: 206),
            ],
          ],
        ));
        if (i + cols < options.length) rows.add(const SizedBox(height: 9));
      }
      optionList = Column(mainAxisSize: MainAxisSize.min, children: rows);
    } else {
      optionList = Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (var i = 0; i < options.length; i++) ...<Widget>[
            option(i),
            if (i != options.length - 1) const SizedBox(height: 9),
          ],
        ],
      );
    }

    final double maxListHeight = MediaQuery.of(context).size.height * 0.52;
    return SizedBox(
      width: effW,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 阶段一：金色艺术标题（通透底 + 黑色描边框，悬浮在牌桌上）
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: narrow ? 14 : 24,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: const Color(0x33120B03),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xE6000000), width: 2.2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 10,
                    color: Color(0xFFFFD54F),
                    shadows: [
                      Shadow(color: Color(0xFF000000), blurRadius: 4),
                      Shadow(color: Color(0xCC3A1F00), blurRadius: 16, offset: Offset(0, 3)),
                      Shadow(color: Color(0x66FFC107), blurRadius: 26),
                    ],
                  ).copyWith(
                    fontSize: narrow ? 24 : 30,
                    letterSpacing: narrow ? 6 : 10,
                  ),
                ),
                if (options.length > 1) ...[
                  const SizedBox(width: 2),
                  const Icon(Icons.expand_more, color: Color(0xFFFFD54F), size: 26),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxListHeight),
            child: SingleChildScrollView(child: optionList),
          ),
        ],
      ),
    );
  }
}

class _BannerOption extends StatelessWidget {
  const _BannerOption({required this.text, required this.active, this.locked = false});

  final String text;
  final bool active;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: const Color(0xF2000000), width: 2.4),
      ),
      child: _inner(),
    );
  }

  Widget _inner() {
    return Opacity(
      opacity: locked ? 0.42 : 1.0,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 206,
            height: 58,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: active
                    ? const [Color(0xF7FDF3D6), Color(0xF7D9BE86)]
                    : const [Color(0xCC3A2E1C), Color(0xCC241B0F)],
              ),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: active ? const Color(0xFFFFC107) : const Color(0x66FFC94D),
                width: active ? 2.2 : 1,
              ),
              boxShadow: active
                  ? const [
                      BoxShadow(color: Color(0x99FFC107), blurRadius: 18, spreadRadius: 1),
                    ]
                  : const [
                      BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 3)),
                    ],
            ),
            child: Center(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 31,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 4,
                  color: active ? const Color(0xFF5A1114) : const Color(0xFFD9C08A),
                  shadows: active
                      ? const [Shadow(color: Colors.white70, blurRadius: 8)]
                      : null,
                ),
              ),
            ),
          ),
          // 次数用尽的声明项：中央叠一枚暗铁色锁图标
          if (locked)
            const Icon(Icons.lock, size: 26, color: Color(0xFFE0E0E0)),
        ],
      ),
    );
  }
}

/// 全屏极淡上下暗角：只在屏幕上下两端压一点点暗，不遮挡牌桌中央。
class ConversionVignette extends StatelessWidget {
  const ConversionVignette({super.key});

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0x8C000000),
              Color(0x14000000),
              Color(0x00000000),
              Color(0x14000000),
              Color(0x8C000000),
            ],
            stops: [0.0, 0.22, 0.5, 0.78, 1.0],
          ),
        ),
      ),
    );
  }
}
