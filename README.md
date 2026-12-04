# 담고봄

iPhone 공유 버튼으로 웹 링크와 YouTube 영상을 담아 두고 앱에서 고른 링크에만 AI 요약을 실행하는 한국어 앱입니다. 기획부터 구현까지 혼자 하고 있습니다.

지금은 0.1.0 로컬 초안입니다. 저장, 검색, 캘린더, Safari 공유 저장까지 동작하고 실제 AI 요약과 계정 서버는 아직 붙이지 않았습니다. 아래 화면에 보이는 요약은 직접 써 둔 샘플입니다.

Flutter 3.47.4, Dart 3.13.3, Swift(Share Extension, App Groups)로 만들었고 영상 요약 실측에는 Python과 Gemini API를 썼습니다.

| 보관함 | 요약 상세 | 캘린더 | 검색 |
| --- | --- | --- | --- |
| <img src="docs/screenshots/readme/02-home.jpg" width="200" alt="링크 7개가 담긴 보관함 첫 화면"> | <img src="docs/screenshots/readme/04-summary-detail.jpg" width="200" alt="샘플 아티클의 데모 요약 3줄과 태그"> | <img src="docs/screenshots/readme/05-calendar.jpg" width="200" alt="링크를 담은 날에 점이 찍힌 12월 달력"> | <img src="docs/screenshots/readme/06-search.jpg" width="200" alt="내 태그 목록과 검색 결과"> |

웹 미리보기를 iPhone 15 크기(393×852)로 띄워 찍었습니다. 요약 상세에 `데모 요약 · 실제 AI 결과 아님`이라고 표시된 그대로, 저 세 줄은 AI가 쓴 글이 아닙니다.

## 어떤 앱인가

대상은 이것저것 저장해 두고 다시 열어 보지 않는 사람입니다. 20분짜리 영상을 발견했는데 볼 시간이 없을 때 공유 버튼으로 담아 두었다가 나중에 앱에서 필요한 것만 골라 요약을 봅니다. 이런 사람이 얼마나 많은지, 돈을 낼 사람이 있는지는 아직 검증하지 못했습니다.

요약은 링크마다 사용자가 직접 실행해야 시작합니다. 저장, 앱 실행, 상세 열람, 로그인 가운데 어느 것도 AI를 부르지 않습니다. 고르지 않은 링크에는 요약 비용이 들지 않습니다. 그 대가로 사용자는 버튼을 한 번 더 누릅니다. 외부 링크에 지어낸 요약을 보여 주지 않는다는 규칙도 같이 두었습니다. 두 규칙 모두 테스트로 묶어 놓았습니다.

## Safari에서 공유로 저장하기

| 공유 시트 | 공유 확장 | 앱 보관함 |
| --- | --- | --- |
| <img src="docs/screenshots/readme/08-ios-share-sheet.png" width="200" alt="Safari 공유 시트의 앱 줄에 담고봄 아이콘이 보이는 화면"> | <img src="docs/screenshots/readme/09-ios-share-extension.png" width="200" alt="링크와 제목, 메모 입력칸이 있는 담고봄에 담기 화면"> | <img src="docs/screenshots/readme/10-ios-library-after-share.png" width="200" alt="공유한 링크가 Example Domain 제목으로 들어온 보관함"> |

2026-12-02에 iPhone 15 시뮬레이터(iOS 27.0)에서 찍었습니다.

공유 확장은 Swift로 따로 짰습니다. Flutter 엔진을 띄우지 않고 서버에도 올리지 않습니다. App Group 컨테이너의 outbox 폴더에 링크 하나당 JSON 파일 하나를 쓰고 끝냅니다.

본 앱은 실행될 때 outbox를 읽어 보관함에 반영하고 저장이 끝난 파일만 지웁니다. 반영하다 실패하면 파일이 남아서 다음 실행 때 다시 읽습니다. 파일마다 UUID가 있고 앱은 받은 UUID를 기록해 둡니다. 같은 공유를 두 번 읽어도 한 번만 들어갑니다. 사용자가 지운 링크가 남아 있던 공유 파일 때문에 되살아나는 일도 없습니다.

세 번째 화면의 제목 `Example Domain`은 공유할 때 비워 둔 칸입니다. 앱이 반영하면서 페이지 제목을 찾아 채웠습니다.

## 만들면서 내린 결정

### 같은 영상은 한 번만 저장한다

