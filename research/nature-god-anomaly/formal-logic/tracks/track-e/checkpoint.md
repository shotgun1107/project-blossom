# Track E 재개 기록

작업 경로는 `C:/MyProject/미연시 만들기/build/wt/nature-god-anomaly`이고 브랜치는 `research/nature-god-anomaly`다. 시작 HEAD는 `78b06a3`이며 시작 Git 상태는 깨끗했다.

- 목표는 Phase 2 Sol E의 7개 Seed, 독립 Lean 모형, 신규 반례·정리, 원시 증인 및 명제 제출안이다.
- 쓰기는 Track E와 `build/tmp/e-sol/`에 한한다. 커밋·푸시, 독립 검증자·총괄 연락, 블라인드 자료 열람은 승인 범위 밖이다.
- 계획 §1, §3–§6, 레지스트리 스키마, Track B 보고서, 종합본 §3.2·§3.4를 읽었다. 브랜치와 연관된 공개 이슈 번호는 전달되지 않았으며 제목 조회에서 결과가 없었다.
- Core만 사용한다. 지시·외연·이름 사용을 분리하고, 실행 적격성을 별도 관계로 둔다. 유한 실행의 선택과 결과는 별도 성분으로 설계한다.
- 원시 증인 두 표와 Python 독립 판독을 완료했다. `evidence/witness-audit.json`에 지시·소속·의존 2,048개, 대안 설정 32개, 실행 단일 공격 27건이 있다.
- 두 clean 감사에서 선언 70개를 모두 검사했다. 초기 감사에서 유한 정의의 패턴 매칭이 남긴 `propext`를 생성자별 분기와 커널 재귀자로 제거한 뒤, 두 빌드 및 감사 종료값 0, 전이 공리·금지 토큰·누락 0을 확인했다. 소스 지문은 `390a50a522682db9ac1d46480f715da411ef2d37491f998828cb9a8a3b21675d`다. 두 로그는 `evidence/submission-audit.json`에 연결되어 있다.
- `report.md`, `propositions-submission.json`, `declarations.json`을 완성했다. 같은 제출안 SHA-256 `6bd9be2e4571f74ae7e17905e41c3d936ef77c07df15aa5b98d6169b90050feb`로 스키마·증거 해시·재감사를 통과했다. Seed 7개와 신규 8개 가운데 14개를 커널에서 검증했다.
- Astra 2차 감사에서 Lean 70개 선언이 재현됐고, Python의 국소 자기 간선 판독에 E1이 나왔다. `check_witnesses.py`에서 양쪽 유일 지시를 확인해 동적·고정 국소 판정을 내리고, 종류별 전역 비반사성을 독립 계산하도록 수정했다. `python -B tracks/track-e/check_witnesses.py`는 종료 0이었다. 양방향 판독은 `evidence/witness-audit.json`의 `reference.e1_reference_moves`에 기록했다. 이전 하드코딩을 복원하는 등의 회귀 변형 3건이 모두 검출됐고, Track E의 `.lake` 밖 파일 23개가 UTF-8(BOM 없음)·LF를 통과했다.
- Lean 소스 지문과 명제 제출안은 기존 판본이며, 이번 수정은 Track E 안에서만 수행했다. E1의 독립 재심과 상대 트랙의 교차 재생은 미확인이다. 실제 대안 범위를 정당화하는 문제는 `OPEN-E-access@1`에 남겼다. 실행 중인 작업자·빌드는 없다.
