import 'dart:convert';

import 'package:html/dom.dart' as dom;

import 'package:html/parser.dart' as html;
import 'package:intl/intl.dart';
import 'package:xml/xml.dart';

import '../../domain/models/job_post.dart';

String plainText(String value) {
  final document = html.parse(value);
  for (final element in document.querySelectorAll(
    'script, style, nav, .sharedaddy, .aft-readmore-wrapper',
  )) {
    element.remove();
  }
  for (final element in document.querySelectorAll(
    'p, br, li, h1, h2, h3, h4',
  )) {
    element.nodes.add(dom.Text('\n'));
  }
  return (document.body?.text ?? '')
      .replaceAll(RegExp(r'[ \t\r]+'), ' ')
      .replaceAll(RegExp(r'\n\s*\n+'), '\n\n')
      .trim();
}

String excerpt(String value) {
  final text = plainText(value).replaceAll(RegExp(r'\s+'), ' ');
  return text.length > 300 ? text.substring(0, 300) : text;
}

String normalizeUrl(String raw) {
  final uri = Uri.parse(raw.trim());
  if (uri.scheme != 'https' || uri.host.toLowerCase() != 'jobseeker.lk') {
    throw const FormatException('Unexpected post URL');
  }
  final path = uri.path.endsWith('/') ? uri.path : '${uri.path}/';
  return Uri(
    scheme: 'https',
    host: uri.host.toLowerCase(),
    path: path,
  ).toString();
}

DateTime? parseDeadline(String text) {
  final match = RegExp(
    r'(?:deadline|closing\s*date)\s*[:\-–]*\s*(\d{1,2})(?:st|nd|rd|th)?[\s\-/,]+([a-z]+)[\s\-/,]+(\d{4})',
    caseSensitive: false,
  ).firstMatch(plainText(text));
  if (match == null) return null;
  const months = [
    'january',
    'february',
    'march',
    'april',
    'may',
    'june',
    'july',
    'august',
    'september',
    'october',
    'november',
    'december',
  ];
  final month =
      months.indexWhere(
        (m) =>
            m == match[2]!.toLowerCase() ||
            m.substring(0, 3) == match[2]!.toLowerCase(),
      ) +
      1;
  if (month == 0) return null;
  final day = int.parse(match[1]!), year = int.parse(match[3]!);
  final result = DateTime.utc(year, month, day);
  return result.month == month && result.day == day ? result : null;
}

List<JobPost> parseRest(String body) {
  final json = jsonDecode(body);
  if (json is! List) {
    throw const FormatException('REST response is not a post list');
  }
  final result = <JobPost>[];
  for (final value in json) {
    if (value is! Map<String, dynamic>) continue;
    final title = plainText(
      (value['title'] as Map?)?['rendered']?.toString() ?? '',
    );
    final link = value['link']?.toString();
    if (title.isEmpty || link == null) continue;
    final raw = (value['excerpt'] as Map?)?['rendered']?.toString() ?? '';
    final categories = <String>[];
    final embedded = (value['_embedded'] as Map?)?['wp:term'];
    if (embedded is List) {
      for (final group in embedded.whereType<List>()) {
        for (final term in group.whereType<Map>()) {
          if (term['taxonomy'] == 'category' && term['slug'] is String) {
            categories.add(term['slug'] as String);
          }
        }
      }
    }
    final gmt = value['date_gmt']?.toString();
    result.add(
      JobPost(
        url: normalizeUrl(link),
        title: title,
        excerpt: excerpt(raw),
        deadline: parseDeadline(raw),
        categories: categories,
        sourceId: value['id'] as int?,
        // date_gmt is authoritative; bare WP date uses site settings, not device time.
        postedAt: gmt == null || gmt.isEmpty
            ? null
            : DateTime.tryParse('${gmt}Z'),
      ),
    );
  }
  if (result.isEmpty && json.isNotEmpty) {
    throw const FormatException('No valid REST posts found');
  }
  return result;
}

String categorySlug(String name) => name
    .toLowerCase()
    .trim()
    .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
    .replaceAll(RegExp(r'^-|-$'), '');

