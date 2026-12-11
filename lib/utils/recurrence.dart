import '../models/recurring_entry.dart';

/// Uma ocorrência mensal de uma conta recorrente.
class RecurringOccurrence {
  const RecurringOccurrence({required this.period, required this.dueDate});

  /// Identificador do mês no formato `AAAA-MM`.
  final String period;

  /// Data local em que a despesa deve ser lançada.
  final DateTime dueDate;
}

String recurringPeriod(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}';

/// Calcula a data de débito de um mês, usando o último dia quando o mês
/// é mais curto que [dayOfMonth] (ex.: dia 31 em fevereiro).
DateTime recurringDueDate({
  required int year,
  required int month,
  required int dayOfMonth,
}) {
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, dayOfMonth.clamp(1, lastDay));
}

/// Lista as ocorrências que já venceram até [today] e que ainda não foram
/// geradas. O início é o mês de [RecurringEntry.startsOn]; se ele não existir,
/// começa no mês atual. O dia de vencimento nunca é retroativo à criação.
List<RecurringOccurrence> recurringOccurrences({
  required RecurringEntry entry,
  required DateTime today,
}) {
  if (!entry.active) return const [];
  final last = DateTime(today.year, today.month, today.day);
  final startsOn = entry.startsOn;
  final first = startsOn == null
      ? DateTime(last.year, last.month, 1)
      : DateTime(startsOn.year, startsOn.month, startsOn.day);
  var month = DateTime(first.year, first.month, 1);
  final lastMonth = DateTime(last.year, last.month, 1);
  final occurrences = <RecurringOccurrence>[];
  while (!month.isAfter(lastMonth)) {
    final due = recurringDueDate(
      year: month.year,
      month: month.month,
      dayOfMonth: entry.dayOfMonth,
    );
    if (!due.isBefore(first) && !due.isAfter(last)) {
      occurrences.add(
        RecurringOccurrence(period: recurringPeriod(month), dueDate: due),
      );
    }
    month = DateTime(month.year, month.month + 1, 1);
  }
  return occurrences;
}
