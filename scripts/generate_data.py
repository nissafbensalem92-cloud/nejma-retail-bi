"""Generate the synthetic raw files for the Nejma Home BI project.

Nejma Home is a fictional Tunisian home-goods retailer. Nothing here comes from a
real company or a real person. The script is deterministic: the same seed always
produces the same files.

Usage:  python scripts/generate_data.py
Output: data/raw/*.csv  (semicolon separated, UTF-8, deliberately messy)
"""
from __future__ import annotations

import csv
from datetime import date, timedelta
from pathlib import Path

import numpy as np

SEED = 20241
OUT = Path(__file__).resolve().parents[1] / "data" / "raw"
START, END = date(2024, 1, 1), date(2025, 12, 31)
DAYS = (END - START).days + 1
rng = np.random.default_rng(SEED)

# --------------------------------------------------------------------------- #
# Reference data
# --------------------------------------------------------------------------- #
# governorate, region, demand weight, base delivery days
GOVERNORATES = [
    ("Tunis", "Grand Tunis", 15.0, 2), ("Ariana", "Grand Tunis", 9.5, 2),
    ("Ben Arous", "Grand Tunis", 9.0, 2), ("Manouba", "Grand Tunis", 5.0, 2),
    ("Nabeul", "North East", 7.0, 3), ("Zaghouan", "North East", 1.4, 3),
    ("Bizerte", "North East", 4.8, 3), ("Béja", "North West", 1.9, 4),
    ("Jendouba", "North West", 2.1, 4), ("Le Kef", "North West", 1.5, 4),
    ("Siliana", "North West", 1.2, 4), ("Sousse", "Centre East", 8.6, 3),
    ("Monastir", "Centre East", 5.6, 3), ("Mahdia", "Centre East", 3.0, 3),
    ("Sfax", "Centre East", 9.8, 3), ("Kairouan", "Centre West", 2.8, 4),
    ("Kasserine", "Centre West", 1.8, 5), ("Sidi Bouzid", "Centre West", 1.7, 5),
    ("Gabès", "South East", 3.0, 5), ("Médenine", "South East", 3.1, 5),
    ("Tataouine", "South East", 0.9, 6), ("Gafsa", "South West", 2.2, 5),
    ("Tozeur", "South West", 0.8, 6), ("Kébili", "South West", 0.8, 6),
]
GOV_NAMES = [g[0] for g in GOVERNORATES]
GOV_W = np.array([g[2] for g in GOVERNORATES]); GOV_W = GOV_W / GOV_W.sum()
GOV_REGION = {g[0]: g[1] for g in GOVERNORATES}
GOV_DAYS = {g[0]: g[3] for g in GOVERNORATES}

# Spellings a real export might contain; the SQL layer has to bring them back together.
GOV_VARIANTS = {
    "Béja": ["Beja", "BEJA"], "Gabès": ["Gabes", "GABES"], "Médenine": ["Medenine", "MEDENINE"],
    "Kébili": ["Kebili", "KEBILI"], "Le Kef": ["Kef", "LE KEF", "El Kef"],
    "Ben Arous": ["BEN AROUS", "Ben  Arous", "Ben-Arous"], "Sidi Bouzid": ["Sidi-Bouzid", "SIDI BOUZID"],
    "Manouba": ["La Manouba", "MANOUBA"], "Ariana": ["L'Ariana", "ARIANA"],
}

