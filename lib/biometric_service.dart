import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

class BioResult {
  final bool success;
  final String message;
  const BioResult(this.success, this.message);
}

class BiometricService {
  static final LocalAuthentication _auth = LocalAuthentication();

  static Future<bool> isSupported() async {
    if (kIsWeb) return false;
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final deviceSupported = await _auth.isDeviceSupported();
      if (!canCheck || !deviceSupported) return false;
      final available = await _auth.getAvailableBiometrics();
      return available.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<BioResult> authenticate(String reason) async {
    if (!await isSupported()) {
      return const BioResult(false,
          'Biometrik tidak tersedia. Pastikan perangkat punya sensor dan sudah ada sidik jari/wajah terdaftar di pengaturan HP.');
    }
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );
      return ok
          ? const BioResult(true, 'Berhasil')
          : const BioResult(false, 'Verifikasi dibatalkan atau gagal.');
    } on PlatformException catch (e) {
      switch (e.code) {
        case 'LockedOut':
          return const BioResult(
              false, 'Terlalu banyak percobaan. Coba lagi beberapa saat.');
        case 'PermanentlyLockedOut':
          return const BioResult(false,
              'Biometrik terkunci. Buka kunci HP dengan PIN/pola terlebih dulu.');
        case 'NotEnrolled':
          return const BioResult(
              false, 'Belum ada sidik jari/wajah terdaftar di HP ini.');
        default:
          return BioResult(false, 'Gagal verifikasi biometrik (${e.code}).');
      }
    } catch (e) {
      return BioResult(false, 'Gagal verifikasi biometrik: $e');
    }
  }
}