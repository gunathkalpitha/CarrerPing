import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/core/source_http.dart';
import 'package:jobseeker_alert/data/db/app_database.dart';
import 'package:jobseeker_alert/data/repositories/job_repository.dart';

class FixtureAdapter implements HttpClientAdapter {
  FixtureAdapter(this.respond);
  final Future<ResponseBody> Function(RequestOptions) respond;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => respond(options);
  @override
  void close({bool force = false}) {}
}

void main() {
  late AppDatabase db;
  late JobRepository repo;
  final uri = Uri.https('jobseeker.lk', '/wp-json/wp/v2/posts');
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = JobRepository(db);
  });
  tearDown(() => db.close());
  SourceHttp client(Future<ResponseBody> Function(RequestOptions) response) {
    final dio = Dio(BaseOptions(validateStatus: (_) => true));
    dio.httpClientAdapter = FixtureAdapter(response);
    return SourceHttp(repo, dio: dio);
  }

  test('304 is an empty successful check and conditional validators commit explicitly', () async {
    var calls = 0;
    final http = client((options) async {
      calls++;
      if (calls == 1) {
        return ResponseBody.fromString(
          '[]',
          200,
          headers: {
            'content-type': ['application/json'],
            'etag': ['"fixture"'],
          },
        );
      }
      expect(options.headers['If-None-Match'], '"fixture"');
      return ResponseBody.fromString('', 304);
    });
    expect(await http.get(uri, conditional: true), '[]');
    expect(await repo.value('http:$uri'), isNull);
    await http.commit();
    expect(await http.get(uri, conditional: true), isNull);
  });
  test(
    'failed parse validators can be discarded before a fallback commits',
    () async {
      final http = client(
        (_) async => ResponseBody.fromString(
          'malformed',
          200,
          headers: {
            'content-type': ['application/json'],
            'etag': ['bad'],
          },
        ),
      );
      await http.get(uri, conditional: true);
      http.discard();
      await http.commit();
      expect(await repo.value('http:$uri'), isNull);
    },
  );
  for (final status in [403, 429]) {
    test(
      'HTTP $status stops immediately with no fallback or immediate retry',
      () async {
        var calls = 0;
        final http = client((_) async {
          calls++;
          return ResponseBody.fromString(
            'blocked',
            status,
            headers: {
              'content-type': ['text/html'],
              'retry-after': ['1800'],
            },
          );
        });
        await expectLater(
          http.get(uri),
          throwsA(
            isA<SourceException>()
                .having((e) => e.blocked, 'blocked', true)
                .having(
                  (e) => e.retryAfter,
                  'retry after',
                  const Duration(minutes: 30),
                ),
          ),
        );
        expect(calls, 1);
      },
    );
  }
  test('challenge pages are not parsed as an empty listing', () async {
    final http = client(
      (_) async => ResponseBody.fromString(
        '<title>Just a moment...</title>cf-chl-test',
        200,
        headers: {
          'content-type': ['text/html'],
        },
      ),
    );
    await expectLater(
      http.get(uri),
      throwsA(isA<SourceException>().having((e) => e.blocked, 'blocked', true)),
    );
  });
  test('binary responses and oversized content are rejected', () async {
    final binary = client(
      (_) async => ResponseBody.fromString(
        'bytes',
        200,
        headers: {
          'content-type': ['image/jpeg'],
        },
      ),
    );
    await expectLater(binary.get(uri), throwsA(isA<SourceException>()));
    final oversized = client(
      (_) async => ResponseBody.fromString(
        '[]',
        200,
        headers: {
          'content-type': ['application/json'],
          'content-length': ['3000000'],
        },
      ),
    );
    await expectLater(
      oversized.get(uri),
      throwsA(
        isA<SourceException>().having(
          (e) => e.message,
          'reason',
          contains('2 MB'),
        ),
      ),
    );
  });
  test('streaming limit also applies without content-length', () async {
    final http = client(
      (_) async => ResponseBody.fromBytes(
        List<int>.filled(2 * 1024 * 1024 + 1, 32),
        200,
        headers: {
          'content-type': ['text/html'],
        },
      ),
    );
    await expectLater(http.get(uri), throwsA(isA<SourceException>()));
  });
  test('server errors retry twice then report a clear failure', () async {
    var calls = 0;
    final http = client((_) async {
      calls++;
      return ResponseBody.fromString(
        'unavailable',
        503,
        headers: {
          'content-type': ['text/html'],
        },
      );
    });
    await expectLater(
      http.get(uri),
      throwsA(
        isA<SourceException>().having(
          (e) => e.message,
          'reason',
          contains('503'),
        ),
      ),
    );
    expect(calls, 3);
  });
}
