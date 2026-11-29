import 'package:flutter/material.dart';

import '../../services/update_service.dart';

/// 更新弹窗：强制更新（不可关闭、无「稍后再说」）与推荐更新（可稍后再说）两种形态，
/// 点击【立即更新】后在同一弹窗内展示下载进度，下载完成直接静默安装并退出。
class UpdateDialog extends StatefulWidget {
  const UpdateDialog({super.key, required this.result});

  final UpdateCheckResult result;

  static Future<void> show(BuildContext context, UpdateCheckResult result) {
    return showDialog<void>(
      context: context,
      barrierDismissible: result.level != UpdateLevel.forced,
      builder: (_) => UpdateDialog(result: result),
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
  String? _error;

  bool get _forced => widget.result.level == UpdateLevel.forced;

  Future<void> _startDownload() async {
    final release = widget.result.release;
    if (release.assetUrl == null) {
      setState(() => _error = '该版本没有上传安装包，请到 GitHub Releases 页面手动下载。');
      return;
    }
    setState(() {
      _downloading = true;
      _error = null;
      _progress = 0;
    });
    try {
      final file = await UpdateService.instance.downloadInstaller(
        release,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _received = received;
            _total = total;
            _progress = total > 0 ? (received / total).clamp(0.0, 1.0) : 0;
          });
        },
      );
      if (!mounted) return;
      await UpdateService.instance.installAndExit(file);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = '下载失败：$e';
      });
    }
  }

  String get _sizeText {
    if (_total <= 0) return '${(_received / 1024 / 1024).toStringAsFixed(1)} MB';
    return '${(_received / 1024 / 1024).toStringAsFixed(1)} / '
        '${(_total / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final accent = _forced ? const Color(0xFFFF6B6B) : const Color(0xFFFFC94D);
    return PopScope(
      canPop: !_forced,
      child: AlertDialog(
        backgroundColor: const Color(0xFF1E1B16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: accent.withValues(alpha: 0.7), width: 1.4),
        ),
        titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
        title: Row(
          children: [
            Icon(_forced ? Icons.system_update_alt : Icons.new_releases,
                color: accent, size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _forced ? '发现不兼容的新版本' : '发现新版本',
                style: TextStyle(color: accent, fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
            Text(
              'v${r.remoteVersion}',
              style: const TextStyle(color: Color(0xFF9E9E9E), fontSize: 12.5),
            ),
          ],
        ),
        content: SizedBox(
          width: 560,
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
              const SizedBox(height: 12),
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
                child: SingleChildScrollView(
                  child: Text(
                    r.release.body.trim().isEmpty ? '（该版本未填写更新说明）' : r.release.body.trim(),
                    style: const TextStyle(color: Color(0xFFBCAAA4), fontSize: 12, height: 1.55),
                  ),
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
                      Text(_sizeText,
                          style: const TextStyle(color: Color(0xFF8D6E63), fontSize: 11.5)),
                    ],
                  ),
                ],
              ],
            ],
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
        actions: [
          if (!_forced && !_downloading)
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('稍后再说', style: TextStyle(color: Color(0xFF9E9E9E))),
            ),
          if (!_downloading)
            ElevatedButton.icon(
              onPressed: _startDownload,
              icon: const Icon(Icons.download, size: 18),
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: const Color(0xFF2B1E00),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
              label: Text(_error == null ? '立即更新' : '重新下载',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
        ],
      ),
    );
  }
}

/// 供大厅在检查失败/已是最新时提示用（避免大厅里重复写 SnackBar 代码）
void showUpdateSnack(BuildContext context, String text, {Color? color}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(text),
    backgroundColor: color ?? const Color(0xFF2B2118),
    duration: const Duration(seconds: 3),
  ));
}