# category: (subcategories, price range, cost share, weight, number of products)
CATEGORIES = {
    "Furniture": (["Tables", "Chairs", "Sofas", "Bedroom"], (180, 1450), 0.60, 0.15, 24),
    "Lighting": (["Ceiling lights", "Lamps"], (45, 320), 0.55, 0.13, 18),
    "Kitchen": (["Cookware", "Tableware", "Small appliances"], (18, 260), 0.58, 0.27, 26),
    "Textiles": (["Bed linen", "Curtains", "Rugs"], (25, 380), 0.50, 0.21, 22),
    "Decor": (["Ceramics", "Mirrors", "Wall art"], (15, 210), 0.45, 0.14, 18),
    "Storage": (["Baskets", "Shelving"], (14, 240), 0.54, 0.10, 12),
}
STEMS = {
    "Tables": ["Dining table", "Coffee table", "Side table", "Desk"],
    "Chairs": ["Dining chair", "Armchair", "Stool", "Bench"],
    "Sofas": ["Two-seat sofa", "Three-seat sofa", "Sofa bed", "Banquette"],
    "Bedroom": ["Bed frame", "Bedside table", "Wardrobe", "Dresser"],
    "Ceiling lights": ["Pendant light", "Ceiling lamp", "Chandelier"],
    "Lamps": ["Table lamp", "Floor lamp", "Wall lamp"],
    "Cookware": ["Couscous pot", "Frying pan", "Tagine", "Saucepan set"],
    "Tableware": ["Plate set", "Tea glass set", "Serving bowl", "Cutlery set"],
    "Small appliances": ["Kettle", "Coffee maker", "Hand blender"],
    "Bed linen": ["Duvet cover", "Sheet set", "Pillow pair", "Blanket"],
    "Curtains": ["Linen curtain", "Blackout curtain"],
    "Rugs": ["Wool rug", "Kilim rug", "Runner"],
    "Ceramics": ["Vase", "Decorative plate", "Candle holder"],
    "Mirrors": ["Round mirror", "Wall mirror"],
    "Wall art": ["Framed print", "Wall clock"],
    "Baskets": ["Palm basket", "Laundry basket"],
    "Shelving": ["Wall shelf", "Shelving unit"],
}
LINES = ["Zarzis", "Cirta", "Yasmine", "Azur", "Medina", "Olive", "Sahel", "Jasmin"]

CHANNELS = ["Website", "Mobile app", "Store", "Marketplace"]
PAYMENTS = ["Cash on delivery", "Card", "Bank transfer"]
CARRIERS = ["Carrier A", "Carrier B", "Carrier C"]
CAMPAIGN = (date(2025, 11, 10), date(2025, 12, 31))          # deep-discount campaign
RAMADAN = [(date(2024, 3, 11), date(2024, 4, 9)), (date(2025, 3, 1), date(2025, 3, 29))]


def in_range(d, r):
    return r[0] <= d <= r[1]


# --------------------------------------------------------------------------- #
# Products
# --------------------------------------------------------------------------- #
products = []
pid = 1001
for cat, (subs, (lo, hi), cost_share, _, n) in CATEGORIES.items():
    used = set()
    for i in range(n):
        sub = subs[i % len(subs)]
        while True:
            name = f"{rng.choice(STEMS[sub])} {rng.choice(LINES)}"
            if name not in used:
                used.add(name)
                break
        price = round(float(np.exp(rng.uniform(np.log(lo), np.log(hi)))) / 5) * 5 - 0.1
        cost = round(price * float(np.clip(rng.normal(cost_share, 0.04), 0.35, 0.75)), 3)
        products.append(dict(id=pid, name=name, cat=cat, sub=sub, price=round(price, 3), cost=cost,
                             w=float(rng.pareto(1.6) + 0.25)))
        pid += 1
# Give each price a believable product: within a category, the cheapest price gets the smallest item.
TYPICAL = ["Candle holder", "Serving bowl", "Decorative plate", "Vase", "Tea glass set", "Frying pan", "Palm basket",
           "Laundry basket", "Framed print", "Wall clock", "Round mirror", "Wall mirror", "Wall shelf", "Shelving unit",
           "Pillow pair", "Sheet set", "Duvet cover", "Blanket", "Linen curtain", "Blackout curtain", "Runner", "Kilim rug", "Wool rug",
           "Wall lamp", "Table lamp", "Ceiling lamp", "Pendant light", "Floor lamp", "Chandelier",
           "Tagine", "Cutlery set", "Plate set", "Kettle", "Couscous pot", "Coffee maker", "Hand blender", "Saucepan set",
           "Stool", "Bedside table", "Dining chair", "Side table", "Bench", "Coffee table", "Armchair", "Desk", "Dresser",
           "Banquette", "Dining table", "Bed frame", "Two-seat sofa", "Sofa bed", "Wardrobe", "Three-seat sofa"]
SUB_OF = {stem: sub for sub, stems in STEMS.items() for stem in stems}
for c in CATEGORIES:
    rows = [p for p in products if p["cat"] == c]
    stem_rank = {p["name"]: next(i for i, t in enumerate(TYPICAL) if p["name"].startswith(t)) for p in rows}
    names = sorted((p["name"] for p in rows), key=lambda n: (stem_rank[n], n))
    for p, name in zip(sorted(rows, key=lambda p: p["price"]), names):
        p["name"] = name
        p["sub"] = SUB_OF[name.rsplit(" ", 1)[0]]
