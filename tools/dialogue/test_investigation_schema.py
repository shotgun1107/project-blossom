import json
import tempfile
import unittest
from itertools import combinations
from pathlib import Path

from .compiler import compile_dialogue
from .loader import DialogueError

TEMP = Path(__file__).resolve().parents[2] / "build" / "tmp"
SITE = "정의/현장조사.yml"
MODULE = "정의/모듈.yml"
ENTRY = "장면/시작.yml"
DEFINITION = (Path(__file__).parent / "fixtures/investigation/현장조사.yml").read_text(
    encoding="utf-8"
)
REGISTRATION = """\
시험조사:
  씬: res://test.tscn
  인자형: {현장: 정수}
  대사조각: [시험가, 시험나]
  결과형: {발견: {타입: 논리, 허용값: [false, true]}}
  결과: [{발견: false}, {발견: true}]
  저장판: 1
"""
PLAY = """\
- 플레이: {모듈: 시험조사, 인자: {현장: 7}, 받기: {발견: {설정: 발견}}}
- 엔딩: 마침
"""


class InvestigationSchemaTests(unittest.TestCase):
    def setUp(self):
        TEMP.mkdir(parents=True, exist_ok=True)
        directory = tempfile.TemporaryDirectory(dir=TEMP)
        self.addCleanup(directory.cleanup)
        self.game = Path(directory.name)
        (self.game / "test.tscn").write_text(
            '[gd_scene format=3]\n\n[node name="TestSite" type="Node"]\n',
            encoding="utf-8",
        )
        for file, source in {
            "정의/인물.yml": "{}",
            "정의/상태.yml": "발견: {타입: 논리, 기본값: false}",
            "정의/자원.yml": "조사배경: {종류: 배경, 경로: res://test.tscn}\n소리: {종류: 효과음, 경로: res://test.tscn}",
            "글/ko/시험.yml": "첫줄: 첫 영역\n둘째줄: 두 번째 영역",
            "장면/조각/시험가.yml": "- 서술: 첫줄",
            "장면/조각/시험나.yml": "- 서술: 둘째줄",
            ENTRY: PLAY,
            MODULE: REGISTRATION,
            SITE: DEFINITION,
        }.items():
            self.write(file, source)

    def write(self, file, source):
        path = self.game / "대본" / file
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(source, encoding="utf-8", newline="\n")
        return path

    def rejected(self, file, source, field, message):
        path = self.write(file, source)
        with self.assertRaisesRegex(DialogueError, message) as caught:
            compile_dialogue(self.game)
        location = caught.exception.location
        self.assertEqual((location.file, location.field), (path, field))
        self.assertGreater(location.line, 0)
        self.assertGreater(location.column, 0)

    def test_compiles_required_with_touching_edges_and_preserves_module_rows(self):
        program = json.loads(compile_dialogue(self.game))
        self.assertEqual(
            program["investigations"],
            {
                "7": {
                    "모듈": "시험조사",
                    "배경": "조사배경",
                    "영역": [
                        {"ID": "B", "사각형": [500, 100, 500, 900], "조각": "시험나"},
                        {"ID": "A", "사각형": [0, 100, 500, 900], "조각": "시험가"},
                    ],
                    "완료": {"필수": ["A"]},
                    "반환표": [{"확인": ["A"], "행": 0}, {"확인": ["B", "A"], "행": 1}],
                }
            },
        )
        self.assertEqual(
            program["modules"]["시험조사"]["결과"], [{"발견": False}, {"발견": True}]
        )
        self.assertEqual(program["scenes"]["시작"][0]["값"]["인자"], {"현장": 7})

    def test_compiles_all_with_one_result_and_omits_optional_table_if_absent(self):
        self.write(MODULE, REGISTRATION.replace(", {발견: true}", ""))
        path = self.write(
            SITE,
            DEFINITION.replace("{필수: [A]}", "전부").split("  반환표:")[0]
            + "  반환표: [{확인: [A, B], 행: 0}]\n",
        )
        site = json.loads(compile_dialogue(self.game))["investigations"]["7"]
        self.assertEqual(site["완료"], {"필수": ["B", "A"]})
        self.assertEqual(site["반환표"], [{"확인": ["B", "A"], "행": 0}])
        path.unlink()
        self.write(MODULE, REGISTRATION.replace("현장:", "층:"))
        self.write(ENTRY, PLAY.replace("현장:", "층:"))
        self.assertNotIn("investigations", json.loads(compile_dialogue(self.game)))

    def test_compiles_all_eight_terminal_sets_with_shared_result_rows(self):
        source = DEFINITION.replace(
            "  완료:",
            "    - {ID: C, 사각형: [0, 0, 500, 100], 조각: 시험가}\n    - {ID: D, 사각형: [500, 0, 500, 100], 조각: 시험나}\n  완료:",
        )
        groups = [group for size in range(4) for group in combinations("BCD", size)]
        rows = [
            f"    - {{확인: [A{''.join(', ' + area for area in group)}], 행: {len(group) % 2}}}\n"
            for group in groups
        ]
        self.write(SITE, source.split("  반환표:")[0] + "  반환표:\n" + "".join(rows))
        table = json.loads(compile_dialogue(self.game))["investigations"]["7"]["반환표"]
        self.assertEqual(
            {frozenset(row["확인"]): row["행"] for row in table},
            {frozenset(("A", *group)): len(group) % 2 for group in groups},
        )

    def test_rejects_invalid_areas_with_field_locations(self):
        first_area = "    - {ID: B, 사각형: [500, 100, 500, 900], 조각: 시험나}\n"
        for old, new, field, message in [
            (first_area, "", ("영역",), "2~4"),
            (first_area, first_area * 4, ("영역",), "2~4"),
            ("ID: A", "ID: B", ("영역", 1, "ID"), "중복"),
            (
                "[500, 100, 500, 900]",
                "[499, 100, 500, 900]",
                ("영역", 1, "사각형"),
                "겹칩니다",
            ),
            (
                "[500, 100, 500, 900]",
                "[501, 100, 500, 900]",
                ("영역", 0, "사각형"),
                "0~1000",
            ),
            (
                "[500, 100, 500, 900]",
                "[500, 100, 0, 900]",
                ("영역", 0, "사각형"),
                "양의",
            ),
            (
                "조각: 시험가",
                "조각: 시작",
                ("영역", 1, "조각"),
                "모듈에 등록되지 않았습니다",
            ),
            ("배경: 조사배경", "배경: 다른배경", ("배경",), "배경 자원"),
            ("배경: 조사배경", "배경: 소리", ("배경",), "배경 자원"),
        ]:
            with self.subTest(new=new):
                self.rejected(
                    SITE, DEFINITION.replace(old, new), ("시험조사", *field), message
                )

    def test_rejects_invalid_completion_and_return_rows(self):
        for old, new, field, message in [
            ("필수: [A]", "필수: []", ("완료", "필수"), "하나 이상"),
            ("필수: [A]", "필수: [A, A]", ("완료", "필수", 1), "중복"),
            ("필수: [A]", "필수: [C]", ("완료", "필수", 0), "정의되지 않았습니다"),
            ("    - {확인: [A, B], 행: 1}\n", "", ("반환표",), "빠진 종료 집합"),
            (
                "확인: [A]",
                "확인: [B]",
                ("반환표", 0, "확인"),
                "도달 불가능한 종료 집합",
            ),
            ("확인: [A]", "확인: [B, A]", ("반환표", 1, "확인"), "이미 반환표에 있는"),
            ("행: 1", "행: 2", ("반환표", 1, "행"), "선언된 결과 행 번호"),
            ("행: 1", "행: 0", ("반환표",), "도달 불가능한 선언 결과 행"),
        ]:
            with self.subTest(new=new):
                self.rejected(
                    SITE, DEFINITION.replace(old, new), ("시험조사", *field), message
                )

    def test_rejects_calls_using_another_sites_number(self):
        self.write(
            MODULE, REGISTRATION + REGISTRATION.replace("시험조사:", "둘째조사:")
        )
        other = DEFINITION.replace("시험조사:", "둘째조사:").replace(
            "번호: 7", "번호: 8"
        )
        self.write(SITE, DEFINITION + other)
        sites = json.loads(compile_dialogue(self.game))["investigations"]
        self.assertEqual(
            {key: site["모듈"] for key, site in sites.items()},
            {"7": "시험조사", "8": "둘째조사"},
        )
        self.rejected(
            ENTRY,
            PLAY.replace("현장: 7", "현장: 8"),
            (0, "플레이", "인자", "현장"),
            "현장 번호는 7",
        )
        self.rejected(
            SITE,
            DEFINITION + other.replace("번호: 8", "번호: 7"),
            ("둘째조사", "번호"),
            "중복 없는 양의 정수",
        )

    def test_rejects_calls_to_same_scene_without_its_own_definition(self):
        self.write(
            MODULE, REGISTRATION + REGISTRATION.replace("시험조사:", "둘째조사:")
        )
        play = PLAY.replace("모듈: 시험조사", "모듈: 둘째조사")
        for number in (8, 7):
            with self.subTest(number=number):
                self.rejected(
                    ENTRY,
                    play.replace("현장: 7", f"현장: {number}"),
                    (0, "플레이", "인자", "현장"),
                    "둘째조사.*현장조사.yml",
                )

    def test_other_scene_can_use_same_argument_name_and_number(self):
        (self.game / "other.tscn").write_bytes((self.game / "test.tscn").read_bytes())
        other = REGISTRATION.replace("시험조사:", "일반모듈:").replace(
            "test.tscn", "other.tscn"
        )
        self.write(MODULE, REGISTRATION + other)
        self.write(ENTRY, PLAY.replace("모듈: 시험조사", "모듈: 일반모듈"))
        compiled = json.loads(compile_dialogue(self.game))["scenes"]["시작"][0]["값"]
        self.assertEqual(compiled["모듈"], "일반모듈")
        self.assertEqual(compiled["인자"], {"현장": 7})

    def test_rejects_unregistered_module_and_wrong_arg_type(self):
        self.rejected(
            SITE,
            DEFINITION.replace("시험조사:", "미등록:"),
            ("미등록",),
            "모듈을 인자형",
        )
        self.rejected(
            SITE,
            DEFINITION.replace("번호: 7", "번호: 0"),
            ("시험조사", "번호"),
            "양의 정수",
        )
        self.write(MODULE, REGISTRATION.replace("현장: 정수", "현장: 논리"))
        self.rejected(SITE, DEFINITION, ("시험조사",), "모듈을 인자형")
