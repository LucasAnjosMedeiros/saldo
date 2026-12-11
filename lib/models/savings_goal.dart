class SavingsGoal {
  const SavingsGoal({
    required this.id,
    required this.title,
    required this.targetCents,
    required this.savedCents,
    this.currency = 'BRL',
    this.deadline,
    this.monthlyCents = 0,
    this.startsOn,
  });

  final String id;
  final String title;
  final int targetCents;
  final int savedCents;
  final String currency;
  final DateTime? deadline;

  /// Valor guardado automaticamente todo mês. Zero desativa o recorrente.
  final int monthlyCents;

  /// Primeiro mês em que o valor recorrente pode ser aplicado. Ao criar uma
  /// meta, se vazio, o banco assume o primeiro dia do mês atual.
  final DateTime? startsOn;

  int get remainingCents => targetCents - savedCents;
  double get progress => targetCents <= 0 ? 0 : savedCents / targetCents;
  bool get isComplete => savedCents >= targetCents;

  SavingsGoal copyWith({
    String? title,
    int? targetCents,
    int? savedCents,
    String? currency,
    DateTime? deadline,
    bool clearDeadline = false,
    int? monthlyCents,
    DateTime? startsOn,
    bool clearStartsOn = false,
  }) => SavingsGoal(
    id: id,
    title: title ?? this.title,
    targetCents: targetCents ?? this.targetCents,
    savedCents: savedCents ?? this.savedCents,
    currency: currency ?? this.currency,
    deadline: clearDeadline ? null : (deadline ?? this.deadline),
    monthlyCents: monthlyCents ?? this.monthlyCents,
    startsOn: clearStartsOn ? null : (startsOn ?? this.startsOn),
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'title': title,
    'target_cents': targetCents,
    'saved_cents': savedCents,
    'currency': currency,
    'deadline': deadline?.toIso8601String(),
    'monthly_cents': monthlyCents,
    if (startsOn != null) 'starts_on': _dateOnly(startsOn!),
  };

  factory SavingsGoal.fromMap(Map<String, Object?> map) => SavingsGoal(
    id: map['id'] as String,
    title: map['title'] as String,
    targetCents: map['target_cents'] as int,
    savedCents: map['saved_cents'] as int,
    currency: map['currency'] as String,
    deadline: map['deadline'] == null
        ? null
        : DateTime.parse(map['deadline'] as String),
    monthlyCents: (map['monthly_cents'] as num?)?.toInt() ?? 0,
    startsOn: map['starts_on'] is String
        ? DateTime.tryParse(map['starts_on'] as String)
        : null,
  );

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
