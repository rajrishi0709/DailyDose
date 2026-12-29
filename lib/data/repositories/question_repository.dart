import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart';
import '../models/question.dart';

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

