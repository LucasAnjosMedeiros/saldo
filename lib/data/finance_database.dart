import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/finance_entry.dart';
import '../models/savings_goal.dart';

class FinanceDatabase {
  FinanceDatabase({SupabaseClient? client}) : _client = client;
  final SupabaseClient? _client;
  static const _maxCents = 99999999999;
  static final _fallbackDate = DateTime.utc(2000);

  SupabaseClient get _db => _client ?? Supabase.instance.client;
  String get _uid => _db.auth.currentUser?.id ?? '';

  void _ensureAuth() {
    if (_uid.isEmpty) {
      throw StateError('Faça login para acessar seus dados.');
    }
  }

  Future<void> init() async {}

  Future<void> close() async {}

  Future<void> dispose() => close();

  Future<List<FinanceEntry>> getEntries() async {
    _ensureAuth();
    final rows = await _db
        .from('entries')
        .select()
        .eq('user_id', _uid)
        .order('date', ascending: false)
        .order('id', ascending: false);
    return [for (final row in (rows as List)) FinanceEntry.fromMap(_safeEntry(row as Map))];
  }

  Future<void> saveEntry(FinanceEntry entry) async {
    _ensureAuth();
    _validateEntry(entry);
    await _db.from('entries').upsert({...entry.toMap(), 'user_id': _uid});
  }

  Future<void> deleteEntry(String id) async {
    _ensureAuth();
    await _db.from('entries').delete().eq('id', id).eq('user_id', _uid);
  }

  Future<Map<String, int>> getBudgets() async {
    _ensureAuth();
    final rows = await _db.from('budgets').select().eq('user_id', _uid).order('category');
    return {
      for (final row in (rows as List))
        if (row['category'] is String && row['limit_cents'] is int)
          row['category'] as String: row['limit_cents'] as int,
    };
  }

  Future<void> saveBudget(String category, int amountCents) async {
    _ensureAuth();
    if (!expenseCategories.contains(category) ||
        amountCents < 0 ||
        amountCents > _maxCents) {
      throw ArgumentError('Categoria ou limite inválido.');
    }
    if (amountCents == 0) {
      await _db.from('budgets').delete().eq('user_id', _uid).eq('category', category);
      return;
    }
    await _db.from('budgets').upsert({
      'user_id': _uid,
      'category': category,
      'limit_cents': amountCents,
    });
  }

  Future<List<SavingsGoal>> getGoals() async {
    _ensureAuth();
    final rows = await _db
        .from('goals')
        .select()
        .eq('user_id', _uid)
        .order('title')
        .order('id');
    return [for (final row in (rows as List)) SavingsGoal.fromMap(_safeGoal(row as Map))];
  }

  Future<void> saveGoal(SavingsGoal goal) async {
    _ensureAuth();
    _validateGoal(goal);
    await _db.from('goals').upsert({...goal.toMap(), 'user_id': _uid});
  }

  Future<void> deleteGoal(String id) async {
    _ensureAuth();
    await _db.from('goals').delete().eq('id', id).eq('user_id', _uid);
  }

  Future<Map<String, dynamic>> exportBackup() async {
    final entries = await getEntries();
    final budgets = await getBudgets();
    final goals = await getGoals();
    return {
      'app': 'saldo',
      'schemaVersion': 2,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'entries': [for (final e in entries) e.toMap()],
      'budgets': [
        for (final item in budgets.entries)
          {'category': item.key, 'limit_cents': item.value},
      ],
      'goals': [for (final g in goals) g.toMap()],
    };
  }

  Future<void> importBackup(Map<String, dynamic> backup) async {
    _ensureAuth();
    if (backup['app'] != 'saldo' || backup['schemaVersion'] != 2) {
      throw const FormatException('Backup incompatível.');
    }
    final entries = _readList(backup, 'entries').map((r) => _validatedEntryMap(r)).toList();
    final budgets = _readList(backup, 'budgets').map((r) => _validatedBudgetMap(r)).toList();
    final goals = _readList(backup, 'goals').map((r) => _validatedGoalMap(r)).toList();

    await _clearOwned();
    if (entries.isNotEmpty) {
      await _db.from('entries').insert([for (final e in entries) {...e, 'user_id': _uid}]);
    }
    if (budgets.isNotEmpty) {
      await _db.from('budgets').insert([for (final b in budgets) {...b, 'user_id': _uid}]);
    }
    if (goals.isNotEmpty) {
      await _db.from('goals').insert([for (final g in goals) {...g, 'user_id': _uid}]);
    }
  }

  Future<void> clearAll() async {
    _ensureAuth();
    await _clearOwned();
  }

  Future<void> _clearOwned() async {
    await _db.from('entries').delete().eq('user_id', _uid);
    await _db.from('budgets').delete().eq('user_id', _uid);
    await _db.from('goals').delete().eq('user_id', _uid);
  }

