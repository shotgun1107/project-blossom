import hashlib
import json
import unittest
from pathlib import Path

from .search import compile_search

FIXTURE = (
    Path(__file__).resolve().parents[2]
    / "game/tests/dialogue/fixtures/search/reduce.json"
)


class SearchTests(unittest.TestCase):
    def test_godot_uses_compiled_plan(self):
        fixture = json.loads(FIXTURE.read_bytes())
        program = json.dumps(fixture["program"], ensure_ascii=False).encode()
        plan = json.loads(compile_search(program))
        self.assertEqual(plan["program_sha256"], hashlib.sha256(program).hexdigest())
        self.assertEqual(plan["live"], fixture["live"])

    def test_additions_and_nested_conditions_are_reads(self):
        program = {
            "variables": dict.fromkeys("가나다라마바"),
            "scenes": {
                "입구": [{"op": "이동", "값": "계산"}],
                "계산": [
                    {"op": "더함", "값": {"가": 1}},
                    {"op": "플레이", "값": {"받기": {"점수": {"더함": "나"}}}},
                    {
                        "op": "선택",
                        "값": [
                            {
                                "글": "결정",
                                "조건": [
                                    "or",
                                    ["==", "다", True],
                                    [
                                        "and",
                                        ["==", "라", True],
                                        ["==", "단서.표식", True],
                                    ],
                                ],
                                "더함": {"마": 1},
                            }
                        ],
                    },
                    {"op": "설정", "값": {"바": True}},
                    {"op": "엔딩", "값": "끝"},
                ],
            },
        }
        live = json.loads(compile_search(json.dumps(program).encode()))["live"]
        self.assertEqual(live["scenes"]["입구"], list("가나다라마"))
        self.assertEqual(live["clues"], ["표식"])
