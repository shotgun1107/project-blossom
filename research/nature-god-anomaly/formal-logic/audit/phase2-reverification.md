전체 판정: 통과

# Phase 2 독립 재검증

**I2를 종결한다. 5개 대상과 8개 수정 항목이 모두 통과했다.** 마지막 미결 사례였던 최상위 배열 로그는 올바른 내용 주소에서도 명시적 타입 오류로 거부됐다. 정상 등록부는 110판본으로 검증됐고 재생성 그래프의 지문이 동결값과 일치했다.

## 최종 판정표

|대상|판정|근거|
|---|---|---|
|track-cd Sol C|통과|C1–C3의 문장·전제·이력·검증 레코드가 실제 Lean 타입의 범위와 일치한다. C의 Python 증인과 추가 Lean 대조가 성공했다.|
|track-cd Sol D|통과|D의 증인 검사 종료 0. 공동 소스 지문이 2차 감사와 같고 C·D 합계 131개 선언의 목록과 전이 공리가 재현됐다.|
|track-e Sol E|통과|E1의 지시체 왕복, 고정 대상, 종류별 전역 비반사성 대조를 실제 판독 함수로 재현했다. 70개 선언 일치.|
|track-d-nature Sol D|통과|N1의 정상 경로를 수용하고 잘못된 네 경로를 각각 거부했다. 25개 선언 일치.|
|공통 인프라|통과|I1의 원자적 보관과 I3의 양방향 선언 검사는 종전 통과 지문을 유지했다. 수정된 I2 검증기는 정상 110판본을 수용하고 필수 9건과 추가 17건을 모두 거부했다.|

## 항목별 재검증 판정표

I2는 이번 종결 시험의 직접 판정이다. 나머지 항목에는 동결 입력 지문과 함께 유지한 직전 재검증 결과를 기재했다.

|ID|판정|실행한 대조와 결과|
|---|---|---|
|C1|통과|같은 빈 전사의 두 Bool 이력에 숨은 이력값을 기억으로 반환하는 `HistoryView`가 여전히 성립함을 Lean으로 확인했다. 수정된 등록본은 정보 출처를 구체 정책의 **적용 전제**로 요구한다. 사적 초기 기억·허용 과거 입력·갱신 규칙을 명시하며 자료형만으로 보장됐다고 주장하지 않는다.|
|C2|통과|공동 사례를 한 회차의 시험/봉쇄→답변으로 한정했다. 실제 봉쇄 후 답변 전이를 Lean에서 계산했다. 깊이 2의 정책표 1,024개 재실행에서 공동 성공은 무료 격리 16개, 무료 노출 0개, 유료 격리 0개였다. 재시작은 별도 Merge 모형이다.|
|C3|통과|`#check @PathTransfer.wins`는 동일 n의 옛 승리에서 동일 n의 새 승리로 전달한다. 실제 경기장에서 깊이 2에는 승리 정책이 있고 깊이 0에는 없다는 대조를 컴파일했다. 길이가 다른 실행의 단계 사상은 대안 의미론의 미검증 과제로 이동했다.|
|E1|통과|Nature·God의 유일 지시체를 whole→supporter→whole로 바꿨다. supporter 자기 간선만 있는 grounding에서 동적 국소 금지는 참→거짓→참, 전역 비반사성은 거짓→거짓→거짓이었다. 일치하지 않는 고정 대상 검사는 매번 적용 불가였다.|
|N1|통과|방문표·승인·계기를 고정한 채 간선만 바꿨다. 0→1→2만 통과했다. 빈 경로, 한 간선, 역방향 두 간선, 중간이 끊긴 두 간선은 모두 실제 `gate_trial`에서 ValueError로 거부됐다.|
|I1|통과|두 병합 스크립트 각각에서 동일 바이트의 작성자 8개를 최종 링크 직전에 동기화했다. 양쪽 모두 8/8 같은 주소·내용으로 성공했다. 다른 바이트가 이미 자리한 주소에서는 FileExistsError가 발생했고 점유 바이트가 보존됐다.|
|I2|통과|정상 등록부와 복원본은 각각 종료 0. 배열·null·빈 객체·잘못된 종료값 및 공리 자료형과 기존 결합 불일치 등 필수 9건이 모두 해당 진단과 종료 1을 냈다. 추가 필드 대조도 17/17 통과했다.|
|I3|통과|정상 소스와 목록의 양방향 차집합은 226개 전체에서 0건이다. 선언 하나를 빠뜨린 24개 목록은 해당 이름을 `unlisted_source_declarations`로 검출했다. 자동 생성 이름 하나를 더 넣은 26개 목록은 반대 방향의 차이도 검출했다. 두 경우 모두 종료 1.|

