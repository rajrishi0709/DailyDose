import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AdService.initialize();
  runApp(const ProviderScope(child: DailyDoseApp()));
}

class Question {
  const Question(
      {required this.id,
      required this.category,
      required this.text,
      required this.options,
      required this.answer,
      required this.explanation,
      required this.difficulty});
  final String id, category, text, explanation, difficulty;
  final List<String> options;
  final int answer;
  factory Question.fromJson(Map<String, dynamic> j) => Question(
      id: j['id'] as String,
      category: j['category'] as String,
      text: j['question'] as String,
      options: List<String>.from(j['options'] as List),
      answer: j['correctAnswer'] as int,
      explanation: j['explanation'] as String,
      difficulty: j['difficulty'] as String);
}

abstract interface class QuestionRepository {
  Future<List<Question>> getAllQuestions();
  Future<List<Question>> getQuestionsByCategory(String category);
  Future<List<Question>> getRandomQuestions({int count});
  Future<List<Question>> getDailyQuiz();
}

class LocalQuestionRepository implements QuestionRepository {
  List<Question>? _cache;
  @override
  Future<List<Question>> getAllQuestions() async {
    if (_cache != null) return _cache!;
    final raw =
        await rootBundle.loadString('lib/data/questions/questions.json');
    final decoded = jsonDecode(raw) as List<dynamic>;
    final questions = decoded
        .map((e) => Question.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    if (questions.isEmpty ||
        questions.any(
            (q) => q.options.length != 4 || q.answer < 0 || q.answer > 3)) {
      throw const FormatException('Question bank is empty or invalid.');
    }
    _cache = questions;
    return questions;
  }

  @override
  Future<List<Question>> getQuestionsByCategory(String c) async =>
      (await getAllQuestions()).where((q) => q.category == c).toList();
  @override
  Future<List<Question>> getRandomQuestions({int count = 10}) async {
    final q = [...await getAllQuestions()]..shuffle();
    return q.take(min(count, q.length)).toList();
  }

  @override
  Future<List<Question>> getDailyQuiz() async {
    final all = await getAllQuestions();
    final now = DateTime.now();
    final seed = now.year * 10000 + now.month * 100 + now.day;
    final q = [...all]..shuffle(Random(seed));
    return q.take(min(10, q.length)).toList();
  }
}

class AdService {
  static const enabled =
      bool.fromEnvironment('DAILYDOSE_ADS', defaultValue: true);
  static const bannerTestId = 'ca-app-pub-3940256099942544/6300978111';
  static Future<void> initialize() async {
    if (enabled) {
      try {
        await MobileAds.instance.initialize();
      } catch (_) {}
    }
  }
}

class HomeBanner extends StatefulWidget {
  const HomeBanner({super.key});
  @override
  State<HomeBanner> createState() => _HomeBannerState();
}

class _HomeBannerState extends State<HomeBanner> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    if (AdService.enabled) {
      final ad = BannerAd(
        adUnitId: AdService.bannerTestId,
        size: AdSize.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (ad) {
            if (mounted) setState(() => _loaded = true);
          },
          onAdFailedToLoad: (ad, _) {
            ad.dispose();
          },
        ),
      );
      _ad = ad;
      ad.load();
    }
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _loaded && _ad != null
      ? SizedBox(
          height: _ad!.size.height.toDouble(),
          width: _ad!.size.width.toDouble(),
          child: AdWidget(ad: _ad!))
      : const SizedBox.shrink();
}

final repositoryProvider =
    Provider<QuestionRepository>((ref) => LocalQuestionRepository());
final preferencesProvider = Provider<Future<SharedPreferences>>(
    (ref) => SharedPreferences.getInstance());
final themeProvider = StateNotifierProvider<ThemeController, ThemeMode>(
    (ref) => ThemeController(ref.read(preferencesProvider)));
