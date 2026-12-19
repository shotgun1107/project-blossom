import shutil
import tempfile
import unittest
from pathlib import Path

from .compiler import compile_dialogue

ROOT = Path(__file__).resolve().parents[2]
FIXTURE = "tests/dialogue/fixtures/investigation_checkpoint"
SCENE = f"{FIXTURE}/investigation.tscn"
ASSET = "대본/정의/시연/ferry.tres"
PROGRAM = ROOT / "game" / FIXTURE / "program.json"
SOURCES = {
    "정의/인물.yml": "{}",
    "정의/상태.yml": "점수: {타입: 정수, 기본값: 0, 최소: 0, 최대: 5}",
    "정의/자원.yml": f"시험배경: {{종류: 배경, 경로: res://{ASSET}}}",
    "정의/모듈.yml": f"""\
시험조사:
  씬: res://{SCENE}
  인자형: {{현장: 정수}}
  대사조각: [필수조각, 선택조각]
  결과형: {{점수: {{타입: 정수, 허용값: [2, 5]}}}}
  결과: [{{점수: 2}}, {{점수: 5}}]
  저장판: 1
""",
    "정의/현장조사.yml": """\
시험조사:
  번호: 7
  배경: 시험배경
  영역:
    - {ID: A, 사각형: [0, 0, 500, 1000], 조각: 필수조각}
    - {ID: B, 사각형: [500, 0, 500, 1000], 조각: 선택조각}
  완료: {필수: [A]}
  반환표: [{확인: [A], 행: 0}, {확인: [A, B], 행: 1}]
""",
    "장면/시작.yml": """\
- 서술: 진입글
- 플레이: {모듈: 시험조사, 인자: {현장: 7}, 받기: {점수: {더함: 점수}}}
- 분기:
    - {조건: 점수 == 5, 이동: 둘다확인}
    - {이동: 필수확인}
""",
    "장면/조각/선택조각.yml": "- 서술: 선택글",
    "장면/조각/필수조각.yml": "- 서술: 필수글",
    "장면/필수확인.yml": "- 서술: 필수후속글\n- 엔딩: 필수엔딩",
    "장면/둘다확인.yml": "- 서술: 둘다후속글\n- 엔딩: 둘다엔딩",
    "글/ko/시험.yml": """\
진입글: 조사를 시작한다.
선택글: 선착장이 비어 있다.
필수글: 나룻배를 찾았다.
필수후속글: 배에 오른다.
둘다후속글: 배에 올라 출발을 준비한다.
""",
}


def compile_fixture():
    temp = ROOT / "build" / "tmp"
    temp.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=temp) as directory:
        game = Path(directory)
        for name in (SCENE, ASSET):
            path = game / name
            path.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / "game" / name, path)
        for name, source in SOURCES.items():
            path = game / "대본" / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(source, encoding="utf-8", newline="\n")
        return compile_dialogue(game)


class InvestigationCheckpointTests(unittest.TestCase):
    def test_godot_fixture_is_compiled_from_the_registered_investigation(self):
        self.assertEqual(PROGRAM.read_bytes(), compile_fixture())


if __name__ == "__main__":
    # python -B -m tools.dialogue.test_investigation_checkpoint
    PROGRAM.write_bytes(compile_fixture())
