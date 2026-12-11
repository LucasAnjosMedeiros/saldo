import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/finance_database.dart';
import '../models/finance_entry.dart';
import '../models/goal_deposit.dart';
import '../models/month_summary.dart';
import '../models/recurring_entry.dart';
import '../models/savings_goal.dart';
import 'goals_view.dart';
import 'dashboard_view.dart';
import 'history_view.dart';
import 'planning_view.dart';
import 'home_navigation.dart';
import '../widgets/backup_dialog.dart';
import '../theme.dart';
import '../utils/money.dart';
import '../widgets/entry_form.dart';
import '../widgets/finance_widgets.dart';
import '../widgets/recurring_form.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.database, this.onToggleTheme});
  final FinanceDatabase? database;
  final VoidCallback? onToggleTheme;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final FinanceDatabase _database;
  List<FinanceEntry> _entries = [];
  List<SavingsGoal> _goals = [];
  List<GoalDeposit> _deposits = [];
  List<RecurringEntry> _recurring = [];
  bool _onlyPending = false;
  Map<String, int> _budgets = {};
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  int _tab = 0;
  int _filter = 0;
  String _query = '';
  bool _loading = true;
  bool _busy = false;
  String? _error;
  final _search = TextEditingController();
  RealtimeChannel? _channel;
  RealtimeChannel? _recurringChannel;
  Timer? _refreshDebounce;
  bool _refreshing = false;

  // initState é chamado uma vez por State: o banco não é aberto dentro de build.
  @override
  void initState() {
    super.initState();
    _database = widget.database ?? FinanceDatabase();
    _load();
    _subscribeRealtime();
  }

  @override
  void dispose() {
    _refreshDebounce?.cancel();
    unawaited(_removeChannels());
    _search.dispose();
    if (widget.database == null) unawaited(_database.close());
    super.dispose();
  }

  Future<void> _removeChannels() async {
    final channels = [_channel, _recurringChannel];
    _channel = null;
    _recurringChannel = null;
    for (final channel in channels) {
      if (channel == null) continue;
      try {
        await Supabase.instance.client.removeChannel(channel);
      } catch (_) {}
    }
  }

  Future<void> _load() async {
    try {
      await _database.init();
      await _refresh();
    } catch (error, stack) {
      debugPrint('Falha ao carregar dados: $error\n$stack');
      if (mounted) {
        setState(() {
          _loading = false;
          _error =
              'Nao foi possivel carregar seus dados. Verifique a conexao e tente novamente.';
        });
      }
    }
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      await _database.generateDueRecurringEntries();
      await _database.generateDueGoalContributions();
      final entries = await _database.getEntries();
      final budgets = await _database.getBudgets();
      final goals = await _database.getGoals();
      List<RecurringEntry> recurring = const [];
      try {
        recurring = await _database.getRecurringEntries();
      } catch (_) {}
      List<GoalDeposit> deposits = const [];
      try {
        deposits = await _database.getGoalDeposits();
      } catch (_) {}
      if (mounted) {
        setState(() {
          _entries = entries;
          _budgets = budgets;
          _goals = goals;
          _deposits = deposits;
          _recurring = recurring;
          _loading = false;
          _error = null;
        });
      }
    } finally {
      _refreshing = false;
    }
  }

  void _subscribeRealtime() {
    try {
      final client = Supabase.instance.client;
      final uid = client.auth.currentUser?.id;
      if (uid == null) return;
      _channel = client.channel('saldo-$uid')
        ..onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'entries',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: uid,
          ),
          callback: (_) => _scheduleRefresh(),
        )
        ..onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'budgets',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: uid,
          ),
          callback: (_) => _scheduleRefresh(),
        )
        ..onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'goals',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: uid,
          ),
          callback: (_) => _scheduleRefresh(),
        )
        ..subscribe();
      // Canal separado: se a tabela ainda não existir (recurring.sql não
      // executado), o realtime das demais tabelas continua funcionando.
      try {
        _recurringChannel = client.channel('saldo-recurring-$uid')
          ..onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'recurring_entries',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: uid,
            ),
            callback: (_) => _scheduleRefresh(),
          )
          ..subscribe();
      } catch (_) {}
    } catch (_) {}
  }

  void _scheduleRefresh() {
    _refreshDebounce?.cancel();
    _refreshDebounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) unawaited(_refresh());
    });
  }

  Future<void> _signOut() async {
    try {
      _refreshDebounce?.cancel();
      await _removeChannels();
      await Supabase.instance.client.auth.signOut();
    } catch (_) {
      _message('Nao foi possivel sair agora.');
    }
  }

  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
    }
  }

  Future<void> _edit([FinanceEntry? entry]) async {
    final now = DateTime.now();
    final date = now.year == _month.year && now.month == _month.month
        ? now
        : _month;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => EntryForm(
        entry: entry,
        initialDate: date,
        onSave: (value) async {
          await _database.saveEntry(value);
          await _refresh();
          if (mounted) {
            setState(
              () => _month = DateTime(value.date.year, value.date.month),
            );
          }
        },
      ),
    );
    if (saved == true) {
      _message(
        entry == null ? 'Lançamento adicionado.' : 'Lançamento atualizado.',
      );
    }
  }

  Future<bool> _confirm(String title, String message, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> _delete(FinanceEntry entry) async {
    if (!await _confirm(
      'Excluir lançamento?',
      '“${entry.title}” será removido do seu histórico.',
      'Excluir',
    )) {
      return;
    }
    try {
      await _database.deleteEntry(entry.id);
      await _refresh();
      _message('Lançamento excluído.');
    } catch (_) {
      _message('Não foi possível excluir. Tente novamente.');
    }
  }

  Future<void> _demo() async {
    if (_busy) return;
    if (_entries.isNotEmpty &&
        !await _confirm(
          'Adicionar exemplos?',
          'Serão adicionados lançamentos fictícios ao mês selecionado. Seus registros serão mantidos.',
          'Adicionar',
        )) {
      return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await _database.seedDemoData(_month);
      await _refresh();
      _message('Exemplos carregados. São dados fictícios para explorar o app.');
    } catch (_) {
      _message('Não foi possível carregar os exemplos.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clear() async {
    if (!await _confirm(
      'Apagar todos os dados?',
      'Todos os lancamentos, limites e metas desta conta serao apagados nos dispositivos conectados. Esta acao nao pode ser desfeita.',
      'Apagar dados',
    )) {
      return;
    }
    try {
      await _database.clearAll();
      await _refresh();
      _message('Dados apagados. Você pode começar de novo.');
    } catch (_) {
      _message('Não foi possível apagar os dados.');
    }
  }

  Future<void> _editRecurring([RecurringEntry? entry]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => RecurringForm(
        entry: entry,
        onSave: (value) async {
          await _database.saveRecurringEntry(value);
          await _refresh();
        },
      ),
    );
    if (saved == true) {
      _message(
        entry == null
            ? 'Conta recorrente criada.'
            : 'Conta recorrente atualizada.',
      );
    }
  }

  Future<void> _deleteRecurring(RecurringEntry entry) async {
    if (!await _confirm(
      'Excluir conta recorrente?',
      '“${entry.title}” será removida e não gerará novos lançamentos. Os lançamentos já criados serão mantidos.',
      'Excluir',
    )) {
      return;
    }
    try {
      await _database.deleteRecurringEntry(entry.id);
      await _refresh();
      _message('Conta recorrente excluída.');
    } catch (_) {
      _message('Não foi possível excluir a conta recorrente.');
    }
  }

  Future<void> _toggleRecurring(RecurringEntry entry) async {
    try {
      await _database.saveRecurringEntry(
        entry.active
            ? entry.copyWith(active: false)
            : entry.copyWith(active: true, startsOn: DateTime.now()),
      );
      await _refresh();
      _message(
        entry.active
            ? 'Conta recorrente pausada.'
            : 'Conta recorrente reativada.',
      );
    } catch (_) {
      _message('Não foi possível atualizar a conta recorrente.');
    }
  }

  Future<void> _budget(String category) async {
    final controller = TextEditingController(
      text: moneyInput(_budgets[category] ?? 0),
    );
    final form = GlobalKey<FormState>();
    final value = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Limite de $category'),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Este limite se repete a cada mês. Use zero para remover.',
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: controller,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Limite mensal',
                  prefixText: 'R\$ ',
                ),
                validator: (value) => parseMoney(value ?? '') == null
                    ? 'Use um valor como 500,00.'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(dialogContext, parseMoney(controller.text));
              }
            },
            child: const Text('Salvar limite'),
          ),
        ],
      ),
    );
    // O Dialog ainda anima após pop; dispose depois do fim da transição.
    await Future<void>.delayed(const Duration(milliseconds: 250));
    controller.dispose();
    if (value == null) return;
    try {
      await _database.saveBudget(category, value);
      await _refresh();
      _message('Limite atualizado.');
    } catch (_) {
      _message('Não foi possível salvar o limite.');
    }
  }

  void _about() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Um pouco mais de clareza.'),
      content: const SingleChildScrollView(
        child: Text(
          'Saldo e um projeto de organizacao financeira pessoal.\n\nSeus dados ficam salvos com seguranca na sua conta e sincronizam entre os dispositivos conectados.\n\nA cotacao do dolar vem da API publica Frankfurter. E uma referencia diaria, nao uma cotacao em tempo real. Seus lancamentos nao sao enviados a API de cambio.\n\nO resultado do mes considera receitas recebidas e despesas pagas. Pendentes entram na previsao; os limites incluem as despesas pagas e pendentes. As metas sao um acompanhamento manual e nao movimentam o saldo.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Entendi'),
        ),
      ],
    ),
  );
  void _changeMonth(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  Future<void> _togglePaid(FinanceEntry entry) async {
    try {
      await _database.saveEntry(entry.copyWith(isPaid: !entry.isPaid));
      await _refresh();
      _message(
        entry.isPaid
            ? 'Lançamento marcado como pendente.'
            : 'Lançamento concluído. Resultado atualizado.',
      );
    } catch (_) {
      _message('Não foi possível atualizar o lançamento.');
    }
  }

  Future<void> _saveGoal(SavingsGoal goal) async {
    await _database.saveGoal(goal);
    await _refresh();
    _message('Meta atualizada. Cada passo conta!');
  }

  Future<void> _contribute(
    SavingsGoal goal,
    int amountCents, {
    required bool withdraw,
  }) async {
    try {
      await _database.recordGoalContribution(
        goal,
        amountCents,
        withdraw: withdraw,
      );
      await _refresh();
      _message(withdraw ? 'Valor retirado da meta.' : 'Valor guardado na meta.');
    } catch (_) {
      _message('Não foi possível atualizar a meta.');
    }
  }

  Future<void> _deleteGoal(SavingsGoal goal) async {
    if (!await _confirm(
      'Excluir meta?',
      'O acompanhamento de “${goal.title}” será apagado. Isso não altera seus lançamentos.',
      'Excluir meta',
    )) {
      return;
    }
    try {
      await _database.deleteGoal(goal.id);
      await _refresh();
      _message('Meta excluída.');
    } catch (_) {
      _message('Não foi possível excluir a meta.');
    }
  }

  Future<void> _backup() => showDialog<void>(
    context: context,
    builder: (_) => BackupDialog(
      onExport: _database.exportBackup,
      onImport: (data) async {
        await _database.importBackup(data);
        await _refresh();
      },
    ),
  );

  void _selectTab(int index) => setState(() => _tab = index);

  void _showPending() => setState(() {
    _tab = 1;
    _onlyPending = true;
    _filter = 0;
    _query = '';
    _search.clear();
  });

  Widget _entryTile(FinanceEntry entry) => EntryTile(
    entry: entry,
    onEdit: () => _edit(entry),
    onDelete: () => _delete(entry),
    onTogglePaid: () => _togglePaid(entry),
  );

  Widget _tabContent(MonthSummary summary) => switch (_tab) {
    0 => DashboardView(
      summary: summary,
      firstGoal: _goals.firstOrNull,
      hasNoEntries: _entries.isEmpty,
      busy: _busy,
      onCreate: _edit,
      onDemo: _demo,
      onShowPending: _showPending,
      onSelectTab: _selectTab,
      onTogglePaid: _togglePaid,
      entryTile: _entryTile,
    ),
    1 => HistoryView(
      summary: summary,
      filter: _filter,
      onlyPending: _onlyPending,
      query: _query,
      search: _search,
      onQueryChanged: (value) => setState(() => _query = value),
      onFilterChanged: (value) => setState(() => _filter = value),
      onPendingChanged: (value) => setState(() => _onlyPending = value),
      onCreateRecurring: () => _editRecurring(),
      entryTile: _entryTile,
    ),
    2 => PlanningView(
      summary: summary,
      budgets: _budgets,
      recurring: _recurring,
      onEditBudget: _budget,
      onEditRecurring: _editRecurring,
      onDeleteRecurring: _deleteRecurring,
      onToggleRecurring: _toggleRecurring,
    ),
    _ => GoalsView(
      goals: _goals,
      deposits: _deposits,
      onSave: _saveGoal,
      onDelete: _deleteGoal,
      onContribute: _contribute,
    ),
  };
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final summary = MonthSummary(_entries, _month);
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            if (wide) HomeSidebar(tab: _tab, onSelectTab: _selectTab),
            Expanded(
              child: Column(
                children: [
                  HomeTopBar(
                    wide: wide,
                    dataReady: !_loading && _error == null,
                    busy: _busy,
                    onAbout: _about,
                    onBackup: _backup,
                    onDemo: _demo,
                    onClear: _clear,
                    onToggleTheme: widget.onToggleTheme,
                    onSignOut: _signOut,
                  ),
                  Expanded(
                    child: _loading
                        ? const Center(child: CircularProgressIndicator())
                        : _error != null
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.cloud_off_rounded, size: 44),
                                const SizedBox(height: 16),
                                Text(_error!),
                                TextButton(
                                  onPressed: () {
                                    setState(() => _loading = true);
                                    _load();
                                  },
                                  child: const Text('Tentar novamente'),
                                ),
                              ],
                            ),
                          )
                        : SingleChildScrollView(
                            key: ValueKey(_tab),
                            padding: EdgeInsets.fromLTRB(
                              wide ? 36 : 20,
                              28,
                              wide ? 36 : 20,
                              100,
                            ),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1180,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    HomeHeading(
                                      wide: wide,
                                      tab: _tab,
                                      month: _month,
                                      onChangeMonth: _changeMonth,
                                      onCreate: _edit,
                                    ),
                                    const SizedBox(height: 26),
                                    _tabContent(summary),
                                  ],
                                ),
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: !wide && _tab != 3 && !_loading && _error == null
          ? FloatingActionButton.extended(
              onPressed: () => _edit(),
              backgroundColor: context.palette.ink,
              foregroundColor: context.palette.surface,
              icon: const Icon(Icons.add),
              label: const Text('Novo lançamento'),
            )
          : null,
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _selectTab,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.space_dashboard_outlined),
                  selectedIcon: Icon(Icons.space_dashboard_rounded),
                  label: 'Visão geral',
                ),
                NavigationDestination(
                  icon: Icon(Icons.swap_vert_rounded),
                  label: 'Lançamentos',
                ),
                NavigationDestination(
                  icon: Icon(Icons.donut_small_outlined),
                  label: 'Planejamento',
                ),
                NavigationDestination(
                  icon: Icon(Icons.flag_outlined),
                  selectedIcon: Icon(Icons.flag_rounded),
                  label: 'Metas',
                ),
              ],
            ),
    );
  }
}