YouTube 링크는 `watch?v=`, `youtu.be`, `shorts`, `embed`, `live` 어느 형태로 들어와도 영상 ID 11자리로 바꿔 비교합니다. 웹 링크는 호스트 대소문자만 정리하고 쿼리와 프래그먼트는 그대로 둡니다. `?page=2`나 `#section`이 다른 글을 가리킬 수 있어서입니다. 중복이면 새 항목을 만들지 않고 기존 항목과 메모를 둡니다.

### 저장이 실패하면 저장됐다고 말하지 않는다

iOS에서는 보관함 전체가 JSON 파일 하나입니다. 임시 파일에 쓰고 flush한 다음 rename으로 바꿔치기합니다. 메모리 상태는 쓰기가 끝난 뒤에만 바꾸므로 쓰기가 실패하면 화면에도 저장됨이 뜨지 않습니다. 변경 요청은 큐 하나에 줄 세워 처리해서, 저장 버튼을 두 번 눌러도 항목은 하나만 생깁니다. 파일이 깨져서 읽지 못하면 초기화하지 않고 원본을 그대로 둡니다.

JSON 파일 하나는 초안이라서 고른 방식입니다. 명세의 목표는 SQLite입니다. 데이터가 늘거나 계정을 붙일 때 옮깁니다.

### 사용자가 쓴 제목은 자동 보강이 건드리지 않는다

제목 없이 저장하면 도메인을 임시 제목으로 두고 iOS의 LinkPresentation으로 페이지 제목을 찾아 채웁니다. 자동으로 바뀌는 건 이 임시 제목뿐입니다.

YouTube 제목은 oEmbed로 가져오되 저장하지 않습니다. YouTube API 정책이 데이터를 30일 넘게 보관하지 못하게 해서, 메모리에만 두고 실행할 때마다 다시 가져옵니다. 보관함 내보내기 파일에도 넣지 않습니다.

### PWA로 바꾸려다 접었다

배포 비용과 심사 부담 때문에 PWA 전환을 검토했습니다. iOS는 PWA를 공유 시트에 등록하는 Web Share Target을 지원하지 않아서 공유 버튼 저장을 만들 수 없었습니다. 단축어로 우회하면 사용자가 설치할 것이 늘고 서버 계정이 필수가 됩니다. 주간 로컬 알림도 보낼 수 없습니다. Flutter 앱에 Swift 공유 확장을 붙이는 지금 구조를 유지했습니다.

## YouTube 요약을 붙이기 전에 잰 것

영상 내용을 어떻게 확보하느냐가 이 앱에서 가장 불확실한 부분이었습니다. 영상을 내려받는 방식은 쓰지 않기로 했습니다. 2026-10 조사 시점에 공개 YouTube URL을 그대로 받는 공식 API는 Gemini(preview)뿐이었습니다. 앱에 연결하기 전에 [스크립트](scripts/g0_youtube.py)로 영상 URL 10개를 돌려 봤습니다.

한국어 강연, 경제 해설, 요리, Shorts, 영어 강연, 68분짜리 영상까지 공개 영상 8개는 두 모델 모두 스키마에 맞는 요약을 냈습니다. 진행 중인 라이브와 없는 영상 ID는 둘 다 HTTP 403으로 돌아왔고 응답만으로는 둘을 구별할 수 없었습니다. 그래서 사용자에게는 원인을 단정하지 않고 요약할 수 없다고만 안내하기로 했습니다. 실패한 호출 4건은 모두 본문 없이 오류만 왔습니다.

| | Gemini 3.5 Flash-Lite + 프롬프트 v3 | Gemini 3.8 Flash |
| --- | --- | --- |
| 영상 1분당 비용 | 약 2.3~2.4원 | Flash-Lite의 약 2.5배 |
| 영상별로 정한 세부 사실 30개 중 요약에 남은 개수 | 14개 | 20개 |

처음에는 Flash-Lite가 숫자와 이름을 빼고 두루뭉술하게 요약했습니다. 지침을 두 번 고쳐서 수치, 인용한 인물 이름, 화자의 결론을 남기게 했습니다. 요리 영상의 재료 계량과 강연 영상의 수치는 제가 영상을 보며 직접 대조했습니다. 세부 보존은 Flash의 70% 수준에서 멈췄지만 비용이 40%라서 Flash-Lite를 골랐습니다. 세부 사실 30개는 Flash 결과를 보고 고른 항목이라 Flash에 유리한 비교입니다.

