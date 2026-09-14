import 'package:sahayog_mobile/data/datasources/admin_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/disputed_job.dart';
import 'package:sahayog_mobile/domain/repositories/admin_repository.dart';

class AdminRepositoryImpl implements AdminRepository {
  AdminRepositoryImpl(this._remoteDataSource);

  final AdminRemoteDataSource _remoteDataSource;

  @override
  Future<List<DisputedJob>> fetchDisputedJobs() => _remoteDataSource.fetchDisputedJobs();

  @override
  Future<void> resolveDispute(String jobId, {required String outcome, required String note}) =>
      _remoteDataSource.resolveDispute(jobId, outcome: outcome, note: note);
}
