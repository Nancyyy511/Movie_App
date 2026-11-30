import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie/core/constants/app_assets.dart';
import 'package:movie/core/error/failure.dart';
import 'package:movie/features/profile/data/datasources/library_data_source.dart';
import 'package:movie/features/profile/data/datasources/profile_remote_data_source.dart';
import 'package:movie/features/profile/data/models/user_profile_model.dart';
import 'package:movie/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';
import 'package:movie/features/profile/domain/usecases/profile_usecases.dart';

import '../../../helpers/fake_firebase.dart';

void main() {
  const nour = UserProfile(
    uid: 'u1',
    name: 'Nour',
    email: 'nour@test.com',
    phone: '01011112222',
    avatarIndex: 3,
  );

  test('ProfileRules.avatarCount matches the real avatar assets', () {
    expect(AppAssets.avatars.length, ProfileRules.avatarCount);
  });

  group('UserProfileModel (Firestore document mapping)', () {
    test('create map: every field, uid included, no timestamps', () {
      expect(UserProfileModel.toCreateMap(nour), {
        'uid': 'u1',
        'name': 'Nour',
        'email': 'nour@test.com',
        'phoneNumber': '01011112222',
        'avatarIndex': 3,
      });
    });

    test('no phone is stored as null, not ""', () {
      final map = UserProfileModel.toCreateMap(nour.copyWith(phone: ''));
      expect(map.containsKey('phoneNumber'), isTrue);
      expect(map['phoneNumber'], isNull);
    });

    test('clearing the phone on update writes null, not ""', () {
      final map = UserProfileModel.toUpdateMap(nour.copyWith(phone: '   '));
      expect(map.containsKey('phoneNumber'), isTrue);
      expect(map['phoneNumber'], isNull);
    });

    test('update map never contains uid, email or createdAt', () {
      final map = UserProfileModel.toUpdateMap(nour);
      expect(map.keys, unorderedEquals(['name', 'phoneNumber', 'avatarIndex']));
    });

    test('reads a document', () {
      final profile = UserProfileModel.fromMap('u1', {
        ...UserProfileModel.toCreateMap(nour),
        'createdAt': 'ignored',
      });
      expect(profile, nour);
    });

    test('null phone reads as "no phone"', () {
      final profile = UserProfileModel.fromMap('u1', {
        'name': 'Nour',
        'email': 'nour@test.com',
        'phoneNumber': null,
        'avatarIndex': 1,
      });
      expect(profile.phone, '');
      expect(profile.hasPhone, isFalse);
    });

    test('invalid or missing avatar index falls back to the default', () {
      for (final bad in [99, -1, 'x', null]) {
        final profile = UserProfileModel.fromMap('u1', {'avatarIndex': bad});
        expect(profile.avatarIndex, ProfileRules.defaultAvatarIndex);
      }
    });

    test('malformed document does not crash', () {
      final profile = UserProfileModel.fromMap('u1', {'name': 42});
      expect(profile.uid, 'u1');
      expect(profile.name, '');
    });
  });

  group('ProfileRepositoryImpl + profile use cases', () {
    late FakeProfileRemoteDataSource remote;
    late ProfileRepositoryImpl repository;

    setUp(() {
      remote = FakeProfileRemoteDataSource();
      repository = ProfileRepositoryImpl(remote, InMemoryLibraryDataSource());
    });

    test('create, then fetch', () async {
      await CreateProfileUseCase(repository)(nour);
      expect(await GetProfileUseCase(repository)('u1'), nour);
    });

    test('missing document -> null', () async {
      expect(await GetProfileUseCase(repository)('nobody'), isNull);
    });

    test('create never overwrites an existing profile', () async {
      remote.docs['u1'] = nour;
      final result = await CreateProfileUseCase(repository)(
        nour.copyWith(name: 'Other', avatarIndex: 0),
      );
      expect(result, nour);
      expect(remote.docs['u1'], nour);
    });

    test('update saves trimmed editable fields', () async {
      remote.docs['u1'] = nour;
      final saved = await UpdateProfileUseCase(repository)(
        nour.copyWith(name: '  New Name ', phone: ' 0109 ', avatarIndex: 8),
      );
      expect(saved.name, 'New Name');
      expect(remote.docs['u1']?.phone, '0109');
      expect(remote.docs['u1']?.avatarIndex, 8);
    });

    test('update with an invalid avatar is rejected before writing', () async {
      remote.docs['u1'] = nour;
      await expectLater(
        UpdateProfileUseCase(repository)(nour.copyWith(avatarIndex: 9)),
        throwsA(isA<Failure>()),
      );
      expect(remote.updateCalls, 0);
    });

    test('update with an empty name is rejected', () async {
      remote.docs['u1'] = nour;
      await expectLater(
        UpdateProfileUseCase(repository)(nour.copyWith(name: '   ')),
        throwsA(isA<Failure>()),
      );
    });

    test('optional phone (Google users) is valid', () async {
      final created = await CreateProfileUseCase(repository)(
        nour.copyWith(phone: ''),
      );
      expect(created.hasPhone, isFalse);
    });

    test('EnsureProfile creates a default only when missing', () async {
      final ensure = EnsureProfileUseCase(repository);
      final created = await ensure(uid: 'g1', email: 'gina@example.com');
      expect(created.name, 'gina'); // email prefix when no display name
      expect(created.avatarIndex, ProfileRules.defaultAvatarIndex);
      remote.docs['g1'] = created.copyWith(name: 'Customized');
      final again = await ensure(
        uid: 'g1',
        email: 'gina@example.com',
        displayName: 'Gina Google',
      );
      expect(again.name, 'Customized');
    });

    test('Firestore permission error -> safe Failure', () async {
      remote.fetchError = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
        message: 'RAW: Missing or insufficient permissions.',
      );
      await expectLater(
        repository.getProfile('u1'),
        throwsA(
          isA<Failure>()
              .having((f) => f.message, 'message', contains('permission'))
              .having((f) => f.message, 'message', isNot(contains('RAW'))),
        ),
      );
    });

    test('Firestore network error -> "No internet" Failure', () async {
      remote.createError = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unavailable',
      );
      await expectLater(
        repository.createProfileIfAbsent(nour),
        throwsA(
          isA<Failure>().having(
            (f) => f.message,
            'message',
            contains('internet'),
          ),
        ),
      );
    });

    test('unexpected error -> generic Failure', () async {
      remote.updateError = StateError('boom');
      await expectLater(
        repository.updateProfile(nour),
        throwsA(
          isA<Failure>().having(
            (f) => f.message,
            'message',
            isNot(contains('boom')),
          ),
        ),
      );
    });
  });

  test(
    'Unavailable profile source fails clearly (non-Firebase platforms)',
    () async {
      final repository = ProfileRepositoryImpl(
        const UnavailableProfileRemoteDataSource(),
        InMemoryLibraryDataSource(),
      );
      await expectLater(repository.getProfile('u1'), throwsA(isA<Failure>()));
    },
  );
}
