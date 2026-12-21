"""인물·상태·전역 단서·자원 정의와 글 파일의 스키마."""

import re
from collections.abc import Collection
from dataclasses import dataclass, replace
from pathlib import Path
from typing import cast

from .loader import (
    DialogueError,
    FieldPath,
    SourceLocation,
    YamlDocument,
    YamlValue,
    load_yaml,
)

_ID_PART = r"[가-힣A-Za-z][가-힣A-Za-z0-9_]*"
_ID = re.compile(_ID_PART)
_STATE_ID = re.compile(rf"{_ID_PART}(?:\.{_ID_PART})*")
_DECIMAL = re.compile(r"[+-]?[0-9]+")
_CLUE_PREFIX = "단서."
_RESERVED = frozenset(
    "서술 배경 음악 효과음 등장 퇴장 설정 더함 분기 이동 선택 엔딩 단서획득 카드획득 플레이 복귀점 강제회귀".split()
)
_ASSET_COMMANDS = {"배경", "음악", "효과음"}
_ASSET_KINDS = _ASSET_COMMANDS | {"소품"}
_LOGICAL = {"true": True, "false": False}

Character = dict[str, str | list[str] | dict[str, str]]
Literal = str | int | bool
Variable = dict[str, Literal | list[Literal]]


@dataclass(frozen=True)
class Definitions:
    characters: dict[str, Character]
    variables: dict[str, Variable]
    assets: dict[str, dict[str, str]]
    clues: dict[str, dict[str, str | bool]]


def _mapping(
    doc: YamlDocument, field: FieldPath, value: YamlValue
) -> dict[str, YamlValue]:
    if not isinstance(value, dict):
        raise DialogueError(
            doc.location(field), "매핑이 필요합니다. 키: 값 형식으로 작성하세요."
        )
    return value


def _string(doc: YamlDocument, field: FieldPath, value: YamlValue) -> str:
    if not isinstance(value, str):
        raise DialogueError(
            doc.location(field),
            "스칼라 문자열이 필요합니다. 배열이나 매핑을 단일 값으로 바꾸세요.",
        )
    return value


def _id(
    doc: YamlDocument,
    field: FieldPath,
    value: str,
    *,
    state: bool = False,
    key: bool = False,
) -> str:
    pattern = _STATE_ID if state else _ID
    if not pattern.fullmatch(value):
        hint = " 상태 ID의 각 조각은 점으로 연결하세요." if state else ""
        raise DialogueError(
            doc.location(field, key=key),
            f"ID {value!r}의 형식이 잘못됐습니다. 한글 음절이나 영문자로 시작하고 이후에는 숫자와 밑줄도 쓸 수 있습니다.{hint}",
        )
    return value


def _fields(
    doc: YamlDocument,
    record: dict[str, YamlValue],
    field: FieldPath,
    *required: str,
    optional: tuple[str, ...] = (),
    missing_on_key: bool = True,
) -> None:
    allowed = (*required, *optional)
    for name in record:
        if name not in allowed:
            raise DialogueError(
                doc.location((*field, name), key=True),
                f"허용되지 않는 필드입니다. {', '.join(allowed)}만 쓰세요.",
            )
    for name in required:
        if name not in record:
            location = doc.location(field, key=missing_on_key)
            if not missing_on_key:
                location = replace(location, field=(*field, name))
            raise DialogueError(
                location, f"필수 필드 {name!r}이 빠졌습니다. 이 항목에 추가하세요."
            )


def _record(
    doc: YamlDocument,
    field: FieldPath,
    value: YamlValue,
    required: tuple[str, ...],
    optional: tuple[str, ...] = (),
) -> dict[str, YamlValue]:
    record = _mapping(doc, field, value)
    _fields(doc, record, field, *required, optional=optional, missing_on_key=False)
    return record


