import gzip
import os
from pathlib import Path
from tempfile import NamedTemporaryFile

import requests
from django.conf import settings
from django.core import serializers
from django.core.management.base import BaseCommand, CommandError

from novels.models import Tag, VisualNovel, VNTag

URL = "https://api.vndb.org/kana/vn"
NO_SEXUAL_CONTENT = "g235"
# 성인 카테고리 밖에 있는 성적 암시·성폭력 피해·성매매·고어 태그도 제외한다.
EXCLUDED_TAGS = {"g1274", "g499", "g646", "g161"}

# Kana /vn의 release는 조건에 맞는 판본 하나만 있어도 일치한다.
# 전체이용가 정식판을 요구하고, 별도 성인판·패치와 등급 미상 판본도 배제한다.
ALL_AGES = [
    "and",
    ["dtag", "=", NO_SEXUAL_CONTENT],
    [
        "release",
        "=",
        [
            "and",
            ["official", "=", 1],
            ["rtype", "=", "complete"],
            ["patch", "!=", 1],
            ["minage", "=", 0],
        ],
    ],
    [
        "release",
        "!=",
        ["or", ["minage", "=", None], ["minage", ">", 0], ["has_ero", "=", 1]],
    ],
]
FIELDS = (
    "title,titles{main,title},released,rating,votecount,length_minutes,"
    "image{url,sexual,violence},tags{id,category,name,rating,spoiler,lie}"
)
FIXTURE = settings.BASE_DIR / "novels/fixtures/vndb.json.gz"


def eligible(row):
    image = row["image"]
    if image is not None and image["sexual"] != 0:
        return False
    confirmed = False
    for tag in row["tags"]:
        if tag["category"] == "ero" or tag["id"] in EXCLUDED_TAGS:
            return False
        if tag["id"] == NO_SEXUAL_CONTENT and tag["lie"] is False:
            confirmed = True
    return confirmed


def fetch(count, descriptions):
    params = {
        "filters": ALL_AGES,
        "fields": FIELDS + (",description" if descriptions else ""),
        "sort": "votecount",
        "reverse": True,
        "results": min(count, 100),
    }
    seen = set()
    selected = 0
    page = 1
    with requests.Session() as session:
        while selected < count:
            response = session.post(URL, json={**params, "page": page}, timeout=30)
            response.raise_for_status()
            data = response.json()
            for row in data["results"]:
                if row["id"] in seen:
                    raise CommandError(f"VNDB 작품 ID 중복: {row['id']}")
                seen.add(row["id"])
                if not eligible(row):
                    continue
                selected += 1
                yield row
                if selected == count:
                    return
            if not data["results"] or not data["more"]:
                raise CommandError(
                    f"VNDB 전체이용가 작품 부족: 요청 {count}개, 선별 {selected}개"
                )
            page += 1


def require_fields(item, *fields):
    for field in fields:
        if item.get(field) is None:
            raise CommandError(f"VNDB 필수값 누락: {item['id']}.{field}")


def fixture_objects(rows, descriptions):
    emitted_tags = set()
    link_id = 0
    for row in rows:
        require_fields(row, "title", "votecount")
        titles = [t["title"] for t in row["titles"] if t["main"]]
        if len(titles) != 1 or not titles[0]:
            raise CommandError(f"VNDB 원제 확인 실패: {row['id']}")
        image = row["image"]
        image_url = None
        if image and image["sexual"] == 0 and image["violence"] == 0:
            image_url = image["url"]
        # VNDB 숫자 ID를 그대로 써서 인기 순서가 바뀌어도 찜과 게시글 참조를 유지한다.
        novel = VisualNovel(
            pk=int(row["id"][1:]),
            vndb_id=row["id"],
            title=row["title"],
            original_title=titles[0],
            released=row["released"],
            rating=row["rating"] / 10 if row["rating"] is not None else None,
            votecount=row["votecount"],
            length_minutes=row["length_minutes"],
            image_url=image_url,
            description=row["description"] if descriptions else None,
        )
        yield novel
        novel_tags = set()
        for tag in row["tags"]:
            if tag["lie"]:
                continue
            require_fields(tag, "name", "category", "rating", "spoiler")
            tag_id = int(tag["id"][1:])
            if tag_id in novel_tags:
                raise CommandError(f"VNDB 작품 내 태그 중복: {row['id']} / {tag['id']}")
            novel_tags.add(tag_id)
            # 모든 작품에 공통인 선별 조건을 취향 벡터와 추천 이유에서 뺀다.
            if tag["id"] == NO_SEXUAL_CONTENT:
                continue
            if tag_id not in emitted_tags:
                emitted_tags.add(tag_id)
                yield Tag(
                    pk=tag_id,
                    vndb_id=tag["id"],
                    name=tag["name"],
                    category=tag["category"],
                )
            link_id += 1
            yield VNTag(
                pk=link_id,
                visual_novel_id=novel.pk,
                tag_id=tag_id,
                score=tag["rating"],
                spoiler=tag["spoiler"],
            )


class Command(BaseCommand):
    help = "VNDB Kana에서 전체이용가 작품과 태그를 투표 수 순으로 수집한다."

    def add_arguments(self, parser):
        parser.add_argument("--count", type=int, default=600)
        parser.add_argument("--output", type=Path, default=FIXTURE)
        parser.add_argument("--include-descriptions", action="store_true")

    def handle(self, *args, count, output, include_descriptions, **options):
        if count < 1:
            raise CommandError("--count는 양수여야 합니다.")
        if not output.name.endswith((".json", ".json.gz")):
            raise CommandError("--output에는 .json 또는 .json.gz 파일을 지정하세요.")
        if include_descriptions and output.resolve() == FIXTURE.resolve():
            raise CommandError(
                "소개문을 받을 때는 --output으로 별도 로컬 경로를 지정하세요."
            )

        output.parent.mkdir(parents=True, exist_ok=True)
        with NamedTemporaryFile(dir=output.parent, delete=False) as temp:
            path = Path(temp.name)
        try:
            rows = fetch(count, include_descriptions)
            writer = gzip.open if output.suffix == ".gz" else open
            with writer(path, "wt", encoding="utf-8", newline="\n") as stream:
                serializers.serialize(
                    "json", fixture_objects(rows, include_descriptions), stream=stream
                )
            os.replace(path, output)
        except (
            requests.RequestException,
            OSError,
            ValueError,
            KeyError,
            TypeError,
        ) as exc:
            raise CommandError(f"VNDB 수집 실패: {exc}") from exc
        finally:
            path.unlink(missing_ok=True)
        self.stdout.write(f"VNDB 작품 {count}개와 태그 저장 완료: {output}")
