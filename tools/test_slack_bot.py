import unittest
from dataclasses import replace
from datetime import date
from decimal import Decimal

from slack_bot.fixtures import snapshot_from_fixture
from slack_bot.model import (
    BotError,
    Milestone,
    Task,
    by_owner,
    instant,
    local_day,
    milestone_delays,
    today_tasks,
    windows,
)


class ScheduleTests(unittest.TestCase):
    def setUp(self):
        self.snapshot, self.owners = snapshot_from_fixture("demo")
        self.day = date(2026, 12, 7)

    def test_kst_midnight_and_year_boundary(self):
        self.assertEqual(instant("2026-12-31T15:00:00Z").date(), date(2027, 1, 1))
        self.assertEqual(local_day("2026-12-06T15:00:00+00:00"), self.day)
        self.assertEqual(local_day("2026-12-07"), self.day)
        self.assertEqual(self.day.weekday(), 0)
        with self.assertRaises(BotError):
            instant("2026-12-07T00:00:00")

    def test_today_and_owner_groups(self):
        tasks = today_tasks(self.snapshot.tasks, self.day)
        assigned, unassigned, unknown = by_owner(tasks, self.owners)
        self.assertEqual(len(tasks), 4)
        self.assertEqual(tasks[0].status, "막힘")
        self.assertTrue(all(tasks[0] in cards for cards in assigned.values()))
        self.assertEqual(len(unassigned), 1)
        self.assertEqual(len(unknown), 1)
        self.assertEqual(len(tasks[0].milestones), 2)
        self.assertFalse(any(task.status == "완료" for task in tasks))

    def test_windows_keep_undated_blocks(self):
        blocked = Task("block", "", "막힘 예시", "막힘")
        result = windows((*self.snapshot.tasks, blocked), self.day)
        self.assertEqual(len(result["overdue"]), 1)
        self.assertIn(blocked, result["blocked"])
        self.assertEqual(
            windows((), self.day), {"overdue": [], "upcoming": [], "blocked": []}
        )

    def test_exactly_twenty_percentage_points(self):
        milestone = replace(self.snapshot.milestones[0], progress=Decimal(30))
        delays, missing = milestone_delays((milestone,), self.day)
        self.assertEqual(missing, 0)
        self.assertEqual(len(delays), 1)
        self.assertEqual(delays[0].expected, 50)
        self.assertEqual(delays[0].gap, 20)
        self.assertEqual(
            milestone_delays((replace(milestone, progress=Decimal(31)),), self.day),
            ([], 0),
        )

    def test_single_day_and_overdue_unknown(self):
        milestone = replace(self.snapshot.milestones[1], progress=None)
        self.assertEqual(milestone.start, milestone.due)
        self.assertEqual(milestone_delays((milestone,), self.day), ([], 0))
        delayed, _ = milestone_delays((milestone,), date(2026, 12, 8))
        self.assertEqual(delayed[0].expected, 100)
        self.assertIsNone(delayed[0].gap)

    def test_invalid_period_and_status(self):
        with self.assertRaisesRegex(BotError, "invalid_period"):
            Milestone("a", "", "", "막힘", date(2026, 12, 2), date(2026, 12, 1))
        with self.assertRaisesRegex(BotError, "unexpected_status"):
            Task("a", "", "", "미분류")
