"""The fixed catalog (docs/payten/plan/UGOVOR.md, section 3). The amount charged is the one here."""

PRODUCTS = (
    {"product_id": "map_gallery", "map_id": "gallery", "title": "Gallery", "amount": "199.00", "currency": "RSD"},
)

CHARITIES = (
    {"charity_id": "kids_health", "title": "Treatment of children with cancer"},
    {"charity_id": "kids_homes", "title": "Children without parental care"},
    {"charity_id": "food_aid", "title": "Food aid"},
)


def find_product(product_id: str) -> dict | None:
    return next((p for p in PRODUCTS if p["product_id"] == product_id), None)


def find_charity(charity_id: str) -> dict | None:
    return next((c for c in CHARITIES if c["charity_id"] == charity_id), None)


def catalog_body(mode: str) -> dict:
    return {"mode": mode, "products": [dict(p) for p in PRODUCTS], "charities": [dict(c) for c in CHARITIES]}
