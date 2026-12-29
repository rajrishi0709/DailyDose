import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dailydose/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const question = Question(
      id: 'test_1',
      category: 'science',
      text: 'Two plus two?',
      options: ['3', '4', '5', '6'],
      answer: 1,
      explanation: 'Basic addition.',
      difficulty: 'easy');

  test('question JSON parsing preserves answer and explanation', () {
    final parsed = Question.fromJson({
      'id': 'x',
      'category': 'science',
      'question': 'Q?',
      'options': ['a', 'b', 'c', 'd'],
      'correctAnswer': 2,
      'explanation': 'Because.',
      'difficulty': 'easy'
    });
    expect(parsed.answer, 2);
    expect(parsed.options, hasLength(4));
    expect(parsed.explanation, 'Because.');
  });

  test('quiz selection, score and duplicate submission are stable', () async {
    SharedPreferences.setMockInitialValues({});
    final stats = StatsController(SharedPreferences.getInstance());
    final controller = QuizController(stats);
    controller.start([question], duration: 3);
    controller.answer(1);
    expect(controller.state.score, 1);
    controller.submit();
    controller.submit();
    expect(controller.state.submitted, isTrue);
    expect(controller.state.score, 1);
    controller.clear();
    expect(controller.state.questions, isEmpty);
    controller.dispose();
    stats.dispose();
  });

  test('timer reaching zero submits the quiz', () async {
    SharedPreferences.setMockInitialValues({});
    final stats = StatsController(SharedPreferences.getInstance());
    final controller = QuizController(stats);
    controller.start([question], duration: 1);
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    expect(controller.state.seconds, 0);
    expect(controller.state.submitted, isTrue);
    controller.dispose();
    stats.dispose();
  });

  test('bookmark and theme choices persist in preferences', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = SharedPreferences.getInstance();
    final stats = StatsController(prefs);
    await Future<void>.delayed(Duration.zero);
    await stats.toggleBookmark('test_1');
    expect(stats.state['bookmarks'], contains('test_1'));
    final theme = ThemeController(prefs);
    await theme.set(ThemeMode.dark);
    expect(theme.state, ThemeMode.dark);
    stats.dispose();
    theme.dispose();
  });
}
