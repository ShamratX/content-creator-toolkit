import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:content_creator_toolkit/providers/service_providers.dart';
import 'package:content_creator_toolkit/services/download_service.dart';
import 'package:content_creator_toolkit/widgets/download_button.dart';

class MockDownloadService extends Mock implements DownloadService {}

void main() {
  group('DownloadService', () {
    test('fetches the URL and hands the bytes and file name to the save dialog', () async {
      Uri? fetched;
      String? savedName;
      Uint8List? savedBytes;
      final service = DownloadService(
        fetch: (url) async {
          fetched = url;
          return Uint8List.fromList([1, 2, 3]);
        },
        save: (name, bytes) async {
          savedName = name;
          savedBytes = bytes;
          return '/storage/emulated/0/Download/$name';
        },
      );

      expect(await service.saveFromUrl(url: 'https://x.test/a.mp3', fileName: 'a.mp3'), isTrue);
      expect(fetched.toString(), 'https://x.test/a.mp3');
      expect(savedName, 'a.mp3');
      expect(savedBytes, [1, 2, 3]);
    });

    test('returns false when the user cancels the save dialog', () async {
      final service = DownloadService(fetch: (_) async => Uint8List(0), save: (_, _) async => null);
      expect(await service.saveFromUrl(url: 'https://x.test/a.mp3', fileName: 'a.mp3'), isFalse);
    });

    test('propagates a network failure', () async {
      final service = DownloadService(
        fetch: (_) async => throw const SocketException('offline'),
        save: (_, _) async => fail('should not save'),
      );
      expect(service.saveFromUrl(url: 'https://x.test/a.mp3', fileName: 'a.mp3'), throwsA(isA<SocketException>()));
    });
  });

  group('DownloadButton', () {
    Future<MockDownloadService> pump(WidgetTester tester) async {
      final service = MockDownloadService();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [downloadServiceProvider.overrideWithValue(service)],
          child: const MaterialApp(
            home: Scaffold(
              body: DownloadButton(url: 'https://x.test/v.mp4', fileName: 'v.mp4'),
            ),
          ),
        ),
      );
      return service;
    }

    testWidgets('confirms a successful save', (tester) async {
      final service = await pump(tester);
      when(() => service.saveFromUrl(url: 'https://x.test/v.mp4', fileName: 'v.mp4')).thenAnswer((_) async => true);

      await tester.tap(find.text('Download'));
      await tester.pumpAndSettle();
      expect(find.text('Saved to your device'), findsOneWidget);
    });

    testWidgets('says nothing when the user cancels', (tester) async {
      final service = await pump(tester);
      when(
        () => service.saveFromUrl(
          url: any(named: 'url'),
          fileName: any(named: 'fileName'),
        ),
      ).thenAnswer((_) async => false);

      await tester.tap(find.text('Download'));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('shows a friendly error when the download fails', (tester) async {
      final service = await pump(tester);
      when(
        () => service.saveFromUrl(
          url: any(named: 'url'),
          fileName: any(named: 'fileName'),
        ),
      ).thenThrow(const SocketException('offline'));

      await tester.tap(find.text('Download'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Couldn\'t download'), findsOneWidget);
    });
  });
}
