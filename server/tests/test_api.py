"""Tests of the payment server through TestClient. No internet and no real server/.env."""

import base64
import logging
import re
from datetime import datetime, timedelta, timezone
from urllib.parse import parse_qs

import httpx
import pytest
from fastapi.testclient import TestClient

from app import admin, db, fake_payten, payten
from app.config import ConfigError, Settings, load_settings
from app.log import setup_logging
from app.main import create_app

CUSTOMER = "3f9c0a1b2c3d4e5f60718293a4b5c6d7"
BASE = "http://pay.test:8765"
PASSWORD = "S3cret-Passw0rd-xyz"
MERCHANT_USER = "api-user@example.test"
SECRET_KEY = "test-secret-key"
TOKEN = "SESSIONTOKEN1234567890"


def fake_settings(tmp_path) -> Settings:
    return Settings(pay_mode="fake", public_base_url=BASE, db_path=tmp_path / "data" / "payments.db")


def payten_settings(tmp_path, secret_key: str = "") -> Settings:
    return Settings(
        pay_mode="payten", public_base_url=BASE, db_path=tmp_path / "payments.db",
        payten_api_url="https://api.payten.test/msu/api/v2", payten_hpp_url="https://hpp.payten.test/pay3d/",
        payten_merchant="MERCHANT1", payten_merchant_user=MERCHANT_USER, payten_merchant_password=PASSWORD,
        payten_secret_key=secret_key,
    )


@pytest.fixture
def settings(tmp_path):
    return fake_settings(tmp_path)


@pytest.fixture
def client(settings):
    return TestClient(create_app(settings), follow_redirects=False)


def new_order(client, **changes):
    body = {"customer_id": CUSTOMER, "product_id": "map_gallery", "charity_id": "kids_health"}
    body.update(changes)
    return client.post("/api/v1/orders", json=body)


def complete(client, order_id, result):
    return client.post("/api/v1/test/complete/%s" % order_id, json={"result": result})


def status_of(client, order_id):
    return client.get("/api/v1/orders/%s" % order_id).json()


def unlocked(client):
    return client.get("/api/v1/unlocks", params={"customer_id": CUSTOMER}).json()["map_ids"]


def kinds(settings, order_id):
    return [e["kind"] for e in db.list_events(settings.db_path, order_id)]


def mock_payten(monkeypatch, handler):
    """Replace httpx.post with one that goes through a MockTransport."""
    sent = []

    def record(request):
        sent.append(request)
        return handler(request)

    def post(url, **kwargs):
        timeout = kwargs.pop("timeout")
        assert timeout == 15
        with httpx.Client(transport=httpx.MockTransport(record)) as mocked:
            return mocked.post(url, **kwargs)

    monkeypatch.setattr(payten.httpx, "post", post)
    return sent


def approve_session(_request):
    return httpx.Response(200, json={"responseCode": "00", "responseMsg": "Approved", "sessionToken": TOKEN})


def test_health(client):
    response = client.get("/api/v1/health")
    assert response.status_code == 200
    assert response.json() == {"ok": True, "mode": "fake"}


def test_catalog(client):
    assert client.get("/api/v1/catalog").json() == {
        "mode": "fake",
        "products": [{"product_id": "map_gallery", "map_id": "gallery", "title": "Gallery", "amount": "199.00",
                      "currency": "RSD"}],
        "charities": [
            {"charity_id": "kids_health", "title": "Treatment of children with cancer"},
            {"charity_id": "kids_homes", "title": "Children without parental care"},
            {"charity_id": "food_aid", "title": "Food aid"},
        ],
    }


def test_new_order(client, settings):
    response = new_order(client)
    assert response.status_code == 201
    body = response.json()
    assert re.fullmatch(r"PH[0-9A-F]{16}", body["order_id"])
    assert body == {"order_id": body["order_id"], "status": "pending", "map_id": "gallery", "amount": "199.00",
                    "currency": "RSD", "pay_url": "%s/pay/%s" % (BASE, body["order_id"])}
    token = db.get_order(settings.db_path, body["order_id"])["session_token"]
    assert re.fullmatch(r"FAKE[0-9A-F]{28}", token)
    assert status_of(client, body["order_id"]) == {
        "order_id": body["order_id"], "status": "pending", "map_id": "gallery", "message": ""}


