# Flutter 초안과 테스트 방법

갱신일: 2026-10-02 · 버전: 0.1.0 · **로컬 사용 흐름을 확인하는 초안**

## 바로 실행하기

프로젝트 최상위 디렉터리에서 실행한다.

~~~bash
cd /Users/baehyeonuk/Desktop/2026MAC/Code/damgobom
./scripts/preview
~~~

빌드가 끝나면 **http://127.0.0.1:4173** 을 연다. 종료는 터미널에서 Ctrl+C. 이미 서버가 실행 중이면 주소만 열면 된다. Address already in use가 나오면 기존 서버를 사용하거나 해당 터미널에서 종료한 뒤 다시 실행한다.

preview는 Flutter 웹 빌드 후 **프로젝트의 .venv/bin/python**으로 로컬 정적 파일 서버를 실행한다. API 키와 계정은 필요하지 않다. 웹 미리보기는 같은 Flutter 앱의 화면 테스트용이며 iPhone 우선 출시 결정을 바꾸지 않는다.

## 이번 초안에 들어간 기능

| 기능 | 동작 |
| --- | --- |
| 링크 추가 | HTTP(S) 링크와 선택 제목·메모 입력. 붙여넣기 버튼을 눌렀을 때만 클립보드 읽기 |
| 보관함 | 최근 저장순, 미확인·영상·아티클·요약 있음 필터 |
| 검색 | 제목·URL·메모·저장된 요약·태그 검색 |
| 상세 | 원문 열기, 링크 복사, 제목·메모 수정, 확인 상태 변경, 삭제 |
| 기기 저장 | 저장 완료 후 성공 표시. 다시 실행해도 내용·설정 유지 |
| 중복 | 같은 웹 URL과 동일 YouTube 영상 ID의 기존 항목·메모 유지 |
| 제목 자동 입력 | 제목 없이 저장하면 iOS에서 웹 페이지 제목을 찾아 저장, YouTube 제목은 표시만(D26). 사용자 제목은 유지. 웹 미리보기에서는 동작하지 않음 |
| 요약 체험 | 샘플 선택 → 실행 확인 → 미리 작성한 요약·태그 저장. 다른 항목은 변하지 않음 |
| 설정 | 주간 알림 기본 켜짐, 끈 값 보존. 샘플 추가 |
| iOS 공유 | Swift 확장·App Group 파일 저장·Flutter 반영 코드와 Xcode 타깃 연결. 시뮬레이터 Safari 공유 확인. **실기기 검증 전** |
| iOS 알림 | 미확인 항목·앱 설정·OS 권한을 확인하는 주간 로컬 알림 코드. **실기기 검증 전** |

영상 필터는 현재 YouTube 링크와 영상 형식의 샘플을 구분한다. 외부 링크의 제목을 생략하면 iOS에서는 제목을 조회하고(D26), 조회에 실패하거나 웹 미리보기에서는 도메인을 표시한다.

## 직접 해 볼 테스트

한 브라우저 창에서 순서대로 실행한다. 화면을 좁히면 iPhone 크기의 레이아웃을 확인할 수 있다.

