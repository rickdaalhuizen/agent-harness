import argparse
import html
import json
import re
import subprocess
import sys
import urllib.error
import urllib.request
from collections import defaultdict
from dataclasses import dataclass, field
from datetime import date, datetime, time, timedelta, timezone
from functools import cache, cached_property
from itertools import count
from pathlib import Path
from zoneinfo import ZoneInfo

TZ = ZoneInfo("Europe/Brussels")
SESSION_GAP = timedelta(minutes=20)
SESSION_PAD = timedelta(minutes=5)
COMMIT_PAD = timedelta(minutes=15)
TAG = "auto"
API = "https://api.clockify.me/api/v1"
KEYCHAIN_SERVICE = "clockify-api-key"
CALENDAR_TOOL = "mcp__claude_ai_Google_Calendar__list_events"
NO_CALENDAR ="no calendar in the evidence: excluded events are not checked, tell the user"

WORK_DIRS = [Path("~/Code/Flux").expanduser()]
CLAUDE_PROJECTS = Path("~/.claude/projects").expanduser()
WORKING_POLICIES = {"03 - work from home"}
WINDOW = (time(9), time(19))
WEEK_MAX = 38
DAY_MIN = 6


@dataclass
class Record:
    id: str
    source: str
    start: datetime
    end: datetime
    repo: str = ""
    title: str = ""
    detail: str = ""
    excluded: bool = False
    blocks: list = field(default_factory=list)


def hours(start, end):
    return (end - start).total_seconds() / 3600


def parse(stamp):
    return datetime.fromisoformat(stamp).astimezone(TZ)


def at(day, hhmm):
    return datetime.combine(day, time.fromisoformat(hhmm), TZ)


def midnight(day):
    return datetime.combine(day, time.min, TZ)


def utc_z(dt):
    return dt.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def monday(day):
    return day - timedelta(days=day.weekday())


def week_key(day):
    year, week, _ = day.isocalendar()
    return f"{year}-W{week:02d}"


def span(first, last):
    return [first + timedelta(days=i) for i in range((last - first).days + 1)]


def dump(data):
    return json.dumps(data, indent=2, ensure_ascii=False, default=str)


def merge(intervals, tolerance=timedelta(0)):
    out = []
    for a, b in sorted(intervals):
        if out and a <= out[-1][1] + tolerance:
            out[-1] = (out[-1][0], max(out[-1][1], b))
        else:
            out.append((a, b))
    return out


def to_blocks(stamps):
    blocks = []
    for stamp in sorted(stamps):
        if blocks and stamp - blocks[-1][1] <= SESSION_GAP:
            blocks[-1][1] = stamp
        else:
            blocks.append([stamp, stamp])
    return [(a, b) for a, b in blocks]


def read_transcript(path):
    stamps, cwd = [], None
    for line in path.read_text().splitlines():
        try:
            event = json.loads(line)
        except ValueError:
            continue
        cwd = cwd or event.get("cwd")
        if event.get("type") in ("user", "assistant") and event.get("timestamp"):
            stamps.append(parse(event["timestamp"]))
    return stamps, cwd


@cache
def repo_name(cwd):
    top = subprocess.run(["git", "-C", cwd, "rev-parse", "--show-toplevel"], capture_output=True, text=True)
    return Path(top.stdout.strip() if top.returncode == 0 else cwd).name


def session_records(lo, hi):
    out = []
    for path in sorted(CLAUDE_PROJECTS.glob("*/*.jsonl")):
        if path.stat().st_mtime < lo.timestamp():
            continue
        stamps, cwd = read_transcript(path)
        if not cwd or not any(Path(cwd).is_relative_to(d) for d in WORK_DIRS):
            continue
        blocks = [(a, b) for a, b in to_blocks(stamps) if b >= lo and a <= hi]
        if blocks:
            out.append(Record(
                id=f"session:{path.stem}", source="session", start=blocks[0][0], end=blocks[-1][1],
                repo=repo_name(cwd), blocks=blocks,
            ))
    return out


