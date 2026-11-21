import 'package:flutter_test/flutter_test.dart';
import 'package:movie/core/error/failure.dart';
import 'package:movie/features/movies/data/datasources/movie_sample_data_source.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/profile/data/datasources/profile_local_data_source.dart';
import 'package:movie/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';
import 'package:movie/features/profile/domain/usecases/library_usecases.dart';
import 'package:movie/features/profile/domain/usecases/profile_usecases.dart';
import 'package:movie/features/profile/presentation/cubit/library_cubit.dart';
import 'package:movie/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:movie/features/profile/presentation/cubit/profile_state.dart';

/// Storage that always fails, to check error handling end to end.
class _BrokenStorage extends InMemoryProfileDataSource {
  @override
  Future<void> writeWatchList(List<Movie> movies) =>
      throw Exception('disk full');
}

void main() {
  final a = MovieSampleDataSource.movies[0];
  final b = MovieSampleDataSource.movies[1];
  late ProfileRepositoryImpl repository;

  setUp(() => repository = ProfileRepositoryImpl(InMemoryProfileDataSource()));

  test('ToggleWatchList adds to the top, then removes', () async {
    final toggle = ToggleWatchListUseCase(repository);
    expect(await toggle(a), [a]);
    expect(await toggle(b), [b, a]);
    expect(await toggle(a), [b]);
  });

  test('AddToHistory: newest first, no duplicates', () async {
    final add = AddToHistoryUseCase(repository);
    await add(a);
    await add(b);
    expect(await add(a), [a, b]);
  });

  test('ClearLibrary empties both lists', () async {
    await ToggleWatchListUseCase(repository)(a);
    await AddToHistoryUseCase(repository)(b);
    await ClearLibraryUseCase(repository)();
    final library = await GetLibraryUseCase(repository)();
    expect(library.watchList, isEmpty);
    expect(library.history, isEmpty);
  });

  test('UpdateProfile trims text fields', () async {
    final saved = await UpdateProfileUseCase(repository)(
      const UserProfile(
        name: '  Nour ',
        email: ' n@x.com ',
        phone: ' 0100 ',
        avatarIndex: 3,
      ),
    );
    expect(saved.name, 'Nour');
    expect((await GetProfileUseCase(repository)()).phone, '0100');
  });

  test('Repository turns storage errors into a Failure', () async {
    final broken = ProfileRepositoryImpl(_BrokenStorage());
    await expectLater(broken.saveWatchList([a]), throwsA(isA<Failure>()));
  });

  test('ProfileCubit loads and updates the profile', () async {
    final cubit = ProfileCubit(
      getProfile: GetProfileUseCase(repository),
      updateProfile: UpdateProfileUseCase(repository),
    );
    await cubit.load();
    expect(cubit.state, isA<ProfileLoaded>());
    final error = await cubit.updateProfile(
      cubit.profile!.copyWith(avatarIndex: 5),
    );
    expect(error, isNull);
    expect(cubit.profile!.avatarIndex, 5);
    await cubit.close();
  });

  test('LibraryCubit keeps lists and reports an error message', () async {
    final brokenRepo = ProfileRepositoryImpl(_BrokenStorage());
    final cubit = LibraryCubit(
      getLibrary: GetLibraryUseCase(brokenRepo),
      toggleWatchList: ToggleWatchListUseCase(brokenRepo),
      addToHistory: AddToHistoryUseCase(brokenRepo),
      clearLibrary: ClearLibraryUseCase(brokenRepo),
    );
    final added = await cubit.toggleWatchList(a);
    expect(added, isNull);
    expect(cubit.state.watchList, isEmpty);
    expect(cubit.state.errorMessage, isNotNull);
    await cubit.close();
  });
}
