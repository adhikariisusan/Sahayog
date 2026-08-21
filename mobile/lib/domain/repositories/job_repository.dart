import 'package:sahayog_mobile/domain/entities/job.dart';

abstract class JobRepository {
  Future<List<Job>> getJobs();
}
