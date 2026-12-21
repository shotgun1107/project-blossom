import csv
import json
import shutil
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

from tools.dialogue.build import (
    GENERATED,
    PROGRAM,
    SEARCH,
    TEXTS,
    build_dialogue,
    place_dialogue,
)
from tools.dialogue.compiler import compile_dialogue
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

    def test_search_plan_keeps_program_bytes_and_missing_key_error(self):
        self.write("정의/상태.yml", "기록: {타입: 논리, 기본값: false}")
        original = compile_dialogue(self.game)
        placed = place_dialogue(build_dialogue(self.game, self.output), self.game)
        self.assertEqual((placed / PROGRAM).read_bytes(), original)
        plan = json.loads((placed / SEARCH).read_bytes())
        self.assertEqual(plan["live"]["scenes"], {"시작": []})

        self.write("장면/시작.yml", "- 서술: 빠진키\n- 엔딩: 끝\n")
        with self.assertRaisesRegex(DialogueError, "빠진키") as before:
            compile_dialogue(self.game)
        with self.assertRaises(DialogueError) as after:
            build_dialogue(self.game, self.output)
        self.assertEqual(str(after.exception), str(before.exception))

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

    def test_matches_original_program_and_csv_bytes(self):
        # 원문을 세 번 읽던 빌드의 출력. 인용 부호와 마지막 LF까지 비교한다.
        program = (
            '{"assets":{},"characters":{},"entry":"시작","format":0,'
            '"scenes":{"시작":[{"op":"대사","글":"인사","인물":null},'
            '{"op":"대사","글":"마무리","인물":null},{"op":"엔딩","값":"끝"}]},'
            '"variables":{}}\n'
        ).encode()
        texts = (
            'keys,ko\n"마무리","여기까지."\n'
            '"인사","""안녕,"" 하고 말했다.\n두 번째 줄이다."\n'
        ).encode()
        bundle = build_dialogue(self.game, self.output)
        self.assertEqual(compile_dialogue(self.game), program)
        self.assertEqual((bundle / PROGRAM).read_bytes(), program)
        self.assertEqual((bundle / TEXTS).read_bytes(), texts)

    def test_original_error_order_and_key_and_value_locations(self):
        root = self.game / "대본" / "글" / "ko"
        first = root / "끝.yml"
        later = root / "하위" / "뒤.yaml"
        self.write("글/ko/끝.yml", '\n마무리:\n  "앞 {누구}"\n')
        self.write("글/ko/여러줄.yml", '인사: "뒤 {다른}"\n')
        # 여러 오류가 함께 있으면 중복 정의, 미사용 키, 치환 순으로 보고한다.
        cases = [
            (
                "\n# 설명\n마무리: 중복\n인사: 중복\n",
                f"{later}:3:1 ($.마무리) 원문 키 '마무리'가 {first}:2:1 ($.마무리)에 "
                "이미 정의됐습니다. 중복 정의를 지우거나 키를 바꾸세요.",
            ),
            (
                "\n미사용: 남음\n",
                f"{later}:2:1 ($.미사용) 원문 키 '미사용'를 쓰는 곳이 없습니다. "
                "대사, 선택지, 인물 이름에서 쓰거나 원문에서 지우세요.",
            ),
            (
                "{}\n",
                f"{first}:3:3 ($.마무리) 글 안 3번째 문자의 치환 자리 "
                "'{누구}'에 정의되지 않은 인물 ID '누구'가 있습니다.",
            ),
        ]
        for source, expected in cases:
            with self.subTest(source=source):
                self.write("글/ko/하위/뒤.yaml", source)
                with self.assertRaises(DialogueError) as caught:
                    build_dialogue(self.game, self.output)
                self.assertEqual(str(caught.exception), expected)
                self.assertFalse(self.output.exists())

    def test_name_particle_error_points_to_both_values(self):
        root = self.game / "대본" / "글" / "ko"
        self.write("정의/인물.yml", "설화: {이름: 이름, 표정: [], 설명: 손님}\n")
        self.write("글/ko/끝.yml", '\n마무리:\n  "앞 {설화:이/가}"\n')
        self.write("글/ko/하위/뒤.yaml", "이름:\n  Alex\n")
        with self.assertRaises(DialogueError) as caught:
            build_dialogue(self.game, self.output)
        self.assertEqual(
            str(caught.exception),
            f"{root / '끝.yml'}:3:3 ($.마무리) 글 안 3번째 문자의 치환 자리 "
            "'{설화:이/가}'에서 받침을 판단할 수 없습니다. "
            f"{root / '하위' / '뒤.yaml'}:2:3 ($.이름)의 이름 'Alex'은 한글 음절로 끝나야 합니다.",
        )

    def test_edits_after_read_apply_next_build_and_failure_keeps_bundle(self):
        root = self.game / "대본" / "글" / "ko"
        reads = []
        read_bytes = Path.read_bytes

        def edit_after_read(path):
            data = read_bytes(path)
            if root in path.parents:
                reads.append(path)
                if path == root / "끝.yml":
                    self.write("글/ko/끝.yml", '마무리: "{미등록}"\n')
            return data

        with patch.object(Path, "read_bytes", edit_after_read):
            bundle = build_dialogue(self.game, self.output)
        self.assertCountEqual(reads, [root / "끝.yml", root / "여러줄.yml"])
        place_dialogue(bundle, self.game)
        previous = {name: (bundle / name).read_bytes() for name in (PROGRAM, TEXTS)}
        self.assertIn('"마무리","여기까지."\n'.encode(), previous[TEXTS])

        with self.assertRaisesRegex(DialogueError, "끝.yml.*미등록"):
            build_dialogue(self.game, self.output)
        self.assertEqual(list(self.output.iterdir()), [bundle])
        for name, data in previous.items():
            self.assertEqual((bundle / name).read_bytes(), data)
            self.assertEqual((self.destination / name).read_bytes(), data)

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
