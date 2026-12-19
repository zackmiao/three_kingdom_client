import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/user_service.dart';
import '../card_gallery_screen.dart';
import '../components/global_overlay.dart';

/// 设置面板：音效 / 语音 / 动画速度 / 手牌排序 / 战况日志 / 拖拽确认 / 界面缩放
class SettingsDialog extends StatefulWidget {
  const SettingsDialog({super.key});

  static Future<void> show(BuildContext context) {
    // 全局浮层（非路由 Dialog）：局内外统一入口，牌桌零重建
    return GlobalOverlays.instance.push<void>(
      (_) => const SettingsDialog(),
      name: 'settings',
    );
  }

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  AppSettings get _s => AppSettings.instance;

  Timer? _saveTimer;

  /// 音频引擎状态：打开面板时**异步**探活。
  /// winmm/MCI 的同步调用在 Windows 上可能阻塞 UI 线程 200~500ms，
  /// 所以这里用 microtask 延后一帧读取（`ready` 本身是纯内存字段），
  /// 保证点【设置】那一帧不做任何原生调用。
  bool? _audioReady;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() {
      if (!mounted) return;
      setState(() => _audioReady = AudioService.instance.ready);
    });
  }

  /// 拖动滑杆时不要每次 onChanged 都同步写盘（一次拖动会触发几十次，
  /// Windows 上是几十次同步 JSON 落盘 → 明显掉帧）。
  /// 这里合并成 260ms 的防抖写盘，关闭面板时再强制落盘一次。
  void _update(VoidCallback fn) {
    setState(fn);
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 260), _s.save);
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _s.save();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OverlayShell(
      title: '设置',
      subtitle: '音效 · 音乐 · 动画 · 界面',
      width: 580,
      height: 620,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_audioReady != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Icon(
                      _audioReady! ? Icons.volume_up : Icons.volume_off,
                      size: 14,
                      color: _audioReady!
                          ? const Color(0xFF9CCC65)
                          : const Color(0xFFE57373),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _audioReady!
                            ? '音频引擎已就绪'
                            : '音频引擎未就绪：重启客户端或检查系统音频设备',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: _audioReady!
                              ? const Color(0xFF9CCC65)
                              : const Color(0xFFE57373),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            _switch('游戏音效', '出牌 / 受击 / 判定 / 按钮点击等音效（与背景音乐相互独立）',
                _s.sfxEnabled, (v) => _update(() => _s.sfxEnabled = v)),
            _slider('音效音量', _s.sfxVolume,
                _s.sfxEnabled ? (v) => _update(() => _s.sfxVolume = v) : null),
            const Divider(color: Colors.white12, height: 20),
            // 背景音乐：关闭或调到 0 立即 stop+close MCI 进程，重新打开恢复场景曲
            _switch(
                '背景音乐',
                '大厅 / 对局背景音乐（关闭后立即停止播放）',
                _s.bgmEnabled, (v) {
              _update(() => _s.bgmEnabled = v);
              AudioService.instance.applyBgmSettings();
            }),
            _slider(
                '背景音乐音量',
                _s.bgmVolume,
                _s.bgmEnabled
                    ? (v) {
                        _update(() => _s.bgmVolume = v);
                        AudioService.instance.applyBgmSettings();
                      }
                    : null),
            const Divider(color: Colors.white12, height: 20),
            _slider('动画速度', _s.animSpeed,
                (v) => _update(() => _s.animSpeed = v), min: 0.5, max: 2.0),
            _slider('界面缩放', _s.uiScale,
                (v) => _update(() => _s.uiScale = v), min: 0.85, max: 1.15),
            const Divider(color: Colors.white12, height: 20),
            _switch('手牌自动排序', '收到新牌后按点数从小到大重排',
                _s.autoSortHand, (v) => _update(() => _s.autoSortHand = v)),
            _switch('拖拽出牌需要确认', '把牌拖到牌桌中央时先弹确认框',
                _s.confirmDropPlay, (v) => _update(() => _s.confirmDropPlay = v)),
            _switch('显示战况日志', '底部左侧保留战况按钮',
                _s.showBattleLog, (v) => _update(() => _s.showBattleLog = v)),
            const Divider(color: Colors.white12, height: 20),
            TextButton.icon(
              onPressed: () {
                GlobalOverlays.instance.pop<void>();
                CardGalleryScreen.show(context);
              },
              icon: const Icon(Icons.style, size: 18, color: Color(0xFFFFC107)),
              label: const Text('牌库 · 牌面自检（查看全部 30 张牌面）',
                  style: TextStyle(fontSize: 13, color: Color(0xFFFFE0B2))),
              style: TextButton.styleFrom(
                alignment: Alignment.centerLeft,
                padding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        OverlayButton(
          label: '恢复默认',
          onTap: () => _update(_s.resetToDefault),
        ),
        OverlayButton(
          label: '关闭',
          primary: true,
          onTap: () => GlobalOverlays.instance.pop<void>(),
        ),
      ],
    );
  }

  Widget _switch(String title, String subtitle, bool value,
      ValueChanged<bool> onChanged) {
    return SwitchListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      value: value,
      onChanged: onChanged,
      activeThumbColor: const Color(0xFFFFC107),
      title: Text(title,
          style: const TextStyle(fontSize: 14, color: Color(0xFFFFE0B2))),
      subtitle: Text(subtitle,
          style: const TextStyle(fontSize: 11, color: Colors.white38)),
    );
  }

  Widget _slider(String title, double value, ValueChanged<double>? onChanged,
      {double min = 0.0, double max = 1.0}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(title,
                style: const TextStyle(fontSize: 13, color: Color(0xFFFFE0B2))),
            const Spacer(),
            Text('${value.toStringAsFixed(2)}×',
                style: const TextStyle(fontSize: 12, color: Colors.white54)),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            activeTrackColor: const Color(0xFFFFC107),
            inactiveTrackColor: Colors.white24,
            thumbColor: const Color(0xFFFFD54F),
          ),
          child: Slider(
            min: min,
            max: max,
            value: value.clamp(min, max),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
