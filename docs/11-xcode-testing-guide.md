# Xcode로 담고봄 테스트하기

작성일: 2026-09-15 · 대상: iOS 개발을 처음 하는 개발자

**Xcode를 설치하고 서명·기기 연결을 마치면 Mac의 iPhone 시뮬레이터와 실제 iPhone에서 테스트할 수 있다.** 현재 프로젝트는 Flutter 본 앱과 Swift 공유 확장을 포함한다. Xcode에서 처음 빌드할 때 네이티브 코드나 플러그인 호환성 문제를 발견할 수 있으므로, 설치만으로 검증이 끝난 것은 아니다.

이 가이드는 현재 프로젝트 파일과 Apple·Flutter 공식 문서를 대조해 작성했다. 가이드 작성 시점에는 이 Mac에 Xcode가 없어 아래 빌드·기기 실행 절차를 실제로 수행하지 않았다. 2026-10-02에 Xcode 27.0으로 5절의 시뮬레이터 빌드·실행·Safari 공유 저장을 수행해 통과했다. 6절 이후 실기기 절차는 아직 수행하지 않았다. 이미 완료한 웹·Dart 검사는 [초안 테스트 문서](10-prototype.md)에 있다.

## 1. 준비물과 무료 계정 범위

| 준비물 | 용도 |
| --- | --- |
| Mac과 정식 Xcode | iOS 앱 빌드, 시뮬레이터 실행 |
| Apple 계정 | 실제 iPhone에 설치할 앱 서명 |
| iPhone과 데이터 연결이 가능한 케이블 | 첫 기기 연결과 공유·알림 실기기 검사 |
| 인터넷 | Xcode 구성 요소·Flutter iOS 파일·패키지 다운로드, 서명 준비 |

