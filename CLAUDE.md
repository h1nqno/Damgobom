# CLAUDE.md

Behavioral guidelines to reduce common LLM coding mistakes. Merge with project-specific instructions as needed.

**Tradeoff:** These guidelines bias toward caution over speed. For trivial tasks, use judgment.

## 1. Think Before Coding

**Don't assume. Don't hide confusion. Surface tradeoffs.**

Before implementing:
- State your assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them - don't pick silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop. Name what's confusing. Ask.

## 2. Simplicity First

**Minimum code that solves the problem. Nothing speculative.**

- No features beyond what was asked.
- No abstractions for single-use code.
- No "flexibility" or "configurability" that wasn't requested.
- No error handling for impossible scenarios.
- If you write 200 lines and it could be 50, rewrite it.

Ask yourself: "Would a senior engineer say this is overcomplicated?" If yes, simplify.

## 3. Surgical Changes

**Touch only what you must. Clean up only your own mess.**

When editing existing code:
- Don't "improve" adjacent code, comments, or formatting.
- Don't refactor things that aren't broken.
- Match existing style, even if you'd do it differently.
- If you notice unrelated dead code, mention it - don't delete it.

When your changes create orphans:
- Remove imports/variables/functions that YOUR changes made unused.
- Don't remove pre-existing dead code unless asked.

The test: Every changed line should trace directly to the user's request.

## 4. Goal-Driven Execution

**Define success criteria. Loop until verified.**

Transform tasks into verifiable goals:
- "Add validation" → "Write tests for invalid inputs, then make them pass"
- "Fix the bug" → "Write a test that reproduces it, then make it pass"
- "Refactor X" → "Ensure tests pass before and after"

For multi-step tasks, state a brief plan:
```
1. [Step] → verify: [check]
2. [Step] → verify: [check]
3. [Step] → verify: [check]
```

Strong success criteria let you loop independently. Weak criteria ("make it work") require constant clarification.

---

**These guidelines are working if:** fewer unnecessary changes in diffs, fewer rewrites due to overcomplication, and clarifying questions come before implementation rather than after mistakes.

---

# 담고봄 프로젝트

iPhone 공유 버튼으로 웹 링크·YouTube 영상을 저장하고, 앱에서 사용자가 **고른 링크에만** AI 요약·태그·분류를 실행하는 한국어 앱. 1인 개발, 한국 App Store·iPhone 우선. 현재는 로컬 초안 0.1.0(실제 AI·계정 서버 미연결).

사용자는 풀스택 웹 개발 경험이 있고 iOS 개발은 처음이다. 답변·문서·커밋은 한국어로 작성한다. 답변 방식은 `.claude/rules/rule.md`를 따른다(동의로 시작하지 않기, [확실]/[가능성 높음]/[추측] 표시, 중요한 답 먼저).

## 명령

프로젝트 최상위에서 실행한다. 전역 `flutter`·`python`을 쓰지 않는다.

```bash
./scripts/flutterw analyze          # 정적 분석 (.tools/flutter SDK, app/ 에서 실행됨)
./scripts/flutterw test             # Dart·위젯 테스트
./scripts/flutterw test test/library_test.dart   # 단일 파일
./scripts/preview                   # 웹 release 빌드 후 http://127.0.0.1:4173 서빙
.venv/bin/python docs/cost_model.py --format markdown   # 이전 원가 계산
node scripts/browser_smoke.cjs      # preview 실행 중 브라우저 조작 검사 (.tools/browser의 Playwright, 기본 Whale)
.venv/bin/python scripts/g0_youtube.py run|report   # G0 YouTube 요약 실측 (google-genai, .env의 GEMINI_API_KEY)
```

- `scripts/flutterw`는 `PUB_CACHE=.tools/pub-cache`를 설정하고 `app/`으로 이동해 실행한다. 경로 인자는 `app/` 기준이다.
- `.env`(API 키)는 열거나 출력하지 않는다. 존재 여부만 확인한다.
- `.tools/`, `.venv/`, `app/build/`는 git 제외 로컬 도구·산출물이다. 수정·검색 대상이 아니다.
- iOS 빌드·실기기 절차는 `docs/11-xcode-testing-guide.md`. 이 Mac에는 Xcode 27.0이 설치되어 있고 시뮬레이터 빌드·Safari 공유 저장까지 확인했다. 실기기는 미검증.
- 시뮬레이터 빌드: `./scripts/flutterw build ios --simulator --debug` (산출물 `app/build/ios/iphonesimulator/Runner.app`). Debug 앱은 첫 화면까지 수 초 흰 화면. Safari 공유 시트는 별도 프로세스라 시뮬레이터 스크린샷에 잡히지 않을 수 있다. App Group 확인: `xcrun simctl get_app_container <기기> com.example.damgobom groups`.

