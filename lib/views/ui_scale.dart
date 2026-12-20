import 'dart:math' as math;
import 'package:flutter/widgets.dart';

/// 设计基准分辨率（窗口默认 1500×940）。
///
/// 战局界面所有尺寸都以这个基准手写，窗口比它大时再用
/// [ScaledStage] 整体等比放大，避免"全屏之后按键/字号反而变小"。
const double kDesignW = 1500;
const double kDesignH = 940;

/// 当前窗口相对设计基准的缩放倍率。
///
/// 全屏（1920×1080 等）时 > 1，整块战局等比放大，按键与字号跟着变大；
/// 窗口小于设计基准时按比例缩小，保证布局永远完整不裁切。
double stageScaleOf(BoxConstraints c) {
  if (!c.hasBoundedWidth || !c.hasBoundedHeight) return 1.0;
  final double s =
      math.min(c.maxWidth / kDesignW, c.maxHeight / kDesignH);
  return s.clamp(0.5, 2.2);
}

/// 手机端触控热区兜底：把「至少 40dp」换算成当前舞台逻辑尺寸。
///
/// 舞台被整体缩小时（手机会缩到 0.5~0.7 倍），一个 30 单位的按钮实际只有
/// 15~20dp，手指点不中。布局用此值做最小可点尺寸，桌面端（缩放≈1）保持不变。
double touchTargetMin(double fallback) {
  final double s = ScaledStage.lastScale;
  if (s <= 0) return fallback;
  final double target = 40.0 / s;
  return target > fallback ? target : fallback;
}

/// 把 [child] 按 [scale] 等比放大/缩小到铺满父级：内部仍以
/// `父级尺寸 / scale` 的逻辑尺寸布局，因此不会溢出，字号与图片也不会糊
/// （Flutter 的文字是矢量绘制，缩放后依旧清晰）。
class ScaledStage extends StatelessWidget {
  final Widget child;

  /// 额外的界面缩放（1.0 = 设计基准）。> 1 时界面元素变大、视野变窄；
  /// 由设置界面里的「界面缩放」驱动。
  final double extraScale;

  /// 最近一次布局实际采用的缩放倍率（舞台逻辑单位 → 屏幕逻辑像素）。
  /// 手机端触控热区兜底用它把「40dp」换算成舞台单位；
  /// 桌面端恒为 1 左右，因此不会被放大。
  static double lastScale = 1.0;

  const ScaledStage({super.key, required this.child, this.extraScale = 1.0});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      // 约束无界（例如被放进滚动视图）时不做缩放，直接交给子级布局
      if (!c.hasBoundedWidth || !c.hasBoundedHeight) return child;
      final double extra = extraScale.clamp(0.85, 1.15);
      // Windows 显示缩放（125% / 150% / 200%）会让 Flutter 的「逻辑分辨率」比
      // 物理分辨率小一圈：1500×940 的窗口在 150% 缩放下只有 1000×627 逻辑像素，
      // 于是 s≈0.67，整个界面（字号、牌面、按钮）都被压小 —— 这就是"UI 偏小"的根因。
      // 这里按 devicePixelRatio 补偿回来并夹在 1.0~1.4：
      //   dpr=1.00（100%）→ 不补偿，与原来完全一致；
      //   dpr=1.50（150%）→ 补偿 1.4 倍，视觉尺寸回到 100% 缩放的观感；
      //   dpr≥1.75（175%以上）→ 封顶 1.4，避免一屏只放得下三张牌。
      final double dpr = MediaQuery.maybeOf(context)?.devicePixelRatio ?? 1.0;
      final double dpiBoost = dpr.clamp(1.0, 1.4);
      final double s = stageScaleOf(c) * extra * dpiBoost;
      lastScale = s;
      if ((s - 1.0).abs() < 0.002) return SizedBox.expand(child: child);
      // 关键：子级逻辑尺寸 = 父级尺寸 / s，再整体缩放 s 倍，
      // 两个轴都恰好铺满，任何宽高比下都不会出现黑边或留白。
      return SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.fill,
          alignment: Alignment.center,
          child: SizedBox(
            width: c.maxWidth / s,
            height: c.maxHeight / s,
            child: child,
          ),
        ),
      );
    });
  }
}
