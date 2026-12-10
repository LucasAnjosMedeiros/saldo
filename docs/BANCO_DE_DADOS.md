# Banco do Saldo

Android e Chrome acessam a API em `server/bin/api.dart`. Ela usa um usuário próprio do PostgreSQL para ler e gravar no esquema `saldo` do banco `postgres`. O SQL que cria as tabelas está em `docs/schema.sql`.

- `entries` guarda receitas e despesas com valor em centavos, data, categoria e situação.
- `budgets` guarda o limite recorrente por categoria.
- `goals` guarda metas em reais ou dólares.

No Query Tool do banco postgres, execute:

```sql
SELECT title, category, amount_cents / 100.0 AS valor, date
FROM saldo.entries ORDER BY date DESC;
```

O app confirma a gravação depois do commit da API. O backup JSON v2 da versão anterior pode ser importado pelo próprio app. A restauração substitui o conteúdo das três tabelas em uma transação.
