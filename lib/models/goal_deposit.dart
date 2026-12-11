/// Um depósito no acompanhamento de uma meta. Não movimenta o saldo dos
/// lançamentos; serve para registrar o histórico mensal ("quanto guardei").
class GoalDeposit {
  const GoalDeposit({
    required this.id,
    required this.goalId,
    required this.amountCents,
    required this.date,
    this.source = 'manual',
    this.sourcePeriod,
  });

  final String id;
  final String goalId;

  /// Positivo para "guardar", negativo para "retirar".
  final int amountCents;

  final DateTime date;

  /// 'manual' (guardar/retirar) ou 'recurring' (valor mensal automático).
  final String source;

  /// Mês no formato `AAAA-MM`, preenchido apenas em depósitos recorrentes.
  /// O par ([goalId], [sourcePeriod]) impede duplicidade por mês.
  final String? sourcePeriod;

  Map<String, Object?> toMap() => {
    'id': id,
    'goal_id': goalId,
    'amount_cents': amountCents,
    'date': date.toIso8601String(),
    'source': source,
    if (sourcePeriod != null) 'source_period': sourcePeriod,
  };

  factory GoalDeposit.fromMap(Map<String, Object?> map) => GoalDeposit(
    id: map['id'] as String,
    goalId: map['goal_id'] as String,
    amountCents: (map['amount_cents'] as num).toInt(),
    date: DateTime.parse(map['date'] as String),
    source: map['source'] as String? ?? 'manual',
    sourcePeriod: map['source_period'] as String?,
  );
}
