"""Comprehensive API test suite for Flodo Task Management backend."""
import json
import urllib.request
import urllib.error
import sys

BASE = "http://127.0.0.1:8000"
passed = 0
failed = 0


def req(method, path, body=None):
    data = json.dumps(body).encode() if body else None
    r = urllib.request.Request(
        f"{BASE}{path}",
        data=data,
        method=method,
        headers={"Content-Type": "application/json"} if data else {},
    )
    try:
        with urllib.request.urlopen(r) as resp:
            raw = resp.read().decode()
            return resp.status, json.loads(raw) if raw else None
    except urllib.error.HTTPError as e:
        raw = e.read().decode()
        return e.code, json.loads(raw) if raw else None


def test(name, condition, detail=""):
    global passed, failed
    if condition:
        passed += 1
        print(f"  PASS  {name}")
    else:
        failed += 1
        print(f"  FAIL  {name} — {detail}")


# ─── Clean slate: delete all existing tasks ─────────────────────
status, tasks = req("GET", "/tasks")
if tasks:
    for t in reversed(tasks):
        # Remove blockers first to avoid dependency errors
        if t.get("blocked_by_id"):
            req("PUT", f"/tasks/{t['id']}", {"blocked_by_id": None})
    status, tasks = req("GET", "/tasks")
    for t in reversed(tasks):
        req("DELETE", f"/tasks/{t['id']}")

print("\n=== 1. HEALTH CHECK ===")
s, d = req("GET", "/health")
test("Health endpoint", s == 200 and d.get("status") == "ok", f"got {s}")

print("\n=== 2. CRUD — CREATE ===")
s, task_a = req("POST", "/tasks", {
    "title": "Task A",
    "description": "Build login feature",
    "due_date": "2026-04-15",
    "status": "To-Do",
})
test("Create Task A", s == 201 and task_a["title"] == "Task A", f"status={s}")
a_id = task_a["id"]

s, task_b = req("POST", "/tasks", {
    "title": "Task B",
    "description": "Write unit tests",
    "due_date": "2026-04-20",
    "status": "To-Do",
    "blocked_by_id": a_id,
})
test("Create Task B blocked by A", s == 201 and task_b["blocked_by_id"] == a_id, f"status={s}")
b_id = task_b["id"]

s, task_c = req("POST", "/tasks", {
    "title": "Deploy App",
    "description": "Deploy to production",
    "status": "In Progress",
})
test("Create Task C (no blocker)", s == 201, f"status={s}")
c_id = task_c["id"]

print("\n=== 3. CRUD — READ ===")
s, tasks = req("GET", "/tasks")
test("List all tasks", s == 200 and len(tasks) == 3, f"got {len(tasks) if tasks else 'none'}")

s, single = req("GET", f"/tasks/{a_id}")
test("Read single task", s == 200 and single["title"] == "Task A")

s, _ = req("GET", "/tasks/99999")
test("Read non-existent → 404", s == 404, f"got {s}")

print("\n=== 4. CRUD — UPDATE ===")
s, updated = req("PUT", f"/tasks/{c_id}", {"title": "Deploy App v2", "description": "Deploy v2"})
test("Update task C", s == 200 and updated["title"] == "Deploy App v2", f"status={s}")

s, updated = req("PUT", f"/tasks/{c_id}", {"description": None})
test("Set field to null", s == 200 and updated["description"] is None)

print("\n=== 5. BLOCKED LOGIC ===")
# B is blocked by A (which is To-Do) → B cannot advance
s, d = req("PUT", f"/tasks/{b_id}", {"status": "In Progress"})
test("Blocked task cannot advance to In Progress", s == 409, f"got {s}")

s, d = req("PUT", f"/tasks/{b_id}", {"status": "Done"})
test("Blocked task cannot advance to Done", s == 409, f"got {s}")

# Moving back to To-Do is always allowed
s, d = req("PUT", f"/tasks/{b_id}", {"status": "To-Do"})
test("Blocked task CAN stay/go To-Do", s == 200, f"got {s}")

# Mark A as Done → B should now be unblocked
s, _ = req("PUT", f"/tasks/{a_id}", {"status": "Done"})
test("Mark Task A as Done", s == 200)