List<JobPost> parseFeed(String body) {
  final document = XmlDocument.parse(body);
  if (document.rootElement.name.local != 'rss') {
    throw const FormatException('Not an RSS feed');
  }
  final items = document.findAllElements('item');
  return items
      .map((item) {
        String field(String name) =>
            item.getElement(name)?.innerText.trim() ?? '';
        final raw = field('description');
        DateTime? published;
        try {
          published = DateFormat(
            'EEE, dd MMM yyyy HH:mm:ss',
            'en_US',
          ).parseUtc(field('pubDate').replaceFirst(RegExp(r' [+-]\d{4}$'), ''));
          final offset = RegExp(r' ([+-])(\d{2})(\d{2})$')
              .firstMatch(field('pubDate'));
          if (offset != null) {
            final minutes = int.parse(offset[2]!) * 60 + int.parse(offset[3]!);
            published = published.subtract(
              Duration(minutes: offset[1] == '+' ? minutes : -minutes),
            );
          }
        } catch (_) {
          /* unknown */
        }
        return JobPost(
          url: normalizeUrl(field('link')),
          title: plainText(field('title')),
          excerpt: excerpt(raw),
          deadline: parseDeadline(raw),
          postedAt: published,
          categories: item
              .findElements('category')
              .map((c) => categorySlug(c.innerText))
              .toList(),
        );
      })
      .where((p) => p.title.isNotEmpty)
      .take(20)
      .toList();
}

// CoverNews selectors verified against captured category/home pages. No widgets
// or related-post sections are scanned; the first listing page is the limit.
List<JobPost> parseListing(String body) {
  final document = html.parse(body);
  final posts = <JobPost>[];
  for (final article in document.querySelectorAll(
    '#main article, main article',
  )) {
    final heading = article.querySelector('.article-title a, .entry-title a');
    if (heading == null || heading.attributes['href'] == null) continue;
    final raw =
        article.querySelector('.post-description, .entry-summary')?.innerHtml ??
        '';
    final cats = article
        .querySelectorAll('.cat-links a')
        .map(
          (a) =>
              Uri.tryParse(a.attributes['href'] ?? '')?.pathSegments
                  .where((s) => s.isNotEmpty)
                  .lastOrNull ??
              '',
        )
        .where((c) => c.isNotEmpty)
        .toList();
    final time = article
        .querySelector('time[datetime]')
        ?.attributes['datetime'];
    posts.add(
      JobPost(
        url: normalizeUrl(heading.attributes['href']!),
        title: heading.text.trim(),
        excerpt: excerpt(raw),
        deadline: parseDeadline(raw),
        categories: cats,
        postedAt: time == null ? null : DateTime.tryParse(time),
        sourceId: int.tryParse((article.id).replaceFirst('post-', '')),
      ),
    );
  }
  if (posts.isEmpty) {
    throw const FormatException(
      'No listing posts parsed. The site layout may have changed.',
    );
  }
  return {for (final post in posts) post.url: post}.values.take(20).toList();
}

JobDetail parseDetail(String body) {
  final document = html.parse(body);
  final content = document.querySelector(
    'article .entry-content, .entry-content',
  );
  if (content == null) {
    throw const FormatException('Post content was not found');
  }
  final links = <String, String>{};
  for (final anchor in content.querySelectorAll('a[href]')) {
    final raw = anchor.attributes['href']!;
    final uri = Uri.tryParse(raw);
    if (uri != null &&
        ['https', 'http', 'mailto', 'tel'].contains(uri.scheme)) {
      final text = anchor.text.trim();
      if (uri.host == 'jobseeker.lk' ||
          uri.host.contains('whatsapp') ||
          uri.host.contains('facebook')) {
        continue;
      }
      links[text.isEmpty ? uri.toString() : text] = uri.toString();
    }
  }
  final text = plainText(content.innerHtml);
  for (final match in RegExp(
    r'[\w.+-]+@[\w.-]+\.[A-Za-z]{2,}',
  ).allMatches(text)) {
    links[match[0]!] = 'mailto:${match[0]}';
  }
  for (final match in RegExp(
    r'(?<!\d)(?:\+94[\s-]?|0)(?:\d[\s-]?){8,9}(?!\d)',
  ).allMatches(text)) {
    final number = match[0]!.trim();
    links[number] = 'tel:${number.replaceAll(RegExp(r'[^+\d]'), '')}';
  }
  // Bound the on-demand text cache as well as the network response size.
  return JobDetail(
    text.length > 40000 ? text.substring(0, 40000) : text,
    links,
  );
}
