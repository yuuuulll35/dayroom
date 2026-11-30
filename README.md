# dayroom

디데이와 캐릭터가 함께하는 안드로이드 앱 — Flutter.

**설치: [Releases](https://github.com/yuuuulll35/dayroom/releases/latest)에서 `dayroom-버전.apk`를 받아 설치**

## 기능

| 기능 | 설명 |
|---|---|
| 디데이 | 지난 날짜 세기, 다가오는 날 세기, 100일·1주년 같은 기념일 알림 |
| 기록 | 디데이마다 사진과 함께 짧은 기록 |
| 할 일 | 체크리스트, 캐릭터가 가끔 챙겨 줌 |
| 캐릭터 | 애니어그램 성격, 말투(반말·존댓말·반존대), 성격 태그 8종, 밥·놀이 돌보기 |
| 알림 | 정해진 시간과 랜덤 시간에 캐릭터가 말을 걸어 옴. 시간대·날씨에 맞는 대사 |
| 대사 불러오기 | 엑셀(.xlsx)·CSV·메모(.txt)로 대사를 한꺼번에 넣기. 양식: [docs/dayroom_대사_양식.xlsx](docs/dayroom_대사_양식.xlsx) |
| 홈 화면 위젯 | 디데이·캐릭터 위젯 3종 |

## 설치 방법

1. 폰에서 Releases 페이지를 열고 맨 위 버전의 `.apk`를 받아요.
2. "출처를 알 수 없는 앱 설치"를 허용하고 설치해요.
3. 새 버전이 나오면 같은 방법으로 받아 덮어 설치하면 기록이 그대로 남아요.

## 새 버전 내기

저장소 Actions → "앱 릴리즈" → Run workflow에 버전(예: `1.0.1`)을 넣고 실행해요. `pubspec.yaml`과 상관없이 여기 넣은 값이 버전이 돼요. 이미 나온 버전보다 높아야 하고, 같거나 낮으면 빌드가 멈춰요(기존 앱에서 업데이트가 안 되기 때문).

GitHub Actions가 테스트 → 서명된 APK 빌드 → 릴리즈 등록 → 웹 버전 배포까지 해요. 저장소 Secrets에 `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`, `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`가 있어야 해요.

웹 버전만 다시 올릴 때는 Actions → "웹 배포" → Run workflow를 실행해요.

## 폰트

앱 안에 따로 넣은 글꼴은 없어요. 글자는 보는 기기의 시스템 글꼴로 표시됩니다.

| 폰트 | 쓰임 | 저작권 | 제공 |
|---|---|---|---|
| Material Icons | 아이콘 | © Google, Apache License 2.0 | Flutter에 포함 |