비용은 유료 단가에 환율 1,400원을 곱한 환산값이고 실제 청구액이 아닙니다. 측정은 무료 등급에서 했습니다. 지연은 68분 영상이 42초에 끝난 반면 같은 모델에서 290초가 한 번 나와서, 유료 등급에서 반복해 다시 재야 합니다. 60개 표본 평가도 남았습니다. 전체 수치와 영상별 결과는 [G0 검증 결과](docs/17-g0-youtube-verification.md)에 있습니다.

## 확인한 것과 아직 안 한 것

| 항목 | 상태 |
| --- | --- |
| 정적 분석 | 통과 (2026-10-06) |
| Dart, 위젯 테스트 33개 (데이터 21, 화면 12) | 통과 (2026-10-06) |
| 웹 release 빌드 | 통과 |
| iOS 시뮬레이터 빌드, Safari 공유 저장 | 확인 (Xcode 27.0) |
| 실기기 서명과 실행, YouTube 앱에서 공유, 주간 알림 발송 | 아직 안 함 |
| 실제 AI 요약, Apple 로그인, 계정 서버, 결제 | 미구현 |

데이터 테스트를 Chromium 웹 런타임에서도 돌렸다가 ID 생성이 깨지는 걸 발견한 적이 있습니다. 웹에서는 정수 shift가 32비트로 동작해서 생긴 차이였고 그때 고쳤습니다.

공유 확장 화면은 아직 시스템 기본 폰트와 파란 링크 색을 씁니다. 위 스크린샷에서 보이듯 앱과 톤이 다르고 아직 맞추지 않았습니다.

## 실행

Flutter SDK와 Python 가상환경을 프로젝트 안에 두고 씁니다. 둘 다 git에는 넣지 않았습니다.

~~~bash
git clone -b 3.47.4 --depth 1 https://github.com/flutter/flutter.git .tools/flutter
python3 -m venv .venv
./scripts/preview
~~~

빌드가 끝나면 http://127.0.0.1:4173 을 엽니다. 게스트로 시작한 다음 링크를 추가하거나 `샘플 3개로 체험하기`를 누르면 됩니다. API 키나 계정은 필요 없습니다. 웹 미리보기는 화면 확인용이라 공유 확장, 제목 자동 입력, 내보내기는 동작하지 않습니다.

~~~bash
./scripts/flutterw analyze
./scripts/flutterw test
./scripts/flutterw build ios --simulator --debug
~~~

iOS 시뮬레이터와 실기기 설정은 [Xcode 테스트 가이드](docs/11-xcode-testing-guide.md)에 적어 두었습니다.

## 코드 위치

| 경로 | 내용 |
| --- | --- |
| `app/lib/library.dart` | 상태와 도메인 로직. URL 검증, 정규화, 중복 판정, 저장 |
| `app/lib/ui/` | 보관함, 검색, 설정, 상세, 캘린더, 시작 화면, 디자인 토큰 |
| `app/lib/storage/` | iOS는 JSON 파일, 웹은 localStorage. 조건부 import로 고름 |
| `app/lib/platform_bridge.dart` | MethodChannel 브리지와 공유 반영 순서 |
| `app/ios/ShareExtension/` | Swift 공유 확장 |
| `app/ios/Shared/ShareInbox.swift` | App Group outbox. 본 앱과 확장이 같이 씀 |
| `app/ios/Runner/AppDelegate.swift` | 본 앱 쪽 브리지, 주간 로컬 알림 |
| `app/test/` | 데이터 테스트와 화면 테스트 |
| `scripts/g0_youtube.py` | YouTube 요약 실측 |

## 기획 문서

코드보다 문서를 먼저 썼습니다. 목차는 [docs/README.md](docs/README.md)에 있습니다. 따로 볼 만한 건 아래 넷입니다.

- [결정 기록](docs/09-decisions.md): 제가 확정한 결정과 추천안, 미정 사항을 나눠 적었습니다.
- [제품 요구사항](docs/02-prd.md): MVP 범위와 기능 ID, 수용 기준.
- [초안 실행과 테스트 결과](docs/10-prototype.md): 구현 범위와 검사 결과, 실행하지 않은 검증.
- [수익화 검토](docs/16-core-product-monetization-options.md): 가격과 한도는 아직 정하지 않았습니다.

## 개발 방식

구현과 문서 정리에 Claude Code를 썼습니다(초기에는 Codex). 에이전트에게 준 지침은 [CLAUDE.md](CLAUDE.md)에 있습니다. 실행하지 않은 검증을 완료로 적지 않는다는 규칙과, AI가 낸 추천안을 제 결정처럼 쓰지 않는다는 규칙을 거기에 넣어 두었습니다.
