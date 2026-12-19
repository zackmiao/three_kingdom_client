import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../config/app_config.dart';

/// GitHub Release 信息（只保留客户端用得到的字段）
class ReleaseInfo {
  final String tagName;
  final String name;
  final String body;
  final String htmlUrl;
  final String? assetUrl;
  final String? assetName;
  final int assetSize;

  const ReleaseInfo({
    required this.tagName,
    required this.name,
    required this.body,
    required this.htmlUrl,
    this.assetUrl,
    this.assetName,
    this.assetSize = 0,
  });

  static ReleaseInfo? fromJson(Map<String, dynamic> json) {
    final tag = (json['tag_name'] ?? '').toString();
    if (tag.isEmpty) return null;
    String? assetUrl;
    String? assetName;
    var assetSize = 0;
    final assets = json['assets'];
    if (assets is List) {
      for (final a in assets) {
        if (a is! Map) continue;
        final n = (a['name'] ?? '').toString();
        final u = (a['browser_download_url'] ?? '').toString();
        if (n.toLowerCase().endsWith('.exe') && u.isNotEmpty) {
          assetUrl = u;
          assetName = n;
          assetSize = int.tryParse('${a['size'] ?? 0}') ?? 0;
          break;
        }
      }
    }
    return ReleaseInfo(
      tagName: tag,
      name: (json['name'] ?? tag).toString(),
      body: (json['body'] ?? '').toString(),
      htmlUrl: (json['html_url'] ?? AppConfig.releasesPage).toString(),
      assetUrl: assetUrl,
      assetName: assetName,
      assetSize: assetSize,
    );
  }
}

/// 更新强度
///  - [none]：已是最新
///  - [recommended]：仅修订号升级（1.0.0 → 1.0.1），可「稍后再说」，联机向下兼容
///  - [forced]：主/次版本变化或 Release 说明里含 [FORCE]，必须更新后才能联机
enum UpdateLevel { none, recommended, forced }

class UpdateCheckResult {
  final ReleaseInfo release;
  final UpdateLevel level;

  const UpdateCheckResult({required this.release, required this.level});

  String get remoteVersion => normalizeVersion(release.tagName);
  String get localVersion => AppConfig.version;
  bool get hasInstaller => release.assetUrl != null;
}

/// 版本号比较工具（1.0.0 / v1.0.1 / 1.2 …… 都按数字分段比较）
class VersionUtils {
  VersionUtils._();

  static List<int> parse(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^[vV]'), '');
    final parts = cleaned.split(RegExp(r'[.\-+]'));
    final nums = <int>[];
    for (final p in parts) {
      final m = RegExp(r'^\d+').firstMatch(p);
      if (m == null) break;
      nums.add(int.tryParse(m.group(0)!) ?? 0);
    }
    while (nums.length < 3) {
      nums.add(0);
    }
    return nums;
  }

  /// remote 是否比 local 新
  static bool isNewer(String remote, String local) {
    final r = parse(remote);
    final l = parse(local);
    for (var i = 0; i < 3; i++) {
      if (r[i] > l[i]) return true;
      if (r[i] < l[i]) return false;
    }
    return false;
  }

  /// 主版本或次版本是否变化（true 表示联机协议可能不兼容 → 强制更新）
  static bool majorOrMinorChanged(String remote, String local) {
    final r = parse(remote);
    final l = parse(local);
    return r[0] != l[0] || r[1] != l[1];
  }
}

String normalizeVersion(String raw) {
  final nums = VersionUtils.parse(raw);
  return '${nums[0]}.${nums[1]}.${nums[2]}';
}

/// 一次检查的最终状态：成功 / 未配置 / 失败（带具体原因）
class UpdateCheckOutcome {
  final UpdateCheckResult? result;
  final String? error;
  final bool notConfigured;

  /// 失败时给用户的逃生舱：可直接点开 GitHub Releases 页面手动下载
  final String? helpUrl;

  const UpdateCheckOutcome.success(this.result)
      : error = null,
        notConfigured = false,
        helpUrl = null;

  const UpdateCheckOutcome.failure(this.error, {this.helpUrl})
      : result = null,
        notConfigured = false;

  const UpdateCheckOutcome.unconfigured(this.error)
      : result = null,
        notConfigured = true,
        helpUrl = null;

  bool get ok => result != null;
  bool get failed => error != null;

  /// 是否可以在提示里给出「打开 Releases 页面」按钮
  bool get canOpenReleases => helpUrl != null && helpUrl!.isNotEmpty;

