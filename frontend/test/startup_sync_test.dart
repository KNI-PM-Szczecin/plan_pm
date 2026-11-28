// Startowy sync bez sieci nie może trzymać splasha.
//
// postgrest ponawia GET po każdym wyjątku 3 razy (1 + 2 + 4 s), a splash
// czekał na dwa syncy po kolei — offline start trwał ~15 s. Testy pokazują,
// skąd brało się te 7 s (także dla braku DNS, nie tylko odrzuconego
// połączenia), że `retry: false` pada od razu i że `startupSync` puszcza oba
// syncy naraz, nie przerywając się na błędzie jednego.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plan_pm/app_initialization.dart';
import 'package:plan_pm/service/backend_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Klient Supabase bez sieci: każde żądanie kończy się tak jak na telefonie
/// w trybie samolotowym (brak DNS). Liczy żądania.
class OfflineSupabase {
  int requests = 0;

  late final SupabaseClient client = SupabaseClient(
    'https://planpm.invalid',
    'anon-key',
    httpClient: MockClient((http.Request request) async {
      requests++;
      throw const SocketException(
        "Failed host lookup: 'planpm.invalid' (OS Error: nodename nor servname provided, or not known, errno = 8)",
      );
    }),
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
}

void main() {
  late OfflineSupabase offline;
  final originalProvider = BackendService.clientProvider;

  setUp(() {
    offline = OfflineSupabase();
    BackendService.clientProvider = () => offline.client;
  });

  tearDown(() {
    BackendService.clientProvider = originalProvider;
  });

  group('postgrest bez sieci', () {
    // testWidgets: zegar jest udawany, więc 7 s backoffu nie trwa 7 s.
    testWidgets('domyślnie: 4 próby i błąd dopiero po 1 + 2 + 4 s', (
      tester,
    ) async {
      Object? error;
      var done = false;
      unawaited(() async {
        try {
          await BackendService().fetchNews();
        } catch (e) {
          error = e;
        }
        done = true;
      }());

      await tester.pump(const Duration(milliseconds: 6900));
      expect(done, isFalse, reason: 'przed 7 s zapytanie jeszcze się ponawia');

      await tester.pump(const Duration(milliseconds: 200));
      expect(done, isTrue);
      expect(offline.requests, 4);
      expect(error, isA<SocketException>());
    });

    testWidgets('retry: false — jedna próba, błąd od razu', (tester) async {
      Object? error;
      var done = false;
      unawaited(() async {
        try {
          await BackendService().fetchNews(retry: false);
        } catch (e) {
          error = e;
        }
        done = true;
      }());

      await tester.pump();
      expect(done, isTrue);
      expect(offline.requests, 1);
      expect(error, isA<SocketException>());
    });
  });

  group('startupSync', () {
    test('oba syncy startują od razu, nie jeden po drugim', () async {
      final lectures = Completer<void>();
      final news = Completer<void>();
      final started = <String>[];

      final sync = startupSync(
        lectures: () {
          started.add('lectures');
          return lectures.future;
        },
        news: () {
          started.add('news');
          return news.future;
        },
      );

      await Future<void>.delayed(Duration.zero);
      expect(started, ['lectures', 'news']);

      var finished = false;
      unawaited(sync.whenComplete(() => finished = true));
      lectures.complete();
      await Future<void>.delayed(Duration.zero);
      expect(finished, isFalse, reason: 'czeka także na newsy');

      news.complete();
      await sync;
      expect(finished, isTrue);
    });

    test('błąd jednego syncu nie przerywa drugiego ani startu', () async {
      var newsDone = false;

      await startupSync(
        lectures: () async => throw const SocketException('offline'),
        news: () async {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          newsDone = true;
        },
      );

      expect(newsDone, isTrue);
    });
  });
}
