class JobAlert {
  const JobAlert({
    required this.jobId,
    required this.title,
    required this.excerpt,
    required this.url,
    required this.createdAt,
    required this.isRead,
    this.deadline,
  });
  final int jobId;
  final String title, excerpt, url;
  final DateTime createdAt;
  final DateTime? deadline;
  final bool isRead;
}