def validate_characters(
    doc: YamlDocument, game_dir: Path | None = None
) -> dict[str, Character]:
    characters: dict[str, Character] = {}
    for actor, value in _mapping(doc, (), doc.data).items():
        _id(doc, (actor,), actor, key=True)
        if actor in _RESERVED:
            raise DialogueError(
                doc.location((actor,), key=True),
                "인물 ID가 명령 예약어입니다. 다른 인물 ID를 쓰세요.",
            )
        record = _mapping(doc, (actor,), value)
        _fields(doc, record, (actor,), "이름", "표정", "설명", optional=("그림",))

        name_field = (actor, "이름")
        name = _id(doc, name_field, _string(doc, name_field, record["이름"]))
        poses = record["표정"]
        if not isinstance(poses, list):
            raise DialogueError(
                doc.location((actor, "표정")),
                "표정 목록은 배열이어야 합니다. 표정 ID를 배열로 작성하세요.",
            )
        pose_ids = []
        for index, pose in enumerate(poses):
            field = (actor, "표정", index)
            pose_ids.append(_id(doc, field, _string(doc, field, pose)))
        description = _string(doc, (actor, "설명"), record["설명"])
        characters[actor] = {"이름": name, "표정": pose_ids, "설명": description}
        if "그림" in record:
            pictures = {}
            root = game_dir or doc.location().file.resolve().parents[2]
            for pose, raw in _mapping(doc, (actor, "그림"), record["그림"]).items():
                picture_field = (actor, "그림", pose)
                if pose not in pose_ids:
                    raise DialogueError(
                        doc.location(picture_field, key=True),
                        f"{actor!r}의 표정 목록에 없는 그림입니다. 등록한 표정 ID를 쓰세요.",
                    )
                path = _string(doc, picture_field, raw)
                _asset_path(doc, picture_field, path, root)
                pictures[pose] = path
            characters[actor]["그림"] = pictures
    return characters


def _integer(doc: YamlDocument, field: FieldPath, value: YamlValue) -> int:
    literal = _string(doc, field, value)
    if not _DECIMAL.fullmatch(literal):
        raise DialogueError(
            doc.location(field), "십진 정수 형식이 아닙니다. 부호와 0~9 숫자만 쓰세요."
        )
    digits = literal.lstrip("+-").lstrip("0") or "0"
    # 자리 수부터 검사해 Python의 긴 문자열 정수 변환 제한보다 먼저 진단한다.
    if len(digits) <= 10:
        number = int(("-" if literal.startswith("-") else "") + digits)
        if -(2**31) <= number < 2**31:
            return number
    raise DialogueError(
        doc.location(field),
        "32비트 정수 범위를 벗어났습니다. -2147483648~2147483647 사이 값을 쓰세요.",
    )


def _literal(
    doc: YamlDocument, field: FieldPath, value: YamlValue, kind: str
) -> Literal:
    if kind == "정수":
        return _integer(doc, field, value)
    text = _string(doc, field, value)
    if kind == "문자열열거":
        return _id(doc, field, text)
    if text not in _LOGICAL:
        raise DialogueError(
            doc.location(field),
            "논리값 형식이 아닙니다. 소문자 true 또는 false를 쓰세요.",
        )
    return _LOGICAL[text]


def _allowed_values(
    doc: YamlDocument, field: FieldPath, value: YamlValue, kind: str
) -> list[Literal]:
    if not isinstance(value, list) or not value:
        raise DialogueError(
            doc.location(field), "허용값을 하나 이상 담은 배열이 필요합니다."
        )
    seen: set[Literal] = set()
    values: list[Literal] = []
    for index, item in enumerate(value):
        path = (*field, index)
        parsed = _literal(doc, path, item, kind)
        if parsed in seen:
            raise DialogueError(doc.location(path), f"허용값 {parsed!r}이 중복됩니다.")
        seen.add(parsed)
        values.append(parsed)
    return values


def _check_assignment(
    doc: YamlDocument, field: FieldPath, definition: Variable, value: Literal
) -> None:
    if definition["타입"] == "정수":
        minimum = cast(int, definition["최소"])
        maximum = cast(int, definition["최대"])
        if not minimum <= cast(int, value) <= maximum:
            raise DialogueError(
                doc.location(field),
                f"설정값 {value}이 범위를 벗어났습니다. {minimum}~{maximum} 사이 값을 쓰세요.",
            )
    elif definition["타입"] == "문자열열거" and value not in cast(
        list[Literal], definition["허용값"]
    ):
        raise DialogueError(
            doc.location(field), f"설정값 {value!r}이 허용값에 없습니다."
        )


