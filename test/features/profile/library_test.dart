import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie/app/di/app_dependencies.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/features/auth/domain/entities/auth_user.dart';
import 'package:movie/features/movies/data/datasources/movie_sample_data_source.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/profile/data/datasources/library_data_source.dart';
import 'package:movie/features/profile/data/models/library_movie_model.dart';
import 'package:movie/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';
import 'package:movie/features/profile/domain/usecases/library_usecases.dart';
import 'package:movie/features/profile/presentation/cubit/library_cubit.dart';

import '../../helpers/fake_firebase.dart';
import '../../helpers/test_app.dart';

/// Library source whose calls can be held open or made to fail.
class _ControlledLibrary extends InMemoryLibraryDataSource {
  Completer<void>? fetchGate;
  Object? fetchError;
  Object? writeError;

  @override
  Future<List<Movie>> fetchWatchList(String uid) async {
    if (fetchGate != null) await fetchGate!.future;
    if (fetchError != null) throw fetchError!;
    return super.fetchWatchList(uid);
  }

  @override
  Future<void> saveToWatchList(String uid, Movie movie) async {
    if (writeError != null) throw writeError!;
    return super.saveToWatchList(uid, movie);
  }

  @override
  Future<void> saveWatched(String uid, Movie movie) async {
    if (writeError != null) throw writeError!;
    return super.saveWatched(uid, movie);
  }
}

