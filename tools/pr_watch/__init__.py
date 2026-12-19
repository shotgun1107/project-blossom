"""Poll GitHub and keep PR notifications until Paseo acknowledges delivery."""

import argparse
import json
import logging
import math
import os
import re
import shutil
import subprocess
import time
from contextlib import contextmanager
from datetime import UTC, datetime, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "build" / "pr-watch"
MEMBER = "lcww070513-blip"
CHECK = "구역 검사 미리보기"
REVIEW_EVENTS = {
    "APPROVED": "승인",
    "CHANGES_REQUESTED": "수정 요청",
    "COMMENTED": "댓글",
}
DECISIONS = {"APPROVED", "CHANGES_REQUESTED", "DISMISSED"}
GITHUB = "repos/{owner}/{repo}"


class CommandError(RuntimeError):
    pass


def command(*args):
    # npm installs Paseo as a .cmd shim on Windows.
    executable = shutil.which(args[0]) or args[0]
    try:
        result = subprocess.run(
            (executable, *args[1:]),
            cwd=ROOT,
            stdin=subprocess.DEVNULL,
            capture_output=True,
            encoding="utf-8",
            errors="replace",
            timeout=45,
            env={**os.environ, "GH_PROMPT_DISABLED": "1"},
        )
    except (OSError, subprocess.TimeoutExpired) as error:
        raise CommandError(f"{args[0]} {args[1]}: {error}") from error
    if result.returncode:
        raise CommandError(
            f"{args[0]} {args[1]} ({result.returncode}): {result.stderr.strip()}"
        )
    return result.stdout


def github(*args):
    output = command("gh", *args)
    try:
        return json.loads(output)
    except json.JSONDecodeError as error:
        raise CommandError(f"gh {args[0]}: JSON 응답을 읽을 수 없습니다.") from error


def pages(endpoint):
    return [
        item
        for page in github("api", endpoint, "--paginate", "--slurp")
        for item in page
    ]


def stamp(value):
    return value.isoformat(timespec="seconds").replace("+00:00", "Z")


def watched_pulls(since):
    # issues에는 PR도 들어 있다. since는 초과 조건이므로 경계 1초를 겹쳐 읽는다.
    after = stamp(datetime.fromisoformat(since) - timedelta(seconds=1))
    order = "sort=updated&direction=desc&per_page=100"
    for _ in range(2):
        opened = pages(f"{GITHUB}/pulls?state=open&{order}")
        recent = pages(f"{GITHUB}/issues?state=all&since={after}&{order}")
        remaining = {pull["number"]: pull for pull in opened}
        # 페이지가 밀리면 같은 번호가 반복되거나, 앞에서 본 PR이 닫혀
        # 다음 페이지 첫 항목을 건너뛸 수 있다. 리뷰를 읽기 전에 재조회한다.
        issue_numbers = {issue["number"] for issue in recent}
        if len(remaining) != len(opened) or len(issue_numbers) != len(recent):
            continue
        # 최근 변경 순서를 유지하고 열린 PR에는 재실행 판단용 head와 base를 남긴다.
        pulls = []
        for issue in recent:
            if "pull_request" not in issue or issue["updated_at"] < since:
                continue
            number = issue["number"]
            if (issue["state"] == "open") != (number in remaining):
                break
            if issue["state"] == "open":
                pulls.append(remaining.pop(number))
            else:
                pulls.append({**issue, "merged_at": issue["pull_request"]["merged_at"]})
        else:
            # 오래된 열린 PR도 승인 대기 검사 재실행 대상이다.
            return pulls + list(remaining.values())
    raise CommandError("조회 중 PR 목록이 바뀌었습니다. 다음 주기에 다시 조회합니다.")


def snapshot(since):
    for pull in watched_pulls(since):
        number = pull["number"]
        reviews = pages(f"{GITHUB}/pulls/{number}/reviews?per_page=100")
        yield (
            pull,
            [
                review
                for review in reviews
                if (review["user"] or {}).get("login", "").casefold() == MEMBER
            ],
        )


