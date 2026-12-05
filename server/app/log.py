"""Terminal log, one line per event, without secrets."""

import logging

logger = logging.getLogger("pay")


class _DropReturnQuery(logging.Filter):
    """uvicorn's access log prints the query string; a GET on RETURNURL carries tokens (and cardToken)."""

    def filter(self, record: logging.LogRecord) -> bool:
        args = record.args
        # uvicorn.access args: (client, method, path with query, http version, status)
        if isinstance(args, tuple) and len(args) == 5 and str(args[2]).startswith("/payten/return"):
            record.args = (args[0], args[1], "/payten/return", args[3], args[4])
        return True


def setup_logging() -> None:
    if not logger.handlers:
        handler = logging.StreamHandler()
        handler.setFormatter(logging.Formatter("%(asctime)s %(message)s", datefmt="%H:%M:%S"))
        logger.addHandler(handler)
        logger.setLevel(logging.INFO)
    access = logging.getLogger("uvicorn.access")
    if not any(isinstance(f, _DropReturnQuery) for f in access.filters):
        access.addFilter(_DropReturnQuery())


def line(text: str) -> None:
    # Some of the text comes from the browser: keep it on one line and short.
    logger.info("".join(c if c.isprintable() else " " for c in text)[:300])
