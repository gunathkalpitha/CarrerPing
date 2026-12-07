class JobPost {
  const JobPost({
    required this.url,
    required this.title,
    required this.excerpt,
    this.categories = const [],
    this.postedAt,
    this.deadline,
    this.sourceId,
  });
  final String url, title, excerpt;
  final List<String> categories;
  final DateTime? postedAt;
  // Calendar date in Sri Lanka, represented at UTC midnight, not an instant.
  final DateTime? deadline;
  final int? sourceId;
}

class JobDetail {
  const JobDetail(this.body, this.links);
  final String body;
  final Map<String, String> links;
}

class MatchResult {
  const MatchResult(this.accepted, this.score, this.terms, this.reason);
  final bool accepted;
  final int score;
  final List<String> terms;
  final String reason;
}
