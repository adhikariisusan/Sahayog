from app.models import Job, JobStatus


class ContactNotAvailableError(Exception):
    pass


def get_client_contact_for_provider(job: Job, provider_id: int) -> str:
    """Returns the client's phone number for `job`, or raises if the
    caller isn't entitled to it yet.

    Entitlement requires ALL of:
      1. `provider_id` is the job's accepted provider (not just any bidder)
      2. the work is finished — the job has reached COMPLETED (work done,
         payment outstanding) or CLOSED (paid and closed)

    This is the only path that ever returns a phone number to someone OTHER
    than its owner — GET /users/me returns the caller's own number, but it
    is never included in ParticipantRead, /jobs, or /jobs/{id}/bids.
    """
    if job.accepted_bid is None or job.accepted_bid.provider_id != provider_id:
        raise ContactNotAvailableError("You are not the accepted provider for this job")
    if job.status not in (JobStatus.COMPLETED, JobStatus.CLOSED):
        raise ContactNotAvailableError("Contact information is available after the work is completed")
    return job.client.phone_number
