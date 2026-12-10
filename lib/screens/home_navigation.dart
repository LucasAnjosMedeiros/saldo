import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme.dart';

class HomeSidebar extends StatelessWidget {
  const HomeSidebar({super.key, required this.tab, required this.onSelectTab});
  final int tab;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: 228,
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(right: BorderSide(color: palette.line)),
      ),
      padding: const EdgeInsets.fromLTRB(22, 30, 22, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SaldoLogo(),
          const SizedBox(height: 12),
          Text(
            'Seu dinheiro, com direção.',
            style: TextStyle(color: palette.muted, fontSize: 12),
          ),
          const SizedBox(height: 46),
          Padding(
            padding: const EdgeInsets.only(left: 12, bottom: 14),
            child: Text(
              'SEU ESPAÇO',
              style: TextStyle(
                color: palette.muted,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.7,
              ),
            ),
          ),
          for (var i = 0; i < 4; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: tab == i ? palette.navSelected : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  leading: Icon(
                    [
                      Icons.space_dashboard_outlined,
                      Icons.swap_vert_rounded,
                      Icons.donut_small_outlined,
                      Icons.flag_outlined,
                    ][i],
                    size: 22,
                    color: tab == i ? palette.green : palette.muted,
                  ),
                  title: Text(
                    ['Visão geral', 'Lançamentos', 'Planejamento', 'Metas'][i],
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: tab == i ? FontWeight.w700 : FontWeight.w500,
                      color: tab == i ? palette.green : palette.muted,
                    ),
                  ),
                  onTap: () => onSelectTab(i),
                ),
              ),
            ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              color: palette.canvas,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.spa_outlined, color: palette.green),
                const SizedBox(height: 12),
                const Text(
                  'Pequenos hábitos.\nGrandes conquistas.',
                  style: TextStyle(fontWeight: FontWeight.w700, height: 1.5),
                ),
                const SizedBox(height: 8),
                Text(
                  'Organizar hoje é cuidar do seu amanhã.',
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.muted,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class HomeTopBar extends StatelessWidget {
  const HomeTopBar({
    super.key,
    required this.wide,
    required this.dataReady,
    required this.busy,
    required this.onAbout,
    required this.onBackup,
    required this.onDemo,
    required this.onClear,
    this.onToggleTheme,
    this.onSignOut,
  });
  final bool wide;
  final bool dataReady;
  final bool busy;
  final VoidCallback onAbout;
  final VoidCallback onBackup;
  final VoidCallback onDemo;
  final VoidCallback onClear;
  final VoidCallback? onToggleTheme;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 82,
      padding: EdgeInsets.symmetric(horizontal: wide ? 36 : 20),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.line)),
      ),
      child: Row(
        children: [
          if (wide)
            Text(
              'FINANÇAS PESSOAIS',
              style: TextStyle(
                color: palette.muted,
                fontSize: 11,
                letterSpacing: 2,
                fontWeight: FontWeight.w600,
              ),
            )
          else
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: const _SaldoLogo(),
                ),
              ),
            ),
          if (wide) const Spacer(),
          if (onToggleTheme != null)
            IconButton(
              tooltip: isDark ? 'Ativar tema claro' : 'Ativar tema escuro',
              onPressed: onToggleTheme,
              icon: Icon(
                isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                color: palette.ink,
              ),
            ),
          PopupMenuButton<String>(
            tooltip: 'Configurações',
            icon: Icon(Icons.tune_rounded, color: palette.ink),
            onSelected: (value) {
              if (value == 'about') onAbout();
              if (value == 'backup' && dataReady) onBackup();
              if (value == 'demo' && dataReady) onDemo();
              if (value == 'clear' && dataReady) onClear();
              if (value == 'signout') onSignOut?.call();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'about', child: Text('Sobre o Saldo')),
              PopupMenuItem(
                value: 'backup',
                enabled: dataReady,
                child: const Text('Backup e restauracao'),
              ),
              PopupMenuItem(
                value: 'demo',
                enabled: !busy && dataReady,
                child: const Text('Carregar dados de exemplo'),
              ),
              PopupMenuItem(
                value: 'clear',
                enabled: !busy && dataReady,
                child: const Text('Apagar dados da conta'),
              ),
              if (onSignOut != null)
                const PopupMenuItem(value: 'signout', child: Text('Sair da conta')),
            ],
          ),
          const SizedBox(width: 10),
          IconButton(
            tooltip: 'Backup dos dados',
            onPressed: !dataReady ? null : onBackup,
            icon: Icon(Icons.cloud_download_outlined, color: palette.green),
          ),
        ],
      ),
    );
  }
}

class HomeHeading extends StatelessWidget {
  const HomeHeading({
    super.key,
    required this.wide,
    required this.tab,
    required this.month,
    required this.onChangeMonth,
    required this.onCreate,
  });
  final bool wide;
  final int tab;
  final DateTime month;
  final ValueChanged<int> onChangeMonth;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final title = [
      'Seu mês, mais leve.',
      'Tudo no seu lugar.',
      'Um plano para ir além.',
      'Dê um destino aos seus sonhos.',
    ][tab];
    final subtitle = [
      'Mais clareza para fazer boas escolhas.',
      'Acompanhe cada entrada e cada saída.',
      'Defina limites. Transforme intenção em hábito.',
      'Uma conquista de cada vez, em reais ou dólares.',
    ][tab];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: wide
              ? Theme.of(context).textTheme.headlineLarge
              : Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        Text(subtitle, style: TextStyle(color: palette.muted)),
        if (tab != 3) const SizedBox(height: 24),
        if (tab != 3)
          Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: palette.surface,
                  border: Border.all(color: palette.line),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Mês anterior',
                      onPressed: month.year <= 2000 && month.month == 1
                          ? null
                          : () => onChangeMonth(-1),
                      icon: const Icon(Icons.chevron_left, size: 20),
                    ),
                    Text(
                      DateFormat('MMMM yyyy', 'pt_BR').format(month),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Próximo mês',
                      onPressed: month.year >= 2100 && month.month == 12
                          ? null
                          : () => onChangeMonth(1),
                      icon: const Icon(Icons.chevron_right, size: 20),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (wide)
                FilledButton.icon(
                  onPressed: onCreate,
                  icon: const Icon(Icons.add, size: 19),
                  label: const Text('Novo lançamento'),
                ),
            ],
          ),
      ],
    );
  }
}

class _SaldoLogo extends StatelessWidget {
  const _SaldoLogo();
  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 37,
          height: 37,
          decoration: BoxDecoration(
            color: lime,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.stacked_bar_chart_rounded, color: onLime),
        ),
        const SizedBox(width: 10),
        Text(
          'saldo',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 27,
            letterSpacing: -1,
            color: palette.ink,
          ),
        ),
        Text(
          '.',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 29,
            color: palette.green,
          ),
        ),
      ],
    );
  }
}
