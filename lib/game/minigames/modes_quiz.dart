import 'dart:math';

import 'package:flutter/material.dart';

import 'minigame.dart';

// 글자·숫자·상식 계열 미니게임
//
// 원본(ColorNames·Capitals·Flags·ABC·Equations·Area·Population)은 모두 같은 틀이다.
// - 판이 시작되면 정답이 아닌 문제를 하나 내고 roundDelay 뒤마다 새 문제로 바꾼다.
// - 새 문제가 우연히(또는 확률로) 맞는 문제면 그 문제가 떠 있는 동안이 정답 순간이다.
// - 문제는 공용 판이 아니라 각 플레이어 쪽을 향해 한 번씩 글자로 그린다(원본 middleText).
// - 다음 문제까지 남은 시간은 진행 막대로 보여 준다(원본 timer(roundDelay, true)).

const _muted = Color(0xFFB9B2E6);
const _gold = Color(0xFFFFD25C);

/// 문제 글자에 섞어 쓰는 색 (원본은 빨강·초록·청록·노랑·흰색·보라·주황 7색)
const _textColors = [
  Color(0xFFFF5C8A),
  Color(0xFF8CFF7A),
  Color(0xFF5CC8FF),
  Color(0xFFFFD25C),
  Color(0xFFFFFFFF),
  Color(0xFFB36BFF),
  Color(0xFFFF9A3D),
];

/// 정답 순간이 너무 늦게 오지 않게 하는 한도(ms). 이 시간 안에 정답 문제가 한 번은 나온다.
const _maxDryMs = 19000;

/// 원본 퀴즈 모드들의 공통 진행. [makeItem]만 모드마다 다르다.
abstract class _QuizGame extends TimedMiniGame {
  /// 문제 하나가 떠 있는 시간(ms). [init]에서 난이도별로 정한다.
  int roundDelay = 1000;

  int _dryMs = 0;

  /// 누가 눌러 판정이 난 뒤인지. 이때는 엔진이 플레이어 쪽 가장자리에
  /// 결과와 정답 글자를 띄우므로 문제 글자를 판 가운데 쪽으로 줄여 올린다.
  bool _answered = false;

  /// 새 문제를 만들고 정답 문제인지 돌려준다.
  /// [want]가 false면 반드시 오답 문제, true면 반드시 정답 문제, null이면 원본 확률대로.
  bool makeItem(Random rnd, {bool? want});

  /// 지금 떠 있는 문제의 정답 글자. 모드마다 정한다. null이면 글자 없음.
  String? get answer => null;

  /// 문제 글자를 플레이어 쪽 절반 [size]에 그린다. (원본 middleText)
  void paintQuestion(Canvas canvas, Size size);

  @override
  void startRound(Random rnd) {
    _dryMs = 0;
    _answered = false;
    target = makeItem(rnd, want: false);
    timer(roundDelay, progress: true);
  }

  @override
  void onTimer(Random rnd) {
    _dryMs += roundDelay;
    final force = _dryMs + roundDelay > _maxDryMs;
    target = makeItem(rnd, want: force ? true : null);
    if (target) _dryMs = 0;
    timer(roundDelay, progress: true);
  }

  @override
  String? get answerText => answer;

  @override
  void reveal(double t) {
    _answered = true;
  }

  /// 공용 판에는 그릴 것이 없다. 문제는 [renderFacing]에서 플레이어마다 그린다.
  @override
  void render(Canvas canvas, Size size) {}

  @override
  void renderFacing(Canvas canvas, Size size) {
    if (!_answered) {
      paintQuestion(canvas, size);
      return;
    }
    // 판정 뒤: 아래쪽 가장자리(약 [_answerBand])에는 결과와 정답 글자가 뜬다.
    // 문제 글자는 겹치지 않게 판 가운데 쪽 남은 자리에 통째로 줄여 그린다.
    // 문제 글자는 절반 높이의 대략 80% 안쪽에 있으므로 그만큼이 남은 자리에 들어가게 줄인다.
    final room = max(size.height - _answerBand, size.height * 0.2);
    final k = min(1.0, room / (size.height * 0.8));
    canvas.save();
    canvas.translate(size.width * (1 - k) / 2, 0);
    canvas.scale(k);
    paintQuestion(canvas, size);
    canvas.restore();
  }
}

/// 판정 화면에서 엔진이 결과 띠와 정답 상자를 그리는 플레이어 쪽 가장자리 높이(px)
const _answerBand = 118.0;

/// 원본 픽셀 단위(짧은 변 320 기준)를 지금 화면 크기로 바꾸는 배율.
double _scaleOf(Size facing) => facing.width / 320;

double _textWidth(String text, double fontSize) {
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
          fontSize: fontSize, fontWeight: FontWeight.w800, height: 1.1),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  return tp.width;
}

/// 글자 크기를 [maxWidth]에 들어가게 줄인다.
double _fitSize(Iterable<String> lines, double fontSize, double maxWidth) {
  var widest = 0.0;
  for (final l in lines) {
    widest = max(widest, _textWidth(l, fontSize));
  }
  if (widest <= maxWidth || widest == 0) return fontSize;
  return fontSize * maxWidth / widest;
}

