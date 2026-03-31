from __future__ import annotations

from datetime import date

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.models import TaskStatus


# ── Shared Validator ─────────────────────────────────────────────


def _validate_due_date(v: str | None) -> str | None:
    if v is None:
        return v
    try:
        date.fromisoformat(v)
    except ValueError:
        raise ValueError("due_date must be a valid date in YYYY-MM-DD format")
    return v


# ── Request Schemas ──────────────────────────────────────────────


class TaskCreate(BaseModel):
    title: str = Field(..., min_length=1, max_length=255)
    description: str | None = None
    due_date: str | None = Field(
        None, pattern=r"^\d{4}-\d{2}-\d{2}$"
    )  # YYYY-MM-DD
    status: TaskStatus = TaskStatus.TODO
    blocked_by_id: int | None = None

    @field_validator("due_date")
    @classmethod
    def check_due_date(cls, v: str | None) -> str | None:
        return _validate_due_date(v)


class TaskUpdate(BaseModel):
    title: str | None = Field(None, min_length=1, max_length=255)
    description: str | None = None
    due_date: str | None = Field(
        None, pattern=r"^\d{4}-\d{2}-\d{2}$"
    )
    status: TaskStatus | None = None
    blocked_by_id: int | None = None

    @field_validator("due_date")
    @classmethod
    def check_due_date(cls, v: str | None) -> str | None:
        return _validate_due_date(v)


# ── Response Schemas ─────────────────────────────────────────────


class TaskBrief(BaseModel):
    """Minimal representation used for nested references (avoids infinite recursion)."""

    model_config = ConfigDict(from_attributes=True)

    id: int
    title: str
    status: TaskStatus


class TaskResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    title: str
    description: str | None
    due_date: str | None
    status: TaskStatus
    blocked_by_id: int | None
    blocker: TaskBrief | None = None
    dependents: list[TaskBrief] = []
