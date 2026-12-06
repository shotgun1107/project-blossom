"""현장조사 정의를 검사하고 가능한 모든 종료 집합의 반환 행을 정한다."""

from itertools import combinations
from pathlib import Path
from typing import TypedDict

from .loader import (
    DialogueError,
    FieldPath,
    SourceLocation,
    YamlDocument,
    YamlValue,
    load_yaml,
)
from .module_schema import Module
from .schema import _id, _integer, _mapping, _record, _string


class Area(TypedDict):
    ID: str
    사각형: list[int]
    조각: str


class ReturnRow(TypedDict):
    확인: list[str]
    행: int


class Investigation(TypedDict):
    모듈: str
    배경: str
    영역: list[Area]
    완료: dict[str, list[str]]
    반환표: list[ReturnRow]


def _rectangle(doc: YamlDocument, field: FieldPath, value: YamlValue) -> list[int]:
    if not isinstance(value, list) or len(value) != 4:
        raise DialogueError(
            doc.location(field), "사각형은 [x, y, 너비, 높이] 배열이어야 합니다."
        )
    x, y, w, h = [_integer(doc, (*field, i), item) for i, item in enumerate(value)]
    if min(x, y) < 0 or min(w, h) <= 0 or max(x + w, y + h) > 1000:
        raise DialogueError(
            doc.location(field),
            "사각형은 양의 너비와 높이를 가지며 0~1000 배경 안에 들어야 합니다.",
        )
    return [x, y, w, h]


def _overlaps(a: list[int], b: list[int]) -> bool:
    x, y, w, h = a
    u, v, p, q = b
    return max(x, u) < min(x + w, u + p) and max(y, v) < min(y + h, v + q)


def _areas(
    doc: YamlDocument, field: FieldPath, value: YamlValue, fragments: list[str]
) -> list[Area]:
    if not isinstance(value, list) or not 2 <= len(value) <= 4:
        raise DialogueError(doc.location(field), "영역은 2~4개를 배열로 쓰세요.")
    areas: dict[str, Area] = {}
    for i, item in enumerate(value):
        path = (*field, i)
        record = _record(doc, path, item, ("ID", "사각형", "조각"))
        id_field = (*path, "ID")
        area_id = _id(doc, id_field, _string(doc, id_field, record["ID"]))
        if area_id in areas:
            raise DialogueError(
                doc.location(id_field), f"영역 ID {area_id!r}가 중복됩니다."
            )
        rect_field = (*path, "사각형")
        rect = _rectangle(doc, rect_field, record["사각형"])
        for other in areas.values():
            if _overlaps(rect, other["사각형"]):
                raise DialogueError(
                    doc.location(rect_field),
                    f"영역 {area_id!r}와 {other['ID']!r}가 겹칩니다.",
                )
        fragment_field = (*path, "조각")
        fragment = _string(doc, fragment_field, record["조각"])
        if fragment not in fragments:
            raise DialogueError(
                doc.location(fragment_field),
                f"조각 {fragment!r}이 해당 모듈에 등록되지 않았습니다.",
            )
        areas[area_id] = {"ID": area_id, "사각형": rect, "조각": fragment}
    return list(areas.values())


def _area_set(
    doc: YamlDocument, field: FieldPath, value: YamlValue, ids: list[str]
) -> frozenset[str]:
    if not isinstance(value, list) or not value:
        raise DialogueError(doc.location(field), "영역 ID를 하나 이상 배열로 쓰세요.")
    selected: set[str] = set()
    for i, item in enumerate(value):
        path = (*field, i)
        area_id = _string(doc, path, item)
        if area_id not in ids:
            raise DialogueError(
                doc.location(path), f"영역 ID {area_id!r}가 정의되지 않았습니다."
            )
        if area_id in selected:
            raise DialogueError(
                doc.location(path), f"영역 ID {area_id!r}가 중복됩니다."
            )
        selected.add(area_id)
    return frozenset(selected)


