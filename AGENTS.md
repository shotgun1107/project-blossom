# Project Blossom 작업 규칙

2인 팀(김시열, 이채운)이 Godot 4.7.2로 만드는 미연시다. 사람과 AI 모두 이 규칙을 따른다. 결정의 근거는 `docs/workflow.md`에 있다.

## 이 저장소

| 경로 | 내용 |
|---|---|
| `game/` | Godot 프로젝트. 이 폴더만 떼어도 열리고 빌드된다 |
| `story/` | 스토리 위키(옵시디언): 원고·세계관·인물·장별 원고. `story/실험실/`은 미채택 창작 실험 |
| `game/docs/` | 게임 설계 정본. `charter.md` 목적·범위·날짜, `concept.md` 컨셉, `design/` 기능 설계 |
| `docs/workflow.md` | 작업 방식의 결정 상태와 근거, 팀 도구(슬랙, 드라이브) 사용법 |
| `tools/` | 운영 스크립트: 검사기, 게임 실행 검사 |
| `.github/` | 이슈·PR 양식, 자동 검사, 구역표(`review-zones.json`) |
| `.claude/settings.json`, `.mcp.json` | 공유 AI 설정. 개인 설정 `.claude/settings.local.json`은 Git 제외 |
| `build/` | Git 제외. 생성물, 로그, 워크트리(`build/wt/`), 임시 파일(`build/tmp/`), 조사 원문(`build/research/`) |

## 무엇을 할 때 무엇을 읽나

| 할 일 | 읽을 문서 |
|---|---|
| 모든 작업 | 이 문서, 해당 이슈 본문과 댓글(`gh issue view N --comments`) |
| 게임의 방향·범위 판단 | `game/docs/charter.md`, `game/docs/concept.md` |
| 판단이 갈릴 때 무엇을 우선할지(창작 기원·상위 방향성) | `game/docs/direction.md` |
| 두 근본 연구를 지나 도달한 창작적 사유(0~3축 에세이). 설정·지침·확정 철학이 아니다. 동의·반대·다른 가능성 모두 열려 있다 | `game/docs/essays.md` |
| 대사 엔진·대본 | `game/docs/design/dialogue-engine.md` |
| 대본의 화면·소리 연출 | `game/docs/design/stage-effects.md` |
| 장별 게임성 모듈과 대본 연결 | `game/docs/design/chapter-module.md` |
| 현장조사 정의·클릭 영역·완료 판정 | `game/docs/design/investigation-module.md` |
| 스토리 원고·세계관·인물·장별 원고(옵시디언 위키) | `story/README.md` |
| 원고·대본 변환 | `game/docs/design/script-conversion.md` |
| 회귀·세이브와 전역 단서 | `game/docs/design/global-clues.md` |
| 강제 구간 회귀·저장 슬롯 3종 | `game/docs/design/regression-slots.md` |
| 1장 강호 노드 맵·층별 경로 선택 | `game/docs/design/wuxia-map.md` |
| 1장 1대1 비무·초식과 심법·합 쳐내기 | `game/docs/design/wuxia-duel.md` |
| 추리 보드의 카드·실·해석과 저장 | `game/docs/design/deduction-board.md` |
| 엔진·대본 도구의 구조, 확장 비용과 세이브 호환 위험을 검토할 때 | `game/docs/design/architecture-review.md` |
| 엔딩 코드 발급과 타이틀의 커뮤니티 연결 | `game/docs/design/ending-code.md` |
| 새 기능 설계 | `game/docs/design/_template.md` |
| 종료된 자연·신·괴이 연구 자료를 참고할 때(정본 아님) | `git show origin/research/nature-god-anomaly:research/nature-god-anomaly/INDEX.md`. 창작 가설은 작가 결정 없이 정본에 넣지 않는다 |
| 게임 실행 검사 | `docs/workflow.md` "게임 실행 검사" |
| Godot 웹 내보내기·Vue 게임 페이지 연결과 저장 검증 | `game/docs/design/web-export.md` |
| 누구 승인이 필요한지 | `docs/workflow.md` "구역" |
| 작업 방식을 정하거나 바꿀 때 | `docs/workflow.md` |

## 역할

| 역할 | 누가 | 하는 일 |
|---|---|---|
| 코드·스토리 최종 결정 | 김시열 | 원고를 쓰고 코드·스토리 방향을 정한다 |
| 그림 최종 결정 | 이채운 | 그림을 만들고 그림 방향을 정한다 |
| 총괄 | Claude | 사람과 소통, 이슈(지시서) 작성, 에이전트 배치, 문서 관리, PR 병합 |
| 설계·감시 | 감시 Astra `gpt-6.3-astra` | 설계 초안 작성, 구현 PR 리뷰. 통과한 것만 총괄에게 올린다 |
| 구현 | 구현 Astra `gpt-6.3-astra` | 이슈 범위의 구현과 검사 |
| 조사 | Luna `gpt-6-luna`(xhigh) | 사실만 모은다. 판단·추천은 하지 않는다 |

