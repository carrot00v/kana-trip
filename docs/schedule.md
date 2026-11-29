# 일정

PM(메인 세션)이 관리한다. 기획 결정과 미정 항목은 [PLAN.md](../PLAN.md)에 두고, 이 문서에는 일정과 우선순위, 보류 작업만 둔다.

## 보류 작업

지금 할 수 없어 미룬 작업이다. 조건이 갖춰지면 위에서부터 처리하고, 끝난 줄은 지운다(기록은 git에 남는다).

| 올린 날 | 작업 | 미룬 이유 | 다시 할 조건 | 참고 |
|---|---|---|---|---|
| 2026-11-30 | TestFlight 세 번째 빌드 업로드 | 아카이브는 만들었지만(build/archive/KanaTrip.xcarchive, 647c708로 다시 만듦) 업로드가 "Failed to Use Accounts"로 실패. Xcode에 등록된 Apple 계정의 로그인이 풀림 | 사용자가 Xcode > Settings > Accounts에서 다시 로그인하면 `xcodebuild -exportArchive ...`만 다시 실행. 그 뒤 TestFlight "테스트할 내용"에 docs/release-notes.md 맨 위 절을 넣음 | `docs/release-notes.md` |
| 2026-11-24 | 료칸 홈 바탕 풍경 | 1·2차 후보 8장이 모두 탈락(선 굵기 N4 6% 초과, 정면이 얼굴로 읽힘). 같은 실패 두 번이라 규칙상 PM 판단 필요 | 이슈 #7에서 사용자가 방향(탈락 후보 중 고르기 / 건물을 작게 다시 그리기 / 비워 두기)을 고르면 | `docs/design/home-backdrop.md`, `docs/design/backdrop-art/verdicts.json`, `docs/review/backdrop-ryokan-r2.png` |