by_cat = {c: [p for p in products if p["cat"] == c] for c in CATEGORIES}
for c, items in by_cat.items():
    s = sum(p["w"] for p in items)
    for p in items:
        p["w"] /= s


def category_weights(d: date) -> np.ndarray:
    w = np.array([CATEGORIES[c][3] for c in CATEGORIES], dtype=float)
    idx = list(CATEGORIES)
    if any(in_range(d, r) for r in RAMADAN):
        w[idx.index("Kitchen")] *= 1.9
    if d.month in (6, 7, 8):                      # wedding season
        w[idx.index("Furniture")] *= 1.35
        w[idx.index("Textiles")] *= 1.25
    if in_range(d, CAMPAIGN):
        w[idx.index("Furniture")] *= 1.7
        w[idx.index("Lighting")] *= 1.5
    return w / w.sum()


def day_factor(d: date) -> float:
    f = 1.0 + 0.24 * ((d - START).days / 365.0)   # underlying growth
    f *= {1: .88, 2: .86, 3: 1.0, 4: .98, 5: .95, 6: 1.06, 7: 1.10, 8: 1.02, 9: .96, 10: .98, 11: 1.18, 12: 1.16}[d.month]
    f *= [1.0, .97, .98, 1.0, 1.05, 1.15, .85][d.weekday()]
    if any(in_range(d, r) for r in RAMADAN):
        f *= 1.18
    if in_range(d, CAMPAIGN):
        f *= 1.22
    return f


# --------------------------------------------------------------------------- #
# Customers and order dates
# --------------------------------------------------------------------------- #
N_CUSTOMERS = 9000
day_list = [START + timedelta(days=i) for i in range(DAYS)]
dw = np.array([day_factor(d) for d in day_list])
first_w = dw * np.linspace(1.25, 0.85, DAYS)
first_idx = rng.choice(DAYS, size=N_CUSTOMERS, p=first_w / first_w.sum())

customers, orders, lines, shipments, returns = [], [], [], [], []
order_id, return_id = 500001, 1


