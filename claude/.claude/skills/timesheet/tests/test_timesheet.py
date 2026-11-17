import json
import os
import subprocess
import sys
import tempfile
import unittest
from datetime import date, datetime
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import timesheet

TZ = timesheet.TZ
PROJECTS = {"p1": "Peack", "p2": "Flux R&D", "p3": "Dubbel", "p4": "Dubbel"}
EMAIL = "rick.daalhuizen@flux.be"
NO_OFF = {"off": {}, "notes": {}}


def dt(day, hhmm):
    return datetime.fromisoformat(f"{day}T{hhmm}:00").replace(tzinfo=TZ)


def calendar(rec_id, day, start, end, title="Doorontwikkeling Peack", excluded=False):
    return timesheet.Record(id=rec_id, source="calendar", start=dt(day, start), end=dt(day, end), title=title, excluded=excluded)


def commit(rec_id, day, at, repo="flux-balie"):
    return timesheet.Record(id=rec_id, source="commit", start=dt(day, at), end=dt(day, at), repo=repo, title="x")


def manual(rec_id, day, start, end):
    return timesheet.Record(id=rec_id, source="manual", start=dt(day, start), end=dt(day, end), detail="ja")


def entry(day, start, end, project="Peack", auto=False):
    return {"id": f"e-{day}-{start}", "start": dt(day, start), "end": dt(day, end), "project": project,
            "description": "x", "auto": auto, "label": f"existing entry e-{day}-{start} ({project})"}


def item(day="2026-11-04", start="11:00", end="13:00", project="Peack", evidence=("c1",)):
    return {"day": day, "start": start, "end": end, "project": project, "description": "Doorontwikkeling Peack.",
            "evidence": list(evidence)}


def check(proposed, records=None, existing=None, off=None):
    recs = {r.id: r for r in (records or [calendar("c1", "2026-11-04", "11:00", "17:00")])}
    return timesheet.validate({"entries": proposed}, recs, existing or [], PROJECTS, off or NO_OFF)


