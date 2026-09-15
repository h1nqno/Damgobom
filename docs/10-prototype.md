# 개발 환경 세팅

작성일: 2026-09-14 · 상태: **기본 세팅 완료, 기능 개발 중단**

사용자의 최신 요청에 따라 Flutter 기본 프로젝트까지만 준비했다. 작성하기 시작했던 보관함·샘플·저장·플랫폼 연동 초안은 제거했다. 현재 앱에는 `flutter create --empty`가 생성한 `Hello World!` 화면만 있다. 실제 AI, 공유 확장, 계정, 알림, 서버와 앱 UI는 구현하지 않았다.

## 준비한 것

| 항목 | 상태 |
| --- | --- |
| Flutter | 프로젝트 내부 `.tools/flutter`, stable 3.47.4 |
| Dart | Flutter에 포함된 3.13.3 |
| 앱 | `app/`, iOS·웹 기본 프로젝트, 배포하지 않음 |
| 패키지 | Flutter 기본 의존성만 설치, `pubspec.lock` 포함 |
| Python | 프로젝트 전용 `.venv`, Python 3.14.5, 추가 패키지 없음 |
| Git | 로컬 저장소 초기화, 커밋·원격 저장소·푸시 없음 |
| VS Code | 로컬 SDK·venv 경로, Flutter 실행 설정, 확장 추천 |
| 실행 도우미 | `scripts/flutterw`, 프로젝트 내부 SDK·패키지 캐시 사용 |

`.tools/`, `.venv/`, 빌드 결과와 비밀 설정 파일은 Git에서 제외한다. 시스템의 기본 Python과 전역 Flutter 경로는 변경하지 않았다. 앱 이름 `damgobom`과 식별자 `com.example.damgobom`은 개발용이며 출시 전에 확정해야 한다.

## 명령어

아래 명령은 프로젝트 최상위 디렉터리에서 실행한다.

```bash
# Flutter 설치 상태와 정적 분석
./scripts/flutterw --version
./scripts/flutterw doctor -v
./scripts/flutterw analyze

# 기본 화면을 브라우저에서 확인할 때
./scripts/flutterw run -d web-server --web-hostname 127.0.0.1 --web-port 4173
```

웹 서버 명령 실행 후 브라우저에서 `http://127.0.0.1:4173`을 연다. 종료는 터미널에서 `Ctrl+C`. 웹은 같은 Flutter 프로젝트의 개발용 미리보기이며 웹 출시를 추가한 것이 아니다. 현재 기본 화면 외 기능은 없다. 브라우저 실행과 iOS 빌드는 이번 세팅 단계에서 검증하지 않았다.

Python은 반드시 가상환경의 실행 파일을 사용한다.

```bash
# 기존 원가 계산기를 실행할 때
.venv/bin/python docs/cost_model.py --format markdown

# 가상환경을 활성화하는 방식도 가능
source .venv/bin/activate
python --version
deactivate
```

새로 내려받은 작업 공간에서는 SDK와 venv가 Git에 포함되지 않으므로 다음과 같이 준비한다.

```bash
git clone --depth 1 --branch 3.47.4 https://github.com/flutter/flutter.git .tools/flutter
python3 -m venv .venv
./scripts/flutterw pub get
```

## iPhone 실행 전에 남은 설정

`flutter doctor -v`에서 전체 Xcode 설치가 없는 것을 확인했다. Command Line Tools만으로 iOS 앱을 빌드하거나 시뮬레이터를 실행할 수 없다.

1. Mac App Store에서 Xcode를 설치하고 처음 한 번 실행한다.
2. Xcode에서 iOS 플랫폼과 시뮬레이터 런타임을 설치한다.
3. 다음 명령으로 개발 도구 경로를 지정하고 초기 설정을 완료한다.

   ```bash
   sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
   sudo xcodebuild -runFirstLaunch
   ./scripts/flutterw doctor -v
   ```

4. 시뮬레이터 실행 후 `./scripts/flutterw devices`로 확인하고 `./scripts/flutterw run -d <기기ID>`로 실행한다.
5. 실제 iPhone은 Xcode의 개발 팀·서명과 기기의 개발자 모드 설정이 추가로 필요하다. Share Extension과 App Groups는 기능 개발 단계에서 구성한다.

이 SDK는 Swift Package Manager 연동이 기본 활성화되어 있다. CocoaPods는 설치되어 있지 않으며 향후 선택하는 iOS 플러그인이 요구하면 설치한다. Chrome도 없지만 `web-server` 방식은 기존 브라우저로 열 수 있다. Android 도구 진단 경고는 현재 iPhone 우선 범위에서 해결하지 않았다.

## UI 스킬 검토

`apple-design`의 화면 위계·터치 피드백·큰 글씨·동작 줄이기 원칙을 검토했다. `sleek-design-mobile-apps`는 필요한 `SLEEK_API_KEY`가 없어 외부 API를 호출하지 않았다. 사용자 요청으로 UI 구현 전에 중단했으며 화면 디자인 결과물은 없다.

## 확인 결과

- `flutter --version`: Flutter 3.47.4 / Dart 3.13.3 확인.
- `flutter pub get --offline`: 기본 의존성 정리 완료.
- `flutter analyze`: **No issues found!**
- Python: `sys.prefix != sys.base_prefix`가 `True`, 전용 venv 사용 확인.
- `bash -n scripts/flutterw`: 실행 스크립트 구문 검사 통과.
- 기능 테스트·AI 호출·iPhone 빌드·실기기 공유·알림 테스트는 수행하지 않았다.
