import '../models/filter_rules.dart';
import '../models/job_post.dart';

abstract class RelevanceScorer {
  MatchResult score(JobPost post, AppSettings rules, DateTime now);
}

// Optional AI integration seam. No provider, credentials or network calls are
// enabled in the MVP; public text must only leave the device after explicit opt-in.
class LlmScorer implements RelevanceScorer {
  @override
  MatchResult score(JobPost post, AppSettings rules, DateTime now) =>
      throw UnsupportedError('AI filtering is not configured in this version.');
}