def validate_variables(
    doc: YamlDocument, clue_ids: Collection[str] = ()
) -> dict[str, Variable]:
    variables: dict[str, Variable] = {}
    for state, value in _mapping(doc, (), doc.data).items():
        if state.startswith(_CLUE_PREFIX):
            raise DialogueError(
                doc.location((state,), key=True),
                "단서.는 전역 단서의 예약 접두어입니다. 상태 ID에 쓸 수 없습니다.",
            )
        _id(doc, (state,), state, state=True, key=True)
        record = _mapping(doc, (state,), value)
        if "타입" not in record:
            raise DialogueError(
                doc.location((state,), key=True),
                "필수 필드 '타입'이 빠졌습니다. 정수, 논리, 문자열열거 중 하나를 지정하세요.",
            )
        kind = _string(doc, (state, "타입"), record["타입"])
        if kind == "정수":
            _fields(
                doc,
                record,
                (state,),
                "타입",
                "기본값",
                "최소",
                "최대",
                optional=("범위",),
            )
            default = _integer(doc, (state, "기본값"), record["기본값"])
            minimum = _integer(doc, (state, "최소"), record["최소"])
            maximum = _integer(doc, (state, "최대"), record["최대"])
            if minimum > maximum:
                raise DialogueError(
                    doc.location((state, "최소")),
                    "최소가 최대보다 큽니다. 최소를 최대 이하로 고치세요.",
                )
            if not minimum <= default <= maximum:
                raise DialogueError(
                    doc.location((state, "기본값")),
                    "기본값이 범위를 벗어났습니다. 최소와 최대 사이 값을 쓰세요.",
                )
            variables[state] = {
                "타입": kind,
                "기본값": default,
                "최소": minimum,
                "최대": maximum,
            }
        elif kind in {"논리", "문자열열거"}:
            extra = ("허용값",) if kind == "문자열열거" else ()
            _fields(doc, record, (state,), "타입", "기본값", *extra, optional=("범위",))
            default = _literal(doc, (state, "기본값"), record["기본값"], kind)
            definition: Variable = {"타입": kind, "기본값": default}
            if kind == "문자열열거":
                allowed = _allowed_values(
                    doc, (state, "허용값"), record["허용값"], kind
                )
                if default not in allowed:
                    raise DialogueError(
                        doc.location((state, "기본값")),
                        f"기본값 {default!r}이 허용값에 없습니다.",
                    )
                definition["허용값"] = allowed
            variables[state] = definition
        else:
            raise DialogueError(
                doc.location((state, "타입")),
                f"상태 타입 {kind!r}을 알 수 없습니다. 정수, 논리, 문자열열거 중 하나를 쓰세요.",
            )
        if "범위" in record:
            field = (state, "범위")
            if _string(doc, field, record["범위"]) != "회차":
                raise DialogueError(
                    doc.location(field),
                    "상태 범위는 회차만 허용합니다. 일반 상태는 범위를 생략하세요.",
                )
            if state in clue_ids:
                raise DialogueError(
                    doc.location((state,), key=True),
                    f"회차 상태 {state!r}의 ID가 전역 단서와 겹칩니다.",
                )
            variables[state]["범위"] = "회차"
    return variables


def validate_clues(doc: YamlDocument) -> dict[str, dict[str, str | bool]]:
    clues: dict[str, dict[str, str | bool]] = {}
    for clue, value in _mapping(doc, (), doc.data).items():
        field = (clue,)
        if len(clues) >= 5:
            raise DialogueError(
                doc.location(field, key=True),
                "전역 단서는 최대 5개까지 선언할 수 있습니다.",
            )
        _id(doc, field, clue, key=True)
        record = _mapping(doc, field, value)
        _fields(doc, record, field, "타입", "기본값")
        kind_field = (*field, "타입")
        if _string(doc, kind_field, record["타입"]) != "논리":
            raise DialogueError(
                doc.location(kind_field), "전역 단서의 타입은 논리만 허용합니다."
            )
        default_field = (*field, "기본값")
        if _string(doc, default_field, record["기본값"]) != "false":
            raise DialogueError(
                doc.location(default_field), "전역 단서의 기본값은 false만 허용합니다."
            )
        clues[clue] = {"타입": "논리", "기본값": False}
    return clues


def load_clues(directory: Path) -> dict[str, dict[str, str | bool]]:
    doc = load_clue_document(directory)
    return validate_clues(doc) if doc else {}