class Validate(unittest.TestCase):
    def test_covered_entry_passes(self):
        self.assertTrue(check([item()])["ok"])

    def test_no_evidence_is_refused(self):
        self.assertIn("no evidence", " ".join(check([item(evidence=())])["errors"]))

    def test_unknown_evidence_is_refused(self):
        self.assertIn("not found", " ".join(check([item(evidence=("nope",))])["errors"]))

    def test_interval_outside_evidence_is_refused(self):
        self.assertIn("not covered by evidence", " ".join(check([item(start="10:00", end="12:00")])["errors"]))

    def test_commit_evidence_covers_only_near_the_commit(self):
        records = [commit("c1", "2026-11-04", "11:00")]
        self.assertTrue(check([item(start="10:45", end="11:15")], records)["ok"])
        self.assertFalse(check([item(start="10:00", end="12:00")], records)["ok"])

    def test_two_adjacent_blocks_cover_one_entry(self):
        records = [calendar("c1", "2026-11-04", "09:00", "11:00"), calendar("c2", "2026-11-04", "11:00", "13:00")]
        self.assertTrue(check([item(start="10:00", end="12:00", evidence=("c1", "c2"))], records)["ok"])

    def test_outside_window_is_refused(self):
        records = [calendar("c1", "2026-11-04", "08:00", "20:00")]
        self.assertFalse(check([item(start="08:00", end="09:00")], records)["ok"])
        self.assertFalse(check([item(start="18:00", end="19:30")], records)["ok"])

    def test_excluded_events_are_refused_as_evidence(self):
        records = [calendar("c1", "2026-11-04", "11:00", "13:00", excluded=True)]
        self.assertIn("excluded event", " ".join(check([item()], records)["errors"]))

    def test_overlap_with_existing_entry_is_refused(self):
        self.assertIn("overlap", " ".join(check([item()], existing=[entry("2026-11-04", "12:00", "14:00")])["errors"]))

    def test_touching_entries_do_not_overlap(self):
        self.assertTrue(check([item()], existing=[entry("2026-11-04", "13:00", "14:00")])["ok"])

    def test_overlap_between_two_proposals_is_refused(self):
        records = [calendar("c1", "2026-11-04", "09:00", "17:00")]
        report = check([item(start="10:00", end="12:00"), item(start="11:00", end="13:00")], records)
        self.assertIn("overlap", " ".join(report["errors"]))

    def test_week_over_the_maximum_is_refused_and_exactly_the_maximum_is_not(self):
        records = [calendar("c1", "2026-11-04", "09:00", "17:00")]
        existing = [entry(f"2026-11-0{d}", "09:00", "17:00") for d in (2, 3, 5, 6)]
        over = check([item(start="09:00", end="17:00")], records, existing)
        self.assertFalse(over["ok"])
        self.assertIn("exceeds 38", " ".join(over["errors"]))
        exact = check([item(start="09:00", end="15:00")], records, existing)
        self.assertTrue(exact["ok"])
        self.assertNotIn("exceeds", " ".join(exact["errors"] + exact["warnings"]))

    def test_moved_hours_fit_only_when_the_target_week_has_room(self):
        existing = [entry(f"2026-11-0{d}", "09:00", "18:00") for d in (2, 3, 5, 6)]
        two = check([item(start="10:00", end="12:00", evidence=("m1",))], [manual("m1", "2026-11-04", "10:00", "12:00")], existing)
        self.assertTrue(two["ok"], two["errors"])
        self.assertEqual(two["week_totals"], {"2026-W45": 38.0})
        three = check([item(start="10:00", end="13:00", evidence=("m1",))], [manual("m1", "2026-11-04", "10:00", "13:00")], existing)
        self.assertIn("exceeds 38", " ".join(three["errors"]))

    def test_unknown_and_ambiguous_projects_are_refused(self):
        self.assertFalse(check([item(project="Bestaat niet")])["ok"])
        self.assertFalse(check([item(project="Dubbel")])["ok"])

    def test_empty_description_is_refused(self):
        self.assertFalse(check([{**item(), "description": " "}])["ok"])

    def test_day_under_minimum_is_a_warning(self):
        report = check([item()])
        self.assertTrue(report["ok"])
        self.assertIn("under 6", " ".join(report["warnings"]))

    def test_missing_calendar_is_warned_about(self):
        report = check([item(start="10:50", end="11:10")], [commit("c1", "2026-11-04", "11:00")])
        self.assertIn("no calendar", " ".join(report["warnings"]))
        self.assertNotIn("no calendar", " ".join(check([item()])["warnings"]))

    def test_day_off_blocks_entries_even_with_calendar_evidence(self):
        off = {"off": {date(2026, 11, 4): "public holiday: Test"}, "notes": {}}
        self.assertIn("day off (public holiday: Test)", " ".join(check([item()], off=off)["errors"]))

    def test_an_empty_calendar_day_is_not_a_day_off(self):
        self.assertTrue(check([item(start="10:50", end="11:10")], [commit("c1", "2026-11-04", "11:00")])["ok"])

    def test_pending_and_half_day_time_off_warn_but_do_not_block(self):
        off = {"off": {}, "notes": {date(2026, 11, 4): "time off still pending: X"}}
        report = check([item()], off=off)
        self.assertTrue(report["ok"])
        self.assertIn("still pending", " ".join(report["warnings"]))

    def test_manual_evidence_needs_the_users_words(self):
        with self.assertRaises(SystemExit):
            timesheet.manual_records({"manual": [{"id": "m1", "day": "2026-11-04", "start": "10:00", "end": "11:00", "quote": " "}]})
        rec = timesheet.manual_records({"manual": [{"id": "m1", "day": "2026-11-04", "start": "10:00", "end": "11:00", "quote": "ja"}]})
        self.assertEqual(rec["m1"].source, "manual")

    def test_manual_evidence_covers_its_own_hours(self):
        self.assertTrue(check([item(evidence=("m1",))], [manual("m1", "2026-11-04", "11:00", "13:00")])["ok"])


