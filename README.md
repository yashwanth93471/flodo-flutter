# Flodo — Task Management App

A production-quality task management application built with **Flutter** and **FastAPI**, featuring task dependencies, real-time search with highlighted results, draft persistence, and a polished Material 3 interface.

---

## Project Overview

Flodo is a full-stack task manager designed with clean architecture and modular code. It demonstrates modern mobile app development patterns including:

- Layered backend with validation and business logic separation
- Provider-based state management with granular rebuilds
- Optimistic UX patterns — loading skeletons, debounced search, draft auto-save
- Task dependency system with circular dependency detection

---

## Tech Stack

### Backend

| Technology | Version | Purpose |
|---|---|---|
| **FastAPI** | 0.115.12 | REST API framework |
| **SQLAlchemy** | 2.0.41 | ORM with async support |
| **SQLite** | — | Embedded database |
| **Pydantic** | 2.12.5 | Request/response validation |
| **Uvicorn** | 0.34.3 | ASGI server |

### Frontend

| Technology | Version | Purpose |
|---|---|---|
| **Flutter** | 3.2+ | Cross-platform UI framework |
| **Provider** | 6.1.2 | State management |
| **http** | 1.2.1 | HTTP client |
| **shared_preferences** | 2.2.3 | Local draft persistence |

---

## Features

### Core
- **Task CRUD** — Create, read, update, and delete tasks
- **Task Dependencies** — Block tasks by other tasks (`blocked_by`)
- **Status Workflow** — To-Do → In Progress → Done with enforcement rules
- **Search & Filter** — Real-time search with 300ms debounce + status filter

### Backend Robustness
- **Circular Dependency Detection** — Human-readable chain paths (e.g. `Task 3 → Task 1 → Task 2 → Task 3`)
- **Status Transition Validation** — Cannot advance if blocker is not Done
- **Deletion Protection** — Cannot delete tasks that have dependents
- **2-Second Simulated Delay** — On create/update to showcase loading states

### UX Polish
- **Search Highlight** — Matching text highlighted in task titles
- **Draft Auto-Save** — Form data persisted to local storage on every keystroke
- **Loading Skeleton** — Animated shimmer placeholders during initial load
- **Duplicate Submission Prevention** — Button disabled + `AbsorbPointer` during API calls
- **Stateful Delete Dialog** — Spinner inside dialog, cancel/dismiss blocked during deletion
- **Smooth Page Transitions** — Cupertino-style slide transitions
- **Context-Aware Empty States** — Different messaging for "no tasks" vs "no search results"
- **Pull-to-Refresh** — Swipe down to reload task list

---

## Project Structure

```
Flodo Flutter/
├── backend/
│   ├── requirements.txt
│   └── app/
│       ├── __init__.py
│       ├── database.py          # SQLite connection + session management
│       ├── models.py            # SQLAlchemy Task model with self-referencing FK
│       ├── schemas.py           # Pydantic request/response schemas
│       ├── crud.py              # Business logic, validation, dependency checks
│       └── main.py              # FastAPI app + route definitions
│
└── frontend/
    ├── pubspec.yaml
    └── lib/
        ├── main.dart            # App entry point + Material 3 theme
        ├── models/
        │   └── task.dart        # Dart model with fromJson/toJson/copyWith
        ├── providers/
        │   └── task_provider.dart   # ChangeNotifier with CRUD + filters
        ├── services/
        │   ├── api_service.dart     # HTTP client for FastAPI backend
        │   ├── api_exception.dart   # Typed API exception
        │   └── draft_service.dart   # SharedPreferences draft persistence
        ├── screens/
        │   ├── task_list_screen.dart # Main screen with search, filter, list
        │   └── task_form_screen.dart # Create/edit form with draft restore
        └── widgets/
            └── task_card.dart       # Task card with status dot, metadata pills
```

---

## API Endpoints

| Method | Endpoint | Description |
|---|---|---|
| `GET` | `/health` | Health check |
| `POST` | `/tasks` | Create a task (201) |
| `GET` | `/tasks` | List tasks (`?status=`, `?search=`) |
| `GET` | `/tasks/{id}` | Get a single task |
| `PUT` | `/tasks/{id}` | Update a task |
| `DELETE` | `/tasks/{id}` | Delete a task (204) |

---

## Setup Instructions

### Prerequisites

- **Python 3.10+**
- **Flutter SDK 3.2+**
- **Android Emulator** or physical device

### Backend

```bash
# Navigate to backend directory
cd backend

# Create a virtual environment
python -m venv venv

# Activate it
# Windows:
venv\Scripts\activate
# macOS/Linux:
source venv/bin/activate

# Install dependencies
pip install -r requirements.txt
```

### Frontend

```bash
# Navigate to frontend directory
cd frontend

# Generate platform directories (required on first clone)
flutter create --project-name flodo .

# Get Flutter dependencies
flutter pub get
```

---

## How to Run

### 1. Start the Backend

```bash
cd backend
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

The API will be available at `http://localhost:8000`. Interactive docs at `http://localhost:8000/docs`.

### 2. Start the Frontend

```bash
cd frontend

# Run on a connected device or emulator
flutter run
```

> **Note:** The Flutter app connects to `http://10.0.2.2:8000` by default (Android emulator's alias for host `localhost`). If running on a physical device, update the base URL in `lib/services/api_service.dart`.

---

## Architecture Decisions

| Decision | Rationale |
|---|---|
| **Provider + Selector** | Granular rebuilds — only widgets that depend on changed state re-render |
| **Listener pattern for Snackbars** | Side-effects like Snackbar should not be inside `build()` |
| **Full `fetchTasks()` after mutations** | Ensures consistent blocker/dependent data instead of local list manipulation |
| **Timer-based debounce** | No external dependency; 300ms delay prevents excessive API calls during typing |
| **Draft via SharedPreferences** | Simple, reliable local persistence for form data between sessions |
| **Self-referencing FK on Task** | Clean `blocked_by_id` column enables dependency chains without a join table |

---

## AI Usage Report


| # | Prompt Summary | What Was Built |
|---|---|---|
| 1 | _Define project scope and architecture_ | Established requirements: Flutter + FastAPI, clean architecture, task dependencies, search/filter, draft persistence, 2s delay, duplicate submission prevention |
| 2 | _Create backend foundation_ | `database.py`, `models.py`, `schemas.py`, `main.py` — SQLite connection, Task model with self-referencing FK, Pydantic schemas |
| 3 | _Implement CRUD operations_ | `crud.py` with create/update/delete/get, API routes, 2-second async delay, basic `blocked_by` validation |
| 4 | _Improve backend robustness_ | Circular dependency detection with chain paths, status transition validation, deletion protection, meaningful HTTP error codes |
