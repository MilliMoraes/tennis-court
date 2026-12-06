BEGIN;

ALTER TABLE public.eventos_reserva ADD COLUMN IF NOT EXISTS motivo text;

COMMIT;
