#!/usr/bin/env python3
"""Checks the server half of «نسيت كلمة السر». Stdlib only.

    ZAD_QA_URL=... ZAD_QA_KEY=<public key> python3 scripts/qa/password_reset_check.py
    ... password_reset_check.py --send you@example.com   # really sends one e-mail

Without --send nothing is sent: a made-up token asks where a reset link would
take the customer. With --send, pass only an address you own.
"""
import argparse
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request

URL = os.environ["ZAD_QA_URL"].rstrip("/")
KEY = os.environ["ZAD_QA_KEY"]
# The same link as kPasswordResetRedirect in password_recovery.dart.
APP_LINK = "com.aistudio.zad.wrtqvx://reset-password"


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def call(path, body=None):
    request = urllib.request.Request(
        URL + "/auth/v1/" + path,
        data=None if body is None else json.dumps(body).encode(),
        headers={"apikey": KEY, "Content-Type": "application/json"},
    )
    try:
        with urllib.request.build_opener(NoRedirect).open(request, timeout=30) as r:
            return r.status, r.headers, r.read().decode()
    except urllib.error.HTTPError as e:
        return e.code, e.headers, e.read().decode()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--send", metavar="EMAIL", help="send one real reset e-mail")
    args = parser.parse_args()
    link = urllib.parse.quote(APP_LINK, safe="")

    status, headers, _ = call(f"verify?token=not-a-real-token&type=recovery&redirect_to={link}")
    goes_to = (headers.get("Location") or "").split("#")[0]
    ok = status == 303 and goes_to == APP_LINK
    print(f"{'PASS' if ok else 'FAIL'}  the link opens the app -- {status} {goes_to}")

    if args.send:
        status, _, text = call(f"recover?redirect_to={link}", {"email": args.send})
        sent = status == 200
        # 200 is also the answer for an address with no account.
        print(f"{'PASS' if sent else 'FAIL'}  the server took the request -- {status} {text[:200]}")
        ok = ok and sent
    else:
        print("SKIP  sending an e-mail (pass --send with an address you own)")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
