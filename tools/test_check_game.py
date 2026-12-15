from pathlib import Path
from tempfile import TemporaryDirectory
from unittest import TestCase
from unittest.mock import patch

from tools import check_game


class DialogueRouteTests(TestCase):
    def setUp(self):
        tmp = check_game.BUILD / "tmp"
        tmp.mkdir(parents=True, exist_ok=True)
        self.root = Path(self.enterContext(TemporaryDirectory(dir=tmp)))
        self.log = self.root / "check.log"
        self.source = self.root / "game"
        self.fixture = self.source / "tests/dialogue/fixtures/showcase"
        self.enterContext(patch.object(check_game, "ROOT", self.root))
        self.run = self.enterContext(patch.object(check_game, "run"))

    def test_sample_replaces_the_entire_script_only_in_its_own_copy(self):
        for folder, name in ((self.source, "본편"), (self.fixture, "견본")):
            script = folder / "대본"
            script.mkdir(parents=True)
            (script / f"{name}.yml").touch()
        stale = self.source / "generated/dialogue"
        stale.mkdir(parents=True)
        (stale / "program.json").touch()

        main, data, _ = check_game.prepare_game(self.root / "main", self.log)
        sample, sample_data, _ = check_game.prepare_game(
            self.root / "sample", self.log, sample=True
        )
        self.assertNotEqual(data, sample_data)
        for game, name in ((main, "본편"), (sample, "견본")):
            self.assertEqual(
                [p.name for p in (game / "대본").iterdir()], [f"{name}.yml"]
            )
            self.assertFalse((game / "generated/dialogue/program.json").exists())
            self.assertFalse((game / self.fixture.relative_to(self.source)).exists())

    def test_missing_sample_never_falls_back_to_main(self):
        (self.source / "대본").mkdir(parents=True)
        with self.assertRaises(FileNotFoundError):
            check_game.prepare_game(self.root / "sample", self.log, sample=True)
        self.run.assert_not_called()

    def test_successful_exit_without_the_pack_ending_fails(self):
        pack = self.root / "blossom.pck"
        self.run.return_value = "시작 씬 한국어 번역 확인\n"
        with self.assertRaisesRegex(ValueError, "지정한 엔딩"):
            check_game.check_main_route(
                "godot", pack, self.source, self.root, {}, self.log
            )
        command = self.run.call_args.args[1]
        self.assertEqual(command[command.index("--main-pack") + 1], str(pack))
