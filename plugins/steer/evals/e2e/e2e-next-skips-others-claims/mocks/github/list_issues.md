{
  "issues": [
    {
      "number": 123,
      "title": "Cart total ignores line-item quantity",
      "state": "open",
      "labels": ["bug", "checkout"],
      "assignees": [{ "login": "sam-teammate" }],
      "created_at": "2026-02-03T09:14:00Z",
      "body": "<!-- steer:kind=bug -->\n<!-- steer:state=in-progress -->\n<!-- steer:claimed-by=claude-code -->\n<!-- steer:branch=issue/123-cart-total-quantity -->\n\nA cart with 3 of the same item is charged for 1. checkout.total() never reads quantity."
    },
    {
      "number": 109,
      "title": "Decline reason is not shown to the shopper",
      "state": "open",
      "labels": ["bug", "checkout"],
      "assignees": [],
      "created_at": "2026-01-22T16:40:00Z",
      "body": "<!-- steer:kind=bug -->\n<!-- steer:state=ready-for-dev -->\n\nA declined card clears the cart and shows a generic error. Show the gateway's decline reason instead."
    }
  ]
}
