import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

/// 双端共存的屏幕形态判定工具。
///
/// Windows 桌面端在常规大屏窗口下始终走原有横屏布局；Android 手机端
/// （或窄且高的窗口）走竖屏布局。所有页面都通过本工具分支，避免
/// 两套入口各写一份平台判断。
class ScreenLayout {
  ScreenLayout._();

  /// 触控热区统一下限（dp）。移动端技能键、确定/跳过按钮、弹窗按钮
  /// 等都必须不小于该尺寸。
  static const double minTouchTarget = 44.0;

  /// 是否为竖屏手机布局。
  ///
  /// - Android / iOS：竖屏即走手机布局（横屏手机仍走横屏自适应）。
  /// - 其余平台：窗口窄且高（宽 < 700 且高 > 宽）时按竖屏手机布局处理，
  ///   方便在桌面端缩窄窗口调试；正常大屏窗口不受影响。
  static bool isPortraitMobile(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    final bool mobilePlatform = !kIsWeb && (Platform.isAndroid || Platform.isIOS);
    if (mobilePlatform) return size.height >= size.width;
    return size.width < 700 && size.height > size.width;
  }

  /// 窄屏（含 360dp 宽手机与部分窄窗口），用于弹窗 / 浮层收窄与改排。
  static bool isNarrow(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    return isPortraitMobile(context) || size.width < 520;
  }
}
