"""FastAPI app: the routes of docs/payten/plan/UGOVOR.md, sections 4 (game) and 5 (browser).

Run: uvicorn app.main:app (settings from server/.env and the environment). Tests use create_app(settings).
"""

import hmac
import logging
import secrets
from typing import Literal

from fastapi import FastAPI, Query, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import HTMLResponse, JSONResponse, RedirectResponse
from pydantic import BaseModel, Field
from starlette.exceptions import HTTPException as StarletteHTTPException

from . import catalog, db, fake_payten, pages, payten
from .config import MODE_FAKE, ConfigError, Settings, load_settings

CUSTOMER_ID_PATTERN = r"^[A-Za-z0-9_-]{8,64}$"

# Terminal log: one line per event, without secrets.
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


class ApiError(Exception):
    def __init__(self, status: int, code: str, message: str) -> None:
        super().__init__(message)
        self.status = status
        self.code = code
        self.message = message


class NewOrder(BaseModel):
    customer_id: str = Field(pattern=CUSTOMER_ID_PATTERN)
    product_id: str
    charity_id: str


class TestResult(BaseModel):
    result: Literal["approved", "declined"]


def error_response(status: int, code: str, message: str) -> JSONResponse:
    return JSONResponse({"error": code, "message": message}, status_code=status)


def new_order_id() -> str:
    return "PH" + secrets.token_hex(8).upper()


def order_body(order: dict) -> dict:
    return {key: order[key] for key in ("order_id", "status", "map_id", "message")}


def map_title(order: dict) -> str:
    product = catalog.find_product(order["product_id"])
    return product["title"] if product else order["map_id"]


def read_order(settings: Settings, order_id: str) -> dict | None:
    """The order, after expiring it when it has been pending for too long."""
    if db.expire_if_old(settings.db_path, order_id, settings.order_ttl_minutes):
        db.add_event(settings.db_path, order_id, "expired")
        line("EXPIRED %s" % order_id)
    return db.get_order(settings.db_path, order_id)


def finish_from_return(settings: Settings, fields: dict[str, str]) -> tuple[dict | None, str]:
    """Check a result that came back from the payment page (UGOVOR.md 5.2) and apply it.

    Returns (order or None, outcome): "paid", "failed" (this call or the check ended it so) or "unconfirmed".
    """
    order_id = fields.get("merchantPaymentId", "")
    code = fields.get("responseCode", "")
    order = db.get_order(settings.db_path, order_id) if order_id else None
    db.add_event(settings.db_path, order_id or None, "return", fields)
    prefix = "RETURN %s code=%s ->" % (order_id or "?", code or "?")

    if order is None:
        line(prefix + " unknown order")
        return None, "unconfirmed"

    def already_done() -> tuple[dict, str]:
        current = db.get_order(settings.db_path, order_id)
        db.add_event(settings.db_path, order_id, "already_done", {"status": current["status"]})
        line("%s already done (%s)" % (prefix, current["status"]))
        return current, "paid" if current["status"] == db.STATUS_PAID else "unconfirmed"

    if order["status"] != db.STATUS_PENDING:
        return already_done()

    stored = (order["session_token"] or "").encode("utf-8")
    if not stored or not hmac.compare_digest(fields.get("sessionToken", "").encode("utf-8"), stored):
        db.add_event(settings.db_path, order_id, "bad_token")
        line(prefix + " bad token, ignored")
        return order, "unconfirmed"

    secret_key = fake_payten.SECRET_KEY if settings.pay_mode == MODE_FAKE else settings.payten_secret_key
    if not secret_key:
        db.add_event(settings.db_path, order_id, "hash_not_checked")
        line("RETURN %s signature NOT checked (no PAYTEN_SECRET_KEY)" % order_id)
    elif not payten.signature_matches(fields, secret_key):
        db.add_event(settings.db_path, order_id, "bad_hash")
        line(prefix + " bad signature, ignored")
        return order, "unconfirmed"

    pg_tran_id = fields.get("pgTranId") or None
    if code == "00":
        if not db.mark_paid_once(settings.db_path, order_id, pg_tran_id):
            return already_done()
        outcome = db.STATUS_PAID
        db.add_event(settings.db_path, order_id, outcome, {"pgTranId": pg_tran_id})
    else:
        message = fields.get("responseMsg") or fields.get("errorMsg") or payten.DEFAULT_ERROR
        if not db.mark_failed(settings.db_path, order_id, message, pg_tran_id):
            return already_done()
        outcome = db.STATUS_FAILED
        db.add_event(settings.db_path, order_id, outcome,
                     {"message": message, "errorCode": fields.get("errorCode", "")})
    line("%s %s" % (prefix, outcome))
    return db.get_order(settings.db_path, order_id), outcome


