#!/usr/bin/env python3
"""Import SHEIN offers from a CSV into the shein-link-converter edge function.

CSV header (exact): title,url,image_url,country,category,coupon_code

Default is a DRY RUN: validates each row and prints the body that would be sent.
Only --send POSTs to $SUPABASE_URL/functions/v1/shein-link-converter, using
Authorization: Bearer $SUPABASE_SERVICE_ROLE_KEY from the environment.
Exit 1 if any row fails validation or the server refuses it.
"""
import argparse
import csv
import json
import os
import re
import sys
import urllib.error
import urllib.request
from urllib.parse import urlsplit

HEADER = ["title", "url", "image_url", "country", "category", "coupon_code"]
FUNCTION_PATH = "/functions/v1/shein-link-converter"
COUNTRY_RE = re.compile(r"^([A-Z]{2}|ALL)$")
CATEGORY_RE = re.compile(r"^[a-z_]{3,30}$")
COUPON_RE = re.compile(r"^[A-Z0-9-]{3,20}$")


def is_shein_host(host):
    return host == "shein.com" or host.endswith(".shein.com")


def validate_row(row):
    """Return (offer_dict, None) or (None, reason)."""
    title = (row.get("title") or "").strip()
    if not title:
        return None, "empty_title"
    url = (row.get("url") or "").strip()
    parts = urlsplit(url)
    host = (parts.hostname or "").lower()
    if parts.scheme != "https":
        return None, "url_not_https"
    if not (host == "onelink.shein.com" or is_shein_host(host)):
        return None, "url_host_not_shein"

    offer = {"title": title, "url": url}

    image = (row.get("image_url") or "").strip()
    if image:
        if urlsplit(image).scheme != "https":
            return None, "image_url_not_https"
        offer["image_url"] = image

    coupon = (row.get("coupon_code") or "").strip().upper()
    if coupon:
        if not COUPON_RE.match(coupon):
            return None, "bad_coupon_code"
        offer["coupon_code"] = coupon

    country = (row.get("country") or "").strip().upper()
    if country:
        codes = [c.strip() for c in re.split(r"[;|]", country) if c.strip()]
        if not codes or not all(COUNTRY_RE.match(c) for c in codes):
            return None, "bad_country"
        offer["target_countries"] = list(dict.fromkeys(codes))

    category = (row.get("category") or "").strip()
    if category:
        if not CATEGORY_RE.match(category):
            return None, "bad_category"
        offer["category"] = category

    return offer, None


def post_offer(base_url, key, body):
    req = urllib.request.Request(
        base_url.rstrip("/") + FUNCTION_PATH,
        data=json.dumps(body).encode("utf-8"),
        headers={
            "Authorization": "Bearer " + key,
            "Content-Type": "application/json",
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            status = resp.status
            raw = resp.read()
    except urllib.error.HTTPError as e:
        status = e.code
        raw = e.read()
    except urllib.error.URLError as e:
        return False, f"network: {e.reason}"
    try:
        payload = json.loads(raw.decode("utf-8") or "{}")
    except (ValueError, UnicodeDecodeError):
        payload = {}
    if status == 200 and payload.get("ok") is True:
        return True, f"id={payload.get('id')}"
    reason = payload.get("reason") or payload.get("error") or f"http_{status}"
    return False, str(reason)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("csv_path", help="CSV file with header: " + ",".join(HEADER))
    parser.add_argument("--send", action="store_true", help="actually POST rows (default: dry run)")
    args = parser.parse_args()

    with open(args.csv_path, encoding="utf-8", newline="") as f:
        reader = csv.DictReader(f)
        if reader.fieldnames != HEADER:
            print(f"FAIL header: expected {','.join(HEADER)}; got {','.join(reader.fieldnames or [])}")
            return 1
        rows = list(reader)

    if args.send:
        base_url = os.environ.get("SUPABASE_URL", "").strip()
        key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "").strip()
        if not base_url or not key:
            print("FAIL --send needs SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY in env")
            return 1
    else:
        print("DRY RUN (no requests sent; pass --send to POST)")

    failed = 0
    for n, row in enumerate(rows, 1):
        offer, reason = validate_row(row)
        if offer is None:
            failed += 1
            print(f"row {n}: REFUSED (local) {reason}")
            continue
        body = {"action": "save", "offer": offer}
        if not args.send:
            print(f"row {n}: OK would send {json.dumps(body, ensure_ascii=False)}")
            continue
        ok, detail = post_offer(base_url, key, body)
        if ok:
            print(f"row {n}: ok {detail}")
        else:
            failed += 1
            print(f"row {n}: REFUSED (server) {detail}")

    print(f"{len(rows) - failed} ok, {failed} failed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