### I2 최종 종결 시험

저장소 루트의 `build/tmp/` 아래에 만든 격리 사본에서 `python -B research/nature-god-anomaly/formal-logic/scripts/validate_registry.py`를 직접 실행했다. 최초 양성 검사와 모든 변형을 복원한 뒤의 양성 검사는 모두 **110판본, 종료 0**이었다. 두 실행이 각각 생성한 그래프의 SHA-256은 `e8e55a76dca53cb83e6b8539cd8a923801be33a2f1450e477cf18c6b6c8ea38a`였다.

각 음성 대조는 정상 `DEF-CD-trace@1` 레코드에서 독립적으로 시작했다. 로그 내용을 바꾼 경우에는 변경한 바이트에서 새 SHA-256을 계산하고 정상 소스 지문 앞 12자리로 내용 주소를 구성했다. 덕분에 로그 자료형을 잘못 넣은 사례에서 파일 해시 불일치가 실제 오류를 가리지 않았다. 각 실행에서 해당 오류 문구와 종료값을 함께 확인했다.

|대조|격리 사본에서 바꾼 입력|확인한 진단|종료값|
|---|---|---|---|
|1|로그 최상위 배열 `[]`|`verification log top-level JSON must be an object`|1|
|2|로그 최상위 `null`|동일한 최상위 객체 오류|1|
|3|빈 객체 `{}`|필수 내부 소스 지문 누락에 대한 `source_fingerprint mismatch` 포함|1|
|4|로그의 `exit_code`에 JSON `false` 입력|정수 0과 구별해 `exit_code mismatch`|1|
|5|로그의 `axioms_by_declaration`에 배열 입력|`archive log axioms_by_declaration must be a dict`|1|
|6|등록 레코드의 전체 소스 지문만 변경|`source_fingerprint mismatch`|1|
|7|로그에 없는 대표 `lean_decl` 지정|`declaration(s) missing in archive log`|1|
|8|원래 대표를 두고 형식문에 로그에 없는 선언 인용|인용 선언에 대한 동일한 누락 오류|1|
|9|원래 로그 바이트와 전체 SHA를 유지하고 파일명의 fp12만 변경|`archive filename fp12/hash mismatch`|1|

**추가 음성 대조 17건도 각각 종료 1이었다.** 최상위 수치, 숫자·대문자 소스 지문, 숫자 트랙명, 문자열 종료값을 독립적으로 검사했다. 다섯 오류·차집합 필드의 빈 컨테이너 타입을 각각 바꾸고, Phase 2의 두 차집합 필드는 각각 누락시켰다. 요청 선언에 대한 공리값을 문자열, 숫자를 포함한 목록, 미허용 공리 목록으로 각각 바꿨다. 마지막 두 대조는 커널 검증 명제의 빈 선언 결합과 `uses_classical` 불일치였다. 전체 음성 26건에서 예외로 인한 중단이나 그래프 바이트 변경은 없었다.

`scripts/validate_registry.py:212`의 최상위 객체 검사, 217행 이후의 지문·트랙·종료값 검사, 239행 이후의 커널 감사 필드 검사와 263행 이후의 선언·공리 검사가 위 결과에 대응한다. 기존 Phase 1 아카이브 3건에는 두 차집합 필드가 모두 없으며, 이 실제 레코드를 포함한 정상 등록부가 통과했다. 신규 Phase 2 아카이브는 두 필드를 모두 갖는다.

