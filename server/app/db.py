"""SQLite storage. Every function opens its own connection (no connection is shared between threads)."""

import json
import sqlite3
from collections.abc import Iterator, Mapping
from contextlib import contextmanager
from datetime import datetime, timedelta, timezone
from pathlib import Path

SCHEMA = """
CREATE TABLE IF NOT EXISTS orders (
  order_id TEXT PRIMARY KEY, customer_id TEXT NOT NULL, product_id TEXT NOT NULL, map_id TEXT NOT NULL,
  charity_id TEXT NOT NULL, amount TEXT NOT NULL, currency TEXT NOT NULL, status TEXT NOT NULL,
  session_token TEXT, pg_tran_id TEXT, message TEXT NOT NULL DEFAULT '',
  created_at TEXT NOT NULL, updated_at TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS unlocks (
  customer_id TEXT NOT NULL, map_id TEXT NOT NULL, order_id TEXT NOT NULL, created_at TEXT NOT NULL,
  PRIMARY KEY (customer_id, map_id));
CREATE TABLE IF NOT EXISTS events (
  id INTEGER PRIMARY KEY AUTOINCREMENT, order_id TEXT, kind TEXT NOT NULL, payload TEXT NOT NULL,
  created_at TEXT NOT NULL);
"""

STATUS_PENDING = "pending"
STATUS_PAID = "paid"
STATUS_FAILED = "failed"
STATUS_EXPIRED = "expired"

EXPIRED_MESSAGE = "The payment was not finished in time."

# Compared in lower case: these keys never reach the events table.
FORBIDDEN_KEYS = {"merchantpassword", "merchantuser", "cardtoken"}


def now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


@contextmanager
def connect(db_path: Path) -> Iterator[sqlite3.Connection]:
    """One connection and one transaction: committed on success, rolled back on an exception."""
    connection = sqlite3.connect(db_path, timeout=10)
    connection.row_factory = sqlite3.Row
    try:
        with connection:
            yield connection
    finally:
        connection.close()


def init_db(db_path: Path) -> None:
    Path(db_path).parent.mkdir(parents=True, exist_ok=True)
    with connect(db_path) as db:
        db.executescript(SCHEMA)


def create_order(db_path: Path, order_id: str, customer_id: str, product: Mapping, charity_id: str) -> dict:
    stamp = now_iso()
    with connect(db_path) as db:
        db.execute(
            "INSERT INTO orders (order_id, customer_id, product_id, map_id, charity_id, amount, currency,"
            " status, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
            (order_id, customer_id, product["product_id"], product["map_id"], charity_id,
             product["amount"], product["currency"], STATUS_PENDING, stamp, stamp),
        )
    return get_order(db_path, order_id)


def get_order(db_path: Path, order_id: str) -> dict | None:
    with connect(db_path) as db:
        row = db.execute("SELECT * FROM orders WHERE order_id = ?", (order_id,)).fetchone()
    return dict(row) if row else None


def list_orders(db_path: Path) -> list[dict]:
    with connect(db_path) as db:
        rows = db.execute("SELECT * FROM orders ORDER BY created_at").fetchall()
    return [dict(row) for row in rows]


def set_session_token(db_path: Path, order_id: str, session_token: str) -> None:
    with connect(db_path) as db:
        db.execute(
            "UPDATE orders SET session_token = ?, updated_at = ? WHERE order_id = ?",
            (session_token, now_iso(), order_id),
        )


def mark_failed(db_path: Path, order_id: str, message: str, pg_tran_id: str | None = None) -> bool:
    """pending -> failed. True only when this call changed the order."""
    with connect(db_path) as db:
        cursor = db.execute(
            "UPDATE orders SET status = ?, message = ?, pg_tran_id = ?, updated_at = ?"
            " WHERE order_id = ? AND status = ?",
            (STATUS_FAILED, message, pg_tran_id, now_iso(), order_id, STATUS_PENDING),
        )
        return cursor.rowcount == 1


def mark_paid_once(db_path: Path, order_id: str, pg_tran_id: str | None = None) -> bool:
    """pending -> paid and the unlock, in one transaction. True only when this call changed the order."""
    stamp = now_iso()
    with connect(db_path) as db:
        cursor = db.execute(
            "UPDATE orders SET status = ?, message = '', pg_tran_id = ?, updated_at = ?"
            " WHERE order_id = ? AND status = ?",
            (STATUS_PAID, pg_tran_id, stamp, order_id, STATUS_PENDING),
        )
        if cursor.rowcount != 1:
            return False
        db.execute(
            "INSERT OR IGNORE INTO unlocks (customer_id, map_id, order_id, created_at)"
            " SELECT customer_id, map_id, order_id, ? FROM orders WHERE order_id = ?",
            (stamp, order_id),
        )
        return True


def expire_if_old(db_path: Path, order_id: str, ttl_minutes: int) -> bool:
    """pending and older than the TTL -> expired. True only when this call changed the order."""
    cutoff = (datetime.now(timezone.utc) - timedelta(minutes=ttl_minutes)).isoformat()
    with connect(db_path) as db:
        cursor = db.execute(
            "UPDATE orders SET status = ?, message = ?, updated_at = ?"
            " WHERE order_id = ? AND status = ? AND created_at < ?",
            (STATUS_EXPIRED, EXPIRED_MESSAGE, now_iso(), order_id, STATUS_PENDING, cutoff),
        )
        return cursor.rowcount == 1


def list_unlocks(db_path: Path, customer_id: str) -> list[str]:
    with connect(db_path) as db:
        rows = db.execute(
            "SELECT map_id FROM unlocks WHERE customer_id = ? ORDER BY created_at, map_id", (customer_id,)
        ).fetchall()
    return [row["map_id"] for row in rows]


def list_all_unlocks(db_path: Path) -> list[dict]:
    with connect(db_path) as db:
        rows = db.execute("SELECT * FROM unlocks ORDER BY created_at").fetchall()
    return [dict(row) for row in rows]


def revoke_unlock(db_path: Path, customer_id: str, map_id: str) -> bool:
    with connect(db_path) as db:
        cursor = db.execute("DELETE FROM unlocks WHERE customer_id = ? AND map_id = ?", (customer_id, map_id))
        return cursor.rowcount == 1


def clean_payload(value: object) -> object:
    """A copy of `value` without the forbidden keys, at any depth."""
    if isinstance(value, Mapping):
        return {k: clean_payload(v) for k, v in value.items() if str(k).lower() not in FORBIDDEN_KEYS}
    if isinstance(value, (list, tuple)):
        return [clean_payload(v) for v in value]
    return value


def add_event(db_path: Path, order_id: str | None, kind: str, payload: Mapping | None = None) -> None:
    text = json.dumps(clean_payload(payload or {}), ensure_ascii=False)
    with connect(db_path) as db:
        db.execute(
            "INSERT INTO events (order_id, kind, payload, created_at) VALUES (?, ?, ?, ?)",
            (order_id, kind, text, now_iso()),
        )


def list_events(db_path: Path, order_id: str | None = None) -> list[dict]:
    query = "SELECT * FROM events"
    args: tuple = ()
    if order_id is not None:
        query += " WHERE order_id = ?"
        args = (order_id,)
    with connect(db_path) as db:
        rows = db.execute(query + " ORDER BY id", args).fetchall()
    return [dict(row) for row in rows]
