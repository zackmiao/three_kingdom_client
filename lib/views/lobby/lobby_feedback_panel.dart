part of '../lobby_screen.dart';

/// 打开「问题反馈」浮层。
///
/// 反馈记录会写入本地 `%APPDATA%\\ThreeKingdomsLAN\\logs\\feedback\\feedback_<时间戳>.txt`
///（APPDATA 不可用时退回当前目录），并支持一键复制到剪贴板。
/// 返回值为提交成功后需要提示的文案（取消时返回 null）。
Future<String?> showFeedbackOverlay(String playerName) {
  return GlobalOverlays.instance.push<String>(
    (_) => _FeedbackPane(playerName: playerName),
    name: 'lobby:feedback',
    scrim: true,
  );
}

class _FeedbackPane extends StatefulWidget {
  const _FeedbackPane({required this.playerName});

  final String playerName;

  @override
  State<_FeedbackPane> createState() => _FeedbackPaneState();
}

class _FeedbackPaneState extends State<_FeedbackPane> {
  static const List<String> _types = <String>[
    'Bug 反馈',
    '武将机制建议',
    'UI 优化',
    '其他',
  ];

  String _type = _types.first;
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _contactCtrl = TextEditingController();
  final TextEditingController _shotCtrl = TextEditingController();

  bool _submitting = false;
  String? _error;
  String? _savedPath;
  String? _notice;

  @override
  void dispose() {
    _descCtrl.dispose();
    _contactCtrl.dispose();
    _shotCtrl.dispose();
    super.dispose();
  }

  String _timeText(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  String _compose() {
    final DateTime now = DateTime.now();
    final String desc = _descCtrl.text.trim();
    final String contact = _contactCtrl.text.trim();
    final String shot = _shotCtrl.text.trim();
    return '【问题反馈】\n'
        '时间：${_timeText(now)}\n'
        '版本：${AppConfig.displayVersion}\n'
        '玩家：${widget.playerName}\n'
        '问题类型：$_type\n'
        '\n详细描述：\n$desc\n'
        '\n联系方式：${contact.isEmpty ? '（未填写）' : contact}\n'
        '截图备注：${shot.isEmpty ? '（未提供）' : shot}\n';
  }

  Future<String> _saveToDisk(String content) async {
    final String? appData = Platform.environment['APPDATA'];
    final String base = (appData != null && appData.trim().isNotEmpty)
        ? appData
        : Directory.current.path;
    final String sep = Platform.pathSeparator;
    final Directory dir =
        Directory('$base${sep}ThreeKingdomsLAN${sep}logs${sep}feedback');
    await dir.create(recursive: true);
    final DateTime now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final String stamp =
        '${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}${two(now.minute)}${two(now.second)}';
    final File file = File('${dir.path}${sep}feedback_$stamp.txt');
    await file.writeAsString(content, flush: true);
    return file.path;
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_descCtrl.text.trim().isEmpty) {
      setState(() {
        _error = '请填写详细描述，方便我们定位与复现问题';
        _notice = null;
      });
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
      _notice = null;
    });
    try {
      final String content = _compose();
      final String path = await _saveToDisk(content);
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _savedPath = path;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = '提交失败：$e';
      });
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _compose()));
    if (!mounted) return;
    setState(() => _notice = '已复制反馈内容到剪贴板');
  }

  @override
  Widget build(BuildContext context) {
    final bool submitted = _savedPath != null;
    return OverlayShell(
      title: '问题反馈',
      subtitle: '您的反馈会保存在本机 logs/feedback 目录，用于后续版本改进',
      width: 640,
      height: 610,
      actions: submitted
          ? <Widget>[
              OverlayButton(
                label: '复制记录',
                icon: Icons.copy_all_outlined,
                width: 120,
                onTap: _copy,
              ),
              OverlayButton(
                label: '完成',
                icon: Icons.check_rounded,
                primary: true,
                width: 120,
                onTap: () => GlobalOverlays.instance.pop<String>('提交成功，感谢反馈'),
              ),
            ]
          : <Widget>[
              OverlayButton(
                label: '取消',
                width: 104,
                onTap: () => GlobalOverlays.instance.pop<String>(),
              ),
              OverlayButton(
                label: _submitting ? '提交中…' : '提交反馈',
                icon: Icons.send_rounded,
                primary: true,
                width: 132,
                onTap: _submitting ? null : _submit,
              ),
            ],
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (submitted)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0x332E7D4F),
                  border: Border.all(color: const Color(0xAA6BD68C)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      '✓ 提交成功，感谢反馈',
                      style: TextStyle(
                        color: Color(0xFFB8F2C9),
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SelectableText(
                      '已保存到：${_savedPath!}',
                      style: const TextStyle(color: _kLobbyMuted, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            const Text('问题类型', style: TextStyle(color: _kLobbyGold, fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final String t in _types)
                  _typeChip(t, t == _type),
              ],
            ),
            const SizedBox(height: 12),
            const Text('详细描述（必填）', style: TextStyle(color: _kLobbyGold, fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(
              controller: _descCtrl,
              maxLines: 5,
              maxLength: 2000,
              enabled: !_submitting && !submitted,
              style: const TextStyle(color: _kLobbyText, fontSize: 13),
              decoration: _inputStyle('请描述遇到的问题或建议（越详细越有帮助）'),
            ),
            const SizedBox(height: 4),
            const Text('联系方式（可选）', style: TextStyle(color: _kLobbyGold, fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(
              controller: _contactCtrl,
              enabled: !_submitting && !submitted,
              style: const TextStyle(color: _kLobbyText, fontSize: 13),
              decoration: _inputStyle('QQ / 邮箱 / 其他联系方式，方便我们回访'),
            ),
            const SizedBox(height: 10),
            const Text('截图备注（可选）', style: TextStyle(color: _kLobbyGold, fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(
              controller: _shotCtrl,
              enabled: !_submitting && !submitted,
              style: const TextStyle(color: _kLobbyText, fontSize: 13),
              decoration: _inputStyle('如有截图，可在此备注截图文件名或描述'),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: Color(0xFFFF8A7A), fontSize: 12)),
            ],
            if (_notice != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(_notice!, style: const TextStyle(color: Color(0xFF9AD9A8), fontSize: 12)),
            ],
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    submitted
                        ? '可点击「复制记录」把反馈内容发给开发者，或点「完成」关闭。'
                        : '反馈会以 UTF-8 文本写入本机 logs/feedback 目录，不会上传到网络。',
                    style: const TextStyle(color: _kLobbyMuted, fontSize: 11.5),
                  ),
                ),
                if (!submitted)
                  TextButton.icon(
                    onPressed: _submitting ? null : _copy,
                    icon: const Icon(Icons.copy_all_outlined, size: 15),
                    label: const Text('复制内容'),
                    style: TextButton.styleFrom(foregroundColor: _kLobbyGold),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _typeChip(String label, bool selected) {
    return InkWell(
      onTap: _submitting || _savedPath != null
          ? null
          : () => setState(() => _type = label),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF5A3E12) : const Color(0x22FFFFFF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? const Color(0xFFE0B655) : _kLobbyGoldLine),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? const Color(0xFFFFE9A8) : _kLobbyText,
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  InputDecoration _inputStyle(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0x77A2947A), fontSize: 12.5),
      filled: true,
      fillColor: const Color(0x22FFFFFF),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _kLobbyGoldLine),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0x22D4AF37)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _kLobbyGold, width: 1.2),
      ),
    );
  }
}
