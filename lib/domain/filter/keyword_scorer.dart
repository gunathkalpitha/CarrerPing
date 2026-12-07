import '../../core/clock.dart';
import '../models/filter_rules.dart';
import '../models/job_post.dart';
import '../models/technology_catalog.dart';
import 'relevance_scorer.dart';

String normalizeText(String text) => text
    .toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}+#]+', unicode: true), ' ')
    .trim();

bool containsTerm(String text, String term) {
  final normalized = normalizeText(term);
  if (normalized.isEmpty) return false;
  return RegExp(
    '(?<![\\p{L}\\p{M}\\p{N}+#])${RegExp.escape(normalized)}(?![\\p{L}\\p{M}\\p{N}+#])',
    unicode: true,
  ).hasMatch(normalizeText(text));
}

class KeywordScorer implements RelevanceScorer {
  @override
  MatchResult score(JobPost post, AppSettings rules, DateTime now) {
    if (post.deadline != null && post.deadline!.isBefore(colomboDay(now))) {
      return const MatchResult(false, 0, [], 'Deadline has passed');
    }
    if (rules.categories.isNotEmpty &&
        !(rules.categoryMode == MatchMode.all
            ? rules.categories.every(post.categories.contains)
            : rules.categories.any(post.categories.contains))) {
      return MatchResult(
        false,
        0,
        [],
        rules.categoryMode == MatchMode.all
            ? 'Needs every selected category'
            : 'Category not selected',
      );
    }
    final text = '${post.title} ${post.excerpt}';
    for (final excluded in rules.exclude) {
      final terms = rules.aliases[excluded.toLowerCase()] ?? [excluded];
      if (terms.any((term) => containsTerm(text, term))) {
        return MatchResult(false, 0, [], 'Excluded: $excluded');
      }
    }
    var score = 0;
    final matched = <String>[];
    var matchedKeywords = 0;
    for (final term in rules.include.toSet()) {
      final group = rules.aliases[term.toLowerCase()] ?? [term];
      // Score each include group once, with title taking priority.
      final points = group.any((t) => containsTerm(post.title, t))
          ? 3
          : group.any((t) => containsTerm(post.excerpt, t))
          ? 1
          : 0;
      if (points > 0) {
        score += points;
        matched.add(term);
        matchedKeywords++;
      }
    }
    if (rules.include.isNotEmpty &&
        (rules.keywordMode == MatchMode.all
            ? matchedKeywords != rules.include.toSet().length
            : matchedKeywords == 0)) {
      return MatchResult(
        false,
        score,
        matched,
        rules.keywordMode == MatchMode.all
            ? 'Needs every role / keyword'
            : 'No role or keyword matched',
      );
    }
    var matchedTechnologies = 0;
    for (final id in rules.technologies.toSet()) {
      final group = technologyTerms(id, rules.aliases);
      final points = group.any((t) => containsTerm(post.title, t))
          ? 3
          : group.any((t) => containsTerm(post.excerpt, t))
          ? 1
          : 0;
      if (points > 0) {
        matchedTechnologies++;
        if (!rules.include.any(
          (term) => term.toLowerCase() == id.toLowerCase(),
        )) {
          score += points;
          matched.add(technologyLabel(id));
        }
      }
    }
    if (rules.technologies.isNotEmpty &&
        (rules.technologyMode == MatchMode.all
            ? matchedTechnologies != rules.technologies.toSet().length
            : matchedTechnologies == 0)) {
      return MatchResult(
        false,
        score,
        matched,
        rules.technologyMode == MatchMode.all
            ? 'Needs every selected technology group'
            : 'No selected technology matched',
      );
    }
    if (rules.include.isEmpty && rules.technologies.isEmpty) {
      return const MatchResult(
        false,
        0,
        [],
        'Choose a role, keyword or technology',
      );
    }
    return MatchResult(
      score >= rules.threshold,
      score,
      matched,
      score >= rules.threshold ? 'Keyword match' : 'Below score threshold',
    );
  }
}

bool isQuiet(AppSettings settings, DateTime now) {
  if (!settings.quietEnabled || settings.quietStart == settings.quietEnd) {
    return false;
  }
  final local = colombo(now);
  final minute = local.hour * 60 + local.minute;
  return settings.quietStart < settings.quietEnd
      ? minute >= settings.quietStart && minute < settings.quietEnd
      : minute >= settings.quietStart || minute < settings.quietEnd;
}
