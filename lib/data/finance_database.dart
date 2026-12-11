import 'dart:async';
import 'dart:math' as math;

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/finance_entry.dart';
import '../models/goal_deposit.dart';
import '../models/recurring_entry.dart';
import '../models/savings_goal.dart';
import '../utils/recurrence.dart';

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

  Future<void> generateDueRecurringEntries() async {
    _ensureAuth();
    try {
      await _db.rpc('generate_my_recurring_entries');
    } catch (_) {
      // A função SQL pode não ter sido instalada (ou a rede falhou).
      // O fallback abaixo mantém o recurso funcionando no dispositivo.
      try {
        await _generateDueRecurringEntriesLocally();
      } catch (_) {
        // Geração é best-effort: nunca impede o app de mostrar os dados.
      }
    }
  }

  Future<void> _generateDueRecurringEntriesLocally() async {
    List<RecurringEntry> recurring;
    try {
      recurring = await getRecurringEntries();
    } catch (_) {
      return;
    }
    if (recurring.isEmpty) return;
    final today = DateTime.now();
    final generated = <String>{};
    try {
      final rows = await _db
          .from('entries')
          .select('source_recurring_id, source_period')
          .eq('user_id', _uid);
      for (final row in (rows as List)) {
        if (row is Map &&
            row['source_recurring_id'] is String &&
            row['source_period'] is String) {
          generated.add(
            '${row['source_recurring_id']}|${row['source_period']}',
          );
        }
      }
    } catch (_) {
      return;
    }
    for (final item in recurring) {
      for (final occurrence in recurringOccurrences(
        entry: item,
        today: today,
      )) {
        final key = '${item.id}|${occurrence.period}';
        if (generated.contains(key)) continue;
        try {
          await _db.from('entries').insert({
            'id': 'rec-${item.id}-${occurrence.period}',
            'user_id': _uid,
            'title': item.title,
            'category': item.category,
            'amount_cents': item.amountCents,
            'date': occurrence.dueDate.toIso8601String(),
            'is_income': 0,
            'is_paid': 1,
            'source_recurring_id': item.id,
            'source_period': occurrence.period,
          });
          generated.add(key);
        } catch (_) {
          // O índice único garante que não haja dois débitos no mesmo mês,
          // inclusive se outro dispositivo gerar a ocorrência ao mesmo tempo.
        }
      }
    }
  }

  /// Aplica as contribuições mensais das metas (valor recorrente). É
  /// best-effort: nunca impede o app de mostrar os dados.
  Future<void> generateDueGoalContributions() async {
    _ensureAuth();
    try {
      await _db.rpc('generate_my_goal_contributions');
    } catch (_) {
      // A função SQL pode não existir (goals_recurring.sql não executado).
      // O fallback abaixo mantém o recurso funcionando no dispositivo.
      try {
        await _generateDueGoalContributionsLocally();
      } catch (_) {
        // Best-effort: geração nunca bloqueia a leitura dos dados.
      }
    }
  }

  Future<void> _generateDueGoalContributionsLocally() async {
    List<SavingsGoal> goals;
    try {
      goals = await getGoals();
    } catch (_) {
      return;
    }
    if (goals.isEmpty) return;
    final today = DateTime.now();
    final applied = <String>{};
    try {
      final rows = await _db
          .from('goal_deposits')
          .select('goal_id, source_period')
          .eq('user_id', _uid);
      for (final row in (rows as List)) {
        if (row is Map &&
            row['goal_id'] is String &&
            row['source_period'] is String) {
          applied.add('${row['goal_id']}|${row['source_period']}');
        }
      }
    } catch (_) {
      return;
    }
    final lastMonth = DateTime(today.year, today.month);
    for (final goal in goals) {
      if (goal.monthlyCents <= 0) continue;
      final startsOn = goal.startsOn;
      final first = startsOn == null
          ? DateTime(today.year, today.month, 1)
          : DateTime(startsOn.year, startsOn.month);
      var saved = goal.savedCents;
      var month = DateTime(first.year, first.month);
      while (!month.isAfter(lastMonth)) {
        final period = recurringPeriod(month);
        final key = '${goal.id}|$period';
        if (saved >= goal.targetCents) break;
        if (!applied.contains(key)) {
          final contribution = math.min(
            goal.monthlyCents,
            goal.targetCents - saved,
          );
          try {
            await _db.from('goal_deposits').insert({
              'id': 'rec-${goal.id}-$period',
              'goal_id': goal.id,
              'user_id': _uid,
              'amount_cents': contribution,
              'date': month.toIso8601String(),
              'source': 'recurring',
              'source_period': period,
            });
            saved += contribution;
            applied.add(key);
          } catch (_) {
            // O índice único garante que não haja duas contribuições no mês.
          }
        }
        month = DateTime(month.year, month.month + 1);
      }
      if (saved != goal.savedCents) {
        try {
          await _db
              .from('goals')
              .update({'saved_cents': saved})
              .eq('id', goal.id)
              .eq('user_id', _uid);
        } catch (_) {}
      }
    }
  }

  Future<List<RecurringEntry>> getRecurringEntries() async {
    _ensureAuth();
    final rows = await _db
        .from('recurring_entries')
        .select()
        .eq('user_id', _uid)
        .order('active', ascending: false)
        .order('title')
        .order('id');
    return [
      for (final row in (rows as List))
        RecurringEntry.fromMap(_safeRecurring(row as Map)),
    ];
  }

  Future<void> saveRecurringEntry(RecurringEntry entry) async {
    _ensureAuth();
    _validateRecurring(entry);
    await _db.from('recurring_entries').upsert({
      ...entry.toMap(),
      'user_id': _uid,
    });
  }

  Future<void> deleteRecurringEntry(String id) async {
    _ensureAuth();
    await _db
        .from('recurring_entries')
        .delete()
        .eq('id', id)
        .eq('user_id', _uid);
  }

  Future<List<FinanceEntry>> getEntries() async {
    _ensureAuth();
    final rows = await _db
        .from('entries')
        .select()
        .eq('user_id', _uid)
        .order('date', ascending: false)
        .order('id', ascending: false);
    return [
      for (final row in (rows as List))
        FinanceEntry.fromMap(_safeEntry(row as Map)),
    ];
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
    final rows = await _db
        .from('budgets')
        .select()
        .eq('user_id', _uid)
        .order('category');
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
      await _db
          .from('budgets')
          .delete()
          .eq('user_id', _uid)
          .eq('category', category);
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
    return [
      for (final row in (rows as List))
        SavingsGoal.fromMap(_safeGoal(row as Map)),
    ];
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

  Future<List<GoalDeposit>> getGoalDeposits() async {
    _ensureAuth();
    final rows = await _db
        .from('goal_deposits')
        .select()
        .eq('user_id', _uid)
        .order('date', ascending: false)
        .order('id', ascending: false);
    return [
      for (final row in (rows as List))
        GoalDeposit.fromMap(_safeDeposit(row as Map)),
    ];
  }

  /// Registra um depósito (ou retirada) e atualiza o total guardado da meta.
  /// O histórico é best-effort: se a tabela goal_deposits ainda não existir,
  /// apenas o total é atualizado.
  Future<void> recordGoalContribution(
    SavingsGoal goal,
    int amountCents, {
    required bool withdraw,
  }) async {
    _ensureAuth();
    if (amountCents <= 0) {
      throw ArgumentError('Informe um valor maior que zero.');
    }
    final amount = withdraw ? -amountCents : amountCents;
    final newSaved = goal.savedCents + amount;
    if (newSaved < 0 || newSaved > goal.targetCents) {
      throw ArgumentError('Valor inválido para a meta.');
    }
    await _db
        .from('goals')
        .update({'saved_cents': newSaved})
        .eq('id', goal.id)
        .eq('user_id', _uid);
    try {
      await _db.from('goal_deposits').insert({
        'id': DateTime.now().microsecondsSinceEpoch.toString(),
        'goal_id': goal.id,
        'user_id': _uid,
        'amount_cents': amount,
        'date': DateTime.now().toIso8601String(),
        'source': 'manual',
      });
    } catch (_) {
      // Sem histórico: o total guardado já foi atualizado acima.
    }
  }

  Future<Map<String, dynamic>> exportBackup() async {
    final entries = await getEntries();
    final budgets = await getBudgets();
    final goals = await getGoals();
    List<RecurringEntry> recurring;
    try {
      recurring = await getRecurringEntries();
    } catch (_) {
      // O backup continua funcionando mesmo antes de executar recurring.sql.
      recurring = const [];
    }
    List<GoalDeposit> deposits;
    try {
      deposits = await getGoalDeposits();
    } catch (_) {
      // O backup continua funcionando mesmo antes de executar goals_recurring.sql.
      deposits = const [];
    }
    return {
      'app': 'saldo',
      'schemaVersion': 4,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'entries': [for (final e in entries) e.toMap()],
      'budgets': [
        for (final item in budgets.entries)
          {'category': item.key, 'limit_cents': item.value},
      ],
      'goals': [for (final g in goals) g.toMap()],
      'recurring_entries': [for (final r in recurring) r.toMap()],
      'goal_deposits': [for (final d in deposits) d.toMap()],
    };
  }

  Future<void> importBackup(Map<String, dynamic> backup) async {
    _ensureAuth();
    final version = backup['schemaVersion'];
    if (backup['app'] != 'saldo' ||
        (version != 2 && version != 3 && version != 4)) {
      throw const FormatException('Backup incompatível.');
    }
    final entries = _readList(
      backup,
      'entries',
    ).map((r) => _validatedEntryMap(r)).toList();
    final budgets = _readList(
      backup,
      'budgets',
    ).map((r) => _validatedBudgetMap(r)).toList();
    final goals = _readList(
      backup,
      'goals',
    ).map((r) => _validatedGoalMap(r)).toList();
    final recurring = version == 3 || version == 4
        ? _readList(
            backup,
            'recurring_entries',
          ).map((r) => _validatedRecurringMap(r)).toList()
        : <Map<String, Object?>>[];
    final deposits = version == 4
        ? _readList(
            backup,
            'goal_deposits',
          ).map((r) => _validatedDepositMap(r)).toList()
        : <Map<String, Object?>>[];

    await _clearOwned();
    if (entries.isNotEmpty) {
      await _db.from('entries').insert([
        for (final e in entries) {...e, 'user_id': _uid},
      ]);
    }
    if (budgets.isNotEmpty) {
      await _db.from('budgets').insert([
        for (final b in budgets) {...b, 'user_id': _uid},
      ]);
    }
    if (goals.isNotEmpty) {
      await _db.from('goals').insert([
        for (final g in goals) {...g, 'user_id': _uid},
      ]);
    }
    if (recurring.isNotEmpty) {
      await _db.from('recurring_entries').insert([
        for (final r in recurring) {...r, 'user_id': _uid},
      ]);
    }
    if (deposits.isNotEmpty) {
      await _db.from('goal_deposits').insert([
        for (final d in deposits) {...d, 'user_id': _uid},
      ]);
    }
  }

  Future<void> clearAll() async {
    _ensureAuth();
    await _clearOwned();
  }

  Future<void> _clearOwned() async {
    await _db.from('entries').delete().eq('user_id', _uid);
    await _db.from('budgets').delete().eq('user_id', _uid);
    try {
      await _db.from('goal_deposits').delete().eq('user_id', _uid);
    } catch (_) {}
    await _db.from('goals').delete().eq('user_id', _uid);
    try {
      await _db.from('recurring_entries').delete().eq('user_id', _uid);
    } catch (_) {}
  }

  static List<Map<String, Object?>> _readList(
    Map<String, dynamic> data,
    String key,
  ) {
    final value = data[key];
    if (value is! List) throw const FormatException('Backup inválido.');
    return [
      for (final row in value)
        row is Map
            ? row.cast<String, Object?>()
            : throw const FormatException('Backup inválido.'),
    ];
  }

  static Map<String, Object?> _validatedEntryMap(Map<String, Object?> map) {
    final entry = FinanceEntry.fromMap(_safeEntry(map));
    _validateEntry(entry);
    return entry.toMap();
  }

  static Map<String, Object?> _validatedBudgetMap(Map<String, Object?> map) {
    final category = map['category'];
    final limit = map['limit_cents'];
    if (category is! String ||
        !expenseCategories.contains(category) ||
        limit is! int ||
        limit < 0 ||
        limit > _maxCents) {
      throw const FormatException('Backup inválido.');
    }
    return {'category': category, 'limit_cents': limit};
  }

  static Map<String, Object?> _validatedGoalMap(Map<String, Object?> map) {
    final goal = SavingsGoal.fromMap(_safeGoal(map));
    _validateGoal(goal);
    return goal.toMap();
  }

  static Map<String, Object?> _validatedRecurringMap(Map<String, Object?> map) {
    final entry = RecurringEntry.fromMap(_safeRecurring(map));
    _validateRecurring(entry);
    return entry.toMap();
  }

  static Map<String, Object?> _validatedDepositMap(Map<String, Object?> map) {
    final deposit = GoalDeposit.fromMap(_safeDeposit(map));
    if (deposit.id.trim().isEmpty ||
        deposit.id.length > 150 ||
        deposit.goalId.trim().isEmpty ||
        deposit.goalId.length > 150 ||
        deposit.amountCents == 0 ||
        deposit.amountCents.abs() > _maxCents ||
        !_validDate(deposit.date) ||
        !const ['manual', 'recurring'].contains(deposit.source) ||
        (deposit.sourcePeriod != null &&
            !RegExp(r'^\d{4}-\d{2}$').hasMatch(deposit.sourcePeriod!))) {
      throw const FormatException('Backup inválido.');
    }
    return deposit.toMap();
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
      if (map['source_recurring_id'] is String)
        'source_recurring_id': map['source_recurring_id'],
      if (map['source_period'] is String) 'source_period': map['source_period'],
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
      'deadline': map['deadline'] == null
          ? null
          : _safeDateIso(map['deadline']),
      'monthly_cents': (map['monthly_cents'] as num?)?.toInt() ?? 0,
      if (map['starts_on'] is String) 'starts_on': map['starts_on'],
    };
  }

  static Map<String, Object?> _safeRecurring(Map raw) {
    final map = raw.cast<String, Object?>();
    final active = map['active'];
    final startsOn = map['starts_on'];
    return {
      'id': map['id'] ?? '',
      'title': map['title'] ?? '',
      'category': map['category'] ?? '',
      'amount_cents': (map['amount_cents'] as num?)?.toInt() ?? 0,
      'day_of_month': (map['day_of_month'] as num?)?.toInt() ?? 1,
      'active': (active == false || active == 0) ? 0 : 1,
      if (startsOn is String) 'starts_on': startsOn,
    };
  }

  static Map<String, Object?> _safeDeposit(Map raw) {
    final map = raw.cast<String, Object?>();
    return {
      'id': map['id'] ?? '',
      'goal_id': map['goal_id'] ?? '',
      'amount_cents': (map['amount_cents'] as num?)?.toInt() ?? 0,
      'date': _safeDateIso(map['date']),
      'source': map['source'] ?? 'manual',
      if (map['source_period'] is String) 'source_period': map['source_period'],
    };
  }

  static String _safeDateIso(Object? value) {
    if (value is! String) return _fallbackDate.toIso8601String();
    final parsed = DateTime.tryParse(value);
    if (parsed == null || !_validDate(parsed)) {
      return _fallbackDate.toIso8601String();
    }
    return parsed.toIso8601String();
  }

  static bool _validDate(DateTime date) =>
      date.year >= 2000 && date.year <= 2100;

  static void _validateEntry(FinanceEntry entry) {
    if (entry.id.trim().isEmpty ||
        entry.id.length > 150 ||
        entry.title.trim().isEmpty ||
        entry.title.length > 60 ||
        entry.amountCents <= 0 ||
        entry.amountCents > _maxCents ||
        !_validDate(entry.date) ||
        (entry.sourceRecurringId != null &&
            entry.sourceRecurringId!.length > 150) ||
        (entry.sourcePeriod != null &&
            !RegExp(r'^\d{4}-\d{2}$').hasMatch(entry.sourcePeriod!)) ||
        (entry.sourceRecurringId == null) != (entry.sourcePeriod == null)) {
      throw ArgumentError(
        'Lançamento inválido: confira descrição, data e valor.',
      );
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
        goal.monthlyCents < 0 ||
        goal.monthlyCents > _maxCents ||
        !const ['BRL', 'USD'].contains(goal.currency) ||
        (goal.deadline != null && !_validDate(goal.deadline!)) ||
        (goal.startsOn != null && !_validDate(goal.startsOn!))) {
      throw ArgumentError(
        'Meta inválida: confira nome, moeda, data e valores.',
      );
    }
  }

  static void _validateRecurring(RecurringEntry entry) {
    if (entry.id.trim().isEmpty ||
        entry.id.length > 150 ||
        entry.title.trim().isEmpty ||
        entry.title.length > 60 ||
        entry.amountCents <= 0 ||
        entry.amountCents > _maxCents ||
        entry.dayOfMonth < 1 ||
        entry.dayOfMonth > 31 ||
        !expenseCategories.contains(entry.category) ||
        (entry.startsOn != null && !_validDate(entry.startsOn!))) {
      throw ArgumentError(
        'Conta recorrente inválida: confira nome, valor, categoria e dia.',
      );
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
      const SavingsGoal(
        id: 'demo-goal-notebook',
        title: 'Meu próximo notebook',
        targetCents: 400000,
        savedCents: 120000,
      ),
      const SavingsGoal(
        id: 'demo-goal-travel',
        title: 'Viagem dos sonhos',
        targetCents: 100000,
        savedCents: 20000,
        currency: 'USD',
      ),
    ];
    await _db.from('entries').upsert(entries);
    await _db.from('budgets').upsert([
      for (final item in limits.entries)
        {'user_id': _uid, 'category': item.key, 'limit_cents': item.value},
    ]);
    await _db.from('goals').upsert([
      for (final goal in goals) {...goal.toMap(), 'user_id': _uid},
    ]);
  }
}