def find_repos(work_dirs, depth=3):
    found = set()
    for root in work_dirs:
        root = Path(root).expanduser()
        for level in range(depth + 1):
            found.update(p.parent for p in root.glob("*/" * level + ".git"))
    return sorted(found)


def git_authors():
    authors = []
    for key in ("user.email", "user.name"):
        value = subprocess.run(["git", "config", "--global", key], capture_output=True, text=True).stdout.strip()
        if value:
            authors.append(value)
    return list(dict.fromkeys(authors))


def commit_records(lo, hi):
    out, seen = [], set()
    authors = [f"--author={a}" for a in git_authors()]
    for repo in find_repos(WORK_DIRS):
        log = subprocess.run(
            ["git", "-C", str(repo), "log", "--all", f"--since={lo.isoformat()}", f"--until={hi.isoformat()}",
             "--format=%H%x09%aI%x09%s", *authors],
            capture_output=True, text=True,
        )
        for line in log.stdout.splitlines():
            sha, stamp, subject = line.split("\t", 2)
            if sha not in seen:
                seen.add(sha)
                when = parse(stamp)
                out.append(Record(id=f"commit:{repo.name}:{sha[:12]}", source="commit", start=when, end=when,
                                  repo=repo.name, title=subject))
    return out


def clean_html(text):
    text = re.sub(r"<br\s*/?>|</?p>|</?li>", "\n", text, flags=re.I)
    return re.sub(r"\n{3,}", "\n\n", html.unescape(re.sub(r"<[^>]+>", "", text))).strip()


def find_transcript(session):
    found = list(CLAUDE_PROJECTS.glob(f"*/{session}.jsonl"))
    if not found:
        raise SystemExit(f"calendar: no transcript for session {session}")
    return found[0]


def tool_text(content):
    if isinstance(content, str):
        return content
    return "".join(part.get("text", "") for part in content if isinstance(part, dict))


def calendar_responses(transcript):
    calls, found = {}, []
    for line in transcript.read_text().splitlines():
        try:
            event = json.loads(line)
        except ValueError:
            continue
        content = (event.get("message") or {}).get("content")
        if not isinstance(content, list):
            continue
        for part in content:
            if part.get("type") == "tool_use" and part.get("name") == CALENDAR_TOOL:
                calls[part["id"]] = part.get("input") or {}
            elif part.get("type") == "tool_result" and part.get("tool_use_id") in calls and not part.get("is_error"):
                found.append((calls[part["tool_use_id"]], tool_text(part.get("content"))))
    return found


def local_time(stamp):
    value = datetime.fromisoformat(stamp)
    return value if value.tzinfo else value.replace(tzinfo=TZ)


def latest_covering_responses(responses, first, last):
    lo, hi = midnight(first), midnight(last + timedelta(days=1))
    latest = {}
    for call, text in responses:
        if call.get("startTime") and call.get("endTime") \
                and local_time(call["startTime"]) <= lo and local_time(call["endTime"]) >= hi:
            try:
                name = json.loads(text).get("summary")
            except ValueError:
                name = None
            latest[(name or call.get("calendarId") or "primary").lower()] = (call, text)
    if not latest:
        raise SystemExit(f"calendar: no list_events response covering {first} to {last} in the session transcript")
    return [latest[key] for key in sorted(latest)]