/// 원본 renderMiddleText: 여러 줄을 플레이어 쪽 절반 가운데보다 조금 판 중심 쪽에 그린다.
/// [origSize]는 원본 글자 크기(320 기준).
void _middleText(
  Canvas canvas,
  Size size,
  List<String> lines,
  double origSize,
  Color color, {
  double yFrac = 0.45,
}) {
  final s = _scaleOf(size);
  final fs = _fitSize(lines, origSize * s, size.width * 0.92);
  final lineGap = fs * 0.8 + 15 * s;
  final top = size.height * yFrac - lineGap * (lines.length - 1) / 2;
  for (var i = 0; i < lines.length; i++) {
    drawText(canvas, lines[i], Offset(size.width / 2, top + lineGap * i),
        size: fs, color: color, weight: FontWeight.w900);
  }
}

// ───────────────────────── 나라 자료 ─────────────────────────

/// (나라, 수도, ISO 코드, 면적 km², 인구 천 명)
/// 순서는 원본 countries 배열처럼 잘 알려진 나라부터 덜 알려진 나라 순이다.
/// 난이도가 오를수록 앞에서부터 더 많은 나라를 쓴다.
const _countries = <(String, String, String, double, double)>[
  ('중국', '베이징', 'CN', 9596960, 1410000),
  ('미국', '워싱턴 D.C.', 'US', 9629091, 340000),
  ('러시아', '모스크바', 'RU', 17075200, 144000),
  ('일본', '도쿄', 'JP', 377835, 124000),
  ('멕시코', '멕시코시티', 'MX', 1972550, 130000),
  ('독일', '베를린', 'DE', 357021, 84000),
  ('이집트', '카이로', 'EG', 1001450, 113000),
  ('튀르키예', '앙카라', 'TR', 780580, 85000),
  ('프랑스', '파리', 'FR', 547030, 68000),
  ('영국', '런던', 'GB', 244820, 68000),
  ('이탈리아', '로마', 'IT', 301230, 59000),
  ('스페인', '마드리드', 'ES', 504782, 48000),
  ('폴란드', '바르샤바', 'PL', 312685, 37000),
  ('네덜란드', '암스테르담', 'NL', 41526, 17900),
  ('그리스', '아테네', 'GR', 131940, 10400),
  ('포르투갈', '리스본', 'PT', 92391, 10400),
  ('벨기에', '브뤼셀', 'BE', 30510, 11800),
  ('튀니지', '튀니스', 'TN', 163610, 12200),
  ('체코', '프라하', 'CZ', 78866, 10900),
  ('헝가리', '부다페스트', 'HU', 93030, 9600),
  ('스웨덴', '스톡홀름', 'SE', 449964, 10500),
  ('오스트리아', '빈', 'AT', 83858, 9100),
  ('스위스', '베른', 'CH', 41290, 8900),
  ('이스라엘', '예루살렘', 'IL', 20770, 9800),
  ('덴마크', '코펜하겐', 'DK', 43094, 5900),
  ('핀란드', '헬싱키', 'FI', 337030, 5600),
  ('노르웨이', '오슬로', 'NO', 324220, 5500),
  ('아일랜드', '더블린', 'IE', 70280, 5300),
  ('룩셈부르크', '룩셈부르크', 'LU', 2586, 670),
  ('바티칸', '바티칸', 'VA', 0.44, 0.8),
  ('인도', '뉴델리', 'IN', 3287590, 1440000),
  ('베트남', '하노이', 'VN', 329560, 100000),
  ('에티오피아', '아디스아바바', 'ET', 1104300, 126000),
  ('이란', '테헤란', 'IR', 1648000, 89000),
  ('대한민국', '서울', 'KR', 100410, 51700),
  ('아르헨티나', '부에노스아이레스', 'AR', 2766890, 46000),
  ('캐나다', '오타와', 'CA', 9976140, 40000),
  ('아프가니스탄', '카불', 'AF', 647500, 41000),
  ('페루', '리마', 'PE', 1285220, 34000),
  ('이라크', '바그다드', 'IQ', 437072, 45000),
  ('북한', '평양', 'KP', 120540, 26000),
  ('대만', '타이베이', 'TW', 35980, 23400),
  ('루마니아', '부쿠레슈티', 'RO', 237500, 19000),
  ('호주', '캔버라', 'AU', 7686850, 27000),
  ('칠레', '산티아고', 'CL', 756950, 19600),
  ('과테말라', '과테말라시티', 'GT', 108890, 18000),
  ('쿠바', '아바나', 'CU', 110860, 11000),
  ('세르비아', '베오그라드', 'RS', 77474, 6700),
  ('벨라루스', '민스크', 'BY', 207600, 9200),
  ('아이티', '포르토프랭스', 'HT', 27750, 11700),
  ('불가리아', '소피아', 'BG', 110910, 6400),
  ('엘살바도르', '산살바도르', 'SV', 21040, 6300),
  ('슬로바키아', '브라티슬라바', 'SK', 48845, 5400),
  ('아랍에미리트', '아부다비', 'AE', 83600, 10000),
  ('싱가포르', '싱가포르', 'SG', 728, 5900),
  ('보스니아 헤르체고비나', '사라예보', 'BA', 51129, 3200),
  ('크로아티아', '자그레브', 'HR', 56542, 3900),
  ('뉴질랜드', '웰링턴', 'NZ', 268680, 5200),
  ('푸에르토리코', '산후안', 'PR', 9104, 3200),
  ('파나마', '파나마시티', 'PA', 78200, 4400),
  ('쿠웨이트', '쿠웨이트시티', 'KW', 17820, 4300),
  ('라트비아', '리가', 'LV', 64589, 1900),
  ('북마케도니아', '스코페', 'MK', 25333, 1800),
  ('슬로베니아', '류블랴나', 'SI', 20273, 2100),
  ('아이슬란드', '레이캬비크', 'IS', 103000, 390),
  ('모나코', '모나코', 'MC', 2, 39),
  ('산마리노', '산마리노', 'SM', 61, 34),
  ('인도네시아', '자카르타', 'ID', 1919440, 280000),
  ('브라질', '브라질리아', 'BR', 8511965, 212000),
  ('나이지리아', '아부자', 'NG', 923768, 227000),
  ('필리핀', '마닐라', 'PH', 300000, 115000),
  ('콩고민주공화국', '킨샤사', 'CD', 2345410, 105000),
  ('태국', '방콕', 'TH', 514000, 71700),
  ('우크라이나', '키이우', 'UA', 603700, 37000),
  ('콜롬비아', '보고타', 'CO', 1138910, 52000),
  ('케냐', '나이로비', 'KE', 582650, 55000),
  ('알제리', '알제', 'DZ', 2381740, 46000),
  ('네팔', '카트만두', 'NP', 140800, 30500),
  ('사우디아라비아', '리야드', 'SA', 2149690, 33000),
  ('베네수엘라', '카라카스', 'VE', 912050, 28400),
  ('말레이시아', '쿠알라룸푸르', 'MY', 329750, 34300),
  ('스리랑카', '스리자야와르데네푸라코테', 'LK', 65610, 22000),
  ('마다가스카르', '안타나나리보', 'MG', 587040, 30300),
  ('시리아', '다마스쿠스', 'SY', 185180, 23000),
  ('카메룬', '야운데', 'CM', 475440, 28600),
  ('에콰도르', '키토', 'EC', 283560, 18000),
  ('세네갈', '다카르', 'SN', 196190, 18000),
  ('앙골라', '루안다', 'AO', 1246700, 37000),
  ('짐바브웨', '하라레', 'ZW', 390580, 16700),
  ('기니', '코나크리', 'GN', 245857, 14200),
  ('르완다', '키갈리', 'RW', 26338, 14100),
  ('소말리아', '모가디슈', 'SO', 637657, 18100),
  ('도미니카 공화국', '산토도밍고', 'DO', 48730, 11300),
  ('볼리비아', '수크레', 'BO', 1098580, 12400),
  ('부룬디', '기테가', 'BI', 27830, 13200),
  ('아제르바이잔', '바쿠', 'AZ', 86600, 10100),
  ('온두라스', '테구시갈파', 'HN', 112090, 10600),
  ('타지키스탄', '두샨베', 'TJ', 143100, 10100),
  ('파라과이', '아순시온', 'PY', 406750, 6900),
  ('리비아', '트리폴리', 'LY', 1759540, 6900),
  ('니카라과', '마나과', 'NI', 129494, 7000),
  ('키르기스스탄', '비슈케크', 'KG', 198500, 7000),
  ('투르크메니스탄', '아시가바트', 'TM', 488100, 6500),
  ('에리트레아', '아스마라', 'ER', 121320, 3700),
  ('조지아', '트빌리시', 'GE', 69700, 3700),
  ('중앙아프리카공화국', '방기', 'CF', 622984, 5700),
  ('코스타리카', '산호세', 'CR', 51100, 5200),
  ('레바논', '베이루트', 'LB', 10400, 5400),
  ('콩고 공화국', '브라자빌', 'CG', 342000, 6100),
  ('알바니아', '티라나', 'AL', 28748, 2800),
  ('리투아니아', '빌뉴스', 'LT', 65200, 2800),
  ('우루과이', '몬테비데오', 'UY', 176220, 3400),
  ('몽골', '울란바토르', 'MN', 1565000, 3500),
  ('자메이카', '킹스턴', 'JM', 10831, 2800),
  ('레소토', '마세루', 'LS', 30355, 2300),
  ('코소보', '프리슈티나', 'XK', 10887, 1700),
  ('나미비아', '빈트후크', 'NA', 825418, 2600),
  ('보츠와나', '가보로네', 'BW', 600370, 2700),
  ('기니비사우', '비사우', 'GW', 36120, 2200),
  ('가봉', '리브르빌', 'GA', 267667, 2400),
  ('에스토니아', '탈린', 'EE', 45226, 1370),
  ('키프로스', '니코시아', 'CY', 9250, 1260),
  ('바레인', '마나마', 'BH', 780, 1500),
  ('부탄', '팀부', 'BT', 38394, 780),
  ('몬테네그로', '포드고리차', 'ME', 14026, 620),
  ('지부티', '지부티', 'DJ', 23000, 1140),
  ('수리남', '파라마리보', 'SR', 163270, 620),
  ('마카오', '마카오', 'MO', 33, 690),
  ('몰타', '발레타', 'MT', 316, 535),
  ('브루나이', '반다르스리브가완', 'BN', 5770, 450),
  ('바하마', '나소', 'BS', 13940, 410),
  ('그린란드', '누크', 'GL', 2166086, 56),
  ('리히텐슈타인', '파두츠', 'LI', 160, 40),
  ('지브롤터', '지브롤터', 'GI', 7, 33),
  ('파키스탄', '이슬라마바드', 'PK', 881913, 240000),
  ('방글라데시', '다카', 'BD', 147570, 173000),
  ('미얀마', '네피도', 'MM', 678500, 54000),
  ('남아프리카공화국', '프리토리아', 'ZA', 1221037, 62000),
  ('수단', '하르툼', 'SD', 1886068, 48000),
  ('탄자니아', '도도마', 'TZ', 945087, 67000),
  ('모로코', '라바트', 'MA', 446550, 37000),
  ('우간다', '캄팔라', 'UG', 236040, 48000),
  ('우즈베키스탄', '타슈켄트', 'UZ', 447400, 36000),
  ('가나', '아크라', 'GH', 239460, 34000),
  ('예멘', '사나', 'YE', 527970, 34000),
  ('모잠비크', '마푸투', 'MZ', 801590, 33600),
  ('코트디부아르', '야무수크로', 'CI', 322460, 30000),
  ('카자흐스탄', '아스타나', 'KZ', 2717300, 20000),
  ('부르키나파소', '와가두구', 'BF', 274200, 23000),
  ('캄보디아', '프놈펜', 'KH', 181040, 17000),
  ('말라위', '릴롱궤', 'MW', 118480, 21000),
  ('니제르', '니아메', 'NE', 1267000, 27000),
  ('말리', '바마코', 'ML', 1240000, 23000),
  ('잠비아', '루사카', 'ZM', 752614, 21000),
  ('차드', '은자메나', 'TD', 1284000, 19000),
  ('베냉', '포르토노보', 'BJ', 112620, 14000),
  ('라오스', '비엔티안', 'LA', 236800, 7700),
  ('시에라리온', '프리타운', 'SL', 71740, 8800),
  ('요르단', '암만', 'JO', 92300, 11300),
  ('파푸아뉴기니', '포트모르즈비', 'PG', 462840, 10300),
  ('토고', '로메', 'TG', 56785, 9300),
  ('몰도바', '키시너우', 'MD', 33843, 2500),
  ('모리타니', '누악쇼트', 'MR', 1030700, 4900),
  ('라이베리아', '몬로비아', 'LR', 111370, 5400),
  ('오만', '무스카트', 'OM', 212460, 4600),
  ('아르메니아', '예레반', 'AM', 29800, 2800),
  ('감비아', '반줄', 'GM', 11300, 2700),
  ('모리셔스', '포트루이스', 'MU', 2040, 1260),
  ('에스와티니', '음바바네', 'SZ', 17363, 1200),
  ('동티모르', '딜리', 'TL', 15007, 1360),
  ('트리니다드 토바고', '포트오브스페인', 'TT', 5128, 1500),
  ('피지', '수바', 'FJ', 18270, 930),
  ('카타르', '도하', 'QA', 11437, 2700),
  ('가이아나', '조지타운', 'GY', 214970, 810),
  ('코모로', '모로니', 'KM', 2170, 850),
  ('적도 기니', '말라보', 'GQ', 28051, 1700),
  ('솔로몬 제도', '호니아라', 'SB', 28450, 740),
  ('카보베르데', '프라이아', 'CV', 4033, 520),
  ('벨리즈', '벨모판', 'BZ', 22966, 410),
  ('프랑스령 폴리네시아', '파페에테', 'PF', 4167, 280),
  ('바베이도스', '브리지타운', 'BB', 431, 280),
  ('프랑스령 기아나', '카옌', 'GF', 83534, 300),
  ('사모아', '아피아', 'WS', 2944, 220),
];

