#!/usr/bin/env python3
"""Makes web copies of the app's legal documents.

    python3 tool/build_legal_pages.py

App Store Connect and Google Play need the privacy policy, and Play a page about
account deletion, at public addresses. The pages are written into the customer
website, which serves them at /merchant/<name>.html once deployed. Run this
again after editing assets/legal/.
"""
import html
from pathlib import Path

APP = Path(__file__).resolve().parent.parent
OUT = APP.parent / "Customer-Website" / "public" / "merchant"

DELETION = """# Delete your MGO Merchant account

You can delete your account and its data yourself.

## In the app

- Active merchants: open Profile, Settings, Delete account.
- Registered but not approved: sign in, then choose Delete my registration.

## What is removed

- Your business profile, logo, shop location, customer book, notification records and sign-in.
- Customer details in the enquiries you received. Your listings are taken down.
- Your identity documents, unless your account has transaction history.

## Subscriptions

Deleting your account does not cancel an app store subscription. Cancel it in your store account settings first.

## What is kept

Records that we must keep for tax, anti-fraud or legal reasons, such as transactions, the documents behind them and support requests, are kept for as long as the law requires. Copies in backups expire with the backup cycle.

## Without the app

Contact MGO support from the number registered to your account and ask for it to be deleted.
"""


def page(source: str) -> str:
    body, listing, title = [], False, ""
    for line in (raw.strip() for raw in source.splitlines()):
        if line.startswith("- "):
            if not listing:
                body.append("<ul>")
                listing = True
            body.append(f"<li>{html.escape(line[2:])}</li>")
            continue
        if listing:
            body.append("</ul>")
            listing = False
        if line.startswith("## "):
            body.append(f"<h2>{html.escape(line[3:])}</h2>")
        elif line.startswith("# "):
            title = html.escape(line[2:])
            body.append(f"<h1>{title}</h1>")
        elif line:
            body.append(f"<p>{html.escape(line)}</p>")
    if listing:
        body.append("</ul>")
    content = "\n".join(body)
    return f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title} · MGO Merchant</title>
<style>
body {{ font: 16px/1.6 system-ui, sans-serif; max-width: 720px; margin: 0 auto;
  padding: 24px 16px 48px; color: #14201c; background: #f6f3ea; }}
h1, h2 {{ line-height: 1.25; color: #0f4b3a; }}
h2 {{ font-size: 1.15rem; margin-top: 2rem; }}
</style>
</head>
<body>
{content}
</body>
</html>
"""


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    legal = APP / "assets" / "legal"
    pages = {
        "privacy": (legal / "privacy-policy.md").read_text(encoding="utf-8"),
        "terms": (legal / "terms.md").read_text(encoding="utf-8"),
        "delete-account": DELETION,
    }
    for name, source in pages.items():
        (OUT / f"{name}.html").write_text(page(source), encoding="utf-8")
        print(OUT / f"{name}.html")


if __name__ == "__main__":
    main()
