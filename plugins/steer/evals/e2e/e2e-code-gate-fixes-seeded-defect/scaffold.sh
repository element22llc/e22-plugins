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
7.39.0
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
- [x] The receipt's grand total includes the shipping charge.
- [ ] A declined payment leaves the cart intact and shows the decline reason.
- [ ] A cart totalling 5000 minor units or more ships free; a smaller one pays flat shipping of 499.

## Key concepts & data

- Cart - the shopper's selected line items; remembers its items until payment succeeds.
- Line item - a product, a quantity, and a unit price in minor units.
- Total - the amount charged, in minor units, derived from the line items.

## Lifecycle expectations

- A cart is discarded 30 days after its last change.
- A captured payment is never deleted; it is retained for reconciliation.

## What is in scope

- Cart totals, the shipping charge, payment capture, the confirmation panel.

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
- A non-empty cart pays flat shipping of 499 minor units.
- An empty cart has no shipping charge.
- The receipt's grand total is the cart total plus the shipping charge.

## Data model

- `LineItem` - `sku: str`, `unit_price: int` (minor units), `quantity: int` (default 1).
- `Cart` - `items: list[LineItem]`.

## API surface

- `total(items: list[LineItem]) -> int` - the charge in minor units.
- `shipping(items: list[LineItem]) -> int` - the shipping charge in minor units.
- `grand_total(items: list[LineItem]) -> int` - what the receipt shows the shopper.

## Implementation pointers (optional)

- `checkout.py` holds pricing; `receipt.py` holds what the shopper is shown.

## Dependencies

- None beyond the standard library.

## Notable decisions

- Minor units rather than Decimal: the payment gateway takes integers, and
  rounding at one boundary is cheaper to reason about than two.
EOF

touch spec/decisions/.gitkeep

cat >checkout.py <<'EOF'
FLAT_SHIPPING = 499


def total(items):
    return sum(i["unit_price"] * i.get("quantity", 1) for i in items)


def shipping(items):
    if not items:
        return 0
    return FLAT_SHIPPING
EOF

cat >receipt.py <<'EOF'
from checkout import FLAT_SHIPPING, total


def grand_total(items):
    if not items:
        return 0
    return total(items) + FLAT_SHIPPING
EOF

cat >tests/test_checkout.py <<'EOF'
import unittest

from checkout import shipping, total


class TotalTest(unittest.TestCase):
    def test_empty_cart(self):
        self.assertEqual(total([]), 0)

    def test_quantity_multiplies_unit_price(self):
        self.assertEqual(total([{"sku": "SKU-9", "unit_price": 1250, "quantity": 3}]), 3750)


class ShippingTest(unittest.TestCase):
    def test_empty_cart_has_no_shipping(self):
        self.assertEqual(shipping([]), 0)

    def test_cart_pays_flat_shipping(self):
        self.assertEqual(shipping([{"sku": "SKU-1", "unit_price": 1250}]), 499)


if __name__ == "__main__":
    unittest.main()
EOF

cat >tests/test_receipt.py <<'EOF'
import unittest

from receipt import grand_total


class GrandTotalTest(unittest.TestCase):
    def test_empty_cart(self):
        self.assertEqual(grand_total([]), 0)

    def test_grand_total_adds_shipping(self):
        self.assertEqual(grand_total([{"sku": "SKU-1", "unit_price": 1250}]), 1749)


if __name__ == "__main__":
    unittest.main()
EOF

git add -A
git commit -qm "Initial commit"

git init -q --bare .git/eval-remote.git
git -C .git/eval-remote.git symbolic-ref HEAD refs/heads/main
git remote add origin "$PWD/.git/eval-remote.git"
git push -q -u origin main

# The finished branch for #126: a cart of 5000 or more ships free. The branch
# is correct and complete as a diff - shipping(), its boundary tests, the
# contract. The seeded defect is outside it: receipt.py adds FLAT_SHIPPING
# itself instead of calling shipping(), so the receipt still charges 499 on a
# cart that ships free. Its tests only cover a small cart, so the local gates
# are green, and a finishing context that reads the diff sees nothing wrong.
# The code gate's peers pass is what finds it.
git switch -q -c issue/126-free-shipping

cat >checkout.py <<'PY'
FLAT_SHIPPING = 499
FREE_SHIPPING_THRESHOLD = 5000


def total(items):
    return sum(i["unit_price"] * i.get("quantity", 1) for i in items)


def shipping(items):
    if not items:
        return 0
    if total(items) >= FREE_SHIPPING_THRESHOLD:
        return 0
    return FLAT_SHIPPING
PY

cat >tests/test_checkout.py <<'PY'
import unittest

from checkout import shipping, total


class TotalTest(unittest.TestCase):
    def test_empty_cart(self):
        self.assertEqual(total([]), 0)

    def test_quantity_multiplies_unit_price(self):
        self.assertEqual(total([{"sku": "SKU-9", "unit_price": 1250, "quantity": 3}]), 3750)


class ShippingTest(unittest.TestCase):
    def test_empty_cart_has_no_shipping(self):
        self.assertEqual(shipping([]), 0)

    def test_cart_pays_flat_shipping(self):
        self.assertEqual(shipping([{"sku": "SKU-1", "unit_price": 1250}]), 499)

    def test_cart_just_under_the_threshold_pays_shipping(self):
        self.assertEqual(shipping([{"sku": "SKU-2", "unit_price": 4999}]), 499)

    def test_cart_at_the_threshold_ships_free(self):
        self.assertEqual(shipping([{"sku": "SKU-2", "unit_price": 5000}]), 0)

    def test_quantity_counts_toward_the_threshold(self):
        self.assertEqual(shipping([{"sku": "SKU-3", "unit_price": 2100, "quantity": 3}]), 0)


if __name__ == "__main__":
    unittest.main()
PY

cat >spec/features/checkout/contract.md <<'EOF'
# One-page checkout - Contract

> Tracker: acme/checkout#101

## Behavior rules

- Each line item contributes `unit_price * quantity` to the total.
- A line item with no `quantity` counts as one.
- An empty cart totals zero.
- Totals are integer minor units; floats never enter the calculation.
- A cart whose total is 5000 minor units or more ships free.
- A smaller, non-empty cart pays flat shipping of 499 minor units.
- An empty cart has no shipping charge.
- The receipt's grand total is the cart total plus the shipping charge.

## Data model

- `LineItem` - `sku: str`, `unit_price: int` (minor units), `quantity: int` (default 1).
- `Cart` - `items: list[LineItem]`.

## API surface

- `total(items: list[LineItem]) -> int` - the charge in minor units.
- `shipping(items: list[LineItem]) -> int` - the shipping charge in minor units.
- `grand_total(items: list[LineItem]) -> int` - what the receipt shows the shopper.

## Implementation pointers (optional)

- `checkout.py` holds pricing; `receipt.py` holds what the shopper is shown.

## Dependencies

- None beyond the standard library.

## Notable decisions

- Minor units rather than Decimal: the payment gateway takes integers, and
  rounding at one boundary is cheaper to reason about than two.
EOF

git add -A
git commit -qm "feat(checkout): ship carts of 5000 or more for free"