- Luna를 뺀 GPT 에이전트는 모두 `gpt-6.3-astra`다. 사고 수준은 총괄이 작업 난이도에 맞춰 정한다. 감시와 구현은 서로 다른 에이전트가 맡는다.

- 팀 경계: 스토리 작업은 `story/`만 고친다(`game/` 코드·대본 YAML은 건드리지 않는다). 게임 작업은 김시열이 확정한 `story/장/` 원고를 읽어 `game/대본/`으로 옮기기만 하고 `story/`를 고치지 않는다.

- 에이전트에게는 이슈 번호만 준다. 지시서는 이슈 본문에 있다. 첫 지시는 한 줄: "AGENTS.md를 읽고 `gh issue view N --comments`대로 작업한다."
- 구현 Astra는 총괄에게 보고하지 않는다. 구현 Astra와 감시 Astra는 PR 댓글로 주고받고, 서로 알릴 때만 Paseo 메시지로 PR 번호를 보낸다. 감시 Astra가 통과시키면 총괄에게 PR 번호와 판정을 보낸다. 예외: 사람의 결정이 필요한 질문은 감시 Astra가 바로 총괄에게 보낸다.
- 요구사항, 공통 인터페이스, 설계 문서를 바꿔야 하면 멈추고 PR(또는 이슈) 댓글로 묻는다.
- 이슈 하나가 끝나면(PR 병합) 구현 에이전트는 보관하고 다음 이슈는 새 에이전트에게 준다. 감시 Astra는 맡은 설계 묶음이 끝날 때까지 이어서 맡는다.
- 문맥이 압축되면 다음 행동 전에 이 문서와 `gh issue view N --comments`를 다시 읽는다. 이 작업의 진행 기록은 이슈·PR 댓글과 `build/<작업 ID>/`의 파일이다.
- 큰 파일과 긴 출력은 문맥에 통째로 올리지 않는다. `grep`·줄 범위로 읽고, 시험·로그 출력은 `build/<작업 ID>/`에 파일로 쓴 뒤 요약과 실패 부분만 본다.

## 작업 흐름

기록은 GitHub 이슈와 PR에 저절로 남게 한다. 맡긴 것은 이슈, 한 것은 PR의 커밋, 통과 여부는 PR에 붙은 자동 검사 결과다. 진행 상황을 문서에 손으로 따로 쓰지 않는다.

1. **이슈**: 작업 하나(기능 하나, 설계 하나)는 이슈 하나다. "작업 지시서" 양식으로 연다. 제목은 `<작업 ID>: <목표 한 줄>`. 작업 ID는 뜻 있는 영어 소문자와 하이픈(예: `dialogue-runner`). 본문: 목표, 완료 조건, 고쳐도 되는 파일, 건드리면 안 되는 것, 검사 명령. 총괄이 연다. 승인된 설계 문서에 작업 목록이 있으면 Astra가 그대로 열 수 있다.
2. **노션**: 노션 작업 카드에는 담당, 날짜, 이슈 링크만 둔다. 지시서 본문은 이슈에만 쓴다.
3. **브랜치**: `<종류>/<작업 ID>`. main에 직접 커밋하지 않는다.
4. **커밋과 PR 제목**: `<종류>(<범위>): [<작업 ID>] <요약>`. 요약은 한국어 한 줄로 쓰고 동사 현재형(…ㄴ다/는다)으로 끝낸다(예: 한다, 고른다, 만든다, 읽는다). 커밋 본문에는 왜 바꿨는지 쓴다. PR은 하나로 묶어 합치므로 main에 남는 것은 PR 제목이다.
5. **PR**: 작업 하나에 PR 하나. 본문 첫 줄은 `Closes #<이슈 번호>`. 덜 됐으면 Draft로 연다. 변경은 400줄 안쪽을 권장하고 넘으면 쪼갠다.
6. **리뷰**: 구현 PR은 감시 Astra가 PR 댓글로 리뷰한다. 댓글 첫 줄은 `판정: 통과` 또는 `판정: 수정 요청`. 지적마다 파일·줄, 기대 결과, 실제 결과를 적는다. 수정 요청이면 구현 Astra가 고쳐 같은 PR에 올리고 다시 요청한다.
7. **병합**: 자동 검사 통과 + Astra 통과 + 구역 승인(`docs/workflow.md` "구역")이면 합쳐진다. Astra가 통과시키면 총괄이 자동 병합을 예약하고(`gh pr merge --auto --squash`), 조건이 갖춰지면 GitHub이 합친다. 이슈는 병합되면 저절로 닫힌다.
8. **결정 기록**: 사람과 대화로 정한 것은 정한 직후 총괄이 해당 이슈에 댓글 한 줄로 남긴다: 무엇을 정했고 왜. 오래 남을 결정은 `docs/workflow.md`나 `game/docs/`에 반영한다.

