import 'dart:math';

import 'package:flutter/material.dart';

import 'data.dart';
import 'speaker.dart';

// ======================= عناصر مشتركة =======================

class EnText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final TextAlign? align;
  const EnText(this.text, {super.key, this.style, this.align});
  @override
  Widget build(BuildContext context) => Text(text,
      textDirection: TextDirection.ltr, style: style, textAlign: align);
}

class SpeakButton extends StatelessWidget {
  final String text;
  final bool slow;
  final double size;
  const SpeakButton(this.text, {super.key, this.slow = false, this.size = 24});
  @override
  Widget build(BuildContext context) => IconButton(
        iconSize: size,
        tooltip: slow ? 'نطق بطيء' : 'استمع',
        icon: Icon(slow ? Icons.slow_motion_video : Icons.volume_up_rounded),
        onPressed: () => Speaker.speak(text, slow: slow),
      );
}

class Pill extends StatelessWidget {
  final String text;
  final Color? color;
  const Pill(this.text, {super.key, this.color});
  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: c.withOpacity(0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

Color levelColor(int lvl) => const {
      1: Color(0xFF2E7D32),
      2: Color(0xFF1565C0),
      3: Color(0xFF6A1B9A),
      4: Color(0xFFC62828),
    }[lvl] ??
    Colors.grey;

void showWordSheet(BuildContext context, Word w, Store store) {
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (_) => Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: WordBody(word: w, store: store),
      ),
    ),
  );
}

class WordBody extends StatelessWidget {
  final Word word;
  final Store store;
  const WordBody({super.key, required this.word, required this.store});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final w = word;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(spacing: 8, runSpacing: 6, children: [
          Pill(levelNames[w.level] ?? '', color: levelColor(w.level)),
          Pill(domainNames[w.domain] ?? w.domain, color: t.colorScheme.secondary),
          if (posNames[w.pos] != null) Pill(posNames[w.pos]!, color: t.colorScheme.tertiary),
        ]),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SpeakButton(w.en, slow: true),
            Flexible(
              child: EnText(w.en,
                  align: TextAlign.center,
                  style: t.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold)),
            ),
            SpeakButton(w.en, size: 32),
          ],
        ),
        const SizedBox(height: 10),
        Text(w.ar,
            textAlign: TextAlign.center,
            style: t.textTheme.headlineSmall?.copyWith(color: t.colorScheme.primary)),
        if (w.ex.isNotEmpty) ...[
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: t.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(children: [
              Expanded(
                child: EnText(w.ex,
                    style: t.textTheme.titleMedium?.copyWith(fontStyle: FontStyle.italic)),
              ),
              SpeakButton(w.ex),
            ]),
          ),
        ],
      ],
    );
  }
}

// ======================= الهيكل الرئيسي =======================

class HomeShell extends StatefulWidget {
  final Store store;
  const HomeShell({super.key, required this.store});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.store.ensurePlan();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final pages = [TodayTab(store: s), LibraryTab(store: s), StatsTab(store: s)];
    final titles = ['خطة اليوم', 'المكتبة', 'إنجازي'];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[tab]),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => SettingsScreen(store: s))),
          ),
        ],
      ),
      body: pages[tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today), label: 'اليوم'),
          const NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'المكتبة'),
          NavigationDestination(
              icon: Badge(
                isLabelVisible: s.streak > 0,
                label: Text('${s.streak}'),
                child: const Icon(Icons.insights_outlined),
              ),
              selectedIcon: const Icon(Icons.insights),
              label: 'إنجازي'),
        ],
      ),
    );
  }
}

// ======================= تبويب اليوم =======================

