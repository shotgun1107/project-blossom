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
FIELDS = (
    "title,titles{main,title},released,rating,votecount,length_minutes,"
    "image{url,sexual,violence},tags{id,category,name,rating,spoiler,lie}"
)
FIXTURE = settings.BASE_DIR / "novels/fixtures/vndb.json.gz"


def fetch(count, descriptions):
    params = {
        "fields": FIELDS + (",description" if descriptions else ""),
        "sort": "votecount",
        "reverse": True,
        "results": min(count, 100),
        "page": 1,
    }
    seen = set()
    with requests.Session() as session:
        while len(seen) < count:
            response = session.post(URL, json=params, timeout=30)
            response.raise_for_status()
            data = response.json()
            for row in data["results"]:
                if row["id"] in seen:
                    raise CommandError(f"VNDB 작품 ID 중복: {row['id']}")
                seen.add(row["id"])
                yield row
                if len(seen) == count:
                    return
            if not data["results"] or not data["more"]:
                raise CommandError(
                    f"VNDB 작품 부족: 요청 {count}개, 수신 {len(seen)}개"
                )
            params["page"] += 1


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
    help = (
        "VNDB Kana에서 투표 수 순으로 작품과 태그를 수집해 loaddata용 fixture를 만든다."
    )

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
