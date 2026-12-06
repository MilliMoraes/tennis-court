BEGIN;

CREATE TABLE IF NOT EXISTS acecourt_clientes (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nome text NOT NULL CHECK (btrim(nome) <> ''),
    email text NOT NULL CHECK (btrim(email) <> ''),
    senha_hash text NOT NULL CHECK (btrim(senha_hash) <> '')
);

CREATE UNIQUE INDEX IF NOT EXISTS acecourt_clientes_email_unico
    ON acecourt_clientes (lower(email));

COMMIT;