class TodayTab extends StatelessWidget {
  final Store store;
  const TodayTab({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final s = store;
    final t = Theme.of(context);
    final pending = s.pendingToday;
    final learned = s.learnedToday;
    final due = s.dueReviews;
    final goalPct = (s.totalKnown / s.yearGoal).clamp(0.0, 1.0);
    final todayPct = s.plan.isEmpty ? 1.0 : (s.plan.length - pending.length) / s.plan.length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // بطاقة الهدف السنوي
        Card(
          color: t.colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.flag_rounded),
                const SizedBox(width: 8),
                Text('هدف السنة', style: t.textTheme.titleMedium),
                const Spacer(),
                const Icon(Icons.local_fire_department, color: Colors.deepOrange),
                Text(' ${s.streak} يوم'),
              ]),
              const SizedBox(height: 12),
              Text('${s.totalKnown} / ${s.yearGoal} كلمة',
                  style: t.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(value: goalPct, minHeight: 10),
              ),
              const SizedBox(height: 8),
              Text('باقي ${s.daysLeft} يوماً · إذا التزمت بـ ${s.dailyCount} كلمات يومياً سيصبح رصيدك ≈ ${s.projected} كلمة',
                  style: t.textTheme.bodySmall),
            ]),
          ),
        ),
        const SizedBox(height: 12),

        // درس اليوم
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.auto_stories),
                const SizedBox(width: 8),
                Text('كلمات اليوم الجديدة', style: t.textTheme.titleMedium),
                const Spacer(),
                Text('${s.plan.length - pending.length}/${s.plan.length}'),
              ]),
              const SizedBox(height: 10),
              LinearProgressIndicator(value: todayPct),
              const SizedBox(height: 14),
              if (s.plan.isEmpty)
                const Text('أنهيت كل الكلمات في المستويات والمجالات المختارة! أضف مجالات من الإعدادات.')
              else if (pending.isNotEmpty)
                FilledButton.icon(
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(pending.length == s.plan.length ? 'ابدأ درس اليوم' : 'أكمل الدرس (${pending.length} متبقية)'),
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => LearnScreen(store: s))),
                )
              else ...[
                Text('أحسنت! أنهيت كلمات اليوم 🎉', style: t.textTheme.titleSmall),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  if (learned.length >= 2)
                    FilledButton.icon(
                      icon: const Icon(Icons.quiz_outlined),
                      label: const Text('اختبر نفسك في كلمات اليوم'),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(
                          builder: (_) => QuizScreen(store: s, keys: learned, updateSrs: false, title: 'اختبار اليوم'))),
                    ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text('5 كلمات إضافية'),
                    onPressed: () => s.addExtra(5),
                  ),
                ]),
              ],
            ]),
          ),
        ),
        const SizedBox(height: 12),

        // المراجعة
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            leading: CircleAvatar(
              backgroundColor: due.isEmpty ? t.colorScheme.surfaceContainerHighest : Colors.orange,
              child: Text('${due.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
            title: const Text('المراجعة المتباعدة'),
            subtitle: Text(due.isEmpty
                ? 'لا توجد مراجعات مستحقة الآن'
                : 'كلمات تحتاج مراجعة حتى لا تنساها'),
            trailing: due.isEmpty ? null : const Icon(Icons.chevron_left),
            onTap: due.isEmpty
                ? null
                : () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => QuizScreen(store: s, keys: due.take(30).toList(), updateSrs: true, title: 'المراجعة'))),
          ),
        ),
        const SizedBox(height: 12),

        if (s.plan.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Text('قائمة اليوم', style: t.textTheme.titleSmall),
          ),
          ...s.plan.where((k) => s.byKey.containsKey(k)).map((k) {
            final w = s.byKey[k]!;
            final c = s.progress[k];
            return Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                leading: Icon(
                  c == null ? Icons.radio_button_unchecked : (c.known ? Icons.verified_outlined : Icons.check_circle),
                  color: c == null ? null : Colors.green,
                ),
                title: EnText(w.en, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(c == null ? '••••' : w.ar),
                trailing: SpeakButton(w.en),
                onTap: c == null ? null : () => showWordSheet(context, w, s),
              ),
            );
          }),
        ],
      ],
    );
  }
}