  /// 是否有新版本（含强制/推荐）
  bool get hasUpdate => result != null && result!.level != UpdateLevel.none;
}
/// GitHub Releases 自动更新服务
///
/// - 走系统 HTTP 代理（`HttpClient.findProxyFromEnvironment`），公司网络/代理环境同样可用
/// - 下载安装包到临时目录，全程回调进度
/// - 安装完成后直接退出当前进程，由 Inno Setup 覆盖安装
class UpdateService {
  UpdateService._();

  static final UpdateService instance = UpdateService._();

  static const Duration _connectTimeout = Duration(seconds: 10);
  static const String _userAgent = 'ThreeKingdom-Client/${AppConfig.version}';

  HttpClient _newClient() {
    final client = HttpClient()..connectionTimeout = _connectTimeout;
    // 自动适配系统 HTTP 代理（HTTP_PROXY / HTTPS_PROXY / 系统代理）
    client.findProxy = HttpClient.findProxyFromEnvironment;
    client.userAgent = _userAgent;
    return client;
  }

  /// 请求 GitHub 最新 Release。
  ///
  /// 返回三种明确状态（绝不再用 null 表示「已是最新」）：
  /// - `result != null`：真的拿到了 Release，按 [UpdateCheckResult.level] 判断
  /// - `notConfigured == true`：仓库信息未配置，未发起网络请求
  /// - `error != null`：网络/API 失败，错误里带 HTTP 状态码与原因
  Future<UpdateCheckOutcome> checkForUpdate() async {
    if (AppConfig.githubOwner.trim().isEmpty ||
        AppConfig.githubRepo.trim().isEmpty) {
      return const UpdateCheckOutcome.unconfigured(
        '未配置更新源：请在 lib/config/app_config.dart 填写 githubOwner / githubRepo',
      );
    }
    final uri = Uri.parse(AppConfig.latestReleaseApi);
    final client = _newClient();
    try {
      debugPrint('[更新] 请求 ${uri.toString()}');
      final req = await client.getUrl(uri).timeout(_connectTimeout);
      // GitHub API 强制要求 User-Agent，Accept 固定为 vnd.github+json
      req.headers.set(HttpHeaders.userAgentHeader, _userAgent);
      req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      final resp = await req.close().timeout(_connectTimeout);
      final body = await resp.transform(utf8.decoder).join().timeout(_connectTimeout);
      if (resp.statusCode != 200) {
        final detail = _githubErrorDetail(resp.statusCode, body);
        debugPrint('[更新] HTTP ${resp.statusCode}：$detail');
        // 403 限流 / 404 无 Release / 其它错误：都给「打开 Releases 页面」的手动通道
        return UpdateCheckOutcome.failure('HTTP ${resp.statusCode}：$detail',
            helpUrl: AppConfig.releasesPage);
      }
      final json = jsonDecode(body);
      if (json is! Map<String, dynamic>) {
        return UpdateCheckOutcome.failure('响应不是 JSON 对象，可能被代理改写了内容',
            helpUrl: AppConfig.releasesPage);
      }
      final release = ReleaseInfo.fromJson(json);
      if (release == null || release.tagName.trim().isEmpty) {
        return UpdateCheckOutcome.failure('响应中没有 tag_name，GitHub API 返回格式异常',
            helpUrl: AppConfig.releasesPage);
      }
      debugPrint('[更新] 远端 ${release.tagName}，本地 ${AppConfig.version}');
      return UpdateCheckOutcome.success(
        UpdateCheckResult(release: release, level: evaluate(release)),
      );
    } on TimeoutException {
      debugPrint('[更新] 请求超时（${_connectTimeout.inSeconds}s）：$uri');
      return UpdateCheckOutcome.failure('请求 GitHub API 超时，请检查网络或代理设置',
          helpUrl: AppConfig.releasesPage);
    } on SocketException catch (e) {
      debugPrint('[更新] 网络错误：${e.message}');
      return UpdateCheckOutcome.failure('网络不可达：${e.message}',
          helpUrl: AppConfig.releasesPage);
    } on FormatException catch (e) {
      debugPrint('[更新] 解析失败：${e.message}');
      return UpdateCheckOutcome.failure('响应解析失败：${e.message}',
          helpUrl: AppConfig.releasesPage);
    } catch (e) {
      debugPrint('[更新] 未知错误：$e');
      return UpdateCheckOutcome.failure('$e', helpUrl: AppConfig.releasesPage);
    } finally {
      client.close(force: true);
    }
  }

