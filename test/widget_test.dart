import 'package:flutter_test/flutter_test.dart';
import 'package:saldo/models/finance_entry.dart';
import 'package:saldo/models/month_summary.dart';
import 'package:saldo/utils/money.dart';

void main() {
  test('parseMoney e moneyInput preservam centavos', () {
    expect(parseMoney('1250,50'), 125050);
    expect(parseMoney('1.250,50'), 125050);
    expect(parseMoney('0,99'), 99);
    expect(parseMoney('abc'), isNull);
    expect(moneyInput(125050), '1250,50');
  });

  test('resumo mensal considera pagos e pendentes corretamente', () {
    final month = DateTime(2026, 5);
    final summary = MonthSummary([
      FinanceEntry(id: '1', title: 'Salário', category: 'Salário', amountCents: 500000, date: DateTime(2026, 5, 1), isIncome: true, isPaid: true),
      FinanceEntry(id: '2', title: 'Freela', category: 'Freelance', amountCents: 100000, date: DateTime(2026, 5, 2), isIncome: true, isPaid: false),
      FinanceEntry(id: '3', title: 'Aluguel', category: 'Moradia', amountCents: 200000, date: DateTime(2026, 5, 3), isIncome: false, isPaid: true),
      FinanceEntry(id: '4', title: 'Mercado', category: 'Alimentação', amountCents: 50000, date: DateTime(2026, 5, 4), isIncome: false, isPaid: false),
    ], month);

    expect(summary.income, 500000);
    expect(summary.expenses, 200000);
    expect(summary.balance, 300000);
    expect(summary.pendingIncome, 100000);
    expect(summary.pendingExpenses, 50000);
    expect(summary.projectedBalance, 350000);
    expect(summary.byCategory['Moradia'], 200000);
    expect(summary.byCategory['Alimentação'], isNull);
    expect(summary.committedByCategory['Alimentação'], 50000);
  });
}