def make_order(cust, d: date, is_first: bool):
    """Create one order with its lines, shipment and possible returns. Returns lateness in days."""
    global order_id, return_id
    oid = order_id
    order_id += 1
    ch_w = np.array([.40, .22 + .10 * ((d - START).days / DAYS), .26, .12])
    channel = rng.choice(CHANNELS, p=ch_w / ch_w.sum())
    payment = rng.choice(PAYMENTS, p=[.58, .34, .08] if channel != "Store" else [.0, .88, .12])
    cancelled = rng.random() < (0.055 if payment == "Cash on delivery" else 0.018)
    gov = cust["gov"] if rng.random() < .95 else rng.choice(GOV_NAMES, p=GOV_W)
    south = GOV_REGION[gov].startswith("South")

    n_lines = int(rng.choice([1, 2, 3, 4, 5], p=[.40, .30, .17, .09, .04]))
    cats = rng.choice(list(CATEGORIES), size=n_lines, p=category_weights(d))
    chosen, has_furniture = set(), False
    order_lines = []
    for c in cats:
        items = by_cat[c]
        p = items[int(rng.choice(len(items), p=[x["w"] for x in items]))]
        if p["id"] in chosen:
            continue
        chosen.add(p["id"])
        has_furniture |= c == "Furniture"
        qmax = 2 if c == "Furniture" else 4
        qty = int(min(qmax, 1 + rng.poisson(0.45 if c != "Furniture" else 0.25)))
        if cust["type"] == "Business":
            qty += int(rng.poisson(1.6))
        if in_range(d, CAMPAIGN) and c in ("Furniture", "Lighting"):
            disc = float(rng.choice([.25, .30, .35, .40], p=[.25, .35, .25, .15]))
        elif rng.random() < .28:
            disc = float(rng.choice([.05, .10, .15, .20], p=[.35, .38, .17, .10]))
        else:
            disc = 0.0
        price = round(p["price"] * (1.0 if d.year == 2024 else 1.035), 3)
        order_lines.append(dict(order_id=oid, line_no=len(order_lines) + 1, pid=p["id"], cat=c,
                                qty=qty, price=price, disc=disc))
    orders.append(dict(order_id=oid, cust=cust["id"], date=d, channel=channel, payment=payment,
                       gov=gov, status="Cancelled" if cancelled else "Completed"))
    lines.extend(order_lines)
    if cancelled:
        return 0
    if channel == "Store":                        # taken home: no shipment
        late, carrier = 0, None
    else:
        cw = [.22, .30, .48] if south else [.46, .34, .20]
        carrier = str(rng.choice(CARRIERS, p=cw))
        promised_days = GOV_DAYS[gov] + (2 if has_furniture else 0)
        delay_rate = {"Carrier A": .07, "Carrier B": .13, "Carrier C": .27}[carrier]
        if carrier == "Carrier C" and south:
            delay_rate = .44
        if d.month in (11, 12):
            delay_rate = min(.6, delay_rate * 1.35)
        late = int(1 + rng.poisson(2.1)) if rng.random() < delay_rate else -int(rng.random() < .35)
        ship_d = d + timedelta(days=1 + int(rng.random() < .25))
        prom_d = d + timedelta(days=promised_days + 1)
        deliv_d = max(prom_d + timedelta(days=late), ship_d + timedelta(days=1))
        late = (deliv_d - prom_d).days
        base = 6.5 + 1.1 * GOV_DAYS[gov] + (22 if has_furniture else 0)
        shipments.append(dict(order_id=oid, carrier=carrier, ship=ship_d, prom=prom_d, deliv=deliv_d,
                              cost=round(base * float(rng.normal(1, .08)), 3)))
    for ln in order_lines:
        rate = {"Furniture": .055, "Lighting": .05, "Kitchen": .035, "Textiles": .06, "Decor": .04, "Storage": .025}[ln["cat"]]
        if carrier == "Carrier C" and ln["cat"] in ("Furniture", "Lighting"):
            rate *= 3.6                            # handling damage
        if late > 2:
            rate *= 1.6
        if rng.random() < rate:
            if carrier == "Carrier C" and ln["cat"] in ("Furniture", "Lighting"):
                reason = rng.choice(["Damaged", "Not as described", "Changed mind"], p=[.74, .14, .12])
            elif late > 2 and rng.random() < .4:
                reason = "Late delivery"
            else:
                reason = rng.choice(["Damaged", "Not as described", "Changed mind", "Wrong item"], p=[.20, .30, .36, .14])
            rd = (deliv_d if carrier else d) + timedelta(days=int(rng.integers(1, 15)))
            returns.append(dict(id=return_id, order_id=oid, line_no=ln["line_no"], date=rd,
                                qty=int(rng.integers(1, ln["qty"] + 1)), reason=str(reason)))
            return_id += 1
    return late


for i in range(N_CUSTOMERS):
    d0 = day_list[int(first_idx[i])]
    cust = dict(id=20001 + i, gov=str(rng.choice(GOV_NAMES, p=GOV_W)),
                type="Business" if rng.random() < .06 else "Individual",
                signup=d0 - timedelta(days=int(rng.integers(0, 12))), optin=bool(rng.random() < .62))
    customers.append(cust)
    late = make_order(cust, d0, True)
    loyal = rng.gamma(1.5, .62)
    if cust["type"] == "Business":
        loyal *= 2.1
    if late > 0:                                   # a late first delivery costs loyalty
        loyal *= 0.52
    t = d0
    for _ in range(int(min(22, rng.poisson(loyal * ((END - d0).days / 365.0) * 2.0)))):
        t = t + timedelta(days=int(max(6, rng.exponential(78))))
        if t > END:
            break
        # thin out weak days so seasonality survives in repeat orders
        if rng.random() < min(1.0, dw[(t - START).days] / dw.max() * 1.35):
            make_order(cust, t, False)

orders.sort(key=lambda o: (o["date"], o["order_id"]))


# --------------------------------------------------------------------------- #
# Dirt: what a real export looks like
# --------------------------------------------------------------------------- #
def dirty_gov(g: str) -> str:
    r = rng.random()
    if r < .80:
        return g
    if r < .88:
        return g.upper()
    if r < .94:
        return f" {g} "
    return str(rng.choice(GOV_VARIANTS.get(g, [g.lower()])))


def d_iso(d):
    return d.strftime("%Y-%m-%d")


