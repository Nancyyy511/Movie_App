import 'package:flutter_test/flutter_test.dart';
import 'package:movie/core/error/failure.dart';
import 'package:movie/features/movies/data/datasources/movie_sample_data_source.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/profile/data/datasources/library_data_source.dart';
import 'package:movie/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';
import 'package:movie/features/profile/domain/usecases/library_usecases.dart';
import 'package:movie/features/profile/domain/usecases/profile_usecases.dart';
import 'package:movie/features/profile/presentation/cubit/library_cubit.dart';
import 'package:movie/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:movie/features/profile/presentation/cubit/profile_state.dart';

import '../../helpers/fake_firebase.dart';

/// Storage that always fails, to check error handling end to end.
class _BrokenStorage extends InMemoryLibraryDataSource {
  @override
  Future<void> saveToWatchList(String uid, Movie movie) =>
      throw Exception('disk full');
}

void main() {
  final a = MovieSampleDataSource.movies[0];
  final b = MovieSampleDataSource.movies[1];
  late ProfileRepositoryImpl repository;
  late FakeProfileRemoteDataSource profiles;

  setUp(() {
    profiles = FakeProfileRemoteDataSource();
    repository = ProfileRepositoryImpl(profiles, InMemoryLibraryDataSource());
  });

  test('ToggleWatchList adds to the top, then removes', () async {
    final toggle = ToggleWatchListUseCase(repository);
    expect(await toggle('u1', a, isSaved: false), isTrue);
    expect(await toggle('u1', b, isSaved: false), isTrue);
    expect(await repository.getWatchList('u1'), [b, a]);
    expect(await toggle('u1', a, isSaved: true), isFalse);
    expect(await repository.getWatchList('u1'), [b]);
  });

  test('AddToHistory: newest first, no duplicates', () async {
    final add = AddToHistoryUseCase(repository);
    await add('u1', a);
    await add('u1', b);
    await add('u1', a);
    expect(await repository.getHistory('u1'), [a, b]);
  });

  test('Logout clears the lists in memory only; storage keeps them', () async {
    await ToggleWatchListUseCase(repository)('u1', a, isSaved: false);
    await AddToHistoryUseCase(repository)('u1', b);
    final cubit = LibraryCubit(
      getLibrary: GetLibraryUseCase(repository),
      toggleWatchList: ToggleWatchListUseCase(repository),
      addToHistory: AddToHistoryUseCase(repository),
    );
    await cubit.load('u1');
    cubit.clear(); // logout
    expect(cubit.state.watchList, isEmpty);
    expect(cubit.state.uid, isNull);
    final library = await GetLibraryUseCase(repository)('u1');
    expect(library.watchList, [a]);
    expect(library.history, [b]);
    await cubit.close();
  });

  test('UpdateProfile trims text fields', () async {
    profiles.docs['u1'] = const UserProfile(
      uid: 'u1',
      name: 'Old',
      email: 'n@x.com',
      phone: '',
      avatarIndex: 0,
    );
    final saved = await UpdateProfileUseCase(repository)(
      const UserProfile(
        uid: 'u1',
        name: '  Nour ',
        email: ' n@x.com ',
        phone: ' 0100 ',
        avatarIndex: 3,
      ),
    );
    expect(saved.name, 'Nour');
    expect((await GetProfileUseCase(repository)('u1'))?.phone, '0100');
  });

  test('Repository turns storage errors into a Failure', () async {
    final broken = ProfileRepositoryImpl(
      FakeProfileRemoteDataSource(),
      _BrokenStorage(),
    );
    await expectLater(broken.addToWatchList('u1', a), throwsA(isA<Failure>()));
  });

  test('ProfileCubit loads and updates the profile', () async {
    final cubit = ProfileCubit(
      ensureProfile: EnsureProfileUseCase(repository),
      updateProfile: UpdateProfileUseCase(repository),
    );
    await cubit.restore(uid: 'u1', email: 'n@x.com', displayName: 'Nour');
    expect(cubit.state, isA<ProfileLoaded>());
    final error = await cubit.updateProfile(
      cubit.profile!.copyWith(avatarIndex: 5),
    );
    expect(error, isNull);
    expect(cubit.profile!.avatarIndex, 5);
    await cubit.close();
  });

  test('LibraryCubit undoes a failed save and reports an error', () async {
    final brokenRepo = ProfileRepositoryImpl(
      FakeProfileRemoteDataSource(),
      _BrokenStorage(),
    );
    final cubit = LibraryCubit(
      getLibrary: GetLibraryUseCase(brokenRepo),
      toggleWatchList: ToggleWatchListUseCase(brokenRepo),
      addToHistory: AddToHistoryUseCase(brokenRepo),
    );
    await cubit.load('u1');
    final added = await cubit.toggleWatchList(a);
    expect(added, isNull);
    expect(cubit.state.watchList, isEmpty);
    expect(cubit.state.errorMessage, isNotNull);
    await cubit.close();
  });
}
