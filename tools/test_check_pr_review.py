import json
import unittest
from unittest.mock import patch

from check_pr_review import ZONE_FILE, changed_paths, peer_approved, required_reviewer

POLICY = json.loads(ZONE_FILE.read_text(encoding="utf-8"))
CODE = "shotgun1107"
ART = "lcww070513-blip"


class ZoneTests(unittest.TestCase):
    def test_each_member_can_change_only_their_files(self):
        for author, paths in [
            (
                CODE.upper(),
                [
                    "game/start.gd",
                    "game/start.gd.uid",
                    "game/docs/concept.md",
                    "game/project.godot",
                    "game/tests/title_screen_test.gd",
                    "game/tests/title_screen_test.gd.uid",
                    "game/tests/fixtures/view/program.json",
                    "game/scenes/dialogue/view.tscn",
                    "game/docs/design/chapter-module.md",
                    "game/scenes/title/title.tscn",
                    "game/docs/design/modules/map.md",
                    "game/scenes/title/menu/settings.tscn",
                    "game/docs/story/ch01/원고.md",
                    "web/index.html",
                    "game/scenes/common/theme.tres",
                ],
            ),
            (
                ART,
                [
                    "game/title.png",
                    "game/배경/밤 하늘.WEBP",
                    "game/scenes/title/배경.png",
                    "game/tests/title.png",
                    "game/tests/sample.png",
                    "game/docs/story/ch01/sample.png",
                    "game/scenes/common/frame.png",
                    "web/logo.svg",
                    "docs/sample.svg",
                    "docs/cover.png",
                    "game/docs/design/diagram.png",
                    "game/addons/icon.svg",
                    "tools/dialogue/fixtures/stage_effect/prop.svg",
                ],
            ),
        ]:
            with self.subTest(author=author):
                self.assertIsNone(required_reviewer(author, paths, POLICY))

    def test_one_foreign_file_requires_the_other_member(self):
        for author, own, foreign, peer in [
            (CODE, "game/start.gd", "game/title.png", ART),
            (ART, "game/title.png", "game/docs/concept.md", CODE),
        ]:
            with self.subTest(author=author):
                self.assertEqual(
                    required_reviewer(author, [own, foreign], POLICY), (peer, foreign)
                )

    def test_operations_and_unassigned_paths_require_the_other_member(self):
        paths = [
            "AGENTS.md",
            "CLAUDE.md",
            "README.md",
            ".mcp.json",
            ".claude/settings.json",
            ".github/review-zones.json",
            ".github/workflows/review-zones.yml",
            "tools/check_pr_review.py",
            "game/AGENTS.md",
            "game/docs/charter.md",
            "game/docs/기획/게임-기획.md",
            "game/bgm.ogg",
            "game/소리/문.WAV",
            "game/곡.mp3",
            "game/docs/story/ch01/sample.wav",
            "game/export_presets.cfg",
            "game/scenes/title_screen.tscn",
            "game/addons/plugin.gd",
        ]
        for author, peer in [(CODE, ART), (ART, CODE)]:
            for path in paths:
                with self.subTest(author=author, path=path):
                    self.assertEqual(
                        required_reviewer(author, [path], POLICY), (peer, path)
                    )

    def test_code_owner_patterns_leave_personal_zones_open(self):
        lines = (
            ZONE_FILE.with_name("CODEOWNERS").read_text(encoding="utf-8").splitlines()
        )
        entries = [
            line.split()
            for line in lines
            if line.strip() and not line.lstrip().startswith("#")
        ]
        patterns = [pattern for pattern, *_ in entries]
        self.assertCountEqual(patterns, ["/.github/workflows/", "/.github/CODEOWNERS"])
        for _, *owners in entries:
            self.assertCountEqual(owners, [f"@{CODE}", f"@{ART}"])
        for path in ["/game/start.gd", "/game/docs/concept.md", "/game/배경/밤.png"]:
            with self.subTest(path=path):
                self.assertFalse(
                    any(
                        path.startswith(pattern)
                        if pattern.endswith("/")
                        else path == pattern
                        for pattern in patterns
                    )
                )

    def test_diff_keeps_both_names_and_filename_whitespace(self):
        paths = ["game/옛 그림.png", "game/새\n이름.gd"]
        raw = ("\0".join(paths) + "\0").encode()
        with patch("check_pr_review.subprocess.check_output", return_value=raw) as git:
            self.assertEqual(changed_paths("base", "head"), paths)
        args = git.call_args.args[0]
        for flag in ["--no-renames", "-z", "base...head"]:
            self.assertIn(flag, args)
        self.assertEqual(required_reviewer(CODE, paths, POLICY), (ART, paths[0]))
        self.assertEqual(required_reviewer(ART, paths, POLICY), (CODE, paths[1]))

    def test_unknown_author_and_empty_diff_are_not_auto_approved(self):
        with self.assertRaises(ValueError):
            required_reviewer("visitor", ["game/title.png"], POLICY)
        with self.assertRaises(ValueError):
            required_reviewer(CODE, [], POLICY)


def review(state, *, login=ART, head="current"):
    return {"state": state, "user": {"login": login}, "commit_id": head}


class ReviewTests(unittest.TestCase):
    def test_approval_must_be_from_the_peer_for_this_commit(self):
        for rows in [
            [],
            [review("COMMENTED")],
            [review("APPROVED", login=CODE)],
            [review("APPROVED", login="visitor")],
            [review("APPROVED", head="old")],
        ]:
            with self.subTest(reviews=rows):
                self.assertFalse(peer_approved(rows, ART, "current"))
        self.assertTrue(
            peer_approved([review("APPROVED", login=ART.upper())], ART, "current")
        )
        self.assertTrue(
            peer_approved([review("APPROVED", login=CODE)], CODE, "current")
        )

    def test_later_comment_keeps_the_approval(self):
        rows = [review("APPROVED"), review("COMMENTED")]
        self.assertTrue(peer_approved(rows, ART, "current"))

    def test_dismissal_or_changes_requested_clears_the_approval(self):
        for state in ["DISMISSED", "CHANGES_REQUESTED"]:
            with self.subTest(state=state):
                rows = [review("APPROVED"), review(state), review("COMMENTED")]
                self.assertFalse(peer_approved(rows, ART, "current"))
                self.assertTrue(
                    peer_approved(rows + [review("APPROVED")], ART, "current")
                )


if __name__ == "__main__":
    unittest.main()
