"""Fake Payten (PAY_MODE=fake): a made-up token and the fields the fake payment page sends back."""

import secrets
import string

from .payten import signature_digest

SECRET_KEY = "fake-secret"

RESULT_APPROVED = "approved"
RESULT_DECLINED = "declined"

_ALPHABET = string.ascii_letters + string.digits


def new_session_token() -> str:
    return "FAKE" + secrets.token_hex(14).upper()


def return_fields(order: dict, result: str) -> dict[str, str]:
    """What the browser would post to RETURNURL after Pay (approved) or Decline (declined)."""
    approved = result == RESULT_APPROVED
    fields = {
        "merchantPaymentId": order["order_id"],
        "customerId": order["customer_id"],
        "sessionToken": order["session_token"] or "",
        "responseCode": "00" if approved else "99",
        "responseMsg": "Approved" if approved else "Declined",
        "random": "".join(secrets.choice(_ALPHABET) for _ in range(10)),
        "pgTranId": "FAKE" + "".join(secrets.choice(string.digits) for _ in range(10)),
    }
    fields["sdSha512"] = signature_digest(fields, SECRET_KEY).hex()
    return fields
