import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import '../data/repositories/job_repository.dart';

class SourceException implements Exception {
  const SourceException(this.message, {this.blocked = false, this.retryAfter});
  final String message;
  final bool blocked;
  final Duration? retryAfter;
  @override
  String toString() => message;
}

class SourceHttp {
  SourceHttp(this.repo, {Dio? dio})
    : dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 15),
              followRedirects: false,
              validateStatus: (_) => true,
              headers: {
                'User-Agent': 'CareerPing/1.1 (personal Android vacancy reader; https://jobseeker.lk/)',
                'Accept': 'application/json, application/rss+xml, application/xml, text/html, text/plain',
              },
            ),
          );
  final JobRepository repo;
  final Dio dio;
  final Map<String, Map<String, String>> _validators = {};
  Future<String?> get(Uri uri, {bool conditional = false}) async {
    final key = 'http:${uri.toString()}';
    final headers = <String, String>{};
    final cached = conditional ? await repo.value(key) : null;
    if (cached != null) {
      final values = Map<String, String>.from(jsonDecode(cached) as Map);
      if (values['etag'] != null) headers['If-None-Match'] = values['etag']!;
      if (values['modified'] != null) {
        headers['If-Modified-Since'] = values['modified']!;
      }
    }
    for (var attempt = 0; attempt < 3; attempt++) {
      final cancel = CancelToken();
      try {
        final response =
            await (() async {
              final r = await dio.get<ResponseBody>(
                uri.toString(),
                cancelToken: cancel,
                options: Options(
                  headers: headers,
                  responseType: ResponseType.stream,
                ),
              );
              if (r.statusCode == 304) return (r, '');
              final length = int.tryParse(
                r.headers.value('content-length') ?? '',
              );
              if (length != null && length > 2 * 1024 * 1024) {
                throw const SourceException('Response exceeds 2 MB');
              }
              final bytes = <int>[];
              await for (final chunk in r.data!.stream) {
                if (bytes.length + chunk.length > 2 * 1024 * 1024) {
                  cancel.cancel();
                  throw const SourceException('Response exceeds 2 MB');
                }
                bytes.addAll(chunk);
              }
              return (r, utf8.decode(bytes));
            })().timeout(
              const Duration(seconds: 30),
              onTimeout: () {
                cancel.cancel();
                throw const SourceException(
                  'Request timed out after 30 seconds',
                );
              },
            );
        final (r, body) = response;
        final status = r.statusCode ?? 0;
        if (status == 403 ||
            status == 429 ||
            body.toLowerCase().contains('cf-chl-') ||
            body.toLowerCase().contains('<title>just a moment')) {
          final seconds = int.tryParse(r.headers.value('retry-after') ?? '');
          throw SourceException(
            'Source blocked or rate limited (HTTP $status). Checks will back off.',
            blocked: true,
            retryAfter: seconds == null ? null : Duration(seconds: seconds),
          );
        }
        if (status == 304) return null;
        if (status < 200 || status >= 300) {
          if (status >= 500 && attempt < 2) {
            await Future<void>.delayed(Duration(seconds: 1 << attempt));
            continue;
          }
          throw SourceException('Source returned HTTP $status');
        }
        final type = (r.headers.value('content-type') ?? '').toLowerCase();
        if (!['json', 'xml', 'html', 'text/plain'].any(type.contains)) {
          throw SourceException('Unexpected response type: $type');
        }
        if (conditional) {
          _validators[key] = {
            if (r.headers.value('etag') != null)
              'etag': r.headers.value('etag')!,
            if (r.headers.value('last-modified') != null)
              'modified': r.headers.value('last-modified')!,
          };
        }
        return body;
      } on DioException catch (e) {
        if (attempt == 2) {
          throw SourceException('Network request failed: ${e.type.name}');
        }
        await Future<void>.delayed(Duration(seconds: 1 << attempt));
      }
    }
    throw const SourceException('Network retries exhausted');
  }

  // Only advance conditional GET state after the jobs transaction succeeds.
  Future<void> commit() async {
    for (final entry in _validators.entries) {
      await repo.put(entry.key, jsonEncode(entry.value));
    }
    _validators.clear();
  }

  void discard() => _validators.clear();

  void close() => dio.close();
}
