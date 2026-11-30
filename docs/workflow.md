# 작업 방식

작업 방식의 결정 상태와 근거를 적는다. 게임의 목적과 범위는 [game/docs/charter.md](../game/docs/charter.md)에 있다.

`AGENTS.md`를 만들기 전까지는 정해진 규칙도 이 문서에 둔다. `AGENTS.md`를 만들면 규칙은 거기로 옮기고 이 문서에는 결정 상태와 근거만 남긴다.

## 결정 상태

| 주제 | 상태 |
|---|---|
| 최종 결정자 | 결정(2026-11-29): 작업은 둘 다 어느 영역이든 한다. 갈릴 때 정하는 사람을 영역마다 둔다. 코드는 코드 담당. 그림·스토리 담당은 미결정 |
| 그라운드 룰 | 결정(2026-11-29): 아래 "그라운드 룰" |
| 도구 | 결정(2026-11-29): 대화 슬랙(무료 플랜 MCP 확인 전), 일정·할 일·회의록·에셋 목록은 노션, 코드·문서·검토는 GitHub, 그림 후보는 구글 드라이브 |
| 문서 위치 | 결정(2026-11-29): 문서 본문은 저장소가 정본이다. 노션에는 링크만 건다. 문서도 PR로 검토한다. 근거는 아래 "근거: 문서 위치" |
| 옵시디언 | 결정(2026-11-29): 팀 도구에서 뺀다. 저장소 문서를 여는 개인 도구로만 쓴다 |
| 저장소 공개 | 결정(2026-11-29): 공개. 근거는 아래 "근거: 저장소 공개" |
| 폴더 구조 | 결정(2026-11-30): 운영 층은 루트, 빌드 본체는 `game/`. 아래 "폴더" |
| 설계 방식 | 결정(2026-11-29): 처음에 둘이 뼈대 설계 → 큰 기능만 한 장 설계 문서 → 확정 뒤 작업 카드로 쪼갠다 |
| 조사 | 결정(2026-11-29): 조사는 GPT Luna(xhigh, fast)가 사실만 모은다. 판단은 Claude가 한다. 조사 원문은 Git에 넣지 않고 필요한 사실만 이 문서 근거에 옮긴다 |
| 자기 구역 PR을 사람 승인 없이 합칠지 | 미결정 |
| Godot 버전 | 미결정. 둘이 같은 버전을 쓴다 |
| 그림·스토리 담당 | 미결정 |

## 그라운드 룰

- 매일 10분 싱크: 어제 한 것, 오늘 할 것, 막힌 것.
- 정한 건 글로 남긴다.
- 갈리면 그 영역 담당이 정한다. 담당이 없는 문제는 시간이 덜 드는 쪽으로 간다.
- 1시간 막히면 말한다.
- 2026-12-20부터 새 기능을 넣지 않는다. 버그 수정과 발표 준비만 한다.

## 폴더

| 경로 | 내용 | Git |
|---|---|---|
| `game/` | Godot 프로젝트. 이 폴더만 떼어도 열리고 빌드된다. 자동 검사는 여기서 돈다 | 포함 |
| `game/docs/` | 게임 설계 정본. `.gdignore`가 있어 Godot이 훑지 않는다 | 포함 |
| `docs/` | 작업 방식(이 문서) | 포함 |
| `tools/` | 운영 스크립트: 검사기, 그림 후처리, 그림 생성 워크플로 | 포함 |
| `.github/` | PR 양식, 자동 검사 | 포함 |
| `.claude/settings.json`, `.mcp.json` | 공유 AI 설정 | 포함 |
| `.claude/settings.local.json` | 개인 AI 설정 | 제외 |
| `build/` | 내보낸 실행 파일, 로그, 그림 후보 사본, 조사 원문. 임시 파일은 `build/tmp/` | 제외 |

- 프로젝트 폴더 밖과 `/tmp`에는 아무것도 만들지 않는다.
- 채택된 그림과 소리는 게임이 읽으므로 `game/` 안에 Git으로 넣는다. 후보와 원본은 드라이브와 `build/`에 둔다.

## 문서 규칙

| 내용 | 자리 |
|---|---|
| 작업 방식과 근거 | `docs/`, 주제당 파일 하나 |
| 게임 설계 | `game/docs/`, 주제당 파일 하나 |
| 작업 중 임시물 | `build/`, 끝나면 지운다 |

- 이름에 날짜, 버전, 순번, final, current를 넣지 않는다. 같은 주제의 문서가 있으면 거기에 합친다.
- 문서는 그것만 읽어도 이해되는 최신 전체본이다. 날짜별 보고서를 쌓지 않는다.
- 한 사실은 한 문서에만 적는다. 다른 곳에서는 문서와 절 이름으로 가리킨다.
- 노션에는 본문을 복사하지 않고 링크만 건다.

## 일하는 흐름

### 할 일 하나

1. 노션 "작업"에 카드를 만든다. 카드 하나는 반나절 크기.
2. 집는 사람이 담당자에 이름을 건다.
3. 자기 브랜치에서 작업한다. main은 직접 건드리지 않는다.
4. PR을 올리면 자동 검사가 돈다.
5. 검사를 통과하면 main에 합친다. 사람 승인 범위는 미결정.
6. 카드를 완료로 옮기고 PR 링크를 적는다.

### 문서 하나

1. 노션 회의록이나 메모에서 상의한다.
2. 정해지면 결과를 저장소 문서에 쓴다.
3. PR로 올려 상대가 읽고 의견을 단다.
4. 합쳐지면 확정이다. 노션에는 링크만 남긴다.

### 설계

1. 처음 한 번, 둘이 뼈대 설계를 한다: 게임 흐름과 화면 목록, 시스템 목록과 맞닿는 지점, 이름표 목록.
2. 임시 그림으로 타이틀 → 대화 한 장면 → 선택지 → 끝까지 먼저 돌아가게 만든다.
3. 반나절 넘게 걸리거나 상대 작업에 영향을 주는 기능만 설계 문서를 쓴다. 양식은 [game/docs/design/_template.md](../game/docs/design/_template.md).
4. 설계 문서가 합쳐지면 작업 카드로 쪼갠다.

### 안 꼬이게 하는 약속

- 같은 파일을 둘이 동시에 고치지 않는다. 특히 Godot 씬 파일.
- 프로젝트 설정이나 공용 씬을 건드리면 카드의 "공용 파일 건드림"에 표시한다.
- AI가 됐다고 해도 자동 검사 결과만 믿는다.
- main은 언제 받아도 게임이 켜지는 상태로 둔다.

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

## 근거: 저장소 공개

| 사실 | 출처 |
|---|---|
| GitHub 무료 계정의 비공개 저장소는 브랜치 보호와 룰셋을 쓸 수 없다. 공개 저장소는 쓸 수 있다 | [GitHub 보호 브랜치 문서](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches) |
| 무료 계정 비공개 저장소의 Actions는 월 2,000분, 공개 저장소의 표준 러너는 무료다 | [GitHub Actions 요금](https://docs.github.com/en/billing/concepts/product-billing/github-actions) |
