import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:content_creator_toolkit/services/functions_exception.dart';
import 'package:content_creator_toolkit/services/functions_service.dart';

class MockFirebaseFunctions extends Mock implements FirebaseFunctions {}

class MockHttpsCallable extends Mock implements HttpsCallable {}

class MockHttpsCallableResult<T> extends Mock implements HttpsCallableResult<T> {}

void main() {
  late MockFirebaseFunctions functions;
  late MockHttpsCallable callable;
  late FunctionsService service;

  setUp(() {
    functions = MockFirebaseFunctions();
    callable = MockHttpsCallable();
    service = FunctionsService(functions: functions);
  });

  test('generateCaptions calls the right function with the right payload and parses captions', () async {
    final result = MockHttpsCallableResult<dynamic>();
    when(() => functions.httpsCallable('generateCaptions')).thenReturn(callable);
    when(() => callable.call<dynamic>(any())).thenAnswer((_) async => result);
    when(() => result.data).thenReturn({
      'captions': [
        {
          'text': 'hello',
          'hashtags': ['#a'],
        },
      ],
      'source': 'local_template',
    });

    final captions = await service.generateCaptions(topic: 'coffee', style: 'Funny', platform: 'Instagram');

    expect(captions, hasLength(1));
    expect(captions.first['text'], 'hello');
    final captured = verify(() => callable.call<dynamic>(captureAny())).captured.single as Map;
    expect(captured['topic'], 'coffee');
    expect(captured['style'], 'Funny');
    expect(captured['platform'], 'Instagram');
  });

  test('handles nested Map<Object?, Object?> results as the platform channel delivers them', () async {
    final result = MockHttpsCallableResult<dynamic>();
    when(() => functions.httpsCallable('generateCaptions')).thenReturn(callable);
    when(() => callable.call<dynamic>(any())).thenAnswer((_) async => result);
    when(() => result.data).thenReturn(<Object?, Object?>{
      'captions': <Object?>[
        <Object?, Object?>{
          'text': 'hello',
          'hashtags': <Object?>['#a', '#b'],
        },
      ],
    });

    final captions = await service.generateCaptions(topic: 'coffee', style: 'Funny', platform: 'Instagram');

    final first = captions.first; // a shallow cast would throw a TypeError here
    expect(first['text'], 'hello');
    expect((first['hashtags'] as List).cast<String>(), ['#a', '#b']);
  });

  test('wraps a FirebaseFunctionsException into a friendly FunctionsException', () async {
    when(() => functions.httpsCallable('generateCaptions')).thenReturn(callable);
    when(() => callable.call<dynamic>(any()))
        .thenThrow(FirebaseFunctionsException(message: 'limit', code: 'resource-exhausted'));

    await expectLater(
      service.generateCaptions(topic: 'x', style: 'Funny', platform: 'Instagram'),
      throwsA(isA<FunctionsException>().having((e) => e.isLimitReached, 'isLimitReached', true)),
    );
  });

  test('startVideoJob returns the jobId from the response', () async {
    final result = MockHttpsCallableResult<dynamic>();
    when(() => functions.httpsCallable('startVideoJob')).thenReturn(callable);
    when(() => callable.call<dynamic>(any())).thenAnswer((_) async => result);
    when(() => result.data).thenReturn({'jobId': 'job-42'});

    final jobId = await service.startVideoJob(prompt: 'a cat', duration: 15, style: 'Casual', musicChoice: 'None');

    expect(jobId, 'job-42');
  });
}
