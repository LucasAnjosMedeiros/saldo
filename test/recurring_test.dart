import 'package:flutter_test/flutter_test.dart';
import 'package:saldo/models/finance_entry.dart';
import 'package:saldo/models/recurring_entry.dart';
import 'package:saldo/utils/recurrence.dart';

void main() {
  group('datas de vencimento', () {
    test('usa o último dia em meses mais curtos', () {
      expect(
        recurringDueDate(year: 2026, month: 2, dayOfMonth: 31),
        DateTime(2026, 2, 28),
      );
      expect(
        recurringDueDate(year: 2028, month: 2, dayOfMonth: 31),
        DateTime(2028, 2, 29),
      );
      expect(
        recurringDueDate(year: 2026, month: 4, dayOfMonth: 31),
        DateTime(2026, 4, 30),
      );
      expect(
        recurringDueDate(year: 2026, month: 3, dayOfMonth: 31),
        DateTime(2026, 3, 31),
      );
    });
  });

  group('ocorrências mensais', () {
    const entry = RecurringEntry(
      id: 'aluguel',
      title: 'Aluguel',
      category: 'Moradia',
      amountCents: 150000,
      dayOfMonth: 1,
      startsOn: null,
    );

    test('não cobra o mês anterior à criação', () {
      final occurrences = recurringOccurrences(
        entry: entry.copyWith(startsOn: DateTime(2026, 12, 10)),
        today: DateTime(2026, 12, 31),
      );
      expect(occurrences, isEmpty);
    });

    test('conta nova começando no primeiro dia gera a despesa do mês', () {
      final occurrences = recurringOccurrences(
        entry: entry.copyWith(startsOn: DateTime(2026, 12, 1)),
        today: DateTime(2026, 12, 10),
      );
      expect(occurrences.single.period, '2026-12');
      expect(occurrences.single.dueDate, DateTime(2026, 12, 1));
    });

    test('gera uma vez por mês e recupera meses sem abrir o app', () {
      final occurrences = recurringOccurrences(
        entry: entry.copyWith(startsOn: DateTime(2026, 1, 1)),
        today: DateTime(2026, 3, 15),
      );
      expect(occurrences.map((item) => item.period), [
        '2026-01',
        '2026-02',
        '2026-03',
      ]);
      expect(occurrences.map((item) => item.dueDate), [
        DateTime(2026, 1, 1),
        DateTime(2026, 2, 1),
        DateTime(2026, 3, 1),
      ]);
      expect(occurrences.map((item) => item.period).toSet().length, 3);
    });

    test('não gera o mês corrente antes do dia do débito', () {
      final occurrences = recurringOccurrences(
        entry: entry.copyWith(startsOn: DateTime(2026, 12, 1), dayOfMonth: 10),
        today: DateTime(2026, 12, 9),
      );
      expect(occurrences, isEmpty);

      final afterDue = recurringOccurrences(
        entry: entry.copyWith(startsOn: DateTime(2026, 12, 1), dayOfMonth: 10),
        today: DateTime(2026, 12, 10),
      );
      expect(afterDue.single.period, '2026-12');
    });

    test('conta pausada não gera ocorrências', () {
      final occurrences = recurringOccurrences(
        entry: entry.copyWith(startsOn: DateTime(2026, 1, 1), active: false),
        today: DateTime(2026, 3, 15),
      );
      expect(occurrences, isEmpty);
    });

    test('dia 31 vira o último dia de fevereiro', () {
      final occurrences = recurringOccurrences(
        entry: entry.copyWith(startsOn: DateTime(2026, 1, 1), dayOfMonth: 31),
        today: DateTime(2026, 3, 31),
      );
      expect(occurrences.map((item) => item.dueDate), [
        DateTime(2026, 1, 31),
        DateTime(2026, 2, 28),
        DateTime(2026, 3, 31),
      ]);
    });
  });

  group('serialização', () {
    test('lê active como booleano ou 0/1 vindo do banco e do backup', () {
      final active = RecurringEntry.fromMap({
        'id': '1',
        'title': 'Internet',
        'category': 'Moradia',
        'amount_cents': 9990,
        'day_of_month': 5,
        'active': true,
        'starts_on': '2026-12-01',
      });
      expect(active.active, isTrue);
      expect(active.startsOn, DateTime(2026, 12, 1));

      final paused = RecurringEntry.fromMap({
        'id': '2',
        'title': 'Internet',
        'category': 'Moradia',
        'amount_cents': 9990,
        'day_of_month': 5,
        'active': 0,
      });
      expect(paused.active, isFalse);
      expect(paused.startsOn, isNull);
    });

    test('envia active como booleano e starts_on apenas quando definido', () {
      const entry = RecurringEntry(
        id: '1',
        title: 'Internet',
        category: 'Moradia',
        amountCents: 9990,
        dayOfMonth: 5,
        active: false,
      );
      expect(entry.toMap()['active'], isFalse);
      expect(entry.toMap().containsKey('starts_on'), isFalse);
      expect(
        entry.copyWith(startsOn: DateTime(2026, 12, 10)).toMap()['starts_on'],
        '2026-12-10',
      );
    });

    test('backup preserva a origem dos lançamentos recorrentes', () {
      final entry = FinanceEntry(
        id: 'rec-aluguel-2026-12',
        title: 'Aluguel',
        category: 'Moradia',
        amountCents: 150000,
        date: DateTime(2026, 12, 1),
        isIncome: false,
        sourceRecurringId: 'aluguel',
        sourcePeriod: '2026-12',
      );
      final map = entry.toMap();
      expect(map['source_recurring_id'], 'aluguel');
      expect(map['source_period'], '2026-12');

      final restored = FinanceEntry.fromMap(map);
      expect(restored.sourceRecurringId, 'aluguel');
      expect(restored.sourcePeriod, '2026-12');
      expect(restored.copyWith(isPaid: false).sourcePeriod, '2026-12');

      final common = FinanceEntry(
        id: 'comum',
        title: 'Mercado',
        category: 'Alimentação',
        amountCents: 1000,
        date: DateTime(2026, 12, 2),
        isIncome: false,
      );
      expect(common.toMap().containsKey('source_recurring_id'), isFalse);
    });
  });
}
