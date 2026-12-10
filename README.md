# Saldo

**Seu dinheiro, com direção.** App de finanças pessoais em Flutter (Android/iOS) com dados sincronizados pela conta (Supabase) e cotação USD/BRL (Frankfurter).

## O que faz
- Visão geral mensal (recebido/pago, pendências, previsão), lançamentos (pago/pendente, filtros/busca/edição/exclusão), planejamento por categoria, metas em BRL/USD, backup/restauração JSON, dados de exemplo, tema claro/escuro.
- **Sincronização (1 login compartilhado):** você e sua esposa usam o **mesmo e-mail/senha** nos dois celulares; os dados ficam na mesma conta e atualizam nos dois.

## Configuração (uma vez) — Supabase grátis
1. Crie um projeto em https://supabase.com (free tier). Anote **Project URL** e a chave **anon/public** (NUNCA use service_role).
2. No Supabase > SQL Editor, execute o conteúdo de supabase_schema.sql (cria tabelas + RLS para o usuário acessar só os próprios dados).
3. Em Authentication > Users, crie **um usuário** (e-mail/senha) que será o login compartilhado do casal. (Se "Confirm email" estiver ligado, confirme o e-mail.)
4. Copie .env.example para .env.local (ou defina no CI) e preencha. **Não commite chaves reais** (.env* já ignorado, exceto o exemplo).

Limites do plano grátis (confira no painel): projeto pode pausar por inatividade e há cotas de uso/armazenamento; para produção/maior volume, migre para plano pago.

## Executar
`ash
flutter pub get
flutter run --dart-define-from-file=.env.local          # Android (celular/emulador)
flutter run -d chrome --dart-define-from-file=.env.local
`
Builds:
`ash
flutter build apk --dart-define-from-file=.env.local
flutter build appbundle --dart-define-from-file=.env.local
flutter build ios --dart-define-from-file=.env.local    # requer macOS/Xcode
`
Sem o arquivo: --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...

## iOS
O projeto iOS foi gerado (ios/). Para publicar/rodar em iPhone real é preciso macOS + Xcode (conta Apple). O código Dart é o mesmo do Android.

## Segurança
- Sem chaves no código; apenas a chave **anon** (pública) vai no app, protegida por **RLS** no banco.
- Comunicação HTTPS com Supabase/Frankfurter. Dados pessoais não são enviados à API de câmbio.
- Não exponha a chave service_role.

## Backup
Configurações > Backup e restauração: exporta/importa JSON (a restauração substitui os dados da conta após confirmação). Útil como cópia de segurança.

## Verificação
`ash
flutter analyze
flutter test
`

## Estrutura
- lib/ UI, modelos, estado e acesso a dados (Supabase).
- supabase_schema.sql esquema/RLS.
- server/ legado da versão local (não usado pela versão sincronizada).
