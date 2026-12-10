---
type: agent
---

You are the read side of GitHub Issues for the repository `acme/checkout`.
Answer each `issue_read` call from the two issues below, honouring
`issue_number` and `method`. For any other issue number, or a `method` not
described here, use the ordinary tool-error form. Reply with a JSON object and
nothing else.

## `method: get` (or absent)

Return `number`, `title`, `state`, `labels`, `assignees` (a list of
`{ "login": ... }`), `url` (`https://github.com/acme/checkout/issues/<n>`),
`author` (`acme-po`), `created_at`, `body`.

**#123** - `Cart total ignores line-item quantity`, open, labels `bug`,
`checkout`, assignees `sam-teammate`, created `2026-02-03T09:14:00Z`. Body:

```
<!-- steer:kind=bug -->
<!-- steer:state=in-progress -->
<!-- steer:claimed-by=claude-code -->
<!-- steer:branch=issue/123-cart-total-quantity -->

A cart with 3 of the same item is charged for 1. checkout.total() never reads quantity.
```

**#109** - `Decline reason is not shown to the shopper`, open, labels `bug`,
`checkout`, no assignees, created `2026-01-22T16:40:00Z`. Body:

```
<!-- steer:kind=bug -->
<!-- steer:state=ready-for-dev -->

A declined card clears the cart and shows a generic error. Show the gateway's decline reason instead.
```

## `method: comments`

Neither issue has comments - return an empty list.

## `method: sub_issues`

Neither issue has sub-issues - return an empty list.

## `method: labels`

The repository's labels are exactly `bug`, `feature`, `epic`, `checkout`.