void main() {
  final a = MovieSampleDataSource.movies[0];
  final b = MovieSampleDataSource.movies[1];

  group('LibraryMovieModel (Firestore documents)', () {
    test('stores only what the grids need; doc id = YTS id', () {
      expect(LibraryMovieModel.docId(a.id), '${a.id}');
      expect(LibraryMovieModel.toMap(a), {
        'movieId': a.id,
        'title': a.title,
        'year': a.year,
        'posterUrl': a.posterUrl,
        'rating': a.rating,
      });
    });

    test('reads a document back into a Movie', () {
      final movie = LibraryMovieModel.fromMap(LibraryMovieModel.toMap(a))!;
      expect(movie, a); // same id
      expect(movie.title, a.title);
      expect(movie.posterUrl, a.posterUrl);
    });

    test('a damaged entry is skipped instead of crashing', () {
      expect(LibraryMovieModel.fromMap({'title': 'no id'}), isNull);
      expect(LibraryMovieModel.fromMap({'movieId': 'x'}), isNull);
      expect(LibraryMovieModel.fromMap({'movieId': 0}), isNull);
      final partial = LibraryMovieModel.fromMap({'movieId': 7})!;
      expect(partial.id, 7);
      expect(partial.title, '');
    });
  });

  group('LibraryCubit', () {
    late _ControlledLibrary storage;
    late LibraryCubit cubit;

    setUp(() {
      storage = _ControlledLibrary();
      final repo = ProfileRepositoryImpl(
        FakeProfileRemoteDataSource(),
        storage,
      );
      cubit = LibraryCubit(
        getLibrary: GetLibraryUseCase(repo),
        toggleWatchList: ToggleWatchListUseCase(repo),
        addToHistory: AddToHistoryUseCase(repo),
      );
    });
    tearDown(() => cubit.close());

    test('add, then remove, a Watch List movie (saved in storage)', () async {
      await cubit.load('u1');
      expect(await cubit.toggleWatchList(a), isTrue);
      expect(cubit.state.watchList, [a]);
      expect(await storage.fetchWatchList('u1'), [a]);
      expect(await cubit.toggleWatchList(a), isFalse);
      expect(cubit.state.watchList, isEmpty);
      expect(await storage.fetchWatchList('u1'), isEmpty);
    });

    test('a movie is never listed twice', () async {
      await storage.saveToWatchList('u1', a);
      await storage.saveToWatchList('u1', a);
      await cubit.load('u1');
      expect(cubit.state.watchList, [a]);
    });

    test('History: newest first, re-watching moves it to the top', () async {
      await cubit.load('u1');
      await cubit.addToHistory(a);
      await cubit.addToHistory(b);
      await cubit.addToHistory(a);
      expect(cubit.state.history, [a, b]);
      expect(await storage.fetchHistory('u1'), [a, b]);
    });

    test('lists come back after logout + login (same user)', () async {
      await cubit.load('u1');
      await cubit.toggleWatchList(a);
      await cubit.addToHistory(b);
      cubit.clear(); // logout
      expect(cubit.state.watchList, isEmpty);
      await cubit.load('u1'); // login again
      expect(cubit.state.watchList, [a]);
      expect(cubit.state.history, [b]);
    });

    test('two users never see each other\'s lists', () async {
      await cubit.load('u1');
      await cubit.toggleWatchList(a);
      cubit.clear();
      await cubit.load('u2');
      expect(cubit.state.watchList, isEmpty);
      await cubit.toggleWatchList(b);
      expect(await storage.fetchWatchList('u1'), [a]);
      expect(await storage.fetchWatchList('u2'), [b]);
    });

    test('nobody signed in: no write, clear message', () async {
      expect(await cubit.toggleWatchList(a), isNull);
      expect(cubit.state.errorMessage, contains('Sign in'));
      await cubit.addToHistory(a);
      expect(await storage.fetchHistory('u1'), isEmpty);
    });

    test(
      'save fails (e.g. permission denied): change undone + message',
      () async {
        await cubit.load('u1');
        storage.writeError = FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
        );
        expect(await cubit.toggleWatchList(a), isNull);
        expect(cubit.state.watchList, isEmpty);
        expect(cubit.state.errorMessage, contains('permission'));
        await cubit.addToHistory(b);
        expect(cubit.state.history, isEmpty);
      },
    );

    test('load fails (offline): empty lists + message, no crash', () async {
      storage.fetchError = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unavailable',
      );
      await cubit.load('u1');
      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.errorMessage, contains('internet'));
    });

    test(
      'regression: a change made while loading is not overwritten',
      () async {
        storage.fetchGate = Completer<void>();
        final loading = cubit.load('u1');
        final adding = cubit.addToHistory(a); // e.g. Details opened at once
        storage.fetchGate!.complete();
        await loading;
        await adding;
        expect(cubit.state.history, [a]);
        expect(await storage.fetchHistory('u1'), [a]);
      },
    );

    test('a slow load for the previous user is ignored', () async {
      storage.fetchGate = Completer<void>();
      await storage.saveToWatchList('u1', a);
      final slow = cubit.load('u1');
      cubit.clear(); // logout before it answers
      storage.fetchGate!.complete();
      await slow;
      expect(cubit.state.uid, isNull);
      expect(cubit.state.watchList, isEmpty);
    });

    test('a change never lands in the NEXT user\'s lists', () async {
      storage.fetchGate = Completer<void>();
      final loadingU1 = cubit.load('u1');
      final adding = cubit.toggleWatchList(a); // waits for u1's load
      cubit.clear();
      final loadingU2 = cubit.load('u2');
      storage.fetchGate!.complete();
      await Future.wait([loadingU1, loadingU2]);
      expect(await adding, isNull);
      expect(await storage.fetchWatchList('u2'), isEmpty);
    });
  });

  group('Full app: per-user persistence across logout, login, restart', () {
    const ali = AuthUser(uid: 'ali', email: 'ali@test.com', displayName: 'Ali');
    const bob = AuthUser(uid: 'bob', email: 'bob@test.com', displayName: 'Bob');

    Future<void> login(WidgetTester tester, String email) async {
      await tester.enterText(find.byType(TextFormField).at(0), email);
      await tester.enterText(find.byType(TextFormField).at(1), 'password1');
      await tester.tap(find.text('Login'));
      await tester.pumpAndSettle();
    }

    Future<void> openProfile(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Profile'));
      await tester.pumpAndSettle();
    }

    Future<void> exit(WidgetTester tester) async {
      await tester.tap(find.text('Exit'));
      await tester.pumpAndSettle();
    }

    testWidgets('Ali saves, logs out; Bob sees nothing; Ali logs back in', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final library = InMemoryLibraryDataSource();
      final auth = FakeAuthRemoteDataSource()
        ..addAccount(ali)
        ..addAccount(bob);
      final profiles = FakeProfileRemoteDataSource([
        for (final u in [ali, bob])
          UserProfile(
            uid: u.uid,
            name: u.displayName!,
            email: u.email!,
            phone: '',
            avatarIndex: 0,
          ),
      ]);
      final deps = AppDependencies(
        authDataSource: auth,
        profileRemoteDataSource: profiles,
        libraryDataSource: library,
      );
      // Ali's saved data from an earlier session (e.g. another device).
      await library.saveToWatchList('ali', a);
      await library.saveWatched('ali', b);

      await pumpApp(tester, AppRoutes.login, dependencies: deps);
      await login(tester, 'ali@test.com');
      await openProfile(tester);
      expect(find.text('Ali'), findsOneWidget);
      expect(byLabelStart(a.title), findsOneWidget); // Watch List restored
      expect(find.text('1'), findsNWidgets(2)); // 1 saved, 1 watched

      await exit(tester);
      await login(tester, 'bob@test.com');
      await openProfile(tester);
      expect(find.text('Bob'), findsOneWidget);
      expect(byLabelStart(a.title), findsNothing); // never Ali's list
      expect(find.text('0'), findsNWidgets(2));

      await exit(tester);
      await login(tester, 'ali@test.com');
      await openProfile(tester);
      expect(byLabelStart(a.title), findsOneWidget); // restored again
      expect(await library.fetchWatchList('ali'), [a]); // logout kept it
      semantics.dispose();
    });

    testWidgets('App restart with a saved session restores the lists', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final library = InMemoryLibraryDataSource();
      await library.saveToWatchList('uid-john', a);
      final session = SignedInSession();
      final deps = AppDependencies(
        authDataSource: session.auth,
        profileRemoteDataSource: session.profiles,
        libraryDataSource: library,
      );

      await pumpApp(tester, AppRoutes.splash, dependencies: deps);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await openProfile(tester);
      expect(find.text('John Safwat'), findsOneWidget);
      expect(byLabelStart(a.title), findsOneWidget);
      semantics.dispose();
    });
  });
}
