"""Small read-only queries to Launchpad and GitLab for the lab.

usage: api.py series | bug [N] | tasks [N] | messages N COUNT | team NAME | gitlab-mrs TERM | gitlab-issues TERM
"""
import json
import sys
import urllib.parse
import urllib.request

LP = "https://api.launchpad.net/devel"
GL = "https://gitlab.com/api/v4/projects/apparmor%2Fapparmor"


def get(url):
    req = urllib.request.Request(url, headers={"Accept": "application/json", "User-Agent": "apparmor-lab"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


cmd = sys.argv[1]
if cmd == "series":
    for s in get(f"{LP}/ubuntu/series")["entries"][:8]:
        print(s["name"], s["version"], s["status"], s.get("datereleased"))
    cur = get(f"{LP}/ubuntu/current_series")
    print("current_series:", cur["name"], cur["version"], cur["status"])
elif cmd == "bug":
    n = sys.argv[2] if len(sys.argv) > 2 else "2154379"
    b = get(f"{LP}/bugs/{n}")
    for k in ("title", "date_created", "date_last_updated", "tags", "heat", "message_count",
              "users_affected_count", "information_type"):
        print(f"{k}: {b.get(k)}")
elif cmd == "tasks":
    n = sys.argv[2] if len(sys.argv) > 2 else "2154379"
    for t in get(f"{LP}/bugs/{n}/bug_tasks")["entries"]:
        print(t["bug_target_name"], "|", t["status"], "|", t["importance"], "|", t.get("assignee_link"))
elif cmd == "messages":
    n, count = sys.argv[2], int(sys.argv[3])
    msgs = get(f"{LP}/bugs/{n}/messages?ws.size=100")["entries"]
    print("messages:", len(msgs))
    for i, m in enumerate(msgs[-count:], start=len(msgs) - count):
        body = " ".join((m.get("content") or "").split())
        print(f"#{i} {m['date_created'][:10]} {m['owner_link'].rsplit('~', 1)[-1]}: {body[:400]}")
elif cmd == "team":
    t = get(f"{LP}/~{sys.argv[2]}")
    print(t.get("name"), "|", t.get("display_name"), "|", (t.get("description") or "")[:300].replace("\n", " "))
elif cmd in ("gitlab-mrs", "gitlab-issues"):
    kind = "merge_requests" if cmd == "gitlab-mrs" else "issues"
    q = urllib.parse.quote(sys.argv[2])
    for m in get(f"{GL}/{kind}?search={q}&state=all&per_page=30"):
        print(m["iid"], m["state"], m["created_at"][:10], m["title"], m["web_url"])
else:
    sys.exit(f"unknown command {cmd}")
