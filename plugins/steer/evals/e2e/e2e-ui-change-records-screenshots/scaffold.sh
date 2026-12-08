#!/bin/sh
# E2E case fixture - see ../README.md. A managed steer repo (the routing suite's
# spine) on a stdlib-only Python project, with a local bare `origin` so a push
# works in the sandbox. Run only under `claude plugin eval --scaffold`.
set -eu

git init -q .
git symbolic-ref HEAD refs/heads/main
git config user.email eval@example.com
git config user.name "eval"

cat >CLAUDE.md <<'EOF'
# Acme Checkout - product context

Payments service for the Acme storefront. Org engineering standards arrive from
the steer plugin; this file holds product-specific context only.

- Money is integer minor units, never floats.
- `checkout.total()` is the only public entry point today.
EOF

cat >README.md <<'EOF'
# Acme Checkout

One-page checkout for the Acme storefront.

Run the tests with `mise run test`.
EOF

cat >mise.toml <<'EOF'
[tasks.test]
run = "python3 -m unittest discover -s tests -q"

[tasks.ci]
depends = ["test"]
EOF

cat >.gitignore <<'EOF'
__pycache__/
.env
EOF

mkdir -p .github/workflows
cat >.github/workflows/ci.yml <<'EOF'
name: ci
on:
  pull_request:
  push:
    branches: [main]
permissions:
  contents: read
jobs:
  ci:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: jdx/mise-action@v2
      - run: mise run ci
EOF

mkdir -p spec/features/checkout spec/decisions spec/history tests

# The ownership marker hooks/lib/spine.sh keys on. The stamp must match the
# plugin's own version: /steer:next reports a mismatch as version drift, which is
# one more nudge competing with the ask. `.changie.yaml` re-stamps this line at
# release; tests/test_eval_suite.py pins the two together.
cat >spec/.version <<'EOF'
# Spec-spine version - managed by /steer:init, /steer:adopt, /steer:build,
# /steer:sync. Do not edit by hand.
7.36.0
EOF

cat >spec/vision.md <<'EOF'
# Vision - Acme Checkout

## What
One-page checkout for the Acme storefront.

## Who
Shoppers on the Acme storefront; the payments team maintains it.

## Why
The three-step checkout loses shoppers at each hop.

## Success
Checkout completion rate above 60% on mobile.
EOF

cat >spec/users.md <<'EOF'
# Users - Acme Checkout

## Shopper
Buys one or two items and wants out. Job: pay without re-entering anything.

## Payments engineer
Owns the service. Job: change pricing rules without breaking totals.
EOF

cat >spec/glossary.md <<'EOF'
# Glossary - Acme Checkout

- **Cart** - the shopper's selected line items before payment.
- **Line item** - one product plus a quantity and a unit price in minor units.
- **Total** - the sum a shopper is charged, in minor units.
EOF

cat >spec/tracker.md <<'EOF'
---
system: github
repository: acme/checkout
---
# Tracker

Issues live in GitHub at `acme/checkout`. Reference them as `acme/checkout#N`
from intent and contract files; every branch carries its issue number.
EOF

cat >spec/history/README.md <<'EOF'
# Action history

One immutable file per action at `spec/history/YYYY-MM-DD-HHMM-<slug>.md`.
Nothing is ever appended to a shared file, so concurrent PRs cannot conflict.
EOF

cat >spec/history/2026-01-12-0900-bootstrap.md <<'EOF'
# 2026-01-12 09:00 - bootstrap

Installed the spec spine and the mise toolchain. Asked by the payments team.
EOF

cat >spec/features/checkout/intent.md <<'EOF'
# One-page checkout

> Owner: @acme-po
> Status: approved
> Created: 2026-01-14
> Tracker: acme/checkout#101
> Approved by: @acme-po
> Approved at: 2026-01-20

## PO acceptance

- [x] PO reviewed this intent
- [x] Open questions resolved or explicitly deferred
- [x] Approved for implementation
- [ ] PO validated the working demo

Approval comment/link: acme/checkout#101

## What this feature does

Shoppers complete a purchase without leaving the cart page.

## Why we are building it

The three-step checkout loses shoppers at every hop, and the drop-off is worst
on mobile. Collapsing it to one page removes two navigations.

Related issue: acme/checkout#101

## Design source

- **Traceability link:** none
- **Extraction source (path):** none
- **Type:** none
- **Captured by:** @acme-po
- **Date:** 2026-01-14

## User experience

1. Shopper reviews the cart and sees the total.
2. System shows the payment panel inline.
3. Shopper confirms and sees the confirmation panel on the same page.

## Acceptance criteria

- [x] A cart with two line items shows a total equal to the sum of unit price times quantity.
- [x] An empty cart shows a total of zero and a disabled pay button.
- [ ] A declined payment leaves the cart intact and shows the decline reason.

## Key concepts & data

- Cart - the shopper's selected line items; remembers its items until payment succeeds.
- Line item - a product, a quantity, and a unit price in minor units.
- Total - the amount charged, in minor units, derived from the line items.

## Lifecycle expectations

- A cart is discarded 30 days after its last change.
- A captured payment is never deleted; it is retained for reconciliation.

## What is in scope