final statsProvider =
    StateNotifierProvider<StatsController, Map<String, dynamic>>(
        (ref) => StatsController(ref.read(preferencesProvider)));
final quizProvider = StateNotifierProvider<QuizController, QuizState>(
    (ref) => QuizController(ref.read(statsProvider.notifier)));

class ThemeController extends StateNotifier<ThemeMode> {
  ThemeController(this._prefs) : super(ThemeMode.system) {
    _load();
  }
  final Future<SharedPreferences> _prefs;
  Future<void> _load() async {
    try {
      final p = await _prefs;
      final v = p.getString('theme') ?? 'system';
      state = ThemeMode.values
          .firstWhere((x) => x.name == v, orElse: () => ThemeMode.system);
    } catch (_) {}
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    try {
      (await _prefs).setString('theme', mode.name);
    } catch (_) {}
  }
}

class StatsController extends StateNotifier<Map<String, dynamic>> {
  StatsController(this._prefs)
      : super({
          'attempts': 0,
          'best': 0,
          'correct': 0,
          'accuracy': 0.0,
          'streak': 0,
          'history': <Map<String, dynamic>>[],
          'bookmarks': <String>[]
        }) {
    _load();
  }
  final Future<SharedPreferences> _prefs;
  Future<void> _load() async {
    try {
      final p = await _prefs;
      final s = p.getString('stats');
      if (s != null) state = Map<String, dynamic>.from(jsonDecode(s) as Map);
    } catch (_) {}
  }

  Future<void> toggleBookmark(String id) async {
    final b = List<String>.from(state['bookmarks'] as List);
    b.contains(id) ? b.remove(id) : b.add(id);
    state = {...state, 'bookmarks': b};
    await _save();
  }

  Future<void> record(int score, int total) async {
    final n = (state['attempts'] as int) + 1;
    final prevCorrect = state['correct'] as int;
    final prevAccuracy = (state['accuracy'] as num).toDouble();
    final acc = total == 0 ? 0.0 : score / total * 100;
    final history = List<Map<String, dynamic>>.from(
        (state['history'] as List? ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map)));
    history.insert(0, {
      'date': DateTime.now().toIso8601String(),
      'score': score,
      'total': total,
      'accuracy': acc,
    });
    if (history.length > 30) history.removeLast();
    state = {
      ...state,
      'attempts': n,
      'best': max(score, state['best'] as int),
      'correct': prevCorrect + score,
      'accuracy': (prevAccuracy * (n - 1) + acc) / n,
      'history': history,
    };
    await _save();
  }

  Future<void> _save() async {
    try {
      (await _prefs).setString('stats', jsonEncode(state));
    } catch (_) {}
  }
}

class QuizState {
  const QuizState(
      {this.questions = const [],
      this.answers = const {},
      this.index = 0,
      this.seconds = 0,
      this.initialSeconds = 0,
      this.submitted = false,
      this.started = false});
  final List<Question> questions;
  final Map<int, int> answers;
  final int index, seconds, initialSeconds;
  final bool submitted, started;
  int get score => questions
      .asMap()
      .entries
      .where((e) => answers[e.key] == e.value.answer)
      .length;
  QuizState copy(
          {List<Question>? questions,
          Map<int, int>? answers,
          int? index,
          int? seconds,
          int? initialSeconds,
          bool? submitted,
          bool? started}) =>
      QuizState(
          questions: questions ?? this.questions,
          answers: answers ?? this.answers,
          index: index ?? this.index,
          seconds: seconds ?? this.seconds,
          initialSeconds: initialSeconds ?? this.initialSeconds,
          submitted: submitted ?? this.submitted,
          started: started ?? this.started);
}

