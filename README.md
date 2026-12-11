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
      modes.dart               모드 목록(allModes)과 분류
      modes_quiz.dart          글자·상식
      modes_shapes.dart        도형·보드
      modes_illusion.dart      착시·눈대중
      modes_emoji.dart         사물·동물(이모지)
      modes_motion.dart        움직임·길찾기
```

## 게임 흐름

`intro`(모드 소개, 1.8초) → `playing`(난이도에 따라 0.85~1.6초마다 문제가 바뀜)
→ 정답 순간에 누군가 탭 → `hitPause`(득점 연출) → 다른 모드로 넘어감 → … → 목표 점수 도달 → `over`

- 문제가 정답일 확률은 30%이고, 정답이 연달아 두 번 나오지 않습니다. 오답이 5번 이어지면 다음 문제는 반드시 정답입니다.
- 판의 위쪽 절반은 맞은편에 앉은 사람을 위해 180° 돌려서 같은 내용을 한 번 더 그립니다.

## 미니게임 추가하기

1. `MiniGame`을 상속해서 `title`, `hint`, `isTarget`, `nextFrame`, `render`를 구현합니다.
2. `modes.dart`의 `allModes`에 `ModeInfo('id', '이름', ModeCategory.quiz, MyGame.new)`를 추가합니다.
3. 움직이는 모드라면 `frameSeconds`와 `update(dt)`를 함께 구현합니다.

`nextFrame(rnd, wantTarget)`에서 `wantTarget`이 true면 정답 문제를, false면 그럴듯한 오답 문제를 만들면 됩니다.

## 들어 있는 미니게임 (35종)

원본 4 Player Reactor의 미니게임 33종을 새로 구현하고, 한국형 모드 2종(초성 퀴즈, 맞춤법)을 더했습니다.
원본의 그림·문구·코드는 쓰지 않았고, 도형은 코드로 직접 그리며 동물·사물·국기는 기기의 이모지를 사용합니다.

| 분류 | 모드 |
|---|---|
| 글자·상식 (9) | 색깔 단어, 초성 퀴즈, 맞춤법, 수도 퀴즈, 국기, ABC·ㄱㄴㄷ 순서, 계산(소수 포함), 더 넓은 나라, 인구 많은 나라 |
| 도형·보드 (11) | 같은 모양 2개, 같은 모양 3개, 다 다른 모양, + vs −, 원 찾기, 개수 세기, 주사위, 슬픈 얼굴, 흰색, 3목, 4목 |
| 착시·눈대중 (5) | 물의 양, 막대 길이(T 착시), 화살표 길이(뮐러-라이어), 트랙 크기(재스트로), 공이 들어갈까 |
| 사물·동물 (5) | 판다?, 탈것 찾기, 동물 찾기, 날 수 있나, 사람이 만든 것 |
| 움직임·길찾기 (5) | 부딪히는 도형, 초록 구역, 카운트다운, 쥐와 치즈, 땅굴 |

- 움직이는 모드(부딪히는 도형, 초록 구역, 카운트다운)는 `frameSeconds`로 프레임 길이를 직접 정하고, `update`에서 시간에 따라 정답 여부가 바뀝니다.
- 나라 면적·인구는 대략적인 근사치입니다. 차이가 15% 미만인 쌍은 문제로 내지 않습니다.

## 다음에 할 일

- 효과음과 배경음 (`flame_audio`)
- 득점할 때 파티클, 화면 흔들림 연출
- 한국형 모드 추가: 속담 잇기, 사자성어, 받침 유무, 한국 지리
- 적응 모드 (잘하는 사람에게 핸디캡)
- 혼자 하는 연습 모드와 반응속도 기록
