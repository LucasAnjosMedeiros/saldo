import 'package:flutter/material.dart';
import '../models/month_summary.dart';
import '../models/finance_entry.dart';
import '../theme.dart';
import '../utils/money.dart';
import '../widgets/finance_widgets.dart';

class PlanningView extends StatelessWidget {
  const PlanningView({
    super.key,
    required this.summary,
    required this.budgets,
    required this.onEditBudget,
  });
  final MonthSummary summary;
  final Map<String, int> budgets;
  final ValueChanged<String> onEditBudget;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final committed = summary.committedByCategory;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: palette.soft,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Icon(Icons.track_changes_rounded, color: palette.green),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Seus limites se repetem a cada mês. O consumo inclui despesas pagas e pendentes do mês selecionado.',
                  style: TextStyle(color: palette.ink, height: 1.5),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        for (final category in expenseCategories)
          _BudgetCard(
            category: category,
            spent: committed[category] ?? 0,
            limit: budgets[category] ?? 0,
            onEdit: () => onEditBudget(category),
          ),
      ],
    );
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({
    required this.category,
    required this.spent,
    required this.limit,
    required this.onEdit,
  });
  final String category;
  final int spent;
  final int limit;
  final VoidCallback onEdit;

  bool get overLimit => limit > 0 && spent > limit;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Panel(
        padding: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  categoryIcon(category),
                  color: categoryColor(category),
                  size: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    category,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Flexible(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: onEdit,
                      child: Text(
                        limit > 0 ? 'Editar limite' : 'Definir limite',
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${money(spent)} comprometidos',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  limit > 0 ? 'de ${money(limit)}' : 'Sem limite',
                  style: TextStyle(color: palette.muted, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 14),
            LinearProgressIndicator(
              value: limit == 0 ? 0 : (spent / limit).clamp(0, 1),
              backgroundColor: palette.canvas,
              color: overLimit ? palette.coral : palette.green,
              minHeight: 7,
              borderRadius: BorderRadius.circular(10),
            ),
            if (limit > 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  overLimit
                      ? '${money(spent - limit)} acima do limite'
                      : '${money(limit - spent)} disponíveis no limite',
                  style: TextStyle(
                    fontSize: 12,
                    color: overLimit ? palette.coral : palette.muted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