s, d = req("PUT", f"/tasks/{b_id}", {"status": "In Progress"})
test("Unblocked B can now advance", s == 200 and d["status"] == "In Progress", f"got {s}")

print("\n=== 6. BLOCKER RELATIONSHIP DATA ===")
s, task_b_data = req("GET", f"/tasks/{b_id}")
test("Task B has blocker data", task_b_data.get("blocker") is not None and task_b_data["blocker"]["id"] == a_id)

s, task_a_data = req("GET", f"/tasks/{a_id}")
test("Task A shows dependents", any(d["id"] == b_id for d in task_a_data.get("dependents", [])))

print("\n=== 7. EDGE CASES ===")
# Self-blocking
s, d = req("PUT", f"/tasks/{a_id}", {"blocked_by_id": a_id})
test("Self-blocking rejected (400)", s == 400, f"got {s}")

# Circular dependency: A blocked by B, but B is already blocked by A
s, _ = req("PUT", f"/tasks/{a_id}", {"status": "Done"})  # ensure A is Done first
s, d = req("PUT", f"/tasks/{a_id}", {"blocked_by_id": b_id})
test("Circular dependency rejected (400)", s == 400, f"got {s}: {d}")

# Delete task with dependents
s, d = req("DELETE", f"/tasks/{a_id}")
test("Cannot delete task with dependents (409)", s == 409, f"got {s}")

print("\n=== 8. CRUD — DELETE ===")
# Remove B's dependency first, then delete A
s, _ = req("PUT", f"/tasks/{b_id}", {"blocked_by_id": None})
test("Remove blocker from B", s == 200)

s, _ = req("DELETE", f"/tasks/{a_id}")
test("Delete Task A (no dependents)", s == 204, f"got {s}")

s, _ = req("GET", f"/tasks/{a_id}")
test("Deleted task → 404", s == 404)

print("\n=== 9. SEARCH ===")
s, results = req("GET", "/tasks?search=Deploy")
test("Search by title 'Deploy'", s == 200 and any("Deploy" in t["title"] for t in results))

s, results = req("GET", "/tasks?search=unit")
test("Search by description 'unit'", s == 200 and any("unit" in (t.get("description") or "") for t in results))

s, results = req("GET", "/tasks?search=zzzznonexistent")
test("Search with no match → empty", s == 200 and len(results) == 0)

print("\n=== 10. FILTER BY STATUS ===")
s, results = req("GET", "/tasks?status=In+Progress")
test("Filter by In Progress", s == 200 and all(t["status"] == "In Progress" for t in results) and len(results) > 0)

s, results = req("GET", "/tasks?status=To-Do")
test("Filter by To-Do", s == 200 and all(t["status"] == "To-Do" for t in results))

s, results = req("GET", "/tasks?status=Done")
test("Filter by Done", s == 200 and all(t["status"] == "Done" for t in results))

print("\n=== 11. VALIDATION ===")
s, d = req("POST", "/tasks", {"title": ""})
test("Empty title rejected", s == 422, f"got {s}")

s, d = req("POST", "/tasks", {"title": "X", "due_date": "2026-02-30"})
test("Invalid date (Feb 30) rejected", s == 422, f"got {s}")

s, d = req("POST", "/tasks", {"title": "X", "due_date": "not-a-date"})
test("Malformed date rejected", s == 422, f"got {s}")

s, d = req("POST", "/tasks", {"title": "X", "blocked_by_id": 99999})
test("Non-existent blocker rejected", s == 400, f"got {s}")

print("\n=== 12. CORS HEADERS ===")
r = urllib.request.Request(f"{BASE}/tasks", method="OPTIONS",
                           headers={"Origin": "http://localhost:3000",
                                    "Access-Control-Request-Method": "GET"})
try:
    with urllib.request.urlopen(r) as resp:
        acao = resp.getheader("access-control-allow-origin")
        test("CORS allow-origin header present", acao is not None, f"header={acao}")
except Exception as e:
    test("CORS preflight", False, str(e))

# ─── Summary ────────────────────────────────────────────────────
total = passed + failed
print(f"\n{'='*50}")
print(f" RESULTS: {passed}/{total} passed, {failed} failed")
print(f"{'='*50}")
sys.exit(0 if failed == 0 else 1)
