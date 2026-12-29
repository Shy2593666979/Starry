import 'dart:convert';
import 'package:starry/features/chat/presentation/widgets/music_artwork.dart';
import 'package:starry/features/chat/presentation/widgets/reply_images.dart';
import 'package:starry/features/chat/presentation/widgets/music_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('repairs artwork only for matching song IDs on trusted hosts', () {
    final data = {
      'songs': [
        {
          'id': 123,
          'al': {'picUrl': 'http://p1.music.126.net/cover.jpg'}
        }
      ]
    };
    expect(MusicArtwork.parse(data, 'netease', '123').toString(),
        'https://p1.music.126.net/cover.jpg');
    expect(MusicArtwork.parse(data, 'netease', '124'), isNull);
    expect(MusicArtwork.validate('https://p1.music.126.net.example.org/x'),
        isNull);
    final qq = {
      'song': {
        'data': {
          'track_info': {
            'mid': 'abcdefgh',
            'album': {'mid': 'abcdef123'}
          }
        }
      }
    };
    expect(MusicArtwork.parse(qq, 'qq', 'abcdefgh')?.path,
        endsWith('M000abcdef123.jpg'));
    expect(MusicArtwork.parse(qq, 'qq', 'abcdefgh1'), isNull);
  });

  testWidgets('narrow card wraps the title and draws a local fallback',
      (tester) async {
    const title = '萨拉曼德拉的故事';
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: SizedBox(
      width: 248,
      child: MusicCard('[音乐] $title · YvanLouise'),
    ))));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.text(title)).maxLines, 2);
    expect(tester.getSize(find.text(title)).height, greaterThan(25));
    expect(find.image(const AssetImage('assets/ink/mini-headphones.png')),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('legacy music summaries render separately without fake playback',
      (tester) async {
    final parts = splitReplyImages('听听看\n[音乐] 淡淡的歌 · 许飞\n[音乐] 寻水的鱼 · 许飞');
    expect(parts.map((p) => p.isMusic), [false, true, true]);
    await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: MusicCard(parts[1].value))));
    expect(find.text('淡淡的歌'), findsOneWidget);
    expect(find.text('许飞'), findsOneWidget);
    expect(find.byIcon(Icons.copy_rounded), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
  });
  testWidgets('one card per song and provider-specific open request',
      (tester) async {
    final calls = <MethodCall>[];
    const channel = MethodChannel('starry/device_tools');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      calls.add(call);
      return true;
    });
    String song(String platform, String id) {
      final data = jsonEncode(
          {'platform': platform, 'name': '晴天', 'artist': '歌手', 'id': id});
      return '[[music:${base64Url.encode(utf8.encode(data)).replaceAll('=', '')}]]';
    }

    final parts = splitReplyImages(
        '听听看${song('qq', 'abcdefgh')}${song('netease', '123')}');
    expect(parts.length, 3);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ReplyImages(parts: parts, textBuilder: (s) => Text(s)))));
    expect(find.byType(MusicCard), findsNWidgets(2));
    expect(find.text('QQ音乐'), findsNothing);
    expect(find.text('网易云音乐'), findsNothing);
    expect(find.text('歌手'), findsNWidgets(2));
    expect(find.byIcon(Icons.play_arrow_rounded), findsNWidgets(2));
    await tester.tap(find.byIcon(Icons.play_arrow_rounded).first);
    await tester.tap(find.text('晴天').last);
    expect(calls.first.method, 'openMusic');
    expect(calls.first.arguments, {'platform': 'qq', 'id': 'abcdefgh'});
    expect(calls.last.arguments, {'platform': 'netease', 'id': '123'});
  });
  testWidgets('stored covers use the album loader and NetEase thumbnails',
      (tester) async {
    Future<AlbumImage> request(String url, String platform, String id) async {
      final payload = jsonEncode({
        'name': '歌名',
        'artist': '歌手',
        'platform': platform,
        'id': id,
        'cover': url,
      });
      final data = base64Url.encode(utf8.encode(payload)).replaceAll('=', '');
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: MusicCard('[[music:$data]]')),
      ));
      final provider = tester
          .widget<Image>(find
              .byWidgetPredicate((w) => w is Image && w.image is ResizeImage))
          .image as ResizeImage;
      return provider.imageProvider as AlbumImage;
    }

    const original = 'https://p1.music.126.net/abc==/123.jpg';
    final netease = await request(original, 'netease', '123');

    expect(netease.url.toString(), '$original?param=300y300');
    final sized = await request('$original?param=240y240', 'netease', '123');
    expect(sized.url.toString(), '$original?param=240y240');
    const album = 'https://y.gtimg.cn/music/photo_new/album.jpg';
    final qq = await request(album, 'qq', 'abcdefgh');
    expect(qq.url.toString(), album);
  });
}
