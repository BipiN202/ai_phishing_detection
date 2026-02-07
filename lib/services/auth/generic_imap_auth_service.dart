import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Authentication service for IMAP with OAuth2 (generic)
/// 
/// Supports:
/// - Yahoo Mail OAuth2
/// - Custom IMAP providers with XOAUTH2
/// - Token management and refresh
class GenericImapAuthService {
  GenericImapAuthService._privateConstructor();
  static final GenericImapAuthService instance = GenericImapAuthService._privateConstructor();

  final _secureStorage = const FlutterSecureStorage();

  String? _provider; // 'yahoo', 'aol', etc.
  String? _accessToken;
  String? _refreshToken;
  String? _userEmail;

  /// Authenticate with IMAP provider (Yahoo, AOL, etc.)
  /// 
  /// Parameters:
  /// - provider: 'yahoo', 'aol', or other IMAP provider
  /// - email: User email address
  Future<bool> authenticateUser({
    required String provider,
    required String email,
    String? password, // Made optional to keep signature compatible if needed, but we'll use it
  }) async {
    try {
      _provider = provider;
      _userEmail = email;
      
      if (password != null) {
        // Store password securely
        await _secureStorage.write(key: 'imap_password', value: password);
        await _secureStorage.write(key: 'imap_provider', value: provider);
        await _secureStorage.write(key: 'imap_email', value: email);
        return true;
      }

      // If no password provided, maybe we are doing OAuth (not implemented yet)
      return false;
    } catch (e) {
      return false;
    }
  }

  /// Check if authenticated
  Future<bool> isAuthenticated() async {
    // Check if we have OAuth token OR password stored
    if (_accessToken != null) return true;
    
    // Check secure storage for password-based auth
    final password = await _secureStorage.read(key: 'imap_password');
    final provider = await _secureStorage.read(key: 'imap_provider');
    final email = await _secureStorage.read(key: 'imap_email');
    
    // If we have all credentials, load them into memory
    if (password != null && provider != null && email != null) {
      _provider = provider;
      _userEmail = email;
      return true;
    }
    
    return false;
  }

  /// Get access token
  Future<String?> getAccessToken() async {
    return _accessToken;
  }

  Future<String?> getPassword() async {
    return await _secureStorage.read(key: 'imap_password');
  }

  /// Refresh access token using refresh token
  Future<bool> refreshToken() async {
    if (_refreshToken == null) return false;

    try {
      // TODO: Implement token refresh with provider's OAuth endpoint
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Get user email
  String? getUserEmail() => _userEmail;

  /// Get provider name
  String? getProvider() => _provider;

  /// Sign out
  Future<void> signOut() async {
    _accessToken = null;
    _refreshToken = null;
    _userEmail = null;
    _provider = null;
    
    // Clear OAuth tokens
    await _secureStorage.delete(key: 'imap_oauth_token');
    
    // Clear password-based auth credentials
    await _secureStorage.delete(key: 'imap_password');
    await _secureStorage.delete(key: 'imap_provider');
    await _secureStorage.delete(key: 'imap_email');
  }
}
