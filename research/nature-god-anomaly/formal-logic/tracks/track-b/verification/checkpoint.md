# Track B 재개 기록

- 작업 경로는 `C:/MyProject/미연시 만들기/build/wt/nature-god-anomaly`, 브랜치는 `research/nature-god-anomaly`이다.
- 사용자 승인 범위는 Track B의 Phase 1 연구, Lean 증명, 유한 증인, 보고와 레지스트리 제출안이다. 쓰기는 Track B 하위로 제한하며 Git 변경 명령을 실행하지 않는다.
- 계획서 §1, §2, §3 Track B, §5–7, 레지스트리와 스키마, 5차 수정본의 지정 구절을 확인했다. 관련 GitHub 이슈 검색에서는 번호가 확인되지 않았다.
- 원래 검증 스크립트는 호출한 저장소 루트의 build 경로에 쓴다. Track B 내부 재현 루트에서 같은 입력과 명령을 사용한다.
- Lean 진입점과 모듈 7개, 감사 대상 목록, JSON 증인 7개, 증인 판독기, 보고서를 작성했다.
- 지정 명령은 내부 재현 루트에서 종료값 0이며 빌드 0, 감사 0, 143개 대상, 정적 위반 0, 금지 공리 0이다. 두 선언만 Quot.sound에 의존한다. 증인 7개 별도 검산도 종료값 0이다. 근거는 verification/lean-audit.json, verification/invocation.json, verification/verify.log, verification/witness-audit.json이다.
- 한 경로 검색 오류로 격리 대상의 선언명이 도구 출력에 섞였다. 해당 출력은 연구에 사용하지 않았고 해당 경로에 쓰지 않았다.
- propositions-submission.json의 19개 제출 판본을 추가했다. 공유 레지스트리와 메모리에서만 병합한 43개 판본의 스키마, 의존·관계 참조, 비순환성, 증거 해시 및 UTF-8/LF 검사가 통과했다. verification/submission-audit.json에 기록했다.
- 분리된 재현 경로에서도 동일 소스 지문으로 종료값 0과 동일 감사 결과를 확인했다. 기준 로그 SHA-256은 5ef045c04d2868428b2823502ab7cc895d84b4a7126cd6ab38fa3c41182a6b7c이고 두 번째 실행은 verification/recheck/에 있다.
- Sol B 작업은 완료다. 실행 중인 작업자나 프로세스는 없다. 다음 단계는 Neon이 맡는 독립 Astra 열람과 PI의 병합·채택 판단이다. 일반 수정 기준은 미결이다.

## Astra 2차 감사 수정

- 같은 브랜치와 작업 경로에서 사용자 승인 범위인 Track B 내부의 B-1~B-3 역번역과 실질성 분류를 정정했다. B-1은 특정 선택자의 빈 확장과 미실현 입력 자유도를 구분했고, B-2와 B-3은 각각 사영·분할 결합 보조정리로 분류했다. 기준 입력과 공동 편향, 복제 사례는 별도 대조 증인으로 기록했다.
- `check_submission.py`에 형식 진술이 인용한 모든 `TrackB.*` 이름의 등록 검사도 추가했다. Lean 소스, 선언 목록 및 기준 감사 로그의 지문을 유지했다.
- `python -B`로 `check_witnesses.py`, `check_submission.py`, `verify_isolated.py`를 실행해 모두 종료값 0을 확인했다. 제출 판본 19개와 메모리 병합 판본 64개, 증인 7개를 확인했다. 지정 Lean 명령의 격리 재현은 빌드 0, 감사 0, 143개 선언, 금지 공리 0이고 기존 소스 지문과 공리 목록에 일치한다. 새 감사 로그 해시는 a6eb17b4bb5cbea8bb794dee2f136f75d199f723927ae6005e80ceb2d3d46f4c이며 `verification/recheck/`에 있다.
- 실행 중인 작업자나 프로세스는 없다. 다음 단계는 수정 문구와 분류의 독립 재판정이다. 공통 증거 항목 E는 Neon 담당이다.