## 구조

- `app/lib/library.dart`: 상태·도메인 로직(URL 검증, YouTube ID, 정규화, 중복, 저장). 테스트는 `app/test/library_test.dart`.
- `app/lib/ui/app.dart`(보관함·검색·설정·상세·추가 시트), `onboarding.dart`(첫 실행 시작 화면), `calendar.dart`(캘린더 탭), `design.dart`(디자인 토큰·`BrandMark`·`Pressable`·`confirm()` 팝업). 아이보리·녹색, Noto Sans KR 번들, 원격 썸네일 없음.
- `app/tool/render_brand_images_test.dart`: 로고 위젯으로 부팅 이미지·앱 아이콘 생성(`./scripts/flutterw test tool/render_brand_images_test.dart`).
- `app/lib/storage/`: iOS는 작은 JSON 파일(임시 파일 쓰기·flush·rename), 웹은 localStorage(`damgobom.library.v1`). 조건부 import로 선택. 명세상 목표는 SQLite.
- `app/lib/platform_bridge.dart`: MethodChannel `com.example.damgobom/local` (pendingShares, acknowledgeShare, configureReminder, consumeReminderTap, pageTitle, youtubeTitle, shareFile).
- 저장 파일(JSON)에는 링크 외에 `account`(첫 실행 선택), `favoriteTags`, `recentSearches`(기기 전용, D28)가 있다. YouTube 제목은 표시 전용으로 저장하지 않는다(D26).
- `app/ios/ShareExtension/`(Swift 공유 확장), `app/ios/Shared/ShareInbox.swift`(App Group outbox, Runner·확장 공용), `app/ios/Runner/AppDelegate.swift`(본 앱 브리지·주간 알림). App Group ID는 `group.com.example.damgobom`. 확장 타깃은 `.tools/configure_extension.rb`(xcodeproj gem)로 추가했다.
- `docs/`: 기획·명세 문서. 목차와 읽는 순서는 `docs/README.md`.

## 반드시 지킬 제품 원칙

- **저장·동기화·앱 실행·상세 열람·로그인·동의 변경만으로 AI 요약을 시작하지 않는다.** 요약은 링크별 명시적 실행으로만 시작한다(F17, D02).
- 공유 확장은 App Group outbox에 파일만 기록하고 종료한다. Flutter 엔진 실행·서버 업로드 없음. 본 앱은 DB에 반영한 뒤에만 acknowledge한다. 반영 실패 시 파일 보존.
- 저장 실패 시 성공을 표시하지 않고, 손상된 데이터를 자동 초기화하지 않는다.
- 중복: 같은 웹 URL(쿼리·프래그먼트는 유지)과 같은 YouTube 영상 ID는 기존 항목·메모를 유지한다. 삭제한 항목은 공유 재수신으로 되살아나지 않는다.
- 정상 요약의 재생성, 별도 작업 취소 버튼은 범위 밖. 사용자 수정은 메타데이터 보강·요약 결과가 덮어쓰지 않는다.
- 샘플 콘텐츠·요약은 직접 작성한 것이며 실재 기사·영상으로 가장하지 않는다. 외부 링크에 지어낸 요약을 표시하지 않는다.
- 주간 로컬 알림: 앱 내 기본 켜짐, 끈 값 보존, OS 권한 허용 시에만 발송, 고정 문구.

## UI 규칙

- 터치 시 흰색 하이라이트·물결(ripple) 피드백을 넣지 않는다. `appTheme()`에서 전역으로 꺼 두었으니 버튼 스타일에 `overlayColor`·`splashFactory`를 다시 켜지 말고, Cupertino 대화상자 액션처럼 끌 수 없는 하이라이트가 있는 위젯은 쓰지 않는다.
- UI를 바꾸면 analyze·test 후 시뮬레이터에 설치·실행까지 하고, 화면 테스트는 사용자가 직접 한다.

## 문서 작업 규칙

- 사용자 확정 결정과 추천안·미정 사항을 구분한다. 추천안을 사용자 결정이나 검증 결과처럼 쓰지 않는다. 결정 변경은 `docs/09-decisions.md`에 기록한다.
- 현재 수익화 논의는 `docs/16-core-product-monetization-options.md`. 여행 준비팩(14·15번)은 **보류**이므로 개발 범위로 가져오지 않는다. 가격·한도·유료 기능은 미확정.
- 실행하지 않은 검증(iOS 컴파일, 실기기, API 호출, 스토어 심사 등)을 완료로 기록하지 않는다. 테스트 결과는 `docs/10-prototype.md`에 갱신한다.
- 문서 코드 블록은 기존처럼 `~~~` 또는 ``` 를 파일의 기존 스타일에 맞춘다.
