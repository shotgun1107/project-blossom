from collections import Counter, defaultdict
from math import hypot

from django.conf import settings
from django.db.models import F
from novels.serializers import NovelSerializer, novels_for, visible_tags


def interests(user):
    weights = Counter()
    ending_tags = Counter()
    if user.is_authenticated:
        weights.update(user.wishlist.values_list("pk", flat=True))
        weights.update(
            user.liked_articles.exclude(visual_novel=None).values_list(
                "visual_novel_id", flat=True
            )
        )
        for code in user.endings.values_list("ending_code", flat=True):
            ending_tags.update(settings.ENDING_TAGS.get(code, ()))
    return weights, ending_tags


def recommend(user, limit, *, similar_to=None):
    if similar_to is None:
        weights, preference = interests(user)
    else:
        weights, preference = {similar_to: 1}, Counter()

    ranked = (
        novels_for(user)
        .exclude(pk__in=weights)
        .order_by(F("rating").desc(nulls_last=True), "-votecount", "pk")
    )
    if weights or preference:
        vectors = defaultdict(dict)
        names = {}
        for pk, tag, name, score in (
            visible_tags()
            .filter(score__gt=0)
            .values_list("visual_novel_id", "tag__vndb_id", "tag__name", "score")
        ):
            vectors[pk][tag] = score
            names[tag] = name
        for pk, weight in weights.items():
            for tag, score in vectors[pk].items():
                preference[tag] += weight * score
        if preference:
            return by_similarity(ranked, preference, vectors, names, limit)

    if similar_to is not None:
        return []
    popular = ranked.filter(votecount__gte=100, rating__isnull=False)[:limit]
    return [
        {"novel": NovelSerializer(n).data, "score": None, "reasons": []}
        for n in popular
    ]


def by_similarity(ranked, preference, vectors, names, limit):
    # 가중합을 평균으로 나누는 상수는 코사인 유사도에서 약분된다.
    norm = hypot(*preference.values())
    candidates = []
    for pk in ranked.values_list("pk", flat=True):
        vector = vectors[pk]
        products = {
            t: score * preference[t] for t, score in vector.items() if t in preference
        }
        if not products:
            continue
        score = sum(products.values()) / (norm * hypot(*vector.values()))
        reasons = sorted(products, key=products.get, reverse=True)[:3]
        candidates.append((pk, score, [names[t] for t in reasons]))

    # Python의 안정 정렬로 동점일 때 기존 평점·투표 순서를 유지한다.
    best = sorted(candidates, key=lambda row: row[1], reverse=True)[:limit]
    novels = ranked.in_bulk([pk for pk, _, _ in best])
    return [
        {
            "novel": NovelSerializer(novels[pk]).data,
            "score": round(score, 6),
            "reasons": reasons,
        }
        for pk, score, reasons in best
    ]