def event(state, key, number, text, announce=True):
    if key not in state["seen"]:
        state["seen"][key] = True
        if announce:
            state["outbox"].append(f"[PR 감시] #{number} {text}")


def record(state, observations, announce):
    for pull, reviews in observations:
        number = pull["number"]
        for review in reviews:
            label = REVIEW_EVENTS.get(review["state"])
            submitted = review["submitted_at"]
            if (
                label
                and submitted
                and (not announce or submitted >= state["started_at"])
            ):
                event(
                    state, f"review:{review['id']}", number, f"이채운 {label}", announce
                )
        closed = pull["closed_at"] if pull["state"] == "closed" else None
        if closed and (not announce or closed >= state["started_at"]):
            label = "병합됨" if pull["merged_at"] else "병합 없이 닫힘"
            event(state, f"closed:{number}:{closed}", number, label, announce)


def save(path, state):
    temporary = path.with_suffix(".tmp")
    temporary.write_text(
        json.dumps(state, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n"
    )
    # On Windows, another process can briefly lock either file.
    for retries_left in range(3, -1, -1):
        try:
            temporary.replace(path)
            return
        except PermissionError:
            if not retries_left:
                raise
            time.sleep(0.05)


def workflow_run(run_id):
    return github("api", f"{GITHUB}/actions/runs/{run_id}")


def finish_rerun(path, state, run_id):
    request = state["pending_reruns"].pop(run_id)
    event(state, f"rerun:{run_id}", request["number"], f"{CHECK} 재실행")
    save(path, state)


def repair(path, state, pull, reviews):
    if pull["state"] != "open" or pull["draft"] or pull["base"]["ref"] != "main":
        return
    head = pull["head"]["sha"]
    approval = next(
        (review for review in reversed(reviews) if review["state"] in DECISIONS), None
    )
    if not approval or approval["state"] != "APPROVED" or approval["commit_id"] != head:
        return

    number = str(pull["number"])
    live = github(
        "pr", "view", number, "--json", "state,headRefOid,baseRefName,mergeStateStatus"
    )
    if (live["state"], live["headRefOid"], live["baseRefName"]) != (
        "OPEN",
        head,
        "main",
    ):
        return
    if live["mergeStateStatus"] not in {"BLOCKED", "UNSTABLE"}:
        return

    checks = github(
        "pr",
        "checks",
        number,
        "--required",
        "--json",
        "name,workflow,state,link,startedAt",
    )
    previews = [
        check
        for check in checks
        if check["name"] == CHECK and check["workflow"] == "PR 구역"
    ]
    if any(
        check["state"] in {"PENDING", "QUEUED", "IN_PROGRESS", "REQUESTED", "WAITING"}
        for check in previews
    ):
        return
    prefix = pull["base"]["repo"]["html_url"]
    action_job = re.compile(re.escape(prefix) + r"/actions/runs/(\d+)/jobs?/(\d+)")
    for check in previews:
        if (
            check["state"] != "FAILURE"
            or check["startedAt"] >= approval["submitted_at"]
        ):
            continue
        link = action_job.fullmatch(check["link"])
        if link is None:
            continue
        run_id, job_id = link.groups()
        if f"rerun:{run_id}" in state["seen"]:
            continue

        run = workflow_run(run_id)
        if (
            run["head_sha"] != head
            or run["path"] != ".github/workflows/review-zones.yml"
            or run["status"] != "completed"
        ):
            continue
        job = github("api", f"{GITHUB}/actions/jobs/{job_id}")
        attempt = run["run_attempt"]
        if (job["run_attempt"], job["run_id"], job["name"], job["conclusion"]) != (
            attempt,
            int(run_id),
            CHECK,
            "failure",
        ):
            continue
        log = command(
            "gh",
            "run",
            "view",
            run_id,
            "--attempt",
            str(attempt),
            "--job",
            job_id,
            "--log-failed",
        )
        if (
            f"@{MEMBER}가 현재 커밋 {head[:7]}을 확인한 뒤 PR에서 승인해 주세요."
            not in log
        ):
            continue

        # Store the original attempt before POST so a lost response can be reconciled.
        pending = state["pending_reruns"].get(run_id)
        if pending and pending["attempt"] != attempt:
            continue
        state["pending_reruns"][run_id] = {"attempt": attempt, "number": pull["number"]}
        save(path, state)
        command(
            "gh", "api", f"{GITHUB}/actions/jobs/{job_id}/rerun", "--method", "POST"
        )
        finish_rerun(path, state, run_id)
        return


def poll(directory, agent_id, now):
    path = directory / "state.json"
    try:
        state = json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        state = None
    since = (
        datetime.fromisoformat(state["scanned_at"]) - timedelta(minutes=15)
        if state
        else now - timedelta(days=7)
    )
    observations = []
    try:
        observations = list(snapshot(stamp(since)))
    except CommandError as error:
        logging.error("GitHub 상태 읽기 실패: %s", error)
        if state is None:
            return
    else:
        first = state is None
        if first:
            state = {
                "started_at": stamp(now),
                "seen": {},
                "outbox": [],
                "pending_reruns": {},
            }
        record(state, observations, announce=not first)
        state["scanned_at"] = stamp(now)
        save(path, state)
        if first:
            return

    for run_id, request in list(state["pending_reruns"].items()):
        try:
            if workflow_run(run_id)["run_attempt"] > request["attempt"]:
                finish_rerun(path, state, run_id)
        except CommandError as error:
            logging.error("실행 %s 재실행 확인 실패: %s", run_id, error)

    for pull, reviews in observations:
        try:
            repair(path, state, pull, reviews)
        except CommandError as error:
            logging.error("#%s 검사 재실행 확인 실패: %s", pull["number"], error)

    if state["outbox"]:
        prompt = directory / "prompt.txt"
        prompt.write_text(
            "\n".join(state["outbox"]) + "\n", encoding="utf-8", newline="\n"
        )
        try:
            command(
                "paseo",
                "send",
                agent_id,
                "--behavior",
                "queue",
                "--no-wait",
                "--prompt-file",
                str(prompt.relative_to(ROOT)),
            )
        except CommandError as error:
            logging.error("Paseo 알림 전송 실패: %s", error)
        else:
            state["outbox"].clear()
            save(path, state)


@contextmanager
def single_watcher(path):
    # The OS releases the lock even if the process is interrupted.
    with path.open("a+b") as lock:
        try:
            if os.name == "nt":
                import msvcrt

                lock.seek(0)
                msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
            else:
                import fcntl

                fcntl.flock(lock.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError as error:
            raise RuntimeError(
                "감시 잠금을 얻을 수 없습니다. 실행 중인 감시기를 확인해 주세요."
            ) from error
        yield


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--agent-id", default=os.environ.get("PR_WATCH_AGENT_ID"))
    parser.add_argument(
        "--interval",
        type=float,
        default=os.environ.get("PR_WATCH_INTERVAL", "120"),
        help="poll interval in seconds",
    )
    args = parser.parse_args()
    if not args.agent_id or not re.fullmatch(
        r"[a-zA-Z0-9][a-zA-Z0-9-]*", args.agent_id
    ):
        parser.error(
            "--agent-id 또는 PR_WATCH_AGENT_ID에 Paseo 에이전트 ID가 필요합니다."
        )
    if not math.isfinite(args.interval) or args.interval <= 0:
        parser.error("검사 주기는 양수(초)여야 합니다.")

    DATA.mkdir(parents=True, exist_ok=True)
    logging.basicConfig(
        filename=DATA / "watch.log",
        encoding="utf-8",
        level=logging.INFO,
        format="%(asctime)s %(levelname)s %(message)s",
    )
    try:
        with single_watcher(DATA / "watch.lock"):
            logging.info("PR 감시 시작 (주기 %s초)", args.interval)
            while True:
                try:
                    poll(DATA, args.agent_id, datetime.now(UTC))
                except (OSError, ValueError, KeyError, TypeError):
                    logging.exception("감시 주기 실패")
                time.sleep(args.interval)
    except KeyboardInterrupt:
        logging.info("PR 감시 종료")
    except RuntimeError as error:
        parser.exit(1, f"{error}\n")
