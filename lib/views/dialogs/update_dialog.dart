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
  String? _error;

  /// 自动下载走不通（无 .exe 附件 / 下载失败 / 校验不通过）时，给用户手动通道
  bool _needManual = false;

  bool get _forced => widget.result.level == UpdateLevel.forced;

  Future<void> _startDownload() async {
    final release = widget.result.release;
    if (release.assetUrl == null) {
      setState(() {
        _error = '该版本没有上传 .exe 安装包附件，请到 GitHub Releases 页面手动下载。';
        _needManual = true;
      });
      return;
    }
    setState(() {
      _downloading = true;
      _error = null;
      _needManual = false;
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
        _needManual = true;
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
    return OverlayShell(
      title: _forced ? '发现不兼容的新版本' : '发现新版本',
      subtitle: 'v${r.localVersion} → v${r.remoteVersion}',
      width: 620,
      height: 430,
      accent: accent,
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
      actions: [
        if (_needManual)
          OverlayButton(
            label: '打开 Releases 页面',
            width: 170,
            onTap: () =>
                UpdateService.instance.openReleasesPage(r.release.htmlUrl),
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
            onTap: _startDownload,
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
