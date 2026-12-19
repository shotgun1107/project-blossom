# 일정 봇 설치와 복구

GitHub Actions가 노션의 작업과 마일스톤을 읽어 슬랙에 게시한다. 일정은 노션에서 수정한다. PR을 main에 병합하면 지정한 작업의 상태와 PR 링크를 갱신한다.

## Slack 앱

대상은 공개 채널 #공지와 #데일리다. 아래 manifest로 내부 앱을 설치하고 두 채널에 봇을 초대한다.

~~~yaml
display_information:
  name: Blossom 일정
features:
  bot_user:
    display_name: Blossom 일정
    always_online: false
oauth_config:
  scopes:
    bot:
      - channels:read
      - channels:history
      - canvases:read
      - canvases:write
      - files:write
      - chat:write
settings:
  socket_mode_enabled: false
  org_deploy_enabled: false
~~~

## Notion 연결과 Actions 설정

Notion 연결에 Read content와 Update content를 부여하고 작업·마일스톤 원본 DB를 공유한다. 설치 시 두 데이터 소스 ID, 작업 상태의 여섯 옵션과 관계 대상을 확인한다. 작업 우선순위는 select, PR 링크는 URL, 마일스톤 목표는 rich_text 속성이다. 마일스톤의 상태 또는 단계는 해당 보드의 status 또는 select 옵션을 사용한다.

- Secrets에 `SLACK_BOT_TOKEN`과 `NOTION_TOKEN`을 등록한다. 저녁 요약을 켜는 날에는 선택한 제공자의 `ANTHROPIC_API_KEY` 또는 `OPENAI_API_KEY`를 등록한다.
- Actions 변수 `NOTION_TASKS_URL`과 `NOTION_MILESTONES_URL`에 각각 작업·마일스톤 보드의 HTTPS 링크를 넣는다.
- Actions Secret `NOTION_SLACK_OWNERS`에 Notion 사용자 UUID를 키로, `name`과 `slack_id`를 가진 객체를 값으로 하는 JSON을 넣는다. 가상 예시는 `{"10000000-0000-4000-8000-000000000001":{"name":"가상 팀원","slack_id":"UDEMO1"}}`이다.
- `AI_SUMMARY_ENABLED`는 기본 `false`다. 활성화 시 `AI_PROVIDER`에 `anthropic` 또는 `openai`를, `AI_MODEL`에 사용할 모델 ID를 설정한다.

## 일정 캔버스 초기화

1. Slack #공지의 기존 안내 캔버스 탭을 열고, 메뉴에서 링크를 복사해 `F`로 시작하는 캔버스 ID를 확인한다. 봇에 해당 캔버스의 편집 권한을 부여한다.
2. GitHub 저장소의 **Settings → Secrets and variables → Actions → Variables**에서 `SLACK_CANVAS_ID`에 확인한 ID를 넣는다. 봇은 이 ID로만 캔버스를 찾고 편집한다.
3. 운영자가 main의 **슬랙 일정 캔버스** 워크플로를 수동 실행한다. 워크플로가 꺼져 있으면 변수를 등록한 뒤 활성화한다. KST 대상일을 지정하고 `initialize`를 켠다. 캔버스 끝에 일정 문단이 한 번 추가됐는지, 기존 안내 문단이 그대로인지 확인한다.
4. 수동 재실행과 예약 실행은 `initialize`를 끈 상태로 사용한다. 봇은 시작·끝 표식이 함께 있는 일정 문단만 교체한다. 초기화를 다시 실행해도 같은 문단을 교체한다.

## 마일스톤 진행률

작업 DB에서 마일스톤에 연결된 전체 카드 수로, `상태`가 정확히 `완료`인 카드 수를 나누어 백분율로 표시한다. 카드가 여러 마일스톤에 연결되어 있으면 각 마일스톤에 한 번씩 집계한다. 연결된 카드가 0개면 `산정 전`, 연결된 카드 중 완료가 0개면 `0%`다. 캔버스와 경보는 소수 둘째 자리까지 표시하며, 저녁 요약은 모든 마일스톤의 현재 진행률을 같은 형식으로 직접 표시한다.

## 이슈 작업 카드 자동 생성

main에 워크플로가 반영된 후 GitHub에서 새 이슈를 열면 **이슈 노션 작업 카드**가 `NOTION_TASKS_URL`의 원본 작업 DB에 카드를 만든다. 기존 `NOTION_TOKEN` 연결에 **Insert content** 권한도 부여한다. 카드 제목은 이슈 제목, 상태는 `할 일`, 본문 첫 줄은 이슈 링크다. 담당자·마일스톤·날짜는 팀원이 채운다.

