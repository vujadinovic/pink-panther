"""Command line helper: python -m app.admin list | revoke <customer_id> <map_id>."""

import argparse
import sys

from . import db
from .config import load_settings


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="python -m app.admin")
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("list", help="all orders and unlocks")
    revoke = commands.add_parser("revoke", help="delete an unlock (to repeat the demo)")
    revoke.add_argument("customer_id")
    revoke.add_argument("map_id")
    args = parser.parse_args(argv)

    path = load_settings().db_path
    db.init_db(path)
    if args.command == "revoke":
        if db.revoke_unlock(path, args.customer_id, args.map_id):
            print("Revoked %s for %s." % (args.map_id, args.customer_id))
            return 0
        print("Nothing to revoke: no such unlock.", file=sys.stderr)
        return 1

    orders = db.list_orders(path)
    print("ORDERS (%d)" % len(orders))
    for o in orders:
        print("  %s  %-7s  %s  %s %s  %s  customer=%s  created=%s  %s" % (
            o["order_id"], o["status"], o["product_id"], o["amount"], o["currency"], o["charity_id"],
            o["customer_id"], o["created_at"][:19], o["message"]))
    unlocks = db.list_all_unlocks(path)
    print("UNLOCKS (%d)" % len(unlocks))
    for u in unlocks:
        print("  customer=%s  %s  order=%s  created=%s" % (
            u["customer_id"], u["map_id"], u["order_id"], u["created_at"][:19]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
