import 'package:sahayog_mobile/data/datasources/job_lifecycle_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/entities/job_payment.dart';
import 'package:sahayog_mobile/domain/repositories/job_lifecycle_repository.dart';

class JobLifecycleRepositoryImpl implements JobLifecycleRepository {
  JobLifecycleRepositoryImpl(this._remoteDataSource);

  final JobLifecycleRemoteDataSource _remoteDataSource;

  @override
  Future<Job> startWork(String jobId) => _remoteDataSource.startWork(jobId);

  @override
  Future<Job> completeWork(String jobId) => _remoteDataSource.completeWork(jobId);

  @override
  Future<JobPayment> confirmPaymentReceived(String jobId) =>
      _remoteDataSource.confirmPaymentReceived(jobId);

  @override
  Future<JobPayment> confirmJobDone(String jobId) => _remoteDataSource.confirmJobDone(jobId);

  @override
  Future<Job> raiseDispute(String jobId) => _remoteDataSource.raiseDispute(jobId);

  @override
  Future<void> rateProvider(String jobId, int stars) =>
      _remoteDataSource.rateProvider(jobId, stars);

  @override
  Future<JobPayment?> getPayment(String jobId) => _remoteDataSource.fetchPayment(jobId);
}