class QuizController extends StateNotifier<QuizState> {
  QuizController(this._stats) : super(const QuizState());
  final StatsController _stats;
  Timer? _timer;
  void start(List<Question> questions, {int duration = 300}) {
    _timer?.cancel();
    state = QuizState(
        questions: questions,
        seconds: duration,
        initialSeconds: duration,
        started: true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state.submitted) return;
      final n = max(0, state.seconds - 1);
      state = state.copy(seconds: n);
      if (n == 0) submit();
    });
  }

  void answer(int value) {
    if (!state.submitted) {
      final a = {...state.answers, state.index: value};
      state = state.copy(answers: a);
    }
  }

  void go(int index) {
    if (index >= 0 && index < state.questions.length) {
      state = state.copy(index: index);
    }
  }

  void submit() {
    if (state.submitted || !state.started) return;
    _timer?.cancel();
    state = state.copy(submitted: true);
    _stats.record(state.score, state.questions.length);
  }

  void clear() {
    _timer?.cancel();
    state = const QuizState();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final routerProvider =
    Provider<GoRouter>((ref) => GoRouter(initialLocation: '/splash', routes: [
          GoRoute(path: '/splash', builder: (_, __) => const SplashPage()),
          GoRoute(path: '/', builder: (_, __) => const ShellPage()),
          GoRoute(
              path: '/instructions/:category',
              builder: (_, s) =>
                  InstructionsPage(category: s.pathParameters['category']!)),
          GoRoute(path: '/quiz', builder: (_, __) => const QuizPage()),
          GoRoute(path: '/results', builder: (_, __) => const ResultsPage()),
          GoRoute(path: '/review', builder: (_, __) => const ReviewPage()),
        ]));

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});
  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (mounted) context.go('/');
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
              radius: 38,
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
              child: const Icon(Icons.local_library, size: 36),
            ),
            const SizedBox(height: 16),
            Text('DailyDose',
                style: Theme.of(context)
                    .textTheme
                    .headlineMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text('Learn something new every day.'),
          ]),
        ),
      );
}

class DailyDoseApp extends ConsumerWidget {
  const DailyDoseApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeProvider);
    return MaterialApp.router(
        title: 'DailyDose',
        debugShowCheckedModeBanner: false,
        themeMode: mode,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        routerConfig: ref.watch(routerProvider));
  }

  ThemeData _theme(Brightness b) {
    final base =
        ColorScheme.fromSeed(seedColor: const Color(0xff2457d6), brightness: b);
    return ThemeData(
        useMaterial3: true,
        colorScheme: base,
        scaffoldBackgroundColor: b == Brightness.light
            ? const Color(0xfff7f8fc)
            : const Color(0xff11151d),
        cardTheme: CardThemeData(
            elevation: 0,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20))),
        appBarTheme: const AppBarTheme(centerTitle: false));
  }
}

const categories = <Map<String, String>>[
  {
    'id': 'science',
    'name': 'Science',
    'description': 'Discover how the world works',
    'icon': '🔬'
  },
  {
    'id': 'history',
    'name': 'History',
    'description': 'People and events that shaped us',
    'icon': '🏛️'
  },
  {
    'id': 'geography',
    'name': 'Geography',
    'description': 'Explore our planet',
    'icon': '🌍'
  },
  {
    'id': 'sports',
    'name': 'Sports',
    'description': 'Games, records and champions',
    'icon': '🏅'
  },
  {
    'id': 'technology',
    'name': 'Technology',
    'description': 'Ideas changing tomorrow',
    'icon': '💡'
  },
  {
    'id': 'general',
    'name': 'General Knowledge',
    'description': 'A little bit of everything',
    'icon': '🧠'
  },
];

class ShellPage extends ConsumerStatefulWidget {
  const ShellPage({super.key});
  @override
  ConsumerState<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends ConsumerState<ShellPage> {
  int tab = 0;
  @override
  Widget build(BuildContext context) {
    final pages = [
      const HomePage(),
      const ExplorePage(),
      const DailyPage(),
      const SavedPage(),
      const ProfilePage()
    ];
    return Scaffold(
        body: SafeArea(child: pages[tab]),
        bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: 'Home'),
              NavigationDestination(
                  icon: Icon(Icons.explore_outlined), label: 'Explore'),
              NavigationDestination(
                  icon: Icon(Icons.today_outlined), label: 'Daily'),
              NavigationDestination(
                  icon: Icon(Icons.bookmark_border), label: 'Saved'),
              NavigationDestination(
                  icon: Icon(Icons.person_outline), label: 'Profile')
            ]));
  }
}

