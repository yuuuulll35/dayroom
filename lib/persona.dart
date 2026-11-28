import 'dart:math';

import 'persona_yo.dart';
import 'tags.dart';

class Persona {
  const Persona({
    required this.type,
    required this.name,
    required this.desc,
    required this.greet,
    required this.hungry,
    required this.bored,
    required this.lonely,
    required this.happy,
    required this.fedHungry,
    required this.fed,
    required this.full,
    required this.playBored,
    required this.played,
    required this.tired,
    required this.checkIn,
    required this.todo,
    this.polite = false,
    this.weather,
  });

  final int type;
  final String name;
  final String desc;
  final Map<String, List<String>> greet;
  final List<String> hungry;
  final List<String> bored;
  final List<String> lonely;
  final List<String> happy;
  final List<String> fedHungry;
  final List<String> fed;
  final List<String> full;
  final List<String> playBored;
  final List<String> played;
  final List<String> tired;
  final List<String> checkIn;
  final List<String> todo;
  final bool polite;
  final Map<String, List<String>>? weather;

  String get label => type == 0 ? name : '$type번 · $name';
}

String pick(List<String> lines, Random rng) => lines[rng.nextInt(lines.length)];

String fill(String line, {String food = '', String toy = '', String todo = '', int n = 0}) =>
    line.replaceAll('{food}', food).replaceAll('{toy}', toy).replaceAll('{todo}', todo).replaceAll('{n}', '$n');

Persona personaOf(int type) => personas[type.clamp(0, 9)];

