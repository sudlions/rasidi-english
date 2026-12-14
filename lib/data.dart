import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

const Map<int, String> levelNames = {
  1: 'متوسط B1',
  2: 'فوق المتوسط B2',
  3: 'متقدم C1',
  4: 'احترافي C2',
};

const Map<String, String> domainNames = {
  'general': 'عام',
  'feelings': 'مشاعر وشخصية',
  'daily': 'حياة يومية وسفر',
  'business': 'أعمال ومال',
  'tech': 'تقنية وحاسوب',
  'health': 'صحة وطب',
  'science': 'علوم',
  'law': 'قانون وسياسة',
  'society': 'مجتمع وثقافة',
  'education': 'تعليم وفكر',
  'environment': 'بيئة وطبيعة',
  'media': 'إعلام وفنون',
  'phrasal': 'أفعال مركبة وتعابير',
};

const Map<String, String> posNames = {
  'n': 'اسم',
  'v': 'فعل',
  'adj': 'صفة',
  'adv': 'ظرف',
  'phr': 'تعبير',
  'prep': 'حرف جر',
  'conj': 'أداة ربط',
};

/// فترات المراجعة المتباعدة بالأيام حسب الصندوق
const List<int> intervals = [1, 2, 4, 7, 15, 30, 60, 120];

class Word {
  final String key;
  final int level;
  final String domain;
  final String en;
  final String pos;
  final String ar;
  final String ex;
  const Word(this.key, this.level, this.domain, this.en, this.pos, this.ar, this.ex);
}

class CardState {
  int box;
  String due;
  int seen;
  int wrong;
  bool known;
  String learnedOn;
  CardState({
    required this.box,
    required this.due,
    this.seen = 0,
    this.wrong = 0,
    this.known = false,
    required this.learnedOn,
  });

  Map<String, dynamic> toJson() =>
      {'b': box, 'd': due, 's': seen, 'w': wrong, 'k': known, 'l': learnedOn};

  factory CardState.fromJson(Map<String, dynamic> j) => CardState(
        box: (j['b'] ?? 0) as int,
        due: (j['d'] ?? '') as String,
        seen: (j['s'] ?? 0) as int,
        wrong: (j['w'] ?? 0) as int,
        known: (j['k'] ?? false) as bool,
        learnedOn: (j['l'] ?? '') as String,
      );
}