## 실행 범위와 입력 보존

이번 종결 시험에서는 I2 검증기를 실행하고, 기존 7개 통과 판정에 연결된 동결 입력을 다시 대조했다. 공유 연구 디렉터리와 격리 사본의 262개 파일 바이트 지문이 시작 시점에 일치했다. 아래 경로는 별도 표시가 없으면 `research/nature-god-anomaly/formal-logic/` 기준이다.

- 등록부·그래프·동결 블라인드 및 2차 보고서·증인 스크립트 4개·기타 스크립트 3개의 실제 SHA-256을 직전 보고서의 고정값과 대조했다. 수정된 `scripts/validate_registry.py`는 이번 고정값과 일치했다.
- Phase 1의 67개 객체는 `3fd467b`의 등록부와 순서·공백·구분자를 포함한 327,634바이트가 같았다. Phase 1 기록 3개도 해당 커밋의 Git blob과 일치한다. 불변 원문은 25개 모두 매니페스트 및 `0f6d7b6`의 실제 blob과 일치했고 `scripts/check_immutability.py`도 25/25, 종료 0이었다.
- Phase 2의 사전 기록 3개와 I3 기록 3개에 대해 파일 바이트 SHA-256, 파일명, 내부 소스 지문을 확인했다. 소스·toolchain·Lake 설정·잠금 파일에서 독립적으로 재계산한 트랙 지문은 모두 동결값과 같았다. 현재 소스에서 추출한 수기 공개 선언, 선언 명단, 두 동결 기록의 공리 사전을 양방향 대조했으며 cd 131개, E 70개, 자연 25개에서 누락·초과·중복은 각각 0개였다.
- Phase 2의 43판본은 등록부에서 모두 `unreviewed`다. 그중 검증 레코드가 있는 39판본은 I3 주소 세 개만 참조한다(cd 20, E 14, 자연 5).

### 기존 통과 판정의 실행 근거

직전 독립 재검증은 Python 3.14.6, Lean 4.36.0, Lake 5.0.0-src+611c117에서 재병합 없이 등록부 검증 → Phase 2 clean → 등록부 검증을 실행해 0 → 0 → 0을 얻었다. 네 증인 스크립트의 종료값은 0 · 0 · 0 · 0이었다. 세 트랙의 빌드·커널 감사 종료값은 각각 0이며 금지 공리와 정적 오류는 0건이었다. 이 clean 실행 및 증인 시험의 판정은 이번에 재확인한 불변 지문에 근거해 유지한다.

## 기존 통과 항목의 직접 대조

**C1–C3.** `tracks/track-cd/propositions-submission-c.json`의 6·315·386행에서 시작하는 세 항목과 `registry/propositions.json`의 6152·7359·7466행 항목을 대응시켰다. 각 항목에서 자연어 문장·PI 재진술·형식문·양화·전제·숨은 필드·대안 의미가 일치했다. 수정 이유를 포함한 제출 이력이 등록 이력에 보존됐고, 통합 레코드의 `local_hypotheses`와 `argument_summary`가 수정 전제와 재진술에 각각 일치했다. 제출 조각 자체의 verification은 null이며 통합 레코드가 대표 선언과 신규 공리 로그를 결합한다.

- C1의 직접 근거는 `tracks/track-cd/report-c.md:7`, `Trace.lean:56`의 독립 함수 네 개와 62행의 존재 양화다. 정책 π에 따른 도달성은 호출자가 제공한다. 동일한 가용 정보에서 숨은 이력값만 읽는 메모리는 구체 정책의 새 전제를 통과하지 못한다.
- C2의 직접 근거는 `report-c.md:25`, `Joint.lean:13`의 행동 목록, 55행의 전이와 128–142행의 정책 정리다. 고정 체제에서 식별 정책과 보호 정책은 따로 고를 수 있고, 공동 정책은 같은 정보·자원으로 두 목표를 달성해야 한다.
- C3의 직접 근거는 `report-c.md:19`, `Policy.lean:188`의 경로 전달 조건과 224행의 타입이다. π와 q를 정한 뒤 모든 해당 후속을 같은 시계에서 비교한다. `old.Wins n π → new.Wins n (π ∘ q)`에서 n은 양쪽이 공유하는 인자 하나다.

