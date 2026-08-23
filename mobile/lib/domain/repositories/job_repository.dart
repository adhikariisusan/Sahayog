import 'package:sahayog_mobile/domain/entities/job.dart';

abstract class JobRepository {
  Future<List<Job>> getJobs();

  Future<Job> createJob({
    required String title,
    required String description,
    required String category,
    required String askingPrice,
  });
}
