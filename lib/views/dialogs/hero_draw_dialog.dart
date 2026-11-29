import 'package:flutter/material.dart';

import '../../models/hero_model.dart';
import '../components/hero_portrait.dart';
import '../hero_book_screen.dart';

/// 开局抽将：从服务端抽到的 3 名候选武将里挑一位出战。
///
/// 候选列表由房间界面持有（重新抽取后服务端会再下发 HERO_CANDIDATES），
/// 这里用 ValueNotifier 跟随刷新，避免关掉弹窗再重开。
class HeroDrawDialog extends StatefulWidget {
  final ValueNotifier<List<HeroModel>> candidates;
  final String currentHero;
  final void Function(HeroModel hero) onPick;
  final VoidCallback? onReroll;

  /// 单张候选武将的「换」按钮回调（每位武将只能换一次，由服务端裁定）。
  final void Function(HeroModel hero)? onRerollHero;
  final String title;
  final bool dismissible;

  const HeroDrawDialog({
    super.key,
    required this.candidates,
    required this.currentHero,
    required this.onPick,
    this.onReroll,
    this.onRerollHero,
    this.title = '抽取武将',
    this.dismissible = true,
  });

  static Future<void> show(
    BuildContext context, {
    required ValueNotifier<List<HeroModel>> candidates,
    required String currentHero,
    required void Function(HeroModel hero) onPick,
    VoidCallback? onReroll,
    void Function(HeroModel hero)? onRerollHero,
    String title = '抽取武将',
    bool dismissible = true,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: dismissible,
      builder: (_) => HeroDrawDialog(
        candidates: candidates,
        currentHero: currentHero,
        onPick: onPick,
        onReroll: onReroll,
        onRerollHero: onRerollHero,
        title: title,
        dismissible: dismissible,
      ),
    );
  }

  @override
  State<HeroDrawDialog> createState() => _HeroDrawDialogState();
}

class _HeroDrawDialogState extends State<HeroDrawDialog> {
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Dialog(
      backgroundColor: const Color(0xFF1B1C24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: (size.width - 80).clamp(420.0, 900.0),
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
        child: ValueListenableBuilder<List<HeroModel>>(
          valueListenable: widget.candidates,
          builder: (context, list, _) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.style, color: Colors.amberAccent, size: 22),
                    const SizedBox(width: 8),
                    Text(widget.title,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold)),
                    const SizedBox(width: 10),
                    Text('从 ${list.length} 张候选将面中选择出战武将',
                        style: const TextStyle(color: Colors.white38, fontSize: 12)),
                  ],
                ),
                const SizedBox(height: 14),
                if (list.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: Text('正在抽将…', style: TextStyle(color: Colors.white54)),
                    ),
                  )
                else
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (int i = 0; i < list.length; i++)
                        _DrawCard(
                          hero: list[i],
                          selected: list[i].name == widget.currentHero,
                          delayMs: i * 90,
                          width: list.length > 3 ? 152.0 : 178.0,
                          onTap: () {
                            widget.onPick(list[i]);
                            Navigator.of(context).pop();
                          },
                          onReroll: widget.onRerollHero == null
                              ? null
                              : () {
                                  widget.onRerollHero!(list[i]);
                                  Navigator.of(context).pop();
                                },
                        ),
                    ],
                  ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (widget.onReroll != null)
                      TextButton.icon(
                        onPressed: widget.onReroll,
                        icon: const Icon(Icons.refresh, size: 18, color: Colors.cyanAccent),
                        label: const Text('重新抽取', style: TextStyle(color: Colors.cyanAccent)),
                      ),
                    TextButton.icon(
                      onPressed: () => HeroBookScreen.show(context),
                      icon: const Icon(Icons.menu_book, size: 18, color: Colors.white70),
                      label: const Text('武将图鉴', style: TextStyle(color: Colors.white70)),
                    ),
                    const Spacer(),
                    if (widget.dismissible)
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('稍后再选', style: TextStyle(color: Colors.white54)),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DrawCard extends StatefulWidget {
  final HeroModel hero;
  final bool selected;
  final int delayMs;
  final VoidCallback onTap;
  final VoidCallback? onReroll;
  final double width;

  const _DrawCard({
    required this.hero,
    required this.selected,
    required this.delayMs,
    required this.onTap,
    this.onReroll,
    this.width = 178,
  });

  @override
  State<_DrawCard> createState() => _DrawCardState();
}

class _DrawCardState extends State<_DrawCard> {
  /// 每位武将只能换一次：点过之后就锁住，避免连点换将。
  bool _rerolled = false;

  @override
  Widget build(BuildContext context) {
    final hero = widget.hero;
    final color = hero.color;
    final selected = widget.selected;
    final width = widget.width;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 320 + widget.delayMs),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.82 + 0.18 * t.clamp(0.0, 1.2), child: child),
      ),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: width,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? Colors.amberAccent : color.withValues(alpha: 0.7),
              width: selected ? 2.4 : 1.4,
            ),
            boxShadow: [
              if (selected)
                const BoxShadow(color: Color(0x88FFC107), blurRadius: 16, spreadRadius: 1),
            ],
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF262833), Color(0xFF14151B)],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
                child: SizedBox(
                  height: 200,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      HeroPortrait(hero: hero.name),
                      if (widget.onReroll != null)
                        Positioned(
                          right: 5,
                          top: 5,
                          child: _RerollButton(
                            used: _rerolled,
                            onTap: () {
                              if (_rerolled) return;
                              setState(() => _rerolled = true);
                              widget.onReroll!();
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(hero.name,
                            style: const TextStyle(
                                color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                        const Spacer(),
                        if (selected)
                          const Icon(Icons.check_circle, size: 14, color: Colors.amberAccent),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text('${hero.force} · ${hero.hp} 血',
                        style: TextStyle(color: color, fontSize: 11)),
                    const SizedBox(height: 5),
                    for (final s in hero.skills)
                      Text('· ${s.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: s.isActive ? Colors.amberAccent : Colors.white60,
                              fontSize: 10.5)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 候选卡右上角的「换」按钮：每位武将只能用一次。
class _RerollButton extends StatelessWidget {
  final bool used;
  final VoidCallback onTap;

  const _RerollButton({required this.used, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final bg = used ? const Color(0xAA2A2A2A) : const Color(0xE6402C10);
    final fg = used ? Colors.white38 : const Color(0xFFFFD54F);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: used ? Colors.white12 : const Color(0xFFC9A227), width: 1.2),
          boxShadow: used
              ? null
              : const [BoxShadow(color: Color(0x66FFC107), blurRadius: 8, spreadRadius: 0.5)],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(used ? Icons.lock_outline : Icons.swap_horiz, size: 12, color: fg),
            const SizedBox(width: 2),
            Text(used ? '已换' : '换',
                style: TextStyle(color: fg, fontSize: 10.5, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}
