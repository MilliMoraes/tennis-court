#!/usr/bin/env python3
"""Testes de integração do WhatsApp simulado do AceCourt.

Usa a API local e consultas SELECT no PostgreSQL.
Cria três reservas fictícias no banco local; não envia WhatsApp nem cobra pagamentos.
"""
from __future__ import annotations

import getpass
import json
import os
import secrets
import subprocess
import sys
from datetime import date, timedelta
from urllib.error import HTTPError, URLError
from urllib.parse import urlencode
from urllib.request import Request, urlopen

BASE = os.environ.get("ACECOURT_API_URL", "http://127.0.0.1:8080").rstrip("/")
DB_HOST = os.environ.get("ACECOURT_DB_HOST", "127.0.0.1")
DB_PORT = os.environ.get("ACECOURT_DB_PORTA", "5432")
DB_NAME = os.environ.get("ACECOURT_DB_NOME", "acecourt")
DB_USER = os.environ.get("ACECOURT_DB_USUARIO", "postgres")


class TestFailure(Exception):
    pass


def api(method: str, path: str, payload=None):
    data = None if payload is None else json.dumps(payload).encode("utf-8")
    headers = {"Accept": "application/json"}
    if data is not None:
        headers["Content-Type"] = "application/json"
    req = Request(BASE + path, data=data, headers=headers, method=method)
    try:
        with urlopen(req, timeout=20) as response:
            raw = response.read().decode("utf-8")
            return json.loads(raw) if raw else None
    except HTTPError as exc:
        raw = exc.read().decode("utf-8", errors="replace")
        try:
            detail = json.loads(raw)
        except Exception:
            detail = raw
        raise TestFailure(f"{method} {path}: HTTP {exc.code} — {detail}") from exc
    except URLError as exc:
        raise TestFailure(
            f"Não consegui acessar {BASE}. Confirme se a API está aberta no outro terminal. Detalhe: {exc}"
        ) from exc


def psql_scalar(sql: str, password: str) -> str:
    env = os.environ.copy()
    env["PGPASSWORD"] = password
    cmd = [
        "psql", "-X", "-A", "-t", "-v", "ON_ERROR_STOP=1",
        "-h", DB_HOST, "-p", DB_PORT, "-U", DB_USER, "-d", DB_NAME,
        "-c", sql,
    ]
    result = subprocess.run(
        cmd, text=True, capture_output=True, env=env, timeout=20
    )
    if result.returncode != 0:
        raise TestFailure(
            "Consulta ao PostgreSQL falhou: "
            + (result.stderr.strip() or result.stdout.strip())
        )
    return result.stdout.strip()


def count_notification(reservation_id: int, kind: str, password: str) -> int:
    value = psql_scalar(
        "SELECT count(*) FROM public.acecourt_notificacoes "
        f"WHERE reserva_id = {reservation_id} AND tipo = '{kind}';",
        password,
    )
    return int(value or "0")


def new_phone() -> str:
    # Número fictício de 11 dígitos; nenhuma mensagem é enviada.
    return "319" + f"{secrets.randbelow(100_000_000):08d}"


def find_slots():
    courts = api("GET", "/quadras")
    if not isinstance(courts, list) or not courts:
        raise TestFailure("A API não retornou quadras ativas em GET /quadras.")

    found = []
    seen = set()
    start_day = date.today() + timedelta(days=3)

    for offset in range(0, 45):
        day = (start_day + timedelta(days=offset)).isoformat()
        for court in courts:
            court_id = court.get("id")
            if court_id is None:
                continue
            query = urlencode({"quadraId": str(court_id), "data": day})
            slots = api("GET", "/horarios?" + query)
            if not isinstance(slots, list):
                continue
            for slot in slots:
                slot_id = str(slot.get("id", ""))
                if slot_id and slot_id not in seen:
                    seen.add(slot_id)
                    found.append({
                        "id": slot_id,
                        "quadra": court.get("nome", "Quadra"),
                        "data": day,
                    })
                    if len(found) >= 3:
                        return found
    raise TestFailure(
        "Não encontrei três horários livres nos próximos 45 dias, "
        "a partir de três dias no futuro. Nenhuma reserva de teste foi criada. "
        "Cadastre mais horários no painel e execute novamente."
    )


def create_reservation(slot, consent: bool):
    phone = new_phone()
    result = api("POST", "/reservas", {
        "horarioId": slot["id"],
        "nomeCliente": "Teste Automatizado AceCourt",
        "telefone": phone,
        "whatsapp": consent,
    })
    return {
        "id": int(result["id"]),
        "code": result["codigoAcesso"],
        "phone": phone,
        "slot": slot,
    }


def payment(reservation, approve: bool):
    return api("POST", "/pagamentos", {
        "reservaId": str(reservation["id"]),
        "telefone": reservation["phone"],
        "codigo": reservation["code"],
        "metodo": "pix",
        "simularAprovacao": approve,
    })


def consultation(reservation):
    return api("POST", "/reservas/consulta", {
        "telefone": reservation["phone"],
        "codigo": reservation["code"],
    })


def check(condition: bool, message: str):
    if not condition:
        raise TestFailure(message)
    print("[OK] " + message)


