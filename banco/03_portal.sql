-- Migração aditiva: não recria nem apaga o banco original.
BEGIN;
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE TABLE IF NOT EXISTS acecourt_credenciais (
  proprietario_id bigint PRIMARY KEY REFERENCES proprietarios(id),
  email text NOT NULL UNIQUE,
  senha_hash text NOT NULL
);
CREATE TABLE IF NOT EXISTS acecourt_sessoes (
  token_hash text PRIMARY KEY,
  proprietario_id bigint NOT NULL REFERENCES proprietarios(id),
  expira_em timestamptz NOT NULL
);
ALTER TABLE quadras ADD COLUMN IF NOT EXISTS foto_base64 text;
ALTER TABLE quadras ADD COLUMN IF NOT EXISTS foto_mime text;
CREATE TABLE IF NOT EXISTS acecourt_confirmacoes (
  reserva_id bigint PRIMARY KEY REFERENCES reservas(id),
  codigo_pendente text,
  status_envio text NOT NULL DEFAULT 'pendente' CHECK(status_envio IN ('pendente','aceito','falhou')),
  enviado_em timestamptz
);
COMMIT;
