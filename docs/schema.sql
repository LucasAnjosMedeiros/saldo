CREATE TABLE entries (
    id varchar(150) PRIMARY KEY CHECK (trim(id) <> ''),
    title varchar(60) NOT NULL CHECK (trim(title) <> ''),
    category text NOT NULL,
    amount_cents bigint NOT NULL CHECK (amount_cents BETWEEN 1 AND 99999999999),
    date text NOT NULL CHECK (date::timestamp >= DATE '2000-01-01' AND date::timestamp < DATE '2101-01-01'),
    is_income smallint NOT NULL CHECK (is_income IN (0, 1)),
    is_paid smallint NOT NULL CHECK (is_paid IN (0, 1)),
    CHECK ((is_income = 1 AND category IN ('Salário','Freelance','Outros')) OR
           (is_income = 0 AND category IN ('Alimentação','Moradia','Transporte','Lazer','Saúde','Educação','Outros')))
);
CREATE INDEX entries_date ON entries (date);
CREATE TABLE budgets (
    category text PRIMARY KEY CHECK (category IN ('Alimentação','Moradia','Transporte','Lazer','Saúde','Educação','Outros')),
    limit_cents bigint NOT NULL CHECK (limit_cents BETWEEN 1 AND 99999999999)
);
CREATE TABLE goals (
    id varchar(150) PRIMARY KEY CHECK (trim(id) <> ''),
    title varchar(60) NOT NULL CHECK (trim(title) <> ''),
    target_cents bigint NOT NULL CHECK (target_cents BETWEEN 1 AND 99999999999),
    saved_cents bigint NOT NULL CHECK (saved_cents BETWEEN 0 AND target_cents),
    currency text NOT NULL CHECK (currency IN ('BRL','USD')),
    deadline text CHECK (deadline::timestamp >= DATE '2000-01-01' AND deadline::timestamp < DATE '2101-01-01')
);
