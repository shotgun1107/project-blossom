# 엔진 구조 검토

**12월 20일 러프에는 현재 실행기와 모듈 규약을 유지하는 편이 낫다.** 게임과 [분기 검사](../../dialogue/search.gd#L143-L152)가 같은 함수로 대사·선택·상태 변경·회귀를 처리한다. 장별 조작은 씬 안에 두고 본편으로 돌려줄 결과를 열거할 수 있으면 실행기를 고치지 않고 장을 추가할 수 있다. 먼저 풀 문제는 시험 대본에 고정된 실행 검사와, 장을 넘어 유지하는 상태가 분기 검사에 미치는 영향이다.

**전 장 완주 여부는 미확인이다.** [목적과 범위](../charter.md)는 7~10장을 목표로 두며 [게임 러프 일정](../charter.md#날짜)은 처음부터 마지막 장까지 메인 엔딩으로 플레이할 수 있어야 충족된다. [시작 장면](../../대본/장면/시작.yml)은 시험 두 갈래와 시연으로 이어진다. [모듈 선언 9개](../../대본/정의/모듈.yml)는 갈림길 지도·현장조사·비무·강호 지도·결전의 다섯 씬을 쓴다. 강호 지도는 네 층이 같은 씬을 공유하고 결전과 봉쇄도 한 씬을 쓴다.

**발표 뒤에는 긴 회차의 저장·복원 비용과 빌드 간 호환 범위를 먼저 확인할 것을 권한다.** 호출 상태와 저장 검증은 이미 분리됐지만, 슬롯에 남기는 이력과 대본 전체 해시 때문에 회차가 길어지거나 작은 연출만 고쳐도 영향이 커진다. 아래 우선순위는 검토 제안이며 지원할 구판 범위를 정하지 않는다.

구조와 코드 위치는 [검토 기준 4694219](https://github.com/shotgun1107/project-blossom/commit/4694219314d29e0309008ea40fdf475ba4af27f3)를 따른다. 이 커밋에는 `main`의 `348c1bb`와 아래 세 공통 처리가 함께 들어 있다.

## 구조 지도

| 구간 | 입력에서 출력까지 | 경계와 근거 |
|---|---|---|
| 원고와 대본 | 원고의 표시 문구는 대응표로 한국어 글과 [별도 대조](../../../tools/dialogue/script_diff.py#L162-L216)한다. YAML의 [오류 위치](../../../tools/dialogue/loader.py#L35-L67)를 보존해 정의·상태·조건·장면·글 키를 검사한다. | [컴파일러](../../../tools/dialogue/compiler.py#L476-L558)가 등록된 조각을 본편 이동 대상에서 빼고 명령·정의를 JSON으로 만든다. [빌드](../../../tools/dialogue/build.py#L21-L36)가 글을 CSV로 분리해 [한 묶음으로 배치](../../../tools/dialogue/build.py#L90-L114)한다. |
| 시작과 표시 | [프로젝트](../../project.godot#L5-L12)가 번역과 시스템 설정을 먼저 등록한다. [타이틀](../../scenes/title/title.gd#L116-L142)이 대본·사용자 파일 경로와 자동 저장 여부를 대사 화면에 넘긴다. | [새 게임](../../scenes/dialogue/view.gd#L257-L278)은 일반 상태 기본값에서 출발한다. [이어하기](../../scenes/dialogue/slot_restore.gd#L11-L33)는 슬롯과 현재 단서를 확인한 뒤 화면을 연다. |
| 대본 실행 | [Runner.step](../../dialogue/runner.gd#L16-L49)이 커서·상태·응답·단서·복귀점으로 한 명령을 계산한다. [진행 루프](../../scenes/dialogue/view.progress.gd#L32-L86)가 저장·연출·씬 호출을 순서대로 처리한다. | [대사 패널](../../scenes/dialogue/panel.gd#L73-L129)이 출력과 자동 진행을 맡는다. [대기점](../../scenes/dialogue/wait_point.gd#L20-L69)이 중복 완료를 막고 [연결자](../../scenes/dialogue/view.gd#L531-L555)가 선택 번호를 글 키로 바꾼다. |
| 장별 모듈 | [선언 검사](../../../tools/dialogue/module_schema.py#L61-L96)가 완전한 결과 행만 받는다. [씬 생성](../../scenes/dialogue/module_checkpoint.gd#L25-L47) 때 신호·메서드를 확인하고 [호출](../../scenes/dialogue/view.gd#L584-L623) 때 조각·저장·반환을 연결한다. | [실행기](../../dialogue/runner.gd#L112-L173)는 선언 행과 일치한 응답의 대입·더함을 사본에 함께 적용한다. [시연 지도](../../scenes/dialogue/modules/demo_map/map.gd#L73-L97)는 노드만 반환한다. |
| 강호 지도와 비무 | [강호 지도](../../scenes/dialogue/modules/wuxia_map/map.gd#L125-L135)가 선택한 노드 ID를 내면 대본이 다음 장면을 고른다. [비무](../../scenes/dialogue/modules/duel/duel.gd#L136-L169)는 합 쳐내기 입력과 판정을 씬 안에서 처리한다. | 본편이 받는 값은 결과 행이다. [결전](../../scenes/dialogue/modules/wuxia_map/showdown.gd#L59-L66)은 승패 외에 막힘도 반환할 수 있다. |
| 현장조사 | [컴파일러](../../../tools/dialogue/investigation_schema.py#L113-L171)가 가능한 종료 집합과 결과 행을 대조한다. [표시 씬](../../scenes/dialogue/modules/investigation/investigation_display.gd#L12-L35)이 배경과 표식을 그린다. | [조사 씬](../../scenes/dialogue/modules/investigation/investigation.gd#L128-L147)이 조각을 끝까지 읽은 뒤에만 확인 상태를 바꾸고 [결과 한 행](../../scenes/dialogue/modules/investigation/investigation.gd#L314-L321)을 낸다. 영구 단서는 본편에서 획득한다. |
| 무대 | [연결자](../../scenes/dialogue/view.gd#L782-L838)가 병행·완료 대기·팝업 닫기를 나눈다. [무대](../../scenes/dialogue/stage.gd#L95-L128)는 같은 채널의 앞 연출을 끝내고 다음 연출을 시작한다. | [저장과 복원](../../scenes/dialogue/stage.gd#L207-L224)은 배경·음악·목표 음량·인물·필터의 끝 상태를 쓴다. [선조회](../../dialogue/playback.gd#L69-L89)는 회귀·팝업을 넘어가지 않는다. |
| 진행과 영구 기록 | [이력](../../dialogue/history.gd#L9-L28)에 대기점별 상태·표시·백로그·복귀점 참조를 담는다. [슬롯](../../dialogue/slots.gd#L33-L73)은 편의 저장과 불변 복귀점을 구분한다. | [단서](../../dialogue/clues.gd#L80-L131)·[읽음](../../dialogue/playback.gd#L129-L175)·[설정](../../dialogue/settings.gd#L72-L105)은 별도 파일이다. [강제회귀](../../scenes/dialogue/slot_restore.gd#L107-L125)는 직전 방문 맵과 현재 단서를 유지하고 대상의 이력을 복원한다. |
| 저장 검증 | [슬롯 저장소](../../dialogue/slots.gd#L28-L48)가 경로와 입출력을 맡고 [사본 검증기](../../dialogue/slot_snapshots.gd#L134-L169)가 대기점과 상태를 확인한다. | [슬롯 검증기](../../dialogue/slot_validation.gd#L66-L119)가 헤더와 복귀점 참조를 검사한다. 검증 범위와 파일 교체 순서를 따로 바꿀 수 있다. |
| 자동 검사와 운영 | [게임 검사](../../../tools/check_game.py#L347-L389)가 게임 복사본과 독립 사용자 폴더를 만들고 [팩 검사·SceneTree·gdUnit4·녹화](../../../tools/check_game.py#L547-L649)를 실행한다. [배포 빌드](../../../tools/check_game.py#L418-L455)도 같은 준비 단계를 쓴다. | [규칙 문서](../../../tools/check_agents.py#L29-L65)·[PR 형식](../../../tools/check_pr_rules.py#L30-L74)·[구역](../../../tools/check_pr_review.py#L83-L102) 검사와 [PR 감시](../../../tools/pr_watch/__init__.py#L247-L268)·[일정 봇](../../../tools/slack_bot/__main__.py#L62-L104)은 저장소 운영용이다. 게임 실행에는 필요 없다. |

## 러프에서 먼저 확인할 것

### 시험 대본을 본편으로 바꿀 때

- **첫 문장만 달라져도 녹화가 중단될 수 있다.** [check_game.py:135–190](../../../tools/check_game.py#L135-L190)은 팩 안의 새 게임에서 특정 한국어 문장, 버튼 순서, 두 엔딩 이름과 노드 경로에 의존한다. [format.gd:152–179](../../tests/dialogue/format.gd#L152-L179)도 첫 대사 다음에 최소 두 선택지가 있다고 가정한다. [시연 시험](../../tests/dialogue/demo_showcase_2.gd#L53-L66)은 같은 시작점에서 시연 키를 찾는다. 본편의 첫 장면을 교체하기 전에 견본의 두 갈래·저장·복원·되감기 검사를 독립 입력으로 보존하고, 실제 팩에는 승인된 본편 경로를 끝까지 조작하는 검사가 필요하다.
- **탐색이 끝나도 씬의 조작 가능성은 따로 확인해야 한다.** [내보낸 팩 검사](../../../tools/check_game.py#L69-L92)는 [선언된 모든 결과 행](../../dialogue/search.gd#L69-L105)으로 전이한다. 조각은 [본편 도달 판정에서 제외](../../dialogue/search.gd#L296-L311)한다. 예를 들어 지도 버튼이 한 결과를 보내지 못해도 탐색에는 그 길이 있다. [시연 수문 시험](../../tests/dialogue/demo_showcase_2.gd#L152-L179)처럼 실제 입력으로 조각 종료, 결과 반환, 회귀 뒤 새 선택지, 엔딩을 확인한다. 저장 후 단서를 얻고 옛 슬롯을 여는 경로도 [별도 재생 시험](../../tests/dialogue/clue_search_restore.gd#L42-L99)에서만 탐색 시작점으로 넣는다.
- **임시 표현의 한계가 있다.** [배경](../../scenes/dialogue/stage.gd#L317-L324)은 ID에 따른 색, [인물](../../scenes/dialogue/stage.gd#L439-L456)은 라벨, [소리](../../scenes/dialogue/stage.gd#L466-L484)는 합성음이다. [소품](../../scenes/dialogue/prop_popup.gd#L14-L25)과 조사 배경은 실제 텍스처를 읽는다. 러프의 임시 그림은 가능하지만 본편 무대의 실제 그림·음원 로딩 비용과 품질은 미확인이다.

### 장을 합칠 때의 탐색 비용

[방문 키](../../dialogue/search.gd#L209-L227)는 커서, **모든** 일반 상태값, 단서 마스크, 현재 복귀점과 방문한 각 복귀점의 커서·상태를 포함한다. 같은 대사에 합류해도 이전 선택의 값이 다르면 별도로 센다. [새 단서 조합마다 새 게임](../../dialogue/search.gd#L187-L198)을 추가하고 [복귀점 선언](../../dialogue/search.gd#L155-L165)은 당시 상태를 남긴다. 선언 상한인 [단서 5개](../../../tools/dialogue/schema.py#L277-L285)로 최대 32개 마스크가 생기고, 모듈 한 호출에서 [최대 64행](../../../tools/dialogue/module_schema.py#L32)으로 갈릴 수 있다. 한도는 [노드 50,000개·간선 200,000개](../../dialogue/search.gd#L4-L5)이며 초과 시 [미완료](../../dialogue/search.gd#L377-L395)로 실패한다.

| 입력 | 방문 노드 | 조사 간선 | 판정 |
|---|---:|---:|---|
| 초기 측정 · `30d7ef1`의 시험·시연 대본 | 166 | 168 | 완주, 진단 없음 |
| 병합 후 측정 · `4694219`의 팩 (`348c1bb`와 같은 대본) | 1,288 | 1,356 | 완주, 진단 없음 |
| 합성 대본, 독립 선택 7개 | 6,399 | 6,398 | 완주 |
| 같은 조건, 9개 | 25,599 | 25,598 | 완주 |
| 같은 조건, 10개 | 50,000 | 50,000 | 노드 한도 도달, 대기 1,024개 |

위 두 팩은 대본과 상태 정의가 달라 수치 차이를 검사기 성능 변화로 해석할 수 없다. 아래 합성 조건은 `30d7ef1`과 `4694219`에서 같은 결과를 냈다.

합성 입력을 재현하려면 Godot 4.7.2에서 한 장면에 선택 N개, 공통 서술 48줄, 엔딩 하나를 차례로 둔 실행용 사전을 `Search.explore`에 준다. 선택마다 기본값이 거짓인 별개 논리 변수 하나를 참으로 설정하거나 그대로 두고 다음 명령에 합류한다. 단서·모듈·복귀점은 없다. 끝까지 필요한 노드는 선택 구간 `2^N − 1`개와 이후 `49 × 2^N`개다. **선택 수는 장수가 아니다.** 실제 위험은 합류 뒤에도 구별할 상태의 수다. 장을 붙일 때마다 팩의 방문·간선 수와 미완료 경로를 비교하고, 엔딩이나 회귀에서 쓰는 값을 임의로 버리거나 탐색 한도를 올려 통과시키지 않는다.
## 세이브 호환과 성능

[대사 엔진의 저장 설명](dialogue-engine.md#세이브와-되감기)에서 시작한 형식은 [회귀 설계의 슬롯 경계](regression-slots.md#어떻게-만드나)로 확장됐다. 현재 [저장 코드](../../dialogue/slot_validation.gd#L8-L11)는 v2 `resume`과 `checkpoint`를 쓴다. `anchor`는 설계상 예약이며 생성·복원 경로에 포함되지 않는다.

| 변경 또는 장애 | 지금 일어나는 일 | 확인할 경계 |
|---|---|---|
| 글 키를 유지한 문구 수정 | [실행 JSON 바이트의 SHA-256](../../scenes/dialogue/program_source.gd#L14-L26)을 쓴다. 두 측정 커밋의 복사본에서 `시험_시작`의 문구만 바꾸니 CSV만 달라졌다. | 해시는 유지되지만 같은 키의 읽음 기록도 남는다. 의미가 바뀐 줄을 기존 키로 재사용하면 읽음 스킵이 새 내용을 건너뛸 수 있다. [playback.gd:158–175](../../dialogue/playback.gd#L158-L175) |
| 명령·정의 수정 | [시연무대 첫 전환](../../대본/장면/시연/시연무대.yml#L1)의 시간만 650에서 651ms로 바꿔 다시 빌드하니 CSV는 같고 JSON 해시가 달라졌다. | [헤더 검사](../../dialogue/slot_validation.gd#L102-L119)는 다른 장에 있는 슬롯도 거절한다. 시연에 쓸 슬롯은 같은 팩에서 만들어 재시작 후 복원해 본다. 해시 검사만 풀면 바뀐 명령 인덱스를 옛 커서로 해석할 수 있다. |
| 구판·모듈 변경 | 같은 해시에서 종류 필드 없는 v1 편의 슬롯은 [메모리에서 빈 복귀점 맵으로 이전](../../dialogue/slot_validation.gd#L139-L145)한다. [무대의 생략값](../../dialogue/slot_snapshots.gd#L259-L272)은 음량 100, 필터 빈 배열이다. | 모듈은 [ID·저장판·진입/현재 사본](../../dialogue/slot_snapshots.gd#L172-L193)과 [씬 자체 복원](../../scenes/dialogue/module_checkpoint.gd#L179-L202)도 통과해야 한다. 씬 코드만 바꾸면 JSON 해시가 같아도 과거 이력의 복원이 실패할 수 있다. |
| 복귀점 파일 누락 | [현재와 이력의 참조](../../dialogue/slot_validation.gd#L126-L167)를 모아 [연결된 사본까지 검증](../../dialogue/slot_validation.gd#L170-L192)한다. | 편의 슬롯 한 파일만 복사하면 불완전할 수 있다. 최신 복귀점만 남기는 정리도 과거 이력을 깨뜨린다. 보존 대상 전체에서 도달 가능한 파일을 먼저 확인해야 한다. |
| 영구 단서 ID 삭제 | [단서 저장소](../../dialogue/clues.gd#L80-L94)가 미등록 ID를 거절한다. [새 게임](../../scenes/dialogue/view.gd#L247-L264)도 기존 단서를 먼저 읽어 시작이 막힐 수 있다. | 슬롯 호환과 별개로 옛 단서 파일을 둔 시작 시험이 필요하다. [시연 초기화](../../scenes/title/title.gd#L98-L107)는 사용자가 확인하는 별도 동작이다. 자동 삭제로 대체하지 않는다. |

### 긴 플레이에서 커지는 비용

- **슬롯과 복귀점.** [이력과 백로그](../../dialogue/history.gd#L31-L52)가 각각 128개로 제한돼도 [JSON 직렬화](../../dialogue/slots.gd#L118-L128)는 대기점마다 전체 백로그를 다시 쓴다. 한 장면에서 서술 키 `L000`부터 `L255`까지 차례로 진행한 뒤 편의 슬롯 하나를 저장하고 다시 읽었다. 화자·치환·일반 상태·무대 자원·복귀점은 비웠다. `30d7ef1`과 `4694219`에서 1·32·128·256줄 시점의 저장 파일 SHA-256과 복원 결과가 각각 같았다. 32줄에서 누적 백로그 항목 528개로 38,246바이트, 256줄에서 현재 포함 129개 사본에 16,512개로 916,424바이트였다. 이 크기는 해당 입력의 실측이다. 불변 복귀점은 내용이 달라질 때마다 별도 파일이 생기고 [참조 검증](../../dialogue/slot_validation.gd#L170-L192)의 중복 제거는 검증 한 번 안에서만 유효하다.
- **읽음 기록.** [playback.gd:171–196](../../dialogue/playback.gd#L171-L196)은 새로 넘긴 줄마다 기존 파일을 읽고 전체 키를 정렬·저장·재확인한다. 미독 대사를 연속으로 넘길 때 비용이 커진다. 쓰기 지연을 도입하면 종료·실패 뒤 읽음이 달라질 수 있어 먼저 실제 긴 대본에서 프레임 지연을 재는 편이 낫다.
- **조사 복원.** [모듈 이력 검증](../../scenes/dialogue/module_checkpoint.gd#L150-L176)은 지난 호출마다 진입 씬을 만들고 현재 호출은 두 사본을 검증한다. [조사 씬](../../scenes/dialogue/modules/investigation/investigation.gd#L200-L211)은 [ProgramSource](../../scenes/dialogue/program_source.gd#L3-L26)로 같은 검증 안에서 경로별로 한 번만 대본을 읽고 파싱한다. [확인 창 승인 뒤](../../scenes/dialogue/view.restore.gd#L25-L39)에는 새 검증에서 다시 읽는다. 씬 생성과 사본별 복원 비용은 남아 있다. 본편의 저장·복원 시간과 프레임 지연은 미확인이다.

## 결합과 중복

### 한곳에서 처리하는 세 가지

| 공통 처리 | 호출 지점 | 지키는 동작 |
|---|---|---|
| [History.append_line](../../dialogue/history.gd#L31-L39) | [본편](../../dialogue/history.gd#L16-L18)과 [모듈 조각](../../scenes/dialogue/view.gd#L665-L674) | 화자·글 키·표시 당시 치환값 복사와 상한 적용을 공유한다. 조각은 호출의 백로그에만 추가한다. |
| [ModuleCheckpoint.set_active_point](../../scenes/dialogue/module_checkpoint.gd#L109-L118) | [즉시 저장](../../scenes/dialogue/module_checkpoint.gd#L96-L106)과 [덮어쓰기 확인 전](../../scenes/dialogue/view.restore.gd#L42-L54) | 직전 대기점을 이력에 넣고 진입 백로그와 현재 사본을 구분한다. 확인을 기다리는 경로에서는 이전 이력 전체와 호출 백로그까지 깊게 복사한다. |
| [SaveFile.replace](../../dialogue/save_file.gd#L4-L18) | [슬롯](../../dialogue/slots.gd#L233-L234)·[읽음](../../dialogue/playback.gd#L188-L195)·[설정](../../dialogue/settings.gd#L146-L152) | 검증이 끝난 임시 파일의 교체·백업 복구 순서만 공유한다. [전역 단서](../../dialogue/clues.gd#L167-L184)는 이번에 옮긴 원본만 복구하고 실패 원인을 구분하므로 별도로 둔다. |

### 기능이 늘어날 때 함께 바뀌는 곳

- **연결자와 호출 수명.** [ModuleCall](../../scenes/dialogue/module_call.gd#L35-L112)이 현재 호출 여부, 입력·조각·반환·무효화 상태를 관리한다. [연결자](../../scenes/dialogue/view.gd#L122-L136)는 메뉴와 단축키를 걸러 입력을 넘긴다. [결과의 지연 적용](../../scenes/dialogue/view.gd#L715-L739)은 [확인 창이 닫힌 뒤 호출 재검사](../../scenes/dialogue/view.gd#L645-L649)에 의존한다. [진행 루프](../../scenes/dialogue/view.progress.gd#L16-L44)도 자식 노드 이름과 비공개 상태를 직접 쓰므로 화면 교체 시 조각 재생 중 로드와 취소를 함께 확인해야 한다.
- **명령과 표현 형식.** 새 명령은 [Python 명령 분기](../../../tools/dialogue/compiler.py#L186-L247)와 [Runner](../../dialogue/runner.gd#L49-L151), [표시 분기](../../scenes/dialogue/view.progress.gd#L46-L83)에 걸친다. 대기점이 생기면 [저장 검증](../../dialogue/slot_snapshots.gd#L134-L169)과 [탐색의 자동 간선 판정](../../dialogue/search.gd#L124-L128)도 영향을 받는다. 기존 `플레이`와 유한 결과 행으로 표현 가능한 기능은 이 경계 안에 두는 편이 안전하다.
- **글과 번역.** [TextKeys](../../../tools/dialogue/keys.py#L39-L53)가 한국어 문구와 위치를 한 번 읽는다. [치환 검사와 컴파일 결과](../../../tools/dialogue/compiler.py#L534-L558) 및 [CSV 생성](../../../tools/dialogue/build.py#L21-L32)은 같은 원문을 쓴다. [등록기](../../dialogue/locales.gd#L3-L14)와 [팩 검사](../../../tools/check_game.py#L95-L108)는 한국어에 맞춰져 있다. 다국어 확장 때는 누락·대체 표시를 팩에서 함께 검증해야 한다.

## 리팩터링 우선순위

기존 후보 중 원문 공유([#212](https://github.com/shotgun1107/project-blossom/pull/212)), 슬롯 검증 분리([#213](https://github.com/shotgun1107/project-blossom/pull/213)), 호출 관리 통합([#223](https://github.com/shotgun1107/project-blossom/pull/223)), 조사 대본 중복 읽기 제거([#232](https://github.com/shotgun1107/project-blossom/pull/232))는 위 구조에 반영됐다.

남은 후보는 러프 완주에 미치는 효과를 먼저 보고, 비슷한 효과라면 수정 범위와 회귀 위험이 작은 순서로 두었다. 비용은 코드·시험을 함께 고치는 범위, 위험은 잘못 바뀔 수 있는 동작을 뜻한다.

| 순서와 시점 | 후보와 효과 | 비용 | 위험과 확인 방법 |
|---|---|---|---|
| 1 · 본편 시작 장면 교체 전 | [견본 조작 시험과 본편 팩 완주를 분리한다](https://github.com/shotgun1107/project-blossom/pull/216). 대사 편집이 견본 회귀 검사까지 막는 일을 줄인다. | 중간 · 녹화와 씬 시험 | 높음 · 실제 팩 검사가 빠질 수 있다. 견본 두 엔딩과 본편 메인 엔딩을 각각 확인한다. |
| 2 · 장을 합칠 때 | [장면별 방문 수와 상태 조합을 보고한다](https://github.com/shotgun1107/project-blossom/pull/211). 어디서 탐색이 늘었는지 찾아 한도 초과를 일찍 파악한다. | 작음 · 탐색 보고와 시험 | 낮음 · 방문 키·간선·미완료 판정과 최초 재현 경로가 같은지 비교한다. |
| 3 · 발표 뒤 긴 회차 검증 | 긴 이력과 여러 복귀점에서 저장·읽음 기록·씬 복원 시간을 따로 잰다. 지연의 원인을 구분한다. | 중간 · 장기 회차 입력과 계측 | 낮음 · 계측 전후 슬롯 바이트와 복원 결과가 같은지 비교한다. |
| 4 · 빌드 간 진행을 유지할 때 | 지원할 대본 변경 범위를 정한 뒤 구판 이전을 검토한다. 작은 수정 뒤에도 이어할 수 있는 범위를 명확히 한다. | 큼 · 커서·상태·참조·모듈 사본 | 높음 · 지원하지 않는 변경은 거절하고 원본과 현재 진행을 보존하는지 확인한다. |
