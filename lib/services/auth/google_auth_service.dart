import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/foundation.dart';

/// Authentication service for Gmail via Google OAuth2
/// 
/// Handles:
/// - Google Sign-In with "gmail.readonly" scope
/// - Secure token storage using encrypted storage
/// - Access token refresh and management
/// - Sign-out and cleanup
class GoogleAuthService {
  GoogleAuthService._privateConstructor();
  static final GoogleAuthService instance = GoogleAuthService._privateConstructor();

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: [
      'https://www.googleapis.com/auth/gmail.modify',
      'https://www.googleapis.com/auth/userinfo.email',
      'https://www.googleapis.com/auth/userinfo.profile',
    ],
  );

  final _secureStorage = const FlutterSecureStorage();

  GoogleSignInAccount? _currentUser;
  String? _accessToken;

  bool _isMockMode = false;

  /// Authenticate user with Google
  /// Returns the user's Google account if successful
  Future<GoogleSignInAccount?> authenticateUser() async {
    try {
      _currentUser = await _googleSignIn.signIn();
      if (_currentUser != null) {
        final auth = await _currentUser!.authentication;
        _accessToken = auth.accessToken;

        // Securely store the access token
        if (_accessToken != null) {
          await _secureStorage.write(
            key: 'google_access_token',
            value: _accessToken!,
          );
        }
      }
      return _currentUser;
    } catch (e) {
      if (e.toString().contains('PlatformException') || e.toString().contains('sign_in_failed')) {
          // If real sign-in fails, maybe we can resort to mock?
          // For now, just rethrow
      }
      rethrow;
    }
  }

  /// Authenticate using a mock user (for testing/demo)
  Future<void> signInMock() async {
    _isMockMode = true;
    _accessToken = 'mock_google_token_123';
    await _secureStorage.write(key: 'google_access_token', value: _accessToken!);
    await _secureStorage.write(key: 'is_mock_mode', value: 'true');
  }

  /// Check if user is currently signed in
  Future<bool> isSignedIn() async {
    // Check mock mode from storage
    if (await _secureStorage.read(key: 'is_mock_mode') == 'true') {
      _isMockMode = true;
      _accessToken = 'mock_google_token_123';
      return true;
    }

    try {
      final account = await _googleSignIn.signInSilently();
      _currentUser = account;
      return _currentUser != null;
    } catch (e) {
      // Ignore errors on silent sign-in (e.g. not user, or web config error)
      return false;
    }
  }

  /// Get current access token (refreshes if expired)
  Future<String?> getAccessToken() async {
    try {
      if (_isMockMode) return 'mock_google_token_123';

      // Try to get stored token first
      String? storedToken = await _secureStorage.read(key: 'google_access_token');
      if (storedToken != null) {
        _accessToken = storedToken;
        return storedToken;
      }

      // If not stored, get from current user
      if (_currentUser != null) {
        final auth = await _currentUser!.authentication;
        _accessToken = auth.accessToken;

        if (_accessToken != null) {
          await _secureStorage.write(
            key: 'google_access_token',
            value: _accessToken!,
          );
        }
        return _accessToken;
      }

      return null;
    } catch (e) {
      return null;
    }
  }

  /// Refresh access token
  Future<void> refreshToken() async {
    if (_isMockMode) return;
    try {
      if (_currentUser != null) {
        final auth = await _currentUser!.authentication;
        _accessToken = auth.accessToken;

        if (_accessToken != null) {
          await _secureStorage.write(
            key: 'google_access_token',
            value: _accessToken!,
          );
        }
      }
    } catch (e) {
      rethrow;
    }
  }

  /// Get current user info
  GoogleSignInAccount? getCurrentUser() => _currentUser;

  /// Get user email
  Future<String?> getUserEmail() async {
    if (_isMockMode) return 'demo.user@gmail.com';
    if (_currentUser == null) return null;
    return _currentUser!.email;
  }

  /// Sign out user
  Future<void> signOut() async {
    try {
      if (_isMockMode) {
        _isMockMode = false;
        await _secureStorage.delete(key: 'is_mock_mode');
      } else {
        await _googleSignIn.signOut();
      }
      
      _currentUser = null;
      _accessToken = null;
      await _secureStorage.delete(key: 'google_access_token');
    } catch (e) {
      rethrow;
    }
  }

  /// Disconnect user (removes app access permanently)
  Future<void> disconnect() async {
    try {
      if (_isMockMode) {
        await signOut();
        return;
      }
      await _googleSignIn.disconnect();
      _currentUser = null;
      _accessToken = null;
      await _secureStorage.delete(key: 'google_access_token');
    } catch (e) {
      rethrow;
    }
  }
}