// ======================= شاشة التعلم =======================

class LearnScreen extends StatefulWidget {
  final Store store;
  const LearnScreen({super.key, required this.store});
  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  String? lastSpoken;

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final pending = s.pendingToday;
        final total = s.plan.length;
        if (pending.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('درس اليوم')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.emoji_events_rounded, size: 90, color: Colors.amber),
                  const SizedBox(height: 16),
                  Text('ممتاز! حفظت كلمات اليوم', style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  const Text('الآن ثبّتها باختبار سريع', textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  if (s.learnedToday.length >= 2)
                    FilledButton.icon(
                      icon: const Icon(Icons.quiz_outlined),
                      label: const Text('ابدأ الاختبار'),
                      onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(
                          builder: (_) => QuizScreen(store: s, keys: s.learnedToday, updateSrs: false, title: 'اختبار اليوم'))),
                    ),
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('رجوع')),
                ]),
              ),
            ),
          );
        }
        final w = s.byKey[pending.first]!;
        if (s.autoSpeak && lastSpoken != w.key) {
          lastSpoken = w.key;
          Future.microtask(() => Speaker.speak(w.en));
        }
        final done = total - pending.length;
        return Scaffold(
          appBar: AppBar(
            title: Text('كلمة ${done + 1} من $total'),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(4),
              child: LinearProgressIndicator(value: total == 0 ? 0 : done / total),
            ),
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: WordBody(word: w, store: s),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                      onPressed: () => s.markKnown(w.key),
                      child: const Text('أعرفها مسبقاً'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                      icon: const Icon(Icons.check),
                      onPressed: () => s.learn(w.key),
                      label: const Text('حفظتها، التالي'),
                    ),
                  ),
                ]),
              ]),
            ),
          ),
        );
      },
    );
  }
}

// ======================= الاختبار =======================

enum QType { enToAr, arToEn, listen, spell }

class Question {
  final Word word;
  final QType type;
  final List<Word> options;
  Question(this.word, this.type, this.options);
}

class QuizScreen extends StatefulWidget {
  final Store store;
  final List<String> keys;
  final bool updateSrs;
  final String title;
  const QuizScreen({super.key, required this.store, required this.keys, required this.updateSrs, required this.title});
  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  final rnd = Random();
  late List<Question> qs;
  int i = 0;
  int score = 0;
  String? picked; // مفتاح الخيار المختار
  bool? spellOk;
  final ctrl = TextEditingController();
  final wrongs = <Word>[];

