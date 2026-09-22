# 개발 명세

> 2026-09-22 갱신: 사용자 요청으로 여행 준비팩·관련 신규 기능은 보류했다. 일반 링크·영상 저장과 선택 요약이라는 기존 범위를 유지한다. 첫 수익 목표는 운영비 회수와 작은 부수입이며, [원래 취지의 수익화 검토](16-core-product-monetization-options.md)에서 이용권·광고·추가 편의 기능을 비교한다. 가격·새 유료 기능은 미확정이다.

상태: Flutter 전환 결정을 반영한 구현 전 설계. 사용자는 풀스택 웹 개발 경험이 있으며 iOS 개발은 처음이고 Codex를 활용해 개발할 예정이다. 본 앱은 Flutter + Dart로 확정하고 공유 입력은 작은 Swift Share Extension으로 구현한다. 서버 스택은 추천 상태다. 앱 실행 시 동기화·비AI 기본 정보 보강·주간 알림·정상 요약 재생성 및 단독 취소 제외는 사용자 확정 범위다. 성인 대상·필수 확인 방향을 적용하되 연령 확인 방식의 적합성은 검증 전이다. [제품 요구](02-prd.md)를 1인 개발로 구현하기 위한 설계이며 [결정 기록](09-decisions.md)에서 상태를 관리한다.

## 1. 기술 구성과 선택 상태

| 영역 | 구성 | 선택 이유와 상태 |
| --- | --- | --- |
| iPhone 본 앱 | Flutter + Dart | 사용자 확정. 보관함·검색·요약 상세·설정·서버 통신 구현. 첫 출시는 iPhone 단독 유지 |
| 공유 | Swift Share Extension + App Groups | 본 앱 종료 상태에서도 URL을 받아 기기에 영속 저장. 확장 안에서 Flutter 엔진을 실행하지 않는 최소 구현을 채택 |
| 로컬 | App Group 파일 outbox + Flutter 본 앱의 SQLite | 확장은 작은 요청 파일만 기록하고 Flutter가 본 앱 DB에 반영. DB 패키지는 구현 시 검증 후 선택 |
| iOS 연동 | 검증된 Flutter 플러그인 + 필요한 범위의 MethodChannel | 공유 outbox 연동은 본 앱의 작은 Swift 브리지로 구현. 인증·Keychain·결제·알림은 플러그인의 실제 지원 범위를 확인하고 부족한 부분만 네이티브 연동 |
| 서버 | Python FastAPI API와 같은 저장소의 worker 프로세스 | URL 추출·AI 작업을 요청 응답과 분리. 서비스 하나의 코드베이스 유지 |
| 데이터 | 관리형 PostgreSQL | 계정·항목·작업·사용량·권한의 트랜잭션과 소유권 관리 |
| 작업 큐 | 초기 PostgreSQL jobs 테이블 | 별도 Redis/Celery 없이 시작. 실제 처리량·잠금 경합이 문제일 때 외부 큐 검토 |
| 인증 | Sign in with Apple + 검증된 관리형 인증 후보 | 직접 비밀번호·메일 인증 운영을 줄임. JWT의 issuer/audience/만료 검증 필수 |
| 결제 | Flutter 결제 연동 + iOS StoreKit 2 + 서버 권한 검증 | 플러그인의 StoreKit 2·거래 검증 지원을 확인한 뒤 선택. 앱 표시 상태와 서버 권한을 일치시킴 |
| AI | 텍스트/영상 각각 검증한 단일 모델 | [AI 명세](05-ai-and-content.md) G0 전 최종 공급자 미정 |

관리형 서비스 사업자·리전·실제 월 요금은 미정이다. 계정 생성·유료 서비스 구독은 이 문서 작성에 포함되지 않는다. 첫 구현은 모듈형 단일 서버와 worker로 제한하고, Kubernetes·별도 벡터 DB·마이크로서비스는 도입하지 않는다.

### Flutter와 iOS의 역할

- Dart는 화면·앱 상태·로컬 라이브러리·HTTP API 통신을 담당한다. AI는 기존 서버에서 실행한다.
- Swift 공유 확장은 URL·선택 메모를 받아 App Group의 outbox에 기록한 뒤 종료한다. 본 앱 실행이나 Dart 코드·서버 응답에 의존하지 않는다.
- Flutter 본 앱과 공유 확장에 같은 App Group entitlement를 설정한다. `MethodChannel`은 Flutter와 본 앱 안의 Swift 코드 사이의 연결이며, 별도 프로세스인 공유 확장과 직접 통신하는 채널로 사용하지 않는다. 확장과 본 앱 사이에는 영속 파일을 사용한다.
- 본 앱 Swift 브리지는 완전히 기록된 대기 파일 조회와 반영 완료 파일 정리를 제공한다. Flutter는 앱 시작·포그라운드 복귀 시 대기 항목을 가져와 SQLite 트랜잭션으로 반영한 후 요청 ID별 정리를 요청한다. DB 반영 실패·브리지 오류 시 파일을 보존하고 재시도한다. 임의 경로 삭제를 허용하지 않고 고정 outbox 안의 요청 ID만 처리한다.
- 공유 시 사용할 로컬 계정 영역도 같은 App Group에서 관리한다. 계정 전환 시 해당 정보를 갱신하며 기존 대기 파일의 소유 영역을 바꾸지 않는다. 이전의 계정 격리·게스트 가져오기 규칙을 유지한다.