def calendar_records(responses):
    records, stats = [], []
    if not responses:
        raise SystemExit("calendar: no list_events response in the session transcript")
    for call, text in responses:
        try:
            data = json.loads(text)
        except ValueError as error:
            raise SystemExit(f"calendar: a list_events response is not valid JSON ({error})")
        if data.get("nextPageToken"):
            raise SystemExit("calendar: a list_events response is incomplete (nextPageToken present); fetch a smaller range")
        name = data.get("summary") or call.get("calendarId") or "primary"
        starts = []
        for event in data.get("events", []):
            for key in ("id", "start", "end"):
                if key not in event:
                    raise SystemExit(f"calendar: {name} has an event without '{key}': {event.get('summary')}")
            declined = any(a.get("self") and a.get("responseStatus") == "declined" for a in event.get("attendees", []))
            if event.get("status") == "cancelled" or declined:
                continue
            all_day = "dateTime" not in event["start"]
            if all_day:
                start, end = (midnight(date.fromisoformat(event[k]["date"])) for k in ("start", "end"))
            else:
                start, end = (parse(event[k]["dateTime"]) for k in ("start", "end"))
            title = event.get("summary") or ""
            free = event.get("transparency") == "transparent" or event.get("availability") == "AVAILABILITY_FREE"
            records.append(Record(
                id=f"cal:{name}:{event['id']}", source="calendar", start=start, end=end, title=title,
                detail=clean_html(event.get("description") or ""),
                excluded=all_day or free or event.get("eventType", "DEFAULT") != "DEFAULT",
            ))
            starts.append(start)
        stats.append({
            "calendar": name, "requested": [call.get("startTime"), call.get("endTime")], "events": len(starts),
            "first": min(starts).isoformat(timespec="minutes") if starts else None,
            "last": max(starts).isoformat(timespec="minutes") if starts else None,
        })
    return records, stats


def collect(first, last, session):
    lo = midnight(first) - timedelta(days=1)
    hi = midnight(last + timedelta(days=2))
    records = session_records(lo, hi) + commit_records(lo, hi)
    stats = []
    if session:
        responses = calendar_responses(find_transcript(session))
        events, stats = calendar_records(latest_covering_responses(responses, first, last))
        records += [r for r in events if r.end >= lo and r.start <= hi]
    return {r.id: r for r in records}, stats


def manual_records(proposal):
    out = {}
    for m in proposal.get("manual", []):
        if not str(m.get("quote", "")).strip():
            raise SystemExit(f"manual evidence '{m.get('id')}' needs the user's own words in 'quote'")
        day = date.fromisoformat(m["day"])
        out[m["id"]] = Record(id=m["id"], source="manual", start=at(day, m["start"]), end=at(day, m["end"]),
                              detail=m["quote"])
    return out


