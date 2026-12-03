#!/usr/bin/env python3
"""Create and activate Zad's Google Play products.

  python3 tools/play_products.py                      # print the plan, no network
  PLAY_SA_KEY=~/play-sa.json python3 tools/play_products.py --check   # read only
  PLAY_SA_KEY=~/play-sa.json python3 tools/play_products.py --apply   # create + activate

Needs: pip install google-auth requests
Existing products are never rewritten; a draft base plan / purchase option is activated.
Prices: docs/agent/ZAD_COMPANION.md (owner, 2026-10-12). Ids: play_billing.dart, verify-purchase.
"""
import os
import sys
from urllib.parse import urlencode

PACKAGE = "com.aistudio.zad.wrtqvx"
API = f"https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PACKAGE}"
BASE_PLAN = "monthly"
OPTION = "buy"

# Yearly base plan on the same three subscriptions (owner, 2026-12-03).
YEARLY_PLAN = "yearly"
YEARLY = {
    "zad_sub_basic_monthly": "89.99",
    "zad_sub_plus_monthly": "139.99",
    "zad_sub_ultra_monthly": "189.99",
}

# id, USD, Arabic title, English title
SUBS = [
    ("zad_sub_basic_monthly", "8.99", "زاد الأساسية", "Zad Basic"),
    ("zad_sub_plus_monthly", "13.99", "زاد المتقدمة", "Zad Plus"),
    ("zad_sub_ultra_monthly", "18.99", "زاد العيلة", "Zad Family"),
]

ONE_TIME = [
    ("zad_pet_basbous", "1.99", "بسبوس", "Basbous"),
    ("zad_pet_fella", "1.99", "فلة", "Fella"),
    ("zad_pet_felfool", "1.99", "فلفول", "Felfool"),
    ("zad_pet_mishmish", "1.99", "مشمش", "Mishmish"),
    ("zad_pet_toota", "2.99", "توتة", "Toota"),
    ("zad_pet_fanoos", "2.99", "فانوس", "Fanoos"),
    ("zad_pet_maamoul", "2.99", "معمول", "Maamoul"),
    ("zad_pet_sunglasses", "0.99", "نضارة شمس", "Sunglasses"),
    ("zad_pet_winter_hat", "0.99", "طاقية شتوي", "Winter hat"),
    ("zad_pet_chef_hat", "0.99", "طاقية الشيف", "Chef hat"),
    ("zad_pet_shemagh", "0.99", "شماغ", "Shemagh"),
    ("zad_pet_grad_cap", "0.99", "طاقية التخرج", "Graduation cap"),
    ("zad_pet_bg_night", "0.49", "خلفية بالليل", "Night background"),
    ("zad_pet_bg_garden", "0.49", "خلفية الجنينة", "Garden background"),
    ("zad_pet_bg_kitchen", "0.49", "خلفية المطبخ", "Kitchen background"),
    ("zad_pet_bg_stars", "0.99", "خلفية سما النجوم", "Starry sky background"),
    ("zad_pet_bg_shilla", "0.99", "خلفية الشلة", "Friends background"),
    ("zad_pet_all", "6.99", "كل الشخصيات", "All characters"),
    ("zad_pet_seeds_500", "0.99", "٥٠٠ بذرة", "500 seeds"),
    ("zad_pet_seeds_2000", "2.99", "٢٠٠٠ بذرة", "2000 seeds"),
    ("zad_pet_seeds_6000", "6.99", "٦٠٠٠ بذرة", "6000 seeds"),
]


def money(usd):
    units, cents = usd.split(".")
    return {"currencyCode": "USD", "units": units, "nanos": int(cents) * 10_000_000}


def listings(ar, en, sub):
    # The app's default store language must be among these, or Play refuses.
    ar_text = "اشتراك زاد الشهري" if sub else f"{ar} لرفيق زاد"
    en_text = "Zad monthly subscription" if sub else f"{en} for your Zad companion"
    return [
        {"languageCode": "ar", "title": ar, "description": ar_text},
        {"languageCode": "en-US", "title": en, "description": en_text},
    ]


class Play:
    def __init__(self, key_path):
        from google.oauth2 import service_account
        from google.auth.transport.requests import AuthorizedSession

        creds = service_account.Credentials.from_service_account_file(
            key_path, scopes=["https://www.googleapis.com/auth/androidpublisher"])
        self.http = AuthorizedSession(creds)
        self._prices = {}

    def call(self, method, path, body=None, missing_ok=False):
        r = self.http.request(method, f"{API}/{path}", json=body, timeout=60)
        if r.status_code == 404 and missing_ok:
            return None
        if not r.ok:
            raise RuntimeError(f"{method} {path} -> {r.status_code} {r.text[:600]}")
        return r.json() if r.content else {}

    def prices(self, usd):
        """Play's own conversion of one USD price to every region."""
        if usd not in self._prices:
            self._prices[usd] = self.call("POST", "pricing:convertRegionPrices", {"price": money(usd)})
        return self._prices[usd]