/// 정답 글자용 숫자. 100 이상은 반올림해 천 단위 쉼표, 10 이상은 반올림,
/// 그보다 작으면 소수 첫째 자리까지(끝의 .0은 뺀다).
String _num(double x) {
  if (x >= 10) {
    final digits = x.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    return buf.toString();
  }
  final one = x.toStringAsFixed(1);
  return one.endsWith('.0') ? one.substring(0, one.length - 2) : one;
}

/// 면적(km²): 1만 이상은 '998만㎢', 그 아래는 '9,104㎢', 1 아래는 '0.44㎢'
String _areaText(double km2) {
  if (km2 >= 10000) return '${_num(km2 / 10000)}만㎢';
  if (km2 >= 1) return '${_num(km2)}㎢';
  return '${km2.toStringAsFixed(2)}㎢';
}

/// 인구(명): 1억 이상은 '14.1억명', 1만 이상은 '5,170만명', 그 아래는 '800명'
String _peopleText(double people) {
  if (people >= 1e8) {
    final eok = (people / 1e8).toStringAsFixed(1);
    return '${eok.endsWith('.0') ? eok.substring(0, eok.length - 2) : eok}억명';
  }
  if (people >= 1e4) return '${_num(people / 1e4)}만명';
  return '${_num(people)}명';
}