  static List<Map<String, Object?>> _readList(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value is! List) throw const FormatException('Backup inválido.');
    return [for (final row in value) row is Map ? row.cast<String, Object?>() : throw const FormatException('Backup inválido.')];
  }

  static Map<String, Object?> _validatedEntryMap(Map<String, Object?> map) {
    final entry = FinanceEntry.fromMap(_safeEntry(map));
    _validateEntry(entry);
    return entry.toMap();
  }

  static Map<String, Object?> _validatedBudgetMap(Map<String, Object?> map) {
    final category = map['category'];
    final limit = map['limit_cents'];
    if (category is! String || !expenseCategories.contains(category) || limit is! int || limit < 0 || limit > _maxCents) {
      throw const FormatException('Backup inválido.');
    }
    return {'category': category, 'limit_cents': limit};
  }

  static Map<String, Object?> _validatedGoalMap(Map<String, Object?> map) {
    final goal = SavingsGoal.fromMap(_safeGoal(map));
    _validateGoal(goal);
    return goal.toMap();
  }

  static Map<String, Object?> _safeEntry(Map raw) {
    final map = raw.cast<String, Object?>();
    return {
      'id': map['id'] ?? '',
      'title': map['title'] ?? '',
      'category': map['category'] ?? '',
      'amount_cents': (map['amount_cents'] as num?)?.toInt() ?? 0,
      'date': _safeDateIso(map['date']),
      'is_income': (map['is_income'] as num?)?.toInt() ?? 0,
      'is_paid': (map['is_paid'] as num?)?.toInt() ?? 1,
    };
  }

  static Map<String, Object?> _safeGoal(Map raw) {
    final map = raw.cast<String, Object?>();
    return {
      'id': map['id'] ?? '',
      'title': map['title'] ?? '',
      'target_cents': (map['target_cents'] as num?)?.toInt() ?? 0,
      'saved_cents': (map['saved_cents'] as num?)?.toInt() ?? 0,
      'currency': map['currency'] ?? 'BRL',
      'deadline': map['deadline'] == null ? null : _safeDateIso(map['deadline']),
    };
  }

  static String _safeDateIso(Object? value) {
    if (value is! String) return _fallbackDate.toIso8601String();
    final parsed = DateTime.tryParse(value);
    if (parsed == null || !_validDate(parsed)) return _fallbackDate.toIso8601String();
    return parsed.toIso8601String();
  }

  static bool _validDate(DateTime date) => date.year >= 2000 && date.year <= 2100;

  static void _validateEntry(FinanceEntry entry) {
    if (entry.id.trim().isEmpty ||
        entry.id.length > 150 ||
        entry.title.trim().isEmpty ||
        entry.title.length > 60 ||
        entry.amountCents <= 0 ||
        entry.amountCents > _maxCents ||
        !_validDate(entry.date)) {
      throw ArgumentError('Lançamento inválido: confira descrição, data e valor.');
    }
    final categories = entry.isIncome ? incomeCategories : expenseCategories;
    if (!categories.contains(entry.category)) {
      throw ArgumentError('Categoria inválida para esse lançamento.');
    }
  }

  static void _validateGoal(SavingsGoal goal) {
    if (goal.id.trim().isEmpty ||
        goal.id.length > 150 ||
        goal.title.trim().isEmpty ||
        goal.title.length > 60 ||
        goal.targetCents <= 0 ||
        goal.targetCents > _maxCents ||
        goal.savedCents < 0 ||
        goal.savedCents > goal.targetCents ||
        !const ['BRL', 'USD'].contains(goal.currency) ||
        (goal.deadline != null && !_validDate(goal.deadline!))) {
      throw ArgumentError('Meta inválida: confira nome, moeda, data e valores.');
    }
  }

  Future<void> seedDemoData(DateTime month) async {
    _ensureAuth();
    final monthKey = '${month.year}-${month.month.toString().padLeft(2, '0')}';
    final examples = <(String, String, int, int, bool)>[
      ('Salário do mês', 'Salário', 480000, 5, true),
      ('Projeto freelance', 'Freelance', 40000, 18, true),
      ('Aluguel', 'Moradia', 145000, 6, false),
      ('Compras do mercado', 'Alimentação', 42800, 8, false),
      ('Almoços da semana', 'Alimentação', 24900, 20, false),
      ('Transporte do mês', 'Transporte', 18900, 10, false),
      ('Farmácia', 'Saúde', 12500, 16, false),
      ('Curso de Flutter', 'Educação', 15900, 21, false),
      ('Passeio de fim de semana', 'Lazer', 24500, 24, false),
    ];
    final entries = <Map<String, Object?>>[];
    for (var i = 0; i < examples.length; i++) {
      final (title, category, cents, day, income) = examples[i];
      entries.add({
        ...FinanceEntry(
          id: 'demo-$monthKey-$i',
          title: title,
          category: category,
          amountCents: cents,
          date: DateTime(month.year, month.month, day),
          isIncome: income,
        ).toMap(),
        'user_id': _uid,
      });
    }
    const limits = {
      'Alimentação': 80000,
      'Moradia': 160000,
      'Transporte': 25000,
      'Lazer': 30000,
      'Saúde': 20000,
      'Educação': 20000,
    };
    final goals = [
      const SavingsGoal(id: 'demo-goal-notebook', title: 'Meu próximo notebook', targetCents: 400000, savedCents: 120000),
      const SavingsGoal(id: 'demo-goal-travel', title: 'Viagem dos sonhos', targetCents: 100000, savedCents: 20000, currency: 'USD'),
    ];
    await _db.from('entries').upsert(entries);
    await _db.from('budgets').upsert([
      for (final item in limits.entries)
        {'user_id': _uid, 'category': item.key, 'limit_cents': item.value},
    ]);
    await _db.from('goals').upsert([for (final goal in goals) {...goal.toMap(), 'user_id': _uid}]);
  }
}