class Clockify:
    def __init__(self):
        keychain = subprocess.run(["security", "find-generic-password", "-s", KEYCHAIN_SERVICE, "-w"],
                                  capture_output=True, text=True)
        if keychain.returncode:
            raise SystemExit(f"Keychain item '{KEYCHAIN_SERVICE}' not found: see the Hours section of the README")
        self.key = keychain.stdout.strip()
        user = self.call("GET", "/user")
        self.user, self.ws = user["id"], user["activeWorkspace"]

    def call(self, method, path, body=None):
        req = urllib.request.Request(
            API + path, data=json.dumps(body).encode() if body is not None else None, method=method,
            headers={"X-Api-Key": self.key, "Content-Type": "application/json"},
        )
        try:
            with urllib.request.urlopen(req) as r:
                raw = r.read()
        except urllib.error.HTTPError as e:
            raise SystemExit(f"Clockify {method} {path}: HTTP {e.code} {e.read().decode()[:200]}")
        return json.loads(raw) if raw else None

    def pages(self, path):
        found = []
        for page in count(1):
            batch = self.call("GET", f"{path}&page-size=200&page={page}")
            found += batch
            if len(batch) < 200:
                return found

    @cached_property
    def projects(self):
        return {p["id"]: p["name"] for p in self.pages(f"/workspaces/{self.ws}/projects?archived=false")}

    @cached_property
    def tag(self):
        tags = self.pages(f"/workspaces/{self.ws}/tags?archived=false")
        return next((t["id"] for t in tags if t["name"] == TAG), None)

    def create_tag(self):
        return self.call("POST", f"/workspaces/{self.ws}/tags", {"name": TAG})["id"]

    def entries(self, first, last):
        lo, hi = midnight(monday(first)), midnight(monday(last) + timedelta(days=7))
        path = f"/workspaces/{self.ws}/user/{self.user}/time-entries?start={utc_z(lo)}&end={utc_z(hi)}"
        out = []
        for raw in self.pages(path):
            if not raw["timeInterval"].get("end"):
                continue
            project = self.projects.get(raw.get("projectId"), "(no project)")
            out.append({
                "id": raw["id"], "project": project, "description": raw.get("description") or "",
                "start": parse(raw["timeInterval"]["start"]), "end": parse(raw["timeInterval"]["end"]),
                "auto": bool(self.tag and self.tag in (raw.get("tagIds") or [])),
                "label": f"existing entry {raw['id']} ({project})",
            })
        return out

    def holidays(self, lo, hi):
        path = f"/workspaces/{self.ws}/holidays/in-period?assigned-to={self.user}&start={utc_z(lo)}&end={utc_z(hi)}"
        return self.call("GET", path)

    def time_off(self, lo, hi):
        found = []
        for page in count(1):
            batch = self.call("POST", f"/workspaces/{self.ws}/time-off/requests", {
                "start": utc_z(lo), "end": utc_z(hi), "users": [self.user],
                "statuses": ["APPROVED", "PENDING"], "page": page, "pageSize": 200,
            })["requests"]
            found += batch
            if len(batch) < 200:
                return found


def load_days_off(clockify, first, last):
    lo, hi = midnight(first - timedelta(days=1)), midnight(last + timedelta(days=2))
    off, notes = {}, {}
    for holiday in clockify.holidays(lo, hi):
        period = holiday["datePeriod"]
        for day in span(date.fromisoformat(period["startDate"]), date.fromisoformat(period["endDate"])):
            off.setdefault(day, f"public holiday: {holiday['name']}")
    for request in clockify.time_off(lo, hi):
        policy = request["policyName"]
        if policy.lower() in WORKING_POLICIES:
            continue
        period = request["timeOffPeriod"]
        start, end = (parse(period["period"][k]).date() for k in ("start", "end"))
        status = request["status"]["statusType"]
        for day in span(start, end):
            if period.get("halfDay"):
                notes[day] = f"half day time off: {policy}"
            elif status == "APPROVED":
                off[day] = f"time off: {policy}"
            elif status == "PENDING":
                notes[day] = f"time off still pending: {policy}"
    return {"off": off, "notes": notes}


def coverage(rec):
    if rec.source == "session":
        return [(a - SESSION_PAD, b + SESSION_PAD) for a, b in rec.blocks]
    if rec.source == "commit":
        return [(rec.start - COMMIT_PAD, rec.start + COMMIT_PAD)]
    return [(rec.start, rec.end)]


def find_overlaps(entries):
    entries = sorted(entries, key=lambda e: e["start"])
    return [f"overlap: {a['label']} and {b['label']}" for a, b in zip(entries, entries[1:]) if b["start"] < a["end"]]


def summarize(entries, days):
    per_day, per_week = defaultdict(float), defaultdict(float)
    for e in entries:
        per_day[e["start"].date()] += hours(e["start"], e["end"])
        per_week[week_key(e["start"].date())] += hours(e["start"], e["end"])
    return {
        "day_totals": {d.isoformat(): round(per_day[d], 2) for d in sorted(days)},
        "week_totals": {w: round(per_week[w], 2) for w in sorted({week_key(d) for d in days})},
    }


