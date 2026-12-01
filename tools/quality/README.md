# Pi 품질 검사

Node 22.20 이상과 Python 3.11 이상을 사용한다. 제품 저장소 읽기 권한이 있는 계정으로 gh에 로그인하고 프로젝트 루트에서 `python tools/quality/install.py`를 실행한다. 설치기는 비공개 v0.1.0 배포물의 SHA-256을 확인한다. 배포물을 이미 받은 환경은 `--packages 경로`를 쓴다. 이어서 `python -m pip install --target build/quality-tools -r tools/quality/requirements.txt`를 실행한다. Pi에서 프로젝트를 신뢰하고 열면 .pi/settings.json을 통해 확장이 로드된다.

`node tools/quality/node_modules/@pi-quality/core/dist/cli.js start`로 작업 기준을 잡고 `check finish --session ID`로 같은 검사를 수동 실행할 수 있다. 편집 때에는 엔진 코어가 화면 자원을 직접 불러오는지, gdUnit4 테스트의 단언이나 건너뛰기 조건이 바뀌었는지 본다. 구조 규칙은 GDScript 구문 트리를 읽는다. 판정이 어려운 파서 오류는 검사 오류로 보고한다.

완료 검사에서는 기존 Godot 검사기를 사용해 실제 게임 팩과 gdUnit4 씬을 실행한다. 각 실행 폴더에 JUnit, 로그, 2초 녹화를 남긴다. 디스플레이가 없는 Linux 또는 `BLOSSOM_LOGIC_ONLY=1` 환경에서는 논리 검사 결과를 남기고 렌더링까지 가능한 환경에서 다시 검증하도록 표시한다.

공개 저장소는 배포물의 해시와 npm lock을 추적한다. 비공개 패키지는 설치 시 Git 제외 경로에 내려받는다. 공개 PR은 GDScript 규칙 회귀와 Godot 실행·녹화를 검사한다. 제품 저장소의 Pi quality 워크플로에 파일럿 커밋을 지정하면 같은 제품 CLI로 PR 변경분을 검사하고 실제 Pi 세션과 판정을 대조한다. `tools/quality/ci.py`가 PR base와 head를 비교하며 검토가 필요한 변경에는 해당 커밋의 협업자 승인을 확인한다.