/// 서로 다른 두 번호를 같은 범위에서 고를 때 쓰는 도우미
int _otherIndex(Random rnd, int n, int not) {
  var v = rnd.nextInt(n);
  while (v == not) {
    v = rnd.nextInt(n);
  }
  return v;
}

// ───────────────────────── 색깔 단어 (원본 ColorNames) ─────────────────────────

class StroopGame extends _QuizGame {
  // 원본과 같은 6색: 빨강·초록·파랑·노랑·흰색·보라
  static const _names = ['빨강', '초록', '파랑', '노랑', '하양', '보라'];
  static const _colors = [
    Color(0xFFFF4D4D),
    Color(0xFF4DFF88),
    Color(0xFF4D8CFF),
    Color(0xFFFFE14D),
    Color(0xFFFFFFFF),
    Color(0xFFB36BFF),
  ];

  String _word = '빨강';
  Color _color = const Color(0xFF4D8CFF);

  @override
  String get title => '색깔 단어';
  @override
  String get hint => '글자 색과 단어가 같을 때!';

  @override
  void init(Random rnd) {
    roundDelay = const [2000, 1000, 600, 400][difficulty.clamp(0, 3)];
  }

  @override
  bool makeItem(Random rnd, {bool? want}) {
    // 원본: 단어와 색을 따로 뽑고(1/6 확률로 우연히 일치), 1/4 확률로 일부러 맞춘다.
    final word = rnd.nextInt(6);
    var color = rnd.nextInt(6);
    if (want == false) {
      color = _otherIndex(rnd, 6, word);
    } else if (want == true || rnd.nextInt(4) == 0) {
      color = word;
    }
    _word = _names[word];
    _color = _colors[color];
    _colorName = _names[color];
    return color == word;
  }

