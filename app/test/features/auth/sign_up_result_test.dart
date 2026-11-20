import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  User user({required List<Map<String, dynamic>> identities}) => User.fromJson({
    'id': 'u1',
    'aud': 'authenticated',
    'email': 'a@test.dev',
    'app_metadata': <String, dynamic>{},
    'user_metadata': <String, dynamic>{},
    'created_at': '2026-11-20T00:00:00Z',
    'identities': identities,
  })!;

  final identity = {
    'id': 'u1',
    'identity_id': 'i1',
    'user_id': 'u1',
    'provider': 'email',
    'identity_data': <String, dynamic>{},
    'created_at': '2026-11-20T00:00:00Z',
    'last_sign_in_at': '2026-11-20T00:00:00Z',
    'updated_at': '2026-11-20T00:00:00Z',
  };

  test('new account without a session needs verification', () {
    expect(
      SupabaseAuthRepository.signUpResultOf(
        AuthResponse(user: user(identities: [identity])),
      ),
      SignUpResult.confirmationRequired,
    );
  });

  test('registered email (empty identities, no email sent) is rejected', () {
    expect(
      () => SupabaseAuthRepository.signUpResultOf(
        AuthResponse(user: user(identities: [])),
      ),
      throwsA(
        isA<AppException>().having(
          (e) => e.code,
          'code',
          AppErrorCode.emailAlreadyRegistered,
        ),
      ),
    );
  });
}
