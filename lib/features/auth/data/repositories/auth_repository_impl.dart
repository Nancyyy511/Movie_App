import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:movie/features/auth/data/auth_error_mapper.dart';
import 'package:movie/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:movie/features/auth/domain/entities/auth_failure.dart';
import 'package:movie/features/auth/domain/entities/auth_user.dart';
import 'package:movie/features/auth/domain/repositories/auth_repository.dart';

/// Implements [AuthRepository] with an [AuthRemoteDataSource].
///
/// Its job: call the data source and turn ANY error into an [AuthFailure]
/// with a safe message (same pattern as the movie and profile repositories).
class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl(this._dataSource);

  final AuthRemoteDataSource _dataSource;

  @override
  Stream<AuthUser?> authStateChanges() => _dataSource.authStateChanges();

  @override
  AuthUser? get currentUser => _dataSource.currentUser;

  @override
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
  }) => _guard(
    () =>
        _dataSource.createAccount(name: name, email: email, password: password),
  );

  @override
  Future<AuthUser> login({required String email, required String password}) =>
      _guard(() => _dataSource.signIn(email: email, password: password));

  @override
  Future<GoogleSignInResult> signInWithGoogle() =>
      _guard(_dataSource.signInWithGoogle);

  @override
  Future<void> sendPasswordResetEmail(String email) =>
      _guard(() => _dataSource.sendPasswordResetEmail(email));

  @override
  Future<void> logout() => _guard(_dataSource.signOut);

  @override
  Future<void> deleteCurrentUser() => _guard(_dataSource.deleteCurrentUser);

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on AuthFailure {
      rethrow;
    } on FirebaseAuthException catch (error) {
      throw AuthErrorMapper.fromFirebaseAuth(error);
    } on GoogleSignInException catch (error) {
      throw AuthErrorMapper.fromGoogle(error);
    } catch (error) {
      throw AuthErrorMapper.unknown(error);
    }
  }
}
