// 局内全局浮层（唯一交互动层）
//
// 铁律（见 ARCHITECTURE_STANDARDS.md）：
//   1. 牌桌内禁止 showDialog / showGeneralDialog / 任何 Navigator 路由级弹窗；
//   2. 所有交互浮层（选项、检视手牌、五谷选牌、判定结果、拼点、设置、结算…）
//      统一 push 到 GlobalOverlays，由 GameRoomScreen 顶层唯一的
//      [GlobalOverlayLayer] 渲染；
//   3. 浮层开合只通知本层重建，绝不 setState 牌桌 / 席位 / 手牌；
//   4. 浮层骨架固定尺寸 + 纯色暗金边框，禁用 IntrinsicHeight / IntrinsicWidth、
//      禁用嵌套 SingleChildScrollView、禁用重投影阴影（Windows 桌面端零卡顿）；
//   5. 浮层提示音走 AudioService 的内存预热别名通道（非阻塞，不读盘）。
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../services/audio_service.dart';
import 'ancient_choice_overlay.dart';

/// 暗金配色（浮层统一色板，禁止各浮层各写一套颜色）
const Color kOverlayGold = Color(0xFFD4AF37);
const Color kOverlayGoldDim = Color(0x66D4AF37);
const Color kOverlayInk = Color(0xFF14100A);
const Color kOverlayInkDeep = Color(0xFF0C0905);
const Color kOverlayInkRaised = Color(0xFF1E170E);
const Color kOverlayText = Color(0xFFF0E3C2);
const Color kOverlayMuted = Color(0xFFB9A57A);
const Color kOverlayDanger = Color(0xFFC0392B);

/// 浮层容器固定尺寸上限（安全区，不随内容测量变化，避免每帧重排）
const double kOverlayMaxWidth = 760;
const double kOverlayMaxHeight = 620;

/// 通用浮层的**最小宽度**：技能详情、确认框这类短文案弹窗也不许缩成一小团。
/// 屏幕本身更窄时按屏宽 92% 收缩（见 [OverlayShell.build]）。
const double kOverlayMinWidth = 460;

/// 一条浮层请求。
class GlobalOverlayEntry {
  GlobalOverlayEntry({
    required this.id,
    required this.builder,
    required this.barrierDismissible,
    required this.scrim,
    this.name = '',
  });

  final int id;
  final WidgetBuilder builder;

  /// 点击暗色背景是否关闭（仅对自带 scrim 的浮层生效）。
  final bool barrierDismissible;

  /// 是否由本层绘制全屏暗色遮罩（古风选项面板自带暗角时为 false）。
  final bool scrim;

  /// 调试用名字（协议命令名 / 技能名）。
  final String name;

  final Completer<Object?> completer = Completer<Object?>();
}

/// 全局浮层控制器：**唯一**的浮层入口。
///
/// 单例存在的原因：各武将 / 各界面都是 `part of` 或普通文件里的静态方法，
/// 统一从这里 push，才能保证「全项目只有一层浮层」。
class GlobalOverlays extends ChangeNotifier {
  GlobalOverlays._();

  static final GlobalOverlays instance = GlobalOverlays._();

  /// 仅供测试：每个用例拿一份独立控制器，避免单例状态串味。
  @visibleForTesting
  factory GlobalOverlays.isolated() = GlobalOverlays._;

  final List<GlobalOverlayEntry> _stack = <GlobalOverlayEntry>[];
  int _seq = 0;
  bool _notifyPending = false;
  bool _disposed = false;

  List<GlobalOverlayEntry> get entries => List<GlobalOverlayEntry>.unmodifiable(_stack);

  bool get isEmpty => _stack.isEmpty;

  bool get isNotEmpty => _stack.isNotEmpty;

  int get depth => _stack.length;

  /// 顶层浮层名字（调试 / 测试断言用）。
  String get topName => _stack.isEmpty ? '' : _stack.last.name;

