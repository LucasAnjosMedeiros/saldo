import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saldo/models/month_summary.dart';
import 'package:saldo/models/recurring_entry.dart';
import 'package:saldo/screens/planning_view.dart';
import 'package:saldo/theme.dart';
import 'package:saldo/widgets/recurring_form.dart';

Future<void> _openForm(WidgetTester tester, Widget form) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: appTheme,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => form,
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('cadastra conta recorrente com valor, descrição e categoria', (
    tester,
  ) async {
    RecurringEntry? saved;
    await _openForm(
      tester,
      RecurringForm(onSave: (entry) async => saved = entry),
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '1234,56');
    await tester.enterText(fields.at(1), 'Aluguel');
    await tester.enterText(fields.at(2), '5');
    await tester.ensureVisible(find.text('Salvar conta recorrente'));
    await tester.tap(find.text('Salvar conta recorrente'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.title, 'Aluguel');
    expect(saved!.amountCents, 123456);
    expect(saved!.dayOfMonth, 5);
    expect(saved!.category, 'Alimentação');
    expect(saved!.active, isTrue);
    expect(saved!.startsOn, isNull);
  });

  testWidgets('edita mantendo a data de início ao trocar a descrição', (
    tester,
  ) async {
    final startsOn = DateTime(2026, 1, 1);
    RecurringEntry? saved;
    await _openForm(
      tester,
      RecurringForm(
        entry: RecurringEntry(
          id: 'internet',
          title: 'Internet',
          category: 'Moradia',
          amountCents: 9990,
          dayOfMonth: 10,
          startsOn: startsOn,
        ),
        onSave: (entry) async => saved = entry,
      ),
    );

    await tester.enterText(find.byType(TextFormField).at(1), 'Internet fibra');
    await tester.ensureVisible(find.text('Salvar conta recorrente'));
    await tester.tap(find.text('Salvar conta recorrente'));
    await tester.pumpAndSettle();

    expect(saved!.id, 'internet');
    expect(saved!.title, 'Internet fibra');
    expect(saved!.startsOn, startsOn);
  });

  testWidgets('reativar conta pausada recomeça os débitos a partir de hoje', (
    tester,
  ) async {
    final now = DateTime.now();
    RecurringEntry? saved;
    await _openForm(
      tester,
      RecurringForm(
        entry: RecurringEntry(
          id: 'internet',
          title: 'Internet',
          category: 'Moradia',
          amountCents: 9990,
          dayOfMonth: 10,
          active: false,
          startsOn: DateTime(2026, 1, 1),
        ),
        onSave: (entry) async => saved = entry,
      ),
    );

    await tester.ensureVisible(find.text('Conta ativa'));
    await tester.tap(find.text('Conta ativa'));
    await tester.pump();
    await tester.ensureVisible(find.text('Salvar conta recorrente'));
    await tester.tap(find.text('Salvar conta recorrente'));
    await tester.pumpAndSettle();

    expect(saved!.active, isTrue);
    expect(saved!.startsOn, isNotNull);
    expect(saved!.startsOn!.year, now.year);
    expect(saved!.startsOn!.month, now.month);
    expect(saved!.startsOn!.day, now.day);
  });

  testWidgets('planejamento permite editar, pausar e excluir a conta', (
    tester,
  ) async {
    final entry = RecurringEntry(
      id: 'aluguel',
      title: 'Aluguel',
      category: 'Moradia',
      amountCents: 150000,
      dayOfMonth: 1,
      startsOn: DateTime(2026, 1, 1),
    );
    RecurringEntry? edited;
    RecurringEntry? paused;
    RecurringEntry? deleted;

    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: PlanningView(
              summary: MonthSummary([], DateTime(2026, 12)),
              budgets: const {},
              recurring: [entry],
              onEditBudget: (_) {},
              onEditRecurring: (value) => edited = value,
              onDeleteRecurring: (value) => deleted = value,
              onToggleRecurring: (value) => paused = value,
            ),
          ),
        ),
      ),
    );

    final menu = find.byType(PopupMenuButton<String>);
    await tester.ensureVisible(menu);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();
    expect(edited?.id, 'aluguel');

    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pausar'));
    await tester.pumpAndSettle();
    expect(paused?.id, 'aluguel');

    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Excluir'));
    await tester.pumpAndSettle();
    expect(deleted?.id, 'aluguel');
  });
}
