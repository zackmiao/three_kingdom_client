/// 全局常量配置：版本号、GitHub Releases 仓库、网络默认值。
///
/// 【使用说明】把 [githubOwner] / [githubRepo] 改成你自己的仓库即可启用自动更新：
///   - 仓库需要建 Release，并把安装包（ThreeKingdom_Setup_vX.Y.Z.exe）作为附件上传；
///   - tag_name 建议写成 `v1.0.1` 这种形式，客户端据此比较版本。
class AppConfig {
  AppConfig._();

  /// 产品名（显示在窗口标题、关于页与安装包脚本里）
  static const String appName = '三国杀 · 局域网对战';

  /// 对外显示的版本号（与 pubspec.yaml 的 version 前半段保持一致：1.3.2+1）
  static const String version = '1.3.2';

  /// 构建号（必须与 pubspec.yaml 里 `version: 1.3.2+N` 的 `+N` 保持一致，发布脚本读的是 pubspec）
  static const int buildNumber = 1;

  /// GitHub 仓库所有者 / 仓库名：改成你自己的仓库后自动更新才会生效
  static const String githubOwner = 'zackmiao';
  static const String githubRepo = 'three_kingdom_client';

  /// GitHub Releases 最新版本接口
  static String get latestReleaseApi =>
      'https://api.github.com/repos/$githubOwner/$githubRepo/releases/latest';

  /// Release 页面（接口不可用时给用户兜底跳转）
  static String get releasesPage =>
      'https://github.com/$githubOwner/$githubRepo/releases';

  /// 完整版本串：v1.3.2
  static String get displayVersion => 'v$version';

  /// 默认服务端端口（客户端连接页提示用）
  static const int defaultServerPort = 9050;
}