def validate(proposal, records, entries, projects, days_off):
    errors = []
    warnings = [] if any(r.source == "calendar" for r in records.values()) else [NO_CALENDAR]
    window_start, window_end = WINDOW
    names = defaultdict(list)
    for project_id, name in projects.items():
        names[name].append(project_id)
    proposed = []
    for i, p in enumerate(proposal["entries"], 1):
        label = f"#{i} {p.get('day')} {p.get('start')}-{p.get('end')} {p.get('project')}"
        try:
            day = date.fromisoformat(p["day"])
            start, end = at(day, p["start"]), at(day, p["end"])
        except (KeyError, ValueError):
            errors.append(f"{label}: day, start or end missing or invalid")
            continue
        if end <= start:
            errors.append(f"{label}: end is not after start")
            continue
        ids = names.get(p.get("project"), [])
        if len(ids) != 1:
            errors.append(f"{label}: project '{p.get('project')}' is {'ambiguous' if ids else 'unknown'} in Clockify")
            continue
        if not (p.get("description") or "").strip():
            errors.append(f"{label}: empty description")
        if start.time() < window_start or end.time() > window_end:
            errors.append(f"{label}: outside {window_start:%H:%M}-{window_end:%H:%M}")
        if day.weekday() >= 5:
            warnings.append(f"{label}: weekend")
        if day in days_off["off"]:
            errors.append(f"{label}: no hours on a day off ({days_off['off'][day]})")
        if day in days_off["notes"]:
            warnings.append(f"{label}: {days_off['notes'][day]}")
        if start.minute % 5 or end.minute % 5:
            warnings.append(f"{label}: times are not on a 5 minute grid")
        evidence = p.get("evidence") or []
        missing = [e for e in evidence if e not in records]
        if not evidence:
            errors.append(f"{label}: no evidence")
        elif missing:
            errors.append(f"{label}: evidence not found: {', '.join(missing)}")
        else:
            recs = [records[e] for e in evidence]
            errors += [f"{label}: evidence '{r.title}' is an excluded event" for r in recs if r.excluded]
            covered = merge([s for r in recs for s in coverage(r)], SESSION_GAP)
            if not any(a <= start and end <= b for a, b in covered):
                shown = ", ".join(f"{a:%m-%d %H:%M}-{b:%H:%M}" for a, b in covered)
                errors.append(f"{label}: interval not covered by evidence (covered: {shown})")
        proposed.append({"label": label, "start": start, "end": end})
    errors += find_overlaps(entries + proposed)
    summary = summarize(entries + proposed, {e["start"].date() for e in proposed})
    for week, total in summary["week_totals"].items():
        if total > WEEK_MAX:
            errors.append(f"week {week}: {total:.2f}h exceeds {WEEK_MAX}h")
    for day, total in summary["day_totals"].items():
        if total < DAY_MIN:
            warnings.append(f"{day}: {total:.2f}h is under {DAY_MIN}h")
    return {"ok": not errors, "errors": errors, "warnings": warnings, **summary}


def build_sources(first, last, records, entries, days_off):
    days = {d: {"day_off": days_off["off"].get(d), "day_off_note": days_off["notes"].get(d),
                "entries": [], "calendar": [], "commits": [], "sessions": []} for d in span(first, last)}
    for e in sorted(entries, key=lambda e: e["start"]):
        if e["start"].date() in days:
            days[e["start"].date()]["entries"].append({
                "id": e["id"], "start": f"{e['start']:%H:%M}", "end": f"{e['end']:%H:%M}",
                "project": e["project"], "description": e["description"], "auto": e["auto"],
            })
    for rec in sorted(records.values(), key=lambda r: r.start):
        if rec.source == "session":
            for a, b in rec.blocks:
                if a.date() in days:
                    days[a.date()]["sessions"].append(
                        {"id": rec.id, "repo": rec.repo, "start": f"{a:%H:%M}", "end": f"{b:%H:%M}"})
        elif rec.start.date() in days and rec.source == "commit":
            days[rec.start.date()]["commits"].append(
                {"id": rec.id, "repo": rec.repo, "time": f"{rec.start:%H:%M}", "subject": rec.title})
        elif rec.start.date() in days and rec.source == "calendar":
            days[rec.start.date()]["calendar"].append({
                "id": rec.id, "title": rec.title, "detail": rec.detail, "start": f"{rec.start:%H:%M}",
                "end": f"{rec.end:%H:%M}", "excluded": rec.excluded,
            })
    return {
        "range": [first.isoformat(), last.isoformat()],
        "warnings": [] if any(r.source == "calendar" for r in records.values()) else [NO_CALENDAR],
        "days": {d.isoformat(): data for d, data in days.items()
                 if d.weekday() < 5 or any(data[k] for k in ("entries", "commits", "sessions"))},
    }