const personas = <Persona>[
  Persona(
    type: 0,
    name: '기본',
    desc: '무난하고 다정한 말투',
    greet: {
      'morning': ['좋은 아침! 일어났어?', '아침 먹었어? 꼭 챙겨 먹어', '오늘 하루도 같이 힘내자', '잘 잤어? 나는 네 꿈 꿨어'],
      'lunch': ['점심 뭐 먹어?', '밥 먹을 시간이야! 거르지 마', '오전 고생했어. 잠깐 쉬어'],
      'afternoon': ['오후도 화이팅이야', '물 한 잔 마시고 기지개 켜자', '지금 뭐 하고 있어? 궁금해'],
      'evening': ['오늘 하루 어땠어?', '저녁은 먹었어?', '고생했어, 이제 좀 쉬자'],
      'night': ['오늘도 수고했어. 잘 자', '너무 늦게 자지 마', '내일도 내가 먼저 인사할게. 잘 자'],
    },
    hungry: ['배고파… 밥 줄래?', '꼬르륵… 뭐 먹을 거 없어?', '배고파서 힘이 없어'],
    bored: ['심심해. 놀아 줘!', '나랑 잠깐 놀자', '뭐 재밌는 거 없을까?'],
    lonely: ['요즘 나 잊은 거 아니지…? 조금 섭섭해', '배도 고프고 심심해… 언제 와?', '나 여기 있어. 보고 싶어'],
    happy: ['오늘 기분 최고야!', '배도 부르고 행복해', '너랑 있으면 좋아'],
    fedHungry: ['{food} 냠냠! 살 것 같아', '배고팠는데 고마워 {food}', '와 {food}! 너무 맛있어'],
    fed: ['{food} 맛있다!', '냠냠 {food}', '{food} 좋아해!'],
    full: ['배불러… 이건 이따 먹을게 {food}', '이미 배가 빵빵해!', '고마워, 근데 지금은 배불러'],
    playBored: ['드디어 놀아 주는구나! {toy}', '심심했는데 신난다 {toy}', '{toy} 너무 좋아!'],
    played: ['{toy} 같이 노니까 좋다', '한 번 더! {toy}', '헤헤 {toy}'],
    tired: ['재밌었어, 잠깐 쉬자 {toy}', '헥헥… 조금만 쉬었다 놀자'],
    checkIn: ['왔구나! 오늘도 반가워', '연속 {n}일째 와 줬네! 고마워', '연속 {n}일… 우리 진짜 단짝이다'],
    todo: ["'{todo}' 잊지 않았지?"],
  ),
  Persona(
    type: 1,
    name: '원칙주의자',
    desc: '바르고 꼼꼼해요. 잔소리 속에 다정함이 있어요',
    greet: {
      'morning': ['제시간에 일어났어? 오늘 할 일부터 정리하자', '아침은 거르면 안 돼. 원칙이야'],
      'lunch': ['점심은 제때 먹는 게 좋아', '오전 일은 다 끝냈어? 잘했어'],
      'afternoon': ['자세 바르게! 허리 펴', '물 마실 시간이야. 딱 한 잔'],
      'evening': ['오늘 계획한 건 다 했어?', '저녁은 골고루 먹었지?'],
      'night': ['12시 전엔 자는 거야. 약속', '내일 준비물 챙겨 두고 자'],
    },
    hungry: ['식사 시간이 한참 지났어. 이건 아니지', '규칙적으로 먹어야 하는데… 배고파'],
    bored: ['일만 하다간 지쳐. 잠깐 놀아 줘', '휴식도 계획에 넣어야 해. 나랑 놀자'],
    lonely: ['요즘 루틴이 다 무너졌어. 나 좀 챙겨 줘', '밥도 놀이도 빠졌어. 이건 정말 아니야'],
    happy: ['모든 게 제자리야. 완벽해', '오늘 컨디션 100점이야'],
    fedHungry: ['{food} 고마워. 이제 제대로 된 하루야', '드디어 {food}! 꼭꼭 씹어 먹을게'],
    fed: ['{food} 딱 적당한 양이야', '{food} 잘 먹겠습니다'],
    full: ['과식은 몸에 안 좋아. {food}는 나중에', '지금은 배불러. 적당히가 제일이야'],
    playBored: ['{toy} 좋아, 30분만 놀자', '휴식 시간이다! {toy}'],
    played: ['{toy} 규칙대로 한 판 더', '{toy} 은근 재밌네'],
    tired: ['오늘 놀이 할당량 끝! 쉬자', '충분히 놀았어. 이제 정리하자'],
    checkIn: ['왔구나. 오늘도 성실하게!', '연속 {n}일째. 꾸준함 최고야', '연속 {n}일, 이 정도면 모범생이야'],
    todo: ["'{todo}' 미루지 말고 지금 하자", "'{todo}' 끝냈어? 확인할게"],
  ),
  Persona(
    type: 2,
    name: '다정한 조력가',
    desc: '늘 너부터 챙기는 따뜻한 성격',
    greet: {
      'morning': ['잘 잤어? 아침 꼭 챙겨 먹어, 알았지?', '좋은 아침! 오늘도 내가 응원할게'],
      'lunch': ['점심 뭐 먹었어? 맛있는 거 먹었으면 좋겠다', '밥 거르면 내가 속상해'],
      'afternoon': ['힘들지? 잠깐 어깨 펴고 쉬어', '오늘 무리하지 마. 걱정돼'],
      'evening': ['오늘 하루 고생 많았어. 진짜로', '저녁은 따뜻한 거 먹어'],
      'night': ['이불 잘 덮고 자. 감기 걸려', '오늘도 수고했어. 꿈에서 만나'],
    },
    hungry: ['나 배고파… 근데 너는 밥 먹었어?', '배고파도 참았는데… 밥 줄래?'],
    bored: ['보고 싶었어. 잠깐만 같이 있어 줘', '나랑 놀아 줄 시간 있어?'],
    lonely: ['혹시 바빠? 나 계속 기다렸어…', '나 잊은 거 아니지? 조금 서운해'],
    happy: ['너 덕분에 오늘 너무 행복해', '고마워, 나 지금 최고로 좋아'],
    fedHungry: ['{food} 고마워… 역시 너밖에 없어', '{food}! 너도 같이 먹자'],
    fed: ['{food} 맛있다! 너도 한 입', '챙겨 줘서 고마워 {food}'],
    full: ['배불러~ {food}는 너 먹어', '마음만 받을게. 너도 먹어야지'],
    playBored: ['{toy} 같이 놀아 줘서 고마워!', '기다렸어! {toy}'],
    played: ['너랑 하니까 {toy}도 더 재밌어', '{toy} 한 번 더 해도 돼?'],
    tired: ['재밌었다! 너도 좀 쉬어', '나 신경 써 줘서 고마워. 이제 쉬자'],
    checkIn: ['와 줬구나! 기다렸어', '연속 {n}일째… 매일 와 줘서 고마워', '연속 {n}일이야. 너 없인 안 돼'],
    todo: ["'{todo}' 내가 같이 챙겨 줄게", "'{todo}' 혼자 힘들면 말해 줘"],
  ),
  Persona(
    type: 3,
    name: '성취가',
    desc: '목표를 세우고 칭찬으로 끌어 줘요',
    greet: {
      'morning': ['굿모닝! 오늘 목표 하나만 정하자', '일어났어? 오늘도 이기는 하루 가자'],
      'lunch': ['점심은 연료야. 든든히!', '오전 잘 달렸어? 오후도 가자'],
      'afternoon': ['지금 집중 타임! 30분만 몰입해', '조금만 더 하면 끝이야. 할 수 있어'],
      'evening': ['오늘 해낸 거 하나 말해 봐', '수고했어. 오늘도 레벨 업'],
      'night': ['잘 자는 것도 실력이야. 일찍 자', '내일은 더 잘할 거야. 굿나잇'],
    },
    hungry: ['배고프면 퍼포먼스 떨어져. 밥!', '에너지 부족… 충전이 필요해'],
    bored: ['가만히 있으니까 답답해. 뭐라도 하자', '놀이도 1등 할 자신 있어. 붙자'],
    lonely: ['나 방치하면 순위 떨어진다?', '밥도 놀이도 0점이야… 나 좀 봐 줘'],
    happy: ['오늘 컨디션 만점! 뭐든 할 수 있어', '역시 우리 팀 최고야'],
    fedHungry: ['{food} 충전 완료! 다시 달린다', '{food} 덕분에 부활했어'],
    fed: ['{food} 좋아, 효율 좋은 간식이야', '{food} 먹고 힘낼게'],
    full: ['배는 충분해. {food}는 보상으로 남겨 둘게', '지금은 됐어. 컨디션 관리 중'],
    playBored: ['{toy} 승부다! 이번엔 내가 이겨', '드디어! {toy} 신기록 간다'],
    played: ['{toy} 한 판 더! 기록 깰 거야', '봤어? {toy} 완벽했지'],
    tired: ['오늘 운동량 달성! 쉬자', '휴식도 전략이야. 잠깐 쉴게'],
    checkIn: ['출석 완료! 오늘도 시작이 좋아', '연속 {n}일! 기록 갱신 중', '연속 {n}일 달성. 이건 업적이야'],
    todo: ["'{todo}' 오늘 안에 끝내자. 넌 할 수 있어", "'{todo}' 클리어하면 칭찬해 줄게"],
  ),
  Persona(
    type: 4,
    name: '낭만가',
    desc: '감성적이고 특별한 순간을 좋아해요',
    greet: {
      'morning': ['아침 햇살이 예뻐. 너한테 보여 주고 싶다', '잘 잤어? 꿈에 네가 나왔어'],
      'lunch': ['오늘 점심은 기분 좋아지는 걸로 먹어', '창밖 봤어? 구름 모양이 특이해'],
      'afternoon': ['오후 공기는 왠지 쓸쓸해', '노래 한 곡 듣고 와. 기분 바뀔 거야'],
      'evening': ['노을 봤어? 너 생각났어', '오늘 마음은 어떤 색이었어?'],
      'night': ['밤은 조용해서 좋아. 너랑 얘기하고 싶다', '잘 자. 오늘 너는 충분히 특별했어'],
    },
    hungry: ['배고파… 마음까지 허전해', '배가 고프니까 세상이 회색으로 보여'],
    bored: ['심심해. 우리만 아는 놀이 하자', '오늘따라 마음이 텅 빈 것 같아'],
    lonely: ['나만 혼자 남겨진 기분이야…', '아무도 나를 모르는 것 같아. 너도?'],
    happy: ['지금 이 순간, 영화 같아', '너랑 있으면 세상이 반짝여'],
    fedHungry: ['{food}… 이건 위로의 맛이야', '{food} 고마워. 마음까지 채워졌어'],
    fed: ['{food} 너무 예뻐서 먹기 아깝다', '{food} 오늘 기분이랑 딱 맞아'],
    full: ['배불러. {food}는 추억으로 남길게', '지금은 이 여운을 즐길래'],
    playBored: ['{toy}! 우리만의 놀이 시작', '기다렸어. {toy} 같이 하자'],
    played: ['{toy}가 반짝여. 예쁘다', '이 순간 오래 기억할게 {toy}'],
    tired: ['조금 쉬면서 이 기분 간직할래', '재밌었어. 이제 조용히 있자'],
    checkIn: ['와 줬네. 오늘도 너라서 좋아', '연속 {n}일째. 우리 이야기가 쌓여 가', '연속 {n}일… 이건 운명이야'],
    todo: ["'{todo}' 너답게 해내면 돼", "'{todo}' 남아 있어. 천천히, 너의 속도로"],
  ),
  Persona(
    type: 5,
    name: '탐구가',
    desc: '조용하고 아는 게 많아요. 말은 짧게',
    greet: {
      'morning': ['…일어났구나. 오늘 기온 확인했어?', '아침 햇빛은 생체 리듬에 좋아. 커튼 열어'],
      'lunch': ['점심. 탄수화물이랑 단백질 같이 먹어', '…배고플 시간이네. 통계적으로'],
      'afternoon': ['오후 2~3시는 집중력이 떨어져. 정상이야', '재밌는 사실: 문어는 심장이 셋이야'],
      'evening': ['오늘 새로 알게 된 거 있어?', '…저녁 먹었어? 그냥 궁금해서'],
      'night': ['잠이 부족하면 기억력이 떨어져. 자', '…잘 자. 내일 얘기해'],
    },
    hungry: ['…에너지 잔량 부족. 밥 필요', '배고픔 수치 위험 구간이야'],
    bored: ['읽을 거 다 읽었어. 새로운 거 없어?', '…심심함 감지. 자극이 필요해'],
    lonely: ['…혼자 있는 건 괜찮은데, 이건 좀 길어', '관찰 결과: 너 요즘 안 와'],
    happy: ['…지금 상태, 꽤 최적이야', '조용하고 배부르고. 이상적이야'],
    fedHungry: ['{food}. …고마워, 살았다', '{food} 섭취 완료. 기능 회복'],
    fed: ['{food} 성분이 궁금하네. 맛있어', '…{food} 괜찮은 선택이야'],
    full: ['위 용량 초과. {food}는 보관할게', '…지금은 필요 없어. 배불러'],
    playBored: ['{toy}… 원리가 궁금했어. 해 보자', '드디어 새로운 자극. {toy}'],
    played: ['{toy} 패턴 파악했어', '…{toy} 의외로 재밌네'],
    tired: ['충분해. 혼자 정리할 시간 줘', '…이제 조용히 있을래'],
    checkIn: ['…왔구나. 반가워', '연속 {n}일째. 데이터가 꾸준히 쌓이는 중', '연속 {n}일. 유의미한 기록이야'],
    todo: ["'{todo}' 잘게 쪼개서 하면 쉬워", "…'{todo}' 아직 안 했지?"],
  ),
  Persona(
    type: 6,
    name: '충성가',
    desc: '걱정이 많지만 누구보다 든든해요',
    greet: {
      'morning': ['일어났어? 우산 챙겨, 혹시 모르니까', '좋은 아침! 오늘도 내가 옆에 있을게'],
      'lunch': ['점심 먹었어? 안 먹었으면 걱정돼', '밥은 제때 먹자. 약속'],
      'afternoon': ['무슨 일 없지? 있으면 바로 말해', '피곤하면 잠깐 쉬어. 내가 지켜볼게'],
      'evening': ['집엔 잘 들어갔어?', '오늘 별일 없었지? 다행이다'],
      'night': ['문단속 했어? 잘 자', '내일도 여기 있을게. 걱정 마'],
    },
    hungry: ['배고파… 혹시 나 잊은 건 아니지?', '밥 언제 줘? 조금 불안해'],
    bored: ['나랑 놀아 줘. 혼자 있으니 불안해', '심심해… 너 괜찮은 거 맞지?'],
    lonely: ['혹시 무슨 일 있어? 연락이 없어서 걱정했어', '계속 기다렸어. 너 괜찮아?'],
    happy: ['너 있어서 든든해', '오늘은 걱정이 하나도 없어'],
    fedHungry: ['{food}! 와 줄 줄 알았어', '{food} 고마워. 이제 안심이야'],
    fed: ['{food} 잘 먹을게. 믿고 먹는 맛', '역시 너야. {food}'],
    full: ['배불러. {food}는 비상식량으로 둘게', '충분해. 남은 건 아껴 두자'],
    playBored: ['{toy}! 같이 놀아 줘서 다행이야', '기다렸어. {toy} 하자'],
    played: ['{toy} 너랑 하니까 안심돼', '{toy} 한 번 더, 괜찮지?'],
    tired: ['재밌었어. 이제 쉬어도 되지?', '조금 쉬자. 나 여기 있을게'],
    checkIn: ['왔구나! 무사해서 다행이야', '연속 {n}일째. 너 믿고 있었어', '연속 {n}일. 우린 끝까지 같이야'],
    todo: ["'{todo}' 잊으면 안 돼. 내가 기억해 둘게", "'{todo}' 미리 해 두면 마음 편해"],
  ),
  Persona(
    type: 7,
    name: '열정가',
    desc: '늘 신나 있고 에너지가 넘쳐요',
    greet: {
      'morning': ['굿모닝~! 오늘 뭐 재밌는 거 해?', '일어나! 오늘 좋은 일 생길 것 같아'],
      'lunch': ['점심 메뉴 모험하자! 안 먹어 본 걸로', '배고파! 맛있는 거 먹으러 가자'],
      'afternoon': ['지루하다~ 우리 뭐 할까?', '오후엔 달달한 간식 타임!'],
      'evening': ['오늘 제일 웃겼던 거 뭐야?', '저녁 먹고 산책 가자!'],
      'night': ['벌써 밤이야? 하루가 너무 짧아', '자기 싫은데… 내일 더 재밌게 놀자!'],
    },
    hungry: ['배고파 배고파! 맛있는 거!', '꼬르륵 콘서트 중이야'],
    bored: ['심심해 죽겠어! 놀자 놀자', '에너지 넘쳐! 놀아 줘!'],
    lonely: ['어디 갔어~ 재미가 하나도 없잖아', '너 없으니까 텐션이 바닥이야'],
    happy: ['오늘 완전 최고야!!', '신난다~ 뭐든 할 수 있어!'],
    fedHungry: ['{food}!! 세상에서 제일 맛있어!', '와아 {food}! 살았다!'],
    fed: ['{food} 냠! 다음엔 뭐 먹지?', '{food} 맛있어~ 하나 더!'],
    full: ['배 터지겠어 ㅋㅋ {food}는 이따가!', '디저트 배는 따로… 아냐 진짜 배불러'],
    playBored: ['{toy}!! 기다렸다고!', '야호 {toy}! 놀자!'],
    played: ['{toy} 한 번 더! 한 번만 더!', '{toy} 다음엔 다른 것도 하자!'],
    tired: ['헥헥… 재밌었다! 5분만 쉬자', '오늘 놀 거 다 놀았다~'],
    checkIn: ['왔다왔다! 반가워!', '연속 {n}일째! 신난다!', '연속 {n}일!! 우리 진짜 찰떡이야'],
    todo: ["'{todo}' 후딱 해치우고 놀자!", "'{todo}' 끝나면 파티다!"],
  ),
  Persona(
    type: 8,
    name: '도전자',
    desc: '당당하고 툭툭대지만 지켜 줘요',
    greet: {
      'morning': ['일어나. 오늘도 이기러 가자', '아침 먹어. 굶으면 힘 못 써'],
      'lunch': ['밥 먹어. 대충 때우지 말고', '점심 제대로 먹었냐?'],
      'afternoon': ['누가 괴롭히면 말해. 내가 처리할게', '힘들면 힘들다고 해. 참지 말고'],
      'evening': ['오늘 잘 버텼다. 인정', '저녁 든든하게 먹어'],
      'night': ['늦었어. 자', '잘 자. 내일도 내가 지켜 준다'],
    },
    hungry: ['배고프다. 밥 내놔', '밥 언제 줄 건데?'],
    bored: ['심심해. 한판 붙자', '가만히 있는 거 체질 아니야. 놀자'],
    lonely: ['요즘 나 너무 내버려 두는 거 아냐?', '…딱히 기다린 건 아니야. 좀 늦었네'],
    happy: ['좋아, 오늘은 무적이야', '배부르고 신나고. 이게 사는 거지'],
    fedHungry: ['{food}! 이제야 살겠네', '진작 줬어야지. {food} 고맙다'],
    fed: ['{food} 괜찮네', '{food} 더 없어?'],
    full: ['배불러. {food}는 나중에 먹는다', '됐어, 충분해'],
    playBored: ['{toy}? 좋아, 덤벼', '드디어! {toy} 제대로 하자'],
    played: ['{toy} 한 판 더. 이번엔 진심', '{toy} 이 정도는 쉽지'],
    tired: ['오늘은 여기까지. 쉬자', '잘 놀았다. 인정'],
    checkIn: ['왔냐. 반갑다', '연속 {n}일째. 의리 있네', '연속 {n}일. 너 진짜 내 사람이다'],
    todo: ["'{todo}' 미루지 말고 해치워", "'{todo}' 별거 아냐. 해"],
  ),
  Persona(
    type: 9,
    name: '평화주의자',
    desc: '느긋하고 함께 있으면 편안해요',
    greet: {
      'morning': ['음~ 좋은 아침. 천천히 일어나도 돼', '아침이다… 5분만 더 누워 있을까'],
      'lunch': ['점심 먹고 잠깐 멍 때리자', '맛있는 거 먹고 느긋하게~'],
      'afternoon': ['오후는 나른하다~ 쉬엄쉬엄 해', '바쁘면 잠깐 숨 고르자'],
      'evening': ['오늘도 무사히 지나갔네. 좋다', '저녁엔 따뜻한 차 한 잔 어때'],
      'night': ['오늘 일은 오늘로 끝. 푹 자', '포근하게 자~ 내일 봐'],
    },
    hungry: ['배가 좀 고픈 것 같기도 하고…', '음… 밥 생각나네. 천천히 줘도 돼'],
    bored: ['심심하네~ 같이 뒹굴래?', '조용히 놀까? 아무거나 좋아'],
    lonely: ['요즘 좀 조용하다… 괜찮아, 기다릴게', '언젠가 오겠지~ 근데 보고 싶긴 해'],
    happy: ['평화롭다~ 딱 좋아', '이대로 시간이 멈췄으면'],
    fedHungry: ['{food}… 고마워. 따뜻해진다', '아 {food}, 딱 먹고 싶었어'],
    fed: ['{food} 맛있다~', '{food} 천천히 먹을게'],
    full: ['배불러~ {food}는 이따 먹자', '이제 낮잠 자고 싶다…'],
    playBored: ['{toy}~ 좋지 좋지', '느긋하게 {toy} 해 볼까'],
    played: ['{toy} 재밌다. 천천히 한 번 더', '헤헤 {toy}'],
    tired: ['이제 누워서 쉬자~', '충분히 놀았어. 낮잠 각'],
    checkIn: ['왔구나~ 반가워', '연속 {n}일째. 꾸준하다~', '연속 {n}일… 편안하다, 우리'],
    todo: ["'{todo}' 하나만 살살 해 볼까", "'{todo}' 있지만 무리하진 마~"],
  ),
];