class SourcesDump(unittest.TestCase):
    day = date(2026, 11, 4)

    def build(self, records, entries=(), off=NO_OFF):
        return timesheet.build_sources(self.day, self.day, {r.id: r for r in records}, list(entries), off)

    def test_every_source_is_listed_per_day_with_its_id(self):
        session = timesheet.Record(id="s1", source="session", start=dt("2026-11-04", "09:00"), end=dt("2026-11-04", "10:00"),
                              repo="flux-balie", blocks=[(dt("2026-11-04", "09:00"), dt("2026-11-04", "10:00"))])
        out = self.build(
            [calendar("c1", "2026-11-04", "09:00", "17:00"), calendar("c2", "2026-11-04", "15:00", "20:00", excluded=True),
             commit("x", "2026-11-04", "11:00", repo="flux-balie"), session],
            [entry("2026-11-04", "10:00", "12:00")],
        )
        day = out["days"]["2026-11-04"]
        self.assertEqual([(c["id"], c["excluded"]) for c in day["calendar"]], [("c1", False), ("c2", True)])
        self.assertEqual(day["commits"], [{"id": "x", "repo": "flux-balie", "time": "11:00", "subject": "x"}])
        self.assertEqual(day["sessions"], [{"id": "s1", "repo": "flux-balie", "start": "09:00", "end": "10:00"}])
        self.assertEqual([(e["start"], e["end"]) for e in day["entries"]], [("10:00", "12:00")])

    def test_day_off_is_reported(self):
        off = {"off": {self.day: "public holiday: Test"}, "notes": {}}
        self.assertEqual(self.build([], off=off)["days"]["2026-11-04"]["day_off"], "public holiday: Test")

    def test_an_empty_weekend_is_left_out(self):
        saturday = date(2026, 11, 7)
        self.assertEqual(timesheet.build_sources(saturday, saturday, {}, [], NO_OFF)["days"], {})

    def test_a_missing_calendar_is_warned_about(self):
        self.assertIn("no calendar", " ".join(self.build([])["warnings"]))


