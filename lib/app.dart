import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'state/app_providers.dart';
import 'features/home/home_page.dart';
import 'features/catalog/catalog_pages.dart';
import 'features/quiz/quiz_pages.dart';
import 'features/account/account_pages.dart';

final routerProvider =
    Provider<GoRouter>((ref) => GoRouter(initialLocation: '/splash', routes: [
          GoRoute(path: '/splash', builder: (_, __) => const SplashPage()),
          GoRoute(path: '/', builder: (_, __) => const ShellPage()),
          GoRoute(
              path: '/instructions/:category',
              builder: (_, s) => ShellPage(
                    initialTab:
                        int.tryParse(s.uri.queryParameters['tab'] ?? '') ?? 0,
                    routeChild: InstructionsPage(
                        category: s.pathParameters['category']!),
                  )),
          GoRoute(
              path: '/quiz',
              builder: (_, __) => const ShellPage(routeChild: QuizPage())),
          GoRoute(
              path: '/results',
              builder: (_, __) => const ShellPage(routeChild: ResultsPage())),
          GoRoute(
              path: '/review',
              builder: (_, __) => const ShellPage(routeChild: ReviewPage())),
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

class ShellPage extends ConsumerStatefulWidget {
  const ShellPage({super.key, this.initialTab = 0, this.routeChild});

  final int initialTab;
  final Widget? routeChild;
  @override
  ConsumerState<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends ConsumerState<ShellPage> {
  late int tab = widget.initialTab.clamp(0, 4);
  bool showRouteChild = true;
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
        body: SafeArea(
            child: showRouteChild && widget.routeChild != null
                ? widget.routeChild!
                : pages[tab]),
        bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() {
                  tab = i;
                  showRouteChild = false;
                }),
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
