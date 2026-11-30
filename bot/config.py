"""Carga el YAML del cliente y las variables de .env."""

import os
from pathlib import Path

import psycopg
import yaml
from dotenv import load_dotenv

ROOT = Path(__file__).resolve().parent.parent
load_dotenv(ROOT / ".env", override=True)


def env(name: str, default: str | None = None) -> str:
    value = os.getenv(name) or default
    if not value:
        raise RuntimeError(f"Falta la variable {name} en .env")
    return value


def load_client(name: str = "credito_andino") -> dict:
    with open(ROOT / "clients" / f"{name}.yaml", encoding="utf-8") as f:
        return yaml.safe_load(f)


def get_debtor_name(debtor_id: int) -> str:
    with psycopg.connect(env("DATABASE_URL")) as conn:
        row = conn.execute("SELECT full_name FROM debtors WHERE id = %s", (debtor_id,)).fetchone()
    if not row:
        raise RuntimeError(f"No existe el deudor {debtor_id}")
    return row[0]


def build_system_prompt(client: dict, debtor_name: str) -> str:
    return client["system_prompt"].format(
        agent_name=client["agent_name"],
        company=client["company"],
        debtor_name=debtor_name,
        escalation_triggers="\n".join(f"- {t}" for t in client["escalation_triggers"]),
    )
