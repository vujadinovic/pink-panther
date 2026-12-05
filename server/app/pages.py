"""The HTML pages the browser sees. Every inserted value is escaped."""

from html import escape

from .fake_payten import RESULT_APPROVED, RESULT_DECLINED, return_fields

_PAGE = """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<style>
body {{ background: #f6a5c0; color: #2b1620; font-family: system-ui, sans-serif; margin: 0; padding: 40px 16px; }}
main {{ background: #fff7fa; border: 4px solid #2b1620; border-radius: 16px; max-width: 520px; margin: 0 auto;
  padding: 28px; text-align: center; }}
h1 {{ font-size: 1.5rem; margin-top: 0; }}
form {{ display: inline-block; margin: 8px; }}
button {{ background: #e0447c; color: #fff; border: 3px solid #2b1620; border-radius: 10px; cursor: pointer;
  font-size: 1.1rem; font-weight: bold; padding: 12px 36px; }}
button.secondary {{ background: #fff; color: #2b1620; }}
small {{ display: block; margin-top: 20px; }}
</style>
</head>
<body>
<main>
<h1>{title}</h1>
{body}
<small>Test payment: no real money.</small>
</main>
</body>
</html>
"""


def _page(title: str, body: str) -> str:
    return _PAGE.format(title=escape(title), body=body)


def _message(title: str, text: str) -> str:
    return _page(title, "<p>%s</p>" % escape(text))


def success(map_title: str) -> str:
    return _message("Thank you!", "Thank you! Your donation went through and %s is unlocked. "
                    "You can close this tab and go back to the game." % map_title)


def failure(message: str) -> str:
    reason = message.rstrip(". ") or "unknown error"
    return _message("Payment failed", "The payment did not go through: %s. Try again in the game." % reason)


def unconfirmed() -> str:
    return _message("Payment not confirmed", "We could not confirm this payment.")


def already_paid() -> str:
    return _message("Already paid", "This donation is already paid. Go back to the game.")


def link_invalid() -> str:
    return _message("Link not valid", "This payment link is no longer valid. Start again in the game.")


def unknown_payment() -> str:
    return _message("Unknown payment", "Unknown payment.")


def fake_hpp(order: dict, map_title: str, charity_title: str, return_url: str) -> str:
    forms = []
    for result, label, css in ((RESULT_APPROVED, "Pay", ""), (RESULT_DECLINED, "Decline", "secondary")):
        inputs = "".join(
            '<input type="hidden" name="%s" value="%s">' % (escape(name), escape(value))
            for name, value in return_fields(order, result).items()
        )
        forms.append('<form method="post" action="%s">%s<button type="submit" class="%s">%s</button></form>'
                     % (escape(return_url), inputs, css, label))
    body = "<p>Donation: <b>%s</b><br>Unlocks the map: %s</p><p><b>%s %s</b></p>%s" % (
        escape(charity_title), escape(map_title), escape(order["amount"]), escape(order["currency"]), "".join(forms))
    return _page("FAKE PAYMENT PAGE (test mode, no money)", body)
