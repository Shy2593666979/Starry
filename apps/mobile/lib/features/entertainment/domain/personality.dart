import 'dart:math';

part 'personality_questions.dart';

typedef Prompt = (String, List<(String, String)>);

const questionBank = <Prompt>[
  ..._interactionPlanning,
  ..._observationDecision,
  ..._interactionDecision,
  ..._observationPlanning,
];

class PersonalityDeck {
  PersonalityDeck({Random? random}) : _random = random ?? Random();
  final Random _random;
  Set<String> _previous = {};

  List<Prompt> draw() {
    final round = <Prompt>[];
    void pick(List<Prompt> pool, int count) {
      final available = pool.where((q) => !_previous.contains(q.$1)).toList()
        ..shuffle(_random);
      for (final (title, options) in available.take(count)) {
        round.add((title, [...options]..shuffle(_random)));
      }
    }

    // Each axis appears in one three-question and one two-question pool.
    pick(_interactionPlanning, 3);
    pick(_observationDecision, 3);
    pick(_interactionDecision, 2);
    pick(_observationPlanning, 2);
    _previous = round.map((q) => q.$1).toSet();
    return round..shuffle(_random);
  }
}

const portraits = {
  'ISTJ': ('山径守望者', '把复杂的事拆成一步步能走的路，是你让身边人安心的方式。', '偶尔把一个空白下午留给意外。'),
  'ISFJ': ('暖灯守护者', '你会记住别人随口提过的小事，在需要的时候悄悄补上。', '照顾大家之前，也问问自己想要什么。'),
  'INFJ': ('月光倾听者', '你很在意一句话背后的心情，也愿意陪朋友把模糊的愿望慢慢说清。', '不用每次都猜，直接问一句也很温柔。'),
  'INTJ': ('星图规划师', '你喜欢先看清事情会走向哪里，再安排眼前最值得做的一步。', '让伙伴早点看到你的草稿，可能会有惊喜。'),
  'ISTP': ('林间巧匠', '比起长篇讨论，你更愿意自己试一遍，找出最省力的解法。', '把试出来的窍门也分享给好奇的人吧。'),
  'ISFP': ('微风收藏家', '一段旋律、一抹晚霞，常常比热闹的安排更能打动你。', '试着邀请朋友一起看看你喜欢的风景。'),
  'INFP': ('云朵造梦家', '你喜欢在安静里琢磨心事，也总能从日常里想出新的可能。', '给最喜欢的一个想法留出十分钟，先做一小步。'),
  'INTP': ('深空研究员', '一个有意思的疑问就能让你沉浸很久，你享受亲手把线索串起来。', '偶尔先交出一个可用的答案，再继续探索。'),
  'ESTP': ('追风行动派', '遇到新鲜事，你喜欢带大家直接上手，在现场找到突破口。', '出发前给慢热的伙伴一点准备时间。'),
  'ESFP': ('晴日气氛家', '你很会抓住眼前的小快乐，把普通的一次碰面变得值得回味。', '也给自己留一点不用活跃气氛的时间。'),
  'ENFP': ('星火探险家', '和别人聊着聊着，你就会冒出新点子，也愿意拉着大家一起尝试。', '挑一个最想实现的点子，给它定个小约定。'),
  'ENTP': ('灵感发明家', '你享受观点碰撞，尤其喜欢把一个习以为常的问题换个问法。', '抛出新问题之前，先听完对方的答案。'),
  'ESTJ': ('山野领队', '当一群人拿不定主意，你会理清条件，让大家知道下一步怎么走。', '做决定前听听最安静的那个人。'),
  'ESFJ': ('暖阳召集人', '你会主动把大家聚在一起，从时间到口味都尽量照顾周全。', '下一次聚会也让别人为你安排一次。'),
  'ENFJ': ('晨光引路人', '你擅长把大家的愿望拼成共同的目标，让每个人都觉得自己有一席之地。', '留一点空间，让同伴用自己的方式参与。'),
  'ENTJ': ('远航掌舵人', '你喜欢把大胆的设想变成清晰的行动，也乐于带着团队一起推进。', '行程排满之前，给不同的意见留个位置。'),
};
const axes = [
  ('E', 'I', '互动充电', '独处充电'),
  ('S', 'N', '关注细节', '探索可能'),
  ('T', 'F', '分析权衡', '感受共鸣'),
  ('J', 'P', '提前规划', '随性应变')
];

class PersonalityResult {
  final votes = <String, int>{};
  PersonalityResult(List<Prompt> prompts, List<int> answers) {
    if (prompts.length != 10 ||
        answers.length != prompts.length ||
        answers.any((a) => a < 0 || a > 3)) {
      throw ArgumentError('请完成全部题目');
    }
    for (var i = 0; i < answers.length; i++) {
      for (final letter in prompts[i].$2[answers[i]].$2.split('')) {
        votes.update(letter, (n) => n + 1, ifAbsent: () => 1);
      }
    }
  }
  String get code =>
      axes.map((a) => (votes[a.$1] ?? 0) > 2 ? a.$1 : a.$2).join();
}