def cmd_sources(args):
    first, last = date.fromisoformat(args.from_), date.fromisoformat(args.to)
    clockify = Clockify()
    records, stats = collect(first, last, args.session)
    sources = build_sources(first, last, records, clockify.entries(first, last),
                            load_days_off(clockify, first, last))
    text = dump({**sources, "projects": sorted(set(clockify.projects.values())), "calendar_files": stats})
    if args.out:
        Path(args.out).write_text(text)
        print(f"wrote {args.out}")
    else:
        print(text)


def cmd_check(args):
    proposal = json.loads(Path(args.proposal).read_text())
    days = [date.fromisoformat(p["day"]) for p in proposal["entries"]]
    first, last = min(days), max(days)
    clockify = Clockify()
    records, stats = collect(first, last, args.session)
    records.update(manual_records(proposal))
    report = validate(proposal, records, clockify.entries(first, last), clockify.projects,
                      load_days_off(clockify, first, last))
    report["calendar_files"] = stats
    if report["ok"] and not clockify.tag:
        report["ok"] = False
        report["errors"].append(f"Clockify tag '{TAG}' is missing: ask the user, then run timesheet.py ensure-tag")
    if report["ok"]:
        tag = clockify.tag
        ids = {name: project_id for project_id, name in clockify.projects.items()}
        report["log_past_time"] = [{
            "workspaceId": clockify.ws,
            "start": utc_z(at(date.fromisoformat(p["day"]), p["start"])),
            "end": utc_z(at(date.fromisoformat(p["day"]), p["end"])),
            "description": p["description"], "projectId": ids[p["project"]], "tagIds": [tag],
        } for p in proposal["entries"]]
    print(dump(report))
    sys.exit(0 if report["ok"] else 1)


def cmd_ensure_tag(args):
    clockify = Clockify()
    print(f"tag '{TAG}': {'exists' if clockify.tag else 'created ' + clockify.create_tag()}")


def cmd_delete(args):
    clockify = Clockify()
    for entry_id in args.ids:
        raw = clockify.call("GET", f"/workspaces/{clockify.ws}/time-entries/{entry_id}")
        if not clockify.tag or clockify.tag not in (raw.get("tagIds") or []):
            sys.exit(f"refusing to delete {entry_id}: it does not carry the '{TAG}' tag")
    for entry_id in args.ids:
        clockify.call("DELETE", f"/workspaces/{clockify.ws}/time-entries/{entry_id}")
        print(f"deleted {entry_id}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(prog="timesheet.py")
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("sources")
    p.add_argument("--from", dest="from_", required=True)
    p.add_argument("--to", required=True)
    p.add_argument("--out")
    p.add_argument("--session", help="session id whose transcript holds the list_events responses")
    p = sub.add_parser("check")
    p.add_argument("proposal")
    p.add_argument("--session", help="session id whose transcript holds the list_events responses")
    p = sub.add_parser("delete")
    p.add_argument("ids", nargs="+")
    sub.add_parser("ensure-tag")
    args = parser.parse_args()
    handlers = {"sources": cmd_sources, "check": cmd_check, "delete": cmd_delete, "ensure-tag": cmd_ensure_tag}
    handlers[args.command](args)
