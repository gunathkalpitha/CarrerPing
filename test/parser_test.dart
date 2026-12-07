import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/data/sources/parsers.dart';
import 'package:jobseeker_alert/data/sources/robots.dart';

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();
void main() {
  test(
    'live captured REST list includes embedded category slugs and GMT dates',
    () {
      final posts = parseRest(fixture('posts.json'));
      expect(posts, hasLength(20));
      final intern = posts.firstWhere(
        (p) => p.title == 'Software Engineer Intern',
      );
      expect(intern.url, 'https://jobseeker.lk/software-engineer-intern-27/');
      expect(intern.deadline, DateTime.utc(2026, 12, 8));
      expect(intern.categories, containsAll(['it-jobs', 'internship']));
      expect(intern.postedAt!.isUtc, true);
      expect(posts.every((p) => p.excerpt.length <= 300), true);
    },
  );
  test('live RSS feed parses title, categories and closing date', () {
    final posts = parseFeed(fixture('it-feed.xml'));
    expect(posts, isNotEmpty);
    expect(posts.first.title, 'Software Engineer Intern');
    expect(posts.first.categories, contains('it-jobs'));
    expect(posts.first.deadline, DateTime.utc(2026, 12, 8));
    expect(posts.first.postedAt, isNotNull);
  });
  test('RSS publication offset is converted to a UTC instant', () {
    final posts = parseFeed(
      '<rss><channel><item><title>Role</title><link>https://jobseeker.lk/role/</link><description>Work</description><pubDate>Sun, 06 Dec 2026 12:00:00 +0530</pubDate></item></channel></rss>',
    );
    expect(posts.single.postedAt, DateTime.utc(2026, 12, 6, 6, 30));
  });
  for (final name in [
    'it-listing.html',
    'home-listing.html',
    'internship-listing.html',
  ]) {
    test('CoverNews parser: $name', () {
      final posts = parseListing(fixture(name));
      expect(posts.length, inInclusiveRange(10, 20));
      expect(
        posts.every(
          (p) =>
              p.title.isNotEmpty &&
              p.url.startsWith('https://jobseeker.lk/') &&
              p.excerpt.length <= 300,
        ),
        true,
      );
      expect(posts.where((p) => p.deadline != null), isNotEmpty);
      expect(posts.first.categories, isNotEmpty);
    });
  }
  test('detail extracts full text and the application phone numbers', () {
    final detail = parseDetail(fixture('post.html'));
    expect(detail.body.toLowerCase(), contains('flutter'));
    expect(detail.links.values.where((v) => v.startsWith('tel:')), isNotEmpty);
    expect(detail.body, isNot(contains('<script')));
  });
  test('detail extracts email and safe apply links, discards script links', () {
    final detail = parseDetail(
      '<article><div class="entry-content"><p>Apply to jobs@example.com</p><a href="https://careers.example.com/job">Apply here</a><a href="javascript:alert(1)">Bad</a></div></article>',
    );
    expect(
      detail.links.values,
      containsAll([
        'mailto:jobs@example.com',
        'https://careers.example.com/job',
      ]),
    );
    expect(detail.links.values.any((v) => v.startsWith('javascript:')), false);
  });
  test('deadline variants, missing dates and invalid dates', () {
    for (final text in [
      'Deadline:- 11th December 2026',
      'Deadline: 11 Dec 2026',
      'Closing date - 11 December 2026',
    ]) {
      expect(parseDeadline(text), DateTime.utc(2026, 12, 11));
    }
    expect(parseDeadline('Deadline:- 31st February 2026'), isNull);
    expect(parseDeadline('Deadline:- 11th Foo 2026'), isNull);
    expect(parseDeadline('Apply soon'), isNull);
  });
  test(
    'URL normalization strips tracking and fragments, preserves path case',
    () {
      expect(
        normalizeUrl('https://JOBSEEKER.LK/Job?utm_source=test#apply'),
        'https://jobseeker.lk/Job/',
      );
      expect(
        () => normalizeUrl('https://evil.example/job'),
        throwsFormatException,
      );
    },
  );
  test('missing REST fields are skipped; unexpected schema fails visibly', () {
    expect(() => parseRest('[{"id":1}]'), throwsFormatException);
    expect(parseRest('[]'), isEmpty);
    expect(() => parseRest('{}'), throwsFormatException);
    expect(
      () => parseListing('<html><body>Layout changed</body></html>'),
      throwsFormatException,
    );
  });
  test('current robots policy allows source paths', () {
    final policy = RobotsPolicy(fixture('robots.txt'));
    for (final path in [
      '/category/it-jobs/',
      '/wp-json/wp/v2/posts',
      '/category/it-jobs/feed/',
    ]) {
      expect(policy.allows(Uri.https('jobseeker.lk', path)), true);
    }
    expect(
      policy.allows(
        Uri.https(
          'jobseeker.lk',
          '/wp-content/uploads/wpo/wpo-plugins-tables-list.json',
        ),
      ),
      false,
    );
  });
  test('robots longest path and explicit app groups take precedence', () {
    final policy = RobotsPolicy(
      'User-agent: *\nDisallow: /private\nAllow: /private/open\nUser-agent: CareerPing\nDisallow: /wp-json/\n',
    );
    expect(
      policy.allows(Uri.https('jobseeker.lk', '/wp-json/wp/v2/posts')),
      false,
    );
    final wildcard = RobotsPolicy(
      'User-agent: *\nDisallow: /private/*\nAllow: /private/open\n',
    );
    expect(
      wildcard.allows(Uri.https('jobseeker.lk', '/private/closed')),
      false,
    );
    expect(wildcard.allows(Uri.https('jobseeker.lk', '/private/open')), true);
  });
}