  /// 글자에 칠한 색의 이름
  String _colorName = '파랑';

  @override
  String? get answer => '글자 색: $_colorName';

  @override
  void paintQuestion(Canvas canvas, Size size) {
    _middleText(canvas, size, [_word], 50, _color);
  }
}

// ───────────────────────── 초성 퀴즈 (원본 없음) ─────────────────────────

class ChoseongGame extends _QuizGame {
  static const _cho = [
    'ㄱ', 'ㄲ', 'ㄴ', 'ㄷ', 'ㄸ', 'ㄹ', 'ㅁ', 'ㅂ', 'ㅃ', 'ㅅ', //
    'ㅆ', 'ㅇ', 'ㅈ', 'ㅉ', 'ㅊ', 'ㅋ', 'ㅌ', 'ㅍ', 'ㅎ',
  ];
  static const plain = [
    'ㄱ', 'ㄴ', 'ㄷ', 'ㄹ', 'ㅁ', 'ㅂ', 'ㅅ', 'ㅇ', 'ㅈ', 'ㅊ', 'ㅋ', 'ㅌ', 'ㅍ', 'ㅎ',
  ];
  static const _words = [
    '사과', '바나나', '김치', '비빔밥', '떡볶이', '호랑이', '고양이', '강아지',
    '컴퓨터', '자동차', '비행기', '냉장고', '무지개', '눈사람', '해바라기',
    '수박', '라면', '지하철', '도서관', '운동장', '피아노', '불고기',
  ];

  static String choseong(String word) => word.runes.map((c) {
        if (c >= 0xAC00 && c <= 0xD7A3) return _cho[(c - 0xAC00) ~/ 588];
        return String.fromCharCode(c);
      }).join();

  String _word = '사과';
  String _shown = 'ㅅㄱ';

  @override
  String get title => '초성 퀴즈';
  @override
  String get hint => '초성과 단어가 맞을 때!';

  @override
  void init(Random rnd) {
    // 단어를 읽고 비교해야 하므로 색깔 단어보다 넉넉하게
    roundDelay = const [2500, 2000, 1500, 1000][difficulty.clamp(0, 3)];
  }

  @override
  bool makeItem(Random rnd, {bool? want}) {
    // 색깔 단어와 같은 비율(약 3/8)로 맞는 문제를 낸다
    final ok = want ?? rnd.nextInt(8) < 3;
    _word = pick(rnd, _words);
    final real = choseong(_word);
    if (ok) {
      _shown = real;
    } else {
      final chars = real.split('');
      final i = rnd.nextInt(chars.length);
      chars[i] = pick(rnd, plain.where((c) => c != chars[i]).toList());
      _shown = chars.join();
    }
    return _shown == real;
  }

  @override
  String? get answer => '$_word의 초성: ${choseong(_word)}';

  @override
  void paintQuestion(Canvas canvas, Size size) {
    _middleText(canvas, size, [_shown], 40, _gold, yFrac: 0.3);
    _middleText(canvas, size, [_word], 32, Colors.white, yFrac: 0.62);
  }
}

// ───────────────────────── 맞춤법 (원본 없음) ─────────────────────────

class SpellingGame extends _QuizGame {
  static const _pairs = [
    ('설거지', '설겆이'),
    ('어떡해', '어떻해'),
    ('며칠', '몇일'),
    ('금세', '금새'),
    ('오랜만에', '오랫만에'),
    ('깨끗이', '깨끗히'),
    ('희한하다', '희안하다'),
    ('일부러', '일부로'),
    ('왠지', '웬지'),
    ('웬일', '왠일'),
    ('굳이', '구지'),
    ('역할', '역활'),
    ('어이없다', '어의없다'),
    ('되뇌다', '되뇌이다'),
    ('얽히고설키다', '얼키고설키다'),
    ('삼가다', '삼가하다'),
  ];

  String _word = '설겆이';

  /// 지금 문제의 바른 말
  String _right = '설거지';

  @override
  String get title => '맞춤법';
  @override
  String get hint => '맞춤법이 맞을 때!';

  @override
  void init(Random rnd) {
    roundDelay = const [2000, 1500, 1200, 900][difficulty.clamp(0, 3)];
  }

  @override
  bool makeItem(Random rnd, {bool? want}) {
    final ok = want ?? rnd.nextInt(8) < 3;
    final p = pick(rnd, _pairs);
    _word = ok ? p.$1 : p.$2;
    _right = p.$1;
    return ok;
  }

  @override
  String? get answer =>
      _word == _right ? '바른 말: $_right (맞음)' : '바른 말: $_right ($_word ✕)';

  @override
  void paintQuestion(Canvas canvas, Size size) {
    _middleText(canvas, size, [_word], 40, Colors.white);
  }
}

// ───────────────────────── 수도 퀴즈 (원본 Capitals) ─────────────────────────

class CapitalGame extends _QuizGame {
  int _pool = 29;
  String _country = '';
  String _city = '';
  Color _color = Colors.white;

  @override
  String get title => '수도 퀴즈';
  @override
  String get hint => '수도가 맞을 때!';

