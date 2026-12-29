import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../state/app_providers.dart';
import '../../widgets/stat_card.dart';
import '../../data/models/question.dart';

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
      StatCard(
          label: 'Quizzes attempted  ·  Best score',
          value: '${s['attempts']}  ·  ${s['best']}'),
      StatCard(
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
