import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/domain/models/filter_rules.dart';
import 'package:jobseeker_alert/domain/models/job_post.dart';
import 'package:jobseeker_alert/domain/filter/keyword_scorer.dart';
import 'package:jobseeker_alert/domain/filter/check_schedule.dart';

void main() {
  final scorer = KeywordScorer();
  final monday = DateTime.utc(2026, 12, 7, 5); // Monday 10:30 in Colombo.
  const base = AppSettings(
    include: ['intern'],
    exclude: [],
    categories: ['it-jobs', 'internship'],
    categoryMode: MatchMode.all,
    technologies: ['flutter'],
  );
  JobPost post(
    String title, {
    String text = '',
    List<String> categories = const ['it-jobs', 'internship'],
  }) => JobPost(
    url: 'https://jobseeker.lk/test/',
    title: title,
    excerpt: text,
    categories: categories,
  );
  test('category, roles and technology blocks combine with AND', () {
    expect(scorer.score(post('Flutter intern'), base, monday).accepted, true);
    expect(scorer.score(post('React intern'), base, monday).accepted, false);
    expect(
      scorer.score(post('Flutter senior engineer'), base, monday).accepted,
      false,
    );
    expect(
      scorer
          .score(post('Flutter intern', categories: ['it-jobs']), base, monday)
          .accepted,
      false,
    );
    expect(
      scorer
          .score(
            post('Flutter intern', categories: ['internship']),
            base.copyWith(categoryMode: MatchMode.any),
            monday,
          )
          .accepted,
      true,
    );
  });
  test('technology AND requires groups but only one alias per group', () {
    final all = base.copyWith(
      technologies: ['flutter', 'react'],
      technologyMode: MatchMode.all,
    );
    expect(
      scorer.score(post('Dart intern', text: 'React.js'), all, monday).accepted,
      true,
    );
    expect(scorer.score(post('Dart intern'), all, monday).accepted, false);
    expect(
      scorer
          .score(
            post('ReactJS intern'),
            all.copyWith(technologyMode: MatchMode.any),
            monday,
          )
          .accepted,
      true,
    );
  });
  test('role AND and exclusions cannot be bypassed by technology score', () {
    final all = base.copyWith(
      include: ['intern', 'engineer'],
      keywordMode: MatchMode.all,
    );
    expect(
      scorer.score(post('Flutter trainee engineer'), all, monday).accepted,
      true,
    );
    expect(scorer.score(post('Flutter intern'), all, monday).accepted, false);
    expect(
      scorer
          .score(
            post('Senior Flutter intern engineer'),
            all.copyWith(exclude: ['senior']),
            monday,
          )
          .accepted,
      false,
    );
  });
  test(
    'technology aliases score once and repeated keyword/group is not doubled',
    () {
      expect(scorer.score(post('Flutter Dart intern'), base, monday).score, 6);
      expect(
        scorer
            .score(
              post('Flutter Dart'),
              base.copyWith(include: ['flutter']),
              monday,
            )
            .score,
        3,
      );
    },
  );
  test(
    'technology-only and custom groups work; no criteria accepts nothing',
    () {
      expect(
        scorer
            .score(post('Dart developer'), base.copyWith(include: []), monday)
            .accepted,
        true,
      );
      expect(
        scorer
            .score(
              post('Rustlang developer'),
              base.copyWith(
                include: [],
                technologies: ['rust'],
                aliases: {
                  'rust': ['rust', 'rustlang'],
                },
              ),
              monday,
            )
            .accepted,
        true,
      );
      expect(
        scorer
            .score(
              post('Anything'),
              base.copyWith(include: [], technologies: []),
              monday,
            )
            .accepted,
        false,
      );
    },
  );
  test('custom intervals and combinations round trip through preferences', () {
    final settings = base.copyWith(
      interval: 23,
      activeDays: [1, 3, 5],
      activeHoursEnabled: true,
      activeStart: 600,
      activeEnd: 1200,
      quietEnabled: true,
      technologyMode: MatchMode.all,
    );
    final restored = AppSettings.fromJson(settings.toJson());
    expect(restored.toJson(), settings.toJson());
    expect(restored.interval, 23);
  });
  test('legacy preferences keep old OR behavior and all-day scheduling', () {
    final old = AppSettings.fromJson({
      'include': ['flutter'],
      'categories': ['it-jobs'],
      'interval': 30,
      'aliases': {
        'flutter': ['flutter', 'dart'],
      },
    });
    expect(old.categoryMode, MatchMode.any);
    expect(old.keywordMode, MatchMode.any);
    expect(old.technologies, isEmpty);
    expect(old.activeDays, [1, 2, 3, 4, 5, 6, 7]);
    expect(old.activeHoursEnabled, false);
    expect(old.aliases['flutter'], ['flutter', 'dart']);
    expect(AppSettings.fromJson({'interval': 2}).interval, 15);
    expect(AppSettings.fromJson({'interval': 800}).interval, 240);
  });
  test('active days and window use Colombo time with exclusive end', () {
    final settings = base.copyWith(
      activeDays: [1],
      activeHoursEnabled: true,
      activeStart: 600,
      activeEnd: 720,
    );
    expect(isCheckAllowed(settings, monday), true);
    expect(isCheckAllowed(settings, DateTime.utc(2026, 12, 7, 6, 30)), false);
    expect(isCheckAllowed(settings, DateTime.utc(2026, 12, 8, 5)), false);
  });
  test('overnight window belongs to its starting day', () {
    final settings = base.copyWith(
      activeDays: [1],
      activeHoursEnabled: true,
      activeStart: 22 * 60,
      activeEnd: 6 * 60,
    );
    expect(isCheckAllowed(settings, DateTime.utc(2026, 12, 7, 17)), true);
    expect(isCheckAllowed(settings, DateTime.utc(2026, 12, 7, 20)), true);
    expect(isCheckAllowed(settings, DateTime.utc(2026, 12, 6, 20)), false);
    expect(isCheckAllowed(settings, DateTime.utc(2026, 12, 8, 0, 30)), false);
  });
}
