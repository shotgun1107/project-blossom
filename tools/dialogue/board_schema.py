"""추리 카드의 이름·관찰 글 키와 해석 칸별 선지를 검사한다."""

from pathlib import Path
from typing import NotRequired, TypedDict

from .keys import TextKeys
from .loader import (
    DialogueError,
    FieldPath,
    SourceLocation,
    YamlDocument,
    YamlValue,
    load_yaml,
)
from .schema import _id, _mapping, _record, _string


class Slot(TypedDict):
    종류: str
    선지: list[dict[str, str]]


class Card(TypedDict):
    이름: str
    그림: NotRequired[str]
    관찰: str
    칸: dict[str, Slot]


def _choices(
    doc: YamlDocument, field: FieldPath, value: YamlValue
) -> list[dict[str, str]]:
    if not isinstance(value, list) or not value:
        raise DialogueError(
            doc.location(field), "선지는 하나 이상의 항목을 담은 배열이어야 합니다."
        )
    choices = []
    seen = set()
    for index, item in enumerate(value):
        path = (*field, index)
        choice = _mapping(doc, path, item)
        if len(choice) != 1 or not choice.keys() <= {"고정", "참조"}:
            raise DialogueError(doc.location(path), "고정 또는 참조 한 가지만 쓰세요.")
        key, raw = next(iter(choice.items()))
        path = (*path, key)
        target = _string(doc, path, raw)
        if key == "고정":
            _id(doc, path, target)
        else:
            parts = target.split(".")
            if len(parts) != 2 or parts[0] == field[0]:
                raise DialogueError(
                    doc.location(path), "다른 카드의 카드ID.칸ID 주소가 필요합니다."
                )
            for part in parts:
                _id(doc, path, part)
        if (key, target) in seen:
            raise DialogueError(doc.location(path), f"중복 선지입니다: {target}")
        seen.add((key, target))
        choices.append({key: target})
    return choices


def load_cards(directory: Path, keys: TextKeys) -> dict[str, Card]:
    file = directory / "카드.yml"
    try:
        file.lstat()
    except FileNotFoundError:
        return {}
    except OSError as exc:
        raise DialogueError(
            SourceLocation(file), "카드 파일을 확인할 수 없습니다."
        ) from exc

    doc = load_yaml(file)
    cards: dict[str, Card] = {}
    kinds: dict[str, str] = {}
    references: list[tuple[FieldPath, str, str]] = []
    for card, raw in _mapping(doc, (), doc.data).items():
        _id(doc, (card,), card, key=True)
        record = _record(doc, (card,), raw, ("이름", "관찰", "칸"), ("그림",))
        name = _string(doc, (card, "이름"), record["이름"])
        keys.require(name, doc.location((card, "이름")), name=True)
        observation = _string(doc, (card, "관찰"), record["관찰"])
        keys.require(observation, doc.location((card, "관찰")))
        slots: dict[str, Slot] = {}
        for slot, item in _mapping(doc, (card, "칸"), record["칸"]).items():
            path = (card, "칸", slot)
            _id(doc, path, slot, key=True)
            spec = _record(doc, path, item, ("종류", "선지"))
            field = (*path, "종류")
            kind = _id(doc, field, _string(doc, field, spec["종류"]))
            kinds[f"{card}.{slot}"] = kind
            choices = _choices(doc, (*path, "선지"), spec["선지"])
            slots[slot] = {"종류": kind, "선지": choices}
            for i, choice in enumerate(choices):
                if "참조" in choice:
                    references.append(
                        ((*path, "선지", i, "참조"), kind, choice["참조"])
                    )
        cards[card] = {"이름": name, "관찰": observation, "칸": slots}

        if "그림" in record:
            image = _string(doc, (card, "그림"), record["그림"])
            if image and (not image.startswith("res://") or ".." in image.split("/")):
                raise DialogueError(
                    doc.location((card, "그림")), "res:// 그림 경로가 필요합니다."
                )
            cards[card]["그림"] = image

    # 뒤에 선언한 칸도 후보가 될 수 있다. 순환 여부는 실제로 선택할 때 판정한다.
    for location, kind, address in references:
        if address not in kinds:
            raise DialogueError(
                doc.location(location), f"선언되지 않은 카드 칸입니다: {address}"
            )
        if kinds[address] != kind:
            raise DialogueError(
                doc.location(location),
                f"참조 종류가 다릅니다: {kind} 칸에서 {address}({kinds[address]})",
            )
    return cards