**E1.** `tracks/track-e/check_witnesses.py:53`–75의 실제 함수로 확인했다. 한 종류의 자기 간선은 supporter에만 두고 이름과 참조 대상의 대응을 바꿨다. 아래의 ‘적용 불가’는 실제 반환값 None이다. 정렬되지 않았는데 국소 금지가 참이나 거짓으로 판정되는 경우와 구별했다.

|두 이름의 유일 지시체|동적 named_ground / local_no_self|fixed_whole의 국소 금지|fixed_supporter의 국소 금지|전역 비반사성 grounding / other|
|---|---|---|---|---|
|whole|거짓 / 참|참|적용 불가|거짓 / 참|
|supporter|참 / 거짓|적용 불가|거짓|거짓 / 참|
|다시 whole|거짓 / 참|참|적용 불가|거짓 / 참|

grounding의 자기 간선을 제거한 추가 양성 대조에서는 전역 비반사성이 참으로 복귀했다.

**N1.** `tracks/track-d-nature/check_witnesses.py:13`–29 및 42–46행을 대조했다. `[]`와 `[[0,1]]`은 길이, `[[2,1],[1,0]]`은 시작·끝, `[[0,1],[0,2]]`는 중간 연결 검사에서 실패했다. 정상 입력은 확인된 경로를 따라 세 방문의 물리값과 장부값을 산출했다.

**I1.** `scripts/merge_submissions.py:129`와 `scripts/merge_phase2_submissions.py:27`의 보관 함수를 각각 직접 호출했다. 각 작성자가 배타적으로 만든 임시 파일에서 flush·fsync 후 실제 `os.link`를 호출하기 직전 합류시켰다. 그 시점에 작성자별 파일은 모두 완성됐고 최종 주소는 존재하지 않았다. 합류 후 한 주소에 정확한 바이트가 남았고 순차 재시도도 같은 주소를 반환했다. 점유 충돌 시험 뒤 두 구현 모두 임시 파일을 남기지 않았다.

**I3.** 별도 사본의 정상 소스를 고정했다. `Phase2Nature.restoration_masks_failed_edge`를 목록에서 빼면 소스에만 있는 집합이 정확히 그 하나였다. 반대로 수기 목록에 자동 생성자 `Phase2Nature.Visit.initial`을 넣으면 목록에만 있는 집합이 정확히 그 하나였다. 두 경우 모두 Lean 빌드와 나열된 이름의 커널 질의는 0이고, 전체 명령은 명단 차이 때문에 1이었다.

## 재현한 SHA-256 목록

경로는 형식 논리 디렉터리 기준이다. 아래 파일의 지문은 이번 종결 시험에서 바이트를 다시 읽어 대조한 값이다. 직전 clean에서만 생성된 로그는 그 실행의 보고 지문으로 구분했다.

|동결 문서·등록부·검사기|SHA-256|
|---|---|
|`registry/propositions.json`|`4694f0fccb7286668d90fdef04db268ce622107be5ff3026ba8c96c12984aadf`|
|`registry/dependency-graph.md`|`e8e55a76dca53cb83e6b8539cd8a923801be33a2f1450e477cf18c6b6c8ea38a`|
|`audit/phase2-verification-report.md`|`e6d74fa184ea658df616445b8e6f31b574a66680ce3d209100e599b1707bae98`|
|`audit/phase2-blind-review.md`|`853705ac8f6f2a5086b5b8827954858f514760495df8c4fc9bc2ec6a9fd2fb1f`|
|`tracks/track-cd/check_witnesses_c.py`|`d855665aa7a15495dedf9e077fd308bbd51642bc54f3103d0097840fecf79d1e`|
|`tracks/track-cd/check_witnesses_d.py`|`e0262a06e5001ed555f3eba3bdaaf4f3a78640d928f505bb7614d3713510eb7e`|
|`tracks/track-e/check_witnesses.py`|`42a1fe8aca8b18fc0bb5ad661acc4d2f0a832a65280a13d4144437409f4a009d`|
|`tracks/track-d-nature/check_witnesses.py`|`0d035833e21b71b5e2b871b294b18c2180ec7efa9fa7fe6807f23dfa5f1ed1b9`|
|`scripts/merge_submissions.py`|`f7400fa694da520fd9dca75ec397fbdaddd4c5dbf1d0e1d1f96594ac88c5d4c1`|
|`scripts/merge_phase2_submissions.py`|`a3be7640218605ca9175278157e20a9d8036952b81dc8118e6985bd70ccba9e6`|
|`scripts/validate_registry.py`|`2d2b55a5e5390d11644187981cd95965ce0bfa333b20c492d2af97c6f1beea05`|
|`scripts/verify_lean.py`|`fb975b2d9913019aef4da1d19cba0808c37647636beac99ab449f2b2c372ab11`|

