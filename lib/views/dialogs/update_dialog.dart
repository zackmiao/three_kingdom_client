import 'package:flutter/material.dart';

import '../../services/update_service.dart';
import '../components/global_overlay.dart';

/// 更新弹窗：强制更新（不可关闭、无「稍后再说」）与推荐更新（可稍后再说）两种形态，
/// 点击【立即更新】后在同一弹窗内展示下载进度，下载完成直接静默安装并退出。
class UpdateDialog extends StatefulWidget {
  const UpdateDialog({super.key, required this.result});

  final UpdateCheckResult result;

  static Future<void> show(BuildContext context, UpdateCheckResult result) {
    // 统一浮层：金边黑底卡片（OverlayShell），不再走 showDialog 路由。
    return GlobalOverlays.instance.push<void>(
      (_) => UpdateDialog(result: result),
      barrierDismissible: result.level != UpdateLevel.forced,
      name: 'update',
    );
  }

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  bool _downloading = false;
  double _progress = 0;
  int _received = 0;
  int _total = 0;
  double _speed = 0;
  Duration? _eta;
  String? _error;

  /// 自动下载走不通（无 .exe 附件 / 下载失败 / 校验不通过）时，给用户手动通道
  bool _needManual = false;

  /// 连续 5 秒平均速度过低 → 提示换源 / 浏览器下载
  bool _slow = false;

  /// 当前正在用的下载源（用于界面标注「下载源：镜像 gh-proxy.com / 直连 GitHub」）
  String _sourceLabel = '';

  /// 用户选择的下载源策略（镜像加速 / GitHub 本站直连）
  UpdateSourceMode _sourceMode = UpdateSourceMode.mirror;

  int _attempt = 0;
  DownloadCancelToken? _token;
  Future<void>? _running;

  bool get _forced => widget.result.level == UpdateLevel.forced;

  @override
  void dispose() {
    _token?.cancel();
    super.dispose();
  }

  Future<void> _startDownload({
    int sourceOffset = 0,
    UpdateSourceMode? mode,
  }) async {
    final release = widget.result.release;
    if (release.assetUrl == null) {
      setState(() {
        _error = '该版本没有上传 .exe 安装包附件，请到 GitHub Releases 页面手动下载。';
        _needManual = true;
      });
      return;
    }
    final UpdateSourceMode activeMode = mode ?? _sourceMode;
    // 先取消上一次下载并等它彻底退出，避免两次下载同时写同一个临时文件
    _token?.cancel();
    final Future<void>? previous = _running;
    if (previous != null) {
      try {
        await previous;
      } catch (_) {
        // 旧任务的失败与我们无关
      }
    }
    if (!mounted) return;

    final int attempt = ++_attempt;
    final token = DownloadCancelToken();
    _token = token;
    setState(() {
      _downloading = true;
      _error = null;
      _needManual = false;
      _slow = false;
      _progress = 0;
      _received = 0;
      _total = release.assetSize;
      _speed = 0;
      _eta = null;
      _sourceMode = activeMode;
      _sourceLabel = '';
    });
    final future = _runDownload(attempt, token, sourceOffset, activeMode);
    _running = future;
    await future;
  }

  /// 切换下载源：下载中或下载失败后立即用新源重新开始。
  Future<void> _switchSource(UpdateSourceMode mode) async {
    if (_sourceMode == mode) return;
    final bool retry = _downloading || _error != null;
    setState(() {
      _sourceMode = mode;
      if (!_downloading) _error = null;
    });
    if (retry && widget.result.release.assetUrl != null) {
      await _startDownload(mode: mode);
    }
  }

  Future<void> _runDownload(int attempt, DownloadCancelToken token,
      int sourceOffset, UpdateSourceMode sourceMode) async {
    final release = widget.result.release;
    try {
      final file = await UpdateService.instance.downloadInstaller(
        release,
        sourceOffset: sourceOffset,
        sourceMode: sourceMode,
        cancelToken: token,
        onSource: (url, index) {
          if (!mounted || attempt != _attempt) return;
          setState(() => _sourceLabel = _labelOfSource(url));
        },
        onStats: (stats) {
          if (!mounted || attempt != _attempt) return;
          setState(() {
            _received = stats.received;
            _total = stats.total;
            _progress = stats.progress;
            _speed = stats.bytesPerSecond;
            _eta = stats.eta;
          });
        },
        onSlow: (reason) {
          if (!mounted || attempt != _attempt) return;
          setState(() => _slow = true);
        },
      );
      if (!mounted || attempt != _attempt) return;
      await UpdateService.instance.installAndExit(file);
    } catch (e) {
      if (!mounted || attempt != _attempt) return;
      if (token.cancelled) return; // 切源/关闭导致的退出不算失败
      setState(() {
        _downloading = false;
        _error = '下载失败：$e';
        _needManual = true;
      });
    }
  }

  static String _labelOfSource(String url) {
    final host = Uri.tryParse(url)?.host ?? '';
    if (host.contains('github.com') || host.contains('githubusercontent.com')) {
      return '直连 GitHub';
    }
    if (host.isEmpty) return '下载源';
    return '镜像 $host';
  }