| 종류 | 뜻 |
|---|---|
| `feat` | 기능 |
| `fix` | 버그 |
| `docs` | 문서 |
| `test` | 시험 |
| `refactor` | 동작을 바꾸지 않는 구조 정리 |
| `chore` | 설정, 도구, 자동 검사 |
| `art` | 그림 |
| `story` | 원고, 대본 |

범위 예: `engine`, `script`, `ui`, `save`, `loc`, `tools`, `ci`. 없어도 된다.

### 에이전트 절차

| 단계 | 하는 일 |
|---|---|
| 작업 폴더 | 저장소 루트에서 `git fetch origin && git worktree add build/wt/<작업 ID> -b <브랜치> origin/main`. 이후 모든 작업은 그 폴더에서 한다. 주 작업 폴더의 브랜치를 바꾸지 않는다 |
| 검사 | 이슈에 적힌 검사 명령을 작업 폴더에서 돌린다. 게임이 켜지는지는 `python tools/check_game.py` |
| PR | PR을 열기 전에 `git rebase origin/main`(푸시 전 로컬 브랜치만). 커밋하고 푸시한 뒤 `gh pr create` |
| 질문 | PR(없으면 이슈) 댓글로 묻고 멈춘다 |
| 완료 | Astra 통과를 받으면 끝. 총괄이 자동 병합을 예약하고 조건이 갖춰지면 GitHub이 합친다. 작업 폴더는 병합 뒤 `git worktree remove`로 지운다 |

- 셸은 Git Bash(`C:/Program Files/Git/bin/bash.exe`)를 전체 경로로 부른다. PowerShell에서 그냥 `bash`를 부르면 WSL로 가므로 쓰지 않는다.

## 금지

- main에 직접 푸시, 강제 푸시, 푸시한 이력 수정, 검사 건너뛰기(`--no-verify`).
- 시험을 통과시키려고 시험이나 기준값을 고치기.
- 빠진 값을 추측으로 채우기. 실패나 미확인을 성공·0·빈 결과로 바꾸기.
- 대본(YAML) 안에 코드 넣기. 게임 기능은 Godot에 등록한 명령으로만 부른다(`game/docs/design/dialogue-engine.md`).
- 자기 구역 밖 파일을 이슈 범위 없이 고치기.
- GPL·AGPL 코드 넣기.
- 비밀값, 개인 설정, `build/`를 커밋하기. 공개 저장소이므로 개인 정보(이메일, 실명 외 연락처)를 파일에 쓰지 않는다.
- 프로젝트 폴더 밖과 `/tmp`에 파일 만들기. 임시 파일은 `build/tmp/`.

## 문서

- 문서 본문은 저장소가 정본이다. 노션에는 링크만 건다.
- 주제당 파일 하나를 두고 그 자리에서 고친다. 이름에 날짜, 버전, 순번, final, current를 넣지 않는다.
- 문서는 그것만 읽어도 이해되는 최신 전체본이다. 날짜별 보고서와 경위를 쌓지 않는다. 작업 기록은 이슈와 PR에 남는다.
- 한 사실은 한 문서에만 적는다. 다른 곳에서는 문서와 절 이름으로 가리킨다.
- 확인 안 된 것은 "미확인"이라고 적는다.
- 새 문서를 만들면 이 문서의 "무엇을 할 때 무엇을 읽나" 표에 한 줄을 더한다.

| 내용 | 자리 |
|---|---|
| 작업 방식과 근거, 팀 도구 사용법 | `docs/`, 주제당 파일 하나 |
| 게임 설계 | `game/docs/`, 주제당 파일 하나 |
| 작업 중 임시물 | `build/`, 끝나면 지운다 |

## 글과 파일

- 새로 쓰는 텍스트는 UTF-8(BOM 없음), 줄바꿈 LF. `.editorconfig`와 `.gitattributes`가 맞춘다.
- GDScript는 Godot 공식 스타일 가이드를 따른다: 함수·변수 `snake_case`, 클래스 `PascalCase`, 타입을 적는다.