  @override
  void initState() {
    super.initState();
    final s = widget.store;
    final ws = widget.keys.map((k) => s.byKey[k]).whereType<Word>().toList()..shuffle(rnd);
    qs = ws.map((w) {
      final types = QType.values;
      final type = types[rnd.nextInt(types.length)];
      final opts = [w, ...s.distractors(w, 3, rnd)]..shuffle(rnd);
      return Question(w, type, opts);
    }).toList();
    _speakIfNeeded();
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  void _speakIfNeeded() {
    if (i < qs.length && (qs[i].type == QType.listen || qs[i].type == QType.enToAr)) {
      Future.delayed(const Duration(milliseconds: 300), () => Speaker.speak(qs[i].word.en));
    }
  }

  void _answer(bool correct) {
    final q = qs[i];
    if (correct) {
      score++;
    } else {
      wrongs.add(q.word);
    }
    if (widget.updateSrs) widget.store.review(q.word.key, correct);
    if (q.type != QType.listen && q.type != QType.enToAr) Speaker.speak(q.word.en);
  }

  void _next() {
    setState(() {
      i++;
      picked = null;
      spellOk = null;
      ctrl.clear();
    });
    _speakIfNeeded();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    if (qs.isEmpty) {
      return Scaffold(appBar: AppBar(title: Text(widget.title)), body: const Center(child: Text('لا توجد كلمات')));
    }
    if (i >= qs.length) return _summary(context);
    final q = qs[i];
    final answered = picked != null || spellOk != null;

    Widget prompt;
    switch (q.type) {
      case QType.enToAr:
        prompt = Column(children: [
          Text('ما معنى هذه الكلمة؟', style: t.textTheme.titleMedium),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(child: EnText(q.word.en, style: t.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold))),
            SpeakButton(q.word.en),
          ]),
        ]);
        break;
      case QType.arToEn:
        prompt = Column(children: [
          Text('اختر الكلمة الإنجليزية المناسبة', style: t.textTheme.titleMedium),
          const SizedBox(height: 12),
          Text(q.word.ar, textAlign: TextAlign.center, style: t.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
        ]);
        break;
      case QType.listen:
        prompt = Column(children: [
          Text('استمع واختر المعنى', style: t.textTheme.titleMedium),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            SpeakButton(q.word.en, size: 56),
            SpeakButton(q.word.en, slow: true, size: 40),
          ]),
          if (answered) EnText(q.word.en, style: t.textTheme.headlineSmall),
        ]);
        break;
      case QType.spell:
        prompt = Column(children: [
          Text('اكتب الكلمة بالإنجليزية', style: t.textTheme.titleMedium),
          const SizedBox(height: 12),
          Text(q.word.ar, textAlign: TextAlign.center, style: t.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text('تلميح: تبدأ بـ "${q.word.en.substring(0, 1)}" وعدد أحرفها ${q.word.en.length}', style: t.textTheme.bodySmall),
        ]);
        break;
    }

    Widget answers;
    if (q.type == QType.spell) {
      answers = Column(children: [
        TextField(
          controller: ctrl,
          enabled: !answered,
          autofocus: true,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          autocorrect: false,
          enableSuggestions: false,
          style: t.textTheme.headlineSmall,
          decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'type here'),
          onSubmitted: (_) => _checkSpell(),
        ),
        const SizedBox(height: 12),
        if (!answered)
          SizedBox(width: double.infinity, child: FilledButton(onPressed: _checkSpell, child: const Text('تحقق'))),
        if (answered)
          Card(
            color: spellOk! ? Colors.green.withOpacity(0.15) : Colors.red.withOpacity(0.15),
            child: ListTile(
              leading: Icon(spellOk! ? Icons.check_circle : Icons.cancel, color: spellOk! ? Colors.green : Colors.red),
              title: EnText(q.word.en, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
              trailing: SpeakButton(q.word.en),
            ),
          ),
      ]);
    } else {
      final showEn = q.type == QType.arToEn;
      answers = Column(
        children: q.options.map((o) {
          Color? bg;
          if (answered) {
            if (o.key == q.word.key) {
              bg = Colors.green.withOpacity(0.18);
            } else if (o.key == picked) {
              bg = Colors.red.withOpacity(0.18);
            }
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: bg,
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                ),
                onPressed: answered
                    ? null
                    : () {
                        setState(() => picked = o.key);
                        _answer(o.key == q.word.key);
                      },
                child: showEn
                    ? EnText(o.en, style: const TextStyle(fontSize: 18))
                    : Text(o.ar, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17)),
              ),
            ),
          );
        }).toList(),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.title} · ${i + 1}/${qs.length}'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(value: i / qs.length),
        ),
      ),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          const SizedBox(height: 10),
          prompt,
          const SizedBox(height: 28),
          answers,
          if (answered && q.word.ex.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: EnText(q.word.ex, style: const TextStyle(fontStyle: FontStyle.italic))),
              SpeakButton(q.word.ex),
            ]),
            Text(q.word.ar, style: TextStyle(color: t.colorScheme.primary)),
          ],
          const SizedBox(height: 20),
          if (answered)
            FilledButton(
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
              onPressed: _next,
              child: Text(i + 1 < qs.length ? 'التالي' : 'النتيجة'),
            ),
        ]),
      ),
    );
  }

  void _checkSpell() {
    if (spellOk != null) return;
    final q = qs[i];
    final ok = ctrl.text.trim().toLowerCase() == q.word.en.toLowerCase();
    setState(() => spellOk = ok);
    _answer(ok);
  }

  Widget _summary(BuildContext context) {
    final t = Theme.of(context);
    final pct = (score * 100 / qs.length).round();
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        Icon(pct >= 80 ? Icons.emoji_events_rounded : Icons.trending_up_rounded,
            size: 90, color: pct >= 80 ? Colors.amber : t.colorScheme.primary),
        const SizedBox(height: 12),
        Text('$score من ${qs.length} ($pct%)', textAlign: TextAlign.center, style: t.textTheme.headlineMedium),
        const SizedBox(height: 6),
        Text(pct >= 80 ? 'أداء رائع، استمر!' : 'لا بأس، المراجعة ستثبّت الكلمات', textAlign: TextAlign.center),
        if (wrongs.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('كلمات تحتاج انتباهاً:', style: t.textTheme.titleMedium),
          ...wrongs.map((w) => ListTile(
                title: EnText(w.en, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(w.ar),
                trailing: SpeakButton(w.en),
              )),
        ],
        const SizedBox(height: 24),
        if (wrongs.isNotEmpty && !widget.updateSrs)
          OutlinedButton(
            onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(
                builder: (_) => QuizScreen(store: widget.store, keys: wrongs.map((w) => w.key).toList(), updateSrs: false, title: widget.title))),
            child: const Text('أعد اختبار الأخطاء'),
          ),
        const SizedBox(height: 8),
        FilledButton(onPressed: () => Navigator.pop(context), child: const Text('تم')),
      ]),
    );
  }
}

