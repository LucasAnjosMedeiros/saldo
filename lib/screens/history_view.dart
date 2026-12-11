import 'package:flutter/material.dart';
import '../models/month_summary.dart';
import '../models/finance_entry.dart';
import '../theme.dart';
import '../widgets/finance_widgets.dart';

class HistoryView extends StatelessWidget {
  const HistoryView({
    super.key,
    required this.summary,
    required this.filter,
    required this.onlyPending,
    required this.query,
    required this.search,
    required this.onQueryChanged,
    required this.onFilterChanged,
    required this.onPendingChanged,
    required this.onCreateRecurring,
    required this.entryTile,
  });
  final MonthSummary summary;
  final int filter;
  final bool onlyPending;
  final String query;
  final TextEditingController search;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<int> onFilterChanged;
  final ValueChanged<bool> onPendingChanged;
  final VoidCallback onCreateRecurring;
  final Widget Function(FinanceEntry) entryTile;

  @override
  Widget build(BuildContext context) {
    final queryText = query.toLowerCase();
    final entries = summary.entries
        .where(
          (entry) =>
              (!onlyPending || !entry.isPaid) &&
              (filter == 0 ||
                  (filter == 1 ? entry.isIncome : !entry.isIncome)) &&
              ('${entry.title} ${entry.category}'.toLowerCase().contains(
                queryText,
              )),
        )
        .toList();
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: onCreateRecurring,
              icon: const Icon(Icons.autorenew_rounded, size: 18),
              label: const Text('Conta Recorrente'),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: search,
            onChanged: onQueryChanged,
            decoration: const InputDecoration(
              hintText: 'Buscar descrição ou categoria',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < 3; i++)
                ChoiceChip(
                  label: Text(['Todos', 'Receitas', 'Despesas'][i]),
                  selected: filter == i,
                  onSelected: (_) => onFilterChanged(i),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilterChip(
              label: const Text('Só pendentes'),
              selected: onlyPending,
              onSelected: onPendingChanged,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            '${entries.length} lançamento(s) no filtro',
            style: TextStyle(color: context.palette.muted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          if (entries.isEmpty)
            EmptyEntries(
              title: 'Nada por aqui ainda.',
              subtitle: 'Adicione um lançamento ou ajuste os filtros.',
            )
          else
            for (final entry in entries) entryTile(entry),
        ],
      ),
    );
  }
}