  @override
  void init(Random rnd) {
    final d = difficulty.clamp(0, 3);
    roundDelay = const [2000, 2000, 1500, 1500][d];
    _pool = const [29, 66, 133, 182][d];
  }

  @override
  bool makeItem(Random rnd, {bool? want}) {
    // 원본: 나라를 뽑고 1/3 확률로 그 나라 수도를 그대로(매우 어려움은 1/6),
    // 아니면 같은 범위의 다른 나라 수도를 붙인다.
    final country = rnd.nextInt(_pool);
    var keep = rnd.nextInt(3) == 0;
    if (difficulty >= 3 && keep) keep = rnd.nextInt(2) == 0;
    if (want != null) keep = want;
    final city = keep ? country : _otherIndex(rnd, _pool, country);
    _country = _countries[country].$1;
    _city = _countries[city].$2;
    _capital = _countries[country].$2;
    _color = pick(rnd, _textColors);
    return city == country;
  }

  /// 지금 나라의 진짜 수도
  String _capital = '';

  @override
  String? get answer => '$_country의 수도: $_capital';

  @override
  void paintQuestion(Canvas canvas, Size size) {
    _middleText(canvas, size, [_country, _city], 25, _color);
  }
}

// ───────────────────────── 국기 (원본 Flags) ─────────────────────────

class FlagGame extends _QuizGame {
  static String flagEmoji(String code) =>
      String.fromCharCodes(code.codeUnits.map((c) => 0x1F1E6 + c - 65));

  int _pool = 29;
  String _flag = '';
  String _name = '';

  @override
  String get title => '국기';
  @override
  String get hint => '국기와 나라 이름이 맞을 때!';

  @override
  void init(Random rnd) {
    final d = difficulty.clamp(0, 3);
    roundDelay = const [3000, 1500, 1000, 800][d];
    _pool = d == 0 ? 29 : 66; // 원본 국기 그림은 앞쪽 66개 나라만 있다
  }

  @override
  bool makeItem(Random rnd, {bool? want}) {
    // 원본: 나라 이름을 뽑고 1/3 확률로 그 나라 국기(매우 어려움은 1/6), 아니면 다른 나라 국기
    final country = rnd.nextInt(_pool);
    var keep = rnd.nextInt(3) == 0;
    if (difficulty >= 3 && keep) keep = rnd.nextInt(2) == 0;
    if (want != null) keep = want;
    final flag = keep ? country : _otherIndex(rnd, _pool, country);
    _name = _countries[country].$1;
    _flag = flagEmoji(_countries[flag].$3);
    _flagName = _countries[flag].$1;
    return flag == country;
  }

  /// 지금 보이는 국기의 나라 이름
  String _flagName = '';

  @override
  String? get answer => '이 국기: $_flagName';

  @override
  void paintQuestion(Canvas canvas, Size size) {
    // 원본처럼 국기 아래에 나라 이름을 쓰고, 둘 다 왼쪽 가장자리에서 조금 들어온 곳에 맞춘다.
    final s = _scaleOf(size);
    final left = 40 * s;
    final flagSize = 64 * s;
    final nameSize = _fitSize([_name], 25 * s, size.width - left * 2);
    final flagY = size.height * 0.32;
    final nameY = flagY + flagSize * 0.6 + 30 * s;
    final flagW = _textWidth(_flag, flagSize);
    final nameW = _textWidth(_name, nameSize);
    drawText(canvas, _flag, Offset(left + flagW / 2, flagY), size: flagSize);
    drawText(canvas, _name, Offset(left + nameW / 2, nameY),
        size: nameSize, weight: FontWeight.w800);
  }
}

// ───────────────────────── 순서 (원본 ABC, ㄱㄴㄷ 추가) ─────────────────────────

class OrderGame extends _QuizGame {
  static const _abc = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static final _hangul = ChoseongGame.plain.join();

  int _minSwaps = 2;
  int _maxSwaps = 4;
  List<String> _lines = const [];

  @override
  String get title => 'ABC · ㄱㄴㄷ';
  @override
  String get hint => '순서대로일 때!';

  @override
  void init(Random rnd) {
    final d = difficulty.clamp(0, 3);
    roundDelay = const [6000, 4000, 2000, 1000][d];
    _minSwaps = const [5, 2, 1, 1][d];
    _maxSwaps = const [10, 4, 4, 4][d];
  }

  /// 원본: 처음과 끝 글자를 뺀 곳에서 이웃한 두 글자를 여러 번 맞바꾼다.
  /// 4번에 1번은 하나도 바꾸지 않아 순서가 맞는다.
  String _shuffle(Random rnd, String source, bool allowZero) {
    var swaps = rnd.nextInt(_maxSwaps - _minSwaps) + _minSwaps;
    if (allowZero && rnd.nextInt(4) == 0) swaps = 0;
    final chars = source.split('');
    for (var i = 0; i < swaps; i++) {
      final p = rnd.nextInt(chars.length - 3) + 1;
      final t = chars[p];
      chars[p] = chars[p + 1];
      chars[p + 1] = t;
    }
    return chars.join();
  }

  @override
  bool makeItem(Random rnd, {bool? want}) {
    final source = rnd.nextBool() ? _abc : _hangul;
    String text;
    if (want == true) {
      text = source;
    } else {
      text = _shuffle(rnd, source, want == null);
      // 바꾼 자리가 서로 되돌려져 우연히 맞을 수도 있다. 오답이어야 하면 다시 섞는다.
      while (want == false && text == source) {
        text = _shuffle(rnd, source, false);
      }
    }
    // 원본은 26글자를 10·9·7로 세 줄에 나눴다. ㄱㄴㄷ 14글자는 5·5·4.
    final cuts = source == _abc ? const [10, 19] : const [5, 10];
    _lines = [
      text.substring(0, cuts[0]),
      text.substring(cuts[0], cuts[1]),
      text.substring(cuts[1]),
    ].map((l) => l.split('').join(' ')).toList();
    _answerLine = _orderAnswer(text, source);
    return text == source;
  }

