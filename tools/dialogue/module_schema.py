"""플레이 모듈 등록과 대본의 호출을 실행용 값으로 변환한다."""

from collections.abc import Collection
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
from .schema import (
    _CLUE_PREFIX,
    Literal,
    Variable,
    _allowed_values,
    _asset_path,
    _check_assignment,
    _id,
    _integer,
    _literal,
    _mapping,
    _record,
    _string,
)

_ARG_TYPES = {"정수", "논리"}
_RESULT_TYPES = {*_ARG_TYPES, "문자열열거"}
_MAX_RESULTS = 64


class ResultField(TypedDict):
    타입: str
    허용값: list[Literal]


class Module(TypedDict):
    씬: str
    인자형: dict[str, str]
    대사조각: list[str]
    결과형: dict[str, ResultField]
    결과: list[dict[str, Literal]]
    저장판: int


def _kind(
    doc: YamlDocument, field: FieldPath, value: YamlValue, allowed: set[str]
) -> str:
    kind = _string(doc, field, value)
    if kind not in allowed:
        raise DialogueError(
            doc.location(field),
            f"타입 {kind!r}은 쓸 수 없습니다. {', '.join(sorted(allowed))} 중 하나를 쓰세요.",
        )
    return kind


def _result_rows(
    doc: YamlDocument,
    field: FieldPath,
    value: YamlValue,
    result_type: dict[str, ResultField],
) -> list[dict[str, Literal]]:
    if not isinstance(value, list) or not value:
        raise DialogueError(
            doc.location(field), "결과 행을 하나 이상 담은 배열이 필요합니다."
        )
    if len(value) > _MAX_RESULTS:
        raise DialogueError(
            doc.location((*field, _MAX_RESULTS)),
            f"결과는 {_MAX_RESULTS}행까지 선언할 수 있습니다.",
        )
    rows: list[dict[str, Literal]] = []
    seen: set[tuple[Literal, ...]] = set()
    for index, item in enumerate(value):
        path = (*field, index)
        record = _record(doc, path, item, tuple(result_type))
        row: dict[str, Literal] = {}
        for name, definition in result_type.items():
            cell = (*path, name)
            parsed = _literal(doc, cell, record[name], definition["타입"])
            if parsed not in definition["허용값"]:
                raise DialogueError(
                    doc.location(cell), f"결과값 {parsed!r}이 허용값에 없습니다."
                )
            row[name] = parsed
        identity = tuple(row.values())
        if identity in seen:
            raise DialogueError(doc.location(path), "이미 선언한 결과와 같은 행입니다.")
        seen.add(identity)
        rows.append(row)
    return rows


def load_modules(game_dir: Path, scenes: Collection[str]) -> dict[str, Module]:
    path = game_dir / "대본" / "정의" / "모듈.yml"
    try:
        path.lstat()
    except FileNotFoundError:
        return {}
    except OSError as exc:
        raise DialogueError(
            SourceLocation(path), "모듈 정의 파일을 확인할 수 없습니다."
        ) from exc
    doc = load_yaml(path)
    modules: dict[str, Module] = {}
    for name, value in _mapping(doc, (), doc.data).items():
        field = (name,)
        _id(doc, field, name, key=True)
        record = _record(
            doc,
            field,
            value,
            ("씬", "인자형", "결과형", "결과", "저장판"),
            ("대사조각",),
        )
        scene_field = (*field, "씬")
        scene = _string(doc, scene_field, record["씬"])
        _asset_path(doc, scene_field, scene, game_dir)
        if Path(scene).suffix.lower() not in {".tscn", ".scn"}:
            raise DialogueError(
                doc.location(scene_field),
                "Godot 씬 파일(.tscn 또는 .scn)을 지정하세요.",
            )

        args_field = (*field, "인자형")
        args = {}
        for arg, kind in _mapping(doc, args_field, record["인자형"]).items():
            item = (*args_field, arg)
            _id(doc, item, arg, key=True)
            args[arg] = _kind(doc, item, kind, _ARG_TYPES)

        lines_field = (*field, "대사조각")
        lines = record.get("대사조각", [])
        if not isinstance(lines, list):
            raise DialogueError(
                doc.location(lines_field), "대사조각은 ID 배열이어야 합니다."
            )
        fragment_ids = []
        for index, item in enumerate(lines):
            location = (*lines_field, index)
            fragment = _id(doc, location, _string(doc, location, item))
            if fragment not in scenes:
                raise DialogueError(
                    doc.location(location),
                    f"대사 조각 {fragment!r}이 없습니다. 장면 파일의 확장자를 뺀 이름을 쓰세요.",
                )
            fragment_ids.append(fragment)

        result_field = (*field, "결과형")
        result_type: dict[str, ResultField] = {}
        for key, item in _mapping(doc, result_field, record["결과형"]).items():
            cell = (*result_field, key)
            _id(doc, cell, key, key=True)
            definition = _record(doc, cell, item, ("타입", "허용값"))
            kind = _kind(doc, (*cell, "타입"), definition["타입"], _RESULT_TYPES)
            allowed = _allowed_values(
                doc, (*cell, "허용값"), definition["허용값"], kind
            )
            result_type[key] = {"타입": kind, "허용값": allowed}
        modules[name] = {
            "씬": scene,
            "인자형": args,
            "대사조각": fragment_ids,
            "결과형": result_type,
            "결과": _result_rows(doc, (*field, "결과"), record["결과"], result_type),
            "저장판": _integer(doc, (*field, "저장판"), record["저장판"]),
        }
    return modules