def main():
    print("ACECOURT — TESTES AUTOMÁTICOS DO WHATSAPP SIMULADO")
    print("API:", BASE)
    print("Nenhum pagamento real ou envio de WhatsApp será realizado.")
    print("O teste criará três reservas fictícias e manterá os registros no banco.")
    if input("Deseja continuar? [s/N] ").strip().lower() not in ("s", "sim"):
        print("Teste cancelado. Nenhum registro foi criado.")
        return 0

    health = api("GET", "/health")
    check(isinstance(health, dict) and health.get("ok") is True,
          "API respondeu ao endpoint /health")

    password = os.environ.get("ACECOURT_DB_SENHA")
    if not password:
        password = getpass.getpass("Senha do PostgreSQL (não será exibida): ")
    psql_scalar("SELECT 1;", password)
    check(True, "Conexão de leitura com PostgreSQL confirmada")

    slots = find_slots()
    print("Horários de teste selecionados:")
    for index, slot in enumerate(slots, start=1):
        print(f"  {index}. {slot['quadra']} — {slot['data']} — horário ID {slot['id']}")

    # 1. Aprovação com consentimento: deve criar confirmação simulada.
    approved = create_reservation(slots[0], True)
    approved_result = payment(approved, True)
    check(approved_result.get("status") == "aprovado",
          "Pagamento de teste aprovado")
    check(approved_result.get("notificacaoSimulada") is True,
          "API informou que registrou a confirmação simulada")
    check(
        count_notification(approved["id"], "reserva_confirmada", password) == 1,
        "Uma confirmação foi gravada no banco",
    )
    confirmation = consultation(approved)
    check(
        confirmation.get("status_envio") == "confirmação simulada registrada",
        "Consulta da reserva identifica a confirmação simulada",
    )

    # 2. Recusa com consentimento: não deve criar confirmação.
    declined = create_reservation(slots[1], True)
    declined_result = payment(declined, False)
    check(declined_result.get("status") == "recusado",
          "Pagamento de teste recusado")
    check(
        declined_result.get("notificacaoSimulada") is False,
        "Pagamento recusado não gera confirmação",
    )
    check(
        count_notification(declined["id"], "reserva_confirmada", password) == 0,
        "Nenhuma mensagem foi gravada para o pagamento recusado",
    )
    declined_view = consultation(declined)
    check(
        declined_view.get("status_envio") == "aguardando evento",
        "Reserva recusada permanece sem confirmação enviada",
    )

    # 3. Aprovação sem consentimento: não deve criar mensagem.
    no_consent = create_reservation(slots[2], False)
    no_consent_result = payment(no_consent, True)
    check(no_consent_result.get("status") == "aprovado",
          "Pagamento aprovado sem consentimento")
    check(
        no_consent_result.get("notificacaoSimulada") is False,
        "Sem consentimento, a API não registra mensagem",
    )
    check(
        count_notification(no_consent["id"], "reserva_confirmada", password) == 0,
        "Banco não contém mensagem para reserva sem consentimento",
    )
    no_consent_view = consultation(no_consent)
    check(
        no_consent_view.get("status_envio") == "não solicitado",
        "Consulta identifica que o WhatsApp não foi solicitado",
    )

    # 4. Cancelamento da primeira reserva: deve criar aviso.
    cancel_reason = "Teste automatizado de cancelamento"
    cancel_result = api("POST", "/reservas/cancelar", {
        "reservaId": str(approved["id"]),
        "telefone": approved["phone"],
        "codigo": approved["code"],
        "motivo": cancel_reason,
    })
    check(cancel_result.get("status") == "cancelada",
          "Reserva aprovada foi cancelada")
    check(
        count_notification(approved["id"], "reserva_cancelada", password) == 1,
        "Aviso de cancelamento foi gravado no banco",
    )
    canceled_view = consultation(approved)
    check(
        canceled_view.get("status_envio")
        == "aviso de cancelamento simulado registrado",
        "Consulta identifica o aviso de cancelamento simulado",
    )

    # 5. Repetir o cancelamento não deve duplicar a notificação.
    api("POST", "/reservas/cancelar", {
        "reservaId": str(approved["id"]),
        "telefone": approved["phone"],
        "codigo": approved["code"],
        "motivo": cancel_reason,
    })
    check(
        count_notification(approved["id"], "reserva_cancelada", password) == 1,
        "Repetir o cancelamento não duplica o aviso",
    )

    print("\nRESUMO: 5 grupos de cenários aprovados.")
    print("Registros fictícios mantidos no banco para inspeção:")
    print(f"  Reserva aprovada e cancelada: {approved['id']}")
    print(f"  Pagamento recusado:           {declined['id']}")
    print(f"  Sem consentimento:            {no_consent['id']}")
    print("\nAbra o painel do proprietário > WhatsApp simulado para conferir o histórico.")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (TestFailure, KeyError, ValueError, OSError, TimeoutError) as exc:
        print("\n[FALHA] " + str(exc), file=sys.stderr)
        print("Se alguma reserva já tiver sido criada, seus dados de teste permanecem no banco.")
        sys.exit(1)
