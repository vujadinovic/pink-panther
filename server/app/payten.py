"""The real Payten (MSU) API: SESSIONTOKEN, and the signature of what comes back on RETURNURL."""

import base64
import hashlib
import hmac

import httpx

from .config import Settings

TIMEOUT_SECONDS = 15
DEFAULT_ERROR = "Payment service error"


class GatewayError(Exception):
    """No usable session token. `message` is shown to the player; `details` goes to the events table."""

    def __init__(self, message: str, details: dict | None = None) -> None:
        super().__init__(message)
        self.message = message
        self.details = details or {}


class GatewayTimeout(GatewayError):
    pass


def session_token_form(settings: Settings, order: dict) -> dict[str, str]:
    """The form of UGOVOR.md, section 6. Contains the password: never log it."""
    return {
        "ACTION": "SESSIONTOKEN",
        "SESSIONTYPE": "PAYMENTSESSION",
        "MERCHANT": settings.payten_merchant,
        "MERCHANTUSER": settings.payten_merchant_user,
        "MERCHANTPASSWORD": settings.payten_merchant_password,
        "CUSTOMER": order["customer_id"],
        "MERCHANTPAYMENTID": order["order_id"],
        "AMOUNT": order["amount"],
        "CURRENCY": order["currency"],
        "RETURNURL": settings.public_base_url + "/payten/return",
        "SESSIONEXPIRY": "1h",
        "LANGUAGE": "en",
    }


def _scrub(settings: Settings, value: object) -> object:
    """Remove the secrets' values, in case Payten echoes them back inside a text."""
    if isinstance(value, str):
        for secret in (settings.payten_merchant_password, settings.payten_merchant_user,
                       settings.payten_secret_key):
            if secret:
                value = value.replace(secret, "***")
        return value
    if isinstance(value, dict):
        return {k: _scrub(settings, v) for k, v in value.items()}
    if isinstance(value, list):
        return [_scrub(settings, v) for v in value]
    return value


def create_session_token(settings: Settings, order: dict) -> str:
    """Ask Payten for a session token. Raises GatewayError or GatewayTimeout."""
    try:
        response = httpx.post(settings.payten_api_url, data=session_token_form(settings, order),
                              timeout=TIMEOUT_SECONDS)
    except httpx.TimeoutException:
        raise GatewayTimeout("The payment service did not answer in time.") from None
    except httpx.HTTPError as error:
        raise GatewayError("The payment service could not be reached.",
                           {"exception": type(error).__name__}) from None

    try:
        body = response.json()
    except ValueError:
        body = None
    if not isinstance(body, dict):
        raise GatewayError(DEFAULT_ERROR, {"http_status": response.status_code, "not_json": True})

    body = _scrub(settings, body)
    token = body.get("sessionToken")
    if body.get("responseCode") == "00" and isinstance(token, str) and token:
        return token
    message = body.get("responseMsg") or body.get("responseMessage") or body.get("errorMsg") or DEFAULT_ERROR
    raise GatewayError(str(message), {"http_status": response.status_code, "response": body})


def signature_digest(fields: dict, secret_key: str) -> bytes:
    """SHA512(merchantPaymentId|customerId|sessionToken|responseCode|random|secretKey)."""
    names = ("merchantPaymentId", "customerId", "sessionToken", "responseCode", "random")
    text = "|".join([fields.get(name, "") for name in names] + [secret_key])
    return hashlib.sha512(text.encode("utf-8")).digest()


def signature_matches(fields: dict, secret_key: str) -> bool:
    """sdSha512 may be written as hex (any case) or base64."""
    digest = signature_digest(fields, secret_key)
    given = fields.get("sdSha512", "")
    as_hex = hmac.compare_digest(given.lower().encode("utf-8"), digest.hex().encode("ascii"))
    as_base64 = hmac.compare_digest(given.encode("utf-8"), base64.b64encode(digest))
    return as_hex or as_base64
