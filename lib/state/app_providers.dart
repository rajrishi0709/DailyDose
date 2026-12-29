import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/models/question.dart';
import '../data/repositories/question_repository.dart';
import 'quiz_controller.dart';
import 'stats_controller.dart';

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