class Sources(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def test_local_git_commits_are_collected_once(self):
        repo = self.root / "work" / "flux-balie"
        repo.mkdir(parents=True)
        env = {**os.environ, "GIT_AUTHOR_DATE": "2026-11-04T11:00:00+01:00", "GIT_COMMITTER_DATE": "2026-11-04T11:00:00+01:00"}
        subprocess.run(["git", "init", "-q", str(repo)], check=True)
        subprocess.run(["git", "-C", str(repo), "-c", f"user.email={EMAIL}", "-c", "user.name=T", "commit", "-q", "--allow-empty", "-m", "feat: x"], env=env, check=True)
        subprocess.run(["git", "-C", str(repo), "-c", "user.email=ander@example.com", "-c", "user.name=Ander", "commit", "-q", "--allow-empty", "-m", "fix: van een ander"], env=env, check=True)
        with mock.patch.object(timesheet, "WORK_DIRS", [self.root / "work"]), \
                mock.patch.object(timesheet, "git_authors", return_value=[EMAIL]):
            found = timesheet.commit_records(dt("2026-11-03", "00:00"), dt("2026-11-06", "00:00"))
        self.assertEqual([c.title for c in found], ["feat: x"])
        self.assertEqual(found[0].start, dt("2026-11-04", "11:00"))
        self.assertEqual(found[0].repo, "flux-balie")

    def test_repos_are_found_up_to_three_levels_deep(self):
        for path in ("a", "b/c", "d/e/f", "g/h/i/j"):
            (self.root / path / ".git").mkdir(parents=True)
        found = [p.relative_to(self.root).as_posix() for p in timesheet.find_repos([str(self.root)])]
        self.assertEqual(found, ["a", "b/c", "d/e/f"])

    def test_sessions_are_split_on_gaps_and_filtered_on_work_dir(self):
        work = self.root / "work" / "flux-balie"
        work.mkdir(parents=True)
        projects = self.root / "projects" / "p"
        projects.mkdir(parents=True)

        def write(name, cwd):
            lines = [
                {"type": "user", "timestamp": "2026-11-04T08:00:00Z", "cwd": str(cwd), "message": {"content": "hallo"}},
                {"type": "assistant", "timestamp": "2026-11-04T08:10:00Z", "message": {"content": []}},
                {"type": "user", "timestamp": "2026-11-04T09:00:00Z", "message": {"content": [{"type": "tool_result"}]}},
            ]
            (projects / f"{name}.jsonl").write_text("\n".join(json.dumps(x) for x in lines))

        write("inside", work)
        write("outside", self.root / "elsewhere")
        with mock.patch.object(timesheet, "WORK_DIRS", [self.root / "work"]), \
                mock.patch.object(timesheet, "CLAUDE_PROJECTS", self.root / "projects"):
            found = timesheet.session_records(dt("2026-11-03", "00:00"), dt("2026-11-06", "00:00"))
        self.assertEqual([s.id for s in found], ["session:inside"])
        self.assertEqual(len(found[0].blocks), 2)
        self.assertEqual(found[0].repo, "flux-balie")


def ev(event_id, title, start, end, **extra):
    return {"id": event_id, "summary": title, "start": {"dateTime": start}, "end": {"dateTime": end}, "status": "confirmed", **extra}


RESPONSE = {
    "summary": EMAIL,
    "events": [
        ev("a1", "3D Meeting", "2026-10-27T10:00:00+01:00", "2026-10-27T11:00:00+01:00"),
        ev("a2", "In UTC", "2026-10-14T12:00:00Z", "2026-10-14T13:00:00Z"),
        ev("a3", "Afgeslagen", "2026-10-14T09:00:00+02:00", "2026-10-14T10:00:00+02:00",
           attendees=[{"email": "x@flux.be", "responseStatus": "accepted"}, {"email": EMAIL, "self": True, "responseStatus": "declined"}]),
        {**ev("a4", "Geannuleerd", "2026-10-14T11:00:00+02:00", "2026-10-14T12:00:00+02:00"), "status": "cancelled"},
        ev("a5", "Focus", "2026-10-14T13:00:00+02:00", "2026-10-14T14:00:00+02:00", eventType="FOCUS_TIME",
           transparency="transparent", availability="AVAILABILITY_FREE",
           description="Eerste<br>tweede &amp; derde<p>vierde</p>"),
        ev("a6", "Vrij", "2026-11-11T00:00:00+01:00", "2026-11-14T00:00:00+01:00", eventType="OUT_OF_OFFICE"),
        {"id": "a7", "summary": "wapenstilstand", "description": "Officiële feestdag", "status": "confirmed",
         "start": {"date": "2026-11-11"}, "end": {"date": "2026-11-12"}},
    ],
}


class Calendar(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def call(self, response=RESPONSE, calendar_id=EMAIL, start="2026-10-12T00:00:00", end="2026-11-18T00:00:00"):
        return {"calendarId": calendar_id, "startTime": start, "endTime": end}, json.dumps(response)

    def transcript(self, *calls, content=lambda text: text):
        lines = []
        for n, (call, text) in enumerate(calls):
            lines.append({"type": "assistant", "message": {"content": [
                {"type": "tool_use", "id": f"t{n}", "name": timesheet.CALENDAR_TOOL, "input": call}]}})
            lines.append({"type": "user", "message": {"content": [
                {"type": "tool_result", "tool_use_id": f"t{n}", "content": content(text)}]}})
        path = self.dir / "session.jsonl"
        path.write_text("\n".join(json.dumps(line) for line in lines))
        return timesheet.calendar_responses(path)

    def load(self, response=RESPONSE):
        records, stats = timesheet.calendar_records([self.call(response)])
        return {r.title: r for r in records}, stats

    def test_times_are_converted_and_ids_are_per_instance(self):
        by_title, _ = self.load()
        self.assertEqual(by_title["3D Meeting"].start, dt("2026-10-27", "10:00"))
        self.assertEqual(by_title["In UTC"].start, dt("2026-10-14", "14:00"))
        self.assertEqual(by_title["3D Meeting"].id, f"cal:{EMAIL}:a1")

    def test_declined_and_cancelled_are_dropped(self):
        by_title, _ = self.load()
        self.assertNotIn("Afgeslagen", by_title)
        self.assertNotIn("Geannuleerd", by_title)

    def test_focus_all_day_and_out_of_office_are_not_evidence(self):
        by_title, _ = self.load()
        for title in ("Focus", "Vrij", "wapenstilstand"):
            self.assertTrue(by_title[title].excluded, title)
        self.assertFalse(by_title["3D Meeting"].excluded)

    def test_description_html_is_cleaned(self):
        by_title, _ = self.load()
        self.assertEqual(by_title["Focus"].detail, "Eerste\ntweede & derde\nvierde")

    def test_stats_show_what_the_user_can_compare(self):
        _, stats = self.load()
        self.assertEqual(stats[0]["calendar"], EMAIL)
        self.assertEqual(stats[0]["events"], 5)
        self.assertEqual(stats[0]["first"], "2026-10-14T13:00+02:00")

    def test_incomplete_response_stops_loudly(self):
        with self.assertRaises(SystemExit) as caught:
            self.load({**RESPONSE, "nextPageToken": "abc"})
        self.assertIn("incomplete", str(caught.exception))

    def test_truncated_response_stops_loudly(self):
        call, text = self.call()
        with self.assertRaises(SystemExit) as caught:
            timesheet.calendar_records([(call, text[:200])])
        self.assertIn("not valid JSON", str(caught.exception))

    def test_event_without_end_stops_loudly(self):
        broken = {"events": [{"id": "x", "summary": "Kapot", "start": {"dateTime": "2026-10-14T09:00:00+02:00"}}]}
        with self.assertRaises(SystemExit) as caught:
            self.load(broken)
        self.assertIn("'end'", str(caught.exception))

    def test_no_response_stops_loudly(self):
        with self.assertRaises(SystemExit):
            timesheet.calendar_records([])

    def test_transcript_text_is_returned_exactly_as_the_tool_gave_it(self):
        exact = json.dumps({"events": [ev("a1", "x", "2026-10-14T09:00:00+02:00", "2026-10-14T10:00:00+02:00",
                                         description="a b")]}, ensure_ascii=False)
        wrapped = lambda text: [{"type": "text", "text": text}]
        for content in (lambda text: text, wrapped):
            responses = self.transcript(self.call()[0:1] + (exact,), content=content)
            self.assertEqual(responses[0][1], exact)

    def test_failed_and_other_tool_results_are_ignored(self):
        path = self.dir / "session.jsonl"
        lines = [
            {"type": "assistant", "message": {"content": [
                {"type": "tool_use", "id": "t1", "name": timesheet.CALENDAR_TOOL, "input": {}},
                {"type": "tool_use", "id": "t2", "name": "other", "input": {}}]}},
            {"type": "user", "message": {"content": [
                {"type": "tool_result", "tool_use_id": "t1", "content": "boom", "is_error": True},
                {"type": "tool_result", "tool_use_id": "t2", "content": "{}"}]}},
        ]
        path.write_text("\n".join(json.dumps(line) for line in lines))
        self.assertEqual(timesheet.calendar_responses(path), [])

    def test_latest_covering_response_per_calendar_wins_and_short_ranges_are_ignored(self):
        old = self.call({"events": [ev("a1", "Oud", "2026-10-14T09:00:00+02:00", "2026-10-14T10:00:00+02:00")]})
        new = self.call({"events": []})
        team = self.call({"summary": "Team", "events": []}, calendar_id="Team@Group")
        short = self.call(start="2026-10-14T00:00:00", end="2026-10-15T00:00:00")
        chosen = timesheet.latest_covering_responses([old, team, new, short], date(2026, 10, 12), date(2026, 11, 17))
        self.assertEqual(chosen, [new, team])

    def test_the_same_calendar_asked_as_primary_and_by_email_counts_once(self):
        stale = self.call({"summary": EMAIL, "events": [ev("a1", "Verwijderd", "2026-10-14T09:00:00+02:00", "2026-10-14T10:00:00+02:00")]}, calendar_id="primary")
        fresh = self.call({"summary": EMAIL, "events": []}, calendar_id=EMAIL)
        self.assertEqual(timesheet.latest_covering_responses([stale, fresh], date(2026, 10, 12), date(2026, 11, 17)), [fresh])

    def test_no_covering_response_stops_loudly(self):
        short = self.call(start="2026-10-14T00:00:00", end="2026-10-15T00:00:00")
        with self.assertRaises(SystemExit) as caught:
            timesheet.latest_covering_responses([short], date(2026, 10, 12), date(2026, 11, 17))
        self.assertIn("no list_events response covering", str(caught.exception))

    def test_range_must_reach_the_end_of_the_last_day(self):
        almost = self.call(end="2026-11-17T23:00:00")
        with self.assertRaises(SystemExit):
            timesheet.latest_covering_responses([almost], date(2026, 10, 12), date(2026, 11, 17))

    def test_unknown_session_stops_loudly(self):
        with mock.patch.object(timesheet, "CLAUDE_PROJECTS", self.dir), self.assertRaises(SystemExit):
            timesheet.find_transcript("nope")


def request(policy, start, end, status="APPROVED", half=False):
    return {"policyName": policy, "status": {"statusType": status},
            "timeOffPeriod": {"period": {"start": start, "end": end}, "halfDay": half}}


class FakeClockify:
    def holidays(self, lo, hi):
        return [
            {"name": "Wapenstilstand", "datePeriod": {"startDate": "2026-11-11", "endDate": "2026-11-11"}},
            {"name": "Kerst", "datePeriod": {"startDate": "2026-12-24", "endDate": "2026-12-26"}},
        ]

    def time_off(self, lo, hi):
        return [
            request("05 - Permitted and unpaid absence", "2026-11-11T23:00:00Z", "2026-11-13T22:59:59.999Z"),
            request("03 - Work from home", "2026-11-09T23:00:00Z", "2026-11-10T22:59:59.999Z"),
            request("01 - Holiday", "2026-11-19T23:00:00Z", "2026-11-20T22:59:59.999Z", status="PENDING"),
            request("01 - Holiday", "2026-11-22T23:00:00Z", "2026-11-23T22:59:59.999Z", half=True),
        ]


class DaysOff(unittest.TestCase):
    def setUp(self):
        self.off = timesheet.load_days_off(FakeClockify(), date(2026, 11, 1), date(2026, 12, 31))

    def test_public_holidays_and_approved_time_off_are_days_off(self):
        days = sorted(d.isoformat() for d in self.off["off"])
        self.assertEqual(days, ["2026-11-11", "2026-11-12", "2026-11-13", "2026-12-24", "2026-12-25", "2026-12-26"])
        self.assertEqual(self.off["off"][date(2026, 11, 11)], "public holiday: Wapenstilstand")
        self.assertIn("time off", self.off["off"][date(2026, 11, 12)])

    def test_working_policies_are_working_days(self):
        self.assertNotIn(date(2026, 11, 10), self.off["off"])

    def test_pending_and_half_days_are_notes_not_days_off(self):
        self.assertEqual(sorted(self.off["notes"]), [date(2026, 11, 20), date(2026, 11, 23)])
        self.assertNotIn(date(2026, 11, 20), self.off["off"])


class Intervals(unittest.TestCase):
    def test_merge_joins_spans_within_the_tolerance(self):
        spans = [(dt("2026-11-04", "09:00"), dt("2026-11-04", "10:00")), (dt("2026-11-04", "10:10"), dt("2026-11-04", "11:00"))]
        self.assertEqual(len(timesheet.merge(spans)), 2)
        self.assertEqual(len(timesheet.merge(spans, timesheet.SESSION_GAP)), 1)


if __name__ == "__main__":
    unittest.main()