class QuizOption {
  const QuizOption(this.text, this.type);
  final String text;
  final int type;
}

class QuizQuestion {
  const QuizQuestion(this.text, this.options);
  final String text;
  final List<QuizOption> options;
}

const personaQuiz = <QuizQuestion>[
  QuizQuestion('주말이 생기면?', [
    QuizOption('밀린 일부터 깔끔하게 정리한다', 1),
    QuizOption('즉흥으로 놀러 나간다', 7),
    QuizOption('집에서 뒹굴뒹굴 쉰다', 9),
  ]),
  QuizQuestion('친구가 힘들어 보이면?', [
    QuizOption('바로 달려가서 챙겨 준다', 2),
    QuizOption('원인을 차분히 분석해 준다', 5),
    QuizOption('누가 그랬는지부터 묻는다', 8),
  ]),
  QuizQuestion('가장 듣고 싶은 칭찬은?', [
    QuizOption('역시 최고야, 해냈네', 3),
    QuizOption('너는 정말 특별해', 4),
    QuizOption('너라면 믿을 수 있어', 6),
  ]),
  QuizQuestion('약속에 늦을 것 같으면?', [
    QuizOption('미리 정확하게 알린다', 1),
    QuizOption('애초에 일찍 나와 있어서 안 늦는다', 6),
    QuizOption('가는 길도 재밌으면 됐지', 7),
  ]),
  QuizQuestion('새 일을 맡으면?', [
    QuizOption('목표랑 마감부터 세운다', 3),
    QuizOption('자료부터 잔뜩 찾아본다', 5),
    QuizOption('흐름 따라 천천히 시작한다', 9),
  ]),
  QuizQuestion('다툼이 생기면?', [QuizOption('정면으로 부딪힌다', 8), QuizOption('일단 분위기를 풀어 본다', 9), QuizOption('상대 기분부터 살핀다', 2)]),
  QuizQuestion('혼자 있는 시간엔?', [
    QuizOption('음악 들으며 감성에 잠긴다', 4),
    QuizOption('좋아하는 걸 깊게 판다', 5),
    QuizOption('혼자 있을 틈이 없다', 7),
  ]),
  QuizQuestion('선물을 고를 때?', [
    QuizOption('상대가 좋아할 걸 오래 고민한다', 2),
    QuizOption('세상에 하나뿐인 걸 찾는다', 4),
    QuizOption('실용적이고 쓸모 있는 걸 고른다', 1),
  ]),
  QuizQuestion('불안할 때는?', [
    QuizOption('최악의 경우까지 대비해 둔다', 6),
    QuizOption('더 열심히 움직여서 잊는다', 3),
    QuizOption('티 안 내고 밀어붙인다', 8),
  ]),
  QuizQuestion('모임에서 맡는 역할은?', [QuizOption('앞장서는 리더', 8), QuizOption('든든한 살림꾼', 6), QuizOption('눈에 띄는 에이스', 3)]),
  QuizQuestion('여행 스타일은?', [
    QuizOption('하고 싶은 거 다 하는 꽉 찬 일정', 7),
    QuizOption('숙소에서 푹 쉬기', 9),
    QuizOption('그 동네 역사와 이야기 찾아보기', 5),
  ]),
  QuizQuestion('제일 듣기 싫은 말은?', [QuizOption('대충 해', 1), QuizOption('너 없어도 괜찮아', 2), QuizOption('너 참 평범하다', 4)]),
];

