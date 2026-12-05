# 자연·신·괴이 연구 자료 색인

이 브랜치(`research/nature-god-anomaly`)는 종료된 연구의 보존소다. 게임 정본이 아니다. 새 연구를 열거나 원문을 고치지 않는다. 필요한 문서만 골라 읽는다.

- 상태: 연구 종료(M3 종료 기록 `formal-logic/audit/research-closeout.md`). 짚짱 아카이브 병합 2026-12-06.
- 읽는 법: 이 브랜치를 체크아웃하지 않아도 `git show origin/research/nature-god-anomaly:research/nature-god-anomaly/<경로>`로 읽을 수 있다.

## 세 가지 층을 섞지 않는다

| 층 | 뜻 | 어디에 있나 |
|---|---|---|
| **학술 결과** | 독립 감사까지 통과한 형식 명제와 그 조건·한계. 존재 가능성·조건·비함축을 보였을 뿐 세계관·자유의지·종교·상품 성공을 증명하지 않는다 | `formal-logic/registry/propositions.json`(상태 `independent_pass`), `formal-logic/pi/*-synthesis.md`, `formal-logic/audit/*-verification-report.md`·`*-reverification*.md`, Lean 원문 `formal-logic/tracks/` |
| **창작 가설** | 연구와 탐구에서 나온 세계관·장면·구조 후보. **채택되지 않았다.** 쓰려면 작가 결정이 필요하다 | `07-necropolis-review/`, `exploration-inputs/`(입력), `archive-zzipzzang/01-sources/S09~S16·S18`(창작 응답), `archive-zzipzzang/03-analysis/`, `archive-zzipzzang/05-handoff/` |
| **작가 확정 결정** | 이 브랜치에 없다. main의 `game/docs/charter.md`·`concept.md`·`기획/게임-기획.md`와 `story/story-rough` 브랜치의 원고가 정본이다 | `archive-zzipzzang/04-decisions/`는 짚짱의 **재구성본**이라 정본과 다르면 정본을 따른다 |

## 무엇이 어디 있나

| 자료 | 위치 | 비고 |
|---|---|---|
| 현실 철학 1~5차 원문(A·B·C·D·Neon) | `01-independent/`~`05-synthesis/`, `prompts.md` | 불변 원문 25건, 목록과 해시는 `formal-logic/registry/immutable-sources.json` |
| 7차 네크로폴리스 독립 고찰 | `07-necropolis-review/` | `story-rough-briefing.md`가 당시 입력 |
| 형식 연구 계획·종합 | `formal-logic/pi/` | Phase 1·2·M3 정본 |
| 형식 연구 Lean·증인·검증 로그·감사 | `formal-logic/tracks/`, `formal-logic/audit/`, `formal-logic/scripts/` | 다시 돌릴 때만 연다 |
| 독립 창작 탐구 입력(2×2, 2×2×2) | `exploration-inputs/` | 연구 작업 폴더의 `build/tmp`에만 있던 것을 그대로 옮겼다 |
| 짚짱 아카이브 전체 | `archive-zzipzzang/` | 받은 ZIP(SHA-256 `84b32c67…cc366d`)을 풀어 바이트 그대로 둔다. 안내는 그 안의 `README.md` |
| 시장조사 원문 | `archive-zzipzzang/01-sources/S06-market-research-2026-12-05.md` | 당시 수치, 최신성 재검증 안 함 |
| 0장 WHAT1 검수·WHAT1.5 조사 | `archive-zzipzzang/01-sources/S01`, `S02` | 이 저장소의 다른 곳에는 없다 |

## 아카이브와 저장소 대조 결과(2026-12-06)

- 바이트가 같은 것: `S04` = `07-necropolis-review/네크로폴리스-독립고찰-원문모음.md`.
- 같은 문서의 전달 사본(조금 다름): `S03`↔`05-synthesis/neon-synthesis-revised.md`, `S05`↔`formal-logic/briefing/initial-proposal-for-pi.md`, `S12`↔`formal-logic/pi/phase2-synthesis.md`, `S17`↔`formal-logic/pi/m3-synthesis.md`. **이 브랜치의 파일이 정본**이고 사본은 받은 그대로 보존한다.
- 아카이브에만 있는 것: `S01`·`S02`(0장 검수), `S06`(시장조사), `S07`·`S08`(중간 보고 화면 원문), `S09~S16`·`S18`(창작 탐구 응답), `E01`, 짚짱의 `02-knowledge/`~`05-handoff/`.
- 아카이브가 「누락」으로 적은 항목 중 Phase 1 PI 종합, 세계관 브리핑(해시 일치 확인), Phase 2·M3 종합, 종료 기록, 연구 계획, Lean·감사 자료, 탐구 입력 패키지는 이 브랜치에 있다. 원래 대화 전체 내보내기와 Phase 1 창작 D의 원 바이트는 여기에도 없다(S18은 수동 이관본).

## 역할별로 먼저 볼 것

| 하는 일 | 먼저 볼 문서 | 쓰지 말 것 |
|---|---|---|
| 스토리·원고 | `archive-zzipzzang/05-handoff/01-story-team-brief.md`, 필요하면 `03-analysis/02-creative-synthesis.md` | 후보를 확정 설정처럼 원고에 넣기 |
| 게임 기획 | `archive-zzipzzang/02-knowledge/03-market-and-player-experience.md`, `01-sources/S06` | 기획 정본을 연구만 근거로 바꾸기 |
| 엔진·구현 | 보통 필요 없다. 추리 구조를 설계할 때만 `formal-logic/pi/m3-synthesis.md`의 Track C 요약 | — |
| 연구 재검증 | `formal-logic/audit/research-closeout.md`, `formal-logic/scripts/` | 새 Phase 개설 |
