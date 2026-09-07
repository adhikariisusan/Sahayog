import 'package:sahayog_mobile/data/datasources/job_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/entities/job_engagement.dart';
import 'package:sahayog_mobile/domain/repositories/job_repository.dart';

class JobRepositoryImpl implements JobRepository {
  JobRepositoryImpl(this._remoteDataSource);

  final JobRemoteDataSource _remoteDataSource;

  @override
  Future<List<Job>> getJobs({List<String>? categoryIds}) =>
      _remoteDataSource.fetchJobs(categoryIds: categoryIds);

  @override
  Future<Job> getJob(String jobId) => _remoteDataSource.fetchJob(jobId);

  @override
  Future<List<Job>> getMyJobs() => _remoteDataSource.fetchMyJobs();

  @override
  Future<List<JobEngagement>> getMyEngagements() => _remoteDataSource.fetchMyEngagements();

  @override
  Future<Job> publishJob(String jobId) => _remoteDataSource.publishJob(jobId);

  @override
  Future<Job> createJob({
    required String title,
    required String description,
    required String categoryId,
    required String offeredAmount,
    double? latitude,
    double? longitude,
    String? address,
  }) => _remoteDataSource.createJob(
    title: title,
    description: description,
    categoryId: categoryId,
    offeredAmount: offeredAmount,
    latitude: latitude,
    longitude: longitude,
    address: address,
  );
}