### 아카이브와 독립 실행

동결 아카이브는 `audit/verify-logs/<트랙>-<소스 지문 앞 12자리>-<로그 SHA-256>.json`에 있다. 신규 I3 기록과 실행 경로·시간이 다른 직전 독립 재현 기록은 서로 다른 바이트다.

|대상|종류|SHA-256|
|---|---|---|
|A|Phase 1 불변 로그|`490b9ec7088c73cd92c85cdf114a65230641315cd322379bef89158c48071f7a`|
|B|Phase 1 불변 로그|`4f43e0e2ddb332481b65de613058622bef95b4a9e6f33a90c40189a766e6e963`|
|C|Phase 1 불변 로그|`863fe01e457c3575a781545040b6ff2f24c1c465c2e92a514d0092e2e5047cf4`|
|track-cd|소스 지문|`7ed12daa74414a334de2e1dceb6ee2fb4e0a93e7f325a0fae35f16e0981c541e`|
|track-cd|2차 사전 불변 로그|`bc099b23fe8c1acc6122186b3adf5b243040aa3039db6943e17335250ab8f033`|
|track-cd|신규 I3 불변 로그|`a39bacdbf3a08d8d843e0078c3681524517345b5fb415034fc98d1f62901ba28`|
|track-cd|직전 독립 clean 실행 지문|`451c36a76a2463fa4d11436a5bd9be049d9ce228fcf2d9b5b6008df0d059c155`|
|track-e|소스 지문|`390a50a522682db9ac1d46480f715da411ef2d37491f998828cb9a8a3b21675d`|
|track-e|2차 사전 불변 로그|`ed2451f24114d488c80326e02efeede62c3f67efc6e90f25cfa6e1be5488d46a`|
|track-e|신규 I3 불변 로그|`83c0d29db845f6fb4bb34657946b929dff87ff1f1d6b099f9cd0f2b2f604c786`|
|track-e|직전 독립 clean 실행 지문|`db61cba2f0e5d27f36af5d8a7efb911dc567d084da9f509f2b8dbc978ff4e898`|
|track-d-nature|소스 지문|`eec43add2ed242c1f268fa54ae32e0132557e18d1bd2565a971a3e5e5a83f728`|
|track-d-nature|2차 사전 불변 로그|`0f9c3502088ef93ddab695986dba956fe404c88bde11d2a833acbef8b4b828a6`|
|track-d-nature|신규 I3 불변 로그|`1cc351e11d093aa574915a302a842bb973c5658985bb20a65d3382017b825a31`|
|track-d-nature|직전 독립 clean 실행 지문|`04c9d1072c9f9e5d2f6092088f24e7695f150188dee4f78bfe371fca7e129031`|
|67판본|Phase 1 원본과 일치한 JSON 배열 구간|`951fe6284f864c5805ed4cc382c47b1cecee8a24efdde475fc8cfe06fe3a6904`|

### 보존 원문 25건

경로는 `research/nature-god-anomaly/` 기준이다. 각 값은 작업 사본의 실제 파일에서 계산했다.

