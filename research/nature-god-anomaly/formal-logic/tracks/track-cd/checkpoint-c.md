# Phase 2 Sol C 체크포인트

경로 `C:/MyProject/미연시 만들기/build/wt/nature-god-anomaly` · 브랜치 `research/nature-god-anomaly` · 시작 HEAD `78b06a3`.

요청은 Track C·D 중 Sol C 소유분의 연구·구현, 원시 증인과 커널 감사, D와 통합이다. 허용은 지정된 C 파일과 `build/tmp/cd-sol-c/`다. 커밋·푸시·독립 검증자 접촉 금지.

- D와 Trace 서명 합의, 양·음 반례 교환, Joint 역번역 완료. D가 제안한 고정 의미 시험 지지집합 연결을 추가해 통합 빌드에서 재검사했다.
- Trace·Memory·Policy·Joint, D 모듈을 포함한 루트, 제출 10건과 공개 선언 목록 77개, 보고서를 작성했다.
- 격리 루트에서 통합 clean build + `#check/#print/#print axioms` 두 차례 종료값 0. 원시 감사와 SHA-256은 `evidence-c/lean-audit.json`, 요약은 `evidence-c/audit-summary.json`이다. 증인 4개 원시 재계산은 `evidence-c/witness-recheck.json`이다.
- 레지스트리 제출은 정규 감사 보관 전 공급본이다. OPEN 중복은 D와 확인했다. 독립 검증과 정규 로그 보관은 제출 범위에 없다. 실행 중인 C 빌드·워커 없음.

## 독립 2차 감사 C1–C3 후속

- 승인 범위는 Sol C 제출안과 보고서의 문장 교정, Python 재검, Lean 지문 대조다. 독립 감사에서 기존 Lean과 증인은 재현됐다.
- C1은 추상 `HistoryView`의 정의와 구체 정책의 기억 출처 전제를 구분했다. C2는 경고·검사 한 회차로 한정했다. C3는 동일 자연수 수평선 `n`만 검증 범위에 두었다.
- 최초 제출 검사는 이미 등록된 세 연구 키를 미등록으로 가정해 실패했다. C 검사기의 조건을 등록 전과 등록 후에 모두 맞도록 조정했다.
- `python -B` 원시 증인 검사와 제출 검증은 종료값 0이다. UTF-8(BOM 없음)·LF 확인, Lean 감사 입력 10개 및 전체 지문 `7ed12daa74414a334de2e1dceb6ee2fb4e0a93e7f325a0fae35f16e0981c541e` 일치. 정규 레지스트리 해시는 재검 전후 동일하다. 로그는 `evidence-c/scope-recheck.log`에 있다. 후속 완료, 실행 중인 프로세스 없음.