def d_mixed(d):                                    # 12% of order dates use dd/mm/yyyy
    return d.strftime("%d/%m/%Y") if rng.random() < .12 else d_iso(d)


def num(v, decimals=3):                            # some decimals use a comma
    s = f"{v:.{decimals}f}"
    return s.replace(".", ",") if rng.random() < .10 else s


def write(name, header, rows):
    OUT.mkdir(parents=True, exist_ok=True)
    with open(OUT / name, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f, delimiter=";", lineterminator="\n", quoting=csv.QUOTE_MINIMAL)
        w.writerow(header)
        w.writerows(rows)
    print(f"{name:<22}{len(rows):>8,} rows")


def with_duplicates(rows, share):
    k = int(len(rows) * share)
    out = list(rows)
    for j in sorted(rng.choice(len(rows), size=k, replace=False), reverse=True):
        out.insert(int(j) + 1, rows[int(j)])
    return out


cust_rows = [[c["id"], d_iso(c["signup"]), dirty_gov(c["gov"]),
              c["type"] if rng.random() < .97 else c["type"].upper(),
              rng.choice(["Y", "1", "yes"]) if c["optin"] else rng.choice(["N", "0", "no"])] for c in customers]
write("customers.csv", ["customer_id", "signup_date", "governorate", "customer_type", "email_opt_in"],
      with_duplicates(cust_rows, .012))

write("products.csv", ["product_id", "product_name", "category", "subcategory", "unit_cost", "list_price"],
      [[p["id"], p["name"], p["cat"], p["sub"], f'{p["cost"]:.3f}', f'{p["price"]:.3f}'] for p in products])

ch_dirty = {"Website": ["website", "Web site", "WEBSITE"], "Mobile app": ["mobile app", "App", "MOBILE APP"],
            "Store": ["store", "STORE"], "Marketplace": ["marketplace", "Market place"]}
order_rows = [[o["order_id"], o["cust"], d_mixed(o["date"]),
               o["channel"] if rng.random() < .90 else rng.choice(ch_dirty[o["channel"]]),
               o["payment"], dirty_gov(o["gov"]), o["status"]] for o in orders]
write("orders.csv", ["order_id", "customer_id", "order_date", "channel", "payment_method", "governorate", "status"],
      with_duplicates(order_rows, .008))

line_rows = []
for ln in lines:
    q, pr_id = ln["qty"], ln["pid"]
    r = rng.random()
    if r < .0012:
        q = -q                                     # impossible quantity
    elif r < .0020:
        q = 0
    elif r < .0028:
        pr_id = 9999                               # product that does not exist
    line_rows.append([ln["order_id"], ln["line_no"], pr_id, q, num(ln["price"]), num(ln["disc"] * 100, 1)])
write("order_lines.csv", ["order_id", "line_no", "product_id", "quantity", "unit_price", "discount_pct"],
      with_duplicates(line_rows, .005))

ship_rows = [[s["order_id"], s["carrier"], d_iso(s["ship"]), d_iso(s["prom"]),
              d_iso(s["deliv"]) if rng.random() > .006 else "", num(s["cost"])] for s in shipments]
write("shipments.csv", ["order_id", "carrier", "shipped_date", "promised_date", "delivered_date", "shipping_cost"], ship_rows)

write("returns.csv", ["return_id", "order_id", "line_no", "return_date", "quantity", "reason"],
      [[r["id"], r["order_id"], r["line_no"], d_iso(r["date"]), r["qty"], r["reason"]] for r in returns])

# Monthly revenue targets per category: set from a plan, not from the actuals.
plan = {"Furniture": 172000, "Lighting": 38000, "Kitchen": 36000, "Textiles": 62000, "Decor": 21000, "Storage": 13000}
season = {1: .86, 2: .85, 3: 1.02, 4: .98, 5: .95, 6: 1.08, 7: 1.12, 8: 1.04, 9: .95, 10: .97, 11: 1.08, 12: 1.10}
t_rows = []
for y in (2024, 2025):
    for m in range(1, 13):
        for c, base in plan.items():
            t_rows.append([f"{y}-{m:02d}-01", c, f"{round(base * season[m] * (1.0 if y == 2024 else 1.42), -2):.0f}"])
write("targets.csv", ["month_start", "category", "revenue_target"], t_rows)