String dayStr(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String todayStr() => dayStr(DateTime.now());

String addDays(String day, int n) {
  final d = DateTime.parse(day);
  return dayStr(DateTime(d.year, d.month, d.day + n));
}

class Store extends ChangeNotifier {
  List<Word> words = [];
  final Map<String, Word> byKey = {};
  Map<String, CardState> progress = {};

  // الإعدادات
  bool onboarded = false;
  int startLevel = 1;
  Set<String> domains = domainNames.keys.toSet();
  int dailyCount = 10;
  double speechRate = 0.45;
  bool autoSpeak = true;
  String startDate = todayStr();
  int yearGoal = 3500;

  // خطة اليوم والسجل
  String planDay = '';
  List<String> plan = [];
  Map<String, int> history = {}; // كلمات جديدة لكل يوم
  Map<String, int> reviewHistory = {}; // مراجعات لكل يوم

  SharedPreferences? _prefs;

  Future<void> load() async {
    for (final domain in domainNames.keys) {
      for (final suffix in const ['', '_2', '_3', '_4']) {
        String text;
        try {
          text = await rootBundle.loadString('assets/words/$domain$suffix.txt');
        } catch (_) {
          continue;
        }
        _parse(domain, text);
      }
    }
    // ترتيب ثابت: حسب المستوى ثم خلط ثابت لتنويع المجالات
    final rnd = Random(2027);
    final byLevel = <int, List<Word>>{};
    for (final w in words) {
      byLevel.putIfAbsent(w.level, () => []).add(w);
    }
    final ordered = <Word>[];
    for (final lvl in byLevel.keys.toList()..sort()) {
      final list = byLevel[lvl]!..shuffle(rnd);
      ordered.addAll(list);
    }
    words = ordered;

    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString('state');
    if (raw != null) {
      try {
        _fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {}
    }
    ensurePlan();
  }

  void _parse(String domain, String text) {
    int level = 1;
    for (var line in const LineSplitter().convert(text)) {
      line = line.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('##')) {
        level = int.tryParse(line.substring(2).trim()) ?? level;
        continue;
      }
      if (line.startsWith('#')) continue;
      final p = line.split('|');
      if (p.length < 3) continue;
      final en = p[0].trim();
      final key = en.toLowerCase();
      if (byKey.containsKey(key)) continue;
      final w = Word(key, level, domain, en, p[1].trim(), p[2].trim(),
          p.length > 3 ? p[3].trim() : '');
      byKey[key] = w;
      words.add(w);
    }
  }

  void _fromJson(Map<String, dynamic> j) {
    onboarded = (j['onboarded'] ?? false) as bool;
    startLevel = (j['startLevel'] ?? 1) as int;
    final d = j['domains'];
    if (d is List) domains = d.map((e) => e.toString()).toSet();
    dailyCount = (j['dailyCount'] ?? 10) as int;
    speechRate = ((j['speechRate'] ?? 0.45) as num).toDouble();
    autoSpeak = (j['autoSpeak'] ?? true) as bool;
    startDate = (j['startDate'] ?? todayStr()) as String;
    yearGoal = (j['yearGoal'] ?? 3500) as int;
    planDay = (j['planDay'] ?? '') as String;
    plan = ((j['plan'] ?? []) as List).map((e) => e.toString()).toList();
    history = ((j['history'] ?? {}) as Map)
        .map((k, v) => MapEntry(k.toString(), (v as num).toInt()));
    reviewHistory = ((j['reviewHistory'] ?? {}) as Map)
        .map((k, v) => MapEntry(k.toString(), (v as num).toInt()));
    progress = ((j['progress'] ?? {}) as Map).map((k, v) => MapEntry(
        k.toString(), CardState.fromJson(Map<String, dynamic>.from(v as Map))));
  }

  Map<String, dynamic> _toJson() => {
        'onboarded': onboarded,
        'startLevel': startLevel,
        'domains': domains.toList(),
        'dailyCount': dailyCount,
        'speechRate': speechRate,
        'autoSpeak': autoSpeak,
        'startDate': startDate,
        'yearGoal': yearGoal,
        'planDay': planDay,
        'plan': plan,
        'history': history,
        'reviewHistory': reviewHistory,
        'progress': progress.map((k, v) => MapEntry(k, v.toJson())),
      };

  Future<void> save() async {
    notifyListeners();
    await _prefs?.setString('state', jsonEncode(_toJson()));
  }

  // ---------- الخطة اليومية ----------

  Iterable<Word> _candidates(Set<String> exclude) => words.where((w) =>
      w.level >= startLevel &&
      domains.contains(w.domain) &&
      !progress.containsKey(w.key) &&
      !exclude.contains(w.key));

  void ensurePlan() {
    final t = todayStr();
    if (planDay == t && plan.isNotEmpty) return;
    planDay = t;
    plan = _pickNew(dailyCount, {});
    save();
  }

  List<String> _pickNew(int n, Set<String> exclude) {
    // نأخذ من أقل مستوى متاح، مع تنويع المجالات
    final cands = _candidates(exclude).toList();
    if (cands.isEmpty) return [];
    final minLevel = cands.map((w) => w.level).reduce(min);
    final pool = cands.where((w) => w.level <= minLevel + 0).toList();
    final result = <String>[];
    final used = <String, int>{};
    for (final w in pool) {
      if (result.length >= n) break;
      final c = used[w.domain] ?? 0;
      if (c >= 3) continue; // لا أكثر من 3 كلمات من مجال واحد في اليوم
      used[w.domain] = c + 1;
      result.add(w.key);
    }
    if (result.length < n) {
      for (final w in cands) {
        if (result.length >= n) break;
        if (!result.contains(w.key)) result.add(w.key);
      }
    }
    return result;
  }

  /// يعيد بناء خطة اليوم بعد تغيير الإعدادات (يحافظ على ما تم تعلمه اليوم)
  void rebuildPlan() {
    final learnedToday = plan.where((k) => progress.containsKey(k)).toList();
    final need = max(0, dailyCount - learnedToday.length);
    plan = [...learnedToday, ..._pickNew(need, learnedToday.toSet())];
    planDay = todayStr();
    save();
  }

  List<String> get pendingToday =>
      plan.where((k) => !progress.containsKey(k) && byKey.containsKey(k)).toList();

  List<String> get learnedToday => plan
      .where((k) => progress.containsKey(k) && !(progress[k]!.known))
      .toList();

  void learn(String key) {
    final t = todayStr();
    progress[key] = CardState(box: 0, due: addDays(t, 1), learnedOn: t, seen: 1);
    history[t] = (history[t] ?? 0) + 1;
    save();
  }

  /// كلمة أعرفها مسبقاً: تُحسب ضمن رصيدي وتُستبدل بكلمة جديدة
  void markKnown(String key) {
    final t = todayStr();
    progress[key] = CardState(
        box: intervals.length - 1,
        due: addDays(t, 180),
        learnedOn: t,
        known: true);
    final idx = plan.indexOf(key);
    final repl = _pickNew(1, plan.toSet());
    if (repl.isNotEmpty) {
      if (idx >= 0) {
        plan.insert(idx + 1, repl.first);
      } else {
        plan.add(repl.first);
      }
    }
    save();
  }

  /// كلمات إضافية اليوم لمن يريد المزيد
  void addExtra(int n) {
    plan.addAll(_pickNew(n, plan.toSet()));
    save();
  }

  // ---------- المراجعة المتباعدة ----------

  List<String> get dueReviews {
    final t = todayStr();
    final list = progress.entries
        .where((e) => !e.value.known && e.value.due.compareTo(t) <= 0 && byKey.containsKey(e.key))
        .map((e) => e.key)
        .toList();
    list.sort((a, b) => progress[a]!.due.compareTo(progress[b]!.due));
    return list;
  }

  void review(String key, bool correct) {
    final c = progress[key];
    if (c == null) return;
    final t = todayStr();
    c.seen++;
    if (correct) {
      c.box = min(c.box + 1, intervals.length - 1);
      c.due = addDays(t, intervals[c.box]);
    } else {
      c.wrong++;
      c.box = 0;
      c.due = addDays(t, 1);
    }
    reviewHistory[t] = (reviewHistory[t] ?? 0) + 1;
    save();
  }

  // ---------- الإحصائيات ----------

  int get totalKnown => progress.length;
  int get studied => progress.values.where((c) => !c.known).length;
  int get mastered => progress.values.where((c) => c.known || c.box >= 4).length;

  int countLevel(int lvl) =>
      progress.keys.where((k) => byKey[k]?.level == lvl).length;
  int totalLevel(int lvl) => words.where((w) => w.level == lvl).length;

  int get streak {
    int s = 0;
    var d = todayStr();
    bool active(String day) =>
        (history[day] ?? 0) > 0 || (reviewHistory[day] ?? 0) > 0;
    if (!active(d)) d = addDays(d, -1); // اليوم لم ينتهِ بعد
    while (active(d)) {
      s++;
      d = addDays(d, -1);
    }
    return s;
  }

  String get goalDate => addDays(startDate, 365);

  int get daysLeft {
    final diff = DateTime.parse(goalDate).difference(DateTime.parse(todayStr())).inDays;
    return max(0, diff);
  }

  /// توقع الرصيد بنهاية السنة إذا استمر بنفس المعدل اليومي
  int get projected => totalKnown + daysLeft * dailyCount;

  Future<void> resetAll() async {
    progress = {};
    history = {};
    reviewHistory = {};
    plan = [];
    planDay = '';
    startDate = todayStr();
    onboarded = false;
    await save();
    ensurePlan();
  }

  List<Word> distractors(Word w, int n, Random rnd) {
    final sameLevel = words.where((x) => x.key != w.key && x.level == w.level && x.pos == w.pos).toList();
    final pool = sameLevel.length >= n ? sameLevel : words.where((x) => x.key != w.key).toList();
    pool.shuffle(rnd);
    final out = <Word>[];
    for (final x in pool) {
      if (out.length >= n) break;
      if (x.ar == w.ar || out.any((o) => o.ar == x.ar)) continue;
      out.add(x);
    }
    return out;
  }
}
