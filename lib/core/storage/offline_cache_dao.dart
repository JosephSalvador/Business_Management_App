import 'dart:convert';

import 'package:drift/drift.dart';

import 'local_database.dart';

class OfflineCacheDao {
  OfflineCacheDao(this._db, {String? Function()? tenantIdOf})
      : _tenantIdOf = tenantIdOf;

  final LocalDatabase _db;
  final String? Function()? _tenantIdOf;

  static const _prefix = 'offline_cache:';
  static const _tenantPrefix = 'offline_cache:t:';

  String _formatKey(String key) {
    final tenantId = _tenantIdOf?.call()?.trim();
    if (tenantId != null && tenantId.isNotEmpty) {
      return '$_tenantPrefix$tenantId:$key';
    }
    return '$_prefix$key';
  }

  Future<void> save(String key, Map<String, dynamic> data) async {
    try {
      final formattedKey = _formatKey(key);
      await _db
          .into(_db.metaEntries)
          .insertOnConflictUpdate(
            MetaEntriesCompanion(
              key: Value(formattedKey),
              value: Value(jsonEncode(data)),
              updatedAt: Value(DateTime.now().toUtc()),
            ),
          )
          .timeout(const Duration(milliseconds: 2000));
    } catch (_) {
      // Offline cache persistence failure is non-fatal; continue silently.
    }
  }

  Future<Map<String, dynamic>?> load(String key) async {
    try {
      final formattedKey = _formatKey(key);
      final row = await (_db.select(_db.metaEntries)
            ..where((t) => t.key.equals(formattedKey)))
          .getSingleOrNull()
          .timeout(const Duration(milliseconds: 1500));

      if (row == null) return null;

      final decoded = jsonDecode(row.value);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<DateTime?> getLastUpdated(String key) async {
    try {
      final formattedKey = _formatKey(key);
      final row = await (_db.select(_db.metaEntries)
            ..where((t) => t.key.equals(formattedKey)))
          .getSingleOrNull()
          .timeout(const Duration(milliseconds: 1500));
      return row?.updatedAt;
    } catch (_) {
      return null;
    }
  }

  Future<void> clear(String key) async {
    try {
      final formattedKey = _formatKey(key);
      await (_db.delete(_db.metaEntries)
            ..where((t) => t.key.equals(formattedKey)))
          .go()
          .timeout(const Duration(milliseconds: 2000));
    } catch (_) {}
  }

  /// Removes all cached entries owned by [tenantId].
  Future<void> clearForTenant(String tenantId) async {
    try {
      final cleanTenant = tenantId.trim();
      if (cleanTenant.isEmpty) return;
      final prefix = '$_tenantPrefix$cleanTenant:';
      final rows = await (_db.select(_db.metaEntries)
            ..where((t) => t.key.like('$prefix%')))
          .get()
          .timeout(const Duration(milliseconds: 2000));
      final keysToDelete = [
        for (final row in rows)
          if (row.key.startsWith(prefix)) row.key,
      ];
      if (keysToDelete.isNotEmpty) {
        await (_db.delete(_db.metaEntries)
              ..where((t) => t.key.isIn(keysToDelete)))
            .go()
            .timeout(const Duration(milliseconds: 2000));
      }
    } catch (_) {}
  }

  /// Removes all cached entries (both tenant-scoped and legacy un-scoped).
  Future<void> clearAll() async {
    try {
      final rows = await (_db.select(_db.metaEntries)
            ..where((t) => t.key.like('$_prefix%')))
          .get()
          .timeout(const Duration(milliseconds: 2000));
      final keysToDelete = [
        for (final row in rows)
          if (row.key.startsWith(_prefix)) row.key,
      ];
      if (keysToDelete.isNotEmpty) {
        await (_db.delete(_db.metaEntries)
              ..where((t) => t.key.isIn(keysToDelete)))
            .go()
            .timeout(const Duration(milliseconds: 2000));
      }
    } catch (_) {}
  }

  /// Removes legacy un-scoped `offline_cache:*` rows (those lacking a `t:<tenantId>:` prefix).
  Future<void> clearLegacyUnscoped() async {
    try {
      final rows = await (_db.select(_db.metaEntries)
            ..where((t) => t.key.like('$_prefix%')))
          .get()
          .timeout(const Duration(milliseconds: 2000));
      final keysToDelete = [
        for (final row in rows)
          if (row.key.startsWith(_prefix) && !row.key.startsWith(_tenantPrefix))
            row.key,
      ];
      if (keysToDelete.isNotEmpty) {
        await (_db.delete(_db.metaEntries)
              ..where((t) => t.key.isIn(keysToDelete)))
            .go()
            .timeout(const Duration(milliseconds: 2000));
      }
    } catch (_) {}
  }
}
