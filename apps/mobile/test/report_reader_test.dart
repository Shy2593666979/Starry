import 'dart:async';
import 'package:starry/features/chat/data/report_reader.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('starry/device_tools');
  late ReportReader reader;
  late StreamController<Uint8List> source;
  late Map<String, dynamic> progress;
  late bool active, online;
  late int frames, opens;
  final writes = <Uint8List>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  ReportReader create() => ReportReader(() {
        opens++;
        source = StreamController<Uint8List>();
        return source.stream;
      }, () {}, progress);
  setUp(() {
    progress = {};
    reader = create();
    writes.clear();
    frames = opens = 0;
    active = false;
    online = true;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'reportAudioStatus':
          return [frames, active, online];
        case 'startReportAudio':
          active = true;
          frames = 0;
          return null;
        case 'playReportAudio':
          writes.add(call.arguments as Uint8List);
          return null;
        case 'stopReportAudio':
          active = false;
          return frames;
        default:
          throw StateError(call.method);
      }
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  // Stream.timeout forwards cancellation completion on the outer event loop.
  Future<void> flushStream(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }

  const tick = Duration(milliseconds: 260);
  Future<void> start(WidgetTester tester) async {
    await reader.play();
    source.add(Uint8List(16000)..[8000] = 99);
    await tester.pump(tick);
    expect(active, isTrue);
    frames = 4000;
  }

  testWidgets('pause retains only unheard audio and completion clears progress',
      (tester) async {
    await start(tester);
    reader.pause();
    await tester.pump();
    expect(active, isFalse);
    expect(progress['offset'], 8000);
    await reader.play();
    expect(writes.last.first, 99);
    expect(opens, 1);
    frames = 4000;
    await source.close();
    await flushStream(tester);
    await tester.pump(tick);
    expect(reader.playing, isFalse);
    expect(progress, isEmpty);
    reader.dispose();
  });
  testWidgets('network loss pauses until explicit resume and skips heard PCM',
      (tester) async {
    await start(tester);
    online = false;
    await tester.pump(tick);
    expect(reader.paused, isTrue);
    expect(active, isFalse);
    online = true;
    await tester.pump(tick);
    expect(active, isFalse);
    await reader.play();
    source.add(Uint8List(16000)..[8000] = 88);
    await tester.pump(tick);
    expect(opens, 2);
    expect(writes.last.first, 88);
    reader.dispose();
  });
  testWidgets('stream failure and page exit preserve the checkpoint',
      (tester) async {
    await start(tester);
    source.addError(Exception('disconnect'));
    await flushStream(tester);
    await tester.pump();
    expect(reader.paused, isTrue);
    expect(active, isFalse);
    reader.dispose();
    reader = create();
    expect(reader.position, 8000);
    expect(reader.paused, isTrue);
    await reader.play();
    source.add(Uint8List(16000));
    await tester.pump(tick);
    frames = 1000;
    reader.dispose();
    await tester.pump();
    expect(active, isFalse);
    expect(progress['offset'], 10000);
  });
  testWidgets('stalled response pauses before playback', (tester) async {
    await reader.play();
    await tester.pump(const Duration(seconds: 13));
    await flushStream(tester);
    expect(reader.paused, isTrue);
    expect(active, isFalse);
    reader.dispose();
  });
}
