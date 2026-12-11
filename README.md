# 반응왕 (Reaction King)

폰 하나를 테이블에 놓고 2~4명이 둘러앉아 겨루는 반응속도 파티 게임입니다.
화면 가운데 문제가 계속 바뀌다가 조건이 맞는 순간, 자기 버튼을 가장 먼저 누른 사람이 1점을 얻습니다.
틀린 순간에 누르면 1점이 깎이고 버튼이 1초간 잠깁니다.

## 실행

Flutter 3.27 이상이 필요합니다.

```bash
cd reaction_king
flutter create . --org com.yourname --platforms android,ios   # android/ios 폴더 생성 (lib는 유지됨)
flutter pub get
flutter run            # S26 울트라를 USB 디버깅으로 연결한 상태에서
```

릴리스 APK가 필요하면 `flutter build apk --release`를 실행합니다.

## 구조

```
lib/
  main.dart                    앱 시작, 메뉴 화면, 게임 화면, 결과 오버레이
  theme.dart                   색상
  game/
    reactor_game.dart          게임 루프(진행 단계, 점수, 레이아웃, 판 그리기)
    player_button.dart         플레이어 버튼 (Flame 멀티터치)
    minigames/
      minigame.dart            미니게임 공통 규칙 + 그리기 도우미
      modes.dart               미니게임 7종 + 모드 목록(allModes)
```

## 게임 흐름

`intro`(모드 소개, 1.8초) → `playing`(난이도에 따라 0.85~1.6초마다 문제가 바뀜)
→ 정답 순간에 누군가 탭 → `hitPause`(득점 연출) → 다른 모드로 넘어감 → … → 목표 점수 도달 → `over`

- 문제가 정답일 확률은 30%이고, 정답이 연달아 두 번 나오지 않습니다. 오답이 5번 이어지면 다음 문제는 반드시 정답입니다.
- 판의 위쪽 절반은 맞은편에 앉은 사람을 위해 180° 돌려서 같은 내용을 한 번 더 그립니다.

## 미니게임 추가하기

1. `MiniGame`을 상속해서 `title`, `hint`, `isTarget`, `nextFrame`, `render`를 구현합니다.
2. `modes.dart`의 `allModes`에 `ModeInfo('id', '이름', MyGame.new)`를 추가합니다.

`nextFrame(rnd, wantTarget)`에서 `wantTarget`이 true면 정답 문제를, false면 그럴듯한 오답 문제를 만들면 됩니다.

## 들어 있는 미니게임

| 모드 | 누를 때 |
|---|---|
| 색깔 단어 | "빨강" 같은 색 이름과 글자 색이 같을 때 |
| 초성 퀴즈 | 초성(ㄱㅇㅇ)과 단어(고양이)가 맞을 때 |
| 맞춤법 | 표기가 맞을 때 (설거지 ↔ 설겆이) |
| 수도 퀴즈 | 수도가 맞을 때 (호주-캔버라 ↔ 시드니) |
| 같은 모양 | 모양과 색이 똑같은 도형이 2개일 때 |
| + vs − | +가 −보다 많을 때 |
| 원 찾기 | 동그라미가 있을 때 |

## 다음에 할 일

- 효과음과 배경음 (`flame_audio`)
- 득점할 때 파티클, 화면 흔들림 연출
- 한국형 모드 추가: 속담 잇기, 사자성어, 받침 유무, 한국 지리
- 적응 모드 (잘하는 사람에게 핸디캡)
- 혼자 하는 연습 모드와 반응속도 기록
