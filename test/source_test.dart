import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/core/clock.dart';
import 'package:jobseeker_alert/core/source_http.dart';
import 'package:jobseeker_alert/data/db/app_database.dart';
import 'package:jobseeker_alert/data/repositories/job_repository.dart';
import 'package:jobseeker_alert/data/sources/site_source.dart';
import 'package:jobseeker_alert/domain/models/job_post.dart';

class SourceAdapter implements HttpClientAdapter {
  SourceAdapter(this.respond);
  final ResponseBody Function(RequestOptions) respond;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async => respond(options);
  @override
  void close({bool force = false}) {}
}

void main() {
  late AppDatabase db;
  late JobRepository repo;
  late Dio dio;
  late SourceHttp http;
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = JobRepository(db);
    dio = Dio(BaseOptions(validateStatus: (_) => true));
    http = SourceHttp(repo, dio: dio);
  });
  tearDown(() async {
    http.close();
    await db.close();
  });
  ResponseBody response(
    String body,
    String type, {
    int status = 200,
    String? etag,
  }) => ResponseBody.fromString(
    body,
    status,
    headers: {
      'content-type': [type],
      if (etag != null) 'etag': [etag],
    },
  );
  test('malformed REST falls back, remembers feed and only commits valid source validators', () async {
    var rest = 0, feed = 0;
    String? restUri;
    dio.httpClientAdapter = SourceAdapter((options) {
      final path = options.uri.path;
      if (path == '/robots.txt') {
        return response('User-agent: *\nAllow: /', 'text/plain');
      }
      if (path.endsWith('/categories')) {
        return response(
          File('test/fixtures/categories.json').readAsStringSync(),
          'application/json',
        );
      }
      if (path.endsWith('/posts')) {
        rest++;
        restUri = options.uri.toString();
        return response('malformed', 'application/json', etag: 'bad');
      }
      if (path.endsWith('/feed/')) {
        feed++;
        if (feed > 1) {
          expect(options.headers['If-None-Match'], 'valid');
          return response('', 'application/xml', status: 304);
        }
        return response(
          File('test/fixtures/it-feed.xml').readAsStringSync(),
          'application/xml',
          etag: 'valid',
        );
      }
      throw StateError('Unexpected request: ${options.uri}');
    });
    final source = SiteJobSource(http, repo, SystemClock());
    expect(await source.fetchLatest(), isNotEmpty);
    expect(source.name, 'RSS feed');
    await source.commit();
    expect(await repo.value('http:$restUri'), isNull);
    expect(await source.fetchLatest(), isEmpty);
    expect(rest, 1);
    expect(feed, 2);
  });
  test('blocked REST stops the run instead of trying other adapters', () async {
    var feed = 0;
    dio.httpClientAdapter = SourceAdapter((options) {
      if (options.uri.path == '/robots.txt') {
        return response('User-agent: *\nAllow: /', 'text/plain');
      }
      if (options.uri.path.endsWith('/categories')) {
        return response('[{"slug":"it-jobs","id":7}]', 'application/json');
      }
      if (options.uri.path.endsWith('/posts')) {
        return response('blocked', 'text/html', status: 403);
      }
      feed++;
      throw StateError('Should not fall back');
    });
    final source = SiteJobSource(http, repo, SystemClock());
    await expectLater(
      source.fetchLatest(),
      throwsA(isA<SourceException>().having((e) => e.blocked, 'blocked', true)),
    );
    expect(feed, 0);
  });
  test(
    'blocked detail persists back-off and the next detail attempt obeys it',
    () async {
      var detailCalls = 0;
      dio.httpClientAdapter = SourceAdapter((options) {
        if (options.uri.path == '/robots.txt') {
          return response('User-agent: *\nAllow: /', 'text/plain');
        }
        detailCalls++;
        return response('limited', 'text/html', status: 429);
      });
      final source = SiteJobSource(http, repo, SystemClock());
      const post = JobPost(
        url: 'https://jobseeker.lk/role/',
        title: 'Role',
        excerpt: '',
      );
      await expectLater(
        source.fetchDetail(post),
        throwsA(isA<SourceException>()),
      );
      expect(await repo.value('backoff.minutes'), '30');
      await expectLater(
        source.fetchDetail(post),
        throwsA(isA<SourceException>()),
      );
      expect(detailCalls, 1);
    },
  );
}
