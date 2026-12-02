"""PR의 변경 경로와 GitHub 리뷰로 상대 승인이 필요한지 확인한다."""

import json
import subprocess
import sys
from pathlib import Path

ZONE_FILE = Path(__file__).resolve().parents[1] / ".github" / "review-zones.json"


def zone_for(path, policy):
    if path in policy["files"]:
        return policy["files"][path]
    for rule in policy["directories"]:
        if not path.startswith(rule["path"]):
            continue
        if "suffixes" in rule and not path.lower().endswith(tuple(rule["suffixes"])):
            continue
        return rule["zone"]
    return "shared"


def required_reviewer(author, paths, policy):
    """승인이 필요하면 상대 계정과 그 이유가 된 첫 경로를 돌려준다."""
    members = policy["members"]
    roles = {login.casefold(): role for role, login in members.items()}
    if author.casefold() not in roles:
        raise ValueError(
            "팀원 외 계정이 작성한 PR은 판정을 보류합니다. 이 PR은 합칠 수 없습니다."
        )
    if not paths:
        raise ValueError(
            "변경 경로가 없습니다. PR의 대상 브랜치와 커밋을 확인해 주세요."
        )
    author_role = roles[author.casefold()]
    for path in paths:
        if zone_for(path, policy) != author_role:
            (peer,) = (login for role, login in members.items() if role != author_role)
            return peer, path
    return None


def peer_approved(reviews, peer, head):
    # GitHub는 오래된 리뷰부터 준다. 일반 댓글은 앞선 승인이나 수정 요청을 유지한다.
    for review in reversed(reviews):
        login = (review.get("user") or {}).get("login", "")
        if login.casefold() != peer.casefold():
            continue
        if review["state"] in {"APPROVED", "CHANGES_REQUESTED", "DISMISSED"}:
            return review["state"] == "APPROVED" and review["commit_id"] == head
    return False


def changed_paths(base, head):
    # 이동을 삭제와 추가로 읽어 옛 구역과 새 구역을 모두 검사한다.
    data = subprocess.check_output(
        ["git", "diff", "--no-renames", "--name-only", "-z", f"{base}...{head}", "--"]
    )
    return [
        name.decode("utf-8", "surrogateescape") for name in data.split(b"\0") if name
    ]


def fetch_reviews(pr):
    repo = pr["base"]["repo"]["full_name"]
    number = pr["number"]
    pages = json.loads(
        subprocess.check_output(
            [
                "gh",
                "api",
                "--method",
                "GET",
                "--paginate",
                "--slurp",
                f"repos/{repo}/pulls/{number}/reviews?per_page=100",
            ]
        )
    )
    return [review for page in pages for review in page]


def check(pr):
    policy = json.loads(ZONE_FILE.read_text(encoding="utf-8"))
    head = pr["head"]["sha"]
    paths = changed_paths(pr["base"]["sha"], head)
    author = pr["user"]["login"]
    required = required_reviewer(author, paths, policy)
    if required is None:
        print(f"변경한 {len(paths)}개 경로가 모두 @{author}의 구역입니다.")
        return True
    peer, path = required
    print(
        f"{json.dumps(path, ensure_ascii=False)} 변경에는 @{peer}의 승인이 필요합니다."
    )
    if peer_approved(fetch_reviews(pr), peer, head):
        print(f"@{peer}가 현재 커밋 {head[:7]}을 승인했습니다.")
        return True
    print(f"@{peer}가 현재 커밋 {head[:7]}을 확인한 뒤 PR에서 승인해 주세요.")
    return False


if __name__ == "__main__":
    event = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    try:
        passed = check(event["pull_request"])
    except ValueError as error:
        sys.exit(str(error))
    sys.exit(0 if passed else 1)