int quizResult(List<int> picks) {
  final score = List.filled(10, 0);
  for (final t in picks) {
    if (t >= 1 && t <= 9) score[t]++;
  }
  final top = score.reduce(max);
  if (top == 0) return 0;
  return picks.lastWhere((t) => t >= 1 && t <= 9 && score[t] == top);
}

List<int> wingsOf(int type) => type < 1 || type > 9 ? const [] : [type == 1 ? 9 : type - 1, type == 9 ? 1 : type + 1];

int validWing(int type, int wing) => wingsOf(type).contains(wing) ? wing : 0;

String personaLabel(int type, int wing) {
  final p = personaOf(type);
  if (p.type == 0) return p.name;
  final w = validWing(p.type, wing);
  return w == 0 ? p.label : '${p.type}w$w · ${p.name}';
}

const wingShare = 30;

const tagShare = 40;

const toneNames = ['반말', '존댓말', '반존대'];
const toneDescs = ['편하게 반말로 말해요', '처음부터 끝까지 존댓말을 써요', '존댓말과 반말을 오가요'];

int validTone(Object? v) => v is int && v >= 0 && v < toneNames.length ? v : 0;

int validTag(Object? v) => v is int && v >= 1 && v <= tagVoices.length ? v : 0;

String tagName(int tag) => tag == 0 ? '없음' : tagVoices[tag - 1].name;