class HomePage extends ConsumerWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
            ? 'Good afternoon'
            : 'Good evening';
    final stats = ref.watch(statsProvider);
    return ListView(padding: const EdgeInsets.all(20), children: [
      Row(children: [
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(greeting, style: Theme.of(context).textTheme.titleMedium),
          Text('Ready to learn?',
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold))
        ])),
        IconButton(
            tooltip: 'Switch theme',
            onPressed: () {
              final m = ref.read(themeProvider);
              ref
                  .read(themeProvider.notifier)
                  .set(m == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);
            },
            icon: const Icon(Icons.contrast))
      ]),
      const SizedBox(height: 20),
      Card(
          color: Theme.of(context).colorScheme.primaryContainer,
          child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('DAILY DOSE',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, letterSpacing: 1.3)),
                    const SizedBox(height: 8),
                    Text('A fresh challenge awaits.',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    const Text('10 questions · about 5 minutes'),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                        onPressed: () => context.go('/instructions/daily'),
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Start daily quiz'))
                  ]))),
      const SizedBox(height: 20),
      Row(children: [
        Expanded(
            child: _StatCard(label: 'Quizzes', value: '${stats['attempts']}')),
        const SizedBox(width: 12),
        Expanded(
            child: _StatCard(label: 'Best score', value: '${stats['best']}'))
      ]),
      const SizedBox(height: 24),
      OutlinedButton.icon(
        onPressed: () => context.go('/instructions/quick'),
        icon: const Icon(Icons.bolt),
        label: const Text('Quick quiz'),
      ),
      const SizedBox(height: 20),
      Text('Explore categories',
          style: Theme.of(context)
              .textTheme
              .titleLarge
              ?.copyWith(fontWeight: FontWeight.bold)),
      ...categories.take(3).map((c) => _CategoryTile(category: c)),
      const SizedBox(height: 12),
      const Center(child: HomeBanner()),
    ]);
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Card(
      child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold)),
            Text(label)
          ])));
}

class ExplorePage extends StatelessWidget {
  const ExplorePage({super.key});
  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(20), children: [
        Text('Explore',
            style: Theme.of(context)
                .textTheme
                .headlineMedium
                ?.copyWith(fontWeight: FontWeight.bold)),
        const Text('Pick a topic and see what you know.'),
        const SizedBox(height: 16),
        ...categories.map((c) => _CategoryTile(category: c))
      ]);
}

class DailyPage extends StatelessWidget {
  const DailyPage({super.key});
  @override
  Widget build(BuildContext context) => Center(
      child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.today, size: 56),
            const SizedBox(height: 12),
            Text('Today’s Daily Quiz',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            const Text('A balanced set of ten questions, refreshed every day.'),
            const SizedBox(height: 18),
            FilledButton(
                onPressed: () => context.go('/instructions/daily'),
                child: const Text('Start daily quiz'))
          ])));
}