// ======================= المكتبة =======================

class LibraryTab extends StatefulWidget {
  final Store store;
  const LibraryTab({super.key, required this.store});
  @override
  State<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<LibraryTab> {
  String q = '';
  int? level;
  String? domain;
  int filter = 0; // 0 الكل، 1 المحفوظة، 2 غير المحفوظة

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final query = q.trim().toLowerCase();
    final list = s.words.where((w) {
      if (level != null && w.level != level) return false;
      if (domain != null && w.domain != domain) return false;
      final has = s.progress.containsKey(w.key);
      if (filter == 1 && !has) return false;
      if (filter == 2 && has) return false;
      if (query.isNotEmpty && !w.key.contains(query) && !w.ar.contains(q.trim())) return false;
      return true;
    }).toList();

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'ابحث بالإنجليزية أو العربية',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (v) => setState(() => q = v),
        ),
      ),
      SizedBox(
        height: 48,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
          _chip('الكل', filter == 0, () => setState(() => filter = 0)),
          _chip('المحفوظة', filter == 1, () => setState(() => filter = 1)),
          _chip('الجديدة', filter == 2, () => setState(() => filter = 2)),
          const VerticalDivider(),
          ...levelNames.entries.map((e) => _chip(e.value, level == e.key, () => setState(() => level = level == e.key ? null : e.key))),
        ]),
      ),
      SizedBox(
        height: 48,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
          ...domainNames.entries.map((e) => _chip(e.value, domain == e.key, () => setState(() => domain = domain == e.key ? null : e.key))),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Align(alignment: AlignmentDirectional.centerStart, child: Text('${list.length} كلمة')),
      ),
      Expanded(
        child: ListView.builder(
          itemCount: list.length,
          itemBuilder: (context, idx) {
            final w = list[idx];
            final c = s.progress[w.key];
            return ListTile(
              leading: CircleAvatar(
                radius: 6,
                backgroundColor: c == null ? Colors.grey.shade400 : (c.known || c.box >= 4 ? Colors.green : Colors.orange),
              ),
              title: EnText(w.en, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(w.ar, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: SpeakButton(w.en),
              onTap: () => showWordSheet(context, w, s),
            );
          },
        ),
      ),
    ]);
  }

  Widget _chip(String label, bool sel, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: FilterChip(label: Text(label), selected: sel, onSelected: (_) => onTap()),
      );
}

