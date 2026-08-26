import 'package:sahayog_mobile/data/datasources/contact_remote_data_source.dart';
import 'package:sahayog_mobile/domain/repositories/contact_repository.dart';

class ContactRepositoryImpl implements ContactRepository {
  ContactRepositoryImpl(this._remoteDataSource);

  final ContactRemoteDataSource _remoteDataSource;

  @override
  Future<String> getContact(String jobId) => _remoteDataSource.fetchContact(jobId);
}