  String get _etaText {
    final e = _eta;
    if (e == null) return '--:--';
    final m = e.inMinutes;
    final s = e.inSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String get _sizeText {
    if (_total <= 0) return '${(_received / 1024 / 1024).toStringAsFixed(1)} MB';
    return '${(_received / 1024 / 1024).toStringAsFixed(1)} / '
        '${(_total / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  /// 下载源单选胶囊：镜像加速 / GitHub 本站。
  Widget _sourcePill(String label, UpdateSourceMode mode) {
    final bool selected = _sourceMode == mode;
    return GestureDetector(
      onTap: () => _switchSource(mode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? const Color(0x33FFD9A0) : const Color(0x12FFFFFF),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: selected ? const Color(0xFFD4AF37) : const Color(0x33FFFFFF)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              size: 12,
              color: selected ? const Color(0xFFFFD9A0) : const Color(0xFF8D6E63),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: selected ? const Color(0xFFFFE0B2) : const Color(0xFFBCAAA4),
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final accent = _forced ? const Color(0xFFFF6B6B) : const Color(0xFFFFC94D);
    return OverlayShell(
      title: _forced ? '发现不兼容的新版本' : '发现新版本',
      subtitle: 'v${r.localVersion} → v${r.remoteVersion}',
      width: 620,
      height: 430,
      accent: accent,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
              Text(
                _forced
                    ? '当前版本 v${r.localVersion} 与最新版本 v${r.remoteVersion} 的主版本/次版本不一致，'
                        '联机协议可能不兼容，必须更新后才能继续游戏。'
                    : '当前版本 v${r.localVersion} → v${r.remoteVersion}，属于小版本修复，可稍后更新。',
                style: const TextStyle(color: Color(0xFFD7CCC8), fontSize: 12.5, height: 1.5),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Text('下载源',
                      style: TextStyle(
                          color: Color(0xFFFFD9A0),
                          fontSize: 12,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(width: 8),
                  _sourcePill('镜像加速', UpdateSourceMode.mirror),
                  const SizedBox(width: 6),
                  _sourcePill('GitHub 本站', UpdateSourceMode.github),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _sourceMode == UpdateSourceMode.github
                          ? '直连原始 Release 地址'
                          : (UpdateService.instance.hasMirrorSources
                              ? '优先加速镜像，失败自动尝试 GitHub'
                              : '未配置镜像，将直接连接 GitHub'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xFF8D6E63), fontSize: 10.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text('更新内容',
                  style: TextStyle(color: Color(0xFFFFD9A0), fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 200),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF14110D),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0x33FFD9A0)),
                ),
                child: Text(
                  r.release.body.trim().isEmpty ? '（该版本未填写更新说明）' : r.release.body.trim(),
                  style: const TextStyle(color: Color(0xFFBCAAA4), fontSize: 12, height: 1.55),
                ),
              ),
              if (_downloading || _error != null) ...[
                const SizedBox(height: 14),
                if (_error != null)
                  Text(_error!,
                      style: const TextStyle(color: Color(0xFFFF8A80), fontSize: 12))
                else ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: _progress,
                      minHeight: 8,
                      backgroundColor: const Color(0x33FFFFFF),
                      valueColor: AlwaysStoppedAnimation<Color>(accent),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('正在下载安装包… ${(_progress * 100).toStringAsFixed(0)}%',
                          style: const TextStyle(color: Color(0xFFBCAAA4), fontSize: 11.5)),
                      Text(
                          '${DownloadStats.formatSpeed(_speed)} · 剩余 $_etaText',
                          style: const TextStyle(color: Color(0xFFFFD9A0), fontSize: 11.5)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_sizeText,
                          style: const TextStyle(color: Color(0xFF8D6E63), fontSize: 11.5)),
                      if (_sourceLabel.isNotEmpty)
                        Text('下载源：$_sourceLabel',
                            style: const TextStyle(color: Color(0xFF8D6E63), fontSize: 11.5)),
                    ],
                  ),
                  if (_slow) ...[
                    const SizedBox(height: 6),
                    const Text('下载速度偏慢：可切换「下载源」或「使用浏览器下载」。',
                        style: TextStyle(color: Color(0xFFFFB74D), fontSize: 11.5)),
                  ],
                ],
              ],
        ],
        ),
      ),
      actions: [
        if (_slow || _needManual)
          OverlayButton(
            label: '使用浏览器下载',
            width: 160,
            onTap: () =>
                UpdateService.instance.openReleasesPage(r.release.htmlUrl),
          ),
        if ((_slow || _error != null) &&
            UpdateService.instance.hasMirrorSources &&
            r.release.assetUrl != null)
          OverlayButton(
            label: _sourceMode == UpdateSourceMode.mirror ? '改用 GitHub 本站' : '改用镜像加速',
            width: 150,
            onTap: () => _switchSource(_sourceMode == UpdateSourceMode.mirror
                ? UpdateSourceMode.github
                : UpdateSourceMode.mirror),
          ),
        if (!_forced && !_downloading)
          OverlayButton(
            label: '稍后再说',
            onTap: () => GlobalOverlays.instance.pop<void>(),
          ),
        if (!_downloading)
          OverlayButton(
            label: _error == null ? '立即更新' : '重新下载',
            primary: true,
            onTap: () => _startDownload(),
          ),
      ],
    );
  }
}

/// 供大厅在检查失败/已是最新时提示用（避免大厅里重复写 SnackBar 代码）
///
/// [helpUrl] 非空时附带「打开 Releases 页面」按钮：GitHub API 403 限流、
/// 仓库没有 Release、或没有 .exe 附件时，用户至少还有手动下载的通道。
void showUpdateSnack(BuildContext context, String text,
    {Color? color, String? helpUrl}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(text),
    backgroundColor: color ?? const Color(0xFF2B2118),
    duration: Duration(seconds: helpUrl == null ? 3 : 8),
    action: helpUrl == null || helpUrl.isEmpty
        ? null
        : SnackBarAction(
            label: '打开 Releases 页面',
            textColor: const Color(0xFF8AB4F8),
            onPressed: () => UpdateService.instance.openReleasesPage(helpUrl),
          ),
  ));
}