def subscription(play, pid, usd, ar, en, apply):
    found = play.call("GET", f"subscriptions/{pid}", missing_ok=True)
    if found is None:
        if not apply:
            return "missing"
        conv = play.prices(usd)
        body = {
            "packageName": PACKAGE,
            "productId": pid,
            "listings": listings(ar, en, sub=True),
            # legacyCompatible: what older billing queries return for the product.
            "basePlans": [base_plan(BASE_PLAN, "P1M", conv, legacy=True)],
        }
        query = urlencode({"productId": pid, "regionsVersion.version": conv["regionVersion"]["version"]})
        found = play.call("POST", f"subscriptions?{query}", body)
    plan = next((p for p in found.get("basePlans", []) if p.get("basePlanId") == BASE_PLAN), None)
    if plan is None:
        return f"exists WITHOUT base plan '{BASE_PLAN}' - fix it in Play Console"
    if plan.get("state") == "ACTIVE":
        return "active"
    if not apply:
        return f"base plan {plan.get('state')}"
    play.call("POST", f"subscriptions/{pid}/basePlans/{BASE_PLAN}:activate", {})
    return "created/activated"


def base_plan(plan_id, period, conv, legacy):
    return {
        "basePlanId": plan_id,
        "autoRenewingBasePlanType": {
            "billingPeriodDuration": period,
            **({"legacyCompatible": True} if legacy else {}),
        },
        "regionalConfigs": [
            {"regionCode": code, "price": v["price"], "newSubscriberAvailability": True}
            for code, v in conv["convertedRegionPrices"].items()
        ],
        "otherRegionsConfig": {**conv["convertedOtherRegionsPrice"], "newSubscriberAvailability": True},
    }


def yearly(play, pid, usd, apply):
    found = play.call("GET", f"subscriptions/{pid}", missing_ok=True)
    if found is None:
        return "subscription missing"
    plans = found.get("basePlans", [])
    plan = next((p for p in plans if p.get("basePlanId") == YEARLY_PLAN), None)
    if plan is None:
        if not apply:
            return "missing"
        conv = play.prices(usd)
        # A patch replaces the list, so the existing plans go back as they are.
        body = {
            "packageName": PACKAGE,
            "productId": pid,
            "basePlans": plans + [base_plan(YEARLY_PLAN, "P1Y", conv, legacy=False)],
        }
        query = urlencode({"updateMask": "basePlans", "regionsVersion.version": conv["regionVersion"]["version"]})
        found = play.call("PATCH", f"subscriptions/{pid}?{query}", body)
        plan = next(p for p in found["basePlans"] if p.get("basePlanId") == YEARLY_PLAN)
    if plan.get("state") == "ACTIVE":
        return "active"
    if not apply:
        return f"base plan {plan.get('state')}"
    play.call("POST", f"subscriptions/{pid}/basePlans/{YEARLY_PLAN}:activate", {})
    return "created/activated"


def one_time(play, pid, usd, ar, en, apply):
    found = play.call("GET", f"oneTimeProducts/{pid}", missing_ok=True)
    if found is None:
        if not apply:
            return "missing"
        conv = play.prices(usd)
        body = {
            "packageName": PACKAGE,
            "productId": pid,
            "listings": listings(ar, en, sub=False),
            "purchaseOptions": [{
                "purchaseOptionId": OPTION,
                "buyOption": {"legacyCompatible": True},
                "regionalPricingAndAvailabilityConfigs": [
                    {"regionCode": code, "price": v["price"], "availability": "AVAILABLE"}
                    for code, v in conv["convertedRegionPrices"].items()
                ],
                "newRegionsConfig": {**conv["convertedOtherRegionsPrice"], "availability": "AVAILABLE"},
            }],
        }
        query = urlencode({
            "allowMissing": "true",
            "updateMask": "listings,purchaseOptions",
            "regionsVersion.version": conv["regionVersion"]["version"],
        })
        found = play.call("PATCH", f"onetimeproducts/{pid}?{query}", body)
    option = next((o for o in found.get("purchaseOptions", []) if o.get("purchaseOptionId") == OPTION), None)
    if option is None:
        return "exists with another purchase option - check it in Play Console"
    if option.get("state") == "ACTIVE":
        return "active"
    if not apply:
        return f"option {option.get('state')}"
    play.call("POST", f"oneTimeProducts/{pid}/purchaseOptions:batchUpdateStates", {"requests": [
        {"activatePurchaseOptionRequest": {"packageName": PACKAGE, "productId": pid, "purchaseOptionId": OPTION}}
    ]})
    return "created/activated"


def main():
    args = sys.argv[1:]
    if args not in ([], ["--check"], ["--apply"]):
        sys.exit(__doc__)
    if not args:
        for kind, rows in (("subscription/monthly", SUBS), ("one-time", ONE_TIME)):
            for pid, usd, ar, _ in rows:
                print(f"{kind:22} {pid:26} ${usd:>6}  {ar}")
        for pid, usd in YEARLY.items():
            print(f"{'base plan/yearly':22} {pid:26} ${usd:>6}")
        print(f"\n{len(SUBS)} subscriptions + {len(ONE_TIME)} one-time. Nothing was sent.")
        return
    key = os.path.expanduser(os.environ.get("PLAY_SA_KEY", ""))
    if not os.path.isfile(key):
        sys.exit("Set PLAY_SA_KEY to the service account JSON file (keep it outside the repo).")
    play = Play(key)
    apply = args == ["--apply"]
    failed = 0
    for handler, rows in ((subscription, SUBS), (one_time, ONE_TIME)):
        for pid, usd, ar, en in rows:
            try:
                print(f"{pid:26} {handler(play, pid, usd, ar, en, apply)}")
            except Exception as e:  # one refused product must not hide the rest
                failed += 1
                print(f"{pid:26} FAILED: {e}")
    for pid, usd in YEARLY.items():
        try:
            print(f"{pid + ':yearly':34} {yearly(play, pid, usd, apply)}")
        except Exception as e:
            failed += 1
            print(f"{pid + ':yearly':34} FAILED: {e}")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
