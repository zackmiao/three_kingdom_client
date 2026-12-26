import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/models/card_model.dart';
import 'package:three_kingdom_client/models/hand_filter.dart';

CardModel _card({
  required int index,
  required String typeKey,
  required String name,
  String suitKey = 'SPADE',
  String points = '7',
  String asTransformed = 'NONE',
}) {
  return CardModel(
    index: index,
    typeKey: typeKey,
    suitKey: suitKey,
    points: points,
    cardId: index + 100,
    name: name,
    asTransformed: asTransformed,
  );
}

void main() {
  group('HandFilter.matchesKind', () {
    test('杀 包含普通杀 / 火杀 / 雷杀', () {
      final sha = _card(index: 0, typeKey: 'SHA', name: '杀');
      final fire = _card(index: 1, typeKey: 'FIRE_SHA', name: '火杀');
      final thunder = _card(index: 2, typeKey: 'THUNDER_SHA', name: '雷杀');
      final shan = _card(index: 3, typeKey: 'SHAN', name: '闪');

      expect(HandFilter.matchesKind(sha, HandFilterKind.sha), isTrue);
      expect(HandFilter.matchesKind(fire, HandFilterKind.sha), isTrue);
      expect(HandFilter.matchesKind(thunder, HandFilterKind.sha), isTrue);
      expect(HandFilter.matchesKind(shan, HandFilterKind.sha), isFalse);
    });

    test('闪 / 桃酒 / 锦囊 / 装备 分类准确', () {
      final shan = _card(index: 0, typeKey: 'SHAN', name: '闪');
      final tao = _card(index: 1, typeKey: 'TAO', name: '桃');
      final jiu = _card(index: 2, typeKey: 'JIU', name: '酒');
      final trick = _card(index: 3, typeKey: 'WU_XIE_KE_JI', name: '无懈可击');
      final delay = _card(index: 4, typeKey: 'LE_BU_SI_SHU', name: '乐不思蜀');
      final equip = _card(index: 5, typeKey: 'ZHU_GE_LIAN_NU', name: '诸葛连弩');

      expect(HandFilter.matchesKind(shan, HandFilterKind.shan), isTrue);
      expect(HandFilter.matchesKind(tao, HandFilterKind.taoJiu), isTrue);
      expect(HandFilter.matchesKind(jiu, HandFilterKind.taoJiu), isTrue);
      expect(HandFilter.matchesKind(shan, HandFilterKind.taoJiu), isFalse);
      expect(HandFilter.matchesKind(trick, HandFilterKind.trick), isTrue);
      expect(HandFilter.matchesKind(delay, HandFilterKind.trick), isTrue);
      expect(HandFilter.matchesKind(equip, HandFilterKind.equip), isTrue);
      expect(HandFilter.matchesKind(trick, HandFilterKind.equip), isFalse);
    });

    test('红牌 / 黑牌 按花色区分', () {
      final heart = _card(index: 0, typeKey: 'SHA', name: '杀', suitKey: 'HEART');
      final diamond = _card(index: 1, typeKey: 'SHAN', name: '闪', suitKey: 'DIAMOND');
      final spade = _card(index: 2, typeKey: 'SHA', name: '杀', suitKey: 'SPADE');
      final club = _card(index: 3, typeKey: 'JIU', name: '酒', suitKey: 'CLUB');

      expect(HandFilter.matchesKind(heart, HandFilterKind.red), isTrue);
      expect(HandFilter.matchesKind(diamond, HandFilterKind.red), isTrue);
      expect(HandFilter.matchesKind(spade, HandFilterKind.red), isFalse);
      expect(HandFilter.matchesKind(spade, HandFilterKind.black), isTrue);
      expect(HandFilter.matchesKind(club, HandFilterKind.black), isTrue);
      expect(HandFilter.matchesKind(heart, HandFilterKind.black), isFalse);
    });

    test('转化牌按最终牌名归类（如视为【杀】的闪）', () {
      final converted = _card(
        index: 0,
        typeKey: 'SHAN',
        name: '闪',
        suitKey: 'HEART',
        asTransformed: '杀',
      );

      expect(HandFilter.matchesKind(converted, HandFilterKind.sha), isTrue);
      expect(HandFilter.matchesKind(converted, HandFilterKind.shan), isFalse);
    });
  });

  group('HandFilter.matchesQuery', () {
    final sha = _card(index: 0, typeKey: 'SHA', name: '杀', suitKey: 'SPADE', points: '7');
    final wuxie = _card(index: 1, typeKey: 'WU_XIE_KE_JI', name: '无懈可击', suitKey: 'SPADE', points: 'J');
    final fire = _card(index: 2, typeKey: 'FIRE_SHA', name: '火杀', suitKey: 'HEART', points: '4');
    final tao = _card(index: 3, typeKey: 'TAO', name: '桃', suitKey: 'DIAMOND', points: 'K');

    test('牌名片段匹配', () {
      expect(HandFilter.matchesQuery(wuxie, '无懈'), isTrue);
      expect(HandFilter.matchesQuery(fire, '火杀'), isTrue);
      expect(HandFilter.matchesQuery(sha, '无懈'), isFalse);
    });

    test('中文花色 + 点数组合匹配', () {
      expect(HandFilter.matchesQuery(sha, '黑桃7'), isTrue);
      expect(HandFilter.matchesQuery(sha, '黑桃8'), isFalse);
      expect(HandFilter.matchesQuery(fire, '红桃4'), isTrue);
      expect(HandFilter.matchesQuery(sha, '♠7'), isTrue);
      expect(HandFilter.matchesQuery(wuxie, '♠J'), isTrue);
      expect(HandFilter.matchesQuery(sha, '♠J'), isFalse);
      expect(HandFilter.matchesQuery(tao, '黑桃7'), isFalse);
    });

    test('纯点数 / 纯花色 / 红黑颜色', () {
      expect(HandFilter.matchesQuery(sha, '7'), isTrue);
      expect(HandFilter.matchesQuery(sha, 'k'), isFalse);
      expect(HandFilter.matchesQuery(tao, 'k'), isTrue);
      expect(HandFilter.matchesQuery(fire, '♥'), isTrue);
      expect(HandFilter.matchesQuery(fire, '红'), isTrue);
      expect(HandFilter.matchesQuery(sha, '黑'), isTrue);
      expect(HandFilter.matchesQuery(sha, '红'), isFalse);
    });
  });

  group('HandFilter.apply', () {
    final cards = <CardModel>[
      _card(index: 0, typeKey: 'SHA', name: '杀', suitKey: 'SPADE', points: '7'),
      _card(index: 1, typeKey: 'SHAN', name: '闪', suitKey: 'HEART', points: '2'),
      _card(index: 2, typeKey: 'TAO', name: '桃', suitKey: 'DIAMOND', points: '3'),
      _card(index: 3, typeKey: 'JIU', name: '酒', suitKey: 'CLUB', points: '9'),
      _card(index: 4, typeKey: 'WU_XIE_KE_JI', name: '无懈可击', suitKey: 'SPADE', points: 'J'),
      _card(index: 5, typeKey: 'ZHU_GE_LIAN_NU', name: '诸葛连弩', suitKey: 'CLUB', points: 'A'),
      _card(index: 6, typeKey: 'FIRE_SHA', name: '火杀', suitKey: 'HEART', points: '4'),
      _card(index: 7, typeKey: 'THUNDER_SHA', name: '雷杀', suitKey: 'CLUB', points: '5'),
    ];

    test('分类 + 关键字同时生效，保持原顺序和 card.index', () {
      final shaOnly = HandFilter.apply(cards, HandFilterKind.sha, '');
      expect(shaOnly.map((c) => c.index).toList(), [0, 6, 7]);

      final spade = HandFilter.apply(cards, HandFilterKind.all, '黑桃');
      expect(spade.map((c) => c.index).toList(), [0, 4]);

      final blackSha = HandFilter.apply(cards, HandFilterKind.sha, '黑');
      expect(blackSha.map((c) => c.index).toList(), [0, 7]);

      final trick = HandFilter.apply(cards, HandFilterKind.trick, '无懈');
      expect(trick.map((c) => c.index).toList(), [4]);
    });

    test('无过滤条件时原样返回完整手牌', () {
      final out = HandFilter.apply(cards, HandFilterKind.all, '  ');
      expect(out.length, cards.length);
      expect(out, same(cards));
    });

    test('无匹配时返回空列表（UI 显示“没有符合条件的手牌”）', () {
      final out = HandFilter.apply(cards, HandFilterKind.equip, '黑桃');
      expect(out, isEmpty);
    });
  });
}