def load_clue_document(directory: Path) -> YamlDocument | None:
    file = directory / "전역단서.yml"
    try:
        file.lstat()
    except FileNotFoundError:
        return None
    except OSError as exc:
        raise DialogueError(
            SourceLocation(file),
            "전역 단서 파일을 확인할 수 없습니다. 위치와 권한을 확인하세요.",
        ) from exc
    return load_yaml(file)


def _find_asset(
    game_dir: Path, parts: list[str], location: SourceLocation
) -> str | None:
    root = game_dir.resolve()
    target = root
    for part in parts:
        if not target.is_dir():
            return None
        names = {entry.name for entry in target.iterdir()}
        if part not in names:
            folded = part.casefold()
            matches = sorted(name for name in names if name.casefold() == folded)
            if not matches:
                return None
            if len(matches) > 1:
                choices = ", ".join(repr(name) for name in matches)
                raise DialogueError(
                    location,
                    f"{part!r}와 대소문자만 다른 이름이 여럿입니다. {choices} 중 실제 이름을 쓰세요.",
                )
            part = matches[0]
        target /= part
        if not target.resolve().is_relative_to(root):
            return None
    if target.is_file():
        return "res://" + target.relative_to(root).as_posix()
    return None


def _asset_path(
    doc: YamlDocument, field: FieldPath, value: str, game_dir: Path
) -> None:
    location = doc.location(field)
    prefix, separator, relative = value.partition("://")
    parts = relative.split("/")
    if (
        prefix != "res"
        or not separator
        or any(part in {"", ".", ".."} for part in parts)
        or any(char in relative for char in "\\:\x00")
    ):
        raise DialogueError(
            location,
            "자원 경로 형식이 잘못됐습니다. res://폴더/파일 형식으로 game/ 안의 파일을 지정하세요.",
        )
    try:
        actual = _find_asset(game_dir, parts, location)
    except (OSError, RuntimeError) as exc:
        raise DialogueError(
            location,
            "자원 파일을 확인할 수 없습니다. game/ 안의 읽을 수 있는 파일을 지정하세요.",
        ) from exc
    if actual is None:
        raise DialogueError(
            location,
            "game/ 안에서 해당 자원 파일을 찾을 수 없습니다. 경로를 고치거나 파일을 추가하세요.",
        )
    if actual != value:
        raise DialogueError(
            location,
            f"자원 경로의 대소문자가 실제 이름과 다릅니다. {actual!r}을 쓰세요.",
        )


def validate_assets(doc: YamlDocument, game_dir: Path) -> dict[str, dict[str, str]]:
    assets: dict[str, dict[str, str]] = {}
    for asset, value in _mapping(doc, (), doc.data).items():
        _id(doc, (asset,), asset, key=True)
        record = _mapping(doc, (asset,), value)
        _fields(doc, record, (asset,), "종류", "경로")
        kind_field = (asset, "종류")
        kind = _string(doc, kind_field, record["종류"])
        if kind not in _ASSET_KINDS:
            raise DialogueError(
                doc.location(kind_field),
                f"자원 종류 {kind!r}을 알 수 없습니다. 배경, 음악, 효과음, 소품 중 하나를 쓰세요.",
            )
        path_field = (asset, "경로")
        path = _string(doc, path_field, record["경로"])
        _asset_path(doc, path_field, path, game_dir)
        assets[asset] = {"종류": kind, "경로": path}
    return assets


def validate_texts(doc: YamlDocument) -> dict[str, str]:
    texts: dict[str, str] = {}
    for key, value in _mapping(doc, (), doc.data).items():
        _id(doc, (key,), key, key=True)
        text = _string(doc, (key,), value)
        if not text:
            raise DialogueError(
                doc.location((key,)), "글이 비어 있습니다. 텍스트를 입력하세요."
            )
        texts[key] = text
    return texts


def load_definitions(game_dir: Path | str) -> Definitions:
    game_dir = Path(game_dir)
    directory = game_dir / "대본" / "정의"
    clues = load_clues(directory)
    return Definitions(
        characters=validate_characters(load_yaml(directory / "인물.yml"), game_dir),
        variables=validate_variables(load_yaml(directory / "상태.yml"), clues),
        assets=validate_assets(load_yaml(directory / "자원.yml"), game_dir),
        clues=clues,
    )