def compile_play(
    doc: YamlDocument,
    field: FieldPath,
    value: YamlValue,
    modules: dict[str, Module],
    variables: dict[str, Variable],
    *,
    investigation_numbers: dict[str, int | None],
) -> dict[str, object]:
    record = _record(doc, field, value, ("모듈", "인자", "받기"))
    module_field = (*field, "모듈")
    name = _string(doc, module_field, record["모듈"])
    if name not in modules:
        raise DialogueError(
            doc.location(module_field),
            f"모듈 {name!r}이 없습니다. 모듈.yml에 등록된 ID를 쓰세요.",
        )
    module = modules[name]
    args_field = (*field, "인자")
    args = _record(doc, args_field, record["인자"], tuple(module["인자형"]))
    receive_field = (*field, "받기")
    receive = _record(doc, receive_field, record["받기"], tuple(module["결과형"]))
    targets: set[str] = set()
    bindings: dict[str, dict[str, str]] = {}
    for key, item in receive.items():
        path = (*receive_field, key)
        binding = _mapping(doc, path, item)
        if len(binding) != 1 or not binding.keys() <= {"설정", "더함"}:
            raise DialogueError(
                doc.location(path), "받기에는 설정 또는 더함 하나만 쓰세요."
            )
        op, raw_state = next(iter(binding.items()))
        location = (*path, op)
        state = _string(doc, location, raw_state)
        if state.startswith(_CLUE_PREFIX):
            raise DialogueError(
                doc.location(location),
                "단서에는 받을 수 없습니다. 일반 상태 ID를 쓰세요.",
            )
        variable = variables.get(state)
        if variable is None:
            raise DialogueError(
                doc.location(location),
                f"상태 {state!r}이 없습니다. 상태.yml에 선언된 ID를 쓰세요.",
            )
        if state in targets:
            raise DialogueError(
                doc.location(location), f"받기 대상 {state!r}이 중복됩니다."
            )
        targets.add(state)
        kind = module["결과형"][key]["타입"]
        if op == "더함":
            if kind != "정수" or variable["타입"] != "정수":
                raise DialogueError(
                    doc.location(location),
                    "더함은 정수 결과와 정수 상태에만 쓸 수 있습니다.",
                )
        elif kind != variable["타입"]:
            raise DialogueError(
                doc.location(location),
                f"받기 대상은 결과와 같은 {kind} 상태여야 합니다.",
            )
        else:
            # 가산의 범위는 실행 시점의 상태에 따라 달라진다. 대입은 결과 행만으로 검사한다.
            for row in module["결과"]:
                _check_assignment(doc, location, variable, row[key])
        bindings[key] = {op: state}
    compiled_args = {
        arg: _literal(doc, (*args_field, arg), args[arg], kind)
        for arg, kind in module["인자형"].items()
    }
    if name in investigation_numbers:
        number = investigation_numbers[name]
        location = doc.location((*args_field, "현장") if "현장" in args else args_field)
        if number is None:
            raise DialogueError(
                location, f"{name!r} 모듈의 정의가 없습니다. 현장조사.yml에 추가하세요."
            )
        if compiled_args["현장"] != number:
            raise DialogueError(
                location, f"{name!r} 모듈의 현장 번호는 {number}입니다."
            )
    return {
        "모듈": name,
        "인자": compiled_args,
        "받기": bindings,
    }