| 순서 | 행동 | 기대 결과 |
| --- | --- | --- |
| 1 | ‘링크 추가’에서 실제 웹 또는 YouTube 링크와 제목·메모 저장 | 보관함에 ‘저장됨 · 요약 안 함’으로 표시 |
| 2 | 새로고침 | 링크·제목·메모 유지. 자동 요약 없음 |
| 3 | 같은 URL 다시 저장 | 중복 안내, 항목 수와 기존 메모 유지 |
| 4 | 검색 탭에서 제목이나 메모의 일부 입력 | 일치하는 링크 표시 |
| 5 | 상세에서 제목·메모 수정, ‘확인한 링크로 표시’ | 수정 내용 유지, 미확인 필터에서 제외 |
| 6 | 외부 링크의 ‘AI 요약 안내’ 선택 | 실제 AI 미연결 안내. 내용을 지어낸 요약은 표시하지 않음 |
| 7 | 빈 보관함의 ‘샘플 3개로 체험하기’ 또는 설정의 ‘샘플 자료 추가하기’ | 직접 작성한 샘플 추가. 아직 요약하지 않음 |
| 8 | 샘플 상세 → ‘샘플 원문 보기’ | 체험용 원문 표시. 실재 YouTube 영상이나 기사로 가장하지 않음 |
| 9 | ‘AI 요약 체험’ → ‘데모 요약 실행’ | 선택한 샘플에만 요약 3개와 태그 표시 |
| 10 | 새로고침 후 해당 샘플 열기 | 저장된 요약 열람. 재생성 버튼 없음 |
| 11 | 설정에서 주간 알림 끄고 새로고침 | 꺼진 상태 유지. 웹에서는 실제 알림 발송 안 됨 |
| 12 | 상세의 휴지통 → 삭제 확인 → 새로고침 | 링크와 해당 메모·요약 삭제 유지 |

브라우저 데이터를 지우거나 시크릿 창을 닫으면 저장 내용이 사라질 수 있다. localhost와 127.0.0.1, 다른 포트, 다른 브라우저는 서로 다른 저장 공간이다. 동시 여러 탭의 쓰기 충돌 해결과 계정 백업은 없으므로 같은 주소의 한 창에서 테스트한다.

## 실제 AI와 다른 점

샘플 원문과 요약은 이 프로젝트에서 직접 작성했다. 외부 사이트의 실재 콘텐츠가 아니며 외부 AI 호출·본문 수집·영상 다운로드·비용 차감은 발생하지 않는다.

외부 링크의 실제 요약, 영상 콘텐츠 확보, 로그인·클라우드 동기화, 성인 확인·외부 AI 동의, 과금·광고, 실패 작업 재시도, 정식 배포는 이번 초안에 포함하지 않았다. [콘텐츠 확보와 공급자 검증](05-ai-and-content.md)의 출시 조건은 계속 유효하다.

저장·앱 실행·상세 열람·알림 설정만으로 요약을 시작하지 않는다. 실제 AI를 연결할 때도 이 원칙을 유지해야 한다.

## iPhone에서 실행하려면

Xcode 설치부터 무료 Apple 계정·서명·App Groups 설정, 시뮬레이터와 실제 iPhone 실행까지는 [Xcode 테스트 가이드](11-xcode-testing-guide.md)를 따른다.

2026-10-02에 Xcode 27.0으로 iOS 시뮬레이터 Debug 빌드·실행과 Safari 공유 저장을 확인했다(아래 결과 참고). 실기기 서명·실행, YouTube 앱 공유, 주간 알림 발송은 검증 전이다. App Groups를 유지한 채 Runner와 ShareExtension을 같은 팀·그룹으로 설정해야 공유 저장을 검사할 수 있다.

주간 알림은 기기 현지 시각 일요일 오후 8시의 임시 기본값이다. 실제 발송·알림 탭·취소 검증 순서와 제한도 위 가이드에 정리했다.

## 개발 구성

- Flutter 3.47.4 / Dart 3.13.3, SDK는 .tools/flutter. 의존성은 app/pubspec.lock에 고정.
- Python은 .venv만 사용. 기존 원가 계산: .venv/bin/python docs/cost_model.py --format markdown.
- 상태: app/lib/library.dart, 화면: app/lib/ui/, 샘플: app/lib/samples.dart.
- 저장은 iOS의 작은 JSON 파일과 웹 localStorage다. 명세의 SQLite·계정 DB를 구현한 것으로 보지 않는다. 데이터 규모·동시성·계정 분리를 추가할 때 SQLite로 이전해야 한다.
- iOS 파일 저장은 임시 파일 쓰기·flush·rename 사용. 저장 실패 시 성공을 표시하지 않고 손상된 원본 데이터를 자동 초기화하지 않는다.
- 공유 확장: app/ios/ShareExtension, 공통 outbox: app/ios/Shared, 본 앱 브리지: app/ios/Runner/AppDelegate.swift.
- .vscode/를 .gitignore에 추가하고 기존 추적을 해제했다. 로컬 설정 파일은 유지한다.