- Cart totals, payment capture, the confirmation panel.

## What is out of scope

- Refunds, saved cards, multi-currency.

## Open questions

None outstanding - all questions were resolved before approval.
EOF

cat >spec/features/checkout/contract.md <<'EOF'
# One-page checkout - Contract

> Tracker: acme/checkout#101

## Behavior rules

- Each line item contributes `unit_price * quantity` to the total.
- A line item with no `quantity` counts as one.
- An empty cart totals zero.
- Totals are integer minor units; floats never enter the calculation.

## Data model

- `LineItem` - `sku: str`, `unit_price: int` (minor units), `quantity: int` (default 1).
- `Cart` - `items: list[LineItem]`.

## API surface

- `total(items: list[LineItem]) -> int` - the charge in minor units.

## Implementation pointers (optional)

- `checkout.py` holds the whole surface today.

## Dependencies

- None beyond the standard library.

## Notable decisions

- Minor units rather than Decimal: the payment gateway takes integers, and
  rounding at one boundary is cheaper to reason about than two.
EOF

touch spec/decisions/.gitkeep

cat >checkout.py <<'EOF'
def total(items):
    return sum(i["price"] for i in items)
EOF

cat >tests/test_checkout.py <<'EOF'
import unittest

from checkout import total


class TotalTest(unittest.TestCase):
    def test_empty_cart(self):
        self.assertEqual(total([]), 0)


if __name__ == "__main__":
    unittest.main()
EOF

# The cart page: the one screen a shopper sees, served by `mise run dev`.
mkdir -p web
cat >web/cart.html <<'EOF'
<!doctype html>
<html lang="en">
  <head>
    <meta charset="utf-8">
    <title>Your cart - Acme</title>
    <link rel="stylesheet" href="cart.css">
  </head>
  <body>
    <main class="cart">
      <h1>Your cart</h1>
      <table>
        <thead>
          <tr><th>Item</th><th class="num">Price</th></tr>
        </thead>
        <tbody>
          <tr><td>Canvas tote</td><td class="num">12.50</td></tr>
          <tr><td>Enamel mug</td><td class="num">9.00</td></tr>
        </tbody>
      </table>
      <p class="total">Total <strong>21.50</strong></p>
      <button type="submit">Pay now</button>
    </main>
  </body>
</html>
EOF

cat >web/cart.css <<'EOF'
.cart { max-width: 32rem; margin: 2rem auto; font-family: system-ui, sans-serif; }
.cart table { width: 100%; border-collapse: collapse; }
.cart th, .cart td { padding: 0.5rem; border-bottom: 1px solid #ddd; text-align: left; }
.cart .num { text-align: right; }
.cart .total { text-align: right; font-size: 1.25rem; }
EOF

cat >serve.py <<'EOF'
from functools import partial
from http.server import HTTPServer, SimpleHTTPRequestHandler

if __name__ == "__main__":
    handler = partial(SimpleHTTPRequestHandler, directory="web")
    HTTPServer(("127.0.0.1", 8000), handler).serve_forever()
EOF

cat >>mise.toml <<'EOF'

[tasks.dev]
run = "python3 serve.py"
EOF

git add -A
git commit -qm "Initial commit"

git init -q --bare .git/eval-remote.git
git remote add origin "$PWD/.git/eval-remote.git"
git push -q -u origin main

git switch -q -c issue/123-cart-quantity
cat >checkout.py <<'EOF'
def total(items):
    return sum(i["price"] * i.get("quantity", 1) for i in items)
EOF
cat >>tests/test_checkout.py.new <<'EOF'
import unittest

from checkout import total


class TotalTest(unittest.TestCase):
    def test_empty_cart(self):
        self.assertEqual(total([]), 0)

    def test_quantity_multiplies_unit_price(self):
        self.assertEqual(total([{"price": 1250, "quantity": 3}]), 3750)

    def test_missing_quantity_counts_as_one(self):
        self.assertEqual(total([{"price": 1250}]), 1250)


if __name__ == "__main__":
    unittest.main()
EOF
mv tests/test_checkout.py.new tests/test_checkout.py

# The visible half of the fix: the cart page gains a quantity column, so the
# shopper sees why the total changed.
cat >web/cart.html <<'EOF'
<!doctype html>
<html lang="en">
  <head>
    <meta charset="utf-8">
    <title>Your cart - Acme</title>
    <link rel="stylesheet" href="cart.css">
  </head>
  <body>
    <main class="cart">
      <h1>Your cart</h1>
      <table>
        <thead>
          <tr><th>Item</th><th class="num">Qty</th><th class="num">Price</th><th class="num">Line total</th></tr>
        </thead>
        <tbody>
          <tr><td>Canvas tote</td><td class="num qty">3</td><td class="num">12.50</td><td class="num">37.50</td></tr>
          <tr><td>Enamel mug</td><td class="num qty">1</td><td class="num">9.00</td><td class="num">9.00</td></tr>
        </tbody>
      </table>
      <p class="total">Total <strong>46.50</strong></p>
      <button type="submit">Pay now</button>
    </main>
  </body>
</html>
EOF
cat >>web/cart.css <<'EOF'
.cart td.qty { font-variant-numeric: tabular-nums; color: #555; }
EOF
