from django.db.models import Exists, OuterRef, Value


def contains(manager):
    """목록 전체에서 로그인 사용자의 관계 여부를 한 쿼리로 표시한다."""
    if manager is None:
        return Value(False)
    return Exists(manager.filter(pk=OuterRef("pk")))


def toggle(manager, target):
    if manager.filter(pk=target.pk).exists():
        manager.remove(target)
        return False
    manager.add(target)
    return True