**처음부터 유료 Apple Developer Program에 가입할 필요는 없다.** 무료 Personal Team으로 개인 기기 테스트가 가능하고, Apple의 현재 iOS 기능 지원표에는 App Groups도 무료 Apple Developer 열에 지원으로 표시되어 있다. App Groups는 담고봄 본 앱과 공유 확장이 같은 저장 공간을 쓰는 기능이다. [Apple 계정 안내](https://developer.apple.com/help/account/basics/about-your-developer-account), [iOS 기능 지원표](https://developer.apple.com/help/account/reference/supported-capabilities-ios/)

무료 서명의 provisioning profile은 7일 후 만료되어 다시 빌드·설치해야 한다. App Store·TestFlight 배포는 유료 프로그램 영역이다. 공유 확장의 서명이 실패하면 오류 메시지에서 먼저 팀·식별자·App Group 설정을 확인한다. [Apple 계정 안내](https://developer.apple.com/help/account/basics/about-your-developer-account)

## 2. Xcode 설치와 iOS 구성 요소 준비

1. Mac App Store에서 이 Mac과 테스트할 iPhone의 iOS를 지원하는 정식 Xcode를 설치한다.
2. Xcode를 처음 실행하고 추가 구성 요소 설치와 라이선스 절차를 완료한다.
3. Xcode → Settings → Components에서 iOS 플랫폼과 테스트할 iOS 시뮬레이터 런타임을 준비한다. 버전에 따라 메뉴 이름이 Platforms일 수 있다.
4. 터미널에서 아래 명령을 실행한다.

~~~bash
sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -runFirstLaunch

# 라이선스 동의가 아직 필요할 때: 내용을 확인하고 안내에 따라 동의
sudo xcodebuild -license

# iOS 플랫폼·시뮬레이터를 UI에서 설치하지 않았다면
xcodebuild -downloadPlatform iOS

# 설치 확인
xcode-select -p
xcodebuild -version
~~~

xcode-select의 결과가 /Applications/Xcode.app/Contents/Developer여야 한다. /Library/Developer/CommandLineTools라면 전체 Xcode를 가리키지 않는 상태다. Xcode를 다른 위치에 설치했다면 명령의 경로를 그 위치로 바꾼다. [Flutter iOS 환경 설정](https://docs.flutter.dev/platform-integration/ios/setup)

Xcode 27 계열 문서에서는 시뮬레이터 관리 도구를 **Device Hub**, 이전 버전에서는 **Simulator**라고 부른다. Xcode → Open Developer Tool에서 설치된 버전의 도구를 선택하면 된다. [Apple 기기 실행 안내](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices)

## 3. Flutter 프로젝트 준비하고 Xcode 열기

아래 명령은 프로젝트 최상위에서 실행한다.

~~~bash
cd /Users/baehyeonuk/Desktop/2026MAC/Code/damgobom

./scripts/flutterw doctor -v
./scripts/flutterw precache --ios
./scripts/flutterw pub get

# 시뮬레이터용 Flutter/Xcode 설정 파일 준비
./scripts/flutterw build ios --config-only --simulator --debug

open app/ios/Runner.xcworkspace
~~~

**Runner.xcworkspace를 연다.** 새 Xcode 프로젝트나 Share Extension을 다시 만들 필요는 없다. 기존 프로젝트에 이미 연결되어 있다.

config-only는 생성 설정을 준비하는 명령이다. 이것이 성공했다고 앱 컴파일과 실행까지 통과한 것은 아니다. Flutter와 Swift Package Manager가 생성한 파일이 준비된 뒤 Xcode에서 패키지 확인이 끝날 때까지 기다린다. [Flutter 확장 설정](https://docs.flutter.dev/platform-integration/ios/app-extensions), [Flutter Swift Package Manager](https://docs.flutter.dev/packages-and-plugins/swift-package-manager/for-app-developers)

현재 SDK는 Flutter 3.47.4 / Dart 3.13.3이며 프로젝트 내부 .tools/flutter에 설치되어 있다. ./scripts/flutterw가 이 SDK와 패키지 캐시를 선택한다. Flutter 설치를 다시 하거나 전역 SDK를 따로 설치할 필요는 없다.

이 프로젝트는 SPM을 사용한다. CocoaPods 경고만 보고 바로 프로젝트 설정을 바꾸지 말고, 실제 빌드에서 플러그인이 CocoaPods를 요구하는지 확인한다. SwiftPM 미지원 의존성에는 Flutter가 CocoaPods를 사용할 수 있다. [Flutter Swift Package Manager](https://docs.flutter.dev/packages-and-plugins/swift-package-manager/for-app-developers)

## 4. Xcode에서 볼 이름

| 이름 | 의미 |
| --- | --- |
| PROJECT → Runner | 두 타깃이 함께 사용하는 프로젝트 설정 |
| TARGETS → Runner | 보관함·검색·요약 상세를 보여 주는 본 앱 |
| TARGETS → ShareExtension | Safari·YouTube의 공유 메뉴에서 링크를 받는 작은 확장 |
| Scheme → Runner | 앱과 연결된 확장을 빌드·실행하는 작업 설정 |
| Run Destination | 실행할 시뮬레이터 또는 연결된 iPhone |

왼쪽 탐색기의 최상단 파란 Runner 프로젝트 아이콘을 누르면 PROJECT와 TARGETS를 볼 수 있다. 상단 도구 막대에서는 **Runner scheme**을 선택한다. ShareExtension만 선택하면 본 앱 보관함을 실행하는 흐름과 달라진다.

## 5. 시뮬레이터에서 먼저 화면 확인

1. 상단 scheme을 Runner로 선택한다.
2. 실행 기기에서 설치된 iPhone 시뮬레이터를 선택한다. Any iOS Device처럼 구체적 기기가 아닌 항목은 선택하지 않는다.
3. Product → Scheme → Edit Scheme → Run → Info에서 Build Configuration이 **Debug**인지 확인한다.
4. ▶ Run 또는 **Command+R**을 누른다.
5. 빌드가 끝나면 담고봄을 조작한다.

시뮬레이터 실행은 실제 iPhone용 서명과 구분된다. 시뮬레이터에서는 UI·저장·Safari 공유를 먼저 검사하고, YouTube 앱의 실제 공유 입력과 알림·기기 생명주기는 iPhone에서 확인한다. [Apple 기기 실행 안내](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices)

첫 확인은 다음 세 가지면 된다.

- 링크를 직접 추가하고 앱을 다시 열어도 남아 있는지 확인한다.
- 샘플 자료를 추가하고 직접 요약을 실행한다.
- 시뮬레이터 Safari에서 웹페이지를 열고 공유 메뉴의 담고봄으로 저장한다. 본 앱을 열어 링크가 들어왔는지 확인한다.

Simulator용 Release 빌드를 시도하지 않는다. 실제 기기에서의 종료·재실행 검사에 사용하는 Release 설정은 아래 절차로 구분한다.

## 6. 실제 iPhone용 서명과 App Groups 설정

### Apple 계정과 팀 선택

1. Xcode → Settings → Apple Accounts에서 Apple 계정을 추가한다. 이전 버전에서는 Accounts로 표시될 수 있다.
2. 왼쪽 프로젝트 아이콘 → TARGETS → Runner → Signing & Capabilities를 연다.
3. Automatically manage signing을 켜고 본인의 **Team**을 선택한다.
4. ShareExtension 타깃에도 **동일한 Team**과 자동 서명을 적용한다.

실제 기기 설치에는 서명과 기기에 맞는 provisioning profile이 필요하며 Xcode 자동 서명을 이용해 준비할 수 있다. [Apple 기기 실행 안내](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices)

### Bundle Identifier 설정

아래는 형식을 설명하기 위한 예다. yourname 부분은 본인만 사용할 고유한 문자열로 바꾼다.

| 타깃 | 현재 개발용 값 | 변경 예 |
| --- | --- | --- |
| Runner | com.example.damgobom | com.yourname.damgobom |
| ShareExtension | com.example.damgobom.ShareExtension | com.yourname.damgobom.ShareExtension |

두 값은 서로 달라야 하며 확장 값은 본 앱 값 뒤에 .ShareExtension을 붙이는 방식으로 맞춘다. Debug·Profile·Release 전체에 변경이 적용되었는지 각 타깃의 Build Settings에서 PRODUCT_BUNDLE_IDENTIFIER를 확인한다.

RunnerTests는 본 앱 실행용 타깃이 아니다. 추후 Xcode 네이티브 테스트를 실행할 때는 이 타깃의 Team과 식별자도 별도로 맞춘다.

### App Group 하나를 두 타깃에 연결

1. **PROJECT → Runner** → Build Settings에서 All을 선택하고 APP_GROUP_IDENTIFIER를 검색한다.
2. 현재 group.com.example.damgobom을 예를 들어 **group.com.yourname.damgobom**으로 바꾼다.
3. Debug·Profile·Release 모두 같은 값인지 확인한다.
4. **TARGETS → Runner** → Signing & Capabilities → App Groups에서 정확히 같은 그룹을 등록·선택한다. 항목이 없다면 + Capability → App Groups를 선택한다.
5. **TARGETS → ShareExtension**에서도 같은 그룹을 선택한다.
6. 옛 group.com.example.damgobom과 새 그룹이 동시에 남아 있지 않은지 확인한다.

Xcode에서 App Group 등록·설정을 할 수 있다. 유료 팀에서 웹의 Certificates, Identifiers & Profiles를 사용하는 경우에는 Account Holder 또는 Admin 권한이 필요하다. [Apple App Group 등록](https://developer.apple.com/help/account/identifiers/register-an-app-group/)

현재 프로젝트는 다음 경로가 **같은 그룹 ID로 해석되는 것**이 필요하다.

| 위치 | 확인할 값 |
| --- | --- |
| 프로젝트 APP_GROUP_IDENTIFIER | 본인이 등록한 group.com.… 값 |
| Runner/Info.plist와 ShareExtension/Info.plist | SharedAppGroup이 위 값으로 해석 |
| Runner/Runner.entitlements와 ShareExtension/ShareExtension.entitlements | com.apple.security.application-groups에 동일 그룹 |

현재 Info.plist와 entitlement는 프로젝트 변수로 연결되어 있다. Xcode가 capability를 수정하면서 entitlement를 실제 문자열로 바꾸더라도 **그 문자열과 APP_GROUP_IDENTIFIER가 같아야 한다**. 어긋나면 앱은 설치되어도 공유 저장이 실패할 수 있다.

**서명 오류를 없애려고 App Groups를 제거하면 공유 저장 검증이 되지 않는다.** 그룹을 유지한 채 Team·등록된 그룹·두 타깃의 값을 맞춘다. 본 앱과 확장이 같은 그룹의 저장 공간을 쓰는 구조는 [Flutter App Groups 안내](https://docs.flutter.dev/platform-integration/ios/app-extensions)에 따른다.

## 7. iPhone 연결과 첫 실행

1. iPhone을 데이터 케이블로 Mac에 연결하고 잠금을 해제한다.
2. iPhone에서 ‘이 컴퓨터를 신뢰하겠습니까?’에 신뢰를 선택한다.
3. Xcode 실행 기기 메뉴 또는 Device Hub에서 연결 상태를 확인한다. 이전 버전에서는 Window → Devices and Simulators를 사용한다.
4. iPhone 설정 → 개인정보 보호 및 보안 → **개발자 모드**를 켜고 재시동·확인 절차를 완료한다. 메뉴가 없다면 Mac 신뢰와 Xcode의 기기 연결 준비부터 마친다.
5. Xcode 상단에서 Runner와 **실제 iPhone 이름**을 선택한 뒤 Command+R을 누른다.

계정·서명·개발자 신뢰 화면이 나타나면 해당 안내를 완료한다. 기기에서 개발자 앱 신뢰가 추가로 필요한 경우 설정 → 일반 → VPN 및 기기 관리에서 본인 개발자 항목을 확인한다. [Flutter iPhone 설정](https://docs.flutter.dev/platform-integration/ios/setup)

터미널로 확인하거나 실행할 수도 있다.

~~~bash
./scripts/flutterw devices
./scripts/flutterw run -d <기기ID>
~~~

첫 실행에서 보관함이 나타나면 링크 추가·검색·메모 수정부터 확인한다. **브라우저 보관함과 iPhone 보관함은 별도 저장 공간**이며 현재 클라우드 동기화는 없다.

## 8. 앱을 종료한 뒤 공유·재실행 테스트

본 앱을 홈 화면에서 다시 열고 Mac 연결 없이 확인하는 시험에는 실제 iPhone용 **Release 빌드**를 사용한다. 공유 확장은 Swift로 작성되어 있으며, 이 절차는 Flutter 본 앱의 종료·재실행까지 함께 확인하기 위한 것이다.

Xcode로 진행하는 순서:

1. 실행 중이면 Stop을 누른다.
2. 터미널에서 기기용 생성 설정을 준비한다.

~~~bash
./scripts/flutterw build ios --config-only --release --no-codesign
~~~

3. Xcode → Product → Scheme → Edit Scheme → Run → Info에서 Build Configuration을 **Release**로 바꾸고 Debug executable을 해제한다.
4. 실행 기기는 실제 iPhone을 선택하고 Command+R로 설치·실행한다.
5. 앱을 실행해 본 뒤 Mac에서 실행을 종료하고 iPhone 홈 화면의 앱 아이콘으로 다시 열어 본다.

위 준비 명령의 no-codesign은 설정 생성에만 적용된다. 실제 Xcode 설치에서는 6절에서 설정한 정상 서명이 필요하다.

동일한 목적의 간단한 터미널 실행:

~~~bash
./scripts/flutterw run --release -d <기기ID>
~~~

시뮬레이터와 Debug 개발로 돌아갈 때는 생성 설정을 다시 Debug로 준비하고 scheme의 Run도 Debug·Debug executable 켜짐으로 되돌린다.

### 기능별 실기기 확인표

| 검사 | 조작 | 기대 결과 |
| --- | --- | --- |
| 웹 공유 | Safari의 웹페이지 → 공유 → 담고봄 → 저장 | 공유 화면에서 기기 저장 완료 |
| 앱 종료 상태 | 담고봄 종료 후 Safari에서 공유 → 담고봄 직접 실행 | 강제 앱 실행 없이 저장되고 실행 후 보관함에 반영 |
| YouTube 공유 | 실제 YouTube 앱의 영상 공유 → 담고봄 | 링크 저장. 자동 요약 없음 |
| 오프라인 저장 | 이미 확보한 URL을 오프라인에서 추가·공유 | 로컬 저장·열람 가능. 원문 페이지 열기는 별도 네트워크 필요 |
| 중복 | 같은 영상을 짧은 URL과 watch URL로 각각 공유 | 기존 항목·메모 유지, 중복 항목 없음 |
| 여러 링크 | URL 둘을 담은 텍스트를 공유 | 저장할 하나를 선택 |
| 유지 | 저장 후 앱 종료·재실행 | 링크·메모·확인 상태 유지 |
| 수정·삭제 | 상세에서 메모 변경, 링크 삭제 후 재실행 | 변경·삭제 유지 |
| 요약 | 샘플 상세 → AI 요약 체험 → 실행 확인 | 선택한 샘플에만 데모 요약. 외부 링크는 실제 AI 미연결 안내 |
| 큰 글씨 | iPhone 텍스트 크기를 키워 보관함·추가·상세 확인 | 버튼과 문구를 읽고 조작할 수 있음 |

공유 목록에 없으면 ‘더 보기’에서 담고봄을 찾아 추가한다. 앱을 지웠다 재설치하면 기기 저장 내용이 사라질 수 있으므로 데이터 유지 검증 중에는 삭제·재설치를 하지 않는다.

### 주간 알림

- 기본 앱 설정은 켜짐이다. 미확인 링크를 남기고 담고봄 설정의 ‘알림 권한 확인하기’에서 허용한다.
- 실제 예약은 **기기 현지 시각 일요일 오후 8시**다. 앱 설정·OS 권한 허용·미확인 링크가 모두 필요하다.
- 그 시각에 앱을 백그라운드 또는 종료 상태로 두고 알림 수신을 확인한다. 알림을 누르면 미확인 보관함으로 이동해야 한다.
- 앱 설정 끄기와 모든 항목 확인 처리가 예약 취소로 이어지는지도 확인한다.
- iPhone의 집중 모드·알림 요약 설정이 표시 시점에 영향을 줄 수 있으므로 시험 시 함께 기록한다.

현재 초안에는 ‘지금 테스트 알림 보내기’ 버튼이 없다. 즉시 수신 검증이 필요하면 별도의 개발용 알림 트리거를 추가해야 한다. 이 가이드 작성에서는 앱 코드나 알림 시각을 변경하지 않았다.

## 9. 막혔을 때 확인할 곳

| 증상 | 우선 확인 |
| --- | --- |
| xcode-select가 CommandLineTools 경로를 표시 | 2절의 전체 Xcode 경로 지정 |
| 실행할 iPhone 시뮬레이터가 없음 | iOS 플랫폼·런타임 설치 후 구체적인 기기 선택 |
| 실기기가 표시되지 않음 | 케이블·잠금 해제·Mac 신뢰·Developer Mode·Xcode의 iOS 지원 여부 |
| Signing requires a development team | Runner와 ShareExtension 양쪽 Team·자동 서명 |
| Bundle Identifier가 이미 사용 중 | 본인 팀의 고유한 앱 ID와 그 하위 확장 ID |
| Profile에 App Groups가 없거나 그룹 등록 실패 | 같은 팀·그룹 ID·두 타깃의 capability 확인, 원래 오류 문구 기록 |
| Generated.xcconfig 또는 FlutterGeneratedPluginSwiftPackage 없음 | 3절의 pub get·config-only를 다시 실행한 뒤 workspace 열기 |
| No such module Flutter / 플러그인 패키지 오류 | workspace·Runner scheme·패키지 해결 상태·3절 준비 과정 |
| 공유 화면에서 저장 실패 | 두 entitlement와 SharedAppGroup, APP_GROUP_IDENTIFIER가 같은지 확인 |
| 공유 저장은 됐는데 목록에 없음 | 본 앱 실행·복귀 후 확인, 설정의 ‘공유한 링크 다시 가져오기’ |
| Debug 설치 후 앱 아이콘으로 재실행이 되지 않음 | 실제 기기의 종료·재실행 검증은 8절 Release 절차로 구분 |
| 알림이 오지 않음 | 앱 설정·OS 권한·미확인 항목·예약 요일/시각 확인 |

빌드 실패 시 **Command+5**로 Issue Navigator를 열고 가장 먼저 나온 오류를 확인한다. 전체 빌드 로그는 **Command+9**의 Report Navigator에서 본다. 로그를 공유할 때는 첫 오류, Xcode 버전, 기기 iOS 버전, 실행 scheme과 Debug/Release를 함께 적으면 원인을 좁히기 쉽다.

현재 Runner scheme의 Command+U는 기본 RunnerTests 타깃을 실행하지만 해당 파일은 빈 예제 테스트다. **앱 기능 검증 결과로 해석하지 않는다.** 구현된 Dart·위젯 검사는 다음 명령으로 실행한다.

~~~bash
./scripts/flutterw analyze
./scripts/flutterw test
~~~

공유·서명·알림은 위 수동 실기기 검사를 별도로 거친다. 결과를 기록할 때는 Xcode/iOS 버전, 기기, Debug/Release, 검사 항목, 기대 결과, 실제 결과, 통과 여부를 남긴다.
