import 'dart:convert';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

