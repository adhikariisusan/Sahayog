from app.models import Job, JobStatus


class ContactNotAvailableError(Exception):
    pass


def get_client_contact_for_provider(job: Job, provider_id: int) -> str:
    """Returns the client's phone number for `job`, or raises if the
    caller isn't entitled to it yet.

    Entitlement requires ALL of:
      1. `provider_id` is the job's accepted provider (not just any bidder)
      2. the job has reached COMPLETED

    This is the only path that ever returns a phone number — it is never
    included in /users/me, /jobs, or /jobs/{id}/bids payloads.
    """
    if job.accepted_bid is None or job.accepted_bid.provider_id != provider_id:
        raise ContactNotAvailableError("You are not the accepted provider for this job")
    if job.status != JobStatus.COMPLETED:
        raise ContactNotAvailableError("Contact information is available after job completion")
    return job.client.phone_number
