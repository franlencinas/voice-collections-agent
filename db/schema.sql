DROP TABLE IF EXISTS tickets, payment_promises, calls, debts, debtors CASCADE;

CREATE TABLE debtors (
  id SERIAL PRIMARY KEY,
  full_name TEXT NOT NULL,
  doc_last4 TEXT NOT NULL,
  birth_date DATE NOT NULL,
  phone TEXT,
  opt_out BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TABLE debts (
  id SERIAL PRIMARY KEY,
  debtor_id INT NOT NULL REFERENCES debtors(id),
  product TEXT NOT NULL,
  amount NUMERIC(12,2) NOT NULL,
  days_overdue INT NOT NULL
);

CREATE TABLE calls (
  id SERIAL PRIMARY KEY,
  debtor_id INT REFERENCES debtors(id),
  started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  ended_at TIMESTAMPTZ,
  duration_s INT,
  outcome TEXT CHECK (outcome IN ('promise_registered','plan_registered','escalated','wrong_person','opt_out','no_agreement','abandoned')),
  escalated BOOLEAN NOT NULL DEFAULT FALSE,
  escalation_reason TEXT,
  csat INT CHECK (csat BETWEEN 1 AND 5),
  llm_provider TEXT,
  transcript JSONB,
  summary TEXT,
  is_demo_seed BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TABLE payment_promises (
  id SERIAL PRIMARY KEY,
  debtor_id INT NOT NULL REFERENCES debtors(id),
  debt_id INT NOT NULL REFERENCES debts(id),
  type TEXT NOT NULL CHECK (type IN ('full','plan')),
  amount NUMERIC(12,2) NOT NULL,
  installments INT,
  discount_pct NUMERIC(5,2) NOT NULL DEFAULT 0,
  due_date DATE NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE tickets (
  id SERIAL PRIMARY KEY,
  debtor_id INT REFERENCES debtors(id),
  call_id INT REFERENCES calls(id),
  reason TEXT NOT NULL,
  summary TEXT,
  status TEXT NOT NULL DEFAULT 'open',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
