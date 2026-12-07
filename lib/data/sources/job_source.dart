import '../../domain/models/job_post.dart';

abstract class JobSource {
  String get name;
  Future<List<JobPost>> fetchLatest({
    List<String> categorySlugs = const ['it-jobs'],
  });
  Future<void> commit();
  Future<JobDetail> fetchDetail(JobPost post);
}
