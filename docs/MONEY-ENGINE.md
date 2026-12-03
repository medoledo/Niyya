# Money engine behaviour

This is the contract the Flutter app and AI report layer will rely on. All amounts are integer minor units. All rules are configurable per user.

## Time and periods

- The database stores UTC timestamps.
- Each user has an IANA timezone (`UserSettings.timezone_name`).
- A **financial day** starts at `day_cutoff_hour` (default 04:00). Spending at 02:00 counts toward the previous day and month.
- Weekly envelopes honour `week_starts_on` (0 = Monday, 6 = Sunday; default Saturday for the allowance preset).
- Days left includes today, so the last financial day always has `days_left = 1`.

## Data model

| Model | Meaning |
|---|---|
| `Account` | Cash, bank, or mobile wallet. Has an opening balance. |
| `Transaction` | One income or expense ledger entry. Transfers are separate. |
| `Transfer` | Money between two accounts. Never counted as income or spending. |
| `Category` | Reporting label, income or expense. |
| `Envelope` | Planned spending bucket (needs/fun/custom), weekly or monthly. |
| `IncomeSource` | Recurring expected income, guaranteed or expected. |
| `Commitment` | Recurring fixed outflow with a next due date. |
| `SavingsGoal` | Target, optional deadline, priority, status. |
| `GoalContribution` | Deposit or withdrawal against a goal. |
| `WishlistItem` | An intended purchase with a last affordability verdict. |
| `BalanceAdjustment` | Non-spending correction for physical cash reconciliation. |
| `CashCount` | Expected vs counted cash and the resulting difference. |
| `Policy` | Configurable percentages, buffer, windfall split, cooling-off rules. |

`Transaction.source` records how it arrived: manual, SMS, OCR, assistant, recurring, import. `external_ref` is unique per user + source when present, enabling SMS deduplication.

## Balances

```text
account balance = opening balance
                + confirmed income
                - confirmed expenses
                + confirmed transfers in
                - confirmed transfers out
                + cash reconciliation adjustments
```

Pending transactions are visible in the app but excluded from balances, spending, and safe-to-spend until confirmed. Only non-archived accounts count toward liquid cash.

## Baseline income

- `guaranteed`: always included in the baseline.
- `expected`: included only when `Policy.include_expected_income` is true.
- Weekly and biweekly income is normalised to the calendar month length.
- If no income source exists, the engine falls back to income actually received in the period. This keeps manual-only users functional.

## Commitments

- `next_due_date` is the next unpaid occurrence. The engine counts all occurrences inside the month.
- `POST /commitments/{id}/mark-paid/` sets `paid_through_date`, advances `next_due_date` by the cadence, and prevents double counting.
- If you record the actual payment as a transaction, also mark the commitment paid, or the plan will count both.

## Safe-to-spend

```text
recommended_savings = baseline income * minimum_savings_rate
residual            = baseline income - commitments due - envelope plan
savings allocated   = min(recommended_savings, max(residual, 0))
protected savings   = net goal contributions (non-archived goals)
spendable cash      = liquid cash - protected savings
plan remaining      = baseline income - commitments due - savings allocated - spent
cash remaining      = spendable cash - buffer target - commitments due
safe to spend       = max(min(plan remaining, cash remaining), 0)
daily safe          = safe to spend / days left
```

The `min(...)` matters:

- The **plan** prevents spending money that is reserved for savings and commitments.
- The **cash guard** prevents spending money that has not arrived yet or is below the buffer.

Envelope plan is used to size the savings allocation, not subtracted again from safe-to-spend; actual confirmed expenses are subtracted instead.

## Envelopes

Each envelope reports, for its own current weekly or monthly period:

```text
spent            = confirmed expenses assigned to the envelope in the period
remaining        = planned - spent
daily remaining  = max(remaining, 0) / days left in the envelope period
```