class _CategoryTile extends ConsumerWidget {
  const _CategoryTile({required this.category});
  final Map<String, String> category;
  @override
  Widget build(BuildContext context, WidgetRef ref) => FutureBuilder<
          List<Question>>(
      future:
          ref.read(repositoryProvider).getQuestionsByCategory(category['id']!),
      builder: (context, s) => Card(
          child: ListTile(
              leading:
                  Text(category['icon']!, style: const TextStyle(fontSize: 24)),
              title: Text(category['name']!,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                  '${category['description']} · ${s.data?.length ?? 0} questions'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => context.go('/instructions/${category['id']}'))));
}

class InstructionsPage extends ConsumerWidget {
  const InstructionsPage({super.key, required this.category});
  final String category;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = categories.firstWhere((x) => x['id'] == category,
        orElse: () => categories.last);
    return Scaffold(
        appBar: AppBar(title: const Text('Quiz details')),
        body: FutureBuilder<List<Question>>(
            future: category == 'daily'
                ? ref.read(repositoryProvider).getDailyQuiz()
                : category == 'quick'
                    ? ref.read(repositoryProvider).getRandomQuestions()
                    : ref
                        .read(repositoryProvider)
                        .getQuestionsByCategory(category),
            builder: (context, s) {
              if (s.hasError) {
                return Center(
                    child: Text('Could not load questions: ${s.error}'));
              }
              if (!s.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final qs = s.data!;
              return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            '${c['icon']}  ${category == 'daily' ? 'Daily Quiz' : category == 'quick' ? 'Quick Quiz' : c['name']}',
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 24),
                        _StatCard(
                            label: 'Questions', value: '${min(qs.length, 10)}'),
                        const SizedBox(height: 8),
                        const _StatCard(label: 'Duration', value: '5 min'),
                        const SizedBox(height: 8),
                        const _StatCard(label: 'Difficulty', value: 'Mixed'),
                        const SizedBox(height: 20),
                        const Text(
                            'Answer each question before time runs out. You can move between questions and change your answers. Your score is shown when you submit.'),
                        const Spacer(),
                        SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                                onPressed: qs.isEmpty
                                    ? null
                                    : () {
                                        final selected = qs.length > 10
                                            ? qs.take(10).toList()
                                            : qs;
                                        ref.read(quizProvider.notifier).start(
                                            selected,
                                            duration:
                                                max(90, selected.length * 30));
                                        context.go('/quiz');
                                      },
                                child: const Text('Start quiz')))
                      ]));
            }));
  }
}

class QuizPage extends ConsumerWidget {
  const QuizPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final qz = ref.watch(quizProvider);
    if (qz.questions.isEmpty) {
      return Scaffold(
          appBar: AppBar(), body: const Center(child: Text('No active quiz.')));
    }
    if (qz.submitted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/results');
      });
    }
    final q = qz.questions[qz.index];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final yes = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
                    title: const Text('Leave quiz?'),
                    content:
                        const Text('Your current attempt will be submitted.'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(c, false),
                          child: const Text('Stay')),
                      FilledButton(
                          onPressed: () => Navigator.pop(c, true),
                          child: const Text('Submit'))
                    ]));
        if (yes == true && context.mounted) {
          ref.read(quizProvider.notifier).submit();
          context.go('/results');
        }
      },
      child: Scaffold(
        appBar: AppBar(
            title: Text('Question ${qz.index + 1} of ${qz.questions.length}'),
            actions: [
              Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Center(
                      child: Text(
                          '⏱ ${qz.seconds ~/ 60}:${(qz.seconds % 60).toString().padLeft(2, '0')}')))
            ]),
        body: SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LinearProgressIndicator(
                          value: (qz.index + 1) / qz.questions.length),
                      const SizedBox(height: 28),
                      Text(q.category.toUpperCase(),
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(
                                  color:
                                      Theme.of(context).colorScheme.primary)),
                      const SizedBox(height: 12),
                      Text(q.text,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 20),
                      ...List.generate(4, (i) {
                        final selected = qz.answers[qz.index] == i;
                        return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Card(
                                color: selected
                                    ? Theme.of(context)
                                        .colorScheme
                                        .primaryContainer
                                    : null,
                                child: ListTile(
                                    leading: CircleAvatar(
                                        radius: 15,
                                        child:
                                            Text(String.fromCharCode(65 + i))),
                                    title: Text(q.options[i]),
                                    trailing: selected
                                        ? const Icon(Icons.check_circle)
                                        : null,
                                    onTap: () => ref
                                        .read(quizProvider.notifier)
                                        .answer(i))));
                      }),
                      const Spacer(),
                      Row(children: [
                        OutlinedButton(
                            onPressed: qz.index > 0
                                ? () => ref
                                    .read(quizProvider.notifier)
                                    .go(qz.index - 1)
                                : null,
                            child: const Text('Previous')),
                        const Spacer(),
                        if (qz.index < qz.questions.length - 1)
                          FilledButton(
                              onPressed: () => ref
                                  .read(quizProvider.notifier)
                                  .go(qz.index + 1),
                              child: const Text('Next'))
                        else
                          FilledButton(
                              onPressed: () {
                                ref.read(quizProvider.notifier).submit();
                                context.go('/results');
                              },
                              child: const Text('Submit')),
                      ]),
                    ]))),
      ),
    );
  }
}