Flutter 공식 문서는 iOS Share Extension과 App Groups 연결을 지원한다. 이 프로젝트에서는 URL 저장만 필요한 공유 확장을 Swift로 작게 유지한다. Flutter로 전환해도 Xcode의 타깃·서명·entitlement 설정과 실제 iPhone 검증은 필요하다. [Flutter iOS app extensions](https://docs.flutter.dev/platform-integration/ios/app-extensions), [Platform channels](https://docs.flutter.dev/platform-integration/platform-channels)

Flutter/Dart 버전과 플러그인은 구현 착수 때 고정하고 잠금 파일을 관리한다. 인증·보안 저장·결제·알림 플러그인은 지원 iOS, 확장 빌드와의 호환성, 개인정보 관련 설정과 필요한 기능을 검증해 선택한다. Codex가 작성한 코드도 Flutter 정적 분석·관련 테스트, iOS 빌드, 공유·종료·복귀의 실기기 검증을 거친다.

## 2. 전체 흐름

```mermaid
flowchart TD
  Share[Swift Share Extension] --> Outbox[App Group 영속 outbox]
  App[Flutter 앱] --> Bridge[본 앱 Swift 브리지]
  Bridge --> Outbox
  Outbox --> Transfer[Flutter 앱 시작·복귀 후 로컬 반영·동기화]
  Transfer --> API[인증된 API]
  API --> DB[(PostgreSQL)]
  App --> Select[사용자가 링크의 AI 요약 실행]
  Select --> Request[요약 요청 API: 조건 확인·한도 예약]
  Request --> Jobs[(선택한 링크의 jobs)]
  Jobs --> Worker[콘텐츠·요약 worker]
  Worker --> Web[허용된 웹 본문 fetch]
  Worker --> Video[검증된 공식 영상 입력 API]
  Worker --> LLM[텍스트 요약 API]
  Worker --> DB
  App --> API
  Apple[App Store 거래·알림] --> API
```

### 공유부터 서버 접수까지

1. `NSItemProvider`의 URL 또는 텍스트에서 단일 HTTP(S) URL을 추출한다. 여러 개면 사용자가 선택한다.
2. `client_request_id` UUID와 원본 URL·공유 입력의 제목(있는 경우)·선택 메모·생성 시각·로컬 사용자 영역을 작은 JSON에 기록한다.
3. App Group 내 임시 파일 작성 후 원자적 rename으로 outbox를 commit한다. commit에 실패하면 저장 성공을 표시하지 않는다.
4. 확장은 로컬 저장 완료를 알리고 종료한다. MVP에서는 확장이 서버 전송이나 background URLSession을 등록하지 않는다.
5. Flutter 앱 시작·포그라운드 복귀 시 본 앱 Swift 브리지를 통해 outbox를 읽고 요청 ID 기준으로 SQLite에 중복 없이 반영한다. 로컬 반영이 영속화된 파일만 정리한다. 미전송 항목과 요청 ID는 SQLite에 남기고 계정·클라우드 동의·네트워크 조건이 맞을 때 본 앱이 전송한다.
6. 서버는 요청 키와 콘텐츠 키를 검증하고 항목만 트랜잭션으로 생성한다. 신규 항목은 `summary_status=not_requested`이며 AI 작업·예약을 만들지 않는다. 응답에 `item_id`, `duplicate`, `summary_status`를 포함하고 기존 항목의 결과·상태는 유지한다. 앱은 접수 응답을 영속 반영한 뒤 `synced`로 표시한다.
7. 앱이 닫히거나 접수 응답이 유실되면 다음 앱 실행 시 같은 요청 키로 재전송·대조한다. 전송의 백그라운드 완료를 전제하지 않는다.

공유만으로 본 앱 강제 실행에 의존하지 않는다. 앱을 열어 서버 접수를 확인하기 전에는 기기에만 저장되어 클라우드 백업되지 않는다. 계정 A 로그아웃 후 B 로그인 시 A의 outbox·SQLite 대기 항목을 B에 전송하지 않는다. 게스트 저장물 계정 이동은 해당 사용자의 명시적 가져오기 동작으로만 수행한다. Apple 근거는 [조사 문서](08-research-and-constraints.md)에 정리했다.

### 앱에서 선택 후 요약 요청

1. 저장된 항목을 열어 ‘AI 요약’을 선택한다. 단순 목록/상세 조회는 읽기 동작이다.
2. 계정·클라우드 저장·AI 동의를 확인하고, 로컬 전용 항목은 선택된 계정에 동기화한다. 오프라인에서는 새 요약을 실행하지 않는다.
3. 선택한 항목의 지원 여부·신뢰 가능한 길이·예정 차감량을 사전 조회한다. 이 단계에서는 AI 호출·작업 생성·한도 예약을 하지 않는다.
4. 사용자가 표시된 조건으로 ‘요약하기’를 실행하면 서버가 소유권·동의·항목 버전·현재 한도를 다시 검사하고 작업과 예약을 원자적으로 생성한다. 조건이 바뀌었으면 실행하지 않고 재확인을 요구한다.
5. 접수한 작업은 앱이 닫혀도 worker에서 계속 처리할 수 있다. 시스템의 제한된 재시도는 이 요청에만 속하며 미선택 항목을 추가하지 않는다.

로그인, AI 동의, 앱 재실행, 구매·한도 갱신은 요약 요청을 만들거나 막혔던 요청을 자동 재개하는 트리거가 아니다. 사용자가 다시 실행한다. 서버가 이미 접수한 요청의 응답 유실·중복 탭은 같은 실행 요청 ID로 대조한다.

### 계정·동기화·AI 동의 조합

| 상태 | 기기 저장 | 계정 클라우드 동기화 | 외부 AI 전송 |
| --- | --- | --- | --- |
| 게스트 | 허용 | 하지 않음 | 하지 않음 |
| 계정 연결·클라우드 저장 동의, AI 미동의 | 허용 | 링크·메모 등 고지한 항목만 허용 | 하지 않음. 저장 상태는 `not_requested` |
| 계정 연결·클라우드 저장 및 AI 동의 | 허용 | 허용 | 명시적 요약 실행과 지원·한도 조건 충족 시에만 허용 |

계정 연결만으로 과거 게스트 자료를 올리지 않는다. 가져오기 선택과 동기화 안내를 거친다. 공유 확장은 입력의 제목·URL·메모와 URL에서 판별한 출처만 보관한다. 본문 추출·영상 분석·AI 분류는 요약 실행 후에만 수행한다. 원문 URL을 누른 사용자의 외부 앱 이동은 별도 행동이다.

성인 확인은 계정 동기화·AI 동의와 별도의 이용 자격 조건이다. 약관 화면의 필수 자기 확인을 후보로 두며, 미확인 상태의 클라우드 전송 차단과 로컬 공유·게스트 흐름의 범위는 공급자 조건 검증 후 고정한다. 채택 시에는 `self_declaration`, 문구 버전·확인 시각을 기록하고 실제 본인인증 결과와 구별한다. 클라이언트의 체크 값만으로 연령이 인증됐다고 처리하지 않는다. 구체적인 연령 확인 API·저장 필드는 이 검증 전 확정하지 않는다. [A6 검토](08-research-and-constraints.md)

### 비AI 기본 정보 보강

앱 실행 후 동기화한 항목은 제목·썸네일·영상 길이를 자동 보강한다. 웹은 제한된 HTML에서 메타데이터만 읽고 본문 추출·보관을 하지 않는다. 영상은 허용된 공식 메타데이터 경로만 사용한다. URL과 요청 정보가 원문 사이트·메타데이터 제공자에 전달되는 흐름을 클라우드 저장 안내에 포함하며 외부 AI 전송 동의와 구별한다. 게스트는 공유 제목·도메인과 수동 제목을 사용한다.

본 앱이 최초 동기화 후 `POST /v1/items/{id}/metadata`를 호출한다. 서버는 짧은 제한 시간 안에서 조회하고 `metadata_status`, 확인 시각·출처를 저장한다. AI jobs·한도 예약은 만들지 않으며 실패해도 링크 저장과 요약 선택을 유지한다. 앱 실행마다 실패 요청을 무한 반복하지 않는다. 제목은 사용자 제목 → 조회한 제목 → 공유 제목 → 도메인·URL 순으로 표시한다. 사용자 제목은 조회 결과로 덮어쓰지 않는다. 길이 캐시는 표시용이며 요약 사전 조회에서 유효성을 확인해야 차감량에 사용할 수 있다.

YouTube 기본 정보는 서버의 API key로 `videos.list`의 `snippet,contentDetails`를 조회하는 후보를 사용한다. 호출 쿼터가 있으며 제목·썸네일·길이를 얻는 것과 영상 요약 가능 여부는 별개다. API에서 받은 필드는 출처·만료를 구분하고 서버 캐시를 29일에 만료·삭제하는 안을 둔다. 사용자 앱 실행과 무관한 일일 정리 작업으로 30일을 넘기지 않으며 다음 앱 실행 때 필요한 정보만 다시 조회한다. 이 필드는 iPhone의 SQLite·디스크 이미지 캐시에 영속 복제하지 않고 메모리에만 표시한다. 서버와 앱 모두 조회 시 만료를 검사하며, 오프라인·만료 후에는 공유/사용자 제목과 기본 아이콘을 쓴다. API 응답은 영속 items·snapshot·로그에 복사하지 않고 백업 대상 밖의 만료 가능한 캐시에 둔다. 사용자 입력·요약 근거·청구 단위 기록과 구별하고 구체적인 저장 범위와 이용 조건은 G0에서 확인한다. [YouTube API·캐시 근거](08-research-and-constraints.md)

### 기본 켜짐인 주간 로컬 알림

앱 내 주간 알림 설정은 저장된 사용자 선택이 없을 때만 켜짐으로 초기화한다. 사용자가 끈 값은 재실행·업데이트·새 링크 저장으로 덮어쓰지 않는다. 앱 설정과 OS 알림 권한을 별도로 관리하며, 앱 설정 켜짐·OS 권한 허용·미확인 항목 존재 조건을 모두 충족할 때 설정된 요일·시각에 주 1회 로컬 알림을 예약한다. 권한 요청 시점은 UX 명세를 따르고, 거절된 권한을 자동 허용된 것으로 처리하지 않는다.

문구는 ‘저장한 링크를 확인해 보세요’로 고정하고 탭하면 미확인 보관함을 연다. AI 호출·한도 차감·서버 푸시는 없다. 앱에서 끄면 즉시 예약을 취소하고, 미확인 항목이 없음을 앱 실행·정리 시 확인해도 예약을 취소한다. 다시 미확인 항목이 생기면 앱 실행 시 저장된 사용자 설정과 OS 권한을 확인해 예약한다. OS 권한 철회 시 표시되지 않으며 앱 복귀 시 설정을 대조한다. 앱이 실행되지 않은 동안의 정확한 미확인 개수나 상태에 따른 알림 변경을 보장하지 않는다. Flutter에서 선택한 플러그인 또는 네이티브 브리지로 iOS의 반복 로컬 알림을 예약한다. iOS 구현은 요일·시각의 `DateComponents`와 반복 `UNCalendarNotificationTrigger`가 후보이며 Flutter 화면 이동은 앱 종료 상태의 알림 탭도 처리해야 한다. 실기기 확인은 G1/G4에 둔다. [Apple 로컬 알림](https://developer.apple.com/documentation/usernotifications/uncalendarnotificationtrigger)

## 3. 상태와 중복

| 영역 | 상태 | 의미 |
| --- | --- | --- |
| 로컬 전송 | `local_pending`, `uploading`, `synced`, `needs_auth` | 로컬 저장은 존재하며 서버 접수 여부를 별도로 표현 |
| 요약 미요청 | `not_requested` | 저장만 한 정상 상태. 작업·한도 예약 없음 |
| 요약 요청 후 | `paused_consent`, `waiting_quota`, `queued`, `running` | 실행을 시도했으나 조건 미충족, 또는 접수 후 worker 대기/처리 중 |
| 요약 결과 | `ready`, `partial`, `unavailable`, `retryable_failed` | 완료, 부분 결과, 지원/접근 불가, 일시 장애 |
| 작업 무효화 | jobs의 `cancelled` | 삭제·동의 철회로 게시 권한을 잃은 작업. 공급자 원격 실행 종료를 뜻하지 않음 |
| 사용자 정리 | `unread`, `reviewed`, `archived` | 요약 처리 상태와 무관한 사용자 선택 |
| 삭제 | `deleted_at`, `generation` | 작업 결과 재생성을 막는 삭제·버전 정보 |

`not_requested → 사용자 실행 → queued → running → ready/partial/unavailable/retryable_failed`. 조건 미충족 시 `paused_consent/waiting_quota`를 표시하되 실행 작업·예약은 만들지 않는다. 조건을 충족한 뒤 사용자가 다시 실행해야 `queued`가 된다. 재시도는 명시적 요청에 속한 허용 오류에만 적용한다. 작업 시작 직전에 동의·권한·삭제·한도를 다시 검사한다. `ready`는 출력 검증을 통과해 게시했다는 뜻이며 모든 주장을 사람이 검증했다는 뜻이 아니다.

MVP는 정상 `ready` 요약의 재생성과 독립적인 작업 취소 버튼/API를 제공하지 않는다. 사용자 재시도는 `retryable_failed` 또는 서버가 재시도 가능하다고 판정한 `partial`에만 허용한다. 부분 결과는 새 시도 중에도 범위 표시와 함께 열람할 수 있고 성공 게시 시 교체한다. 삭제는 항목 접근을 막고 진행 작업을 `cancelled`로 만든다. AI 동의 철회는 진행 작업을 `cancelled`로 만들고 해당 항목을 `paused_consent`로 표시하되 이미 게시한 요약·부분 결과는 보존한다. 요약 미요청·완료 항목의 상태는 동의 철회만으로 바꾸지 않는다.

콘텐츠 실패 재시도와 별도로, 정상 요약이 없는 `paused_consent`·`waiting_quota` 항목은 조건을 충족한 뒤 사용자가 새 실행 ID로 명시적으로 요청할 수 있다. 서버는 원래 오류의 재시도 허용 여부도 유지해 영구 접근 실패를 조건 변경으로 우회하지 못하게 한다. 옛 `cancelled` 작업의 실행 ID를 재전송하면 기존 취소 상태를 반환하고 새 작업·예약을 만들지 않는다.

요청 멱등성은 `(owner_id, client_request_id)`, 콘텐츠 중복은 활성 항목의 `(owner_id, content_key)`로 분리한다. 같은 키에 다른 payload가 오면 `409 IDEMPOTENCY_CONFLICT`. YouTube 콘텐츠 키는 검증한 video ID이며 시작 시각은 별도 보존한다. 웹 URL은 scheme/host 기본 정규화와 명백한 추적 파라미터만 제한적으로 처리하고 의미 있는 query를 무조건 제거하지 않는다. 리다이렉트에 따른 중복 병합은 소유자 안에서만 수행한다.

## 4. 최소 데이터 모델

| 엔터티 | 주요 필드·제약 |
| --- | --- |
| users | `id`, 인증 주체 ID, 계정 상태, 생성/삭제 시각. 이메일은 필요한 경우에만 |
| consents | `owner_id`, 목적, 공급자/문서 버전, 변경마다 증가하는 `revision`, 동의/철회 시각 |
| idempotency_requests | `(owner_id, client_request_id)` 고유 키, payload hash, 결과 item ID/응답, 삭제 여부. 중복 콘텐츠로 병합된 요청도 각각 기록 |
| items | `id`, `owner_id`, `client_request_id`, `original_url`, `canonical_url`, `content_key`, `source_type`, 공유/사용자 제목, `metadata_status`, 조회 시도 시각, 메모, 사용자 태그/분류, 정리 상태, 요약 상태, `generation`, `deleted_at`. 표시 제목은 조회 때 캐시와 합성 |
| metadata_cache | 소유자·항목 키, 조회 제목·썸네일 URL·영상 길이, 출처, 확인/만료 시각. 영속 DB·백업 밖의 삭제 가능한 캐시(초기 서버 임시 파일 후보). 캐시 유실은 재조회 또는 기본 표시로 복구 |
| source_snapshots | 불변 `id`, `item_id`, `job_id`, `generation`, 처리 시도 번호, 경로, 추출 상태, 본문 또는 최소 근거 조각, 실제 입력 bytes의 `content_hash`(없으면 null), 입력 언어·확인/만료 시각. 영상은 요청 video ID·사용자 URL·입력 방식과 AI 공급자 처리 기록을 남기며 자막 보유를 가장하지 않음. YouTube 메타데이터 API 응답은 복사하지 않음 |
| summaries | `id`, `item_id`, `job_id`, `generation`, 불변 `source_snapshot_id` FK, 모델/프롬프트/스키마 버전, 처리 범위, JSON 결과, AI 태그/분류, 토큰·비용, 게시 시각 |
| jobs | `id`, `owner_id`, `item_id`, generation, 사용자 실행 요청 ID·접수 시각, 상태(`cancelled` 포함), 시도 수, `run_after`, `lease_until`, claim token, 현재 시도의 `source_snapshot_id`(입력 확보 전 null), 오류 코드. 모든 AI 작업은 명시적 실행 요청에 연결하고 논리 작업 유일 키 적용 |
| usage_ledger | `owner_id`, 작업/기간/단위, `reserved`, `committed`, `released`, 청구 분량. 최종 차감은 작업별 고유 제약 |
| entitlements | `owner_id`, 검증된 original transaction ID, 상품, 상태, 유효 기간, 마지막 검증 시각 |
| billing_events | 고유 Apple notification/transaction ID, 처리 결과. 중복·역순 수신 대조 |
| deletion_requests | 소유자/항목, 요청·삭제 단계, 외부 공급자 삭제 확인, 재시도 정보 |

삭제 처리·작업 완료·사용량 확정은 같은 논리 항목에 대해 원자적으로 조정한다. 대형 본문은 실제 크기·관리 비용을 보고 object storage로 옮기며, 초기에는 추출 크기 상한과 만료를 둔다. 사용자가 수정한 필드와 AI 제안 필드를 분리한다.

요약 게시 시 item·job·generation·snapshot의 일치를 검사한다. 근거의 키는 `(source_snapshot_id, evidence_id)`이며 항목 ID나 `p3`만으로 원문을 조회하지 않는다. 재시도에서 새 입력을 확보하면 새 snapshot을 만들고 기존 요약의 연결을 바꾸지 않는다. 전문 만료 후에도 게시된 요약의 최소 근거 조각과 snapshot 식별 정보는 요약 삭제까지 보존한다. 영상 bytes를 확보하지 않은 경로에서는 URL·메타데이터 hash를 영상 콘텐츠 hash로 기록하지 않는다. 공급자 요청 ID·입력 방식·응답 상태·사용량 등 실제 제공되는 처리 기록은 [AI 명세](05-ai-and-content.md)의 게시 판정에 사용하며 사실성의 독립 증거로 취급하지 않는다.

items의 요청 ID는 최초 생성 추적용이며 멱등 판정은 별도 요청 원장을 사용한다. 삭제된 결과를 가리키는 옛 요청은 삭제 상태를 반환하고 복원하지 않는다. 동일 URL을 의도적으로 새로 저장할 때는 새로운 요청 ID를 쓴다. 원장에는 원문 payload 대신 hash와 최소 상태만 두고 계정 수명 동안 재전송 차단에 사용한다. 계정 삭제 시 원장도 삭제하며 폐기된 계정 토큰의 요청을 먼저 거부한다.

## 5. API 초안

사용자용 `/v1` 요청은 인증된 사용자를 서버에서 결정한다. 클라이언트가 전달한 `owner_id`는 신뢰하지 않는다. GET/DELETE에도 소유권 검사를 적용한다. `/v1/webhooks/apple`은 사용자 토큰 대신 Apple 서명·환경 검증으로 인증하는 서버 간 수신 경로다.

| 메서드·경로 | 계약 |
| --- | --- |
| `POST /v1/items` | `{client_request_id, url, shared_title?, note?}`. `202` 접수 또는 기존 항목 반환. 새 항목은 `not_requested`, AI 작업·예약·차감 없음 |
| `GET /v1/items?cursor=&q=&type=&state=&category=&summary_status=` | 소유자 범위의 cursor 페이지, 안정적인 정렬. 제목·URL·요약·태그·메모 검색. 조회로 작업 생성 없음 |
| `GET /v1/items/{id}` | 메타데이터·현재 게시 요약·현재 실행 상태·실패 코드·사용 가능한 행동 반환. 진행 상태와 보존된 부분 결과를 구별 |
| `PATCH /v1/items/{id}` | 허용된 사용자 제목·메모·태그·분류·정리 상태만 변경. 버전 충돌 `409` |
| `POST /v1/items/{id}/metadata` | 앱 실행 후 동기화한 항목의 비AI 제목·썸네일·길이 보강. 유효한 캐시 재사용, 실패 시 기본 표시 유지. AI 호출·jobs·예약 없음 |
| `DELETE /v1/items/{id}` | `202` 삭제 접수. 즉시 사용자 목록에서 제외하고 후속 정리 |
| `POST /v1/items/{id}/summary-estimates` | 사용자가 선택한 항목의 지원 여부·길이·차감량·잔여 한도와 만료 있는 estimate token 반환. 영상은 신뢰 가능한 길이 확인 필수. 웹 지원은 본문 추출 전 잠정 판단이며 기사 1건 차감 예정으로 고지. AI 호출·작업·예약 없음 |
| `POST /v1/items/{id}/summary-jobs` | `{client_request_id, expected_generation, estimate_token}` 최초 실행/허용된 실패·부분 결과 재시도/조건 회복 후 미완료 항목의 명시적 새 실행. 사용자가 확인한 항목·비용·현재 조건을 검사한 후 `202` 작업·예약. 만료/변경 시 `409`, 새 확인 필요. 정상 `ready`에 새 실행 ID를 보내면 `409 ALREADY_SUMMARIZED`, 추가 예약 없음. 옛 취소 요청 ID는 기존 `cancelled` 반환 |
| `PUT /v1/consents/ai` | 실제 고지 버전 동의/철회, revision 증가. 대기 중지와 실행 중 결과 폐기 규칙 적용 |
| `GET /v1/usage` | 서버 기준 단위별 limit/reserved/used/remaining/reset_at |
| `POST /v1/billing/transactions` | 서명 거래 확인·계정 귀속. receipt payload만 믿고 권한 부여하지 않음 |
| `GET /v1/entitlement` | 검증된 상품·상태·만료 시각 |
| `POST /v1/exports` | 내보내기 생성, 짧은 유효기간의 본인 전용 다운로드 |
| `DELETE /v1/account` | 재인증 후 계정·자료 삭제 접수, 세션 폐기 |
| `POST /v1/webhooks/apple` | Apple 서명·환경 검증, 중복 이벤트 무해화, 현재 거래 상태 대조 |

공통 오류는 `{code, message, retryable, request_id}`. HTTP 인증/입력/소유권 오류와, 정상 저장된 항목의 콘텐츠 요약 실패를 구분한다. 입력 오류 `400`, 인증 `401`, 존재하지 않거나 소유권 없는 항목 `404`, 조건/동의/버전 충돌 `409`, 한도/속도 `429`, 일시 서버 장애 `503`. POST 저장은 AI 한도 때문에 실패시키지 않고 신규 항목에 `not_requested`를 반환한다. 이미 접수한 실행 요청 ID는 estimate 만료와 무관하게 기존 작업을 반환하고 재예약하지 않는다.

## 6. worker와 비용 통제

- `FOR UPDATE SKIP LOCKED` 등으로 짧은 트랜잭션에서 작업을 claim하고 즉시 commit한다. 네트워크·AI 호출 중 DB 잠금을 유지하지 않는다.
- lease 만료로 작업은 재실행될 수 있다. claim token·generation·동의 버전을 완료 시 재검사해 오래된 worker가 결과를 게시하지 못하게 한다.
- 예약 한도는 원자적으로 확보한다. 성공 결과 게시와 최종 차감을 하나의 트랜잭션으로 처리하고 실패·부분 결과는 예약을 반환한다. 예약은 당시 기간 ID·무료/체험/유료 잔액 종류에 귀속한다. 기간이 바뀐 뒤 반환해도 새 기간의 한도를 늘리지 않는다.
- 동의 변경마다 revision을 올린다. 실행 중 철회는 가능한 공급자 취소를 시도하고 늦은 결과를 게시하지 않으며 예약을 반환한다. 재동의해도 옛 revision 작업은 되살리지 않고 새 요청으로만 처리한다. 이미 발생한 공급자 비용은 내부 비용에 남긴다.
- 항목/계정 삭제와 동의 철회에 따른 작업 무효화는 `cancelled`로 종결하며 게시 차단·예약 반환을 원자적으로 기록한다. 공급자 취소 API의 존재나 성공에 의존하지 않는다. 늦게 돌아온 응답은 폐기하며 이미 반환한 예약을 다시 반환하지 않는다.
- 외부 API가 처리했지만 응답이 유실될 수 있으므로 공급자 실제 청구를 exactly-once라고 약속하지 않는다.
- 재시도는 초기 2회 이내 제안, 429/일시 장애에 지수 backoff·jitter 적용. 인증·접근 권한 실패를 반복 호출하지 않는다.
- 사용자별 동시 AI 작업 1개부터 시작하고 전체 worker 동시성·월 비용 상한을 설정한다. 상한은 요약 일시 정지로 동작하며 링크 저장을 유지한다.
- 초기 결과 조회는 앱이 활성 상태일 때 제한된 polling과 화면 복귀 갱신으로 구현한다. WebSocket·완료 푸시는 후속이다.

FastAPI 요청·응답은 Pydantic 모델로 검증하고 외부 I/O는 비동기로 처리한다. 영속 요약 작업을 API 프로세스의 `BackgroundTasks`만으로 관리하지 않는다. DB 큐의 잠금은 claim에만 사용한다. [FastAPI Background Tasks](https://fastapi.tiangolo.com/tutorial/background-tasks/), [PostgreSQL locking clause](https://www.postgresql.org/docs/current/sql-select.html)

초기 인덱스는 활성 items의 `(owner_id, created_at, id)`, 콘텐츠 고유 키, 실행 대기 jobs의 `(run_after, id)`, 요청/사용량 고유 키에 둔다. 검색은 소유자 범위에서 단순 부분 검색으로 시작하고 실제 데이터의 실행 계획과 한국어 결과를 보고 개선한다. 조회 제목의 검색은 같은 소유자의 유효한 metadata_cache를 포함하되 이를 장기 검색 인덱스에 복제하지 않는다. 캐시 만료·오프라인에서는 공유/사용자 제목·URL·보관한 요약 등의 검색을 제공한다. DB/SDK 버전·연결 풀 한도는 선택 호스팅의 제약에 맞춰 고정한다.

## 7. 보안·데이터 수명

외부 URL fetch는 HTTP(S)만 허용하고 localhost·사설·링크 로컬·metadata 주소·IPv6 우회·자격증명 포함 URL을 차단한다. DNS 결과와 연결 IP, 매 리다이렉트를 검증하고 egress 제한을 함께 사용한다. 초기 제안은 리다이렉트 5회, 본문 5MB, 요청 15초 제한이다. 외부 HTML을 실행하지 않고 앱에서는 정제한 텍스트만 렌더링한다. 근거: [OWASP SSRF Prevention](https://cheatsheetseries.owasp.org/cheatsheets/Server_Side_Request_Forgery_Prevention_Cheat_Sheet.html).

비AI 메타데이터 조회에도 같은 URL·리다이렉트 제한을 적용한다. 썸네일은 검증된 HTTP(S) 이미지 주소만 사용하고 이미지 로더에서 형식·크기 제한을 적용한다(초기 1MB 제안). 임의 HTML·SVG 스크립트를 실행하지 않으며 실패하면 기본 아이콘을 표시한다. 메타데이터를 가져온 사실은 본문·영상 요약 지원의 증거가 아니다.

API 키·서비스 자격증명은 서버 secret에만 둔다. 사용자 토큰은 Keychain에 보관하고 필요 시 공유 access group을 검토한다. TLS, 저장 시 암호화, 최소 DB 권한, 로그 마스킹을 적용한다. 본문·자막·URL query·검색어·AI 원문 요청은 기본 로그에 남기지 않는다. 로그는 request ID, 오류 종류, 토큰·비용·지연 중심으로 구성한다.

아래 기간은 **초기 제안**이며 공급자·실제 고지 확정 전 운영 약속으로 사용하지 않는다.

| 데이터 | 보존 제안 | 삭제/동의 처리 |
| --- | --- | --- |
| 저장 링크·사용자 메모·요약 | 계정 유지 중 사용자 선택 | 삭제 요청 시 즉시 접근 차단, 활성 저장소 7일 내 정리 목표 |
| YouTube API 기본 정보 | 서버에서 29일 캐시 후 삭제하는 안 | 미접속 계정도 일일 정리. 사용자 입력과 분리하고 앱은 메모리 표시만 수행 |
| 웹 추출 전문 | 처리 후 최대 24시간 | 재시도 시 원문 재확보. 최소 근거 조각과 불변 snapshot 연결은 해당 요약 삭제까지 보존 |
| 영상 원본 | 서버에 저장하지 않음 | 공식 URL 입력 경로 검증 기준 |
| 운영 로그 | 14일 | 내용·식별 가능 URL 제외 |
| 제품 분석 원시 이벤트 | 30일 | 사용자 삭제 시 연결 가능한 이벤트 정리 |
| 백업 | 최대 30일 회전 | 복구 시 삭제 원장 재적용, 삭제 자료가 사용자에게 돌아오지 않게 함 |
| 공급자 보관 | 계약·계정 설정별 기록 | 앱 DB 삭제가 공급자 즉시 삭제를 의미하지 않음. 가능한 삭제 API와 한계 고지 |
| 결제·법정 보존 자료 | 해당 요건 확인 후 별도 확정 | 서비스 콘텐츠와 분리, 목적·접근 제한 |

한국 출시용 개인정보 문서는 운영 주체·문의처, 수집 항목·목적·보유 기간, 위탁/제3자 제공 구분, 국외 처리 내용·적용 근거, 권리 행사·삭제 절차를 실제 서비스 기준으로 작성해야 한다. 이 개발 명세를 완성된 개인정보 처리방침으로 게시하지 않는다. 공급자 선택과 연령 범위가 정해진 뒤 [공식 안내](08-research-and-constraints.md)에 따라 적용 사항을 검토한다.

## 8. 운영과 배포

개발/스테이징/운영의 DB·키·결제 환경을 분리한다. migration은 되돌리기 또는 복구 방안을 준비한다. 배포 전 API/worker 호환성, 작업 적체, 공급자 오류율, 사용자별 원가를 확인한다. 영상 공급자 장애 때 기능 플래그로 새 영상 요약을 멈추고 저장·기존 결과 열람을 유지한다. 별도 관리 웹앱 대신 초기에는 필요한 운영 명령과 지표만 만든다.

최소 iOS, Xcode/SDK, 인증·배포 사업자는 구현 착수 시 고정하고 [결정 기록](09-decisions.md)에 남긴다. 실제 검증은 [QA·개발 순서](07-validation-and-roadmap.md)를 따른다.
