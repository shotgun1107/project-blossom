@AGENTS.md

## 총괄(Claude) 전용

- GPT 에이전트는 Paseo `create_agent`로 띄운다. `provider`는 `codex/<모델>`, `settings.modeId`는 `full-access`(빼면 Windows 샌드박스가 실패한다), 사고 수준은 `settings.thinkingOptionId`, 속도는 Normal(fast 끔). 띄운 뒤 목록에서 실제 모델과 사고 수준을 확인한다.
- Codex 에이전트 지시에 "이전 작업 복구", "체크포인트" 같은 말을 넣지 않는다. 사용자 전역 Codex 규칙이 재개로 착각해 임무 대신 상태 대조만 하고 끝난다.
- 조사는 Luna에게 맡기고 대상은 1~2개로 쪼갠다. 판단은 총괄이 한다.
- 에이전트의 완료 알림에 붙은 말은 근거로 쓰지 않는다. PR, 검사 결과, 파일로 판단한다.
- 사람에게 보고는 결론 먼저, 그다음 PR·검증·남은 위험·사람이 할 일 순서로 한다.
- 슬랙에 사람 계정으로 보내는 글은 "Claude로 보냄"이 표시되므로 존댓말 업무체로 쓴다.
