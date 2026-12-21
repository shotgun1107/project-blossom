import json
import shutil
import tempfile
import unittest
from pathlib import Path

from .compiler import compile_dialogue
from .loader import DialogueError

TEMP = Path(__file__).resolve().parents[2] / "build" / "tmp"
MODULE = "정의/모듈.yml"
STATE = "정의/상태.yml"
ENTRY = "장면/시작.yml"
FRAGMENT = "장면/조각/안내.yml"
STATES = """\
시험.노드: {타입: 문자열열거, 허용값: [처음, 나루, 객잔], 기본값: 처음}
호감: {타입: 정수, 기본값: 1, 최소: 0, 최대: 64}
기록: {타입: 논리, 기본값: false}
"""
REGISTRATION = """\
지도:
  씬: res://map.tscn
  인자형: {층: 정수, 단서표시: 논리}
  대사조각: [안내]
  결과형:
    노드: {타입: 문자열열거, 허용값: [나루, 객잔]}
    변화: {타입: 정수, 허용값: [0, 1]}
    기록: {타입: 논리, 허용값: [false, true]}
  결과:
    - {노드: 나루, 변화: 1, 기록: true}
    - {노드: 객잔, 변화: 0, 기록: false}
  저장판: 1
"""
PLAY = """\
- 설정: {시험.노드: 처음}
- 플레이:
    모듈: 지도
    인자: {층: +2, 단서표시: false}
    받기:
      노드: {설정: 시험.노드}
      변화: {더함: 호감}
      기록: {설정: 기록}
- 분기:
    - {조건: '시험.노드 == "나루" and 시험.노드!="객잔"', 이동: 마침}
    - {이동: 마침}
"""


