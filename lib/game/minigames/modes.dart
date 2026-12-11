import 'minigame.dart';
import 'modes_emoji.dart';
import 'modes_illusion.dart';
import 'modes_motion.dart';
import 'modes_quiz.dart';
import 'modes_shapes.dart';

export 'modes_emoji.dart';
export 'modes_illusion.dart';
export 'modes_motion.dart';
export 'modes_quiz.dart';
export 'modes_shapes.dart';

enum ModeCategory {
  quiz('글자·상식'),
  shape('도형·보드'),
  illusion('착시·눈대중'),
  emoji('사물·동물'),
  motion('움직임·길찾기');

  const ModeCategory(this.label);
  final String label;
}

/// 메뉴에서 선택할 수 있는 모드. 새 모드는 [allModes]에 추가.
class ModeInfo {
  ModeInfo(this.id, this.name, this.category, this.create);
  final String id;
  final String name;
  final ModeCategory category;
  final MiniGame Function() create;

  /// 원본에서 "빠른 모드"로 분류된 모드. 한 판에 정답이 1번 더 필요하다.
  bool get quick => quickModeIds.contains(id);
}

/// 원본의 빠른 모드 목록(보고 바로 판단하는 모드).
/// 계산·상식·착시처럼 생각이 필요한 모드는 빠지고, 이 모드들은 정답 수가 1 늘어난다.
const quickModeIds = {
  'white', 'stroop', 'three', 'maze', 'circle', 'sad', 'collide', 'line3',
  'line4', 'plusminus', 'animal', 'fly', 'human', 'vehicle', 'ball', 'digger',
  'panda',
};

final List<ModeInfo> allModes = [
  // 글자·상식
  ModeInfo('stroop', '색깔 단어', ModeCategory.quiz, StroopGame.new),
  ModeInfo('choseong', '초성 퀴즈', ModeCategory.quiz, ChoseongGame.new),
  ModeInfo('spelling', '맞춤법', ModeCategory.quiz, SpellingGame.new),
  ModeInfo('capital', '수도 퀴즈', ModeCategory.quiz, CapitalGame.new),
  ModeInfo('flag', '국기', ModeCategory.quiz, FlagGame.new),
  ModeInfo('order', 'ABC · ㄱㄴㄷ', ModeCategory.quiz, OrderGame.new),
  ModeInfo('equation', '계산', ModeCategory.quiz, EquationGame.new),
  ModeInfo('area', '더 넓은 나라', ModeCategory.quiz, CountryCompareGame.area),
  ModeInfo('population', '인구 많은 나라', ModeCategory.quiz,
      CountryCompareGame.population),
  // 도형·보드
  ModeInfo('pair', '같은 모양 2개', ModeCategory.shape, PairShapesGame.new),
  ModeInfo('three', '같은 모양 3개', ModeCategory.shape, ThreeSameGame.new),
  ModeInfo('five', '다 다른 모양', ModeCategory.shape, FiveDifferentGame.new),
  ModeInfo('plusminus', '+ vs −', ModeCategory.shape, PlusMinusGame.new),
  ModeInfo('circle', '원 찾기', ModeCategory.shape, FindCircleGame.new),
  ModeInfo('count', '개수 세기', ModeCategory.shape, CountShapesGame.new),
  ModeInfo('dice', '주사위', ModeCategory.shape, DiceGame.new),
  ModeInfo('sad', '슬픈 얼굴', ModeCategory.shape, SadFaceGame.new),
  ModeInfo('white', '흰색', ModeCategory.shape, WhiteGame.new),
  ModeInfo('line3', '3목', ModeCategory.shape, LineUpGame.three),
  ModeInfo('line4', '4목', ModeCategory.shape, LineUpGame.four),
  // 착시·눈대중
  ModeInfo('water', '물의 양', ModeCategory.illusion, WaterLevelGame.new),
  ModeInfo('tbar', '막대 길이', ModeCategory.illusion, TIllusionGame.new),
  ModeInfo('arrow', '화살표 길이', ModeCategory.illusion, ArrowIllusionGame.new),
  ModeInfo('tracks', '트랙 크기', ModeCategory.illusion, TracksIllusionGame.new),
  ModeInfo('ball', '공이 들어갈까', ModeCategory.illusion, BallFitsGame.new),
  // 사물·동물
  ModeInfo('panda', '판다?', ModeCategory.emoji, PandaGame.new),
  ModeInfo('vehicle', '탈것 찾기', ModeCategory.emoji, FindThingGame.vehicle),
  ModeInfo('animal', '동물 찾기', ModeCategory.emoji, FindThingGame.animal),
  ModeInfo('fly', '날 수 있나', ModeCategory.emoji, ThingQuestionGame.canFly),
  ModeInfo('human', '사람이 만든 것', ModeCategory.emoji,
      ThingQuestionGame.madeByHuman),
  // 움직임·길찾기
  ModeInfo('collide', '부딪히는 도형', ModeCategory.motion, CollideGame.new),
  ModeInfo('align', '초록 구역', ModeCategory.motion, AlignBarsGame.new),
  ModeInfo('countdown', '카운트다운', ModeCategory.motion, CountdownGame.new),
  ModeInfo('maze', '쥐와 치즈', ModeCategory.motion, MouseCheeseGame.new),
  ModeInfo('digger', '땅굴', ModeCategory.motion, DiggerGame.new),
];
