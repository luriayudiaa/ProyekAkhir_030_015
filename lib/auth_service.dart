import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthResult {
  final bool ok;
  final String message;

  const AuthResult._(this.ok, this.message);

  factory AuthResult.berhasil() => const AuthResult._(true, '');
  factory AuthResult.gagal(String message) => AuthResult._(false, message);
}

class AuthService {
  static const String _kBioSession = 'bio_user';
  static const String _kBioEnabled = 'bio_enabled';
  static const String _kBioEmail = 'bio_email';
  static const String _kBioPass = 'bio_pass';

  static final SupabaseClient _supabase = Supabase.instance.client;

  static Future<AuthResult> login(String email, String password) async {
    try {
      final response = await _supabase.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );

      if (response.user != null) {
        
        await _saveBioSession(response.user!);
        await _saveCredentials(email.trim(), password);
        return AuthResult.berhasil();
      }
      return AuthResult.gagal('Login gagal, user tidak ditemukan.');
    } on AuthException catch (e) {
      return AuthResult.gagal(e.message);
    } catch (e) {
      debugPrint('Error Login: $e');
      return AuthResult.gagal('Terjadi kesalahan koneksi. Periksa internet Anda.');
    }
  }

  static Future<AuthResult> register(
    String nama,
    String email,
    String password,
  ) async {
    try {
      final response = await _supabase.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'nama': nama.trim()},
      );

      if (response.user != null) {
        return AuthResult.berhasil();
      }
      return AuthResult.gagal('Registrasi gagal.');
    } on AuthException catch (e) {
      return AuthResult.gagal(e.message);
    } catch (e) {
      debugPrint('Error Register: $e');
      return AuthResult.gagal('Terjadi kesalahan koneksi. Periksa internet Anda.');
    }
  }

  static Future<Map<String, dynamic>?> currentUser() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return null;

    final nama = user.userMetadata?['nama'] ?? user.email?.split('@').first ?? 'Pengguna';
    
    return {
      'id': user.id,
      'nama': nama,
      'email': user.email ?? '',
      'foto': user.userMetadata?['foto'],
    };
  }

  static Future<void> logout() async {
    await _supabase.auth.signOut();
  }

  
  
  static Future<void> _saveCredentials(String email, String password) async {
    final prefs = await SharedPreferences.getInstance();
    
    
    await prefs.setString(_kBioEmail, email);
    await prefs.setString(_kBioPass, password);
  }

  static Future<AuthResult> loginWithBiometrics() async {
    final prefs = await SharedPreferences.getInstance();
    final email = prefs.getString(_kBioEmail);
    final pass = prefs.getString(_kBioPass);

    if (email == null || pass == null) {
      return AuthResult.gagal('Data login biometrik tidak ditemukan. Masuk dengan email.');
    }

    
    return await login(email, pass);
  }

  static Future<void> _saveBioSession(User user) async {
    final prefs = await SharedPreferences.getInstance();
    final userJson = jsonEncode({
      'id': user.id,
      'nama': user.userMetadata?['nama'] ?? '',
      'email': user.email ?? '',
    });
    await prefs.setString(_kBioSession, userJson);
  }

  static Future<bool> isBiometricEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kBioEnabled) ?? false;
  }

  static Future<bool> enableBiometric() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return false;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kBioEnabled, true);
    await _saveBioSession(user);
    return true;
  }

  static Future<void> disableBiometric() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kBioEnabled, false);
    await prefs.remove(_kBioSession);
    await prefs.remove(_kBioEmail);
    await prefs.remove(_kBioPass);
  }

  static Future<bool> hasBiometricSession() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getBool(_kBioEnabled) ?? false) &&
        prefs.getString(_kBioEmail) != null;
  }
}