class ModuleSchemaTests(unittest.TestCase):
    def setUp(self):
        TEMP.mkdir(parents=True, exist_ok=True)
        directory = tempfile.TemporaryDirectory(dir=TEMP)
        self.addCleanup(directory.cleanup)
        self.game = Path(directory.name)
        (self.game / "map.tscn").write_text(
            '[gd_scene format=3]\n\n[node name="TestMap" type="Node"]\n',
            encoding="utf-8",
        )
        for file, source in {
            "정의/인물.yml": "설화: {이름: 인물이름, 표정: [], 설명: 시험}",
            "정의/자원.yml": "{}",
            STATE: STATES,
            MODULE: REGISTRATION,
            "글/ko/시험.yml": "인물이름: 설화\n첫줄: 지도 안내\n다음줄: 나루와 객잔",
            ENTRY: PLAY,
            "장면/마침.yml": "- 엔딩: 마침",
            FRAGMENT: "- 설화: 첫줄\n- 서술: 다음줄",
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
        return location

    def test_compiles_exact_rows_typed_call_and_fragment_lines(self):
        program = json.loads(compile_dialogue(self.game))
        module = program["modules"]["지도"]
        self.assertEqual(module["대사조각"], ["안내"])
        self.assertEqual(module["저장판"], 1)
        self.assertEqual(
            module["결과"],
            [
                {"노드": "나루", "변화": 1, "기록": True},
                {"노드": "객잔", "변화": 0, "기록": False},
            ],
        )
        self.assertIs(type(module["결과"][0]["변화"]), int)
        self.assertIs(module["결과"][0]["기록"], True)
        self.assertEqual(
            program["variables"]["시험.노드"]["허용값"], ["처음", "나루", "객잔"]
        )
        setup, play, branch = program["scenes"]["시작"]
        self.assertEqual(setup["값"], {"시험.노드": "처음"})
        self.assertEqual(
            play,
            {
                "op": "플레이",
                "값": {
                    "모듈": "지도",
                    "인자": {"층": 2, "단서표시": False},
                    "받기": {
                        "노드": {"설정": "시험.노드"},
                        "변화": {"더함": "호감"},
                        "기록": {"설정": "기록"},
                    },
                },
            },
        )
        self.assertIs(play["값"]["인자"]["단서표시"], False)
        self.assertEqual(
            branch["값"][0]["조건"],
            ["and", ["==", "시험.노드", "나루"], ["!=", "시험.노드", "객잔"]],
        )
        self.assertEqual(
            program["scenes"]["안내"],
            [
                {"op": "대사", "인물": "설화", "글": "첫줄"},
                {"op": "대사", "인물": None, "글": "다음줄"},
            ],
        )

    def test_moving_a_v0_scene_to_the_fragment_folder_preserves_bytes(self):
        fixture = Path(__file__).parent / "fixtures" / "compile" / "valid"
        game = self.game / "v0"
        shutil.copytree(fixture, game)
        scenes = game / "대본" / "장면"
        original = scenes / "후속" / "가_결말.yml"
        target = scenes / "조각" / original.name
        target.parent.mkdir()
        before = compile_dialogue(game)
        original.rename(target)
        self.assertEqual(compile_dialogue(game), before)

    def test_moving_a_registered_fragment_preserves_bytes(self):
        original = self.game / "대본" / FRAGMENT
        target = original.parent.parent / "후속" / original.name
        target.parent.mkdir()
        before = compile_dialogue(self.game)
        original.rename(target)
        self.assertEqual(compile_dialogue(self.game), before)
        self.rejected(ENTRY, "- 이동: 안내", (0, "이동"), "조각이 아닌")

    def test_module_clue_and_stage_effect_compile_together(self):
        self.write("글/ko/단서.yml", "발견: 발견한 단서")
        self.write("정의/전역단서.yml", "발견: {타입: 논리, 기본값: false}")
        defaults = (
            Path(__file__).parent / "fixtures" / "stage_effect" / "연출기본값.yml"
        )
        self.write("정의/연출기본값.yml", defaults.read_text(encoding="utf-8"))
        self.write(
            ENTRY,
            "- 무대 연출: {종류: 흔들림, 시간: 0}\n"
            + PLAY.replace('시험.노드!="객잔"', "단서.발견 == true"),
        )
        self.write("장면/마침.yml", "- 단서획득: 발견\n- 엔딩: 마침")
        program = json.loads(compile_dialogue(self.game))
        self.assertIn("지도", program["modules"])
        self.assertIn("발견", program["clues"])
        self.assertEqual(program["stage_defaults"], {"music_volume": 100})
        self.assertNotIn("단서.발견", program["variables"])
        effect, _, play, branch = program["scenes"]["시작"]
        self.assertEqual(
            effect,
            {
                "op": "무대 연출",
                "값": {"종류": "흔들림", "시간": 0, "폭": 2, "기다림": False},
            },
        )
        self.assertEqual((play["op"], play["값"]["모듈"]), ("플레이", "지도"))
        self.assertEqual(
            branch["값"][0]["조건"],
            ["and", ["==", "시험.노드", "나루"], ["==", "단서.발견", True]],
        )
        self.assertEqual(program["scenes"]["마침"][0], {"op": "단서획득", "값": "발견"})

    def test_accepts_64_rows_but_reports_the_65th(self):
        def source(count):
            return (
                "지도:\n  씬: res://map.tscn\n  인자형: {}\n"
                + f"  결과형:\n    변화: {{타입: 정수, 허용값: {list(range(count))}}}\n  결과:\n"
                + "".join(f"    - {{변화: {n}}}\n" for n in range(count))
                + "  저장판: 1\n"
            )

        self.write(
            ENTRY,
            "- 플레이: {모듈: 지도, 인자: {}, 받기: {변화: {더함: 호감}}}",
        )
        self.write(MODULE, source(64))
        program = json.loads(compile_dialogue(self.game))
        self.assertEqual(
            program["modules"]["지도"]["결과"], [{"변화": n} for n in range(64)]
        )
        self.assertEqual(program["modules"]["지도"]["대사조각"], [])
        self.assertEqual(program["scenes"]["시작"][0]["값"]["인자"], {})
        location = self.rejected(MODULE, source(65), ("지도", "결과", 64), "64행")
        self.assertEqual(
            source(65).splitlines()[location.line - 1].strip(), "- {변화: 64}"
        )

    def test_rejects_incomplete_duplicate_or_invalid_results(self):
        for old, new, path, message in [
            ("  결과:", "  기타:", ("기타",), "허용되지"),
            (
                "  결과:\n    - {노드: 나루, 변화: 1, 기록: true}\n    - {노드: 객잔, 변화: 0, 기록: false}",
                "  결과: []",
                ("결과",),
                "하나 이상",
            ),
            (", 기록: true}", "}", ("결과", 0, "기록"), "필수 필드"),
            (
                "변화: 1, 기록",
                "변화: 1, 추가: 2, 기록",
                ("결과", 0, "추가"),
                "허용되지",
            ),
            (
                "노드: 객잔, 변화: 0, 기록: false",
                "기록: true, 변화: +01, 노드: 나루",
                ("결과", 1),
                "같은 행",
            ),
            (
                "노드: 나루, 변화: 1",
                "노드: 다른곳, 변화: 1",
                ("결과", 0, "노드"),
                "허용값",
            ),
            ("변화: 1, 기록", "변화: false, 기록", ("결과", 0, "변화"), "십진 정수"),
            ("[0, 1]", "[0, +00]", ("결과형", "변화", "허용값", 1), "중복"),
            ("[false, true]", "[]", ("결과형", "기록", "허용값"), "하나 이상"),
        ]:
            with self.subTest(new=new):
                self.rejected(
                    MODULE, REGISTRATION.replace(old, new), ("지도", *path), message
                )
        without_rows = REGISTRATION.split("  결과:")[0] + "  저장판: 1"
        self.rejected(MODULE, without_rows, ("지도", "결과"), "필수 필드")

    def test_rejects_bad_registrations_and_calls(self):
        for old, new, path, message in [
            ("[안내]", "[없는조각]", ("대사조각", 0), "대사 조각.*없습니다"),
            (
                "res://map.tscn",
                "res://missing.tscn",
                ("씬",),
                "파일을 찾을 수 없습니다",
            ),
            ("층: 정수", "층: 문자열열거", ("인자형", "층"), "타입"),
        ]:
            with self.subTest(new=new):
                self.rejected(
                    MODULE, REGISTRATION.replace(old, new), ("지도", *path), message
                )
        self.write(MODULE, REGISTRATION)
        for old, new, path, message in [
            ("모듈: 지도", "모듈: 누락", ("모듈",), "모듈.*없습니다"),
            ("    인자: {층: +2, 단서표시: false}\n", "", ("인자",), "필수 필드"),
            ("층: +2, ", "", ("인자", "층"), "필수 필드"),
            ("층: +2", "층: true", ("인자", "층"), "십진 정수"),
            ("층: +2", "층: 2, 알수없음: 3", ("인자", "알수없음"), "허용되지"),
            ("      기록: {설정: 기록}\n", "", ("받기", "기록"), "필수 필드"),
            (
                "기록: {설정: 기록}",
                "기록: {설정: 시험.노드}",
                ("받기", "기록", "설정"),
                "중복",
            ),
            (
                "기록: {설정: 기록}",
                "기록: {설정: 단서.기록}",
                ("받기", "기록", "설정"),
                "일반 상태",
            ),
            (
                "기록: {설정: 기록}",
                "기록: {더함: 기록}",
                ("받기", "기록", "더함"),
                "정수",
            ),
            (
                "기록: {설정: 기록}",
                "기록: {설정: 기록, 더함: 기록}",
                ("받기", "기록"),
                "하나만",
            ),
        ]:
            with self.subTest(new=new):
                self.rejected(
                    ENTRY, PLAY.replace(old, new), (1, "플레이", *path), message
                )

    def test_rejects_invalid_enum_states_assignments_and_conditions(self):
        for old, new, path, message in [
            ("기본값: 처음", "기본값: 잘못", ("기본값",), "허용값"),
            ("처음, 나루, 객잔", "처음, 나루, 나루", ("허용값", 2), "중복"),
            ("처음, 나루, 객잔", "처음, 다른.나루", ("허용값", 1), "ID"),
        ]:
            with self.subTest(new=new):
                self.rejected(
                    STATE, STATES.replace(old, new), ("시험.노드", *path), message
                )
        self.write(STATE, STATES)
        for old, new, message in [
            ('== "나루"', '== "미선언"', "허용값"),
            ('== "나루"', '< "나루"', "순서 비교"),
            ('== "나루"', "== 나루", "리터럴"),
            ('== "나루"', "== true", "타입"),
            ('== "나루"', '== "시험.나루"', "리터럴"),
        ]:
            with self.subTest(new=new):
                self.rejected(
                    ENTRY, PLAY.replace(old, new), (2, "분기", 0, "조건"), message
                )
        self.rejected(
            ENTRY,
            PLAY.replace("시험.노드: 처음", "시험.노드: 미선언"),
            (0, "설정", "시험.노드"),
            "허용값",
        )
        self.rejected(
            ENTRY,
            PLAY.replace("- 설정:", "- 더함:"),
            (0, "더함", "시험.노드"),
            "더할 수 없습니다",
        )
        self.write(STATE, STATES.replace(", 나루", ""))
        self.rejected(ENTRY, PLAY, (1, "플레이", "받기", "노드", "설정"), "허용값")
        self.write(STATE, STATES.replace("최소: 0", "최소: 1"))
        self.rejected(
            ENTRY,
            PLAY.replace("더함: 호감", "설정: 호감"),
            (1, "플레이", "받기", "변화", "설정"),
            "범위",
        )

    def test_rejects_non_dialogue_fragments_and_jumps_to_fragments(self):
        for op, argument in [
            ("선택", "[]"),
            ("이동", "마침"),
            ("설정", "{}"),
            ("플레이", "{}"),
            ("단서획득", "발견"),
            ("무대 연출", "{종류: 흔들림, 시간: 0}"),
            ("엔딩", "끝"),
        ]:
            with self.subTest(op=op):
                location = self.rejected(
                    FRAGMENT, f"- {op}: {argument}\n", (0, op), "대사와 서술만"
                )
                self.assertEqual((location.line, location.column), (1, 3))
        self.rejected(FRAGMENT, "[]", (), "1개 이상")
        self.rejected(FRAGMENT, "- 서술: 미선언", (0, "서술"), "원문 키")
        self.write(FRAGMENT, "- 설화: 첫줄\n- 서술: 다음줄")
        self.rejected(ENTRY, "- 이동: 안내", (0, "이동"), "조각이 아닌")
        self.rejected(
            ENTRY,
            PLAY.replace("이동: 마침", "이동: 안내"),
            (2, "분기", 0, "이동"),
            "조각이 아닌",
        )
        self.write(MODULE, REGISTRATION.replace("[안내]", "[시작]"))
        self.rejected(ENTRY, PLAY, (), "본편 시작 장면")
