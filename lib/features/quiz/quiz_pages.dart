import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../data/models/question.dart';
import '../../state/app_providers.dart';
import '../../state/quiz_controller.dart';

Future<void> _leaveQuiz(BuildContext context, WidgetRef ref) async {
  final shouldSubmit = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Leave quiz?'),
      content: const Text('Your current attempt will be submitted.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Stay'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Submit'),
        ),
      ],
    ),
  );
  if (shouldSubmit == true && context.mounted) {
    ref.read(quizProvider.notifier).submit();
    context.go('/results');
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
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leaveQuiz(context, ref);
      },
      child: Scaffold(
        appBar: AppBar(
            leading: IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back),
              onPressed: () => _leaveQuiz(context, ref),
            ),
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
    return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) context.go('/');
        },
        child: Scaffold(
            appBar: AppBar(
              title: const Text('Your results'),
              leading: IconButton(
                tooltip: 'Back to Home',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.go('/'),
              ),
            ),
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
                              onPressed: () => context.push('/review'),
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
                    ])))));
  }
}

class ReviewPage extends ConsumerWidget {
  const ReviewPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final qz = ref.watch(quizProvider);
    if (qz.questions.isEmpty) {
      return PopScope(
        canPop: context.canPop(),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) context.go('/results');
        },
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Review answers'),
            leading: IconButton(
              tooltip: 'Back to results',
              icon: const Icon(Icons.arrow_back),
              onPressed: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/results');
                }
              },
            ),
          ),
          body: const Center(child: Text('No answers to review.')),
        ),
      );
    }
    final i = qz.index.clamp(0, qz.questions.length - 1);
    final q = qz.questions[i];
    final selected = qz.answers[i];
    return PopScope(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go('/results');
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('Review ${i + 1} of ${qz.questions.length}'),
          leading: IconButton(
            tooltip: 'Back to results',
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/results');
              }
            },
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                children: [
                  Text(
                    q.text,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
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
                                : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(q.explanation),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Previous',
                    onPressed: i > 0
                        ? () => ref.read(quizProvider.notifier).go(i - 1)
                        : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Bookmark',
                    onPressed: () =>
                        ref.read(statsProvider.notifier).toggleBookmark(q.id),
                    icon: Icon(
                      (ref.watch(statsProvider)['bookmarks'] as List)
                              .contains(q.id)
                          ? Icons.bookmark
                          : Icons.bookmark_border,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Next',
                    onPressed: i < qz.questions.length - 1
                        ? () => ref.read(quizProvider.notifier).go(i + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
