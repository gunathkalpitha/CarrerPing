import 'dart:convert';

import '../../core/clock.dart';
import '../../core/source_http.dart';
import '../../domain/models/job_post.dart';
import '../repositories/job_repository.dart';
import 'job_source.dart';
import 'parsers.dart';
import 'robots.dart';

class SiteAccess {
  SiteAccess(this.http, this.repo, this.clock);
  final SourceHttp http;
  final JobRepository repo;
  final Clock clock;
  Future<void> check(Uri uri) async {
    final cached = await repo.value('robots');
    final expires =
        int.tryParse(await repo.value('robots.expires') ?? '0') ?? 0;
    String policy;
    if (cached != null && expires > clock.now().millisecondsSinceEpoch) {
      policy = cached;
    } else {
      // Fail closed when an initial policy cannot be obtained.
      policy = (await http.get(Uri.https('jobseeker.lk', '/robots.txt')))!;
      if (policy.toLowerCase().contains('<html')) {
        throw const SourceException('robots.txt is not a valid policy');
      }
      await repo.put('robots', policy);
      await repo.put(
        'robots.expires',
        '${clock.now().add(const Duration(days: 7)).millisecondsSinceEpoch}',
      );
    }
    if (!RobotsPolicy(policy).allows(uri)) {
      throw const SourceException(
        'robots.txt disallows this source path',
        blocked: true,
      );
    }
  }
}

abstract class Adapter {
  String get name;
  Future<List<JobPost>> fetch(List<String> slugs);
}

class RestJobSource implements Adapter {
  RestJobSource(this.http, this.access, this.repo);
  final SourceHttp http;
  final SiteAccess access;
  final JobRepository repo;
  @override
  String get name => 'REST API';
  Future<Map<String, int>> categoryIds() async {
    final cached = await repo.value('category.ids');
    if (cached != null) return Map<String, int>.from(jsonDecode(cached) as Map);
    final uri = Uri.https('jobseeker.lk', '/wp-json/wp/v2/categories', {
      'per_page': '100',
      '_fields': 'id,slug',
    });
    await access.check(uri);
    final values = jsonDecode((await http.get(uri))!) as List;
    final ids = <String, int>{
      for (final v in values) (v as Map)['slug'] as String: v['id'] as int,
    };
    await repo.put('category.ids', jsonEncode(ids));
    return ids;
  }

  @override
  Future<List<JobPost>> fetch(List<String> slugs) async {
    final ids = slugs.isEmpty ? <String, int>{} : await categoryIds();
    if (slugs.any((s) => !ids.containsKey(s))) {
      throw const SourceException(
        'Selected category is not available from the API',
      );
    }
    final uri = Uri.https('jobseeker.lk', '/wp-json/wp/v2/posts', {
      'per_page': '20',
      '_embed': 'wp:term',
      '_fields': 'id,link,title,date_gmt,excerpt,categories,_links,_embedded',
      if (slugs.isNotEmpty) 'categories': slugs.map((s) => ids[s]).join(','),
    });
    await access.check(uri);
    final body = await http.get(uri, conditional: true);
    return body == null ? [] : parseRest(body);
  }
}

class FeedJobSource implements Adapter {
  FeedJobSource(this.http, this.access);
  final SourceHttp http;
  final SiteAccess access;
  @override
  String get name => 'RSS feed';
  @override
  Future<List<JobPost>> fetch(List<String> slugs) async {
    // One selected category has a dedicated feed. Multiple selections use the
    // global first page rather than issuing a request for each category.
    final path = slugs.length == 1
        ? '/category/${slugs.single}/feed/'
        : '/feed/';
    final uri = Uri.https('jobseeker.lk', path);
    await access.check(uri);
    final body = await http.get(uri, conditional: true);
    return body == null ? [] : parseFeed(body);
  }
}

class HtmlJobSource implements Adapter {
  HtmlJobSource(this.http, this.access);
  final SourceHttp http;
  final SiteAccess access;
  @override
  String get name => 'HTML listing';
  @override
  Future<List<JobPost>> fetch(List<String> slugs) async {
    final uri = Uri.https(
      'jobseeker.lk',
      slugs.length == 1 ? '/category/${slugs.single}/' : '/',
    );
    await access.check(uri);
    final body = await http.get(uri, conditional: true);
    return body == null ? [] : parseListing(body);
  }
}

class SiteJobSource implements JobSource {
  SiteJobSource(this.http, this.repo, this.clock)
    : access = SiteAccess(http, repo, clock) {
    adapters = [
      RestJobSource(http, access, repo),
      FeedJobSource(http, access),
      HtmlJobSource(http, access),
    ];
  }
  final SourceHttp http;
  final JobRepository repo;
  final Clock clock;
  final SiteAccess access;
  late final List<Adapter> adapters;
  String _name = 'Not checked';
  @override
  String get name => _name;
  @override
  Future<List<JobPost>> fetchLatest({
    List<String> categorySlugs = const ['it-jobs'],
  }) async {
    http.discard();
    final preferred = await repo.value('active.source');
    final ordered = [...adapters]
      ..sort(
        (a, b) => a.name == preferred
            ? -1
            : b.name == preferred
            ? 1
            : 0,
      );
    final errors = <String>[];
    for (final adapter in ordered) {
      _name = adapter.name;
      try {
        final posts = await adapter.fetch(categorySlugs);
        await repo.put('active.source', adapter.name);
        return posts;
      } on SourceException catch (e) {
        http.discard();
        if (e.blocked) rethrow;
        errors.add('${adapter.name}: $e');
      } catch (e) {
        http.discard();
        errors.add('${adapter.name}: $e');
      }
    }
    throw SourceException(errors.join('\n'));
  }

  @override
  Future<void> commit() => http.commit();
  @override
  Future<JobDetail> fetchDetail(JobPost post) async {
    final uri = Uri.parse(post.url);
    final nextAllowed = DateTime.tryParse(
      await repo.value('next.allowed') ?? '',
    );
    if (nextAllowed != null && nextAllowed.isAfter(clock.now())) {
      throw const SourceException(
        'The source is cooling down after a blocked request. Try later.',
      );
    }
    try {
      await access.check(uri);
      return parseDetail((await http.get(uri))!);
    } on SourceException catch (e) {
      if (e.blocked) {
        await repo.deferSource(clock.now(), retryAfter: e.retryAfter);
      }
      rethrow;
    }
  }
}
