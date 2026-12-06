BEGIN;

CREATE TABLE IF NOT EXISTS public.acecourt_notificacoes (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    reserva_id bigint NOT NULL
        REFERENCES public.reservas (id) ON DELETE CASCADE,
    telefone_destino text NOT NULL
        CHECK (btrim(telefone_destino) <> ''),
    tipo text NOT NULL CHECK (
        tipo IN ('reserva_confirmada', 'reserva_cancelada')
    ),
    mensagem text NOT NULL CHECK (btrim(mensagem) <> ''),
    canal text NOT NULL DEFAULT 'whatsapp'
        CHECK (canal = 'whatsapp'),
    status text NOT NULL DEFAULT 'simulada'
        CHECK (status = 'simulada'),
    criado_em timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS acecourt_notificacoes_reserva_data_idx
    ON public.acecourt_notificacoes (reserva_id, criado_em DESC);

CREATE INDEX IF NOT EXISTS acecourt_notificacoes_data_idx
    ON public.acecourt_notificacoes (criado_em DESC);

COMMIT;