@pytest.mark.parametrize("body", [
    {"customer_id": "x", "product_id": "map_gallery", "charity_id": "kids_health"},
    {"customer_id": CUSTOMER, "charity_id": "kids_health"},
    {"customer_id": CUSTOMER + "\n", "product_id": "map_gallery", "charity_id": "kids_health"},
    {"customer_id": CUSTOMER, "product_id": 5, "charity_id": "kids_health"},
])
def test_bad_request(client, body):
    response = client.post("/api/v1/orders", json=body)
    assert response.status_code == 400
    assert response.json()["error"] == "bad_request"
    assert response.json()["message"]


def test_error_bodies(client):
    cases = [
        (new_order(client, product_id="nope"), 404, "unknown_product"),
        (new_order(client, charity_id="nope"), 404, "unknown_charity"),
        (client.get("/api/v1/orders/PH0000000000000000"), 404, "unknown_order"),
        (complete(client, "PH0000000000000000", "approved"), 404, "unknown_order"),
        (client.get("/api/v1/nothing"), 404, "not_found"),
        (client.delete("/api/v1/catalog"), 404, "not_found"),
        (client.get("/api/v1/unlocks"), 400, "bad_request"),
        (client.get("/api/v1/unlocks", params={"customer_id": "x"}), 400, "bad_request"),
        (client.post("/api/v1/orders", content=b"{broken", headers={"Content-Type": "application/json"}),
         400, "bad_request"),
    ]
    for response, status, code in cases:
        assert (response.status_code, response.json()["error"]) == (status, code)
        assert set(response.json()) == {"error", "message"}


def test_internal_error(settings, monkeypatch):
    client = TestClient(create_app(settings), raise_server_exceptions=False)

    def boom(*_args):
        raise RuntimeError("boom")

    monkeypatch.setattr(db, "list_unlocks", boom)
    response = client.get("/api/v1/unlocks", params={"customer_id": CUSTOMER})
    assert response.status_code == 500
    assert response.json() == {"error": "internal_error", "message": "Internal server error."}


def test_approved_unlocks_the_map(client):
    assert unlocked(client) == []
    order_id = new_order(client).json()["order_id"]
    assert complete(client, order_id, "approved").json() == {
        "order_id": order_id, "status": "paid", "map_id": "gallery", "message": ""}
    assert client.get("/api/v1/unlocks", params={"customer_id": CUSTOMER}).json() == {
        "customer_id": CUSTOMER, "map_ids": ["gallery"]}
    again = new_order(client)
    assert (again.status_code, again.json()["error"]) == (409, "already_unlocked")


def test_declined(client):
    order_id = new_order(client).json()["order_id"]
    body = complete(client, order_id, "declined").json()
    assert (body["status"], body["message"]) == ("failed", "Declined")
    assert unlocked(client) == []
    # A final state stays: a later approval changes nothing.
    assert complete(client, order_id, "approved").json()["status"] == "failed"
    assert unlocked(client) == []


def test_same_return_three_times(client, settings):
    order_id = new_order(client).json()["order_id"]
    fields = fake_payten.return_fields(db.get_order(settings.db_path, order_id), "approved")
    for _ in range(3):
        response = client.post("/payten/return", data=fields)
        assert response.status_code == 200
        assert "Gallery is unlocked" in response.text
    assert len(db.list_all_unlocks(settings.db_path)) == 1
    assert kinds(settings, order_id).count("paid") == 1
    assert kinds(settings, order_id).count("already_done") == 2


def test_return_by_get_and_declined_page(client, settings):
    order_id = new_order(client).json()["order_id"]
    fields = fake_payten.return_fields(db.get_order(settings.db_path, order_id), "declined")
    response = client.get("/payten/return", params=fields)
    assert "The payment did not go through: Declined. Try again in the game." in response.text
    assert status_of(client, order_id)["status"] == "failed"


@pytest.mark.parametrize("field, event", [("sessionToken", "bad_token"), ("sdSha512", "bad_hash")])
def test_forged_return(client, settings, field, event):
    order_id = new_order(client).json()["order_id"]
    fields = fake_payten.return_fields(db.get_order(settings.db_path, order_id), "approved")
    fields[field] = "0" * 128
    response = client.post("/payten/return", data=fields)
    assert "We could not confirm this payment." in response.text
    assert status_of(client, order_id)["status"] == "pending"
    assert unlocked(client) == []
    assert event in kinds(settings, order_id)


def test_unknown_return(client):
    response = client.post("/payten/return", data={"merchantPaymentId": "PH0000000000000000"})
    assert response.status_code == 200
    assert "We could not confirm this payment." in response.text


