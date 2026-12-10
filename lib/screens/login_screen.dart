import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.message});
  final String? message;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _showPassword = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.auth.signInWithPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = _friendly(e.message));
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Não foi possível entrar. Verifique sua conexão.',
        );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _friendly(String message) {
    final m = message.toLowerCase();
    if (m.contains('invalid login credentials'))
      return 'E-mail ou senha incorretos.';
    if (m.contains('email not confirmed'))
      return 'Confirme o e-mail da conta no Supabase.';
    if (m.contains('network')) return 'Sem conexão. Verifique a internet.';
    return 'Não foi possível entrar. Confira os dados.';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: palette.surface,
                  border: Border.all(color: palette.line),
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: lime,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.stacked_bar_chart_rounded,
                              color: onLime,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'saldo',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 30,
                              letterSpacing: -1,
                              color: palette.ink,
                            ),
                          ),
                          Text(
                            '.',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 32,
                              color: palette.green,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Seu dinheiro, com direção.',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),

                      if (widget.message != null) ...[
                        const SizedBox(height: 14),
                        Text(
                          widget.message!,
                          style: TextStyle(color: palette.muted),
                        ),
                      ],
                      const SizedBox(height: 24),
                      TextFormField(
                        controller: _email,
                        enabled: !_loading,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        decoration: const InputDecoration(
                          labelText: 'E-mail',
                          prefixIcon: Icon(Icons.mail_outline_rounded),
                        ),
                        validator: (v) =>
                            (v == null ||
                                !v.contains('@') ||
                                v.trim().length < 5)
                            ? 'Informe um e-mail válido.'
                            : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _password,
                        enabled: !_loading,
                        obscureText: !_showPassword,
                        autofillHints: const [AutofillHints.password],
                        decoration: InputDecoration(
                          labelText: 'Senha',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            tooltip: _showPassword
                                ? 'Ocultar senha'
                                : 'Mostrar senha',
                            onPressed: () =>
                                setState(() => _showPassword = !_showPassword),
                            icon: Icon(
                              _showPassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                          ),
                        ),
                        validator: (v) => (v == null || v.length < 6)
                            ? 'Informe a senha.'
                            : null,
                        onFieldSubmitted: (_) => _loading ? null : _submit(),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 14),
                        Text(_error!, style: TextStyle(color: palette.coral)),
                      ],
                      const SizedBox(height: 22),
                      FilledButton(
                        onPressed: _loading ? null : _submit,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(_loading ? 'Entrando...' : 'Entrar'),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Faça login e coloque os valores certinhos, to de olho.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
