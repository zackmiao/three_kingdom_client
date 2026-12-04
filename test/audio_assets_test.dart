import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// 校验 `assets/audio/handle` 的四类素材确实被 pubspec 打包进 bundle。
/// 少声明一个目录不会报错，只会在运行期静默无声，所以这里逐类抽样。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const List<String> samples = <String>[
    'assets/audio/handle/卡牌语音/01【男】杀.mp3',
    'assets/audio/handle/卡牌语音/01【女】杀.mp3',
    'assets/audio/handle/卡牌语音/国战/21【国战】【男】知己知彼.mp3',
    'assets/audio/handle/卡牌语音/特殊/【特殊】【男】爆竹.mp3',
    'assets/audio/handle/卡牌语音/其他/card_11215_1.mp3',
    'assets/audio/handle/卡牌音效/01【音效】普杀-1.mp3',
    'assets/audio/handle/卡牌音效/07【音效】加血.mp3',
    'assets/audio/handle/卡牌音效/其他/11【音效】盾破-1.mp3',
    'assets/audio/handle/文字播报/01【播报】一破 卧龙出山.mp3',
    'assets/audio/handle/背景音乐/02【背景】大厅.mp3',
  ];

  test('handle 四类素材都能从 bundle 读到', () async {
    for (final path in samples) {
      final data = await rootBundle.load(path);
      expect(data.lengthInBytes, greaterThan(1000),
          reason: '$path 打包进 bundle 但内容异常');
    }
  });

  test('音效与语音素材总量覆盖四类目录', () async {
    // 目录清单本身由 pubspec 声明；这里确认关键子目录各有可用素材
    final voice = await rootBundle.load('assets/audio/handle/卡牌语音/20【男】五谷丰登.mp3');
    final sfx = await rootBundle.load('assets/audio/handle/卡牌音效/10【音效】装备.mp3');
    final bgm = await rootBundle.load('assets/audio/handle/背景音乐/03【背景】鏖战.mp3');
    final announce = await rootBundle.load('assets/audio/handle/文字播报/08【播报】无双 万军取首.mp3');
    for (final d in [voice, sfx, bgm, announce]) {
      expect(d.lengthInBytes, greaterThan(1000));
    }
  });
}