def test_signature_hex_any_case_and_base64():
    fields = {"merchantPaymentId": "a", "customerId": "b", "sessionToken": "c", "responseCode": "00", "random": "d"}
    digest = payten.signature_digest(fields, "k")
    for value in (digest.hex(), digest.hex().upper(), base64.b64encode(digest).decode()):
        assert payten.signature_matches({**fields, "sdSha512": value}, "k")
    assert not payten.signature_matches({**fields, "sdSha512": ""}, "k")


def test_expiry(client, settings):
    order_id = new_order(client).json()["order_id"]
    old = (datetime.now(timezone.utc) - timedelta(minutes=61)).isoformat()
    with db.connect(settings.db_path) as connection:
        connection.execute("UPDATE orders SET created_at = ? WHERE order_id = ?", (old, order_id))
    assert status_of(client, order_id) == {"order_id": order_id, "status": "expired", "map_id": "gallery",
                                           "message": "The payment was not finished in time."}
    assert "no longer valid" in client.get("/pay/%s" % order_id).text
    assert kinds(settings, order_id).count("expired") == 1


def test_pay_page(client):
    order_id = new_order(client).json()["order_id"]
    response = client.get("/pay/%s" % order_id)
    assert response.status_code == 302
    assert response.headers["location"] == "%s/fake-hpp/%s" % (BASE, order_id)
    page = client.get("/fake-hpp/%s" % order_id).text
    assert "FAKE PAYMENT PAGE (test mode, no money)" in page
    assert "199.00 RSD" in page
    assert page.count('method="post"') == 2
    complete(client, order_id, "approved")
    paid = client.get("/pay/%s" % order_id)
    assert paid.status_code == 200
    assert "already paid" in paid.text
    unknown = client.get("/pay/PH0000000000000000")
    assert unknown.status_code == 404
    assert "Unknown payment." in unknown.text


def test_fake_page_buttons_work(client):
    order_id = new_order(client).json()["order_id"]
    page = client.get("/fake-hpp/%s" % order_id).text
    pay_form = page.split("<form")[1].split("</form>")[0]
    fields = dict(re.findall(r'name="(\w+)" value="([^"]*)"', pay_form))
    assert "Gallery is unlocked" in client.post("/payten/return", data=fields).text
    assert unlocked(client) == ["gallery"]


def test_payten_session_token(tmp_path, monkeypatch):
    sent = mock_payten(monkeypatch, approve_session)
    settings = payten_settings(tmp_path)
    client = TestClient(create_app(settings), follow_redirects=False)
    response = new_order(client)
    assert response.status_code == 201
    order_id = response.json()["order_id"]
    assert TOKEN not in response.text

    assert len(sent) == 1
    assert sent[0].method == "POST"
    assert str(sent[0].url) == settings.payten_api_url
    assert sent[0].headers["content-type"] == "application/x-www-form-urlencoded"
    form = {k: v[0] for k, v in parse_qs(sent[0].content.decode()).items()}
    assert form == {
        "ACTION": "SESSIONTOKEN", "SESSIONTYPE": "PAYMENTSESSION", "MERCHANT": "MERCHANT1",
        "MERCHANTUSER": MERCHANT_USER, "MERCHANTPASSWORD": PASSWORD, "CUSTOMER": CUSTOMER,
        "MERCHANTPAYMENTID": order_id, "AMOUNT": "199.00", "CURRENCY": "RSD",
        "RETURNURL": BASE + "/payten/return", "SESSIONEXPIRY": "1h", "LANGUAGE": "en",
    }

    redirect = client.get("/pay/%s" % order_id)
    assert redirect.status_code == 302
    assert redirect.headers["location"] == "https://hpp.payten.test/pay3d/" + TOKEN


@pytest.mark.parametrize("answer, message", [
    ({"responseCode": "99", "responseMsg": "Declined", "errorMsg": "other"}, "Declined"),
    ({"responseCode": "99", "responseMessage": "Second"}, "Second"),
    ({"responseCode": "99", "errorMsg": "Third"}, "Third"),
    ({"responseCode": "00"}, "Payment service error"),
])
def test_payten_refuses(tmp_path, monkeypatch, answer, message):
    mock_payten(monkeypatch, lambda _r: httpx.Response(200, json=answer))
    settings = payten_settings(tmp_path)
    client = TestClient(create_app(settings))
    response = new_order(client)
    assert response.status_code == 502
    assert response.json() == {"error": "gateway_error", "message": message}
    [order] = db.list_orders(settings.db_path)
    assert (order["status"], order["message"]) == ("failed", message)


def raise_timeout(request):
    raise httpx.ReadTimeout("slow", request=request)


