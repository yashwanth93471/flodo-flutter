import asyncio

from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from app.models import Task, TaskStatus
from app.schemas import TaskCreate, TaskUpdate

SIMULATED_DELAY_SECONDS = 2


# ── Helpers ──────────────────────────────────────────────────────


def _get_task_or_404(db: Session, task_id: int) -> Task:
    """Return a task by ID or raise 404."""
    task = db.get(Task, task_id)
    if task is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Task with id {task_id} not found",
        )
    return task


def _build_dependency_chain(db: Session, start_id: int) -> list[int]:
    """Return the blocker chain starting from *start_id* (inclusive)."""
    chain: list[int] = []
    visited: set[int] = set()
    current_id: int | None = start_id

    while current_id is not None and current_id not in visited:
        chain.append(current_id)
        visited.add(current_id)
        blocker = db.get(Task, current_id)
        current_id = blocker.blocked_by_id if blocker else None

    return chain


def _check_circular_dependency(db: Session, task_id: int, blocked_by_id: int) -> None:
    """Walk the blocker chain from *blocked_by_id*.

    If *task_id* is found in the chain, raise with a human-readable cycle path.
    """
    chain: list[int] = [task_id]
    visited: set[int] = set()
    current_id: int | None = blocked_by_id

    while current_id is not None:
        chain.append(current_id)
        if current_id == task_id:
            # Format: Task 3 → Task 1 → Task 2 → Task 3
            path = " → ".join(f"Task {tid}" for tid in chain)
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Circular dependency detected: {path}",
            )
        if current_id in visited:
            break
        visited.add(current_id)
        blocker = db.get(Task, current_id)
        current_id = blocker.blocked_by_id if blocker else None


def _validate_blocked_by(db: Session, blocked_by_id: int | None, task_id: int | None = None) -> None:
    """Validate the blocked_by_id field.

    Rules enforced:
      1. The referenced blocker task must exist.
      2. A task cannot block itself.
      3. No circular dependency chains.
    """
    if blocked_by_id is None:
        return

    # Rule 1 – blocker must exist
    blocker = db.get(Task, blocked_by_id)
    if blocker is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Blocker task with id {blocked_by_id} does not exist",
        )

    # Rule 2 – cannot block itself
    if task_id is not None and blocked_by_id == task_id:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="A task cannot block itself",
        )

    # Rule 3 – no circular dependency
    if task_id is not None:
        _check_circular_dependency(db, task_id, blocked_by_id)


def _validate_status_transition(db: Session, task: Task, new_status: TaskStatus) -> None:
    """Prevent advancing a task whose blocker is not yet Done.

    A task that is blocked by an incomplete task cannot move to
    'In Progress' or 'Done'.
    """
    if new_status == TaskStatus.TODO:
        return  # moving back to To-Do is always allowed

    if task.blocked_by_id is None:
        return  # no blocker — no restriction

    blocker = db.get(Task, task.blocked_by_id)
    if blocker is None:
        return  # orphaned FK (shouldn't happen but safe-guard)

    if blocker.status != TaskStatus.DONE:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=(
                f"Cannot set status to '{new_status.value}' because this task "
                f"is blocked by Task {blocker.id} ('{blocker.title}') which is "
                f"currently '{blocker.status.value}'. The blocker must be 'Done' first."
            ),
        )


def _validate_deletion(db: Session, task: Task) -> None:
    """Prevent deleting a task that other tasks depend on."""
    if not task.dependents:
        return

    dependent_ids = [f"Task {d.id} ('{d.title}')" for d in task.dependents]
    raise HTTPException(
        status_code=status.HTTP_409_CONFLICT,
        detail=(
            f"Cannot delete Task {task.id} ('{task.title}') because the following "
            f"tasks depend on it: {', '.join(dependent_ids)}. "
            f"Remove the dependency first or delete the dependent tasks."
        ),
    )


# ── CRUD Operations ──────────────────────────────────────────────


async def create_task(db: Session, payload: TaskCreate) -> Task:
    _validate_blocked_by(db, payload.blocked_by_id)

    # If creating a task that is already blocked, only allow To-Do status
    if payload.blocked_by_id is not None and payload.status != TaskStatus.TODO:
        blocker = db.get(Task, payload.blocked_by_id)
        if blocker and blocker.status != TaskStatus.DONE:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=(
                    f"Cannot create task with status '{payload.status.value}' because "
                    f"its blocker Task {blocker.id} ('{blocker.title}') is not yet 'Done'."
                ),
            )

    task = Task(
        title=payload.title,
        description=payload.description,
        due_date=payload.due_date,
        status=payload.status,
        blocked_by_id=payload.blocked_by_id,
    )
    db.add(task)
    db.commit()
    db.refresh(task)

    await asyncio.sleep(SIMULATED_DELAY_SECONDS)
    return task


def get_tasks(
    db: Session,
    *,
    status_filter: TaskStatus | None = None,
    search: str | None = None,
) -> list[Task]:
    query = db.query(Task)

    if status_filter is not None:
        query = query.filter(Task.status == status_filter)

    if search:
        escaped = search.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")
        pattern = f"%{escaped}%"
        query = query.filter(
            Task.title.ilike(pattern, escape="\\")
            | Task.description.ilike(pattern, escape="\\")
        )

    return query.order_by(Task.id).all()


def get_task(db: Session, task_id: int) -> Task:
    return _get_task_or_404(db, task_id)


async def update_task(db: Session, task_id: int, payload: TaskUpdate) -> Task:
    task = _get_task_or_404(db, task_id)

    update_data = payload.model_dump(exclude_unset=True)

    # Validate blocked_by if changing dependency
    if "blocked_by_id" in update_data:
        _validate_blocked_by(db, update_data["blocked_by_id"], task_id)

    # Validate status transition against blocker state
    if "status" in update_data:
        # Use the new blocked_by_id if it's being changed in the same request,
        # otherwise use the task's current one.
        effective_blocked_by = update_data.get("blocked_by_id", task.blocked_by_id)
        preview = Task(
            id=task.id,
            blocked_by_id=effective_blocked_by,
            title=task.title,
            status=task.status,
        )
        _validate_status_transition(db, preview, update_data["status"])

    for field, value in update_data.items():
        setattr(task, field, value)

    db.commit()
    db.refresh(task)

    await asyncio.sleep(SIMULATED_DELAY_SECONDS)
    return task


def delete_task(db: Session, task_id: int) -> None:
    task = _get_task_or_404(db, task_id)
    _validate_deletion(db, task)
    db.delete(task)
    db.commit()
