import 'package:sahayog_mobile/data/datasources/job_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/repositories/job_repository.dart';

class JobRepositoryImpl implements JobRepository {
  JobRepositoryImpl(this._remoteDataSource);

  final JobRemoteDataSource _remoteDataSource;

  @override
  Future<List<Job>> getJobs() => _remoteDataSource.fetchJobs();

  @override
  Future<Job> createJob({
    required String title,
    required String description,
    required String category,
    required String askingPrice,
  }) => _remoteDataSource.createJob(
    title: title,
    description: description,
    category: category,
    askingPrice: askingPrice,
  );
}