  /// 压入一层浮层，返回结果 Future。
  Future<T?> push<T>(
    WidgetBuilder builder, {
    String name = '',
    bool barrierDismissible = false,
    bool scrim = true,
    bool clearFirst = false,
  }) {
    if (clearFirst) clearAll();
    // 防重：同一 name 的浮层已经在最顶层时，直接复用那一次 Future。
    // 桌面端双击 / 手柄连发 / 协议重发都会瞬间触发两次 push，
    // 重复入栈会让浮层叠两层、并让关闭时多一次无效重建。
    if (name.isNotEmpty && _stack.isNotEmpty && _stack.last.name == name) {
      return _stack.last.completer.future.then<T?>((Object? v) => v is T ? v : null);
    }
    final entry = GlobalOverlayEntry(
      id: ++_seq,
      builder: builder,
      barrierDismissible: barrierDismissible,
      scrim: scrim,
      name: name,
    );
    _stack.add(entry);
    notifyListeners();
    // 提示音延到下一帧：MCI / PlaySoundW 首次调用可能做设备初始化，
    // 放在推入浮层的同一帧里会让「点设置」这类操作出现可感知的卡顿。
    _playClickLater();
    return entry.completer.future.then<T?>((Object? v) => v is T ? v : null);
  }

  bool _clickScheduled = false;

  void _playClickLater() {
    if (_clickScheduled) return;
    _clickScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _clickScheduled = false;
      AudioService.instance.playSfx('click');
    });
  }

  /// 关闭最顶层浮层。
  ///
  /// 之所以延到下一帧再通知：桌面端在指针事件回调里同步销毁 MouseRegion 会命中
  /// `!_debugDuringDeviceUpdate` 断言（旧路由弹窗踩过同样的坑）。
  void pop<T>([T? result]) {
    if (_stack.isEmpty) return;
    final entry = _stack.removeLast();
    if (!entry.completer.isCompleted) entry.completer.complete(result);
    _notifyNextFrame();
  }

  /// 关闭指定 id 的浮层（只允许关当前这一层，避免误关上层）。
  void popIfTop<T>(int id, [T? result]) {
    if (_stack.isEmpty || _stack.last.id != id) return;
    pop<T>(result);
  }

  /// 清空所有浮层（对局结束 / 页面销毁时调用，未完成的 Future 一律返回 null）。
  void clearAll() {
    if (_stack.isEmpty) return;
    final pending = List<GlobalOverlayEntry>.of(_stack);
    _stack.clear();
    for (final e in pending) {
      if (!e.completer.isCompleted) e.completer.complete(null);
    }
    _notifyNextFrame();
  }

  /// 「栈顶同类互斥」+「协议状态自动清理」：
  /// 服务端进入新阶段（新的 ASK_ACTION / ROUND_START / 角色阵亡）时，上一阶段的
  /// 交互浮层已经过期，必须自动退场，否则栈里会堆积没人能点掉的旧面板，
  /// 既挡住新阶段操作、又让玩家误点旧面板回一个过期应答。
  ///
  /// [keep] 里的名字**永不清理**（如 `judge` 判定结果展示、`settings` 用户主动打开
  /// 的面板）。名字匹配规则：完全相等，或清理项是 `keep` 的 `前缀:`（即 `keep` 传
  /// `choice` 也能保住 `choice:清正`）。
  ///
  /// 返回被清掉的层数，便于调用方打点。
  int popAllExcept([List<String> keep = const <String>[]]) {
    if (_stack.isEmpty) return 0;
    bool kept(String name) {
      if (name.isEmpty) return false;
      for (final k in keep) {
        if (k.isEmpty) continue;
        if (name == k || name.startsWith('$k:')) return true;
      }
      return false;
    }

    final doomed = <GlobalOverlayEntry>[];
    for (final e in _stack) {
      if (!kept(e.name)) doomed.add(e);
    }
    if (doomed.isEmpty) return 0;
    _stack.removeWhere(doomed.contains);
    for (final e in doomed) {
      if (!e.completer.isCompleted) e.completer.complete(null);
    }
    _notifyNextFrame();
    return doomed.length;
  }

  void _notifyNextFrame() {
    if (_disposed) return;
    if (_notifyPending) return;
    _notifyPending = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _notifyPending = false;
      if (_disposed) return;
      notifyListeners();
    });
    SchedulerBinding.instance.scheduleFrame();
  }

  /// 轻量确认框（替代 showDialog<bool> 的 AlertDialog）。
  Future<bool?> confirm({
    required String title,
    required String message,
    String confirmText = '确定',
    String cancelText = '取消',
    bool danger = false,
  }) {
    return push<bool>(
      (BuildContext ctx) => _ConfirmPane(
        title: title,
        message: message,
        confirmText: confirmText,
        cancelText: cancelText,
        danger: danger,
        // 走本控制器而不是 GlobalOverlays.instance，保证「谁 push、谁 pop」
        onCancel: () => pop<bool>(false),
        onConfirm: () => pop<bool>(true),
      ),
      name: 'confirm:$title',
      barrierDismissible: true,
      scrim: true,
    );
  }

  /// 纯提示框（替代 AlertDialog 单按钮的信息弹窗）。
  Future<void> info({
    required String title,
    required String body,
    String closeText = '知道了',
    double width = 620,
  }) {
    return push<void>(
      (BuildContext ctx) => _InfoPane(
        title: title,
        body: body,
        closeText: closeText,
        width: width,
        onClose: () => pop<void>(),
      ),
      name: 'info:$title',
      barrierDismissible: true,
      scrim: true,
    );
  }

  /// 古风选项面板（多选一 / 多选分支统一入口）。
  Future<String?> choose({
    required String title,
    required List<AncientChoiceOption> options,
    String? hint,
    bool twoColumn = false,
    bool cancellable = true,
    String name = '',
  }) {
    return push<String>(
      (BuildContext ctx) => AncientChoiceOverlay(
        title: title,
        options: options,
        hint: hint,
        twoColumn: twoColumn,
        onPick: (String key) => pop<String>(key),
        onCancel: cancellable ? () => pop<String>(null) : null,
      ),
      name: name.isEmpty ? 'choose:$title' : name,
      // 古风面板自带全屏暗角与点空白关闭，本层不再叠加第二层遮罩
      scrim: false,
      barrierDismissible: false,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    clearAll();
    super.dispose();
  }
}