def _return_rows(
    doc: YamlDocument,
    field: FieldPath,
    value: YamlValue,
    ids: list[str],
    required: frozenset[str],
    row_count: int,
) -> list[ReturnRow]:
    if not isinstance(value, list):
        raise DialogueError(
            doc.location(field),
            "반환표에 {확인: [영역 ID, …], 행: 번호} 배열을 쓰세요.",
        )
    optional = [area_id for area_id in ids if area_id not in required]
    # 마지막 필수 조각 직전까지 읽은 선택 조각이 어떤 부분집합이든 종료할 수 있다.
    remaining = {
        required.union(subset)
        for size in range(len(optional) + 1)
        for subset in combinations(optional, size)
    }
    rows: list[ReturnRow] = []
    used_rows: set[int] = set()
    for i, item in enumerate(value):
        path = (*field, i)
        record = _record(doc, path, item, ("확인", "행"))
        checked_field = (*path, "확인")
        checked = _area_set(doc, checked_field, record["확인"], ids)
        if not required <= checked:
            raise DialogueError(
                doc.location(checked_field),
                "필수 영역이 없어 도달 불가능한 종료 집합입니다.",
            )
        if checked not in remaining:
            raise DialogueError(
                doc.location(checked_field), "이미 반환표에 있는 종료 집합입니다."
            )
        remaining.remove(checked)
        row_field = (*path, "행")
        row = _integer(doc, row_field, record["행"])
        if not 0 <= row < row_count:
            raise DialogueError(
                doc.location(row_field),
                f"선언된 결과 행 번호 0~{row_count - 1}를 쓰세요.",
            )
        used_rows.add(row)
        rows.append(
            {"확인": [area_id for area_id in ids if area_id in checked], "행": row}
        )
    if remaining:
        missing = ", ".join(
            str(list(group)) for group in sorted(tuple(sorted(s)) for s in remaining)
        )
        raise DialogueError(doc.location(field), f"반환표에 빠진 종료 집합: {missing}")
    unused = sorted(set(range(row_count)) - used_rows)
    if unused:
        raise DialogueError(
            doc.location(field), f"반환표에서 도달 불가능한 선언 결과 행: {unused}"
        )
    return rows


def load_investigations(
    directory: Path, modules: dict[str, Module], assets: dict[str, dict[str, str]]
) -> dict[int, Investigation]:
    path = directory / "현장조사.yml"
    try:
        path.lstat()
    except FileNotFoundError:
        return {}
    except OSError as exc:
        raise DialogueError(
            SourceLocation(path), "현장조사 정의 파일을 확인할 수 없습니다."
        ) from exc
    doc = load_yaml(path)
    investigations: dict[int, Investigation] = {}
    for name, value in _mapping(doc, (), doc.data).items():
        field = (name,)
        module = modules.get(name)
        if module is None or module["인자형"] != {"현장": "정수"}:
            raise DialogueError(
                doc.location(field, key=True),
                f"{name!r} 모듈을 인자형 {{현장: 정수}}로 등록하세요.",
            )
        record = _record(doc, field, value, ("번호", "배경", "영역", "완료", "반환표"))
        number_field = (*field, "번호")
        number = _integer(doc, number_field, record["번호"])
        if number <= 0 or number in investigations:
            raise DialogueError(
                doc.location(number_field), "번호는 중복 없는 양의 정수여야 합니다."
            )
        asset_field = (*field, "배경")
        asset = _string(doc, asset_field, record["배경"])
        if asset not in assets or assets[asset]["종류"] != "배경":
            raise DialogueError(
                doc.location(asset_field), f"{asset!r}은 등록된 배경 자원이 아닙니다."
            )
        areas = _areas(doc, (*field, "영역"), record["영역"], module["대사조각"])
        ids = [area["ID"] for area in areas]
        completion = record["완료"]
        completion_field = (*field, "완료")
        if completion == "전부":
            required = frozenset(ids)
        else:
            required = _area_set(
                doc,
                (*completion_field, "필수"),
                _record(doc, completion_field, completion, ("필수",))["필수"],
                ids,
            )
        investigations[number] = {
            "모듈": name,
            "배경": asset,
            "영역": areas,
            "완료": {"필수": [area_id for area_id in ids if area_id in required]},
            "반환표": _return_rows(
                doc,
                (*field, "반환표"),
                record["반환표"],
                ids,
                required,
                len(module["결과"]),
            ),
        }
    return investigations