// ======================= الإحصائيات =======================

class StatsTab extends StatelessWidget {
  final Store store;
  const StatsTab({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final s = store;
    final t = Theme.of(context);
    final days = List.generate(14, (i) => addDays(todayStr(), i - 13));
    final maxV = days.map((d) => (s.history[d] ?? 0)).fold<int>(1, max);

    Widget stat(String label, String value, IconData icon, Color color) => Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              child: Column(children: [
                Icon(icon, color: color),
                const SizedBox(height: 6),
                Text(value, style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                Text(label, style: t.textTheme.bodySmall, textAlign: TextAlign.center),
              ]),
            ),
          ),
        );

    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [
        stat('رصيدي', '${s.totalKnown}', Icons.savings_outlined, t.colorScheme.primary),
        stat('متقنة', '${s.mastered}', Icons.verified, Colors.green),
        stat('أيام متتالية', '${s.streak}', Icons.local_fire_department, Colors.deepOrange),
      ]),
      Row(children: [
        stat('مراجعة مستحقة', '${s.dueReviews.length}', Icons.history, Colors.orange),
        stat('في البنك', '${s.words.length}', Icons.inventory_2_outlined, Colors.blueGrey),
        stat('توقع نهاية السنة', '${s.projected}', Icons.trending_up, Colors.purple),
      ]),
      const SizedBox(height: 12),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('آخر 14 يوماً (كلمات جديدة)', style: t.textTheme.titleMedium),
            const SizedBox(height: 16),
            SizedBox(
              height: 120,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: days.map((d) {
                  final v = s.history[d] ?? 0;
                  return Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      if (v > 0) Text('$v', style: const TextStyle(fontSize: 10)),
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        height: 4 + 86 * v / maxV,
                        decoration: BoxDecoration(
                          color: v > 0 ? t.colorScheme.primary : t.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(d.substring(8), style: const TextStyle(fontSize: 10)),
                    ]),
                  );
                }).toList(),
              ),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('التقدم حسب المستوى', style: t.textTheme.titleMedium),
            const SizedBox(height: 12),
            ...levelNames.entries.map((e) {
              final done = s.countLevel(e.key);
              final total = s.totalLevel(e.key);
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [Text(e.value), const Spacer(), Text('$done / $total')]),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: total == 0 ? 0 : done / total,
                    color: levelColor(e.key),
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ]),
              );
            }),
          ]),
        ),
      ),
    ]);
  }
}

// ======================= الإعدادات =======================

class SettingsScreen extends StatefulWidget {
  final Store store;
  final bool firstRun;
  const SettingsScreen({super.key, required this.store, this.firstRun = false});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late int level = widget.store.startLevel;
  late Set<String> domains = {...widget.store.domains};
  late double daily = widget.store.dailyCount.toDouble();
  late double rate = widget.store.speechRate;
  late bool autoSpeak = widget.store.autoSpeak;

  void _apply() {
    final s = widget.store;
    final changed = s.startLevel != level || s.dailyCount != daily.round() || !_sameSet(s.domains, domains);
    s.startLevel = level;
    s.domains = domains.isEmpty ? domainNames.keys.toSet() : domains;
    s.dailyCount = daily.round();
    s.speechRate = rate;
    s.autoSpeak = autoSpeak;
    Speaker.rate = rate;
    if (widget.firstRun) {
      s.onboarded = true;
      s.startDate = todayStr();
      s.plan = [];
      s.planDay = '';
      s.ensurePlan();
    } else if (changed) {
      s.rebuildPlan();
    } else {
      s.save();
    }
  }