/// 牌桌最顶层的唯一浮层层：只监听 [GlobalOverlays]。
class GlobalOverlayLayer extends StatelessWidget {
  const GlobalOverlayLayer({super.key, this.controller});

  final GlobalOverlays? controller;

  @override
  Widget build(BuildContext context) {
    final GlobalOverlays c = controller ?? GlobalOverlays.instance;
    // 【必须】给浮层树补一个 Overlay 祖先：
    // 本层挂在 MaterialApp.builder 里，位于 Navigator（自带 Overlay）之外；
    // 而 Slider 的拖动气泡、Tooltip 等依赖 OverlayPortal 的组件会沿树向上找
    // Overlay —— 找不到就是红屏 "No Overlay widget found"。
    // 这里自建一个只装一条 entry 的轻量 Overlay（不是路由，不参与 Navigator），
    // 浮层本身仍由 GlobalOverlays 这一个数据源驱动。
    return Overlay(
      initialEntries: <OverlayEntry>[
        OverlayEntry(
          builder: (BuildContext overlayContext) => ListenableBuilder(
            listenable: c,
            builder: (BuildContext context, Widget? _) {
              final List<GlobalOverlayEntry> entries = c.entries;
              if (entries.isEmpty) return const SizedBox.shrink();
              return Stack(
                children: <Widget>[
                  for (final GlobalOverlayEntry e in entries)
                    _OverlayPane(
                        key: ValueKey<int>(e.id), entry: e, controller: c),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _OverlayPane extends StatelessWidget {
  const _OverlayPane({super.key, required this.entry, required this.controller});

  final GlobalOverlayEntry entry;
  final GlobalOverlays controller;

  @override
  Widget build(BuildContext context) {
    // 浮层挂在 App 根节点的 Stack 上（MaterialApp.builder），位于 Navigator/Material
    // 之外 —— 所以这里补一个透明 Material，否则面板里的 ChoiceChip / IconButton /
    // InkWell 这类需要 Material 祖先的组件会直接抛断言。
    // 注意：Material 必须放在 Positioned 里面（Positioned 的父级必须是 Stack）。
    return Positioned.fill(
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
        children: <Widget>[
          if (entry.scrim)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: entry.barrierDismissible
                    ? () => controller.popIfTop<Object?>(entry.id)
                    : null,
                // 纯色遮罩（无渐变、无阴影、无模糊）：桌面端合成成本最低
                child: const ColoredBox(color: Color(0xB3060402)),
              ),
            ),
          // 入场：150ms easeOutCubic 淡入 + 0.98→1 微缩放。
          // 只做 opacity/transform（合成层），不触发布局；且是 TweenAnimationBuilder，
          // 一次性动画、不需要外部 controller，关闭时直接移除即可（无退场动画 = 零延迟）。
          Positioned.fill(
            child: SafeArea(
              // 手机端：浮层内容避开刘海/挖孔与底部手势条（桌面端 insets 为 0）
              child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: const Duration(milliseconds: 150),
              curve: Curves.easeOutCubic,
              child: entry.builder(context),
              builder: (context, t, child) => Opacity(
                opacity: t,
                child: Transform.scale(scale: 0.98 + 0.02 * t, child: child),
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

/// 浮层标准骨架：**固定安全区尺寸** + 纯色暗金边框，内部单一滚动区。
///
/// 这是全项目唯一允许的浮层容器：新武将的新面板必须复用它，不得自造。
class OverlayShell extends StatelessWidget {
  const OverlayShell({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.actions = const <Widget>[],
    this.width = kOverlayMaxWidth,
    this.height,
    this.accent = kOverlayGold,
    this.headerTrailing,
  });

  final String title;
  final Widget child;

  /// 标题下方一行小字（如「剩余 2 张」「目标：曹操」）。
  final String? subtitle;

  /// 底部按钮区（为空则不占高度）。
  final List<Widget> actions;

  /// 固定宽度（超出屏幕时按屏幕宽度 92% 收缩，仍然不依赖内容测量）。
  final double width;

  /// 固定高度（默认按屏幕高度的 64% 夹取，永不随内容变化跳动）。
  final double? height;

  final Color accent;

  /// 头部右侧附件（关闭按钮等）。
  final Widget? headerTrailing;

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);
    // 手机竖屏（360~430dp）不再强制 460 的最小宽度，避免把按钮/标题挤出屏幕。
    final bool narrow = screen.width < 520;
    // 通用弹窗不小于 kOverlayMinWidth（技能详情/确认框不再缩成一小团），
    // 但绝不超出屏幕 94%。
    final double wanted = width < kOverlayMinWidth ? kOverlayMinWidth : width;
    final double w = narrow
        ? screen.width - 16
        : (wanted > screen.width * 0.94 ? screen.width * 0.94 : wanted);
    // 手机横屏可用高度只有 360~430dp：短屏取屏高 86%，桌面仍为 64%。
    final double hFraction = screen.height < 600 ? 0.86 : 0.64;
    final double h = height ?? (screen.height * hFraction).clamp(240.0, kOverlayMaxHeight);
    final double hh = h > screen.height * 0.9 ? screen.height * 0.9 : h;

    return Center(
      child: SizedBox(
        width: w,
        height: hh,
        child: Container(
          decoration: BoxDecoration(
            color: kOverlayInk,
            border: Border.all(color: accent, width: 1.2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // 头部：固定 58 高，标题 + 副标题 + 右侧附件
              SizedBox(
                height: narrow ? 50 : 58,
                child: Padding(
                  padding: EdgeInsets.only(left: narrow ? 12 : 18, right: 10),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: accent,
                                fontSize: narrow ? 16 : 20,
                                fontWeight: FontWeight.w900,
                                letterSpacing: narrow ? 1 : 2,
                              ),
                            ),
                            if (subtitle != null && subtitle!.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  subtitle!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: kOverlayMuted,
                                    fontSize: narrow ? 11 : 12.5,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (headerTrailing != null) headerTrailing!,
                    ],
                  ),
                ),
              ),
              Container(height: 1, color: kOverlayGoldDim),
              // 主体：单一滚动区（禁止再嵌套第二个滚动容器）
              Expanded(
                child: Padding(
                  padding: narrow
                      ? const EdgeInsets.fromLTRB(12, 10, 12, 10)
                      : const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  child: child,
                ),
              ),
              if (actions.isNotEmpty) ...<Widget>[
                Container(height: 1, color: kOverlayGoldDim),
                SizedBox(
                  height: narrow ? 56 : 58,
                  child: narrow
                      ? Center(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            reverse: true,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                for (int i = 0; i < actions.length; i++)
                                  Padding(
                                    padding: EdgeInsets.only(
                                      left: i == 0 ? 0 : 8,
                                    ),
                                    child: actions[i],
                                  ),
                              ],
                            ),
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: <Widget>[
                            for (int i = 0; i < actions.length; i++)
                              Padding(
                                padding: EdgeInsets.only(
                                  left: 10,
                                  right: i == actions.length - 1 ? 16 : 0,
                                ),
                                child: actions[i],
                              ),
                          ],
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

/// 浮层标准按钮（固定最小尺寸，不用 IntrinsicWidth / IntrinsicHeight）。
class OverlayButton extends StatelessWidget {
  const OverlayButton({
    super.key,
    required this.label,
    required this.onTap,
    this.primary = false,
    this.danger = false,
    this.width = 116,
    this.icon,
  });

  final String label;
  final VoidCallback? onTap;
  final bool primary;
  final bool danger;
  final double width;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    final Color accent = danger
        ? kOverlayDanger
        : (primary ? kOverlayGold : kOverlayMuted);
    return SizedBox(
      width: width,
      // 触控热区 ≥40dp（手机手指点得中；桌面仅略增 6px）
      height: 44,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: primary && enabled ? const Color(0xFF3A2C10) : kOverlayInkRaised,
            border: Border.all(
              color: enabled ? accent : const Color(0x33FFFFFF),
              width: 1.1,
            ),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (icon != null)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Icon(icon, size: 15, color: enabled ? accent : kOverlayMuted),
                ),
              Text(
                label,
                style: TextStyle(
                  color: enabled ? accent : const Color(0x66FFFFFF),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConfirmPane extends StatelessWidget {
  const _ConfirmPane({
    required this.title,
    required this.message,
    required this.confirmText,
    required this.cancelText,
    required this.danger,
    required this.onCancel,
    required this.onConfirm,
  });

  final String title;
  final String message;
  final String confirmText;
  final String cancelText;
  final bool danger;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    return OverlayShell(
      title: title,
      width: 520,
      height: 250,
      accent: danger ? kOverlayDanger : kOverlayGold,
      child: SingleChildScrollView(
        child: Text(
          message,
          style: const TextStyle(color: kOverlayText, fontSize: 14.5, height: 1.6),
        ),
      ),
      actions: <Widget>[
        OverlayButton(
          label: cancelText,
          onTap: onCancel,
        ),
        OverlayButton(
          label: confirmText,
          primary: true,
          danger: danger,
          onTap: onConfirm,
        ),
      ],
    );
  }
}

class _InfoPane extends StatelessWidget {
  const _InfoPane({
    required this.title,
    required this.body,
    required this.closeText,
    required this.width,
    required this.onClose,
  });

  final String title;
  final String body;
  final String closeText;
  final double width;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return OverlayShell(
      title: title,
      width: width,
      child: SingleChildScrollView(
        child: Text(
          body,
          style: const TextStyle(color: kOverlayText, fontSize: 13.5, height: 1.65),
        ),
      ),
      actions: <Widget>[
        OverlayButton(
          label: closeText,
          primary: true,
          onTap: onClose,
        ),
      ],
    );
  }
}
