"""Aplica archivos SQL en Neon: uv run db/apply.py db/schema.sql db/seed.sql"""
import os, sys
import psycopg
from dotenv import load_dotenv

load_dotenv()
with psycopg.connect(os.environ["DATABASE_URL"], autocommit=True) as conn:
    for path in sys.argv[1:]:
        conn.execute(open(path, encoding="utf-8").read())
        print("ok", path)
    for t in ("debtors", "debts", "calls", "payment_promises", "tickets"):
        print(t, conn.execute(f"SELECT count(*) FROM {t}").fetchone()[0])
