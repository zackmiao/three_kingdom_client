/// 全局常量配置：版本号、GitHub Releases 仓库、网络默认值。
///
/// 【使用说明】把 [githubOwner] / [githubRepo] 改成你自己的仓库即可启用自动更新：
///   - 仓库需要建 Release，并把安装包（ThreeKingdom_Setup_vX.Y.Z.exe）作为附件上传；
///   - tag_name 建议写成 `v1.0.1` 这种形式，客户端据此比较版本。
class AppConfig {
  AppConfig._();

  /// 产品名（显示在窗口标题、关于页与安装包脚本里）
  static const String appName = '三国杀 · 局域网对战';

  /// 对外显示的版本号（与 pubspec.yaml 的 version 前半段保持一致：1.5.5+1）
  static const String version = '1.5.5';

  /// 构建号（必须与 pubspec.yaml 里 `version: 1.5.5+N` 的 `+N` 保持一致，发布脚本读的是 pubspec）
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

  /// 完整版本串：v1.5.5
  static String get displayVersion => 'v$version';

  /// 安装包下载加速镜像前缀（按顺序优先尝试；末尾带不带 `/` 都可以）。
  /// 镜像地址 = 前缀 + Release 资产原始 URL，例如
  ///   `https://gh-proxy.com/https://github.com/zackmiao/three_kingdom_client/releases/download/v1.5.5/ThreeKingdom_Setup_v1.5.5.exe`
  /// 镜像失败或过慢会自动换下一个源，最后回退直连 GitHub。
  /// **留空列表即可改回「只走直连 GitHub」**；下载完成后仍会按 Release 附件大小做强校验。
  static const List<String> downloadMirrorPrefixes = <String>[
    'https://gh-proxy.com/',
  ];

  /// 默认服务端端口（客户端连接页提示用）
  static const int defaultServerPort = 9050;
}