  /// 把 GitHub 的错误 JSON 转成人话（403 = 限流/需 UA，404 = 没有 Release）。
  static String _githubErrorDetail(int status, String body) {
    if (status == 403) {
      return 'GitHub 拒绝访问（多半是 API 限流或网络被拦截），稍后重试';
    }
    if (status == 404) {
      return '该仓库还没有发布任何 Release（或仓库名写错）';
    }
    var msg = body;
    try {
      final json = jsonDecode(body);
      if (json is Map && json['message'] is String) msg = json['message'] as String;
    } catch (_) {
      // 非 JSON 就直接用原文
    }
    if (msg.length > 160) msg = msg.substring(0, 160);
    return msg.replaceAll('\n', ' ');
  }

  /// 判断更新强度：主/次版本变化或说明含 [FORCE] → 强制；仅修订号 → 推荐
  UpdateLevel evaluate(ReleaseInfo release) {
    if (!VersionUtils.isNewer(release.tagName, AppConfig.version)) {
      return UpdateLevel.none;
    }
    final forceMarked = release.body.contains('[FORCE]') ||
        release.body.toUpperCase().contains('[FORCE]');
    if (forceMarked ||
        VersionUtils.majorOrMinorChanged(release.tagName, AppConfig.version)) {
      return UpdateLevel.forced;
    }
    return UpdateLevel.recommended;
  }

  /// 下载安装包到临时目录，返回本地文件路径。
  Future<File> downloadInstaller(
    ReleaseInfo release, {
    void Function(int received, int total)? onProgress,
  }) async {
    final url = release.assetUrl;
    if (url == null) {
      throw StateError('该 Release 没有上传 .exe 安装包附件');
    }
    final dir = Directory('${Directory.systemTemp.path}/ThreeKingdomUpdate');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final fileName = release.assetName ?? 'ThreeKingdom_Setup.exe';
    final target = File('${dir.path}/$fileName');
    if (target.existsSync()) target.deleteSync();

    final client = _newClient();
    try {
      final req = await client.getUrl(Uri.parse(url)).timeout(_connectTimeout);
      final resp = await req.close().timeout(_connectTimeout);
      if (resp.statusCode != 200) {
        throw HttpException('下载安装包失败：HTTP ${resp.statusCode}', uri: Uri.parse(url));
      }
      final total = resp.contentLength > 0 ? resp.contentLength : release.assetSize;
      final sink = target.openWrite();
      var received = 0;
      try {
        await for (final chunk in resp) {
          sink.add(chunk);
          received += chunk.length;
          onProgress?.call(received, total);
        }
      } finally {
        await sink.flush();
        await sink.close();
      }
      // 写盘后强制校验大小：GitHub / 代理偶尔返回被截断的响应体，
      // 直接去跑损坏的安装包只会让用户以为「更新把游戏装坏了」。
      final expected = release.assetSize;
      if (expected > 0) {
        final actual = target.lengthSync();
        if (actual != expected) {
          try {
            if (target.existsSync()) target.deleteSync();
          } catch (_) {
            // 删除失败也不影响结论：下面照样抛异常，不会去执行坏包
          }
          throw StateError(
              '安装包下载不完整：期望 $expected 字节，实际 $actual 字节。已删除损坏文件，请重试');
        }
      }
      return target;
    } finally {
      client.close(force: true);
    }
  }

  /// 用系统默认浏览器打开 Releases 页面（403 限流 / 无 .exe 附件时的兜底通道）。
  /// 只用系统 `start` 命令，不引入 url_launcher 依赖。
  Future<void> openReleasesPage([String? url]) async {
    final target = (url == null || url.trim().isEmpty)
        ? AppConfig.releasesPage
        : url.trim();
    debugPrint('[更新] 打开 Releases 页面：$target');
    await Process.start(
      'cmd',
      ['/c', 'start', '', target],
      mode: ProcessStartMode.detached,
    );
  }

  /// 静默安装（/VERYSILENT /SUPPRESSMSGBOXES）并退出当前进程。
  /// Inno Setup 会在安装结束后自己启动新版本，旧进程必须让位。
  Future<void> installAndExit(File installer) async {
    if (!installer.existsSync()) {
      throw StateError('安装包不存在：${installer.path}');
    }
    await Process.start(
      installer.path,
      const ['/VERYSILENT', '/SUPPRESSMSGBOXES', '/NOCANCEL'],
      mode: ProcessStartMode.detached,
    );
    // 给安装器一点启动时间，避免文件占用
    await Future<void>.delayed(const Duration(milliseconds: 600));
    exit(0);
  }
}
