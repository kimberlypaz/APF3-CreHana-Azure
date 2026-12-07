import os
import time
import psycopg

DATABASE_URL = os.getenv("DATABASE_URL", "postgresql://crehana:crehana_local_only@localhost:5432/crehana")

def connect(retries=1):
    last = None
    for attempt in range(retries):
        try:
            return psycopg.connect(DATABASE_URL)
        except Exception as exc:
            last = exc
            if attempt + 1 < retries:
                time.sleep(2)
    raise last

def init_db():
    with connect(30) as conn:
        conn.execute("""CREATE TABLE IF NOT EXISTS videos (
            id TEXT PRIMARY KEY, filename TEXT NOT NULL, path TEXT NOT NULL,
            status TEXT NOT NULL, output_path TEXT, error TEXT,
            created_at TIMESTAMPTZ NOT NULL DEFAULT now(), updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
        )""")

def row_to_dict(row):
    keys = ("id", "filename", "status", "output_path", "error", "created_at", "updated_at")
    return dict(zip(keys, row))