class ResultsPage extends ConsumerWidget {
  const ResultsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = ref.watch(quizProvider);
    final total = q.questions.length;
    final correct = q.score;
    final unanswered = total - q.answers.length;
    final incorrect = total - correct - unanswered;
    final acc = total == 0 ? 0 : (correct / total * 100).round();
    return Scaffold(
        appBar: AppBar(title: const Text('Your results')),
        body: Center(
            child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  CircleAvatar(
                      radius: 56,
                      child: Text('$correct/$total',
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(fontWeight: FontWeight.bold))),
                  const SizedBox(height: 16),
                  Text(acc >= 80 ? 'Excellent work!' : 'Nice effort!',
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 18),
                  Text(
                      'Correct $correct  ·  Incorrect $incorrect  ·  Unanswered $unanswered'),
                  Text(
                      'Accuracy $acc%  ·  Time ${((q.initialSeconds - q.seconds) ~/ 60)} min'),
                  const SizedBox(height: 24),
                  SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                          onPressed: () => context.go('/review'),
                          child: const Text('Review answers'))),
                  TextButton(
                      onPressed: () {
                        ref.read(quizProvider.notifier).clear();
                        context.go('/instructions/quick');
                      },
                      child: const Text('Retry quiz')),
                  TextButton(
                      onPressed: () {
                        ref.read(quizProvider.notifier).clear();
                        context.go('/');
                      },
                      child: const Text('Return home'))
                ]))));
  }
}

class ReviewPage extends ConsumerWidget {
  const ReviewPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final qz = ref.watch(quizProvider);
    if (qz.questions.isEmpty) {
      return const Scaffold(body: Center(child: Text('No answers to review.')));
    }
    final i = qz.index.clamp(0, qz.questions.length - 1);
    final q = qz.questions[i];
    final selected = qz.answers[i];
    return Scaffold(
        appBar:
            AppBar(title: Text('Review ${i + 1} of ${qz.questions.length}')),
        body: Padding(
            padding: const EdgeInsets.all(20),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(q.text,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 18),
              ...List.generate(
                  4,
                  (j) => Card(
                      color: j == q.answer
                          ? Colors.green.withValues(alpha: .15)
                          : j == selected
                              ? Colors.red.withValues(alpha: .12)
                              : null,
                      child: ListTile(
                          title: Text(q.options[j]),
                          trailing: j == q.answer
                              ? const Icon(Icons.check_circle,
                                  color: Colors.green)
                              : j == selected
                                  ? const Icon(Icons.cancel, color: Colors.red)
                                  : null))),
              const SizedBox(height: 12),
              Text(q.explanation),
              const Spacer(),
              Row(children: [
                IconButton(
                    tooltip: 'Previous',
                    onPressed: i > 0
                        ? () => ref.read(quizProvider.notifier).go(i - 1)
                        : null,
                    icon: const Icon(Icons.chevron_left)),
                const Spacer(),
                IconButton(
                    tooltip: 'Bookmark',
                    onPressed: () =>
                        ref.read(statsProvider.notifier).toggleBookmark(q.id),
                    icon: Icon((ref.watch(statsProvider)['bookmarks'] as List)
                            .contains(q.id)
                        ? Icons.bookmark
                        : Icons.bookmark_border)),
                const Spacer(),
                IconButton(
                    tooltip: 'Next',
                    onPressed: i < qz.questions.length - 1
                        ? () => ref.read(quizProvider.notifier).go(i + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right))
              ])
            ])));
  }
}

