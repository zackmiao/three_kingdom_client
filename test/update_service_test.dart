import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/config/app_config.dart';
import 'package:three_kingdom_client/services/update_service.dart';

ReleaseInfo _release(String tag, {String body = ''}) => ReleaseInfo(
      tagName: tag,
      name: tag,
      body: body,
      htmlUrl: 'https://example.com',
    );

void main() {
  group('版本号解析与比较', () {
    test('parse 兼容 v 前缀与缺位', () {
      expect(VersionUtils.parse('v1.2.3'), [1, 2, 3]);
      expect(VersionUtils.parse('1.0'), [1, 0, 0]);
      expect(VersionUtils.parse('v1.0.0+build7'), [1, 0, 0]);
      expect(normalizeVersion('v1.2.3'), '1.2.3');
    });

    test('isNewer 只认更高版本', () {
      expect(VersionUtils.isNewer('v1.0.1', '1.0.0'), isTrue);
      expect(VersionUtils.isNewer('v1.1.0', '1.0.9'), isTrue);
      expect(VersionUtils.isNewer('v2.0.0', '1.9.9'), isTrue);
      expect(VersionUtils.isNewer('v1.0.0', '1.0.0'), isFalse);
      expect(VersionUtils.isNewer('v0.9.9', '1.0.0'), isFalse);
    });

    test('majorOrMinorChanged 区分修订号', () {
      expect(VersionUtils.majorOrMinorChanged('v1.1.0', '1.0.0'), isTrue);
      expect(VersionUtils.majorOrMinorChanged('v2.0.0', '1.9.9'), isTrue);
      expect(VersionUtils.majorOrMinorChanged('v1.0.1', '1.0.0'), isFalse);
    });
  });

  group('更新强度判定', () {
    final service = UpdateService.instance;
    // 以当前客户端版本为基准推导，版本号升级时这组用例不需要改
    final parts = VersionUtils.parse(AppConfig.version);
    final same = 'v${parts[0]}.${parts[1]}.${parts[2]}';
    final patchUp = 'v${parts[0]}.${parts[1]}.${parts[2] + 1}';
    final minorUp = 'v${parts[0]}.${parts[1] + 1}.0';
    final majorUp = 'v${parts[0] + 1}.0.0';

    test('同版本或更低版本 → 不更新', () {
      expect(service.evaluate(_release(same)), UpdateLevel.none);
      expect(service.evaluate(_release('v1.0.1')), UpdateLevel.none);
      expect(service.evaluate(_release('v0.9.0')), UpdateLevel.none);
    });

    test('仅修订号升级 → 推荐更新（可稍后再说）', () {
      expect(service.evaluate(_release(patchUp)), UpdateLevel.recommended);
    });

    test('主/次版本变化 → 强制更新', () {
      expect(service.evaluate(_release(minorUp)), UpdateLevel.forced);
      expect(service.evaluate(_release(majorUp)), UpdateLevel.forced);
    });

    test('Release 说明含 [FORCE] → 强制更新', () {
      expect(service.evaluate(_release(patchUp, body: '[FORCE] 修正联机协议')),
          UpdateLevel.forced);
    });
  });

  group('Release 解析', () {
    test('取第一个 .exe 附件作为安装包', () {
      final info = ReleaseInfo.fromJson({
        'tag_name': 'v1.0.1',
        'name': 'v1.0.1',
        'body': '修复若干问题',
        'html_url': 'https://github.com/x/y/releases/tag/v1.0.1',
        'assets': [
          {'name': 'notes.txt', 'browser_download_url': 'https://e/n.txt', 'size': 10},
          {
            'name': 'ThreeKingdom_Setup_v1.0.1.exe',
            'browser_download_url': 'https://e/setup.exe',
            'size': 123456
          },
        ],
      });
      expect(info, isNotNull);
      expect(info!.assetName, 'ThreeKingdom_Setup_v1.0.1.exe');
      expect(info.assetUrl, 'https://e/setup.exe');
      expect(info.assetSize, 123456);
      expect(info.tagName, 'v1.0.1');
    });

    test('没有 tag_name → 解析失败返回 null', () {
      expect(ReleaseInfo.fromJson({'name': 'x'}), isNull);
    });

    test('没有 exe 附件时 hasInstaller 为 false', () {
      final result = UpdateCheckResult(
        release: ReleaseInfo.fromJson({
          'tag_name': 'v1.0.1',
          'assets': <Map<String, dynamic>>[],
        })!,
        level: UpdateLevel.recommended,
      );
      expect(result.hasInstaller, isFalse);
      expect(result.remoteVersion, '1.0.1');
      expect(result.localVersion, AppConfig.version);
    });
  });

  test('AppConfig 版本展示', () {
    expect(AppConfig.version, '1.6.0');
    expect(AppConfig.displayVersion, 'v1.6.0');
    expect(AppConfig.latestReleaseApi,
        'https://api.github.com/repos/${AppConfig.githubOwner}/${AppConfig.githubRepo}/releases/latest');
  });
}
