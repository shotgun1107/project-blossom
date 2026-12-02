import csv
import json
import shutil
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

from tools.dialogue.build import (
    GENERATED,
    PROGRAM,
    TEXTS,
    build_dialogue,
    place_dialogue,
)
from tools.dialogue.loader import DialogueError

FIXTURES = Path(__file__).parent / "fixtures" / "build"


class BuildTests(unittest.TestCase):
    def setUp(self):
        root = Path(__file__).resolve().parents[2]
        tmp = root / "build" / "tmp"
        tmp.mkdir(parents=True, exist_ok=True)
        work = Path(self.enterContext(TemporaryDirectory(dir=tmp)))
        self.game = work / "game"
        self.output = work / "build" / "dialogue"
        self.destination = self.game / GENERATED
        for name in ("인물", "상태", "자원"):
            self.write(f"정의/{name}.yml", "{}\n")
        self.write("장면/시작.yml", "- 서술: 인사\n- 서술: 마무리\n- 엔딩: 끝\n")
        self.write("글/ko/끝.yml", "마무리: 여기까지.\n")
        shutil.copyfile(
            FIXTURES / "여러줄.yml", self.game / "대본" / "글" / "ko" / "여러줄.yml"
        )

    def write(self, relative, contents):
        path = self.game / "대본" / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(contents, encoding="utf-8", newline="\n")

    def test_build_writes_validated_json_and_korean_csv(self):
        bundle = build_dialogue(self.game, self.output)
        again = build_dialogue(self.game, self.output)
        for name in (PROGRAM, TEXTS):
            self.assertEqual((bundle / name).read_bytes(), (again / name).read_bytes())
        program = json.loads((bundle / PROGRAM).read_bytes())
        self.assertEqual(program["entry"], "시작")
        self.assertEqual(program["scenes"]["시작"][0]["글"], "인사")
        with (bundle / TEXTS).open(encoding="utf-8", newline="") as stream:
            self.assertEqual(
                list(csv.reader(stream)),
                [
                    ["keys", "ko"],
                    ["마무리", "여기까지."],
                    ["인사", '"안녕," 하고 말했다.\n두 번째 줄이다.'],
                ],
            )

    def test_invalid_script_stops_before_writing_bundle(self):
        self.write("장면/시작.yml", "- 이동: 미정\n")
        with self.assertRaisesRegex(DialogueError, "시작.yml.*미정"):
            build_dialogue(self.game, self.output)
        self.assertFalse(self.output.exists())
        self.assertFalse(self.destination.exists())

    def test_placing_a_fresh_bundle_removes_old_generated_files(self):
        self.destination.mkdir(parents=True)
        (self.destination / "texts.ko.translation").touch()
        bundle = build_dialogue(self.game, self.output)
        self.assertEqual(place_dialogue(bundle, self.game), self.destination)
        self.assertEqual({p.name for p in self.destination.iterdir()}, {PROGRAM, TEXTS})
        for name in (PROGRAM, TEXTS):
            self.assertEqual(
                (bundle / name).read_bytes(), (self.destination / name).read_bytes()
            )

    def test_placing_incomplete_bundle_fails_before_publication(self):
        for missing in (PROGRAM, TEXTS):
            with self.subTest(missing=missing):
                bundle = build_dialogue(self.game, self.output)
                (bundle / missing).unlink()
                with self.assertRaises(FileNotFoundError):
                    place_dialogue(bundle, self.game)
                self.assertFalse(self.destination.exists())


if __name__ == "__main__":
    unittest.main()