def result_page(order: dict | None, outcome: str) -> HTMLResponse:
    if outcome == db.STATUS_PAID:
        return HTMLResponse(pages.success(map_title(order)))
    if outcome == db.STATUS_FAILED:
        return HTMLResponse(pages.failure(order["message"]))
    return HTMLResponse(pages.unconfirmed())


def create_app(settings: Settings | None = None) -> FastAPI:
    settings = settings or load_settings()
    settings.validate()
    setup_logging()
    db.init_db(settings.db_path)
    app = FastAPI(title="Pink Heist payments", docs_url=None, redoc_url=None, openapi_url=None)
    app.state.settings = settings

    # --- errors (UGOVOR.md 4) ---

    @app.exception_handler(ApiError)
    async def on_api_error(_request: Request, error: ApiError) -> JSONResponse:
        return error_response(error.status, error.code, error.message)

    @app.exception_handler(RequestValidationError)
    async def on_validation_error(_request: Request, error: RequestValidationError) -> JSONResponse:
        fields = sorted({str(part) for e in error.errors() for part in e["loc"][1:] if isinstance(part, str)})
        detail = ": " + ", ".join(fields) if fields else "."
        return error_response(400, "bad_request", "Missing or invalid request data" + detail)

    @app.exception_handler(StarletteHTTPException)
    async def on_http_error(_request: Request, error: StarletteHTTPException) -> JSONResponse:
        if error.status_code in (404, 405):
            return error_response(404, "not_found", "There is no such route.")
        if error.status_code < 500:
            return error_response(400, "bad_request", str(error.detail))
        return error_response(500, "internal_error", "Internal server error.")

    @app.exception_handler(Exception)
    async def on_crash(_request: Request, _error: Exception) -> JSONResponse:
        return error_response(500, "internal_error", "Internal server error.")

    # --- routes the game calls (UGOVOR.md 4) ---

    @app.get("/api/v1/health")
    def health() -> dict:
        return {"ok": True, "mode": settings.pay_mode}

    @app.get("/api/v1/catalog")
    def get_catalog() -> dict:
        return catalog.catalog_body(settings.pay_mode)

    @app.post("/api/v1/orders", status_code=201)
    def post_order(request: NewOrder) -> dict:
        product = catalog.find_product(request.product_id)
        if product is None:
            raise ApiError(404, "unknown_product", "There is no such product.")
        if catalog.find_charity(request.charity_id) is None:
            raise ApiError(404, "unknown_charity", "There is no such charity.")
        if product["map_id"] in db.list_unlocks(settings.db_path, request.customer_id):
            raise ApiError(409, "already_unlocked", "This map is already unlocked.")

        order = db.create_order(settings.db_path, new_order_id(), request.customer_id, product, request.charity_id)
        order_id = order["order_id"]
        line("ORDER %s %s %s %s %s" % (order_id, product["product_id"], product["amount"], product["currency"],
                                       request.charity_id))
        if settings.pay_mode == MODE_FAKE:
            token = fake_payten.new_session_token()
        else:
            try:
                token = payten.create_session_token(settings, order)
            except payten.GatewayError as error:
                db.mark_failed(settings.db_path, order_id, error.message)
                db.add_event(settings.db_path, order_id, "session_token_error",
                             {"message": error.message, **error.details})
                response = error.details.get("response", {})
                line("SESSIONTOKEN %s -> ERROR code=%s errorCode=%s %s" % (
                    order_id, response.get("responseCode", "-"), response.get("errorCode", "-"), error.message))
                if isinstance(error, payten.GatewayTimeout):
                    raise ApiError(504, "gateway_timeout", error.message) from None
                raise ApiError(502, "gateway_error", error.message) from None
        db.set_session_token(settings.db_path, order_id, token)
        db.add_event(settings.db_path, order_id, "session_token_ok", {"mode": settings.pay_mode})
        line("SESSIONTOKEN %s -> 00" % order_id)
        return {
            "order_id": order_id,
            "status": order["status"],
            "map_id": order["map_id"],
            "amount": order["amount"],
            "currency": order["currency"],
            "pay_url": "%s/pay/%s" % (settings.public_base_url, order_id),
        }

    @app.get("/api/v1/orders/{order_id}")
    def get_order(order_id: str) -> dict:
        order = read_order(settings, order_id)
        if order is None:
            raise ApiError(404, "unknown_order", "There is no such order.")
        return order_body(order)

    @app.get("/api/v1/unlocks")
    def get_unlocks(customer_id: str = Query(pattern=CUSTOMER_ID_PATTERN)) -> dict:
        return {"customer_id": customer_id, "map_ids": db.list_unlocks(settings.db_path, customer_id)}

    # --- routes the browser opens (UGOVOR.md 5) ---

    @app.get("/pay/{order_id}")
    def pay(order_id: str):
        order = read_order(settings, order_id)
        if order is None:
            return HTMLResponse(pages.unknown_payment(), status_code=404)
        if order["status"] == db.STATUS_PAID:
            return HTMLResponse(pages.already_paid())
        if order["status"] != db.STATUS_PENDING or not order["session_token"]:
            return HTMLResponse(pages.link_invalid())
        if settings.pay_mode == MODE_FAKE:
            url = "%s/fake-hpp/%s" % (settings.public_base_url, order_id)
        else:
            url = settings.payten_hpp_url.rstrip("/") + "/" + order["session_token"]
        return RedirectResponse(url, status_code=302)

    @app.get("/payten/return")
    def payten_return_get(request: Request) -> HTMLResponse:
        return result_page(*finish_from_return(settings, dict(request.query_params)))

    @app.post("/payten/return")
    async def payten_return_post(request: Request) -> HTMLResponse:
        form = await request.form()
        fields = {name: value for name, value in form.items() if isinstance(value, str)}
        return result_page(*finish_from_return(settings, fields))

    # --- fake mode only: in payten mode these routes do not exist (404 not_found) ---

    if settings.pay_mode == MODE_FAKE:

        @app.get("/fake-hpp/{order_id}")
        def fake_hpp(order_id: str) -> HTMLResponse:
            order = read_order(settings, order_id)
            if order is None:
                return HTMLResponse(pages.unknown_payment(), status_code=404)
            if order["status"] == db.STATUS_PAID:
                return HTMLResponse(pages.already_paid())
            if order["status"] != db.STATUS_PENDING:
                return HTMLResponse(pages.link_invalid())
            charity = catalog.find_charity(order["charity_id"])
            return HTMLResponse(pages.fake_hpp(order, map_title(order), charity["title"],
                                               settings.public_base_url + "/payten/return"))

        @app.post("/api/v1/test/complete/{order_id}")
        def test_complete(order_id: str, request: TestResult) -> dict:
            order = read_order(settings, order_id)
            if order is None:
                raise ApiError(404, "unknown_order", "There is no such order.")
            finish_from_return(settings, fake_payten.return_fields(order, request.result))
            return order_body(db.get_order(settings.db_path, order_id))

    return app


def __getattr__(name: str):
    """`app` is made on first use (uvicorn app.main:app), so importing this module in tests reads no .env."""
    if name != "app":
        raise AttributeError(name)
    try:
        application = create_app()
    except ConfigError as error:
        raise SystemExit("Payment server not started: %s" % error) from None
    globals()["app"] = application
    return application
