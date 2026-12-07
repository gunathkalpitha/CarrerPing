import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/core/clock.dart';
import 'package:jobseeker_alert/domain/filter/keyword_scorer.dart';
import 'package:jobseeker_alert/domain/models/filter_rules.dart';
import 'package:jobseeker_alert/domain/models/job_post.dart';

void main() {
  final scorer = KeywordScorer();
  final now = DateTime.utc(2026, 12, 6, 20); // Dec 7 in Sri Lanka.
  const rules = AppSettings(include: ['java'], exclude: [], categories: []);
  JobPost post(
    String title, {
    String text = '',
    DateTime? deadline,
    List<String> categories = const [],
  }) => JobPost(
    url: 'https://jobseeker.lk/job/',
    title: title,
    excerpt: text,
    deadline: deadline,
    categories: categories,
  );
  test('whole words do not match JavaScript', () {
    expect(
      scorer.score(post('JavaScript engineer'), rules, now).accepted,
      false,
    );
    expect(scorer.score(post('JAVA engineer'), rules, now).accepted, true);
  });
  test('title priority scores a group only once', () {
    final result = scorer.score(
      post('Java engineer', text: 'Java skills'),
      rules,
      now,
    );
    expect(result.score, 3);
    expect(result.terms, ['java']);
  });
  test('excerpt-only match is below default threshold', () {
    expect(
      scorer.score(post('Developer', text: 'Java skills'), rules, now).score,
      1,
    );
    expect(
      scorer.score(post('Developer', text: 'Java skills'), rules, now).accepted,
      false,
    );
  });
  test('scores add across groups', () {
    final r = rules.copyWith(include: ['java', 'flutter']);
    expect(
      scorer.score(post('Java engineer', text: 'Dart skills'), r, now).score,
      4,
    );
  });
  test('aliases and punctuation', () {
    final r = rules.copyWith(include: ['react']);
    for (final title in [
      'React.js developer',
      'ReactJS developer',
      'React developer',
    ]) {
      expect(scorer.score(post(title), r, now).accepted, true, reason: title);
    }
    expect(scorer.score(post('Reactive developer'), r, now).accepted, false);
  });
  test('exclusion overrides inclusion and uses aliases', () {
    final r = rules.copyWith(exclude: ['intern']);
    expect(scorer.score(post('Java trainee'), r, now).accepted, false);
  });
  test('categories use OR; empty selection means all', () {
    final r = rules.copyWith(categories: ['it-jobs', 'internship']);
    expect(
      scorer
          .score(post('Java developer', categories: ['internship']), r, now)
          .accepted,
      true,
    );
    expect(
      scorer
          .score(post('Java developer', categories: ['teacher']), r, now)
          .accepted,
      false,
    );
    expect(scorer.score(post('Java developer'), rules, now).accepted, true);
  });
  test('deadline uses Colombo date and includes the whole closing day', () {
    expect(colomboDay(now), DateTime.utc(2026, 12, 7));
    expect(
      scorer
          .score(
            post('Java engineer', deadline: DateTime.utc(2026, 12, 6)),
            rules,
            now,
          )
          .accepted,
      false,
    );
    expect(
      scorer
          .score(
            post('Java engineer', deadline: DateTime.utc(2026, 12, 7)),
            rules,
            now,
          )
          .accepted,
      true,
    );
    expect(scorer.score(post('Java engineer'), rules, now).accepted, true);
  });
  test('Sinhala and Tamil combining marks stay inside words', () {
    expect(containsTerm('අපට ගුරුවරයා අවශ්‍යයි', 'ගුරුවරයා'), true);
    expect(containsTerm('தமிழ் ஆசிரியர் தேவை', 'ஆசிரியர்'), true);
    expect(containsTerm('தமிழ் ஆசிரியர்கள்', 'ஆசிரியர்'), false);
  });
  test('C++ and C# are distinct from C', () {
    expect(containsTerm('C++ developer', 'C++'), true);
    expect(containsTerm('C# developer', 'C'), false);
  });
  test('overnight quiet hours respect Colombo time and end boundary', () {
    final r = rules.copyWith(
      quietEnabled: true,
      quietStart: 22 * 60,
      quietEnd: 6 * 60,
    );
    expect(isQuiet(r, DateTime.utc(2026, 12, 6, 17)), true);
    expect(isQuiet(r, DateTime.utc(2026, 12, 7, 0, 29)), true);
    expect(isQuiet(r, DateTime.utc(2026, 12, 7, 0, 30)), false);
    expect(isQuiet(r.copyWith(quietStart: 360), now), false);
  });
  test('daytime quiet hours', () {
    final r = rules.copyWith(
      quietEnabled: true,
      quietStart: 600,
      quietEnd: 720,
    );
    expect(isQuiet(r, DateTime.utc(2026, 12, 6, 5)), true);
    expect(isQuiet(r, DateTime.utc(2026, 12, 6, 7)), false);
  });
}
