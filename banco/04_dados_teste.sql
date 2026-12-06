BEGIN;

INSERT INTO
    proprietarios (nome, identificador_autenticacao)
VALUES
    ('Arena AceCourt (teste)', 'acecourt-demo-portal')
ON CONFLICT (identificador_autenticacao) DO NOTHING;

INSERT INTO
    acecourt_credenciais (proprietario_id, email, senha_hash)
SELECT
    id,
    'demo@acecourt.invalid',
    crypt ('AceCourtDemo!2026', gen_salt ('bf', 12))
FROM
    proprietarios
WHERE
    identificador_autenticacao = 'acecourt-demo-portal'
ON CONFLICT DO NOTHING;

INSERT INTO
    quadras (
        proprietario_id,
        nome,
        piso,
        coberta,
        tem_iluminacao,
        valor_hora_centavos
    )
SELECT
    p.id,
    v.nome,
    v.piso,
    v.coberta,
    v.luz,
    v.preco
FROM
    proprietarios p
    CROSS JOIN (
        VALUES
            (
                '01 - Central (teste)',
                'Saibro',
                FALSE,
                TRUE,
                6000
            ),
            (
                '02 - Premium (teste)',
                'Piso rápido',
                TRUE,
                TRUE,
                9000
            ),
            (
                '03 - Jardim (teste)',
                'Saibro',
                FALSE,
                FALSE,
                5000
            ),
            (
                '04 - Arena Azul (teste)',
                'Piso rápido',
                TRUE,
                TRUE,
                8500
            ),
            ('05 - Master (teste)', 'Saibro', TRUE, TRUE, 8000),
            (
                '06 - Clube (teste)',
                'Piso rápido',
                NULL,
                TRUE,
                6500
            ),
            (
                '07 - Parque (teste)',
                'Saibro',
                FALSE,
                TRUE,
                5500
            ),
            (
                '08 - Match Point (teste)',
                'Piso rápido',
                NULL,
                FALSE,
                4500
            )
    ) AS v (nome, piso, coberta, luz, preco)
WHERE
    p.identificador_autenticacao = 'acecourt-demo-portal'
    AND NOT EXISTS (
        SELECT
            1
        FROM
            quadras q
        WHERE
            q.proprietario_id = p.id
            AND q.nome = v.nome
    );

WITH
    dias AS (
        SELECT
            (
                (now() AT TIME ZONE 'America/Sao_Paulo')::date + n
            ) AS dia
        FROM
            generate_series(1, 7) n
    ),
    slots AS (
        SELECT
            (dia + make_time(h, 0, 0)) AT TIME ZONE 'America/Sao_Paulo' AS inicio
        FROM
            dias
            CROSS JOIN generate_series(8, 19) h
    )
INSERT INTO
    horarios (quadra_id, inicio, fim)
SELECT
    q.id,
    s.inicio,
    s.inicio + interval '1 hour'
FROM
    quadras q
    JOIN proprietarios p ON p.id = q.proprietario_id
    CROSS JOIN slots s
WHERE
    p.identificador_autenticacao = 'acecourt-demo-portal'
    AND q.ativa
ON CONFLICT (quadra_id, inicio) DO NOTHING;

COMMIT;