워크플로는 작업 카드 본문 첫 줄에서 같은 이슈 링크를 찾으면 그 카드를 재사용한다. 이슈에 달린 봇 댓글의 카드 링크를 PR 본문 `노션 작업 카드` 절에 복사하면 병합 동기화가 이어서 동작한다. 실패하면 Actions에서 오류 코드를 확인하고 해당 실행을 다시 돌린다. 카드 작성 후 댓글 단계가 실패한 경우에도 재실행은 기존 카드를 찾는다. 카드 생성·중복 방지·실패 후 재실행은 가상 응답으로 검증했으며, 운영 DB에 쓰기와 연결 권한은 확인하지 않았다.

## 병합 PR 작업 카드 동기화

PR의 `노션 작업 카드`에는 `https://app.notion.com/p/<UUID>` 또는 `notion.so`, `www.notion.so`의 HTTPS 카드 링크 한 개를 적는다. 카드가 없으면 `해당 없음`을 쓴다.

main에 PR을 squash 병합하면 `push`로 **병합 PR 노션 동기화**가 시작된다. GitHub API에서 push 커밋 SHA와 병합 SHA가 같은 main 병합 PR 한 건을 확인한다. `해당 없음`이면 노션에 접근하지 않는다. 카드가 있으면 상태를 `완료`로 바꾸고 PR 링크를 기록한다. 다른 PR 링크가 이미 있으면 덮어쓰지 않는다.

병합 PR을 찾지 못하거나 동기화가 실패하면 Actions 실행 요약의 오류를 확인한다. 필요한 경우 병합 PR 본문을 보완하고, main의 **병합 PR 노션 동기화**에서 `workflow_dispatch`로 `pr_number`를 지정해 복구한다.

## 복구

Actions 실행 요약에서 KST 대상일, 오류 코드와 건수를 확인한다. 예약이 누락되거나 동일 대상일 작업이 취소되면 main의 해당 워크플로에서 대상일을 지정해 수동 실행한다. 이전 날짜 재실행은 현재 읽히는 일정으로 다시 계산한다.

- `notion_source_404_check_sharing_and_id`는 연결의 DB 공유와 데이터 소스 ID를 확인한다. `notion_schema_*`는 해당 속성 타입과 설정을 점검한다.
- `missing_SLACK_CANVAS_ID` 또는 `invalid_SLACK_CANVAS_ID`가 나오면 위의 캔버스 변수 설정을 확인한다. `slack_canvas_not_found`가 나오면 ID와 봇의 캔버스 편집 권한을 확인한다.
- `slack_canvas_marker_missing`이 나오면 대상 캔버스와 초기화 여부를 확인한다. `slack_canvas_section_ambiguous` 또는 `slack_canvas_section_split`이 나오면 운영자가 표식을 확인하고 한 문단에 시작·끝 표식 한 쌍만 남긴 뒤 다시 실행한다.
- `slack_canvas_section_boundary_unconfirmed`가 나오면 표식에 인접한 안내의 섹션 ID를 확인할 수 없거나 일정과 같은 섹션에 있다는 뜻이다. 일정은 시작·끝 표식이 있는 독립 문단에 두고, 안내는 별도 문단으로 옮긴 뒤 다시 실행한다.
- 아침 게시가 불확실하면 #데일리에서 해당 날짜의 고정 파일과 제목을 먼저 확인한다. 채널에서 자동 판정이 안 되는 경우 게시 상태를 직접 확인한 뒤 재실행한다.
- 저녁 요약을 켜기 전에 공개 채널의 오래된 스레드까지 봇 토큰으로 읽을 수 있는지 확인한다. 오류는 워크플로에 기록된다.

실제 카드, 이미지, 채팅, PR 본문과 모델 입력은 공개 Actions 로그나 artifact에 남기지 않는다. 저장소 루트에서 시험 의존성을 설치한 뒤 가상 데이터 미리보기와 전체 도구 시험을 실행한다.

~~~sh
python -m pip install -r tools/requirements-test.txt
python -B -m tools.slack_bot preview --dry-run --fixture demo --at 2026-12-07T09:17:00+09:00 --out "build/slack-bot/demo"
python -B -m unittest discover -s tools
~~~
