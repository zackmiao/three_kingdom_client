import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/services/audio_service.dart';

/// 校验音频素材真的被打进 assets 并且路径能解析，
/// 防止「换播放后端 / 改目录名」之后出现静默无声却没人发现。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sfxNames = <String>[
    'play', 'draw', 'damage', 'heal', 'shield', 'judge', 'click', 'turn',
    'win', 'lose', 'skill',
  ];

  test('11 个合成音效 wav 都能从 asset bundle 读到', () async {
    for (final name in sfxNames) {
      final data = await rootBundle.load('assets/audio/sfx/$name.wav');
      expect(data.lengthInBytes, greaterThan(200),
          reason: 'assets/audio/sfx/$name.wav 缺失或不是有效 wav');
    }
  });

  test('背景音乐映射表的每个曲目都指向真实存在的 mp3', () async {
    for (final entry in AudioService.bgmTracks.entries) {
      final data =
          await rootBundle.load('assets/audio/handle/背景音乐/${entry.value}.mp3');
      expect(data.lengthInBytes, greaterThan(20000),
          reason: '${entry.key} → ${entry.value}.mp3 缺失');
    }
  });

  test('卡牌音效 / 卡牌语音 抽样路径都能读到', () async {
    const samples = <String>[
      '卡牌音效/01【音效】普杀-1.mp3',
      '卡牌音效/08【音效】自残.mp3',
      '卡牌语音/01【男】杀.mp3',
      '文字播报/01【播报】一破 卧龙出山.mp3',
    ];
    for (final rel in samples) {
      final data = await rootBundle.load('assets/audio/handle/$rel');
      expect(data.lengthInBytes, greaterThan(2000), reason: '$rel 缺失');
    }
  });
}
