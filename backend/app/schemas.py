from pydantic import BaseModel, ConfigDict

from app.models import JobStatus


class JobRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    title: str
    description: str
    status: JobStatus
