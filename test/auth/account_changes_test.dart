import 'dart:convert';

import 'package:bottles_up_user/features/auth/models/auth_state.dart';
import 'package:bottles_up_user/features/auth/providers/auth_provider.dart';
import 'package:bottles_up_user/features/auth/services/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

class _Memory extends GotrueAsyncStorage {
  final Map<String, String> _kept = {};
  @override
  Future<String?> getItem({required String key}) async => _kept[key];
  @override
  Future<void> setItem({required String key, required String value}) async => _kept[key] = value;
  @override
  Future<void> removeItem({required String key}) async => _kept.remove(key);
}

// The profile tab shows the name and picture of the signed-in account, so it has to hear about a change to them.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, dynamic> user(Map<String, dynamic> metadata) =>
      {'id': 'u1', 'aud': 'authenticated', 'email': 'dana@example.com', 'app_metadata': <String, dynamic>{}, 'user_metadata': metadata, 'created_at': '2026-01-01T00:00:00Z'};

  setUpAll(() async {
    await Supabase.initialize(
      url: 'https://site.test',
      anonKey: 'anon-key',
      httpClient: MockClient((request) async {
        final body = request.method == 'PUT' ? user(Map<String, dynamic>.from((jsonDecode(request.body) as Map)['data'] as Map)) : <Object>[];
        return http.Response(jsonEncode(body), 200, request: request, headers: {'content-type': 'application/json'});
      }),
      authOptions: FlutterAuthClientOptions(localStorage: const EmptyLocalStorage(), pkceAsyncStorage: _Memory(), detectSessionInUri: false, autoRefreshToken: false),
      debug: false,
    );
  });

  tearDownAll(() async => Supabase.instance.dispose());

  test('a change to the signed-in account replaces what the screens show', () async {
    String part(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
    final exp = DateTime.now().add(const Duration(days: 30)).millisecondsSinceEpoch ~/ 1000;
    await Supabase.instance.client.auth.recoverSession(jsonEncode({
      'access_token': '${part({'alg': 'HS256'})}.${part({'sub': 'u1', 'exp': exp, 'role': 'authenticated'})}.x',
      'token_type': 'bearer',
      'expires_in': 3600,
      'expires_at': exp,
      'refresh_token': 'r',
      'user': user({'name': 'Dana'}),
    }));

    final notifier = AuthNotifier(AuthService());
    addTearDown(notifier.dispose);
    var latest = const AuthState.initial();
    notifier.addListener((s) => latest = s);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    String? name() => latest.maybeMap(authenticated: (s) => s.user.userMetadata?['name'] as String?, orElse: () => null);
    expect(name(), 'Dana');

    await Supabase.instance.client.auth.updateUser(UserAttributes(data: {'name': 'Dana Lee'}));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(name(), 'Dana Lee');
  });
}
