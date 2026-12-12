"""GitHub PR 이벤트에서 이름 규칙과 연결 이슈를 검사한다."""

import json
import re
import subprocess
import sys
from unicodedata import normalize

KINDS = "feat|fix|docs|test|refactor|chore|art|story"
WORK_ID = r"[a-z0-9-]+"
BRANCH = re.compile(rf"({KINDS})/({WORK_ID})")
TITLE = re.compile(rf"({KINDS})(?:\([^()\s]+\))?: \[({WORK_ID})\] [^\r\n]*[가-힣]다")
CLOSES = re.compile(r"Closes #([1-9][0-9]*)")


def has_present_ending(title):
    # 제목 형식이 맞으면 '다' 앞 글자는 완성형 한글 음절이다.
    return normalize("NFD", title[-2]).endswith("\N{HANGUL JONGSEONG NIEUN}")


def fetch_issue(repository, number):
    response = subprocess.run(
        ["gh", "api", f"repos/{repository}/issues/{number}"],
        capture_output=True,
        check=True,
        timeout=45,
    )
    return json.loads(response.stdout)


def check(pr):
    errors = []
    branch = BRANCH.fullmatch(pr["head"]["ref"])
    title_text = pr["title"]
    title = TITLE.fullmatch(title_text)
    if not branch:
        errors.append(
            "브랜치 이름을 <종류>/<작업 ID>로 바꿔 주세요. "
            f"종류는 {KINDS.replace('|', ', ')}이고 작업 ID는 영어 소문자, 숫자, 하이픈을 씁니다."
        )
    if not title or not has_present_ending(title_text):
        errors.append(
            "PR 제목을 <종류>(<범위>): [<작업 ID>] <요약>으로 고쳐 주세요. "
            "범위는 괄호와 함께 생략할 수 있습니다. "
            "요약을 한 줄로 적고 동사 현재형(…ㄴ다/는다)으로 끝내 주세요. "
            "‘고른다’처럼 ‘다’ 앞 음절에 ㄴ 받침을 써 주세요."
        )
    elif branch and title.groups() != branch.groups():
        kind, work_id = branch.groups()
        errors.append(f"PR 제목의 종류를 {kind}, 작업 ID를 {work_id}로 맞춰 주세요.")

    lines = (pr["body"] or "").splitlines()
    closes = CLOSES.fullmatch(lines[0]) if lines else None
    if not closes:
        errors.append(
            "PR 본문 첫 줄에 이 저장소의 열린 이슈를 Closes #<번호> 형식으로 적어 주세요."
        )
        return errors

    repository = pr["base"]["repo"]["full_name"]
    number = closes[1]
    try:
        issue = fetch_issue(repository, number)
    except subprocess.TimeoutExpired as error:
        errors.append(
            f"이 저장소의 #{number} 이슈 조회가 {error.timeout}초를 넘었습니다. "
            "GitHub 연결을 확인하고 다시 검사해 주세요."
        )
    except (OSError, subprocess.CalledProcessError, ValueError):
        errors.append(
            f"이 저장소의 #{number} 이슈를 읽지 못했습니다. 본문 첫 줄의 이슈 번호와 "
            "GitHub CLI 인증 및 이슈 읽기 권한을 확인한 뒤 다시 검사해 주세요."
        )
    else:
        if issue["state"] != "open" or "pull_request" in issue:
            errors.append(
                f"이 저장소의 #{number}은 열린 이슈가 아닙니다. "
                "본문 첫 줄의 번호를 열린 이슈 번호로 바꿔 주세요."
            )
    return errors


def main():
    try:
        errors = check(json.load(sys.stdin)["pull_request"])
    except (KeyError, TypeError, ValueError):
        errors = [
            "PR 데이터를 읽지 못했습니다. pull_request 키가 있는 JSON을 입력해 주세요."
        ]
    for error in errors:
        print(error)
    if not errors:
        print("PR 이름 규칙과 열린 이슈 연결을 확인했습니다.")
    return bool(errors)


if __name__ == "__main__":
    sys.exit(main())
