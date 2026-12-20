import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../config/app_config.dart';

/// 安装包下载源策略：镜像加速优先，或直连 GitHub 原始 Release 地址。
enum UpdateSourceMode { mirror, github }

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

  // ───────────────────── 安装包下载（分块并发 + 镜像回退 + 速度/剩余时间） ─────────────────────

  /// 判定「下载过慢」的阈值：连续 [slowGrace] 平均速度低于 [slowSpeedThreshold]
  /// 就回调 onSlow，让更新弹窗给出「使用浏览器下载 / 切换镜像」。
  static const double slowSpeedThreshold = 30 * 1024;

  /// 连续多少时间低于阈值才判定「过慢」（避免刚起步几 KB 就误报）
  static const Duration slowGrace = Duration(seconds: 5);

  /// 分块并发数（GitHub Release 资产 CDN 支持 Range 请求）
  static const int parallelConnections = 6;

  /// 单块最小字节数
  static const int minChunkBytes = 256 * 1024;

  /// 小于这个体积不值得分块并发（单连接流式写盘更快）
  static const int minParallelBytes = 1024 * 1024;

  /// 候选下载地址：配置的镜像前缀在前（按 [AppConfig.downloadMirrorPrefixes] 顺序），
  /// 直连 GitHub 兜底；[offset] 用于「切换镜像」时把下一个源提前（更后面的源仍然保留）。
  /// [mode] 为 [UpdateSourceMode.github] 时只返回 GitHub 原始 Release 地址。
  List<String> downloadCandidates(
    ReleaseInfo release, {
    int offset = 0,
    UpdateSourceMode mode = UpdateSourceMode.mirror,
  }) {
    final direct = release.assetUrl;
    if (direct == null || direct.isEmpty) return const <String>[];
    if (mode == UpdateSourceMode.github) return <String>[direct];
    final urls = <String>[
      for (final prefix in AppConfig.downloadMirrorPrefixes)
        if (prefix.trim().isNotEmpty) _mirrorUrl(prefix.trim(), direct),
      direct,
    ];
    if (offset <= 0) return urls;
    final start = offset % urls.length;
    return <String>[...urls.sublist(start), ...urls.sublist(0, start)];
  }

  /// 是否配置了可用的加速镜像（决定更新弹窗是否显示「切换下载源」控件）。
  bool get hasMirrorSources =>
      AppConfig.downloadMirrorPrefixes.any((p) => p.trim().isNotEmpty);

  static String _mirrorUrl(String prefix, String url) =>
      prefix.endsWith('/') ? '$prefix$url' : '$prefix/$url';

  /// 下载安装包到临时目录，返回本地文件。
  ///
  /// - [onStats]：带实时速度与剩余时间估算的进度快照（节流到约 150ms 一次）
  /// - [onSlow]：连续 [slowGrace] 平均速度低于 [slowThreshold] 时回调一次
  /// - [onSource]：每开始尝试一个下载源时回调（url, index）
  /// - [cancelToken]：切源 / 关闭弹窗时取消，旧任务会尽快退出
  Future<File> downloadInstaller(
    ReleaseInfo release, {
    void Function(int received, int total)? onProgress,
    void Function(DownloadStats stats)? onStats,
    void Function(String url, int index)? onSource,
    void Function(String reason)? onSlow,
    int sourceOffset = 0,
    UpdateSourceMode sourceMode = UpdateSourceMode.mirror,
    double slowThreshold = slowSpeedThreshold,
    Duration slowGrace = UpdateService.slowGrace,
    int connections = parallelConnections,
    DownloadCancelToken? cancelToken,
  }) async {
    final candidates =
        downloadCandidates(release, offset: sourceOffset, mode: sourceMode);
    if (candidates.isEmpty) {
      throw StateError('该 Release 没有上传 .exe 安装包附件');
    }
    final dir = Directory('${Directory.systemTemp.path}/ThreeKingdomUpdate');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final fileName = release.assetName ?? 'ThreeKingdom_Setup.exe';
    final target = File('${dir.path}/$fileName');
    _deleteQuietly(target);

    Object? lastError;
    for (var i = 0; i < candidates.length; i++) {
      if (cancelToken?.cancelled == true) throw const DownloadCancelled();
      final url = candidates[i];
      onSource?.call(url, i);
      try {
        await _downloadAttempt(
          url: url,
          release: release,
          target: target,
          onProgress: onProgress,
          onStats: onStats,
          onSlow: onSlow,
          slowThreshold: slowThreshold,
          slowGrace: slowGrace,
          connections: connections,
          cancelToken: cancelToken,
        );
        return target;
      } catch (e) {
        _deleteQuietly(target);
        if (cancelToken?.cancelled == true) throw const DownloadCancelled();
        lastError = e;
        debugPrint('[更新] 下载源失败（$url）：$e');
      }
    }
    throw StateError('安装包下载失败（已尝试 ${candidates.length} 个下载源）：$lastError');
  }

  Future<void> _downloadAttempt({
    required String url,
    required ReleaseInfo release,
    required File target,
    void Function(int received, int total)? onProgress,
    void Function(DownloadStats stats)? onStats,
    void Function(String reason)? onSlow,
    required double slowThreshold,
    required Duration slowGrace,
    required int connections,
    DownloadCancelToken? cancelToken,
  }) async {
    final client = _newClient();
    try {
      final startUri = Uri.parse(url);
      // ① 探路：只要 1 个字节，既确认 Range(206) 可用，又拿到 302 之后的最终地址与总长度
      var finalUri = startUri;
      final probeReq = await client.getUrl(startUri).timeout(_connectTimeout);
      probeReq.headers.set(HttpHeaders.rangeHeader, 'bytes=0-0');
      final HttpClientResponse probe =
          await probeReq.close().timeout(_connectTimeout);
      for (final r in probe.redirects) {
        finalUri = finalUri.resolveUri(r.location);
      }
      if (probe.statusCode != 200 && probe.statusCode != 206) {
        await _drainQuietly(probe);
        throw HttpException('下载安装包失败：HTTP ${probe.statusCode}', uri: startUri);
      }

      final tracker = _DownloadTracker(
        onProgress: onProgress,
        onStats: onStats,
        onSlow: onSlow,
        slowThreshold: slowThreshold,
        slowGrace: slowGrace,
        cancelToken: cancelToken,
      );

      if (probe.statusCode == 200) {
        // 服务器忽略了 Range：把这个响应当整包单连接流写盘
        final total =
            probe.contentLength > 0 ? probe.contentLength : release.assetSize;
        tracker.begin(total: total);
        final sink = target.openWrite();
        try {
          await for (final chunk in probe) {
            if (tracker.cancelled) break;
            sink.add(chunk);
            tracker.add(chunk.length);
          }
        } finally {
          await sink.flush();
          await sink.close();
        }
        if (tracker.cancelled) throw const DownloadCancelled();
        tracker.finish();
        _verifyInstallerSize(target, release);
        return;
      }

      // 206：从 Content-Range 里取总长度
      final parsedTotal = _totalFromContentRange(
          probe.headers.value(HttpHeaders.contentRangeHeader));
      final total = parsedTotal > 0 ? parsedTotal : release.assetSize;
      tracker.begin(total: total);
      await _drainQuietly(probe);

      if (total <= 0 || total < minParallelBytes || connections <= 1) {
        await _streamFull(client, finalUri, target, tracker);
        if (tracker.cancelled) throw const DownloadCancelled();
        tracker.finish();
        _verifyInstallerSize(target, release);
        return;
      }

      // ② 分块并发：每块独立 Range 请求，写盘用同一 RandomAccessFile 串行化
      final int base = (total + connections - 1) ~/ connections;
      final int chunkSize = base < minChunkBytes ? minChunkBytes : base;
      final List<List<int>> chunks = <List<int>>[];
      for (var s = 0; s < total; s += chunkSize) {
        final int e = s + chunkSize - 1 < total ? s + chunkSize - 1 : total - 1;
        chunks.add(<int>[s, e]);
      }
      final RandomAccessFile raf = await target.open(mode: FileMode.write);
      await raf.truncate(total);
      final _AsyncMutex lock = _AsyncMutex();
      Object? firstError;
      try {
        await Future.wait<void>(chunks.map((range) async {
          try {
            final req = await client.getUrl(finalUri).timeout(_connectTimeout);
            req.headers
                .set(HttpHeaders.rangeHeader, 'bytes=${range[0]}-${range[1]}');
            final resp = await req.close().timeout(_connectTimeout);
            if (resp.statusCode != 206) {
              await _drainQuietly(resp);
              throw HttpException(
                  '分块下载失败：HTTP ${resp.statusCode}（期望 206）',
                  uri: finalUri);
            }
            var pos = range[0];
            await for (final chunk in resp) {
              if (tracker.cancelled || firstError != null) break;
              await lock.run(() async {
                await raf.setPosition(pos);
                await raf.writeFrom(chunk);
              });
              pos += chunk.length;
              tracker.add(chunk.length);
            }
          } catch (e) {
            firstError ??= e;
          }
        }));
      } finally {
        await raf.flush();
        await raf.close();
      }
      if (tracker.cancelled) throw const DownloadCancelled();
      if (firstError != null) throw firstError!;
      tracker.finish();
      _verifyInstallerSize(target, release);
    } finally {
      client.close(force: true);
    }
  }

  /// 单连接整包流（服务器不支持分块时的兜底）。
  Future<void> _streamFull(
    HttpClient client,
    Uri uri,
    File target,
    _DownloadTracker tracker,
  ) async {
    final req = await client.getUrl(uri).timeout(_connectTimeout);
    final resp = await req.close().timeout(_connectTimeout);
    if (resp.statusCode != 200) {
      await _drainQuietly(resp);
      throw HttpException('下载安装包失败：HTTP ${resp.statusCode}', uri: uri);
    }
    final sink = target.openWrite();
    try {
      await for (final chunk in resp) {
        if (tracker.cancelled) break;
        sink.add(chunk);
        tracker.add(chunk.length);
      }
    } finally {
      await sink.flush();
      await sink.close();
    }
  }

  /// 写盘后强制校验大小：GitHub / 代理偶尔返回被截断的响应体，
  /// 直接去跑损坏的安装包只会让用户以为「更新把游戏装坏了」。
  void _verifyInstallerSize(File target, ReleaseInfo release) {
    final expected = release.assetSize;
    if (expected <= 0) return;
    final actual = target.existsSync() ? target.lengthSync() : -1;
    if (actual != expected) {
      _deleteQuietly(target);
      throw StateError(
          '安装包下载不完整：期望 $expected 字节，实际 $actual 字节。已删除损坏文件，请重试');
    }
  }

  static void _deleteQuietly(File f) {
    try {
      if (f.existsSync()) f.deleteSync();
    } catch (_) {
      // 删除失败也不影响结论：上层照样会抛异常，不会去执行坏包
    }
  }

  static int _totalFromContentRange(String? header) {
    if (header == null) return 0;
    final i = header.lastIndexOf('/');
    if (i < 0) return 0;
    return int.tryParse(header.substring(i + 1).trim()) ?? 0;
  }

  static Future<void> _drainQuietly(HttpClientResponse resp) async {
    try {
      await resp.drain<void>();
    } catch (_) {
      // 探针/错误响应体读完即可，读失败不影响后续流程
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

/// 下载进度快照（带实时速度与剩余时间估算）。
class DownloadStats {
  DownloadStats({
    required this.received,
    required this.total,
    required this.bytesPerSecond,
  });

  final int received;
  final int total;

  /// 最近一小段时间窗口内的平均速度（字节/秒）
  final double bytesPerSecond;

  bool get totalKnown => total > 0;

  double get progress => total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;

  /// 剩余时间估算（速度未知时返回 null）
  Duration? get eta {
    if (total <= 0 || bytesPerSecond <= 0) return null;
    final remain = total - received;
    if (remain <= 0) return Duration.zero;
    return Duration(seconds: (remain / bytesPerSecond).ceil());
  }

  String get speedText => formatSpeed(bytesPerSecond);

  String get etaText {
    final e = eta;
    if (e == null) return '--:--';
    final m = e.inMinutes;
    final s = e.inSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  static String formatSpeed(double bps) {
    if (bps >= 1024 * 1024) {
      return '${(bps / 1024 / 1024).toStringAsFixed(1)} MB/s';
    }
    if (bps >= 1024) return '${(bps / 1024).toStringAsFixed(0)} KB/s';
    return '${bps.toStringAsFixed(0)} B/s';
  }
}

/// 下载取消令牌：「切换镜像 / 使用浏览器下载」时取消仍在跑的那次下载。
class DownloadCancelToken {
  bool _cancelled = false;

  bool get cancelled => _cancelled;

  void cancel() => _cancelled = true;
}

/// 下载被主动取消（换源 / 关闭弹窗），调用方据此静默忽略，不当作失败提示。
class DownloadCancelled implements Exception {
  const DownloadCancelled();

  @override
  String toString() => '下载已取消';
}

/// 分块写盘的串行锁：多个并发分块往同一个 RandomAccessFile 写时必须互斥，
/// 否则 `setPosition + writeFrom` 两步之间会被别的分块抢占位置写错数据。
class _AsyncMutex {
  Future<void> _tail = Future<void>.value();

  Future<T> run<T>(Future<T> Function() action) {
    final Completer<void> gate = Completer<void>();
    final Future<void> previous = _tail;
    _tail = gate.future;
    return previous.then((_) => action()).whenComplete(() => gate.complete());
  }
}

/// 进度 / 速度 / 过慢检测器。
/// - `onProgress` 每个数据块都回调（兼容旧调用方）
/// - `onStats` 节流到约 150ms 一次（带速度与 ETA，供弹窗 setState）
class _DownloadTracker {
  _DownloadTracker({
    this.onProgress,
    this.onStats,
    this.onSlow,
    required this.slowThreshold,
    required this.slowGrace,
    this.cancelToken,
  });

  final void Function(int received, int total)? onProgress;
  final void Function(DownloadStats stats)? onStats;
  final void Function(String reason)? onSlow;
  final double slowThreshold;
  final Duration slowGrace;
  final DownloadCancelToken? cancelToken;

  final Stopwatch _sw = Stopwatch();
  int _received = 0;
  int _total = 0;
  int _windowBytes = 0;
  int _lastSampleMs = 0;
  int _lastEmitMs = -1000;
  double _bps = 0;
  bool _slowNotified = false;

  bool get cancelled => cancelToken?.cancelled == true;

  void begin({required int total}) {
    _total = total;
    _received = 0;
    _windowBytes = 0;
    _lastSampleMs = 0;
    _lastEmitMs = -1000;
    _bps = 0;
    _slowNotified = false;
    _sw.reset();
    _sw.start();
  }

  void add(int bytes) {
    _received += bytes;
    _windowBytes += bytes;
    final int now = _sw.elapsedMilliseconds;
    final int gap = now - _lastSampleMs;
    if (gap >= 200) {
      _bps = _windowBytes * 1000.0 / gap;
      _windowBytes = 0;
      _lastSampleMs = now;
    }
    if (now - _lastEmitMs >= 150 || (_total > 0 && _received >= _total)) {
      _lastEmitMs = now;
      _emit();
    }
  }

  void finish() {
    // 收尾时用整体平均速度兜底，避免最后一段没有采样导致显示 0
    if (_bps <= 0 && _sw.elapsedMilliseconds > 0) {
      _bps = _received * 1000.0 / _sw.elapsedMilliseconds;
    }
    _emit();
  }

  void _emit() {
    onProgress?.call(_received, _total);
    onStats?.call(DownloadStats(
      received: _received,
      total: _total,
      bytesPerSecond: _bps,
    ));
    if (!_slowNotified &&
        _sw.elapsedMilliseconds >= slowGrace.inMilliseconds) {
      final double overall = _received / (_sw.elapsedMilliseconds / 1000.0);
      if (overall < slowThreshold) {
        _slowNotified = true;
        onSlow?.call(
            '当前下载速度约 ${DownloadStats.formatSpeed(overall)}，低于 ${(slowThreshold / 1024).round()} KB/s');
      }
    }
  }
}