# 조사 근거와 구현 제약

확인일: 2026-09-14. 공식 문서에서 확인한 사실과 이 프로젝트에 대한 설계 제안을 구분한다. 정책·가격·SDK 조건은 구현 및 제출 시 다시 확인한다.

## YouTube

| 확인한 사실 | 제품·개발에 미치는 영향 | 공식 근거 |
| --- | --- | --- |
| `captions.download`는 영상 편집 권한을 요구한다. | 공개 영상이라는 이유만으로 공식 API에서 자막을 받을 수 있다고 가정하지 않는다. | [Captions: download](https://developers.google.com/youtube/v3/docs/captions/download) |
| `playlistItems.list`는 Watch Later 목록 조회를 지원하지 않는다. | iPhone 공유로 개별 링크를 받는 것과 기존 ‘나중에 볼 동영상’ 자동 가져오기는 별도 기능이다. | [PlaylistItems: list](https://developers.google.com/youtube/v3/docs/playlistItems/list) |
| 공개 영상의 `videos.list`에서 `snippet` 제목·썸네일, `contentDetails` 길이를 조회할 수 있으며 호출당 1 unit 쿼터를 사용한다. | 앱 실행 후 비AI 기본 정보 보강 후보. 서버 API key와 실제 프로젝트 쿼터를 관리하고 무제한 조회로 가정하지 않는다. | [Videos: list](https://developers.google.com/youtube/v3/docs/videos/list), [영상 속성](https://developers.google.com/youtube/v3/docs/videos), [API 호출 인증](https://developers.google.com/youtube/v3/docs#calling-the-api) |
| Non-Authorized API Data는 제한적으로 임시 저장할 수 있으며 30일을 넘기기 전에 갱신하거나 삭제해야 한다. | 사용자 입력과 API 필드를 분리한다. 장기 미접속 계정에도 적용할 서버 만료 처리와 로컬 캐시 정책이 필요하다. | [Developer Policies — III.E.4](https://developers.google.com/youtube/terms/developer-policies#refreshing-storing-and-displaying-api-data) |
| YouTube API 개발자 정책에는 무단 시청각 콘텐츠 다운로드, 스크래핑, 문서화되지 않은 API 사용에 대한 제한이 있다. | 비공식 자막 API나 음성 추출을 기본 구현으로 확정하지 않는다. 외부 공급자의 획득 방식과 이용 권한도 검증한다. | [Developer Policies — III.D.7, III.E.1, III.E.6](https://developers.google.com/youtube/terms/developer-policies) |

다음은 **설계 제안**이다.

- 영상 링크 저장 성공과 영상 요약 가능 여부를 각각 표시한다.
- 제목·설명·썸네일만 있는 경우 이를 영상 전체의 요약으로 표시하지 않는다.
- 허용된 자막·본문 또는 공식 영상 입력 경로에서 실제 콘텐츠를 처리하지 못하면 ‘요약할 내용을 가져오지 못했어요’와 원문 열기를 제공한다. 자막을 보유하지 않았다는 이유만으로 검증된 영상 직접 입력 경로까지 실패로 판정하지 않는다.
- 선택한 영상의 AI 요약이 첫 출시의 필수 기능이므로, 콘텐츠 획득 경로 검증을 개발 일정 앞에 둔다. 다른 앱이 제공한다는 사실만으로 같은 방식의 이용 권한이나 안정성이 입증되지는 않는다.

## 공식 영상 입력 대안

Gemini API는 공개 YouTube URL을 영상 입력으로 받는 기능을 안내한다. 현재 해당 기능은 preview이며 가격·제한 변경 가능성이 명시되어 있다. 이는 YouTube Data API에서 임의 영상 자막을 내려받는 경로와 다르다. [Gemini Video understanding](https://ai.google.dev/gemini-api/docs/video-understanding#pass-youtube-urls)

이 프로젝트에서는 [AI·콘텐츠 명세](05-ai-and-content.md)의 G0 후보로 삼았다. 실제 접근·한국어 품질·청구·사용 조건 검증 완료로 해석하지 않는다. 모델의 일반 유료 단가를 이용한 [원가 계산](06-monetization.md)도 preview의 실제 청구 결과와 구분한다.

## iPhone 공유와 백그라운드 처리

| 확인한 사실 | 제품·개발에 미치는 영향 | 공식 근거 |
| --- | --- | --- |
| Share Extension은 호스트 앱의 공유 UI에서 선택하는 별도 확장이다. | 공유 메뉴의 최상단 노출을 보장하지 않는다. 활성화 안내와 실제 앱별 확인이 필요하다. | [Extension Guide](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/) |
| 확장의 활성화 조건은 URL·텍스트·웹페이지 등으로 선언한다. | URL을 받았다고 본문이나 자막까지 받은 것으로 간주하지 않는다. | [Extension activation keys](https://developer.apple.com/library/archive/documentation/General/Reference/InfoPlistKeyReference/Articles/AppExtensionKeys.html) |
| 확장은 실행·메모리 제약을 받고 종료될 수 있다. | 긴 콘텐츠 추출과 AI 처리를 확장 안에서 완료하도록 설계하지 않는다. 고정 실행 시간·메모리 한도를 보장하지 않는다. | [Extension performance](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/ExtensionCreation.html) |
| App Groups로 본 앱과 확장이 저장소를 공유할 수 있다. | 저장 완료는 공유 저장소의 영속 기록 성공을 기준으로 판단한다. | [Configuring App Groups](https://developer.apple.com/documentation/xcode/configuring-app-groups) |
| 확장의 background URLSession에는 공유 컨테이너와 구분되는 세션 식별자가 필요하다. | 후속 기능으로 확장 전송을 도입할 때 적용할 조건. 현재 MVP 추천은 본 앱 실행 후 동기화다. | [Background networking in extensions](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/ExtensionScenarios.html) |
| 종료 이후에도 이어질 background upload는 파일 기반이어야 한다. 사용자 강제 종료는 background 전송을 취소할 수 있다. | 후속 백그라운드 전송의 제약이며 MVP 요구가 아니다. 기기 저장과 서버 접수 구분은 유지한다. | [Background transfers](https://developer.apple.com/documentation/foundation/downloading-files-in-the-background), [Background configuration](https://developer.apple.com/documentation/foundation/urlsessionconfiguration/background(withidentifier:)) |
| `UNCalendarNotificationTrigger`는 달력 조건에 따른 반복 로컬 알림을 지원하며 예약한 알림은 앱이 실행되지 않아도 OS가 전달한다. | 요일·시각을 지정한 주간 알림을 추천한다. 고정 문구를 사용하고 미실행 상태의 최신 미확인 개수를 보장하지 않는다. | [Calendar trigger](https://developer.apple.com/documentation/usernotifications/uncalendarnotificationtrigger), [Local notifications](https://developer.apple.com/library/archive/documentation/NetworkingInternet/Conceptual/RemoteNotificationsPG/SchedulingandHandlingLocalNotifications.html) |

**설계 제안**: `공유 입력 검증 → 로컬 저장 commit → 저장 확인` 후 `본 앱 실행 → 로컬 반영·허용된 계정 동기화·비AI 기본 정보 보강`을 수행한다. AI는 `링크 선택 → 명시적 요약 실행 → 요청 접수 → 콘텐츠 확보 → 요약 생성`에서 시작한다. 로컬 기록을 마치기 전에 저장 성공을 표시하지 않으며 앱 실행 전의 클라우드 백업을 약속하지 않는다. 저장·앱 실행만으로 AI 작업을 시작하지 않고, 요약 처리 시간은 실행 요청 접수부터 측정한다. 실제 사용 SDK와 지원 iOS에서 검증하며, 일부 근거는 Apple의 보관된 확장 가이드다.

## Flutter에서의 iOS 공유 구현

Flutter 공식 문서는 Xcode에서 Share Extension 타깃을 추가하고 본 앱과 같은 App Group의 파일·저장소를 사용하는 방법을 안내한다. 본 앱이 실행되지 않은 동안 확장이 동작할 수 있으며, 서로 직접 통신한다고 가정하지 않는다. 공유 확장 안에서 Flutter 화면을 띄우는 방식도 지원하지만 이 앱은 URL 저장만 필요하므로 작은 Swift 확장을 사용한다. [Flutter iOS app extensions](https://docs.flutter.dev/platform-integration/ios/app-extensions)

**채택한 구성:** Flutter + Dart로 본 앱을 작성하고 Swift 확장이 기기 outbox에 저장한 링크를 앱 시작·복귀 시 가져온다. Flutter와 본 앱 Swift 브리지 사이에는 MethodChannel을 사용하고, 확장과 본 앱 사이에는 App Group의 영속 파일을 사용한다. Flutter의 플랫폼 코드 연동은 공식 지원 기능이며 Xcode의 서명·권한 설정과 실기기 검증은 계속 필요하다. [Flutter platform channels](https://docs.flutter.dev/platform-integration/platform-channels)

이 확인은 구현 경로가 제공된다는 뜻이며 우리 앱의 저장 유실·중복 방지·실제 공유 동작이 이미 검증됐다는 뜻은 아니다. 세부 계약은 [개발 명세](04-technical-spec.md), 구현 확인은 [G1 및 QA](07-validation-and-roadmap.md)를 따른다.

## App Store와 데이터 처리

- 앱 내 디지털 기능 과금에는 원칙적으로 IAP를 사용한다. 외부 결제의 예외는 출시 storefront와 entitlement에 따라 별도 확인한다.
- 개인 데이터를 제3자 AI에 공유할 때 전송 대상과 이용을 알리고 명시적 사전 허락을 받는다.
- 계정 생성 기능이 있으면 앱 안에 계정 삭제를 제공한다. 유의미한 계정 기능이 없다면 로그인 강제를 피한다.
- 별도 IAP로 구매하는 크레딧의 비만료 요건과 구독의 월간 서비스 한도를 혼동하지 않는다.

근거: [App Review Guidelines — 3.1, 5.1, 5.2](https://developer.apple.com/app-store/review/guidelines/), [Offering account deletion](https://developer.apple.com/support/offering-account-deletion-in-your-app).

**설계 제안**: 유료 AI를 제공할 경우 검증된 거래와 서버의 사용량 원장을 기준으로 권한을 부여하고, 갱신·환불·해지 상태를 반영한다. 계정 삭제와 구독 취소는 서로 다른 절차임을 화면에서 설명한다. 구현 참고: [StoreKit](https://developer.apple.com/documentation/storekit/in-app-purchase), [App Store Server Notifications](https://developer.apple.com/documentation/appstoreservernotifications/receiving-app-store-server-notifications).

## 한국 서비스 개인정보 문서

개인정보 국외 이전은 제공뿐 아니라 처리위탁·보관도 검토 대상이다. 적용 근거, 공개 사항, 보호조치를 실제 공급자와 데이터 흐름에 맞게 확인한다. 앱의 AI 사용 동의 한 번으로 모든 법적 요건을 충족한다고 단정하지 않는다. [개인정보보호위원회 국외 이전 안내](https://m.pipc.go.kr/np/default/page.do?mCode=D060040000)

처리방침은 실제 사업자·수집 항목·보존·권리 행사 절차가 정해진 뒤 최신 작성지침으로 작성한다. [개인정보보호위원회 2026 개정 지침 안내](https://pipc.go.kr/np/cop/bbs/selectBoardArticle.do?bbsId=BS074&mCode=C020010000&nttId=12030)

## A6 검토: 필수 성인 확인 체크박스

검토일: 2026-09-14. 사용자는 성인 대상 운영과 약관 동의 화면의 필수 성인 확인을 선택했다. **체크박스는 연령 조건 고지·자기 확인 수단으로 제안할 수 있으나, 이것만으로 한국 법률과 Gemini 약관을 모두 충족한다고 결론 내릴 근거는 확인되지 않았다.** 아래는 공식 문서에 근거한 검토이며 이 앱의 실제 가입·운영 방식에 대한 개별 법률의견은 아니다.

| 쟁점 | 확인한 내용 | 이 앱에 대한 판단·제안 |
| --- | --- | --- |
| 국내 성년 기준 | 민법 제4조는 19세를 성년 기준으로 정한다. | 한국 출시에서 ‘성인입니다’ 대신 `[필수] 만 19세 이상입니다`를 추천. Gemini의 18세 기준과 혼동하지 않음. [민법 제4조](https://law.go.kr/lsLawLinkInfo.do?chrClsCd=010202&lsJoLnkSeq=900257503) |
| Gemini 계약 조건 | API 이용자의 18세 이상 조건과 별개로, 18세 미만을 대상으로 하거나 이들이 접근할 가능성이 있는 API Client에서의 사용을 제한한다. | 공개 약관에 체크박스만으로 충족된다는 예외는 없음. 자기 신고를 받았다는 사실만으로 이 앱이 조건을 충족한다고 추론하지 않음. [Gemini Age Requirements](https://ai.google.dev/gemini-api/terms) |
| 개인정보 동의 | 개인정보 보호법 제22조는 개인정보 처리 동의를 받을 때 사항을 명확히 구분하도록 하고, 열거된 경우 각각 동의받도록 정한다. | 연령 확인을 이용약관·개인정보·AI 전송의 모든 동의를 대신하는 항목으로 만들지 않음. 실제 동의가 필요한 처리와 고지·다른 적법 근거로 처리하는 사항을 먼저 구분. [개인정보 보호법 제22조](https://law.go.kr/lsLinkCommonInfo.do?lsJoLnkSeq=1022694673) |

추천 화면은 성인 확인을 기본 미선택으로 따로 표시하고, 선택 시각·문구 버전·확인 방식이 `self_declaration`임을 필요한 범위에서 기록하는 방식이다. `age_verified=true`처럼 실제 연령을 검증했다고 기록하지 않는다. 생년월일 입력도 자기 신고라는 한계가 있으며, 추가 개인정보 수집을 자동으로 해결책으로 채택하지 않는다.

성인 미확인 상태에서 클라우드 동기화·AI 실행을 차단하는 안을 검토한다. 그러나 최초 실행 전 공유의 로컬 임시 저장, 게스트 이용, 앱 소개·마케팅과 실제 미성년자 접근 가능성까지 함께 검토해야 한다. AI 버튼에만 체크를 붙이면 앱 전체에 관한 공급자 조건까지 충족된다고 단정하지 않는다.

**출시 전 남은 판단:** 최종 화면·이용약관·게스트 흐름으로 Google의 적용 조건을 확인하고 국내 법률 검토를 받는다. 필요한 연령 확인 수준을 확정할 수 없거나 체크박스만으로 조건을 충족하지 못하면 확인 수단 또는 공급자 경로를 재검토한다. 일반 링크 정리 앱에 휴대전화 본인인증이 일률적으로 의무라고 주장하는 것도, 체크박스만으로 모든 법적 책임이 해소된다고 주장하는 것도 이 검토의 결론이 아니다. 현재 확정한 것은 성인 대상·필수 확인 방향이며 공급자 채택 완료가 아니다.

## Gemini API 약관 검토 (2026-10-02)

대상: [Gemini API Additional Terms](https://ai.google.dev/gemini-api/terms)(최종 수정 2026-03-23), [Generative AI Prohibited Use Policy](https://policies.google.com/terms/generative-ai/use-policy), [제공 지역](https://ai.google.dev/gemini-api/docs/available-regions). 개별 법률의견이 아닌 개발용 검토다.

| 항목 | 약관·법령 내용 | 이 앱에 대한 판단 |
| --- | --- | --- |
| 공급자 이름 표시 | 약관에 Gemini·Google 이름을 최종 사용자에게 표시하라는 의무는 없다. 생성물 사용 시 관련 법이 요구하는 표시는 지켜야 한다. | 화면에 Gemini를 표기할 의무는 없다. **AI 사용 사실 자체는 알려야 한다**(아래 AI 기본법, 금지 정책). |
| AI 생성 사실 | 금지 정책: 속일 목적으로 생성물을 사람이 만든 것처럼 표시하는 행위 금지. AI 기본법 제31조 ②: 생성형 AI를 이용한 서비스의 결과물이 생성형 AI로 생성됐다는 사실 표시. 2026-01-22 시행, 1년 이상 계도기간에 과태료 부과 유예. | 기존 설계(‘AI 요약’ 표시, ‘영상 입력 기반 AI 요약’ 고지)로 대응. 사전 고지 범위(제31조 ①)는 원문으로 다시 확인. [AI 기본법](https://www.law.go.kr/LSW/lsLinkCommonInfo.do?chrClsCd=010202&lsJoLnkSeq=1031810729) |
| 연령 | 이용자(개발자) 18세 이상. 18세 미만을 대상으로 하거나 **18세 미만이 접근할 가능성이 높은** 앱에서 사용 금지. 확인 방법 기준은 약관에 없다. | 가장 큰 제약. 최종 사용자가 Gemini 사용을 아는지와 무관하게 앱 전체의 이용 대상이 기준이다. 성인 대상 설계(D14 방향)를 유지하고 App Store 연령 등급을 18+로 설정하는 안을 추천. 체크박스만으로 충족되는지는 여전히 미확인(A6). |
| 무료 vs 유료 | 무료: 입력·응답이 Google 제품 개선에 쓰이고 사람이 검토할 수 있으며, **개인정보·민감정보 제출 금지**. 유료(활성 Cloud Billing 연결 프로젝트): 개선에 쓰지 않고 남용 감지 목적으로 제한 기간 로그. EEA·스위스·영국 사용자에게는 유료만 허용. | 출시 운영은 **유료 등급 필수**로 본다. 사용자가 저장한 링크와 계정의 결합은 개인정보가 될 수 있다. 무료 등급은 공개 영상 G0 시험에만 사용. Interactions는 `store=false` 유지. |
| 제공 지역 | 제공 지역에서만 접근·API Client 제공. | 한국 포함. 첫 출시 범위(한국)에 문제 없음. |
| 개인정보 | 약관은 처리방침 작성을 직접 요구하지 않지만 데이터 처리는 관련 법을 따른다. | 개인정보 국외 이전·처리위탁 해당 여부를 판단해 처리방침에 수탁자(Google)·국가·항목을 적는다. 이 경우 이용자는 처리방침에서 Google 사용을 알 수 있다. 숨기는 설계로 가지 않는다. |
| 콘텐츠 권리 | 제출 콘텐츠와 생성 응답에 대한 권리·라이선스 조항이 있고 YouTube 콘텐츠에 대한 별도 조항은 없다. | 우리 서버는 영상을 내려받지 않는다. 요약은 짧은 2차 정리로 두고 원문 링크를 함께 제공. 자막·전문 재현은 하지 않는다. |
| 기타 | 경쟁 모델 개발 금지, 안전장치 우회 금지. | 해당 없음. |

**결론:** 한국 출시와 일반 링크 요약 용도에 약관상 막히는 조항은 확인되지 않았다. 조건은 (1) 유료 등급 운영, (2) 성인 대상 앱으로 설계·등급 설정, (3) AI 생성 사실 표시와 처리방침의 국외 이전 고지다. 18세 미만 접근 가능성 조항의 충족 기준은 Google이 정하지 않았으므로 출시 전 법률 검토 대상으로 남긴다.

## 확인 수준

- **확인 사실**: 이 문서에 연결한 공식 자료가 직접 뒷받침하는 내용.
- **설계 제안**: 이 앱의 개발자가 검토할 제품·기술 판단. 플랫폼의 의무 조건과 구분한다.
- **미정**: 사용자 답변 또는 실제 기기·콘텐츠·공급자 검증이 필요한 결정. 완료된 것으로 취급하지 않는다.

이 문서는 제품 개발을 위한 조사 기록이며 최종 서비스 약관이나 개인정보 처리방침이 아니다.
