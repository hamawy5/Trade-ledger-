import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/ledger_models.dart';
import 'demo_data.dart';

/// Abstraction over local persistence so Phase 3 can swap in SQLite/Drift
/// or a cloud backend (Firebase/Supabase) without touching any UI code.
abstract class LedgerRepository {
  Future<LedgerSnapshot> load();
  Future<void> save(LedgerSnapshot snapshot);
}

class LocalLedgerRepository implements LedgerRepository {
  static const String _storageKey = 'trade_ledger_snapshot_v1';
  static const String _initializedKey = 'trade_ledger_initialized_v1';

  @override
  Future<LedgerSnapshot> load() async {
    final prefs = await SharedPreferences.getInstance();
    final initialized = prefs.getBool(_initializedKey) ?? false;
    final raw = prefs.getString(_storageKey);

    if (!initialized || raw == null || raw.isEmpty) {
      final demo = DemoData.createSnapshot();
      await save(demo);
      await prefs.setBool(_initializedKey, true);
      return demo;
    }

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return LedgerSnapshot.fromJson(decoded);
    } catch (_) {
      final fallback = DemoData.createSnapshot();
      await save(fallback);
      return fallback;
    }
  }

  @override
  Future<void> save(LedgerSnapshot snapshot) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(snapshot.toJson()));
    await prefs.setBool(_initializedKey, true);
  }
}

/// Pure in-memory repository for unit/widget tests.
class MemoryLedgerRepository implements LedgerRepository {
  MemoryLedgerRepository([LedgerSnapshot? initial])
      : _snapshot = initial ?? DemoData.createSnapshot();

  LedgerSnapshot _snapshot;

  @override
  Future<LedgerSnapshot> load() async => _snapshot;

  @override
  Future<void> save(LedgerSnapshot snapshot) async {
    _snapshot = snapshot;
  }
}
