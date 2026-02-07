import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// GmailAuthService
/// - Uses `google_sign_in` to obtain OAuth credentials.
/// - Stores refresh/access tokens securely with `flutter_secure_storage`.
/// - Requests Gmail readonly scope only.
class GmailAuthService {
  GmailAuthService._privateConstructor();
  static final GmailAuthService instance = GmailAuthService._privateConstructor();

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: <String>[
      'https://www.googleapis.com/auth/gmail.readonly',
      'email',
      'profile',
    ],
  );

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  GoogleSignInAccount? _currentUser;

  Future<GoogleSignInAccount?> signIn() async {
    _currentUser = await _googleSignIn.signIn();
    if (_currentUser != null) {
      // After sign in we can obtain an authToken via authentication
      final auth = await _currentUser!.authentication;
      // Store tokens securely (refresh token may not be present in google_sign_in)
      await _secureStorage.write(key: 'access_token', value: auth.accessToken);
      await _secureStorage.write(key: 'id_token', value: auth.idToken);
    }
    return _currentUser;
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
    _currentUser = null;
    await _secureStorage.delete(key: 'access_token');
    await _secureStorage.delete(key: 'id_token');
  }

  Future<String?> getAccessToken() async {
    // Try to return stored token, otherwise refresh via GoogleSignIn
    final token = await _secureStorage.read(key: 'access_token');
    if (token != null) return token;
    if (_currentUser != null) {
      final auth = await _currentUser!.authentication;
      await _secureStorage.write(key: 'access_token', value: auth.accessToken);
      return auth.accessToken;
    }
    return null;
  }

  /// Utility to check if user is currently signed in
  Future<bool> isSignedIn() async {
    final acc = await _googleSignIn.signInSilently();
    _currentUser = acc;
    return _currentUser != null;
  }
}