  bool _sameSet(Set<String> a, Set<String> b) => a.length == b.length && a.containsAll(b);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = widget.store;
    return Scaffold(
      appBar: AppBar(title: Text(widget.firstRun ? 'مرحباً بك في رصيدي' : 'الإعدادات')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (widget.firstRun) ...[
          Text('ابنِ رصيدك اللغوي خلال سنة', style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('كل يوم كلمات جديدة مع ترجمتها ونطقها ومثال، ومراجعة ذكية تعيد لك الكلمة قبل أن تنساها. البنك يحتوي ${s.words.length} كلمة مقسمة على 4 مستويات و${domainNames.length} مجالاً.'),
          const SizedBox(height: 20),
        ],
        Text('من أي مستوى تبدأ؟', style: t.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text('الكلمات البسيطة جداً (A1–A2) غير موجودة أصلاً. اختر مستوى أعلى إذا كانت كلمات B1 سهلة عليك.', style: t.textTheme.bodySmall),
        const SizedBox(height: 8),
        ...levelNames.entries.map((e) => RadioListTile<int>(
              value: e.key,
              groupValue: level,
              onChanged: (v) => setState(() => level = v!),
              title: Text(e.value),
              subtitle: Text('${s.totalLevel(e.key)} كلمة · ${_levelHint(e.key)}'),
            )),
        const Divider(height: 32),
        Text('المجالات', style: t.textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: domainNames.entries
              .map((e) => FilterChip(
                    label: Text(e.value),
                    selected: domains.contains(e.key),
                    onSelected: (v) => setState(() => v ? domains.add(e.key) : domains.remove(e.key)),
                  ))
              .toList(),
        ),
        const Divider(height: 32),
        Text('عدد الكلمات الجديدة يومياً: ${daily.round()}', style: t.textTheme.titleMedium),
        Slider(value: daily, min: 5, max: 30, divisions: 25, label: '${daily.round()}', onChanged: (v) => setState(() => daily = v)),
        Text('بهذا المعدل: ≈ ${daily.round() * 365} كلمة في السنة', style: t.textTheme.bodySmall),
        const Divider(height: 32),
        Text('سرعة النطق', style: t.textTheme.titleMedium),
        Row(children: [
          Expanded(child: Slider(value: rate, min: 0.2, max: 0.8, divisions: 12, onChanged: (v) => setState(() => rate = v))),
          IconButton(
            icon: const Icon(Icons.volume_up),
            onPressed: () {
              Speaker.rate = rate;
              Speaker.speak('Consistency is the key to success.');
            },
          ),
        ]),
        SwitchListTile(
          value: autoSpeak,
          onChanged: (v) => setState(() => autoSpeak = v),
          title: const Text('نطق الكلمة تلقائياً عند ظهورها'),
        ),
        const SizedBox(height: 20),
        FilledButton(
          style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
          onPressed: () {
            _apply();
            if (!widget.firstRun) Navigator.pop(context);
          },
          child: Text(widget.firstRun ? 'ابدأ رحلتي' : 'حفظ'),
        ),
        if (!widget.firstRun) ...[
          const SizedBox(height: 30),
          TextButton.icon(
            icon: const Icon(Icons.restart_alt, color: Colors.red),
            label: const Text('مسح كل التقدم والبدء من جديد', style: TextStyle(color: Colors.red)),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('تأكيد'),
                  content: const Text('سيُحذف كل تقدمك نهائياً. هل أنت متأكد؟'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
                    TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف')),
                  ],
                ),
              );
              if (ok == true) {
                await s.resetAll();
                if (context.mounted) Navigator.pop(context);
              }
            },
          ),
        ],
      ]),
    );
  }

  String _levelHint(int l) => const {
        1: 'كلمات شائعة في الحياة والعمل',
        2: 'لغة الصحف والنقاشات',
        3: 'لغة أكاديمية ومهنية',
        4: 'مفردات النخبة والأدب',
      }[l]!;
}