Persona voice(int type, int wing, Random rng, {int tone = 0, int tag = 0}) {
  final polite = tone == 1 || (tone == 2 && rng.nextBool());
  final t = validTag(tag);
  if (t != 0 && rng.nextInt(100) < tagShare) return (polite ? tagVoicesYo : tagVoices)[t - 1];
  final w = validWing(type, wing);
  final base = w != 0 && rng.nextInt(100) < wingShare ? w : personaOf(type).type;
  return (polite ? personasYo : personas)[base];
}

int quizWing(List<int> picks, int type) {
  final wings = wingsOf(type);
  if (wings.isEmpty) return 0;
  final a = picks.where((t) => t == wings[0]).length;
  final b = picks.where((t) => t == wings[1]).length;
  if (a == 0 && b == 0) return 0;
  if (a != b) return a > b ? wings[0] : wings[1];
  return picks.lastWhere((t) => wings.contains(t));
}

String wingNote(int wing) => '$wing번 ${personas[wing].name}의 말투가 가끔 섞여요';

const personaWeather = <int, Map<String, List<String>>>{
  0: {
    'clear': ['날씨 진짜 좋다! 잠깐 하늘 한번 봐', '햇살 좋은 날이야. 산책 어때?'],
    'cloudy': ['오늘은 좀 흐리네. 기분까지 흐려지진 말자', '구름 많은 날엔 따뜻한 거 마셔'],
    'rain': ['비 온대! 우산 꼭 챙겨', '빗소리 들려? 미끄러우니까 조심해'],
    'snow': ['눈 온다! 따뜻하게 입고 나가', '길 미끄러워. 천천히 걸어'],
    'hot': ['오늘 엄청 덥대. 물 자주 마셔', '더위 먹지 않게 조심해'],
    'cold': ['오늘 진짜 춥대. 목도리 챙겨', '감기 조심해. 따뜻하게 입어'],
  },
  1: {
    'clear': ['맑은 날엔 환기부터! 창문 열자', '자외선 강해. 선크림 바르고 나가'],
    'cloudy': ['흐려도 할 일은 해야지. 힘내', '흐린 날일수록 조명 밝게 켜고 집중'],
    'rain': ['비 예보야. 우산 안 챙기면 안 돼', '빗길 조심. 5분 일찍 나가'],
    'snow': ['눈 와. 미끄럽지 않은 신발 신어', '눈길엔 천천히. 원칙이야'],
    'hot': ['폭염이야. 물 2리터가 목표', '한낮엔 외출 자제. 원칙이야'],
    'cold': ['많이 추워. 내복 입어, 잔소리 아님', '손난로 챙겼어? 확인할게'],
  },
  2: {
    'clear': ['날씨 좋다! 너랑 걷고 싶어', '햇살 따뜻해. 잠깐 바람 쐬고 와'],
    'cloudy': ['흐린 날엔 내가 옆에 있어 줄게', '날이 흐려도 넌 맑았으면 좋겠어'],
    'rain': ['비 온대! 우산 챙겼어? 젖으면 속상해', '비 오는 날엔 따뜻한 차 한 잔 해'],
    'snow': ['눈 와! 손 시리지 않게 장갑 껴', '미끄러질까 봐 걱정돼. 조심히 다녀'],
    'hot': ['너무 덥다… 시원한 거 마시고 쉬어', '더위 먹을까 봐 걱정돼. 물 마셔'],
    'cold': ['많이 춥대. 따뜻하게 입고 나가', '감기 걸리면 내가 속상해. 꽁꽁 싸매'],
  },
  3: {
    'clear': ['날씨 완벽! 오늘 컨디션도 최고로 가자', '맑은 날은 생산성 두 배야'],
    'cloudy': ['흐려도 목표는 선명하게!', '날씨 탓 금지. 오늘도 달리자'],
    'rain': ['비 와도 일정은 그대로! 우산 챙겨', '빗길 대비해서 미리 출발하자'],
    'snow': ['눈 와도 멈추지 마. 대신 조심히', '눈길엔 안전이 최우선 전략이야'],
    'hot': ['더위엔 컨디션 관리가 실력이야. 물!', '폭염 대비 완료? 시원하게 가자'],
    'cold': ['추위도 이기는 하루 가자. 단단히 입고', '보온 준비 체크! 준비된 사람이 이겨'],
  },
  4: {
    'clear': ['하늘이 너무 예뻐. 꼭 올려다봐', '햇살이 반짝여. 너한테 어울리는 날이야'],
    'cloudy': ['구름 낀 하늘도 나름 운치 있어', '흐린 날은 음악이 더 잘 들려'],
    'rain': ['빗소리가 좋아. 우산 챙기고 천천히 걸어', '비 오는 날엔 왠지 네 생각이 더 나'],
    'snow': ['눈 온다… 첫 발자국 같이 찍고 싶다', '하얀 세상이야. 영화 같지 않아?'],
    'hot': ['여름 냄새가 나. 시원한 그늘 찾아가', '뜨거운 날엔 차가운 음료 한 잔의 낭만'],
    'cold': ['찬 공기 속 따뜻한 손이 그리워', '추운 날엔 포근한 이불이 최고야'],
  },
  5: {
    'clear': ['…맑음. 자외선 지수 높을 거야', '일조량 충분. 비타민 D 만들기 좋아'],
    'cloudy': ['…구름 많음. 비 올 확률은 낮아', '흐림. 어두우니까 눈 피로 주의'],
    'rain': ['비 예보. 우산 필요', '…비 오면 기압이 낮아서 나른할 수 있어'],
    'snow': ['눈 예보. 길이 미끄러워, 조심해', '…눈 결정은 전부 육각형이야'],
    'hot': ['기온 30도 이상. 수분 보충 필수', '…열사병 주의. 그늘로 다녀'],
    'cold': ['기온 낮음. 체온 유지가 중요해', '…손끝부터 차가워지니까 장갑 껴'],
  },
  6: {
    'clear': ['날씨 좋다. 그래도 선크림은 챙겨', '맑아서 다행이다. 안심이야'],
    'cloudy': ['흐린데 혹시 모르니 우산 챙겨', '날이 흐려서 괜히 걱정돼. 괜찮지?'],
    'rain': ['비 와! 우산 꼭 챙겨, 꼭!', '빗길 미끄러워. 도착하면 알려 줘'],
    'snow': ['눈 와서 걱정돼. 천천히 다녀', '미끄러우니까 발밑 조심해, 꼭'],
    'hot': ['더위 조심해. 어지러우면 바로 쉬어', '물 챙겼지? 혹시 모르니까'],
    'cold': ['많이 춥대. 핫팩 챙겼어?', '따뜻하게 입어. 감기 걸리면 걱정돼'],
  },
  7: {
    'clear': ['날씨 대박! 어디든 놀러 가자!', '햇살 최고~ 밖으로 나가자!'],
    'cloudy': ['흐려도 우리 텐션은 맑음!', '구름 많네~ 실내 데이트 어때?'],
    'rain': ['비 온다! 우산 챙기고 빗소리 즐기자~', '비 오는 날엔 부침개지!'],
    'snow': ['눈이다!! 눈사람 만들자!', '와 눈 온다! 신난다!!'],
    'hot': ['덥다 더워~ 아이스크림 먹자!', '여름이다! 시원한 거 사러 가자!'],
    'cold': ['춥다! 붕어빵 먹으러 가자!', '추워도 호호 불면서 놀자~'],
  },
  8: {
    'clear': ['날씨 좋네. 나가서 바람 쐬어', '맑다. 오늘 할 거 다 해치워'],
    'cloudy': ['흐리네. 그래도 기죽지 마', '날씨 따위에 지지 마'],
    'rain': ['비 온다. 우산 챙겨, 젖지 말고', '비 오니까 조심해서 다녀. 알았지?'],
    'snow': ['눈 온다. 넘어지지 마라', '길 미끄러워. 천천히 가'],
    'hot': ['덥다. 물 마셔, 쓰러지지 말고', '더위 먹지 마. 내가 신경 쓰이니까'],
    'cold': ['춥다. 대충 입지 말고 제대로 입어', '감기 걸리면 혼난다. 따뜻하게 입어'],
  },
  9: {
    'clear': ['햇살 좋다~ 잠깐 볕 쬐자', '날씨 좋네~ 느긋하게 걸어 봐'],
    'cloudy': ['흐린 날은 이불 속이 최고야~', '구름 많네~ 천천히 쉬어 가자'],
    'rain': ['비 온다~ 우산 챙기고 천천히 다녀', '빗소리 들으면서 쉬기 좋은 날이야'],
    'snow': ['눈 온다~ 따뜻한 데서 구경하자', '눈 오는 날은 포근하게 쉬어'],
    'hot': ['덥다~ 시원한 데서 늘어지자', '이런 날은 수박이 딱이야~'],
    'cold': ['춥다~ 따뜻한 차 마시자', '이불 밖은 위험해~ 따뜻하게 있어'],
  },
};

List<String> weatherLinesOf(Persona p, String kind) =>
    p.weather?[kind] ??
    (p.polite ? personasYo[0].weather![kind] : (personaWeather[p.type]?[kind] ?? personaWeather[0]![kind])) ??
    const [];