  /// 처음으로 어긋난 자리를 짚는다. 예: 'ABDC…'면 'C 자리에 D'.
  /// (글자 이름마다 받침이 달라 조사를 붙이지 않는 말로 쓴다)
  static String _orderAnswer(String text, String source) {
    for (var i = 0; i < source.length; i++) {
      if (text[i] != source[i]) return '순서 틀림: ${source[i]} 자리에 ${text[i]}';
    }
    return '순서대로 맞음';
  }

  String _answerLine = '';

  @override
  String? get answer => _answerLine;

  @override
  void paintQuestion(Canvas canvas, Size size) {
    _middleText(canvas, size, _lines, 25, Colors.white);
  }
}

// ───────────────────────── 식이 맞나 (원본 Equations) ─────────────────────────

class EquationGame extends _QuizGame {
  String _text = '';

  /// 지금 식의 바른 결과
  String _right = '';

  @override
  String? get answer => '정답: $_right';
  Color _color = Colors.white;

  @override
  String get title => '계산';
  @override
  String get hint => '식이 맞을 때!';

  @override
  void init(Random rnd) {
    roundDelay = 4000; // 원본은 난이도와 상관없이 4초마다 새 식
  }

  static bool _isPrime(int n) {
    if (n < 2) return false;
    for (var i = 2; i * i <= n; i++) {
      if (n % i == 0) return false;
    }
    return true;
  }

  @override
  bool makeItem(Random rnd, {bool? want}) {
    _color = pick(rnd, _textColors.take(6).toList());
    // 난이도별 문제 종류 비중과 숫자 범위 (원본 값)
    final d = difficulty.clamp(0, 3);
    final wAddSub = const [60, 20, 30, 30][d];
    final wMulDiv = const [35, 15, 20, 20][d];
    final wPrime = const [0, 10, 10, 10][d];
    final wFrac = const [5, 15, 20, 20][d];
    final addMax = const [20, 30, 80, 300][d];
    final mulMax = const [10, 20, 40, 100][d];
    final primeMax = const [100, 100, 200, 500][d];
    final fracMax = const [11, 15, 20, 30][d];
    final fracBottom = const [6, 10, 15, 25][d];

    // 원본: 3번에 1번 맞는 식
    final correct = want ?? rnd.nextInt(3) == 1;

    final roll = rnd.nextInt(wAddSub + wMulDiv + wPrime + wFrac);
    if (roll < wAddSub) {
      _addSub(rnd, correct, addMax, rnd.nextBool());
    } else if (roll < wAddSub + wMulDiv) {
      _mulDiv(rnd, correct, mulMax, rnd.nextBool());
    } else if (roll < wAddSub + wMulDiv + wPrime) {
      var n = rnd.nextInt(primeMax);
      while (_isPrime(n) != correct || (d == 3 && n.isEven)) {
        n = rnd.nextInt(primeMax);
      }
      _text = '$n = 소수';
      _right = _primeAnswer(n);
    } else {
      _fraction(rnd, correct, fracMax, fracBottom);
    }
    return correct;
  }

  /// 소수면 '97 → 소수 맞음', 아니면 가장 작은 약수로 나눈 곱을 보여 준다.
  static String _primeAnswer(int n) {
    if (_isPrime(n)) return '$n → 소수 맞음';
    for (var i = 2; i * i <= n; i++) {
      if (n % i == 0) return '$n = $i × ${n ~/ i} (소수 아님)';
    }
    return '$n → 소수 아님';
  }

  /// '2.50' → '2.5', '3.00' → '3'
  static String _trim(String s) =>
      s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;

  /// a + b = c 또는 c − b = a. 결과는 [limit]를 넘지 않는다.
  void _addSub(Random rnd, bool correct, int limit, bool subtract) {
    int a, b;
    do {
      a = rnd.nextInt(limit);
      b = rnd.nextInt(limit);
    } while (a + b > limit);
    final sum = a + b;
    var shown = sum;
    if (!correct) {
      if (rnd.nextBool()) {
        shown = _otherIndex(rnd, limit, sum);
      } else {
        var off = rnd.nextInt(3) == 0 ? 10 : rnd.nextInt(5) + 1;
        if (rnd.nextBool()) off = -off;
        shown = sum + off;
      }
    }
    _text = subtract ? '$shown − $b = $a' : '$a + $b = $shown';
    _right = subtract ? '$sum − $b = $a' : '$a + $b = $sum';
  }

  /// a × b = c 또는 c ÷ b = a. 곱은 [limit]를 넘지 않는다.
  void _mulDiv(Random rnd, bool correct, int limit, bool divide) {
    int a, b;
    do {
      a = rnd.nextInt(limit) + 2;
      b = rnd.nextInt(limit) + 2;
    } while (a * b > limit);
    final prod = a * b;
    var shown = prod;
    if (!correct) {
      if (rnd.nextBool()) {
        shown = _otherIndex(rnd, limit, prod);
      } else {
        var off = rnd.nextInt(5) + 1;
        if (rnd.nextBool()) off = -off;
        shown = prod + off;
      }
    }
    _text = divide ? '$shown ÷ $b = $a' : '$a × $b = $shown';
    _right = divide ? '$prod ÷ $b = $a' : '$a × $b = $prod';
  }

