import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme.dart';
import '../utils/money.dart';
import '../models/finance_entry.dart';
import '../models/month_summary.dart';
import '../models/savings_goal.dart';
import '../widgets/finance_widgets.dart';
import '../widgets/monthly_overview.dart';
import '../widgets/exchange_card.dart';

class DashboardView extends StatelessWidget {
  const DashboardView({
    super.key,
    required this.summary,
    required this.firstGoal,
    required this.hasNoEntries,
    required this.busy,
    required this.onCreate,
    required this.onDemo,
    required this.onShowPending,
    required this.onSelectTab,
    required this.onTogglePaid,
    required this.entryTile,
  });
  final MonthSummary summary;
  final SavingsGoal? firstGoal;
  final bool hasNoEntries;
  final bool busy;
  final VoidCallback onCreate;
  final VoidCallback onDemo;
  final VoidCallback onShowPending;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<FinanceEntry> onTogglePaid;
  final Widget Function(FinanceEntry) entryTile;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MonthlyOverview(summary: summary),
      const SizedBox(height: 20),
      if (summary.entries.any((e) => !e.isPaid)) ...[
        _pendingPanel(context, summary),
        const SizedBox(height: 20),
      ],
      if (hasNoEntries)
        Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Seu próximo passo começa aqui.',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 19),
                ),
                const SizedBox(height: 8),
                Text(
                  'Registre seu primeiro lançamento ou explore com dados fictícios.',
                  style: TextStyle(color: context.palette.muted),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: onCreate,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Começar agora'),
                    ),
                    OutlinedButton(
                      onPressed: busy ? null : onDemo,
                      child: Text(
                        busy ? 'Carregando…' : 'Explorar demonstração',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      LayoutBuilder(
        builder: (context, constraints) {
          final left = Column(
            children: [
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Últimos lançamentos',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        TextButton(
                          onPressed: () => onSelectTab(1),
                          child: const Text('Ver todos'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (summary.entries.isEmpty)
                      EmptyEntries(
                        title: 'Nenhum lançamento neste mês.',
                        subtitle: 'Que tal começar pelo café de hoje?',
                      )
                    else
                      for (final entry in summary.entries.take(5))
                        entryTile(entry),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _insight(context, summary),
              const SizedBox(height: 20),
              _goalTeaser(context),
            ],
          );
          final right = Column(
            children: [
              ExpenseChart(summary: summary),
              const SizedBox(height: 20),
              const ExchangeCard(),
            ],
          );
          return constraints.maxWidth >= 760
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 6, child: left),
                    const SizedBox(width: 20),
                    Expanded(flex: 4, child: right),
                  ],
                )
              : Column(children: [left, const SizedBox(height: 20), right]);
        },
      ),
    ],
  );
  Widget _insight(BuildContext context, MonthSummary summary) {
    final palette = context.palette;
    final text = summary.entries.isEmpty
        ? 'Registrar os pequenos gastos ajuda a enxergar o mês inteiro.'
        : summary.balance < 0
        ? 'As despesas superaram as receitas em ${money(-summary.balance)}. Reveja seus limites no planejamento.'
        : summary.income == 0
        ? 'Registre suas receitas para acompanhar o resultado do mês.'
        : '${(summary.balance / summary.income * 100).toStringAsFixed(0)}% das receitas do mês ainda não foram consumidas pelas despesas registradas.';
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: palette.soft,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lightbulb_outline_rounded, color: palette.green),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Um olhar sobre seu mês',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  text,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.6,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => onSelectTab(2),
                  child: const Text('Revisar planejamento →'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _goalTeaser(BuildContext context) {
    final palette = context.palette;
    final goal = firstGoal;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: lime,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.flag_outlined, color: onLime),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Seu próximo objetivo',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            goal?.title ?? 'O que você quer conquistar?',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            goal == null
                ? 'Um notebook, uma reserva ou uma viagem. Transforme a ideia em uma meta.'
                : '${(goal.progress * 100).toStringAsFixed(0)}% da meta já foi reservado no seu acompanhamento.',
            style: TextStyle(color: palette.muted, height: 1.5),
          ),
          if (goal != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: LinearProgressIndicator(
                value: goal.progress,
                minHeight: 8,
                borderRadius: BorderRadius.circular(8),
                backgroundColor: palette.canvas,
                color: palette.green,
              ),
            ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => onSelectTab(3),
            child: Text(
              goal == null
                  ? 'Criar minha primeira meta →'
                  : 'Acompanhar minhas metas →',
            ),
          ),
        ],
      ),
    );
  }

  Widget _pendingPanel(BuildContext context, MonthSummary summary) {
    final palette = context.palette;
    final pending = summary.entries.where((entry) => !entry.isPaid).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return Panel(
      padding: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.event_note_outlined, color: palette.coral, size: 22),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'No seu radar',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(
                onPressed: onShowPending,
                child: Text('Ver ${pending.length}'),
              ),
            ],
          ),
          Text(
            'Pendências do mês, por vencimento.',
            style: TextStyle(color: palette.muted, fontSize: 12),
          ),
          const SizedBox(height: 12),
          for (final entry in pending.take(3))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.title,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${entry.date.isBefore(today) ? 'Vencido em' : 'Vence em'} ${DateFormat('dd/MM').format(entry.date)} · ${entry.isIncome ? 'A receber' : 'A pagar'}',
                          style: TextStyle(
                            fontSize: 12,
                            color: entry.date.isBefore(today)
                                ? palette.coral
                                : palette.muted,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          money(entry.amountCents),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    onPressed: () => onTogglePaid(entry),
                    tooltip:
                        '${entry.isIncome ? 'Receber' : 'Pagar'} ${entry.title}',
                    icon: const Icon(Icons.check_rounded, size: 20),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
