-- Scratch shape for receipt_twin_test.sql (after the money-door chain + cash_wallet_scaffold.sql, which makes zad_purchases):
-- the proposals table with only the columns zad_receipt_bank_candidates reads. Never against live.
\set ON_ERROR_STOP on
create table if not exists public.zad_transaction_proposals (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  status text not null default 'awaiting_confirmation',
  txn_kind text,
  amount numeric(14, 2) not null,
  title text not null,
  merchant_name text,
  transfer_to text,
  created_at timestamptz not null default now()
);
