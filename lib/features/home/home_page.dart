import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../state/app_providers.dart';
import '../../data/models/categories.dart';
import '../../services/ad_service.dart';
import '../catalog/catalog_pages.dart';
import '../../widgets/stat_card.dart';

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
            child: StatCard(label: 'Quizzes', value: '${stats['attempts']}')),
        const SizedBox(width: 12),
        Expanded(
            child: StatCard(label: 'Best score', value: '${stats['best']}'))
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
      ...categories.take(3).map((c) => CategoryTile(category: c)),
      const SizedBox(height: 12),
      const Center(child: HomeBanner()),
    ]);
  }
}

