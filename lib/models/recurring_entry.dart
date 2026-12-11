/// Uma conta recorrente gera uma despesa paga no início de cada mês.
/// O período gerado é identificado por [id] + mês, o que impede duplicidade.
class RecurringEntry {
  const RecurringEntry({
    required this.id,
    required this.title,
    required this.category,
    required this.amountCents,
    required this.dayOfMonth,
    this.active = true,
    this.startsOn,
  });

  final String id;
  final String title;
  final String category;
  final int amountCents;
  final int dayOfMonth;
  final bool active;

  /// Primeiro dia permitido para gerar débitos. Ao reativar uma conta
  /// pausada, este campo avança para hoje para não cobrar meses antigos.
  final DateTime? startsOn;

  RecurringEntry copyWith({
    String? title,
    String? category,
    int? amountCents,
    int? dayOfMonth,
    bool? active,
    DateTime? startsOn,
  }) => RecurringEntry(
    id: id,
    title: title ?? this.title,
    category: category ?? this.category,
    amountCents: amountCents ?? this.amountCents,
    dayOfMonth: dayOfMonth ?? this.dayOfMonth,
    active: active ?? this.active,
    startsOn: startsOn ?? this.startsOn,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'title': title,
    'category': category,
    'amount_cents': amountCents,
    'day_of_month': dayOfMonth,
    'active': active,
    if (startsOn != null) 'starts_on': _dateOnly(startsOn!),
  };

  factory RecurringEntry.fromMap(Map<String, Object?> map) {
    final active = map['active'];
    final startsOn = map['starts_on'];
    return RecurringEntry(
      id: map['id'] as String,
      title: map['title'] as String,
      category: map['category'] as String,
      amountCents: (map['amount_cents'] as num).toInt(),
      dayOfMonth: (map['day_of_month'] as num).toInt(),
      active: active == null || active == true || active == 1,
      startsOn: startsOn is String ? DateTime.tryParse(startsOn) : null,
    );
  }

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