|원문|SHA-256|
|---|---|
|`01-independent/a-ontology.md`|`0f77a289b6c68e8633701f68759da96bf6a5bc3535717da44f5549f409a7b34b`|
|`01-independent/b-epistemology.md`|`393e9ad2fe7534c16d8d9152f6c5aadd0308019cd38bb2ecb0834397b483a55b`|
|`01-independent/c-anthropology.md`|`501bed21a98eba8dad01e3540fa86f2dc0efc554680aa89c7a45fb87398d75d0`|
|`02-comparison/d-meta-critique.md`|`8f4c0925ca145fcf2bb022b01b6ab2f531876a831642b7b689e3830f5e8c6120`|
|`02-comparison/neon-comparison.md`|`c9a7b09341d406b553b8cb9bc7bad13f464f442f818528dab0c503d6e3945a69`|
|`03-cross-critique/a-critique.md`|`c919b9a2312ec3c30eed0f4bf759684f3bed4b87c9a16a70f3c8d97d22b9b4fe`|
|`03-cross-critique/b-critique.md`|`5cbb7d18ec9271eb637a575dc3298942e8b6a4866da71cb043a597f1c6596a9a`|
|`03-cross-critique/c-critique.md`|`11cc537d3abf9e2a6b59025af50f262cc676e78dd20e9d178251a738f4cc73a1`|
|`03-cross-critique/neon-stage3-comparison.md`|`2d05553ac738ea8d472a7c737e045dd623c301447338955aa6314f8559d0db5b`|
|`04-reconsideration/a-reconsideration.md`|`a18419b4c5c78606e0085df4f7a7b2b7f0dade339e965db61221b62e47eb9cc7`|
|`04-reconsideration/b-reconsideration.md`|`0de2b1cb467528923d3f72d16e6ef9037ed2462f4d465b20be16862951a613b5`|
|`04-reconsideration/c-reconsideration.md`|`ecbe86a7b803e42638768a476861b158988bd173e19a366962f3eae9b9da75e6`|
|`04-reconsideration/neon-stage4-evolution.md`|`1210f36517a622757db1b0a8351e8be3d64f458b4ef9087e29fb18e1f564a0e0`|
|`05-synthesis/d-reverification-2.md`|`c7ce00b27aeef9e2581505faa68903118030d7ce7d38608f7a1c71b14324ef4d`|
|`05-synthesis/d-reverification.md`|`0f6251b60eb3e217288901da8c68e86c859ea2529cd39b1a39046faf3d10a7d3`|
|`05-synthesis/d-verification.md`|`832af8c79bf659c888c8b12025c402b214e2be9c245391b3c46617e084bacec6`|
|`05-synthesis/neon-synthesis-revised.md`|`6fc64a211a7bd5490ae968bdf2de2eeb823ec5a4e13756bb31b95cacde7eebc5`|
|`05-synthesis/neon-synthesis.md`|`269de9338e456480bd3522c7da4bdd24c84357b56410847a5a973e0bfe0c0af7`|
|`07-necropolis-review/b-balanced.md`|`bb24160d30fd7031e25abab0824179d579741cb0dda224ce45409c10e4a1e588`|
|`07-necropolis-review/c-minimal-premises.md`|`954266c02fae6e3d0ed2000700acf08f00e72a49df6885fb6c3b37e8931b9eb8`|
|`07-necropolis-review/d-external.md`|`17e9547d816064224cf720b5b2198e31e417fafb1008d47e6470ee9384851b66`|
|`07-necropolis-review/prompts.md`|`e0a80a1e76b041dd0ea692aa510edd906c5da4d2bdc190eef3f7287d558f7d01`|
|`07-necropolis-review/story-rough-briefing.md`|`98f496e9fb07984be3cf359092cb108ec98d9d45b0baf20f934d4f8224bef2cb`|
|`07-necropolis-review/네크로폴리스-독립고찰-원문모음.md`|`a22ece762ebe84bf861c2a8edfb22b30dea5a311234b91df0e0b3042cce33d83`|
|`prompts.md`|`2e4ac98b6543b1757dbe192b6333f2f5c8857f53a4718dd4bacc31b9b9d99320`|