UI는 **apple-design** 스킬의 화면 위계, 터치 피드백, 큰 글씨, 동작 줄이기를 적용했다. 아이보리·녹색과 직접 그린 벡터 삽화를 사용하며 썸네일을 원격에서 가져오지 않는다. 한국어 표시를 위해 Noto Sans KR과 OFL 라이선스를 번들에 포함했다.

## 자동 검사와 결과

~~~bash
./scripts/flutterw analyze
./scripts/flutterw test

# 설치된 Whale로 데이터 로직을 웹 런타임에서도 검사
CHROME_EXECUTABLE='/Applications/Whale.app/Contents/MacOS/Whale' \
  ./scripts/flutterw test --platform chrome test/library_test.dart

./scripts/flutterw build web --release --no-web-resources-cdn
~~~

- Flutter 정적 분석: No issues found.
- Dart·위젯 테스트: **17개 통과**. 저장·중복·동시 요청·삭제·저장 실패·손상 데이터·공유 재수신·명시적 요약·큰 글씨를 검사했다.
- 같은 데이터 테스트를 Whale/Chromium 웹 런타임에서 실행: **14개 통과**. 웹의 32비트 shift 차이로 생긴 ID 생성 오류를 발견해 수정했다.
- 웹 release 빌드 통과. 글꼴·CanvasKit을 로컬 번들로 제공한다.
- Swift 소스 구문 파싱, plist 구문, Xcode 타깃 의존성·공유 소스·확장 embed 순서 검사 통과. **UIKit 타입 검사나 iOS 컴파일 성공을 뜻하지 않는다.**
- iOS 시뮬레이터(2026-10-02, Xcode 27.0, iPhone 17 / iOS 27.0): `./scripts/flutterw build ios --simulator --debug` 통과. SwiftPM으로 플러그인을 해결해 CocoaPods 없이 빌드됐고 ShareExtension.appex가 Runner.app에 포함됐다. 앱 실행, Safari → 공유 → 담고봄 저장 → 앱 실행 시 보관함 반영(‘저장됨 · 요약 안 함’, 제목·메모 유지) → App Group outbox 정리, 앱 종료·재실행 후 유지까지 확인했다. 공유 확장 화면 조작은 사용자가 직접 수행했다.
- 시뮬레이터 결과는 실기기 서명·App Group 프로비저닝, YouTube 앱 공유, 알림 발송·권한 검증을 대체하지 않는다. Debug 빌드는 첫 화면까지 수 초간 흰 화면이 보인다.
- PRD의 전체 QA 33개와 콘텐츠 품질 검증을 완료한 것은 아니다.

실제 Whale 브라우저에서 모바일·데스크톱 화면, 링크 저장·중복·검색·새로고침 보존·알림 설정 보존·샘플 요약 확인·확인 상태를 검사했다. 검사 중 외부 사이트 요청과 JavaScript 페이지 오류는 없었다.

전체 화면 조작 검사는 로컬 서버를 실행한 상태에서 다음과 같이 재현할 수 있다. 브라우저 테스트 도구는 앱 배포 의존성이 아니다.

~~~bash
npm install --prefix .tools/browser playwright@1.63.0
node scripts/browser_smoke.cjs
~~~

다른 Chromium 브라우저는 CHROME_EXECUTABLE 환경 변수로 실행 파일 경로를 지정한다. 이 검사는 별도 브라우저 세션을 사용하므로 일반 브라우저의 개인 보관함을 변경하지 않는다.

화면 캡처: [첫 화면](screenshots/01-empty.png), [검색](screenshots/02-search.png), [샘플 요약](screenshots/03-summary.png), [넓은 화면](screenshots/04-desktop.png).
