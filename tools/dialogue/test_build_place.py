import os
import unittest
from collections import Counter
from math import inf
from pathlib import Path
from stat import S_IREAD
from tempfile import TemporaryDirectory
from unittest.mock import call, patch

from tools.dialogue.build import GENERATED, PROGRAM, ROOT, TEXTS, place_dialogue


class PlaceDialogueRetryTests(unittest.TestCase):
    def test_retries_both_renames_before_publishing(self):
        game = Path("game")
        bundle = Path("bundle")
        destination = game / GENERATED
        work = destination.parent / ".dialogue-test"
        backup = work / "previous"
        staged = work / "dialogue"

        # 횟수 시험에서는 발행 대기 파일을 만들거나 지우지 않는다.
        with (
            patch.object(Path, "mkdir", autospec=True),
            patch.object(Path, "exists", autospec=True, return_value=True),
            patch("tools.dialogue.build.mkdtemp", return_value=str(work)),
            patch("tools.dialogue.build.shutil.copyfile"),
            patch("tools.dialogue.build.shutil.rmtree"),
            patch.object(
                Path,
                "rename",
                autospec=True,
                side_effect=[
                    PermissionError("backup: locked"),
                    PermissionError("backup: locked"),
                    None,
                    PermissionError("publish: locked"),
                    None,
                ],
            ) as rename,
            patch("tools.dialogue.build.sleep") as sleep,
        ):
            self.assertEqual(place_dialogue(bundle, game), destination)

        self.assertEqual(
            rename.call_args_list,
            [call(destination, backup)] * 3 + [call(staged, destination)] * 2,
        )
        self.assertEqual(sleep.call_count, 3)


class PlaceDialogueTests(unittest.TestCase):
    def setUp(self):
        tmp = ROOT / "build" / "tmp"
        tmp.mkdir(parents=True, exist_ok=True)
        work = Path(self.enterContext(TemporaryDirectory(dir=tmp)))
        self.game = work / "game"
        self.bundle = work / "bundle"
        self.destination = self.game / GENERATED
        self.new = {PROGRAM: b"new program", TEXTS: b"new texts"}
        self.old = {
            PROGRAM: b"old program",
            TEXTS: b"old texts",
            "imports/old.import": b"old import",
        }
        for directory, files in ((self.bundle, self.new), (self.destination, self.old)):
            for name, data in files.items():
                path = directory / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(data)

    def lock_renames(self, **failures):
        rename = Path.rename
        calls = Counter()

        def rename_with_locks(source, target):
            if source == self.destination:
                step = "backup"
            elif source.name == "previous":
                step = "restore"
            elif source.name == "recovery":
                step = "recover"
            else:
                step = "publish"
            calls[step] += 1
            if calls[step] <= failures.get(step, 0):
                raise PermissionError(f"{step}: locked")
            return rename(source, target)

        self.enterContext(
            patch.object(Path, "rename", autospec=True, side_effect=rename_with_locks)
        )
        self.enterContext(patch("tools.dialogue.build.sleep"))
        return calls

    def assert_contents(self, directory, expected):
        self.assertEqual(
            {
                file.relative_to(directory).as_posix(): file.read_bytes()
                for file in directory.rglob("*")
                if file.is_file()
            },
            expected,
        )

    def assert_no_work_directory(self):
        self.assertEqual(set(self.destination.parent.iterdir()), {self.destination})

    def test_replaces_previous_bundle_and_cleans_work_directory(self):
        self.assertEqual(place_dialogue(self.bundle, self.game), self.destination)
        self.assert_contents(self.destination, self.new)
        self.assert_no_work_directory()

    def test_restores_previous_bundle_when_publication_stays_locked(self):
        calls = self.lock_renames(publish=inf, restore=1)
        with self.assertRaisesRegex(PermissionError, "publish: locked"):
            place_dialogue(self.bundle, self.game)
        self.assertGreater(calls["publish"], 1)
        self.assertEqual(calls["restore"], 2)
        self.assert_contents(self.destination, self.old)
        self.assert_no_work_directory()

    def test_keeps_previous_bundle_when_backup_stays_locked(self):
        calls = self.lock_renames(backup=inf)
        with self.assertRaisesRegex(PermissionError, "backup: locked"):
            place_dialogue(self.bundle, self.game)
        self.assertGreater(calls["backup"], 1)
        self.assertEqual(calls["publish"], 0)
        self.assert_contents(self.destination, self.old)
        self.assert_no_work_directory()

    def test_restores_a_copy_when_previous_cannot_be_renamed(self):
        calls = self.lock_renames(publish=inf, restore=inf)
        with self.assertRaisesRegex(PermissionError, "publish: locked"):
            place_dialogue(self.bundle, self.game)
        self.assertGreater(calls["restore"], 1)
        self.assertEqual(calls["recover"], 1)
        self.assert_contents(self.destination, self.old)
        self.assert_no_work_directory()

    def test_keeps_backup_when_restoration_and_recovery_fail(self):
        self.lock_renames(publish=inf, restore=inf, recover=inf)
        with self.assertRaisesRegex(PermissionError, "restore: locked") as raised:
            place_dialogue(self.bundle, self.game)
        self.assertIn("recover: locked", "\n".join(raised.exception.__notes__))
        (backup,) = self.destination.parent.glob(".dialogue-*/previous")
        self.assert_contents(backup, self.old)

    def assert_publishes_with_read_only_previous_entry(self, name):
        (self.destination / name).chmod(S_IREAD)
        self.assertEqual(place_dialogue(self.bundle, self.game), self.destination)
        self.assert_contents(self.destination, self.new)
        self.assert_no_work_directory()

    def test_cleans_read_only_files_from_previous_bundle(self):
        self.assert_publishes_with_read_only_previous_entry("imports/old.import")

    @unittest.skipUnless(os.name == "nt", "Windows read-only directory attribute")
    def test_cleans_read_only_previous_bundle_directory(self):
        self.assert_publishes_with_read_only_previous_entry(".")

    @unittest.skipUnless(os.name == "nt", "Windows read-only directory attribute")
    def test_cleans_read_only_nested_directories_from_previous_bundle(self):
        empty = self.destination / "imports" / "empty"
        empty.mkdir()
        empty.chmod(S_IREAD)
        self.assert_publishes_with_read_only_previous_entry("imports")
