import 'package:flutter/material.dart';
import '../models/month_summary.dart';
import '../models/finance_entry.dart';
import '../models/recurring_entry.dart';
import '../theme.dart';
import '../utils/money.dart';
import '../widgets/finance_widgets.dart';

class PlanningView extends StatelessWidget {
  const PlanningView({
    super.key,
    required this.summary,
    required this.budgets,
    required this.recurring,
    required this.onEditBudget,
    required this.onEditRecurring,
    required this.onDeleteRecurring,
    required this.onToggleRecurring,
  });
  final MonthSummary summary;
  final Map<String, int> budgets;
  final List<RecurringEntry> recurring;
  final ValueChanged<String> onEditBudget;
  final ValueChanged<RecurringEntry?> onEditRecurring;
  final ValueChanged<RecurringEntry> onDeleteRecurring;
  final ValueChanged<RecurringEntry> onToggleRecurring;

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
        const SizedBox(height: 18),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.autorenew_rounded, color: palette.green),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Contas recorrentes',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => onEditRecurring(null),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Nova'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Despesas mensais geradas automaticamente no início do mês. O valor é descontado do saldo como lançamento pago.',
                style: TextStyle(
                  color: palette.muted,
                  height: 1.5,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 14),
              if (recurring.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Nenhuma conta recorrente cadastrada.',
                    style: TextStyle(color: palette.muted),
                  ),
                )
              else
                for (final item in recurring)
                  _RecurringCard(
                    item: item,
                    onEdit: () => onEditRecurring(item),
                    onDelete: () => onDeleteRecurring(item),
                    onToggle: () => onToggleRecurring(item),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RecurringCard extends StatelessWidget {
  const _RecurringCard({
    required this.item,
    required this.onEdit,
    required this.onDelete,
    required this.onToggle,
  });
  final RecurringEntry item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.canvas,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: categoryColor(item.category).withValues(alpha: .10),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              categoryIcon(item.category),
              color: categoryColor(item.category),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${item.category} · dia ${item.dayOfMonth}',
                  style: TextStyle(color: palette.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '− ${money(item.amountCents)}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: palette.ink,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                item.active ? 'Ativa' : 'Pausada',
                style: TextStyle(
                  color: item.active ? palette.green : palette.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          PopupMenuButton<String>(
            tooltip: 'Opções da conta recorrente',
            onSelected: (value) {
              if (value == 'edit') onEdit();
              if (value == 'toggle') onToggle();
              if (value == 'delete') onDelete();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('Editar')),
              PopupMenuItem(
                value: 'toggle',
                child: Text(item.active ? 'Pausar' : 'Reativar'),
              ),
              const PopupMenuItem(value: 'delete', child: Text('Excluir')),
            ],
          ),
        ],
      ),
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
