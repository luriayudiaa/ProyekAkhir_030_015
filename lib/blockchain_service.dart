import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'models.dart';

class BlockchainService {
  static final SupabaseClient _supabase = Supabase.instance.client;

  static String _hash(String input) =>
      sha256.convert(utf8.encode(input)).toString();

  static Future<Map<String, dynamic>?> cekKode(String kode) async {
    try {
      final response = await _supabase
          .from('paspor_blocks')
          .select()
          .ilike('hash', '$kode%')
          .maybeSingle();
      return response;
    } catch (e) {
      debugPrint('Error cek kode: $e');
      return null;
    }
  }

  static Future<List<PasporBlock>> getChain(String userId) async {
    try {
      final response = await _supabase
          .from('paspor_blocks')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: true);

      return (response as List)
          .map((e) => PasporBlock.fromJson(e))
          .toList();
    } catch (e) {
      debugPrint('Error Get Chain: $e');
      return [];
    }
  }

  
  
    static Future<String?> addBlock(
      String userId, int locationId, String namaWarung) async {
    try {
      final chain = await getChain(userId);
      
      final String prevHash = chain.isEmpty 
          ? List.filled(64, '0').join() 
          : chain.last.hash;

      final waktu = DateTime.now().toUtc().toIso8601String();
      final payload = '$userId|$locationId|$waktu|$prevHash';
      final h = _hash(payload);

      
      await _supabase.from('paspor_blocks').insert({
        'user_id': userId,
        'location_id': locationId,
        'nama_warung': namaWarung,
        'prev_hash': prevHash,
        'hash': h,
      });

      return null; 
    } catch (e) {
      
      return e.toString(); 
    }
  }

  static String kodeBukti(PasporBlock b) {
    if (b.hash.length < 8) return '-';
    final k = b.hash.substring(0, 8).toUpperCase();
    return '${k.substring(0, 4)}-${k.substring(4)}';
  }

  static String _formatWaktu(DateTime t) {
    String d2(int n) => n.toString().padLeft(2, '0');
    return '${t.year.toString().padLeft(4, '0')}-${d2(t.month)}-${d2(t.day)} '
        '${d2(t.hour)}:${d2(t.minute)}:${d2(t.second)}';
  }

  static bool verifyChain(List<PasporBlock> chain) {
    String prev = List.filled(64, '0').join();
    for (final b in chain) {
      final payload =
          '${b.userId}|${b.locationId}|${_formatWaktu(b.timestamp)}|$prev';
      if (_hash(payload) != b.hash) return false;
      if (b.prevHash != prev) return false;
      prev = b.hash;
    }
    return true;
  }
}