class SavedPage extends ConsumerWidget {
  const SavedPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids =
        List<String>.from(ref.watch(statsProvider)['bookmarks'] as List);
    return FutureBuilder<List<Question>>(
        future: ref.read(repositoryProvider).getAllQuestions(),
        builder: (context, s) {
          if (!s.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final qs = s.data!.where((q) => ids.contains(q.id)).toList();
          return ListView(padding: const EdgeInsets.all(20), children: [
            Text('Saved questions',
                style: Theme.of(context)
                    .textTheme
                    .headlineMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            if (qs.isEmpty)
              const Padding(
                  padding: EdgeInsets.only(top: 48),
                  child: Center(
                      child: Column(children: [
                    Icon(Icons.bookmark_border, size: 48),
                    SizedBox(height: 12),
                    Text('Questions you bookmark will appear here.')
                  ]))),
            ...qs.map((q) => Card(
                child: ListTile(
                    title: Text(q.text),
                    subtitle: Text(q.category),
                    trailing: IconButton(
                        tooltip: 'Remove bookmark',
                        onPressed: () => ref
                            .read(statsProvider.notifier)
                            .toggleBookmark(q.id),
                        icon: const Icon(Icons.bookmark_remove)))))
          ]);
        });
  }
}

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(statsProvider);
    final theme = ref.watch(themeProvider);
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text('Profile & settings',
          style: Theme.of(context)
              .textTheme
              .headlineMedium
              ?.copyWith(fontWeight: FontWeight.bold)),
      const SizedBox(height: 20),
      const ListTile(
          leading: CircleAvatar(child: Icon(Icons.local_library)),
          title: Text('DailyDose'),
          subtitle: Text('Learn something new every day.')),
      _StatCard(
          label: 'Quizzes attempted  ·  Best score',
          value: '${s['attempts']}  ·  ${s['best']}'),
      _StatCard(
          label: 'Average accuracy  ·  Streak',
          value:
              '${(s['accuracy'] as num).toStringAsFixed(0)}%  ·  ${s['streak']} days'),
      const SizedBox(height: 20),
      Text('Recent quizzes', style: Theme.of(context).textTheme.titleLarge),
      if ((s['history'] as List? ?? const []).isEmpty)
        const ListTile(title: Text('Your completed quizzes will appear here.')),
      ...((s['history'] as List? ?? const []).take(5)).map((entry) {
        final item = Map<String, dynamic>.from(entry as Map);
        final date =
            DateTime.tryParse(item['date'] as String? ?? '')?.toLocal();
        return ListTile(
          leading: const Icon(Icons.quiz_outlined),
          title: Text('${item['score']} / ${item['total']} correct'),
          subtitle: Text(date == null
              ? 'Recent attempt'
              : '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}'),
          trailing: Text('${(item['accuracy'] as num).round()}%'),
        );
      }),
      const SizedBox(height: 16),
      Text('Appearance', style: Theme.of(context).textTheme.titleLarge),
      SegmentedButton<ThemeMode>(
        segments: ThemeMode.values
            .map((m) => ButtonSegment<ThemeMode>(
                  value: m,
                  label: Text(m.name[0].toUpperCase() + m.name.substring(1)),
                ))
            .toList(),
        selected: {theme},
        onSelectionChanged: (selection) =>
            ref.read(themeProvider.notifier).set(selection.first),
      ),
      const ListTile(
          title: Text('DailyDose MVP'),
          subtitle: Text('Version 1.0.0 · English'))
    ]);
  }
}