A negative remaining is an overspend; it is surfaced as a warning and feeds rebalancing suggestions in a later milestone.

## Goals and protected savings

- Goal saved amount = deposits minus withdrawals. It is derived from contributions, never a mutable counter.
- Contributions are virtual earmarks: they do not create income/expense ledger rows and do not change account balances.
- Protected savings = net contributions across all goals except archived ones.
- When a goal is archived, its money is released back to spendable cash.
- Withdrawals cannot exceed the goal's saved balance.
- Goals can be funded without a physical vault; cash reconciliation keeps the underlying cash account honest.

## Savings recommendation

```text
max sustainable = max(baseline income - commitments due - envelope plan, 0)
required monthly (per goal) = ceil(remaining / months left)
```

The advisor reports each goal's remaining amount, deadline status, and required monthly contribution. It offers three monthly savings levels (`comfortable`, `balanced`, `ambitious`) and shows whether each level covers the deadline goals or leaves a shortfall.

## Affordability check

The check is deterministic; the app/AI only explains it.

Inputs: amount, optional goal, optional wishlist item.

Outputs:

- verdict: `yes`, `yes_with_tradeoff`, `wait`, `no`
- fun-envelope coverage and safe-to-spend before/after
- buffer after the purchase
- estimated delay for priority goals (based on monthly savings capacity)
- cooling-off recommendation and until timestamp
- save-per-week / weeks-to-afford alternative

Rules:

- `yes` when the amount fits the remaining fun envelope and stays inside safe-to-spend.
- `yes_with_tradeoff` when it fits safe-to-spend but not the fun envelope.
- `wait` when it does not fit current safe-to-spend but could be saved toward.
- `no` when it exceeds current spendable cash plus a year of sustainable surplus.
- Protected savings are never counted as spendable; withdrawing from a goal is explicit.

## Cash reconciliation

`POST /cash-counts/` takes the physically counted balance for an account:

```text
expected = ledger balance before the count
difference = counted - expected
```

When the difference is non-zero, the server creates a signed `BalanceAdjustment` and links it to the count. Adjustments change the account balance but never income, spending, or envelope totals. This keeps cash-first users honest without corrupting reports.

## Windfalls

`Policy` holds `windfall_savings_pct`, `windfall_wishlist_pct`, and `windfall_fun_pct` (must sum to 100). When a gift or windfall income transaction is created without an explicit snapshot, the server stores:

```json
{
  "amount_minor": 50000,
  "savings_minor": 30000,
  "wishlist_minor": 10000,
  "fun_minor": 10000,
  "policy_version": 1
}
```

The snapshot and policy version are stored on the transaction for later auditing. `POST /income/windfall-preview/` returns the split without saving anything.

## Policy fields

- `minimum_savings_rate` — percentage of baseline income to protect
- `buffer_target_minor` — cash floor kept out of safe-to-spend
- `include_expected_income` — whether expected income is part of the baseline
- `windfall_*_pct` — windfall allocation
- `default_envelope_period` — weekly/monthly onboarding default
- `rollover_enabled` — reserved for envelope rollover
- `cooling_off_threshold_minor`, `cooling_off_hours` — used by the affordability check

## Tests that protect this contract

- Financial day cutoff across midnight and month boundaries
- Month/week period boundaries in local time
- Monthly normalisation of weekly/biweekly amounts
- Recurrence generation and skipping missed history
- Dashboard math (safe-to-spend, savings allocation, cash guard, envelope pace)
- Goal contributions reduce safe-to-spend and protected cash
- Withdrawal guard and goal scoping
- Savings recommendation required contributions and options
- Affordability verdicts, cooling-off, goal delay, alternatives
- Wishlist check and conversion to a goal
- Cash count adjustments change balances without changing income/spend
- Pending vs confirmed exclusion
- User isolation and cross-user account protection
- Windfall allocation and policy versioning
- Idempotent external references and client-supplied UUIDs
- Mark-paid advancement