def raise_connect(request):
    raise httpx.ConnectError("down", request=request)


@pytest.mark.parametrize("handler, status, code", [
    (raise_timeout, 504, "gateway_timeout"),
    (raise_connect, 502, "gateway_error"),
    (lambda _r: httpx.Response(500, text="<html>oops</html>"), 502, "gateway_error"),
])
def test_payten_unusable(tmp_path, monkeypatch, handler, status, code):
    mock_payten(monkeypatch, handler)
    settings = payten_settings(tmp_path)
    response = new_order(TestClient(create_app(settings)))
    assert (response.status_code, response.json()["error"]) == (status, code)
    assert db.list_orders(settings.db_path)[0]["status"] == "failed"


@pytest.mark.parametrize("secret_key", ["", SECRET_KEY])
def test_payten_return(tmp_path, monkeypatch, secret_key):
    mock_payten(monkeypatch, approve_session)
    settings = payten_settings(tmp_path, secret_key)
    client = TestClient(create_app(settings))
    order_id = new_order(client).json()["order_id"]
    fields = {"merchantPaymentId": order_id, "customerId": CUSTOMER, "sessionToken": TOKEN, "responseCode": "00",
              "random": "abc", "cardToken": "CARD-TOKEN-777"}
    fields["sdSha512"] = payten.signature_digest(fields, secret_key or "unused").hex()
    assert "Gallery is unlocked" in client.post("/payten/return", data=fields).text
    assert unlocked(client) == ["gallery"]
    assert ("hash_not_checked" in kinds(settings, order_id)) == (secret_key == "")
    assert all("CARD-TOKEN-777" not in e["payload"] for e in db.list_events(settings.db_path))


def test_fake_routes_do_not_exist_in_payten_mode(tmp_path):
    client = TestClient(create_app(payten_settings(tmp_path)))
    for response in (complete(client, "PH0000000000000000", "approved"),
                     client.get("/fake-hpp/PH0000000000000000")):
        assert (response.status_code, response.json()["error"]) == (404, "not_found")


def test_events_and_log_hold_no_secrets(tmp_path, monkeypatch, caplog):
    echo = {"responseCode": "99", "errorMsg": "bad login %s %s" % (MERCHANT_USER, PASSWORD),
            "MERCHANTPASSWORD": PASSWORD, "extra": {"merchantUser": MERCHANT_USER}}
    mock_payten(monkeypatch, lambda _r: httpx.Response(200, json=echo))
    settings = payten_settings(tmp_path)
    client = TestClient(create_app(settings))
    logging.getLogger("pay").addHandler(caplog.handler)
    try:
        response = new_order(client)
        client.post("/payten/return", data={"merchantPaymentId": "x", "MERCHANTPASSWORD": PASSWORD})
    finally:
        logging.getLogger("pay").removeHandler(caplog.handler)
    events = db.list_events(settings.db_path)
    assert events
    everything = response.text + caplog.text + "".join(e["payload"] for e in events)
    everything += "".join(o["message"] for o in db.list_orders(settings.db_path))
    assert "SESSIONTOKEN" in caplog.text
    assert PASSWORD not in everything
    assert MERCHANT_USER not in everything


def test_access_log_drops_return_query():
    setup_logging()
    record = logging.LogRecord("uvicorn.access", logging.INFO, "", 0, '%s - "%s %s HTTP/%s" %d',
                               ("1.2.3.4:5", "GET", "/payten/return?cardToken=CARD", "1.1", 200), None)
    assert logging.getLogger("uvicorn.access").filter(record)
    assert "CARD" not in record.getMessage()


def test_missing_payten_settings_name_no_values():
    settings = load_settings({"PAY_MODE": "payten", "PAYTEN_MERCHANT_PASSWORD": PASSWORD})
    with pytest.raises(ConfigError) as error:
        create_app(settings)
    assert "PAYTEN_API_URL" in str(error.value)
    assert PASSWORD not in str(error.value)
    assert PASSWORD not in repr(settings)


def test_admin_revoke(client, settings, monkeypatch, capsys):
    order_id = new_order(client).json()["order_id"]
    complete(client, order_id, "approved")
    monkeypatch.setattr(admin, "load_settings", lambda: settings)
    assert admin.main(["list"]) == 0
    assert order_id in capsys.readouterr().out
    assert admin.main(["revoke", CUSTOMER, "gallery"]) == 0
    assert admin.main(["revoke", CUSTOMER, "gallery"]) == 1
    assert unlocked(client) == []
    assert new_order(client).status_code == 201
