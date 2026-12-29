import 'dart:async';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/question.dart';
import 'stats_controller.dart';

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

