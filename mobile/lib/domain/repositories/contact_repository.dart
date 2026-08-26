/// The client's phone number for a job — only ever returned by the backend
/// once that job is COMPLETED and only to its accepted provider. See
/// GET /jobs/{id}/contact and app/services/contact_service.py.
abstract class ContactRepository {
  Future<String> getContact(String jobId);
}