  /// 분수와 정수 크기 비교. 예: 7/3 > 2
  void _fraction(Random rnd, bool correct, int fracMax, int bottomMax) {
    final aim = rnd.nextDouble() * (fracMax - 1) + 0.3;
    final tolerance = rnd.nextDouble() + 1;
    var top = rnd.nextInt(fracMax * 2) + 2;
    var bottom = rnd.nextInt(bottomMax) + 2;
    while ((aim - top / bottom).abs() > tolerance) {
      top = rnd.nextInt(fracMax * 2) + 2;
      bottom = rnd.nextInt(10) + 2;
    }
    final value = top / bottom;
    var whole = ((rnd.nextDouble() - 0.5) * 2 + value).toInt();
    while ((value - whole).abs() < 0.001) {
      whole = ((rnd.nextDouble() - 0.5) * 3 + value).toInt();
    }
    final fracFirst = rnd.nextBool();
    final left = fracFirst ? value : whole.toDouble();
    final right = fracFirst ? whole.toDouble() : value;
    // 맞는 식이면 실제 크기대로, 틀린 식이면 반대로 부등호를 놓는다
    final leftSmaller = left < right;
    final sign = (leftSmaller == correct) ? '<' : '>';
    _text = fracFirst ? '$top/$bottom $sign $whole' : '$whole $sign $top/$bottom';
    // 바른 부등호와 분수의 실제 값을 함께 보여 준다
    final realSign = left < right ? '<' : '>';
    final frac = '$top/$bottom';
    final real = fracFirst ? '$frac $realSign $whole' : '$whole $realSign $frac';
    final exact = (value * 100 - (value * 100).round()).abs() < 1e-9;
    _right = '$real ($frac ${exact ? '=' : '≈'} ${_trim(value.toStringAsFixed(2))})';
  }

  @override
  void paintQuestion(Canvas canvas, Size size) {
    _middleText(canvas, size, [_text], 35, _color);
  }
}

// ───────────────────────── 나라 비교 (원본 Area / Population) ─────────────────────────

class CountryCompareGame extends _QuizGame {
  CountryCompareGame.area()
      : _title = '더 넓은 나라',
        _hint = '왼쪽 나라가 더 넓을 때!',
        _unit = '면적',
        _isArea = true;

  CountryCompareGame.population()
      : _title = '인구 많은 나라',
        _hint = '왼쪽 나라 인구가 더 많을 때!',
        _unit = '인구',
        _isArea = false;

  final String _title, _hint, _unit;
  final bool _isArea;

  int _pool = 29;
  String _text = '';
  Color _color = Colors.white;

  @override
  String get title => _title;
  @override
  String get hint => _hint;

  double _value(int i) => _isArea ? _countries[i].$4 : _countries[i].$5;

  @override
  void init(Random rnd) {
    final d = difficulty.clamp(0, 3);
    roundDelay = const [3000, 3000, 2000, 1500][d];
    _pool = _isArea ? const [29, 66, 133, 181][d] : const [29, 66, 133, 182][d];
  }

  @override
  bool makeItem(Random rnd, {bool? want}) {
    // 원본: 5번에 2번은 왼쪽이 더 큰 쌍(매우 어려움은 약 절반).
    var leftBigger = rnd.nextInt(5) > 2;
    if (difficulty >= 3 && !leftBigger) leftBigger = rnd.nextInt(5) > 3;
    if (want != null) leftBigger = want;
    // 보통은 차이가 1.5배 이상 나는 쌍만, 매우 어려운 면적 비교는 3번에 2번 비슷한 쌍을 낸다.
    final close = _isArea && difficulty >= 3 && rnd.nextInt(3) <= 1;

    var a = 0, b = 1;
    for (var tries = 0; tries < 400; tries++) {
      a = rnd.nextInt(_pool);
      b = _otherIndex(rnd, _pool, a);
      final va = _value(a), vb = _value(b);
      if ((va > vb) != leftBigger) continue;
      final ratio = max(va, vb) / min(va, vb);
      if (close ? ratio < 1.5 : ratio >= 1.5) break;
    }
    // 시도 끝에 조건을 못 맞췄더라도 원하는 정답 여부만은 지킨다
    if ((_value(a) > _value(b)) != leftBigger) {
      final t = a;
      a = b;
      b = t;
    }
    _text = '${_countries[a].$1} > ${_countries[b].$1}';
    _color = pick(rnd, _textColors);
    _left = a;
    _right = b;
    return _value(a) > _value(b);
  }

  /// 지금 문제의 왼쪽·오른쪽 나라 번호
  int _left = 0, _right = 1;

  /// 원본처럼 판정 뒤 두 나라의 실제 값을 보여 준다. 예: '러시아 1,708만㎢ > 캐나다 998만㎢'
  @override
  String? get answer {
    final va = _value(_left), vb = _value(_right);
    final sign = va > vb ? '>' : (va < vb ? '<' : '=');
    return '${_countries[_left].$1} ${_format(va)} $sign '
        '${_countries[_right].$1} ${_format(vb)}';
  }

  String _format(double v) => _isArea ? _areaText(v) : _peopleText(v * 1000);

  @override
  void paintQuestion(Canvas canvas, Size size) {
    _middleText(canvas, size, [_unit], 20, _muted, yFrac: 0.27);
    _middleText(canvas, size, [_text], 25, _color, yFrac: 0.47);
  }
}
