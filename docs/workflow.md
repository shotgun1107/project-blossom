# 작업 방식

작업 방식의 결정 상태와 근거를 적는다. 게임의 목적과 범위는 [game/docs/charter.md](../game/docs/charter.md)에 있다.

저장소에서 일하는 규칙(역할, 작업 흐름, 이름, 문서, 금지)은 루트 [AGENTS.md](../AGENTS.md)에 있다. 이 문서에는 결정 상태와 근거, 팀 도구(슬랙, 드라이브) 사용법, 자동 검사와 구역 설명을 둔다.

## 결정 상태

| 주제 | 상태 |
|---|---|
| 최종 결정자 | 결정(2026-11-30 킥오프): 작업은 둘 다 어느 영역이든 한다. 갈릴 때 최종으로 정하는 사람: 코드·스토리는 김시열, 그림은 이채운 |
| 그라운드 룰 | 결정(2026-11-29): 아래 "그라운드 룰" |
| 도구 | 결정(2026-11-29): 대화 슬랙(Pro 평가판이 2026-12-28까지라 발표일 12-24까지 Pro 기능을 쓸 수 있다. 채널과 사용 규칙은 아래 "슬랙"), 일정·할 일·회의록·에셋 목록은 노션, 코드·문서·검토는 GitHub, 그림·소리 후보와 원본은 구글 드라이브(아래 "드라이브") |
| 문서 위치 | 결정(2026-11-29): 문서 본문은 저장소가 정본이다. 노션에는 링크만 건다. 문서도 PR로 검토한다. 근거는 아래 "근거: 문서 위치" |
| 옵시디언 | 결정(2026-11-29): 팀 도구에서 뺀다. 저장소 문서를 여는 개인 도구로만 쓴다 |
| 저장소 공개 | 결정(2026-11-29): 공개. 근거는 아래 "근거: 저장소 공개" |
| 폴더 구조 | 결정(2026-11-30): 운영 층은 루트, 빌드 본체는 `game/`. 경로표는 `AGENTS.md` "이 저장소" |
| 설계 방식 | 결정(2026-11-29): 처음에 둘이 뼈대 설계 → 큰 기능만 한 장 설계 문서 → 확정 뒤 작업 카드로 쪼갠다 |
| AI 실수 대응 | 결정(2026-11-30): AI가 같은 실수를 두 번 하면 `AGENTS.md`에 문장을 늘리지 않고 코드 구조나 검사 규칙으로 못 하게 막는다. 투자 순서는 코드 구조 → 검사기 → 실행 검증 → `AGENTS.md`. 검사기의 에러 메시지에 우회 대신 고치는 방법을 적는다. 근거는 아래 "근거: 결정적 제약" |
| 조사 | 결정(2026-11-29): 조사는 GPT Luna(xhigh)가 사실만 모은다. 판단은 Claude가 한다. 조사 원문은 Git에 넣지 않고 필요한 사실만 해당 문서 근거에 옮긴다. 속도는 Normal이 기본이고 사람이 지시할 때만 Fast를 켠다(2026-11-30). 한 조사의 대상은 1~2개로 쪼갠다(2026-12-01: 대상이 많으면 문맥이 압축되면서 임무를 잃었다) |
| AI 규칙 파일 | 결정(2026-11-30): 루트 `AGENTS.md` 하나가 정본. `CLAUDE.md`는 첫 줄 `@AGENTS.md`와 Claude 전용 몇 줄만 둔다(Windows라 링크 파일은 쓰지 않는다). Godot 규칙은 `game/AGENTS.md`에 따로 둔다. 사람이 직접 짧게 쓰고(200줄 아래) 자동 생성하지 않는다. 자동 검사가 줄 수와 파일 안에 적힌 경로가 실제로 있는지 확인한다. 근거는 아래 "근거: AI 도구" |
| 게임 검증 수단 | 결정(2026-11-30): Godot 공식 명령줄과 gdUnit4 씬 실행기(입력 흉내)로 자동 검사가 게임을 켜서 모든 선택지 경로를 돌리고 영상·스크린샷·로그를 남긴다. 현재 검사 범위와 실행 방법은 아래 "게임 실행 검사" |
| 훅 | 결정(2026-11-30): Claude Code와 Codex 훅으로 파일을 고칠 때마다 검사기를 돌리고 프로젝트 폴더 밖 쓰기를 막는다 |
| 스킬 | 결정(2026-11-30): Superpowers의 끝내기 전 검증, 계획 쓰기, 리뷰 요청, 브랜치 마무리를 시험 도입한다. 우리 전용 "Godot 실행 검증" 스킬은 Anthropic `skill-creator`로 만든다. 도입 방식(플러그인 통째 설치 또는 필요한 스킬만 저장소에 복사)과 두 도구의 스킬 폴더 공유 방법은 미결정 |
| MCP | 결정(2026-11-30): 노션 공식 MCP는 쓴다. 슬랙 공식 MCP도 쓴다(2026-11-30 채널 읽기와 채널 만들기 시험 통과. 워크스페이스는 Pro 평가판이고 평가판은 발표 뒤인 12-28에 끝난다). Claude Code는 `.claude/settings.json`에 등록한 슬랙 공식 플러그인으로 붙고, 처음 쓸 때 각자 슬랙 로그인을 한다. Codex는 이 플러그인으로 스킬만 받고 MCP는 아직 안 붙는다. Godot MCP는 팀 도구로 쓰지 않는다(각자 디버깅용은 허용). GitHub MCP는 쓰지 않고 `gh`를 쓴다 |
| 하네스 | 결정(2026-11-30): Claude Code, Codex, Pi를 쓴다. Pi에는 Claude 구독과 ChatGPT 구독을 OAuth로 둘 다 연결한다(Claude 쪽은 Anthropic 약관상 제3자 도구 사용 금지라 계정 제재 위험이 있음을 알고 정함). 규칙 파일·스킬은 셋이 같이 읽는 `AGENTS.md`와 스킬 폴더로 만든다. 훅은 도구마다 형식이 달라 Claude Code·Codex 기준으로 만들고, 어느 도구로 했든 CI 검사가 마지막에 막는다. Oh My Pi는 쓰지 않는다. 근거는 아래 "근거: 하네스" |
| ACP | 결정(2026-11-30): 쓰지 않는다. 편집기와 AI를 잇는 규격이고 우리는 터미널과 Paseo로 일한다 |
| PR 합치는 규칙 | 결정(2026-11-30 킥오프). 승인 기준과 검사 적용 상태는 아래 "구역" |
| Godot 버전 | 결정(2026-11-30 킥오프): 4.7.2 표준판(GDScript). 둘이 반드시 같은 버전을 쓴다 |
| 작업 관리 | 결정(2026-12-01): 작업 지시서는 GitHub 이슈("작업 지시서" 양식), 한 일은 PR, 통과 여부는 PR의 자동 검사 결과. 노션 작업 카드에는 담당·날짜·이슈 링크만 둔다. 진행 상황을 문서에 손으로 쓰지 않는다. 규칙은 `AGENTS.md` "작업 흐름", 근거는 아래 "근거: 작업 기록" |
| 지휘 구조 | 결정(2026-11-30, 2026-12-01 보완, 2026-12-17 변경): Claude 총괄, 감시 Astra 설계·감시, 구현 Astra 구현, Luna 조사. 2026-12-17부터 Luna를 뺀 GPT는 모두 `gpt-6.3-astra`이고 사고 수준은 작업 난이도에 맞춘다. 모델을 역할별로 나눌 이득이 없어서다. 감시와 구현의 검토 루프는 대화가 아니라 PR 댓글로 하고, Astra가 통과시킨 것만 총괄에게 온다. 규칙은 `AGENTS.md` "역할" |
| 브랜치와 이름 | 결정(2026-12-01): dev 같은 통합 브랜치를 두지 않고 main 하나에 작은 PR로 합친다(main이 늘 켜지는 것은 `게임 실행` 검사가 지킨다). 브랜치는 미리 만들지 않고 작업을 집을 때 `<종류>/<작업 ID>`로 딴다. 에이전트마다 워크트리 하나. 커밋·PR 제목은 `<종류>(<범위>): [<작업 ID>] <요약>`. 규칙은 `AGENTS.md` "작업 흐름". 2026-12-02: 구역표가 킥오프보다 넓게 `game/tests/`·`project.godot`·씬을 공용으로 잡아 쌓인 엔진 PR마다 상대 승인이 필요했다. 통합 브랜치 대신 구역표를 킥오프 결정대로 고쳤다(#53) |
| 대사 엔진 | 결정(2026-12-01): 기존 플러그인 없이 직접 만든다. 요구사항, 원칙, 파일 구조, 검사, 번역 절차와 조사 근거는 [game/docs/design/dialogue-engine.md](../game/docs/design/dialogue-engine.md) |

## 그라운드 룰

- 매일 10분 싱크: 어제 한 것, 오늘 할 것, 막힌 것.
- 정한 건 글로 남긴다.
- 갈리면 그 영역 담당이 정한다. 담당이 없는 문제는 시간이 덜 드는 쪽으로 간다.
- 1시간 막히면 말한다.
- 상대가 보낸 메시지(DM, 멘션, 나한테 단 답글)는 읽고 그냥 넘기지 않는다. 바로 답하지 않을 거면 이모지라도 달아 읽었다는 걸 보인다. 이모지 뜻은 아래 "슬랙".
- 2026-12-20부터 12-23까지는 1장만 손댄다. 1장에는 새 기능, 그림, 사운드, 연출, 대사를 자유롭게 넣고 바꾼다. 2장 이후는 버그 수정만 한다. 무엇을 바꾸든 자동 검사는 통과해야 한다.

## 슬랙

| 묶음 | 채널 | 용도 |
|---|---|---|
| 운영 | `#공지` | 정해진 결정과 일정만. 대화는 스레드로 |
| 운영 | `#데일리` | 매일 10분 싱크: 어제 한 것, 오늘 할 것, 막힌 것 |
| 작업 | `#개발` | 코드, Godot, 빌드, 자동 검사 |
| 작업 | `#기획-스토리` | 컨셉, 시나리오, 캐릭터, 대사 |
| 작업 | `#아트` | 그림, UI, 소리, AI 이미지 생성 결과물 |
| 알림 | `#알림-github` | GitHub 알림 전용(이슈, PR, 커밋, 릴리스, 리뷰, PR 검사 결과). 대화하지 않는다 |
| 기타 | `#잡담` | 일 아닌 얘기 |

- 답은 스레드로 단다.
- 결정이 나면 `#공지`에 "결정:"으로 시작하는 글을 올리고 이 저장소 문서나 노션 링크를 붙인다. 슬랙은 90일이 지나면 안 보이므로 결정 본문은 슬랙에 두지 않는다.
- 이모지: 👀 봤음, 🙋 내가 할게, ✅ 끝났음.
- 1시간 막히면 해당 작업 채널에 올린다.
- 연동: GitHub(`#알림-github`), Notion(링크 미리보기, 메시지를 작업 카드로), Google Drive(링크 미리보기). Claude·ChatGPT·Codex 슬랙 봇은 못 쓴다: Claude는 Team·Enterprise 전용이고, Codex 앱은 "Slack에 추가"를 누르면 ChatGPT 워크스페이스 관리자 설정 문서로만 넘어간다(2026-11-30 시도, `@Codex`는 `@ChatGPT` 회사용 앱으로 바뀌는 중). 조사 원문은 `build/research/11-slack-apps.md`.
- 데일리: 슬랙 기본 리마인더(`/remind`)가 평일 오전 10시에 `#데일리`에 알림을 올린다. 각자 그 메시지 스레드에 어제 한 것, 오늘 할 것, 막힌 것을 적는다. 워크플로 템플릿은 주 1회만 돼서 쓰지 않았다.
- 일정 봇의 채널 게시와 PR 동기화는 [일정 봇 설치와 복구](slack-bot.md)에 정리한다.
- 슬랙 "Project Blossom 안내" 캔버스는 이 절을 옮긴 사본이다. 바뀌면 여기를 먼저 고치고 캔버스를 맞춘다.

## 드라이브

팀원 한 명의 개인 구글 계정(5TB) 내 드라이브에 `Project Blossom` 폴더를 두고 다른 팀원을 편집자로 공유한다. 개인 계정은 공유 드라이브를 만들 수 없어서 폴더 공유를 쓴다. 다른 팀원이 올린 파일은 그 팀원 계정 용량을 쓴다.

```
Project Blossom/
├─ 참고자료/            분위기 보드, 레퍼런스 이미지
├─ 아트/캐릭터|배경|UI/  후보/ 원본/
├─ 사운드/              BGM/ 효과음/
├─ 발표/                슬라이드, 시연 영상
└─ 보관/                안 쓰기로 한 것
```

- 후보: AI로 뽑은 시안. `#아트`에 링크를 올려 같이 고른다.
- 원본: 채택된 것의 작업 파일(PSD 등)과 생성 프롬프트.
- 게임에 들어가는 최종 파일은 저장소 `game/`에 넣고 PR로 올린다. 노션 "에셋 목록"에 드라이브 링크와 상태를 적는다.
- 각자 Google Drive 데스크톱 앱을 깔면 PC에 드라이브가 보이고 AI도 파일을 읽을 수 있다. 공유받은 사람은 "공유 문서함"에서 폴더를 "내 드라이브에 바로가기 추가"해야 PC에 보인다.

- 채택된 그림과 소리는 게임이 읽으므로 `game/` 안에 Git으로 넣는다. 후보와 원본은 드라이브와 `build/`에 둔다.

## 일하는 흐름

폴더, 문서 규칙, 이슈·브랜치·커밋·PR 흐름은 `AGENTS.md`에 있다. 사람도 같은 흐름을 따른다.

- 할 일은 GitHub 이슈의 "작업 지시서" 양식으로 연다. 노션 작업 카드에는 담당·날짜·이슈 링크만 둔다. 카드 하나는 반나절 크기.
- 버그는 "버그 보고" 양식으로 연다.

### PR 기본 검사

`PR 규칙`은 main으로 보내는 PR의 브랜치 이름과 제목을 대조하고, 본문 첫 줄의 `Closes #<번호>`가 이 저장소의 열린 이슈를 가리키는지 확인한다. 제목이나 본문을 고치면 다시 검사한다. GitHub CLI에 로그인한 뒤 저장소 루트의 Git Bash에서 PR 번호를 지정해 같은 검사를 실행할 수 있다.

```bash
read -r -p 'PR 번호: ' pr_number
gh api "repos/{owner}/{repo}/pulls/${pr_number}" --jq '{pull_request: .}' |
  python -B tools/check_pr_rules.py
```

`코드 스타일과 AGENTS.md 검사`는 검사기 단위 시험, 규칙 문서 검사, Python과 GDScript의 포맷 및 린트를 실행한다. 규칙 문서의 경로는 Git에 추가된 파일과 폴더를 기준으로 확인한다. 표의 첫 칸이 폴더이면 같은 행의 파일 이름을 그 폴더에서도 찾는다. 와일드카드, 자리 표시, Git이 무시하는 생성물과 개인 설정 경로는 건너뛴다.

저장소 루트에서 Python 3.11 이상과 Git Bash를 사용한다. 가상 환경을 쓰는 경우 활성화한 뒤 명령을 실행한다. CI와 로컬 모두 같은 파일에서 린트 도구 버전을 읽는다.

```bash
python -B -m unittest discover -s tools -p test_workflow_checks.py
python -B tools/check_agents.py
python -m pip install -r tools/requirements-lint.txt
python -m ruff format --check .
python -m ruff check .
git ls-files -z --format='./%(path)' -- '*.gd' | xargs -0 -r gdformat --check
git ls-files -z --format='./%(path)' -- '*.gd' | xargs -0 -r gdlint
```

### 게임 실행 검사

사람 화면에 Godot 창을 띄우지 않는다. 화면을 확인할 때는 `check_game.py`로 녹화하고, 화면 확인이 필요 없으면 `--headless`를 쓴다. 직접 창을 띄워야 하면 `--position -32000,-32000`을 쓴다.

Python 3.11 이상을 설치한 Windows x64에서 저장소 루트의 `python tools/check_game.py`를 실행한다. Linux x86_64에서는 화면을 쓸 수 있는 세션에서 `python3 tools/check_game.py`를 쓴다. 처음 필요한 도구는 `build/toolchain/`에 받는다.

PR마다 `게임 실행` 검사가 `game/`을 두 번 복사한다. 각 복사본은 대본을 따로 변환하고 사용자 데이터와 팩도 따로 만든다. 두 팩 모두 한국어 번역을 CSV와 대조하고 실행기로 분기를 탐색한다.

- **본편 팩**은 `game/대본/` 그대로 만든다. `game/tests/dialogue/main_route.gd`가 팩의 새 게임 버튼부터 화면을 클릭한다. 대사는 현재 글 키에 해당하는 표시 문구와 대조하고, 선택지는 지정한 글 키를 보이는 목록에서 찾아 누른다. 선택을 순서대로 모두 거쳐 지정한 엔딩을 화면에 표시해야 통과한다. 입력 후 같은 대기점에 머물거나 예상 밖 선택·엔딩에 닿으면 실패한다. 배포 검사도 내보낸 실행 파일의 팩에서 같은 경로를 확인한다.
- **견본 팩**은 복사할 때 본편 대본을 빼고 `game/tests/dialogue/fixtures/showcase/대본/`만 넣는다. 고정 문구와 버튼 순서, 두 엔딩, 지도·조사·비무·회귀, 저장·복원·되감기를 이 입력으로 검증한다. 본편 편집 때 견본은 함께 바꾸지 않는다.

`check_game.py`의 팩 검사와 본편 대본 전체를 탐색하는 시험은 `Search.explore_pack`을 쓴다. 팩마다 고유 방문 노드 300,000개와 조사 간선 1,200,000개를 한도로 둔다. 배포 빌드의 팩 검사에도 같은 한도를 쓴다. 노드와 간선 수로 탐색에 쓸 시간을 제한한다. [분기 검사의 판정](../game/docs/design/dialogue-engine.md#분기-검사의-판정)과 `Search.explore`의 기본 한도는 그대로다. 어느 한도든 초과하면 탐색 미완료로 실패하고 남은 위치는 미확인으로 표시한다. 로그의 `탐색 비용`에서 팩별 탐색 시간과 장면별 방문·간선 수를 확인한다.

본편 경로가 승인되기 전에는 현재 팩의 `시험_안내선택`을 눌러 `함께도착`까지 간다. 본편으로 교체할 때는 승인된 선택 글 키 순서와 엔딩 ID를 `main_route.gd`의 `CHOICES`와 `ENDING`에 반영한다. 모듈이나 팝업을 거치는 경로는 그 화면을 조작하는 시험도 추가한다. 첫 문구만 바꾸는 경우와 진행 버튼의 연결을 끊는 경우는 `route_variants.gd`가 같은 조작 코드로 구별한다.

`game/tests/` 아래의 `extends SceneTree` 시험을 모두 찾아 헤드리스로 실행한다. `tools/check_game.py`의 `SAMPLE_SCRIPTS`에 든 시험은 견본 복사본에서, `main_route.gd`는 본편 팩에서, 나머지는 본편 복사본에서 돈다. gdUnit4 6.2.3은 본편 복사본에서 첫 씬을 띄워 다섯 프레임 뒤에도 제목이 보이는지 확인한다.

본편 타이틀 녹화(`title.avi`, 60프레임)와 견본 대사 진행 녹화(`dialogue.avi`, 420프레임)는 모든 프레임을 다시 읽어 확인한다. 두 영상, 시험 결과(`results.xml`), 로그(`check.log`)는 로컬에서는 명령이 출력한 `build/game-check/` 아래 폴더에, GitHub에서는 Actions 실행의 `game-check` 아티팩트에 있다.

### 배포 빌드

`main`에 변경이 들어오면 GitHub Actions의 **배포 빌드**가 Windows 실행 파일을 만든다. 수동으로 실행하려면 같은 워크플로에서 **Run workflow**를 누른다.
성공한 실행의 **Artifacts**에서 `ProjectBlossom-windows-<짧은 커밋 해시>`를 내려받고, 압축을 풀어 `ProjectBlossom.exe`를 연다.

### 구역

| 구역 | 주인 |
|---|---|
| 코드, 스토리 파일(GDScript, 시험 `game/tests/`, 대사 화면 씬, 타이틀 씬 `game/scenes/title/*.tscn`, `project.godot`, 대본, 대사 도구, 기능 설계 문서 `game/docs/design/*.md`, 웹 서비스 `web/`의 그림 외 파일, 스토리 원고 `game/docs/story/*.md`, 공용 UI 테마·부품 `game/scenes/common/`의 코드·씬·테마) | 김시열 |
| 그림 파일(.png .jpg .jpeg .webp .svg). 어느 폴더에 있어도 다른 구역보다 먼저 판정한다 | 이채운 |
| 공용: 작업 방식 문서, AI 규칙 파일(`AGENTS.md`), 자동 검사 설정 | 없음. 누가 고치든 상대 승인 |

경로별 담당은 [구역표](../.github/review-zones.json) 한 곳에서 고친다. 파일 경로가 정확히 맞으면 그 구역을 쓰고, 나머지는 폴더 기준을 위에서부터 본다. 목록에 없는 경로도 상대 승인을 기다린다. 근거는 [킥오프 회의록](https://app.notion.com/p/428c2664413781698a61cb30a6e82e61)에 있다.

`구역 검사 미리보기`는 main의 검사기와 구역표로 PR의 변경 경로를 읽는다. 파일을 옮기면 옛 경로와 새 경로를 모두 본다. 상대 승인이 필요하면 그 사람이 지금 커밋을 승인했는지 확인한다. PR이나 리뷰가 바뀌면 다시 검사한다. 같은 저장소의 팀원 PR에 상대가 현재 커밋을 승인하면 Actions가 해당 PR과 커밋의 `pull_request` 실행에서 실패한 미리보기 작업도 다시 돌린다. 승인 시점에 아직 실행 중이면 `review-zones-rerun.yml`이 최초 실행의 완료 이벤트를 받아 처리한다. 재실행 직전에 현재 커밋과 상대 승인을 다시 확인하고, 새 커밋이 올라왔거나 승인이 철회됐으면 건너뛴다. 재실행 결과로 다시 재실행하지 않는다. 승인 뒤 새로 도는 리뷰 검사와 이 재실행은 서로 취소하지 않는다. 실행의 PR 번호는 GitHub의 연결 정보에서 확인한다. 연결이 비어 있을 때만 워크플로의 고정 실행 제목과 현재 PR의 저장소·브랜치·커밋을 대조한다. 포크나 팀원 외 PR은 자동 재실행하지 않으며, 두 팀원 외 계정이 작성한 PR은 구역 판정도 보류해 병합을 막는다.

`main 보호` 규칙은 직접 푸시·강제 푸시·main 삭제를 막는다. 우회 목록은 비어 있어 관리자도 PR을 거친다. 모든 PR은 `구역 검사 미리보기`와 `구역 검사 테스트`를 통과해야 한다. 전체 PR에 일괄로 요구하는 승인 수는 0이다. 구역별 승인은 Actions가 판정하고, 워크플로와 [CODEOWNERS](../.github/CODEOWNERS)를 고칠 때는 GitHub도 상대의 코드 오너 리뷰를 요구한다.

PR 브랜치에 최신 main을 가져오는 것은 선택이다. 합칠 때는 커밋을 하나로 묶어 기록을 한 줄로 유지하고, 합친 작업 브랜치는 자동으로 지운다. PR에서 자동 병합을 켜 두면 조건을 충족했을 때 합쳐진다. 이 규칙을 도입한 [PR #1](https://github.com/shotgun1107/project-blossom/pull/1)만 보호를 켜기 전에 합쳤다.

#### PR 감시 알림

이채운의 리뷰와 PR 종료를 Paseo에서 알림 받고 싶을 때 로컬 감시기를 켠다. 구역 검사 재실행은 위의 Actions가 맡으므로 자동 병합을 위해 켜 둘 필요는 없다. 저장소 루트에서 `gh auth status`로 로그인 상태를 확인한 뒤 Paseo 터미널의 Git Bash에서 실행한다.

```bash
python -B -m tools.pr_watch --agent-id '<총괄 에이전트 ID>'
```

기본 주기는 120초다. `--interval 초` 또는 `PR_WATCH_INTERVAL`로 바꿀 수 있으며, `PR_WATCH_AGENT_ID`로 에이전트 ID를 줄 수도 있다. 같은 체크아웃에서 다시 켜면 `build/pr-watch/state.json`을 이어 쓴다. 첫 주기는 기준 상태만 저장한다. 이후 이채운이 제출한 리뷰와 PR 종료를 묶어 알린다. 실패한 전송은 다음 주기에 다시 시도한다. 감시기에 남아 있는 재실행 기능은 Actions 쓰기 권한이 있을 때만 동작한다.

중지할 때는 실행한 터미널에서 `Ctrl+C`를 누른다. 시작·종료와 실패 기록은 `build/pr-watch/watch.log`에서 확인한다.

### 문서 하나

1. 노션 회의록이나 메모에서 상의한다.
2. 정해지면 결과를 저장소 문서에 쓴다.
3. PR로 올려 상대가 읽고 의견을 단다.
4. 합쳐지면 확정이다. 노션에는 링크만 남긴다.

### 설계

1. 처음 한 번, 둘이 뼈대 설계를 한다: 게임 흐름과 화면 목록, 시스템 목록과 맞닿는 지점, 이름표 목록.
2. 임시 그림으로 타이틀 → 대화 한 장면 → 선택지 → 끝까지 먼저 돌아가게 만든다.
3. 반나절 넘게 걸리거나 상대 작업에 영향을 주는 기능만 설계 문서를 쓴다. 양식은 [game/docs/design/_template.md](../game/docs/design/_template.md).
4. 설계 문서가 합쳐지면 작업 지시서 이슈로 쪼갠다.

### 안 꼬이게 하는 약속

- 같은 파일을 둘이 동시에 고치지 않는다. 특히 Godot 씬 파일.
- 프로젝트 설정이나 공용 씬을 건드리면 카드의 "공용 파일 건드림"에 표시한다.
- AI가 됐다고 해도 자동 검사 결과만 믿는다.
- main은 언제 받아도 게임이 켜지는 상태로 둔다.

## 근거: 작업 기록

출처는 같은 오너의 다른 AI 오케스트레이션 프로젝트(KIR, 비공개 저장소)의 운영 기록이다.

| 사실 | 출처 |
|---|---|
| AI가 손으로 갱신하던 현황 문서가 26일 만에 9.5배로 커지고, 끝난 일을 미완으로 적었다 | KIR `docs/workflow.md` "근거 요약" |
| 버전·날짜·current 이름의 문서가 병존하고, 같은 사건을 여러 보고서에 다시 쓰고, 현재 안내와 옛 승인 문구가 한 문서에 섞였다 | KIR `docs/workflow.md` "근거: 이 프로젝트에서 일어난 일" P03~P05 |
| 이슈를 지시서로, PR을 한 일로, 검사 결과를 PR 댓글로 자동 기록하는 방식으로 바꾸고 기록을 이슈·PR만으로 복기한다 | KIR `docs/workflow.md` "결정 상태" |
| 같은 워커를 다음 이슈에 이어 쓰자 한 세션이 이슈 두 개 만에 문맥 393k가 됐다. 이후 이슈 하나가 끝나면 워커를 보관한다 | KIR `docs/workflow.md` "결정 상태"(#129) |
| 위임·병렬은 총 토큰을 크게 늘리고 품질은 대개 그대로였다. 나눌 수 있는 독립 과제가 클 때만 이득이었다 | KIR `docs/workflow.md` "근거: 워커 사용" |

## 근거: 문서 위치

조사일 2026-11-29. Luna가 원문을 열었다고 보고한 자료다. 총괄이 원문을 다시 대조하지는 않았다.

| 사실 | 출처 |
|---|---|
| OpenAI의 한 제품팀은 설계 문서, 제품 명세, 작업 계획을 저장소 `docs/`에 두고 짧은 `AGENTS.md`를 목차로 썼다. 저장소 밖 지식은 에이전트에게 "effectively doesn't exist"라고 썼다 | [Harness engineering](https://openai.com/index/harness-engineering/) (2026-02-11) |
| 문서가 Confluence와 저장소에 나뉜 팀이 "Even two places are too many to search"라고 보고하고, 정본을 코드 옆 저장소로 모았다 | [Achievers Engineering](https://achievers.engineering/documentation-part-2-still-running-through-the-6-with-documentation-woes-ce84d6bbc5ea) (2021-11-29) |
| Notion으로 옮긴 뒤 Git 문서와 Notion 사이에 중복과 낡은 페이지가 생겼고, 버전 관리 문서를 Notion에 복제하지 않기로 했다 | [Lethain](https://archive.lethain.com/archive/refactoring-internal-documentation-in-notion-ba2e/) (2026-02-11) |
| 저장소 문서를 정본으로 두고 Notion에는 자동 복사본만 둔 팀이 있다 | [Swiftlane](https://swiftlane.com/blog/syncing-docs-from-code-repositories-to-notion/) (2022-05-03) |
| 노션 MCP로 노션 설계를 AI가 직접 읽는 방식은 노션 제작 데모만 확인됐다. 써본 팀의 보고는 없다 | [Claude Code × Notion Demo](https://notion.notion.site/claude-code-notion-demo) |
| 노션 MCP로 페이지를 통째로 갈아끼우면 줄 단위 댓글이 사라지고, 일부만 고치면 남는다 | 총괄이 2026-11-29 직접 시험 |

## 근거: 결정적 제약

| 사실 | 출처 |
|---|---|
| 에이전트 환경 투자는 코드 구조 → 린트·타입·테스트 → 실행·형식 검증 → 문장 규칙(`AGENTS.md`, 스킬) 순으로 비중을 둔다. 문장 규칙은 강제할 수 없어서 판단이 필요한 곳에만 쓴다 | Lauren Tan, [All Code Is Slop (Except Mine)](https://www.youtube.com/watch?v=O_zcc6Xl12g) (AI Engineer, 2026-11-14) |
| 코드에 남은 임시 우회는 다음 에이전트가 그대로 복사한다. 쓰기 까다로운 API는 금지하고 지정한 래퍼에서만 허용했다. 최상위 폴더로 경계를 나누고 경계를 넘는 import를 린트로 막았다 | 같은 발표 |
| 코드 리뷰를 코드 줄 대신 검증 산출물(실행 영상, 스크린샷, 검증 결과)을 보는 일로 바꿨다 | 같은 발표 |
| 자동화 전에 반복 실수를 막는 린트 → 기존 안티패턴 정리 → 검증 체계 순서로 기반을 다진다. 기반 없이 자동화하면 저품질 코드와 토큰 비용만 늘어난다 | 같은 발표 |

발표 내용은 오너가 붙여 준 요약으로 확인했다. 총괄은 영상을 직접 보지 않았다. 발표의 성과 수치(PR 수, 되돌림 비율)는 발표자 자체 보고다.

## 근거: AI 도구

조사일 2026-11-30. Luna가 원문을 열었다고 보고한 자료다. 총괄이 원문을 다시 대조하지는 않았다. 조사 원문은 Git 밖 `build/research/06~08`에 있다.

| 사실 | 출처 |
|---|---|
| Anthropic은 `CLAUDE.md`를 파일당 200줄 아래로 두라고 하고, 길면 문맥을 더 쓰고 지시 준수가 떨어질 수 있다고 쓴다. `AGENTS.md`를 함께 쓰려면 `CLAUDE.md` 첫 줄에 `@AGENTS.md`를 두라고 하며, Windows에서는 링크 파일 대신 이 방식을 쓰라고 한다 | [Claude Code 메모리 문서](https://code.claude.com/docs/en/memory) |
| Codex는 루트부터 현재 폴더까지의 `AGENTS.md`를 합쳐 읽고 기본 합산 한도는 32 KiB다. 하위 폴더 파일로 범위를 나눌 수 있다 | [Codex AGENTS.md 문서](https://learn.chatgpt.com/docs/agent-configuration/agents-md) |
| `AGENTS.md`가 있을 때 Codex의 실행 시간 중앙값이 28.64%, 출력 토큰이 16.58% 줄었다(10개 저장소, 124개 PR) | [arXiv 2601.20404](https://arxiv.org/abs/2601.20404) (2026-01-28) |
| 생성된 규칙 파일과 개발자가 쓴 규칙 파일 모두 성공률을 올리지 못했고 추론 비용은 20% 넘게 늘었다 | [arXiv 2602.11988](https://arxiv.org/abs/2602.11988) (2026-02-12) |
| 조사한 규칙 파일의 40.4%는 수정 기록이 한 번뿐이었다. 여러 형식을 같이 둔 저장소의 대응 섹션 16.1%가 서로 달랐다 | [arXiv 2611.02383](https://arxiv.org/abs/2611.02383) (2026-11-02) |
| 공개 저장소 2,500개 이상의 `AGENTS.md`를 보니 실행 명령, 금지선, 실제 코드 예시가 반복해서 나타났다 | [GitHub 블로그](https://github.blog/ai-and-ml/github-copilot/how-to-write-a-great-agents-md-lessons-from-over-2500-repositories/) (2025-11-19) |
| Godot 4.7 명령줄은 `--headless`, `--write-movie`, `--quit-after`, `--fixed-fps`를 제공한다. 화면 없는 실행은 화면 확인을 대신하지 못한다 | [Godot 명령줄 문서](https://docs.godotengine.org/en/4.7/tutorials/editor/command_line_tutorial.html), [Movie Maker 문서](https://docs.godotengine.org/en/4.7/tutorials/animation/creating_movies.html) |
| gdUnit4 씬 실행기는 키보드·마우스 입력을 흉내 내고 GitHub Actions와 연동된다. 화면이 필요한 테스트는 리눅스에서 가상 디스플레이(`xvfb-run`)로 돌리라고 안내한다 | [gdUnit4 README](https://github.com/godot-gdunit-labs/gdUnit4/blob/master/README.md) |
| 확인한 Godot MCP 8개는 모두 개인·소규모 저장소(별 0~102개)였고 4.7.2를 실제로 검증한 기록이 없었다. 대부분 편집기 안에서 임의 코드를 실행할 수 있고, 한 저장소는 자기 토큰이 샌드박스가 아니라고 밝혔다 | [NPGameDev/godot-mcp-toolkit](https://github.com/NPGameDev/godot-mcp-toolkit), [rackrot/godot-mcp](https://github.com/rackrot/godot-mcp) 외 6개 |
| MCP 도구가 많으면 도구 설명이 문맥을 차지해 비용과 지연이 늘 수 있고, MCP 입력을 통한 프롬프트 주입 위험이 있다 | [OpenAI MCP 문서](https://developers.openai.com/api/docs/guides/tools-connectors-mcp) |
| Superpowers는 Jesse Vincent가 만든 MIT 스킬 모음이다. 별 약 31만 6천 개, v7.0.0은 2026-10-10 릴리스 | [obra/superpowers](https://github.com/obra/superpowers) |
| 스킬 폴더는 Claude Code가 `.claude/skills/`, Codex가 `.agents/skills/`로 서로 다르다. 한 폴더를 두 도구가 함께 읽는다는 공식 안내는 없다 | [Claude Code 스킬](https://code.claude.com/docs/en/skills), [Codex 스킬](https://developers.openai.com/codex/skills) |
| ACP는 Zed와 JetBrains가 만든 편집기와 코딩 에이전트 사이의 통신 규격이다 | [ACP 소개](https://agentclientprotocol.com/get-started/introduction) |
| 슬랙 공식 MCP가 무료 워크스페이스에서 되는지 공식 문서에 명시가 없다. 2026-11-30 우리 워크스페이스에서 직접 시험해 읽기와 채널 만들기가 됐다. 이때 워크스페이스는 Pro 평가판이었으므로 무료에서 되는지는 아직 확인되지 않았다. 채널 이름 바꾸기 도구는 없다. Codex용 플러그인은 스킬만 설치하고 MCP는 연결하지 않는다 | [슬랙 MCP 안내](https://slack.com/help/articles/48855576908307-Guide-to-the-Slack-MCP-server), [슬랙 플러그인](https://docs.slack.dev/ai/slack-skills-plugin) |

## 근거: 하네스

조사일 2026-11-30. Luna가 원문을 열었다고 보고한 자료다. 총괄이 원문을 다시 대조하지는 않았다. 조사 원문은 Git 밖 `build/research/09~10`에 있다.

| 사실 | 출처 |
|---|---|
| Pi는 libGDX 제작자 Mario Zechner가 만든 최소 하네스다. 기본 도구 4개(read, bash, edit, write), MIT, 별 약 12만 5천, v1.7.0(2026-11-27). `AGENTS.md`·`CLAUDE.md`와 Claude·Codex 스킬 폴더를 읽고, 훅·확장·MCP를 지원한다. 하위 에이전트는 기본 기능에 없다 | [earendil-works/pi](https://github.com/earendil-works/pi), [제작자 글](https://mariozechner.at/2025-11-30-pi-coding-agent) |
| Oh My Pi는 Pi의 포크다. LSP, 디버거, 브라우저, 내장 도구 31개, 하위 에이전트, 승인 모드를 더했다. MIT, 별 약 4만, v19.3.0(2026-11-29) | [can1357/oh-my-pi](https://github.com/can1357/oh-my-pi) |
| Anthropic은 Claude 구독(Pro/Max) 로그인을 제3자 도구에서 쓰는 것을 허용하지 않는다고 공식 문서에 적었다. Pi와 Oh My Pi는 이 로그인을 기술적으로 제공하지만 약관상 쓸 수 없다. ChatGPT 로그인을 두 도구에서 써도 되는지는 확인되지 않았다 | [Claude Code 법률·인증 문서](https://code.claude.com/docs/en/legal-and-compliance) |
| 같은 모델(DeepSeek V4 Flash)로 앱 작업 30개를 돌렸을 때 Pi 20개, Oh My Pi 17개 성공. 평균 토큰은 Oh My Pi가 33% 많았다. 추론 수준 설정이 달라 완전히 같은 조건은 아니다 | [Composio 비교](https://composio.dev/content/pi-vs-omp) (2026-09-01) |
| 같은 모델이라도 하네스에 따라 해결률이 최대 44%p 달랐고, 모델이 바뀌면 하네스 순위도 바뀌었다(하네스 6개 × 모델 3개, 1,800회) | [arXiv 2610.32131](https://arxiv.org/abs/2610.32131) |
| 그 밖에 활발한 하네스: OpenCode, GitHub Copilot CLI, Gemini CLI, Goose, Crush, Cline CLI, Amp. 하네스마다 규칙 파일 이름, 스킬 폴더, 훅 형식이 다르고 Paseo는 이를 서로 바꿔주지 않는다 | [Paseo 공급자 문서](https://paseo.sh/docs/providers), 각 공식 문서 |

## 근거: 저장소 공개

| 사실 | 출처 |
|---|---|
| GitHub 무료 계정의 비공개 저장소는 브랜치 보호와 룰셋을 쓸 수 없다. 공개 저장소는 쓸 수 있다 | [GitHub 보호 브랜치 문서](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches) |
| 무료 계정 비공개 저장소의 Actions는 월 2,000분, 공개 저장소의 표준 러너는 무료다 | [GitHub Actions 요금](https://docs.github.com/en/billing/concepts/product-billing/github-actions) |
