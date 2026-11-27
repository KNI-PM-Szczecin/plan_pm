// Strona główna aplikacji — wyświetla najnowszy news i nadchodzące zajęcia.
// Obsługuje pull-to-refresh: odświeża cache (zajęcia + newsy) i sygnalizuje
// [TodayLectures] i [NewsBuilder] przez [_refreshNotifier], aby odczytały bazę
// ponownie — obie sekcje trzymają starą treść do czasu nowej (bez migania).
import 'package:flutter/material.dart';
import 'package:plan_pm/l10n/app_localizations.dart';
import 'package:plan_pm/pages/home/widgets/home_section.dart';
import 'package:plan_pm/pages/home/widgets/today_lectures.dart';
import 'package:plan_pm/pages/news/widgets/news_builder.dart';
import 'package:plan_pm/service/cache_service.dart';

import 'package:plan_pm/global/utils/logger.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final ValueNotifier<int> _refreshNotifier = ValueNotifier<int>(0);

  @override
  void dispose() {
    _refreshNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return RefreshIndicator(
      // padding.top zawiera już wysokość paska (extendBodyBehindAppBar).
      edgeOffset: MediaQuery.of(context).padding.top,
      onRefresh: () async {
        AppLogger.d("Refreshing home page elements...");
        try {
          final CacheService cacheService = CacheService();
          await cacheService.syncLectures();
          await cacheService.syncNews();

          // Re-read both SQLite-backed sections and recalculate time to 'now'.
          _refreshNotifier.value++;
        } catch (error, stackTrace) {
          AppLogger.e("Home refresh failed", error, stackTrace);
          if (context.mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(l10n.unexpectedError)));
          }
        }
      },
      child: SingleChildScrollView(
        physics: AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top,
          bottom:
              kBottomNavigationBarHeight +
              MediaQuery.of(context).padding.bottom,
        ),
        child: Padding(
          // 16 pt pod paskiem tytułu (makieta 3a: 8 w nagłówku + 8 nad listą).
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 20,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              HomeSection(
                title: l10n.newsSectionLabel,
                child: NewsBuilder(limit: 1, refreshNotifier: _refreshNotifier),
              ),
              TodayLectures(refreshNotifier: _refreshNotifier),
            ],
          ),
        ),
      ),
    );
  }
}
