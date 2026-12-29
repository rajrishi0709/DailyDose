import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../data/models/question.dart';
import '../../state/app_providers.dart';
import '../../widgets/stat_card.dart';
import '../../data/models/categories.dart';
import '../../services/ad_service.dart';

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
        ...categories.map((c) => CategoryTile(category: c, returnTab: 1))
      ]);
}

class DailyPage extends StatelessWidget {
  const DailyPage({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Spacer(flex: 3),
            const Icon(Icons.today, size: 56),
            const SizedBox(height: 12),
            Text('Today’s Daily Quiz',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            const Text('A balanced set of ten questions, refreshed every day.'),
            const SizedBox(height: 18),
            FilledButton(
                onPressed: () => context.go('/instructions/daily'),
                child: const Text('Start daily quiz')),
            const Spacer(flex: 2),
            const SizedBox(
              height: 80,
              child: Center(child: HomeBanner()),
            ),
          ],
        ),
      );
}

class CategoryTile extends ConsumerWidget {
  const CategoryTile({required this.category, this.returnTab = 0});
  final Map<String, String> category;
  final int returnTab;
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
              onTap: () => context
                  .push('/instructions/${category['id']}?tab=$returnTab'))));
}

class InstructionsPage extends ConsumerWidget {
  const InstructionsPage({super.key, required this.category});
  final String category;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = categories.firstWhere((x) => x['id'] == category,
        orElse: () => categories.last);
    return PopScope(
        canPop: context.canPop(),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) context.go('/');
        },
        child: Scaffold(
            appBar: AppBar(
              title: const Text('Quiz details'),
              leading: IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back),
                onPressed: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/');
                  }
                },
              ),
            ),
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
                  return Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${c['icon']}  ${category == 'daily' ? 'Daily Quiz' : category == 'quick' ? 'Quick Quiz' : c['name']}',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 24),
                              StatCard(
                                label: 'Questions',
                                value: '${min(qs.length, 10)}',
                              ),
                              const SizedBox(height: 8),
                              const StatCard(label: 'Duration', value: '5 min'),
                              const SizedBox(height: 8),
                              const StatCard(
                                  label: 'Difficulty', value: 'Mixed'),
                              const SizedBox(height: 20),
                              const Text(
                                'Answer each question before time runs out. You can move between questions and change your answers. Your score is shown when you submit.',
                              ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                        child: SizedBox(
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
                                              max(90, selected.length * 30),
                                        );
                                    context.go('/quiz');
                                  },
                            child: const Text('Start quiz'),
                          ),
                        ),
                      ),
                    ],
                  );
                })));
  }
}
