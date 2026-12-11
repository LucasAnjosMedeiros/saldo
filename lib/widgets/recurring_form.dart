import 'package:flutter/material.dart';
import '../models/finance_entry.dart';
import '../models/recurring_entry.dart';
import '../theme.dart';
import '../utils/money.dart';

class RecurringForm extends StatefulWidget {
  const RecurringForm({super.key, this.entry, required this.onSave});
  final RecurringEntry? entry;
  final Future<void> Function(RecurringEntry) onSave;

  @override
  State<RecurringForm> createState() => _RecurringFormState();
}

class _RecurringFormState extends State<RecurringForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _amount;
  late final TextEditingController _day;
  late String _category;
  late bool _active;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    _title = TextEditingController(text: entry?.title ?? '');
    _amount = TextEditingController(
      text: entry == null ? '' : moneyInput(entry.amountCents),
    );
    _day = TextEditingController(text: (entry?.dayOfMonth ?? 1).toString());
    _category = entry?.category ?? expenseCategories.first;
    _active = entry?.active ?? true;
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _day.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final day = int.parse(_day.text.trim());
      final previous = widget.entry;
      // Ao reativar uma conta pausada, os débitos passam a valer a partir de
      // hoje: meses em que ela ficou pausada não são cobrados.
      final startsOn = previous == null
          ? null
          : (!previous.active && _active ? DateTime.now() : previous.startsOn);
      await widget.onSave(
        RecurringEntry(
          id: previous?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
          title: _title.text.trim(),
          category: _category,
          amountCents: parseMoney(_amount.text)!,
          dayOfMonth: day,
          active: _active,
          startsOn: startsOn,
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Não foi possível salvar. Tente novamente.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        12,
        24,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.entry == null
                          ? 'Nova conta recorrente'
                          : 'Editar conta recorrente',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                    tooltip: 'Fechar',
                  ),
                ],
              ),
              Text(
                'O valor será lançado automaticamente todos os meses, no dia escolhido. O padrão é o primeiro dia.',
                style: TextStyle(color: context.palette.muted),
              ),
              if (widget.entry != null) ...[
                const SizedBox(height: 6),
                Text(
                  'As alterações valem para os próximos lançamentos; o histórico já gerado é mantido.',
                  style: TextStyle(color: context.palette.muted, fontSize: 12),
                ),
              ],
              const SizedBox(height: 24),
              TextFormField(
                controller: _amount,
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Valor mensal',
                  prefixText: 'R\$ ',
                  hintText: '0,00',
                ),
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                ),
                validator: (value) {
                  final cents = parseMoney(value ?? '');
                  return cents == null || cents <= 0
                      ? 'Informe um valor positivo, como 125,90.'
                      : null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _title,
                enabled: !_saving,
                maxLength: 60,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Descrição',
                  hintText: 'Ex.: Aluguel',
                  counterText: '',
                ),
                validator: (value) => (value?.trim().isEmpty ?? true)
                    ? 'Dê um nome à conta recorrente.'
                    : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                key: ValueKey(_category),
                initialValue: _category,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Categoria'),
                items: expenseCategories
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _category = value!),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _day,
                enabled: !_saving,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Dia do débito',
                  hintText: '1 a 31',
                  helperText:
                      'Se o mês tiver menos dias, será usado o último dia.',
                ),
                validator: (value) {
                  final day = int.tryParse((value ?? '').trim());
                  if (day == null || day < 1 || day > 31) {
                    return 'Informe um dia entre 1 e 31.';
                  }
                  return null;
                },
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Conta ativa'),
                subtitle: Text(
                  _active
                      ? 'Vai gerar lançamentos automaticamente.'
                      : 'Pausada: não vai gerar novos lançamentos.',
                ),
                value: _active,
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _active = value),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(color: context.palette.coral),
                  ),
                ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _saving ? null : _submit,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text(_saving ? 'Salvando…' : 'Salvar conta recorrente'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
