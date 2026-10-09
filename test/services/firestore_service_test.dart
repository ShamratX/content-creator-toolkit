// Firestore reference types are @sealed for implementers, but mocking them
// is the standard way to unit-test code built on the client SDK.
// ignore_for_file: subtype_of_sealed_class

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:mocktail/mocktail.dart';

import 'package:content_creator_toolkit/models/usage_model.dart';
import 'package:content_creator_toolkit/services/firestore_service.dart';

class MockFirestore extends Mock implements FirebaseFirestore {}

class MockCollection extends Mock implements CollectionReference<Map<String, dynamic>> {}

class MockDoc extends Mock implements DocumentReference<Map<String, dynamic>> {}

class MockDocSnapshot extends Mock implements DocumentSnapshot<Map<String, dynamic>> {}

class MockQuery extends Mock implements Query<Map<String, dynamic>> {}

class MockQuerySnapshot extends Mock implements QuerySnapshot<Map<String, dynamic>> {}

class MockQueryDocSnapshot extends Mock implements QueryDocumentSnapshot<Map<String, dynamic>> {}

void main() {
  late MockFirestore db;
  late FirestoreService service;

  setUp(() {
    db = MockFirestore();
    service = FirestoreService(firestore: db);
  });

  /// Stubs db.collection(a).doc(b).collection(c) and returns the inner collection.
  MockCollection nested(String outer, String uid, String inner) {
    final outerCol = MockCollection();
    final userDoc = MockDoc();
    final innerCol = MockCollection();
    when(() => db.collection(outer)).thenReturn(outerCol);
    when(() => outerCol.doc(uid)).thenReturn(userDoc);
    when(() => userDoc.collection(inner)).thenReturn(innerCol);
    return innerCol;
  }

  MockDocSnapshot snapshotOf(Map<String, dynamic>? data) {
    final snap = MockDocSnapshot();
    when(() => snap.data()).thenReturn(data);
    return snap;
  }

  group('watchTodayUsage', () {
    test('reads usage/{uid}/daily/{today in UTC} and maps the counters', () async {
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now().toUtc());
      final daily = nested('usage', 'u1', 'daily');
      final dayDoc = MockDoc();
      when(() => daily.doc(today)).thenReturn(dayDoc);
      when(() => dayDoc.snapshots())
          .thenAnswer((_) => Stream.value(snapshotOf({'captions_used': 2, 'videos_used': 1, 'tts_used': 4})));

      final usage = await service.watchTodayUsage('u1').first;
      expect(usage.captionsUsed, 2);
      expect(usage.videosUsed, 1);
      expect(usage.imagesUsed, 0);
      expect(usage.ttsUsed, 4);
    });

    test('a missing day doc (no generations yet) maps to empty usage', () async {
      final daily = nested('usage', 'u1', 'daily');
      final dayDoc = MockDoc();
      when(() => daily.doc(any())).thenReturn(dayDoc);
      when(() => dayDoc.snapshots()).thenAnswer((_) => Stream.value(snapshotOf(null)));

      final usage = await service.watchTodayUsage('u1').first;
      expect(usage.captionsUsed, 0);
      expect(usage.ttsUsed, 0);
    });
  });

  group('watchLibrary', () {
    late MockCollection items;
    late MockQuery ordered;

    MockQuerySnapshot querySnapshot() {
      final doc = MockQueryDocSnapshot();
      when(() => doc.id).thenReturn('c1');
      when(() => doc.data()).thenReturn({
        'tool': 'caption',
        'inputPrompt': 'coffee',
        'outputUrl': '',
        'outputType': 'text',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 2)),
      });
      final snap = MockQuerySnapshot();
      when(() => snap.docs).thenReturn([doc]);
      return snap;
    }

    setUp(() {
      items = nested('generated_content', 'u1', 'items');
      ordered = MockQuery();
      when(() => items.orderBy('createdAt', descending: true)).thenReturn(ordered);
    });

    test('lists items newest first and maps them', () async {
      when(() => ordered.snapshots()).thenAnswer((_) => Stream.value(querySnapshot()));

      final list = await service.watchLibrary('u1').first;
      expect(list.single.id, 'c1');
      expect(list.single.inputPrompt, 'coffee');
      verifyNever(() => ordered.where(any(), isEqualTo: any(named: 'isEqualTo')));
    });

    test('filters by tool when a filter is given', () async {
      final filtered = MockQuery();
      when(() => ordered.where('tool', isEqualTo: 'video')).thenReturn(filtered);
      when(() => filtered.snapshots()).thenAnswer((_) => Stream.value(querySnapshot()));

      await service.watchLibrary('u1', filter: ToolKind.video).first;
      verify(() => ordered.where('tool', isEqualTo: 'video')).called(1);
    });
  });

  test('deleteLibraryItem deletes generated_content/{uid}/items/{id}', () async {
    final items = nested('generated_content', 'u1', 'items');
    final itemDoc = MockDoc();
    when(() => items.doc('c1')).thenReturn(itemDoc);
    when(() => itemDoc.delete()).thenAnswer((_) async {});

    await service.deleteLibraryItem('u1', 'c1');
    verify(() => itemDoc.delete()).called(1);
  });

  test('watchVideoJob streams the job doc, or {} before it exists', () async {
    final jobs = MockCollection();
    final jobDoc = MockDoc();
    when(() => db.collection('video_jobs')).thenReturn(jobs);
    when(() => jobs.doc('j1')).thenReturn(jobDoc);
    when(() => jobDoc.snapshots()).thenAnswer(
      (_) => Stream.fromIterable([
        snapshotOf(null),
        snapshotOf({'status': 'generating'}),
      ]),
    );

    expect(await service.watchVideoJob('j1').toList(), [
      <String, dynamic>{},
      {'status': 'generating'},
    ]);
  });
}
