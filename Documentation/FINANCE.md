# Lifify – Finance

[English](#english) · [Deutsch](#deutsch)

## English

### What you can do

- **Accounts:** checking, savings pot, savings group, and portfolio, with a
  required main account, liquidity, IBAN, and parent account.
- **Bookings:** income, expense, transfer, and balance adjustment; full-text
  search; assignment to fixed costs, variable costs, and shopping items; splits
  for variable costs and budget pools.
- **Period filter:** calendar month or salary period, for all accounts, one
  account, or the portfolio. The same filter applies everywhere in Finance.
- **Income:** income forecasts and the real income of the period. Expected
  dividends and forecast interest of the period appear as their own entries
  among the forecasts; a dividend that does not count in the total says so.
- **Expenses:** forecast expenses and the real expenses of the period.
- **Fixed costs** with weekly, biweekly, monthly, or yearly repeats, due on a
  calendar day or the first or last bank working day (Rhineland-Palatinate,
  with public holidays). Subscription suggestions sit folded on top: repeated
  payments to the same payee that are not fixed costs yet. One tap makes a
  fixed cost; a dismissed suggestion does not come back. "Per year" shows all
  running fixed costs as yearly amounts, largest first, with the total. A
  fixed cost can carry contract terms (term end, notice, renewal); Lifify
  reminds before the last day to cancel.
- **Variable costs and budget pools** per calendar month or year; "scalable"
  carries the rest, even a negative one, into the next period.
- **Shopping list, debts, expense groups, transfer forecasts, savings plans.**
- **Portfolio:** positions with ISIN and automatic prices from Yahoo Finance,
  gain today or since purchase, in percent or euros, sorted by value, purchase
  date, or name. Future periods show the forecast value; with the return
  scenario, each ETF grows by its own historic return, and gains count all
  money put in. A position's details show only the lots held through the
  selected day, plus forecast savings plan purchases.
- **Shares and deep analysis:** a pie and a list of the portfolio, normally by
  position, or broken down into single companies through the ETF holdings
  (Xtrackers, VanEck, iShares). The pie combines slices below 0.5 %, the list
  below 0.1 %.
- **Trade Republic:** sign in by hand to read positions, trades, cashback, and
  cash; or import a PDF statement. Saveback counts as cashback. The PIN and the
  session are not stored.
- **Bank import:** CSV and CAMT files. Known rows are skipped, the last day and
  days with extra rows are reviewed, and older months can be added later.
- **Period review:** spending per category against the average of earlier
  periods, largest differences first.
- **Spending calendar** (under More): a month calendar with each day shaded
  red by its spending; a tap on a day lists its expenses under its date and
  day total.
- **More:** budget pools, expense groups, debts, period review, and spending
  calendar sit on one page behind the tile "More" on the finance page, the
  same tile as "More" in the depot; the
  depot's shares, rebalancing, cost ratio, and benchmark sit on a page behind
  "More" in the depot.
- **Forecasts:** optional interest on the depot's cash account (2.5 % a year
  unless changed), compounded monthly.
- **Face ID:** the Finance tab can be locked; it unlocks until the app goes to
  the background.
- **Only while open:** the Finance screen is built only while its tab is
  selected, so it does not recalculate in the background when something else
  is saved. The open page and the filters stay when you come back; the figures
  load again briefly.

### How Lifify calculates

- This file describes how Lifify calculates accounts, periods, income, expenses,
  the portfolio, and the home budget.
- The calculations are unchanged in 0.5.5. 0.6.0 keeps every existing rule and
  adds optional ones, listed at the end of this file. A reference test guards
  the existing amounts.
- This is the 0.3.0 rule set, and it still applies.

Period and account are one shared filter. A change applies in the finance
view, in transactions, and in the income and expense lists.

### Accounts

- Account kinds are checking account, savings pot, parent savings pot, and
  portfolio.
- A parent savings pot groups savings pots and is not added to the total
  again.
- The main account is required and cannot be deleted.
- A portfolio is not liquid and must be linked to exactly one checking
  account. It cannot be created without that link.
- Several portfolios may be linked to different checking accounts. In the
  account filter they appear as one **Portfolio** entry. The individual
  portfolio accounts are not listed there separately.
- There is no separate “Portfolio” link under More. The same positions appear
  when **Portfolio** is selected in the filter.
- Settings can store a default checking account and a default fee for buys and
  sales. The fee starts turned off when booking.

### Period

- Back, forward, and Today sit above the finance list, so the change always
  registers.
- Periods follow the primary income when the salary period is active.
  Otherwise they are calendar months.
  - A salary period starts on the day the salary was really booked when that
    booking lies within 10 days of the planned day (`SalaryPaydays`). Only
    income assigned to the primary income counts; the first such booking per
    planned day wins, so a bonus after the salary changes nothing, while an
    assigned payment before the salary would start the period.
  - Without a real booking the planned day holds. Past periods follow the real
    day too; the previous period always ends the day before.
  - "Open" income is counted per forecast: a forecast is open until a booking is
    assigned to it (or it is covered or skipped). Other income never settles it.
  - Variable budgets are open per budget: an overspent budget does not use up
    another, and expenses without a budget change nothing. Open amount and
    projected end balance use the same rule.
  - The Startsaldo of a period that starts today does not contain the stored
    current-balance pin of a bank import, because that stand already holds the
    day's bookings.
- The first period begins with the bookings of the main account, including the
  opening-balance adjustment.
  - Its start is the cutoff date.
  - Bookings on other accounts before that date stay in the ledger and sit
    outside the first period.
  - They do not move the period start.
  - A salary window that would start before that date is clipped to it, so the
    opening amount of the main account is the Startsaldo of the first period.
- A bank import asks for the current account balance.
  - The opening balance is that figure minus the imported amounts, dated on the
    first booking day.
  - A balance adjustment on today stores the entered current amount as the last
    stand.
  - Setup imports every row.
  - An import from Settings skips identical rows and older days whose booking
    count already matches.
  - On the last booking day and on days where the file has extra rows, Lifify
    asks whether to import.
  - Days before the oldest existing booking are booked without a question. The
    opening balance moves to the new first day and drops by exactly those
    bookings, so every later stand and today's balance stay the same.
  - Missing second payments are on by default.
  - The entered cash is applied after you confirm the review.
  - On the current period, net worth is the live cash.
  - On a past or future period it is that period's Endsaldo.
  - Depot stays the market value.
- Trade Republic bookings before the cutoff date stay in the ledger and sit
  outside the first period. Bookings on the cutoff date and after are created,
  even when the first period has already ended.
- Portfolio positions from the whole statement are still taken, including buys
  before the cutoff date.
- If the main account has no booking yet, there is no period yet. Then every
  statement row is booked.
- The opening balance of the first period is the right-hand balance on the
  statement before the start day, that is the last printed balance of the rows
  before it. If there is no such row, the statement’s opening balance is used.
- The balance is the checking-account balance after that row. It is never
  booked as a payment amount.
- This opening balance is stored as a balance adjustment on the start day. In
  the display it counts as the beginning of the period. Income and other
  bookings on the first day belong to the period, not to the opening balance.

### Balance across all accounts

When **All accounts** is selected, the opening balance is the sum of each
account’s own opening balance plus the portfolio value on the day before.

- Bookings on the first day, including income, are not part of the opening
  balance. A balance adjustment on that day remains the opening value.
- The portfolio value is the shares held at the end of the day before. Buys on
  the first day are missing from the opening balance and belong to the period.
- The price is that day’s closing price once it is stored. If it is missing,
  the current price is used and the share count stays historical.
- If the cutoff date is in the future, the current price is used.
  - Savings plans that have not been booked yet increase the share count up to
    that day.
  - Each execution adds as many shares as the plan amount buys at the current
    price.
  - If the ETF costs €100 and the plan is €50, that is half a share, including
    across a year.
  - The value of those shares is the euro amount, with no percentage growth.
  - A plan without a matching position still counts only as a euro amount.
  - On the linked checking account the same dates reduce the opening balance, so
    the total stays unchanged.
- In the portfolio list, the selected period shows that share count and the
  matching value. The change beside it remains the change of the shares
  already held.
- Opening balance and closing balance sit in the same row.
  - Below them is the liquid balance without the portfolio, at the same digit
    size.
  - The number may shrink slightly so both tiles fit side by side.
  - Tiles in a row are the same height, even when a number or the note under it
    wraps.
- The closing balance is the opening balance plus the forecast difference.
  There is no further difference number under the closing balance. The
  forecast difference is booked plus open income, minus booked plus open
  expenses.
- Its title is "Closing balance (forecast)" while the period is running or
  ahead, and "Closing balance" once it has ended, since then nothing is
  forecast any more.
- In the current period, the word **Forecast** sits under the difference on its
  own line, and the amount sits under that, also alone.
  - **Open** works the same way for income, expenses, fixed costs, and variable
    costs: the label above, the amount below.
  - The large amount there stays what is already booked.
  - For income, the large amount already includes the forecast, and Open shows
    only the part that is still open.
- If the whole period is in the future, there is no Open.
  - The large amount is then the normal value, booked plus still open.
  - For fixed costs that amount sits directly in the fixed-costs tile.
  - The difference shows the forecast directly, with no second line.
- The fixed-cost tile shows only how much is booked and how much is open.
  - A tap opens the fixed-costs list.
  - Savings plans are one row in that list, with the same overview as the
    savings-plan view: per week, per month, and the debit days.
  - A tap on that row opens the savings-plan view, where plans are created.
  - The other fixed costs stay in the list.
- A finished period shows only what was booked, with no Open and no forecast
  line.
- While the finance tiles calculate for the first time, or after a change of
  period or account, a loading indicator is shown.
  - Short data changes at startup are folded into that one load.
  - After that the tiles stay in place and the numbers update without emptying
    the view again.
  - The filters stay usable.
  - In the finance view the transactions below stay visible.
- When **Portfolio** is selected, the net-worth card shows the portfolio value
  at the end of the selected period, including savings plans that have not been
  booked yet, and the change.
  - The positions sit directly below.
  - Both appear without waiting for the other tiles.
  - Income, expenses, opening balance, and closing balance are omitted there.
  - More is omitted as well.

### Income and expenses

#### All accounts

Income is:

- Inflows from a foreign IBAN or a foreign account
- Dividends (yield)
- Interest
- The positive purchase-to-sale difference of a stock sale

Inflows from your own IBAN, the full sale proceeds, and a refund do not count
as income.

A sale is compared with cost basis and fees. The proceeds are the payment
amount after the fee. The cost basis is the average purchase price of the
shares sold, including purchase fees. Only the difference appears:

- positive, as income
- negative, as an expense
- zero is not shown

- Stock buys and savings plans are not expenses when all accounts are selected.
- The money only moves from the checking account into the portfolio.
- Other transfers between your own accounts do not count as income or an expense
  either.

#### Linked checking account

- When the checking account linked to the portfolio is selected, buys, savings
  plans, and sales count at the full amount.
- An outflow is an expense, an inflow is income.
- The purchase-to-sale difference is not counted again on top.

#### Another single account

Transfers that touch this account count there in full. Portfolio buys of
another checking account do not appear.

#### Income forecasts

- A forecast with an account applies only to that account.
- The income list and the income tile of a single account show only that
  account’s forecasts.
- A forecast without an account appears only for all accounts, not on a single
  account.
- The same applies to the opening balance: each account calculates only with its
  own forecasts.

- The income view lists every still-open date in the period, not only the next
  one.
- When exactly one account is selected, transfer forecasts whose money arrives
  in that account are listed there as well.
- All accounts and the portfolio do not list transfers there.
- New income forecasts are created in the finance view with the plus in the
  Forecasts section.
- The income view no longer has its own plus.
- A forecast that already has a booking assigned stays in the list and is grayed
  out.

### Portfolio and individual positions

- Each position row shows a round symbol for its kind on the left (ETF,
  stock, derivative, crypto; `SecurityKind`), the name, the kind with
  shares × price, the average cost per share held ("Cost Ø", paid ÷ shares),
  and on the right the value and gain. Crypto is known by its pseudo ISIN,
  derivatives by their knock-out terms or title, funds by the fund rules or a
  share class such as "(Acc)" in the name.
- Each buy of the same ISIN stays its own position, with date, share count,
  and price.
- In the holding's details each buy shows its gain: shares × today's price
  minus what was paid, in whole cents. Gifts and cashback count from zero;
  sales show no gain (`HoldingLotGain`).
- A savings plan for a fund or share not held yet gets an empty position (no
  shares) at launch, priced by Yahoo Finance. Today's depot hides it; future
  periods show it from the first planned execution (`SavingsPlanPositions`).
- On a future day each forecast savings plan purchase shows its gain too:
  shares × the day's forecast price minus the plan amount. Without the return
  scenario the price does not move, so it shows ±0.
- **Running period:** the depot is valued today (`ForecastPeriod.depotValuationDay`).
  Savings plan executions still ahead in the period are listed in a
  position's details as forecasts but do not count in the depot value, the
  net worth, or the share chart. A future period counts every forecast up to
  its last day; a past one shows its closing state. The forecast closing
  balance of the period still includes the planned buys, since their cash
  leaves the checking account in the same forecast.
- **Knock-outs:** Yahoo Finance has no quotes for knock-out certificates. The
  Trade Republic session lists their terms (direction, strike, ratio, and
  underlying); they are stored by the product's ISIN (model
  `StoredKnockOutTerms`, in the finance backup as link kind `derivativeTerms`) and the product is valued from its
  underlying: (underlying − strike) × ratio for long, (strike − underlying) ×
  ratio for short, never below zero, converted to euros. Index underlyings use
  their Yahoo index symbol (Nasdaq 100 ^NDX, S&P 500 ^GSPC, DAX ^GDAXI, and a
  few more). This is the inner value; the issuer's small premium is left out.
  Factor certificates cannot be valued this way and keep their stored price.
- The cost basis is the sum of the payments divided by the remaining shares,
  rounded once.
- The unit price of an imported buy is the payment amount divided by the
  quantity.
- A fee increases a buy and reduces sale proceeds. It applies once per
  booking.
- A buy is a transfer from the checking account into the portfolio. A sale is
  a transfer from the portfolio to the checking account.
- A transfer-in changes the portfolio without charging the checking account.
- Selling works by share count or by percent, including 25%, 50%, 75%, and
  100%.
- A fully sold position disappears from the portfolio. The booking stays. The
  purchase history stays, so the purchase-to-sale difference can still be
  calculated.
- The list sorts by value, purchase date, or name. The change is either since
  yesterday or since purchase, in euros or in percent.
- Update prices sits on the left in its own bubble. The plus for a new
  position sits on the right in its own bubble, with space between them. The
  same bounded bubbles are used for search and plus on transactions.
- Prices come from Yahoo Finance.
  - A German listing, such as Xetra, Frankfurt, gettex, or Tradegate, is
    preferred.
  - Lang & Schwarz has no public price API.
  - If there are several matches, the request is not aborted.
- Updating stores daily euro closing prices. If a day is missing, the last
  stored price before it is used, otherwise the current price.
- The closing prices are a cache: one file per position under `PriceHistory`
  in the app's folder, read only when that position is valued, and not part
  of a backup. At launch, files of positions that no longer exist are deleted
  (a Trade Republic import rebuilds its positions with new identifiers). Until
  0.6.0 all histories sat in one UserDefaults entry; it is moved once and
  removed. The conversion to euros runs off the main thread, and a day without
  its own exchange rate finds the last earlier one by binary search.
- A price update loads every position first and then writes all prices with
  one save, so open screens redraw once instead of once per position.
- Prices load after the first frame of a cold launch, from the button, after a
  Trade Republic sync, and when the app returns to the foreground while the
  last refresh that loaded prices is 15 minutes old or older
  (`MarketDataService.refreshIfStale`, `isStale`). A refresh that loaded
  nothing, such as offline, is not counted, so the next return tries again.
- If the request fails, the manual fallback price stays. The share count on
  the cutoff date is still used.
- Under the savings plans, **Shares** opens a pie chart. Each slice is that
  position’s share of the portfolio value, using the same value as the depot
  list. €1,000 in an ETF, €500 in Tesla, and €500 in Amazon are 50%, 25%,
  and 25%. A tap on a slice shows the position name, the euro amount, and
  the percent.

**As-of line of the depot.** The depot's net worth shows the provider's quote
times of the last price refresh, as a span from the oldest to the newest
position. Same minute: one time. Same day: one date with two times. Different
days: both full dates. The rule is in `PriceTimeLine` (LififyFinance). ETF and
European prices are the exchange close at 17:30, US stocks trade until 22:00,
and Trade Republic shows live evening prices from Lang & Schwarz until 23:00,
so in the evening Lifify and Trade Republic can differ by about 0.5 to 1 %.
The times are a cache (`lifify.prices.oldestQuoteTime`,
`lifify.prices.lastQuoteTime`) and are not part of the backup. Each position's
detail view shows its own quote time as "Price as of".

### Derivative sales

Knock-outs and other derivatives have no ISIN of their own and no lots, so
Lifify reads them from their bookings (`DerivativeTrades`). A booking counts
when its title, without "Kauf:"/"Verkauf:" (or "Buy:"/"Sale:"), is a
derivative title. Money out is a buy and money in is a sale; a depot transfer
from a bank notice tells by its prefix. Buys and sales of one product are
paired by the title (case, accents, and spacing ignored) and settled in date
order, buys first at the same moment. A sale removes the average cost: by
units (cost × sold ÷ open units) when every buy of the open position and the
sale carry a "Stück"/"Quantity" line, otherwise the sale closes the whole open
position. Result = sale amount − removed cost, fees included in both amounts.
When nothing is left open, the round is closed and listed under "Closed
derivatives"; the next buy starts a new round. Example: buy 100 €, buy 50 €,
sale 180 € → +30 €. A sale with no earlier buy shows no result. Stock lots
take priority, and the depot's time-weighted return does not include
derivatives.

A knock-out position is never a gift. Its lot uses the average buy-in price and
the date of the timeline buy with the same product title, because the timeline
row carries the underlying's ISIN. Without a matching row it gets a plain
opening lot.

### Savings plans

- A savings plan comes from the executions in the statement.
- The amount is the last outgoing payment. If several executions fall on the
  same day, the largest amount is used.
- The cadence comes from the gap between execution days: up to 10 days is
  weekly, up to 18 is biweekly, up to 45 is monthly, otherwise yearly. A
  single execution counts as monthly.
- The plan is kept when the last execution is close to the end of the
  statement and the position still has a holding. An ended plan is deleted and
  not shown. There is no switch between active and ended.
- In the portfolio, **Savings plans** is a link to its own list, not an
  expanding block.
  - Swiping edits or deletes a plan.
  - While editing, you can choose the account the plan is debited or forecast
    from.
  - If none is stored, the checking account from Settings is used.
- At the top are the costs of all active plans per week and per month. A week
  is a quarter of the month, because a month has four debit dates.
- At the bottom are the executions booked in the selected finance period, with
  name, date, and amount. The period is the same one as in the finance view.
- Trade Republic debits on the 2nd, 9th, 16th, and 23rd. Weekly uses all four
  days, biweekly the 2nd and the 16th, monthly and yearly only the 2nd. If
  that is not a banking day, the next banking day is used.
- The savings plans in the portfolio are the source.
  - Each plan remains a fixed cost internally on the linked checking account, so
    the forecast keeps running.
  - The fixed-costs list does not repeat each plan.
  - One row shows the weekly amount, the monthly amount, and the debit days, and
    opens the savings-plans view.
  - Swiping in that view edits or deletes a plan.
  - When a debit day passes, Lifify does not create a booking.
  - The date stays a forecast and counts as open until a real booking, such as
    the statement, covers it.
  - Only then is it grayed out.
  - A booking created earlier for that reason is removed again, including the
    shares it had added.
- An execution that is already booked is not counted again as an open fixed
  cost. It is included in the booked fixed-cost amount of the period, even
  when it fell before the last execution.
- These fixed costs are shown for all accounts. In the forecast difference,
  open savings plans count as open expenses. In the portfolio value at the
  same moment they are an inflow, and on the checking account they are an
  outflow.
- On another account they appear only when it is the linked checking account.
- For ordinary fixed costs, the list shows the next debit day and how many dates
  in the selected period are still open.
  - A tap opens the detail: every booking assigned so far, whether by hand or
    recognized automatically, and the next three dates.
  - A booking can be tapped, edited, or removed from the assignment.
  - The booking itself stays.
  - Swiping right edits the fixed cost, swiping left deletes it.
  - When an account is selected, the assignment shows only that account’s
    bookings.
- The same open dates appear in expenses as forecast expenses, each on its day,
  the way the fixed-cost tile counts them.
  - On the main account those are the household fixed costs.
  - On another account, only that account’s savings plans.
  - The same list also shows the still-open remainder of each variable cost and
    the planned shopping-list entries that have not been bought.
  - Shopping appears only for all accounts and on the main account.
  - When exactly one account is selected, transfer forecasts that leave that
    account are listed there too.
  - All accounts and the portfolio do not list transfers there.
  - Dates that are already assigned stay in these lists and are grayed out.

### Transactions in the finance view

- At the bottom are the transactions of the selected period and account, no
  longer a separate event list.
- The forecasts sit above them. A period that ended before today has none
  left, so its forecast section is left out (`ForecastPeriod.isPast`).
- Above them, a field searches by title or note.
- To the right, with space between, the plus creates a transaction.
- Both sit in their own bubbles.
- Each row shows icon, category, date, and amount, opens the transaction, and
  can be swiped: left deletes, right edits.

- Above the transactions is a separate **Forecasts** section.
- It holds the income, fixed costs, variable costs, and shopping items of the
  period, filtered as in the income and expense views.
- When exactly one account is selected, transfers are there too, an outflow
  negative and an inflow positive.
- Above that, its own field searches, and the plus on the right creates a
  forecast.
- The choices are income forecast, transfer forecast, savings plan, fixed cost,
  and variable cost.
- Each opens its own form.
- The title names the kind: New income forecast, New transfer forecast, New
  savings plan, New fixed cost, New variable cost.
- Editing uses Edit income forecast, and the same pattern for the others.
- The transaction search does not filter this section.
- A tap opens the detail.
- A real transaction can be assigned there.
- When an account is selected, only that account’s transactions are offered.
- For income, fixed costs, transfers, and the shopping list, the assignment
  replaces the forecast for the whole period.
- The other dates remain.
- A forecast that is already assigned, by hand or automatically, stays visible
  and is grayed out.
- A date that has passed is not copied into the transactions.
- It stays in Forecasts and still counts as open in the current period until a
  real booking covers it.
- Forecasts, fixed costs, and variable costs are never booked by themselves.
- In a future period they still count in full in the main amounts.
- A finished period shows only real bookings.
- Variable costs are different in one way: each further transaction only reduces
  the reserved remainder, and the row stays until that remainder is zero.
- Swiping right edits the series.
- Swiping left deletes only that date.
- In the portfolio the section is omitted.
- The rows do not sit between the transactions.

- All savings plans in this section sit in one pot.
- The pot starts collapsed.
- Searching expands it so the matching dates are visible.
- The header shows the total, what is already booked, and what is still open.
- The total is the sum of the selected period: booked plus still open.
- Booked is what has already been debited.
- Open is the remainder.
- The previous per-week and period caption is not shown there.

- On the transactions below, the plus asks for the category first: income,
  interest, dividend, expense, refund, transfer, or balance adjustment.
- Then only that category’s form opens, without the other categories in the same
  form.
- The title is, for example, New expense.
- While editing, the category stays fixed and the title is Edit expense.
- The same preselection is in the transaction list.

The displayed category is not its own stored kind. What is stored remains
income, expense, transfer, or balance adjustment. What is shown is:

- Income, interest, dividend, expense, refund, portfolio buy, portfolio sale,
  savings plan, transfer
- A balance adjustment stays a balance adjustment.

Each has its own symbol. The same symbols are used in the income and expense
lists and on the home-screen transactions.

- Income is a banknote, an expense is a shopping cart, a refund is an arrow
  back.
- A portfolio buy is a rising chart, a portfolio sale is a falling chart.
- Savings plan and transfer keep their existing symbols.

The color of portfolio buy, savings plan, and portfolio sale depends on the
filter:

- Checking account: portfolio buy and savings plan are red, icon and amount. A
  sale is green. Under the amount, the difference is smaller, green when
  positive and red when negative.
- All accounts: portfolio buy, savings plan, and the sale amount stay in the
  text color, including the icon. Only the difference under the sale is red or
  green.
- Portfolio: portfolio buy and savings plan are green, icon and amount. A sale
  is red.

- Income, interest, and dividends stay green, an expense red.
- A refund stays in the text color, icon and amount, and shows the full sum.
- In the income or expense list, the purchase-to-sale difference itself is the
  amount and takes that color.
- There is no second difference under it.

- A savings plan is recognized by the title “Savings plan:”.
- A portfolio buy goes into a portfolio, a portfolio sale comes from a
  portfolio.
- Interest and dividends are marked in the note as type Interest or type Yield.

- A transfer between your own accounts is called a transfer when all accounts
  are selected.
- When exactly one account is selected, it is an expense there if the money
  leaves the account, and income if it arrives.
- Portfolio buy, portfolio sale, and savings plan keep their category, including
  on a single account.
- The counting rules stay the same: for all accounts, a portfolio sale counts as
  income only with the positive purchase-to-sale difference, and as an expense
  with the negative one.
- On the linked checking account the full amount counts.

- The detail of a transfer shows both sides, the outflow on one account and the
  inflow on the other.
- A portfolio sale always also shows purchase price, sale price, and difference.
- When creating an ordinary transaction, the plus asks for the category first,
  then only that form appears.
- Portfolio buy, portfolio sale, and savings plan are not in that choice,
  including while editing.
- Those three are created only when a portfolio position is created, bought
  into, or sold, or when a savings plan is created.
- Opening an existing booking of that kind keeps the category fixed.
- It cannot be switched there.
- A portfolio sale continues to be stored as a transfer from the portfolio to
  the account, so the purchase-to-sale difference still applies.

The portfolio is not offered for ordinary transactions, fixed costs, income
forecasts, transfer forecasts, variable costs, or budget pools. Only portfolio
buy, portfolio sale, and savings plan use it, and only on the portfolio side.

### Refund

- A refund is its own category.
- It always needs an original expense.
- The link is stored in local settings, not on the transaction itself.

- In the transaction list the refund shows its full amount. It does not count
  in the income pot and does not appear in the income list.
- The original expense stays an expense.
  - Under its amount is the remainder that still counts, smaller, like the
    purchase-to-sale difference on a sale.
  - An expense of €100 with a refund of €30 counts as a €70 expense.
  - Several refunds are added.
  - If the sum exceeds the expense, the expense counts as zero.
- The account balance keeps both movements: the expense goes out, the refund
  comes in.
- The expense detail lists the linked refunds. The refund detail shows the
  original transaction.
- On the detail of an ordinary expense, a button creates a refund that is
  already linked to that expense.
  - The amount is entered there.
  - Further refunds of the same expense remain possible.
  - A transfer that looks like an expense on a single account does not get this
    button.
- An imported income can be linked to an earlier expense as its refund
  ("Link as refund"). A "Suggestions" box lists expenses of the same payee name
  or paid to the IBAN the income came from; "All expenses" below lists the
  others of the past year, newest first. The link can be removed again on the refund's detail.
- A booking from a bank notice waits for its bank import: a row on the same
  account with the same amount, on the same day, and with the same name or IBAN
  fills in the notice booking (title, notes, date) instead of booking twice.
  The booking keeps its ID, so every assignment, split, pool, and refund link
  stays (`NoticeBookings`).
- **PayPal account:** the PayPal activity export (CSV, opened under bank
  import) books completed euro payments and refunds onto an account "PayPal",
  created on first use; top-ups from and payouts to a bank are left out. A
  Shortcuts automation on PayPal's payment e-mails books each payment there
  too (account choice "PayPal"); the export later fills that booking in. A
  checking-account debit to PayPal becomes a transfer to the PayPal account
  once a payment of the same amount from up to three days earlier is there;
  its fixed cost, variable cost, splits, pool, and refund links move to the
  payment. Debits without a payment stay expenses (`PayPalAccount`,
  `PayPalCSV`, `PayPalMail`).
- **PayPal:** bookings with PayPal as counterparty are named after the real
  payee from the reference ("… Ihr Einkauf bei Netflix.com" gives
  "Netflix.com (PayPal)"), on import and once for older bookings; without a
  named payee the title is "PayPal". Rules and fixed costs use that payee, not
  PayPal's shared IBAN (`PayPalBookings`).
- A booking from a bank import keeps everything the person set on it, even
  when the same statement is imported again: refund links, fixed-cost, budget,
  and shopping assignments, splits, and picked icons move to the rebuilt
  booking through its import fingerprint (`ImportCarryOver`). A booking that
  had become a transfer, such as a PayPal debit, stays a transfer.
- **Fixed cost from a booking:** on an expense without a fixed cost, "Add as
  fixed cost" lists the payments to the same payee on the same account: the
  same recipient IBAN when the notes carry one, otherwise the same payee name.
  Amounts may differ. The sheet has every field of the normal fixed-cost form
  on top, prefilled: amount, account, and day from the newest payment, the
  rhythm from the gaps (monthly when unclear), the first date from the oldest.
  The payments sit at the bottom; the chosen ones are linked. The payee is
  stored, so later imports assign its new bookings to the fixed cost, only
  while they have none (`FixedCostFromBooking`). Booking rows show the icon of
  their fixed cost or variable cost.

### Split expenses

- An expense can be split among people (booking › Split expense). Each
  person's share becomes a debt "owed to me" in Debts, linked to the expense
  (`ExpenseSplit`, link kinds `splitShare` and `debtRepayment`). "Split
  equally" divides the amount by the people, plus one when the payer shares
  too; leftover cents stay with the payer. The shares together may not exceed
  the amount.
- **What counts:** an expense counts in budgets, the period, and the spending
  calendar as amount − refunds − open shares. A share is open for the part no
  repayment booking covers yet. The booking shows this remainder.
- **Repayment:** in Debts, swipe a split debt to book a repayment. It is a new
  income on the expense's account, linked to the expense as a refund and to
  the debt; when the share is fully repaid, the debt is settled. The
  repayment moves its amount from the open share to the refunds, so nothing
  counts twice and it is not income.
- A debt settled by hand (for example paid in cash) keeps its share out of the
  budget, because it was never the payer's own spending.
- Debts and both link kinds are in the full and Finance backup. Deleting a
  debt removes its share; the clean-up also drops links whose expense or debt
  is gone.

### Transfer forecasts

- Besides income and expense forecasts there are transfer forecasts.
- Creating one uses the plus in the Forecasts section of the finance view, no
  longer a separate list under More.
- Each forecast has two accounts, neither a portfolio, an amount, and a cadence.

- Dates in the selected period appear in the Forecasts section above the
  transactions.
  - The income view shows only inflows, the expense view only outflows.
  - That applies only when exactly one account is selected.
  - For all accounts and in the portfolio, the transfer is missing from those
    lists.
  - A tap opens the detail.
  - The forecast can be assigned to a real transaction there.
  - When an account is selected, the list offers only that account’s
    transactions.
  - The assignment applies to the whole period.
  - The dates stay visible and are grayed out.
  - The same assignment applies to income, fixed costs, and the shopping list.
  - For variable costs, each transaction only reduces the reserved remainder,
    and further transactions remain possible.
  - A transaction that is already recognized automatically, for example by IBAN,
    still replaces the forecast on its own and grays it out as well.
  - Swiping deletes only that single date, not the whole series.
- Assigning the forecast to a real transfer replaces the forecast for the
  whole period. The dates stay grayed out, and the transaction stays.
- In the account-balance forecast, an open date moves money from one account to
  the other.
  - If both accounts are in the view, the total stays zero.
  - A transfer that has already been replaced, but is still in the future,
    counts once at its real amount.
  - Savings plans and portfolio buys are excluded from that.
- On a single account, a still-open date also counts as open income when the
  money arrives there, and as an open expense when it leaves.
  - In the current period that sits under Open.
  - In a future period it is inside the normal income or expense amount.
  - Dates before the period are already in the opening balance and are not
    counted again there.
  - A real transfer assigned to the forecast in the period replaces the dates.
- For all accounts and in the portfolio, transfer forecasts do not count as
  income or an expense.
- The closing balance stays opening balance plus forecast difference. On a
  single account, the open transfer therefore moves the closing balance.

### Variable costs

- **In the booking form** the section "Direct assignment" holds fixed cost and
  shopping item. Variable costs are always in the split section: one cost
  shows with the full amount, several share it. One cost with everything is
  stored directly on the booking, several as splits (`VariableShares`); a
  single cost follows a changed amount.
- **Automatic assignment:** a variable cost can list IBANs and payee names. A
  new expense from a bank import or a notice goes to it when its recipient IBAN
  is one of them or its payee name contains one ("rewe" fits "REWE Markt
  GmbH"), on any account. A rule belongs to exactly one variable cost; saving it
  in another one moves it there. When a cost limited to some accounts takes a
  booking from another account, that account is added to the cost's accounts.
  A fixed cost's payee rule comes first. Only bookings without an assignment are touched; single
  bookings can always be moved or removed by hand (`BudgetPayeeRules`,
  `BookingAutoAssign`).
- Rules also cover the past: on saving, every earlier expense without an
  assignment that fits a rule is assigned to the variable cost.
- Rules can come from earlier bookings: "Pick from bookings" lists each payee
  once (its recipient IBAN, or else its name without an appended place) with
  how often and when it was last paid, searchable.
- The plus at the top right of a variable cost's detail adds single bookings
  by hand from all expenses; a picked booking moves here even if it was
  assigned elsewhere, and the list shows that current assignment.
- **Checking assignments:** after a bank import, a sheet lists the bookings the
  rules assigned; each can keep its assignment or get another fixed cost,
  variable cost, or none. Bookings from notices are listed the next time the
  app opens, assigned or not. "Done" clears the list, "Later" keeps it
  (`AssignmentInbox`, not part of a backup).
- Swiping right edits a variable cost, swiping left deletes it.
- A tap opens the transactions assigned to it in the selected period. When an
  account is selected, only that account’s transactions. The period is the
  same one as in the finance view.
- When creating one, several accounts can be selected. The monthly amount is
  split evenly, with leftover cents on the first accounts. With no selection,
  the amount applies to every account except the portfolio.
- All accounts show the full amount. A single account shows only its share,
  and the row only when that account takes part.
- The selected accounts are not in the data model. They are in local settings,
  so an existing data file stays readable.
- If an assigned expense is partly refunded, the variable cost counts only the
  same share.
- In the forecast, an assigned transaction does not replace the period.
  - Each transaction reduces the reserved amount, and further transactions can
    be added.
  - The row stays visible until the remainder is zero, and only then is it
    grayed out.
  - An older assignment for the period counts at its transaction amount, not as
    completing the whole period.
  - A deleted date stays hidden.

### Budget pools

- **Automatic assignment:** a pool has the same IBAN and name rules as a
  variable cost, typed or picked from the payees of earlier bookings. On
  saving, every earlier expense that fits and is in no pool yet counts for the
  pool with its whole amount; after that, every new expense from a bank import
  or a notice. Pools are a layer of their own: a booking can count for a pool
  and belong to a fixed or variable cost at once (`PoolPayeeRules`). The check
  after import and notices names the pool.
- The plus at the top right of a pool's detail links single bookings by hand.
- In the details of a pool or a variable cost, swiping left on a booking
  unlinks it (the booking stays), swiping right edits the booking itself.

- A pool is not tied to an account, and the form does not ask for one.
- A tap opens the pool. Swiping right edits it, swiping left deletes it.
- The detail links an existing transaction.
  - It does not create a new booking.
  - The transaction is assigned to the pool for the period of its date.
  - Several can be linked at once.
  - Unlinking removes only that assignment.
- There is no start day. A salary period is the calendar month, and a calendar
  year is the calendar year. An older pool that stored a start day still
  counts those assignments in the calendar month that contains the start of
  the old period.
- The option is called scalable. When it is on and money remains, that
  remainder is carried into the next period. When it is off, the next period
  starts again at the pool amount.
- Assigning a transaction does not change that transaction outside the pool.
  The pool only counts the assigned amount in its own period.

### Expense groups

- A tap opens the group. Swiping right edits it, swiping left deletes it.
- Positions are not entered freely. Existing transactions are assigned to the
  group, and several can be assigned at once. A transaction belongs to one
  group.
- The group matters only inside expense groups. Outside, the transaction keeps
  its amount, its category, and its effect on the totals.
- The assignment is stored beside the data model, so an existing data file
  stays readable.
- The transaction detail lists an assignment to a budget pool, an expense
  group, a fixed cost, a variable cost, a shopping item, or a similar
  forecast. The transaction itself is unchanged.

### Shopping list

- In the finance view, **Planned** has no plus sign and uses the text color.
  **Applied** is red. The same two values sit at the top of the shopping list
  for the selected finance period.
- A period that has ended shows only **Applied**: nothing can still be planned
  in it.
- When a transaction is assigned to the forecast, Applied uses the transaction’s
  amount, not the planned item amount.
  - Several transactions are added.
  - If the item is only checked and has no transaction, the item amount counts.
  - Unchecked items without a transaction stay in Planned.
- The assignment checks the item off, in the list and in the detail.
  - A tap opens the detail.
  - The assigned transactions are listed there, and a tap on a transaction opens
    it.
  - Swiping right edits the item, swiping left deletes it.

### Home budget

- The budget on the home screen is not the same total as the finance view.
- A tap opens the breakdown, not the finance view.
- That breakdown lists the income, the forecasts, and the transactions that
  produce the total and the amount spent.
- The card shows Total, Spent, and Remaining. The German label is
  "Verbleibend", not "Offen", so it reads as budget still available rather
  than costs still due.

- Income is only foreign inflows. Your own IBAN, dividends, interest, and
  refunds do not count. Open salary forecasts in the period still count.
- Spending is ordinary expenses plus stock buys and savings-plan executions.
  A refunded expense counts only with the remainder. Other transfers do not
  count.
- The daily budget is the remaining budget divided by the days until the next
  payday.

### Trade Republic import

- The import is separate from the bank import.
- During setup it comes after the main account and after the optional CSV or
  CAMT import.
- In Settings it has its own section.
- A destination account exists only for CSV and CAMT.
- A PDF is not recognized there automatically.

What is read is the transaction overview, with date, type, description, money
in, money out, and balance.

- A trade changes the portfolio and the linked checking account.
- Saveback is cashback, not a trade: its shares arrive in the depot as income,
  the checking account is not charged, and the shares carry no purchase cost,
  like a portfolio gift. The session reads Saveback like a buy to size the
  shares and rewrites it into cashback before the cash is reconciled; bookings
  from earlier versions are rewritten at launch.
- A card transaction is an expense of the checking account. A refund that
  increases the balance stays positive.
- Yield and interest are income of the checking account, not a portfolio
  booking.
- A transfer to one of your own accounts is no longer turned into a transfer
  automatically. After importing a Trade Republic PDF or a Sparkasse CAMT,
  including during setup, a dialog appears.
- Under “Possible transfer” are rows with the same amount, a known IBAN, and a
  date at most three days apart. The switch is off. Only when it is on do the
  two sides become one transfer, and the duplicate booking on the other
  account is dropped.
- Under “Similar transactions” are matches that already exist.
  - The section is collapsed.
  - A fingerprint, or the same amount with a similar date and the same title or
    the same IBAN, counts as a duplicate and is skipped.
  - Expanding the section and checking a row imports that row anyway.
  - Executions a week apart fall outside the three-day window and stay their own
    transactions.
- Importing again replaces the previous statement of that checking account and
  rebuilds the linked portfolio.

For the purchase-to-sale difference of names that have already been sold in
full to be right, the statement has to be imported again after a rule change.

### Trade Republic session

- A manual sign-in can place positions from the private web session into the
  depot.
- Knock-outs whose title is only direction and strike, such as "Long 126,3992 $"
  or "Short 27.342,4319 Pt.", are derivatives like factor warrants: they move
  cash and are not booked as shares of the underlying whose logo they carry.
  Before, such a trade could appear as a buy and sale of the stock.
- An IPO allocation (`IPO_SUBSCRIPTION_ALLOCATION`) is the buy at the IPO
  price with its share count, so a later sale has its cost basis. A
  subscription that only reserves cash stays a cash booking.
- A sign-in rebuilds the bookings of the previous session, so earlier wrong
  bookings are replaced by the next sign-in.
- It sets the quantity, and the cost basis when the session returns one.
- It does not change the calculations above.
- PDF import stays.
- A refresh runs only from the button in Finance.
- Other holdings stay when the session does not mention them.

### Period review

- The review shows the last finished period of the chosen period mode.
- Expenses count after refunds. A split counts for its budget or pool.
- A booking without a plan counts as Other.
- The average uses up to six earlier periods. A period without spending in a
  category counts as zero for that category.

### Spending calendar

- A day's spending is the sum of its expenses after linked refunds, as in the
  period review. Income, transfers, and the depot do not count.
- The account filter applies: one account or all accounts.
- The shade compares a day with the month's other spending days by quartile
  (nearest rank): up to the 25 % mark the lightest shade, above the 75 % mark
  the strongest. A day without spending stays almost blank. So one large day,
  such as rent, does not pale all others.

### Subscription detection

- A suggestion needs at least three expenses to the same payee.
- Amounts may differ by up to 10 % from the median payment.
- Every gap must fit one rhythm: 6 to 8 days, 13 to 15 days, 27 to 34 days, or
  358 to 372 days.
- A pattern is dropped when its last payment is more than one and a half
  rhythms old, or when a fixed cost with that payee exists.
- Suggestions sit folded at the top of the fixed costs.

### Fixed costs per year

- Yearly amount = one charge × charges per year: weekly 52, biweekly 26,
  monthly 12, yearly 1.
- A cost counts while it is active and its last charge date is today or
  later. A cost that ends within the year still shows its full yearly rate.
- Savings-plan costs are left out; they are saving, not spending.
- The monthly share is the yearly total ÷ 12, rounded to whole cents.

### Contract terms

- Fields: the day the (minimum or running) term ends, the notice period in
  days, weeks, or months, how many months the contract renews by (0 = it
  simply ends), and how many days before the last day to cancel the reminder
  comes. Defaults: one month notice, renewal by 12 months, reminder 14 days
  before. A fixed cost without the switch has no terms; savings plans have
  none.
- Last day to cancel = term end minus the notice period.
- If that day has passed, the term end moves forward by the renewal months
  until its last day is today or later. Without renewal the contract has no
  deadline any more.
- Renewals count from the entered term end (term end + n × renewal months),
  so a term ending on the 31st stays on the month's last day.
- The reminder is a notice at 9:00 on the last day to cancel minus the
  reminder days, for active fixed costs only. Reminders are planned anew at
  each launch and after saving a fixed cost.

### Emergency fund in months

- Monthly costs = fixed costs per year ÷ 12 (rule above) + the monthly amounts
  of all variable budgets. Budget pools do not count, because they share the
  variable budgets' money.
- Months = the emergency fund's balance ÷ monthly costs, one decimal; a
  negative balance counts as 0. Without planned costs no months are shown.
- Traffic light: red under the yellow mark, yellow from the yellow up to the
  green mark, green above it. Defaults 3 and 6 months, set under Settings ›
  Finance; the green mark is never below the yellow one.

### Price rise warning

- When an import or a notice books a fixed cost above its planned amount,
  Lifify sends one notification ("Netflix got pricier: 15.99 € instead of
  13.99 €"). Each new price warns once (`FixedCostPriceWatch`); the fixed
  cost itself stays as it is until it is adjusted by hand.

### Dividends

- Income bookings of type Ertrag count as dividends.
- A dividend belongs to a position by its ISIN, otherwise by its name.
- The forecast takes each payment of the last twelve months and repeats it one
  year later: payment ÷ shares held then × shares held on the new date.
- Shares on the new date include future savings plan executions.
- A position that is no longer held has no forecast.
- Expected dividends of the selected period appear as entries among the income
  forecasts.
- With the switch "Dividends in income forecast" (Settings, Finance, Portfolio;
  off by default) each expected payment after today counts as planned income:
  in the period's income, the projected balance, and the period's events.
- An expected dividend counts on the account of the last payment of that
  position, so it appears only when that account is in view.

### Interest forecast

- Switch "Interest forecast on cash account" in Settings, Finance, Portfolio;
  off by default, yearly rate 2.5 % unless changed.
- It applies to the checking account for trades, else to an account named
  Trade Republic.
- Each month end's projected balance of that account earns a twelfth of the
  rate, paid on the next first. Earlier payouts are part of later balances, so
  interest compounds. Only payouts after today count; booked interest stays.
- A negative balance earns nothing.

### Return scenario

- The scenario is off by default and is switched under Settings, Finance, Depot.
- Without it, future savings plan shares use today's price and prices do not
  change.
- With it, only ETFs grow, and only in periods after the running one.
- Each ETF uses its own yearly average over 10 years, otherwise 5 years,
  otherwise 3 %.
- Growth compounds monthly. Today's shares grow from today, each future savings
  plan amount from its execution date.
- An ETF is recognized from the market data and can be corrected by hand.
- Leveraged ETFs use their own history without a special calculation.
- For today, "Today" is the change since the previous trading day's close
  (`MarketDataService.previousClose`), in this order: Yahoo's previous close
  when it sends one; otherwise, when the last daily candle is not from today
  in the exchange's time zone, that last close, because nothing has traded
  today yet and the change is zero; otherwise the second to last daily close.
  Yahoo's `chartPreviousClose` is the close before the first candle of the
  requested range, so it is used only when the range holds a single candle;
  for a range of years it would be a price from years ago. Without the
  exchange's time zone the candle day is not compared.
- In a future period the depot shows its gain against everything put in:
  purchase cost today plus every savings plan amount until the period end.
  "Since purchase" is the forecast value minus that sum. "Today" is the growth
  from today's value plus the new money. Without the scenario both stay at
  today's gain, because new shares are bought at today's price.
- With the scenario, each future plan execution of an ETF buys at the price
  expected on its day: today's price grown to that day. A later execution buys
  fewer shares. Without the scenario it stays today's price.
- A position's details show only the lots held through the selected day. In a
  future period the expected plan purchases follow as "Savings plan
  (forecast)".

### Rebalancing

- Depot › More › Rebalancing sets the target split in three layers on one
  page: a target per asset class (ETFs and funds, stocks and other, crypto;
  `AssetClass`: crypto by an ISIN starting with XF000, funds as the deep
  analysis finds them, the rest stocks), a target per country as a share of
  the whole depot, and the positions of each class as 100 % of the class. A
  position's stored target is class target × share in the class, so it stays
  the share of the whole depot (`ClassRebalancing`, `ClassSplit`).
- Changing a class target scales its positions in their current proportions;
  while they have none, by today's values. "Split by today's weights" does the
  same on purpose. Rounding goes to the largest position, so the parts add up
  to the class target.
- "Spread over positions automatically" (`CountryWeighting.distribute`) sets
  all position targets from the class and country targets. Each class starts
  from today's weights. In 200 rounds every position is multiplied by
  Π (country target ÷ country share reached)^(share of the position in that
  country), limited to 0.8–1.25 per round, and each class is scaled back to
  its target. Class targets therefore always hold; only the split inside a
  class moves toward the country targets. Countries without a target are free.
  The country share of a position comes from the ETF data (look-through) and,
  for single stocks, from the ISIN; a fund on two accounts counts once.
- Hints (`CountryWeighting.warnings`) name: class targets that do not add up
  to 100 %, a class whose positions do not add up to 100 % of the class (more
  than 0.1 point off), country targets above 100 % together, and every country
  whose share under the target split (Σ position target × country share)
  differs from its target by more than the tolerance. Each country row shows
  today's share and the share under the target split.
- Without stored class targets, a class target is the sum of its positions'
  targets, so a split set before class targets existed keeps working. The
  first share typed within a class stores these sums as class targets
  (`ClassRebalancing.freezeClassTargets`) before it is saved; the targets
  themselves do not change. Otherwise each saved share would change the class
  target it refers to. The target fields on this page save when editing ends
  (return or leaving the field), not on each keystroke. Class
  targets, country targets, and the options are rows of the same table with
  the keys `class:<class>`, `country:<ISO code>`, and `option:<name>`.
- Position targets are stored per ISIN (`Rebalancing`, model `StoredRebalanceTarget`, in the
  finance backup as link kind `rebalanceTarget`), so one fund held on two accounts counts once.
- "See how to balance" opens its own page with the anchor, a switch between
  **with sales** and **through savings**, and the result.
- **Tolerance:** a position is within range while |today's share − target| is
  at most the tolerance, 0.25 percentage points unless changed in
  Settings › Finance › Portfolio (0.05–5 points, `RebalanceOptions.toleranceBasisPoints`).
- **Anchor** (optional, `RebalanceOptions.anchor`): the anchor position keeps
  its value and sets the target depot = anchor value ÷ anchor target. Without
  an anchor the target depot is today's depot value. The anchor gets no trade.
- **With sales:** buy (green) = target share × target depot − position value,
  sell (red) the other way, for each position outside the tolerance, with the
  sums of buys and sells. Today's values; fees and taxes are not part of it.
- A position without a target counts as 0 % once any target exists. Without
  targets nothing is off. The link in the depot shows how many positions are
  off.
- While no target exists, a note explains the screen and "Use today's split
  as target" fills every field with today's share; rounding is evened out on
  the largest position, so the total is exactly 100 % (`Rebalancing.currentSplit`).
- **Through savings** (`SavingsRebalance`) works per week: the most the owner
  saves per week W (entered; empty = today's active plans, monthly cost ÷ 4,
  because Trade Republic runs a weekly plan four times a month). ETFs are
  always saved; stocks and crypto each by a switch. Positions of other classes
  keep their value and are named as not saved.
  - The reference depot after k weeks is (value of the positions with a
    target + k × W) ÷ their target sum, or with an anchor (anchor value +
    k × anchor rate) ÷ anchor target. The anchor rate is entered and taken from
    W first.
  - Weeks k = the smallest k (up to 520) at which the missing money of all
    saved positions, Σ max(0, target × depot(k) − value), fits into k × (W −
    anchor rate). Months = k ÷ 4, rounded up.
  - Until then each saved position gets its share of the missing money per
    week; the rates add up to W − anchor rate, rounded to cents by the largest
    remainders. Positions above their target get nothing and are diluted.
    Afterwards the money follows the target split.
  - Today's prices without price changes; only the options are stored, the
    plans stay as they are.

### What if for a savings plan

- Savings plans › a plan › What if (`SavingsPlanWhatIf`) compares the plan as
  it is with a test amount and, optionally, a limited run time, after 1, 5,
  10, 20, or 30 years: money paid in, value, and the difference.
- Executions in the horizon = whole executions in the run months (cadence ×
  months ÷ 12). Without the return scenario each execution buys at today's
  price, so value = today's value + money paid in (the depot forecast rule).
  With the scenario switched on and the position counted as an ETF, today's
  value and each execution grow monthly compounded from their month to the
  horizon.
- Nothing is stored. "Apply amount" writes only the test amount to the plan;
  the run time stays a test, because plans have no end date.

### Benchmark against the MSCI World

- Depot › Benchmark MSCI World (`DepotBenchmark`) compares the depot's
  time-weighted return with the MSCI World over 1 month, the year so far,
  1, 3, or 5 years, as two numbers, their gap in points, and two curves.
- Time-weighted: on each trading day of the index, the day's factor is
  (depot value − value moved in that day) ÷ yesterday's value; the factors are
  chained. The value moved in is the shares bought (minus shares sold) that
  day × that day's close, not the money paid, so a buy, a sale, a gifted or
  cashback share, or a buy above the close is neither gain nor loss. Only
  without any close the money paid is used. The comparison starts on the first day of the period the depot has
  value.
- Depot value = Σ shares held × last stored close of the position. A position
  without a close yet is valued at its trade price.
- The MSCI World is measured by iShares Core MSCI World on Xetra (Yahoo symbol
  `EUNL.DE`, in euros, dividends reinvested), loaded for five years when the
  screen opens and not stored. Its factor is close ÷ first close of the period.
- Limits: positions that were sold and deleted have no lots and are missing;
  payouts to the checking account leave the depot and are not counted.

### Cost ratio

- Depot › Cost ratio lists the funds (found like in the deep analysis) with a
  percent field for their yearly cost ratio (TER). On opening, Lifify asks
  Yahoo Finance's fund profile for every fund without a ratio (the issuer's
  reported expense ratio, then the net ratio, then the key statistics; up to
  four listings of the ISIN) and stores what it finds (`FundCostFetcher`).
  A typed ratio is never overwritten; Yahoo knows no ratio for many smaller
  thematic and Xtrackers funds, which stay open for manual entry. It is
  stored per ISIN (link kind `fundCostRatio`, in the finance backup); values
  outside 0–10 % are not stored.
- Yearly cost of a fund = today's value × ratio. Weighted ratio = Σ value ×
  ratio ÷ Σ value over the funds with a ratio; funds without one are named and
  left out of both figures. Single stocks have no ratio.
- The cost is paid inside the fund and is not booked.

### Deep analysis of the depot

- A fund contributes position value × leverage × weight to each holding.
- A company's share is its direct holding plus its part of every fund, divided
  by the depot value.
- Holdings merge by ISIN, then ticker, then normalized company name, so share
  classes such as Alphabet A and C count as one company.
- Entries below 0.1 % of the depot are combined into Other in the list. The
  chart combines everything below 0.5 %.
- A fund is found by its ISIN first, so broker names without the provider
  still work, and by its name otherwise.
- Sources are the official files of Xtrackers, VanEck, and iShares. iShares
  files come from BlackRock's product data service.
- A 2x ETF counts twice, so the sum can exceed 100 %.
- Index ETFs without their own file use a fund on the same index. For swap ETFs
  only the index is meaningful.
- A fund without data stays one entry until a file is imported.

### Countries, sectors, and currencies

- The deep analysis can split the depot by company, country, sector, or
  currency. A fund contributes value × leverage × weight of each holding to
  that holding's country, sector, or currency, as the holdings file names it.
- Columns are found by their label: country (Country, Land, Standort,
  Location), sector (Sector, Sektor, Branche, Industry), currency (Currency,
  Währung, Marktwährung). An empty cell or a dash counts as not stated.
- A single stock counts with the country of its ISIN (the issuer's country,
  so a Chinese company registered on the Cayman Islands counts there) and the
  sector and currency Yahoo Finance gives for it. They are loaded when the
  deep analysis opens or the ETF data are refreshed, only the ISIN is sent,
  and they are kept in a cache file outside the backup (`SecurityProfileStore`).
  Crypto (ISIN starting with XF000) is its own line "Crypto" in all three
  splits.
- Funds without holdings, holdings without the column, and the part of a fund
  its list does not cover stand under "Not stated", so the total stays the
  depot.
- Funds whose file has no such column are named below the list. Files stored
  before 0.7.0 get the columns with their next weekly refresh or a manual
  refresh.
- Country names of all providers map to one ISO code (English and German
  region names plus known spellings such as "Vereinigte Staaten von Amerika"
  or "Großbritannien (UK)") and show in the app's language (`CountryNames`).
  Sector names map to the eleven GICS sectors (`SectorNames`); a name that
  fits none, such as a sub-industry, stays as written.
- Refreshing the holdings and importing own files is in Settings › Finance ›
  ETF data; the depot only loads them automatically once a week.

### ETF overlap

- For two funds, the overlap is the sum over all companies of the smaller
  weight. Companies merge as in the deep analysis (ISIN, ticker, name).
- 100 % means the same companies in the same weights; 0 % means no common
  company. The screen lists every pair of funds with holdings data, largest
  first, graded strong (from 50 %), medium (from 20 %), or low; pairs under
  1 % are counted but hidden. A pair folds open to the companies both funds
  hold, the largest shared part first, with the company's weight in each fund
  (`FundOverlap.sharedCompanies`); these shared parts add up to the overlap.
  The link appears from two such funds on, in the deep analysis below the
  view switch and above the table of shares.

## Deutsch

### Was möglich ist

- **Konten:** Giro, Spartopf, Oberspartopf und Depot, mit Pflicht-Hauptkonto,
  Liquidität, IBAN und Elternkonto.
- **Buchungen:** Einnahme, Ausgabe, Umbuchung und Saldo-Korrektur; Volltextsuche;
  Zuordnung zu Fixkosten, variablen Kosten und Einkäufen; Splits für variable
  Kosten und Budgetpools.
- **Zeitraumfilter:** Kalendermonat oder Gehaltszeitraum, für alle Konten, ein
  Konto oder das Depot. Derselbe Filter gilt überall in Finanzen.
- **Einnahmen:** Einnahmeprognosen und die echten Einnahmen des Zeitraums.
  Erwartete Dividenden und Prognosezinsen des Zeitraums stehen als eigene
  Einträge bei den Prognosen; eine Dividende, die nicht in die Summe zählt, sagt
  das.
- **Ausgaben:** Prognoseausgaben und die echten Ausgaben des Zeitraums.
- **Fixkosten** mit wöchentlicher, zweiwöchentlicher, monatlicher oder
  jährlicher Wiederholung, fällig am Kalendertag oder am ersten oder letzten
  Bankarbeitstag (Rheinland-Pfalz, mit Feiertagen). Oben stehen eingeklappt die
  Abo-Vorschläge: wiederkehrende Zahlungen an denselben Empfänger, die noch
  keine Fixkosten sind. Ein Tipp legt sie an; ein abgelehnter Vorschlag kommt
  nicht wieder.
  „Pro Jahr“ zeigt alle laufenden Fixkosten als Jahresbeträge, die größten
  zuerst, mit Summe. Eine Fixkosten-Position kann Vertragsfristen tragen
  (Laufzeitende, Kündigungsfrist, Verlängerung); Lifify erinnert vor dem
  letzten Kündigungstag.
- **Variable Kosten und Budgetpools** pro Kalendermonat oder Jahr; „skalierbar“
  überträgt den Rest, auch einen negativen, in den nächsten Zeitraum.
- **Einkaufszettel, Schulden, Ausgabengruppen, Umbuchungsprognosen, Sparpläne.**
- **Depot:** Positionen mit ISIN und automatischem Kurs von Yahoo Finance,
  Veränderung heute oder seit Kauf, in Prozent oder Euro, sortiert nach Wert,
  Kaufdatum oder Name. Künftige Zeiträume zeigen den Prognosewert; mit dem
  Renditeszenario wächst jeder ETF mit seiner eigenen historischen Rendite, und
  der Gewinn rechnet alles Eingezahlte mit. Die Details einer Position zeigen
  nur die Einzelpositionen bis zum gewählten Tag, dazu die erwarteten
  Sparplan-Käufe.
- **Anteile und Tiefenanalyse:** Grafik und Liste des Depots, normal nach
  Position oder über die ETF-Zusammensetzungen in einzelne Unternehmen
  aufgeteilt (Xtrackers, VanEck, iShares). Die Grafik fasst Anteile unter
  0,5 % zusammen, die Liste unter 0,1 %.
- **Trade Republic:** Anmeldung von Hand, um Positionen, Käufe, Cashback und
  Guthaben zu lesen; oder Import einer PDF-Abrechnung. Saveback zählt als
  Cashback. PIN und Sitzung werden nicht gespeichert.
- **Bankimport:** CSV- und CAMT-Dateien. Bekannte Zeilen werden übersprungen,
  der letzte Tag und Tage mit zusätzlichen Zeilen werden geprüft, und ältere
  Monate lassen sich später ergänzen.
- **Zeitraumsrückblick:** Ausgaben je Kategorie gegen den Durchschnitt früherer
  Zeiträume, größte Abweichungen zuerst.
- **Weitere Bereiche:** Budgetpools, Ausgabengruppen, Schulden,
  Zeitraumsrückblick und Ausgaben-Kalender liegen auf einer Seite hinter dem
  Link „Weitere“ der Finanzseite, der genauso aussieht wie „Weitere“ im Depot; Anteile, Rebalancing, Kostenquote
  und Vergleich des Depots auf einer Seite hinter „Weitere“ im Depot.
- **Ausgaben-Kalender** (unter Weitere Bereiche): ein Monatskalender, jeder Tag
  nach seinen Ausgaben rot eingefärbt; ein Tipp auf den Tag listet seine
  Ausgaben unter Datum und Tagessumme.
- **Prognosen:** optionale Zinsen auf das Depot-Verrechnungskonto (2,5 % pro
  Jahr, solange nicht geändert), monatlich mit Zinseszins.
- **Face ID:** Der Finanzen-Tab lässt sich sperren; er bleibt entsperrt, bis
  die App in den Hintergrund geht.
- **Nur wenn offen:** Die Finanzansicht entsteht nur, solange ihr Tab gewählt
  ist, und rechnet nicht im Hintergrund mit, wenn anderswo gespeichert wird.
  Die offene Seite und die Filter bleiben beim Zurückkommen; die Zahlen laden
  kurz neu.

### Wie Lifify rechnet

- Diese Datei beschreibt, wie Lifify Konten, Zeiträume, Einnahmen, Ausgaben,
  Depot und das Home-Budget rechnet.
- Die Rechnung ist in 0.5.5 unverändert. 0.6.0 behält jede bestehende Regel und
  ergänzt optionale, die am Ende dieser Datei stehen. Ein Referenztest sichert
  die bestehenden Beträge.
- Das ist der Regelstand von 0.3.0, und er gilt weiter.

Zeitraum und Konto sind ein gemeinsamer Filter. Eine Änderung gilt in der
Finanzansicht, in den Buchungen und in den Listen für Einnahmen und Ausgaben.

### Konten

- Kontenarten sind Girokonto, Spartopf, Oberspartopf und Depot.
- Ein Oberspartopf gruppiert Spartöpfe und wird nicht noch einmal zur Summe
  addiert.
- Das Hauptkonto ist verpflichtend und lässt sich nicht löschen.
- Ein Depot ist nicht liquide und muss mit genau einem Girokonto verknüpft
  sein. Ohne diese Verknüpfung lässt es sich nicht anlegen.
- Mehrere Depots dürfen an verschiedenen Girokonten hängen. Im Kontofilter
  erscheinen sie als ein Eintrag **Depot**. Die einzelnen Depotkonten stehen
  dort nicht separat.
- Der Link „Depot“ unter Weitere Bereiche entfällt. Dieselben Positionen sieht
  man, wenn im Filter **Depot** gewählt ist.
- Für Käufe und Verkäufe lässt sich in den Einstellungen ein Standard-Girokonto
  und eine Standardgebühr hinterlegen. Die Gebühr ist beim Buchen zunächst aus.

### Zeitraum

- Vor und zurück sowie Heute stehen über der Finanzliste, damit der Wechsel
  immer ankommt.
- Zeiträume folgen der Haupteinnahme, wenn der Gehaltszeitraum aktiv ist.
  - Ein Gehaltszeitraum beginnt an dem Tag, an dem das Gehalt wirklich gebucht
    ist, wenn die Buchung höchstens 10 Tage vom geplanten Tag entfernt liegt
    (`SalaryPaydays`). Nur Einnahmen, die dem Haupteinkommen zugeordnet sind,
    zählen; pro geplantem Tag gewinnt die erste solche Buchung. Ein Bonus nach
    dem Gehalt ändert also nichts, eine zugeordnete Zahlung vor dem Gehalt
    würde den Zeitraum starten.
  - Ohne echte Buchung gilt der geplante Tag. Vergangene Zeiträume folgen dem
    echten Tag ebenfalls; der vorherige Zeitraum endet immer am Vortag.
  - „Offen“ bei den Einnahmen wird je Prognose gezählt: Eine Prognose ist offen,
    bis ihr eine Buchung zugeordnet ist (oder sie abgedeckt oder übersprungen
    ist). Andere Einnahmen erledigen sie nie.
  - Variable Budgets sind je Budget offen: Ein überzogenes Budget verbraucht
    kein anderes, Ausgaben ohne Budget ändern nichts. Offener Betrag und
    Endsaldo nutzen dieselbe Regel.
  - Der Startsaldo eines Zeitraums, der heute beginnt, enthält die gespeicherte
    Stand-Korrektur eines Bankimports nicht, weil dieser Stand die Buchungen des
    Tages schon enthält.
  Sonst sind es Kalendermonate.
- Der erste Zeitraum beginnt mit den Buchungen des Hauptkontos, inklusive der
  Saldo-Korrektur für den Eröffnungssaldo.
  - Sein Start ist der Stichtag.
  - Buchungen auf anderen Konten davor bleiben in der Liste und liegen außerhalb
    des ersten Zeitraums.
  - Sie verschieben den Start nicht.
  - Ein Gehaltsfenster, das davor beginnen würde, wird auf dieses Datum
    geschnitten, damit der Eröffnungssaldo des Hauptkontos der Startsaldo des
    ersten Zeitraums ist.
- Ein Bankimport fragt nach dem aktuellen Kontostand.
  - Der Eröffnungssaldo sitzt am Anfang des ersten Buchungstags, vor den
    Buchungen dieses Tages.
  - Er ist so gesetzt, dass dieser Stand plus alle späteren Buchungen den
    angegebenen Kontostand ergeben.
  - Eine heutige Saldo-Korrektur als letzter Stand entfällt.
  - Ein späterer Import überspringt identische alte Zeilen, übernimmt neue und
    setzt nur eine Saldo-Korrektur seit dem letzten Import, nicht den
    Eröffnungssaldo neu.
  - Die Einrichtung übernimmt jede Zeile.
  - Ein Import aus den Einstellungen überspringt identische Zeilen und ältere
    Tage, deren Buchungsanzahl schon zur Datei passt.
  - Am letzten Buchungstag und an Tagen, an denen die Datei mehr Zeilen hat als
    das Konto, erscheint die Prüfung.
  - Tage vor der ältesten vorhandenen Buchung werden ohne Prüfung gebucht. Der
    Eröffnungssaldo rückt auf den neuen ersten Tag und sinkt um genau diese
    Buchungen, damit jeder spätere Stand und der heutige Kontostand gleich
    bleiben.
  - Fehlende Zweit-Zahlungen stehen angeschaltet.
  - Der angegebene Kontostand wird erst nach Übernehmen gesetzt.
  - Zwei Buchungen am selben Tag mit demselben Betrag bleiben beide, auch mit
    unterschiedlicher End-to-End-Referenz.
  - Unter Finanzen, Kurzbefehle, liegt pro Girokonto eine Vorlage:
    Beispielmitteilung und ob Ausgabe, Einnahme oder Umbuchung gebucht wird.
  - Der Apple-Kurzbefehl schickt den Text, Lifify bucht nach der Vorlage.
  - Standardvorlagen buchen Depotkäufe und -verkäufe als Umbuchung mit dem
    Depot, Dividenden als Ertrag und stornierte Orders gar nicht.
  - Im aktuellen Zeitraum ist Gesamtvermögen der Live-Cash.
  - Sind in diesem Zeitraum keine Kosten mehr offen, ist der Endsaldo derselbe
    Stand, und der nächste Zeitraum startet damit.
  - In einem vergangenen oder zukünftigen Zeitraum ist Gesamtvermögen der
    Endsaldo dieses Zeitraums.
  - Depot bleibt der Marktwert.
- Trade-Republic-Buchungen vor dem Stichtag bleiben in der Liste und liegen
  außerhalb des ersten Zeitraums. Buchungen am Stichtag und danach werden
  angelegt, auch wenn der erste Zeitraum schon vorbei ist.
- Depotpositionen aus dem ganzen Auszug werden trotzdem übernommen, auch Käufe
  vor dem Stichtag.
- Gibt es auf dem Hauptkonto noch keine Buchung, gibt es noch keinen Zeitraum.
  Dann werden alle Auszugszeilen gebucht.
- Der Startsaldo des ersten Zeitraums ist der rechte Saldo des Auszugs vor dem
  Starttag, also der letzte gedruckte Saldo der Zeilen davor. Fehlt so eine
  Zeile, gilt der Eröffnungssaldo des Auszugs.
- Der Saldo ist der Stand des Girokontos nach der Zeile. Er wird nie als
  Zahlungsbetrag gebucht.
- Dieser Startsaldo wird als Saldo-Korrektur am Starttag gespeichert. In der
  Anzeige zählt er zum Beginn des Zeitraums. Einnahmen und andere Buchungen
  am ersten Tag gehören in den Zeitraum, nicht in den Startsaldo.

### Saldo bei allen Konten

Ist **Alle Konten** gewählt, ist der Startsaldo die Summe der Startsalden der
einzelnen Konten plus den Depotwert am Tag davor.

- Buchungen am ersten Tag, auch Einnahmen, zählen nicht in den Startsaldo.
  Eine Saldo-Korrektur an diesem Tag bleibt der Eröffnungswert.
- Der Depotwert sind die Stücke, die am Ende des Tages davor gehalten wurden.
  Käufe am ersten Tag fehlen im Startsaldo und liegen im Zeitraum.
- Der Kurs ist der Schlusskurs dieses Tages, sobald er gespeichert ist. Fehlt
  er, gilt der aktuelle Kurs, die Stückzahl bleibt die historische.
- Liegt der Stichtag in der Zukunft, kommt der aktuelle Kurs zum Einsatz.
  - Noch nicht gebuchte Sparpläne erhöhen bis zu diesem Tag die Stückzahl.
  - Pro Ausführung kommen so viele Stücke dazu, wie der Planbetrag beim
    aktuellen Kurs kauft.
  - Kostet der ETF 100 € und der Plan 50 €, ist das eine halbe Stückzahl, auch
    über ein Jahr hinweg.
  - Der Wert dieser Stücke ist der Eurobetrag, ohne prozentuale Steigerung.
  - Ein Plan ohne passende Position zählt weiter nur als Eurobetrag.
  - Auf dem verknüpften Girokonto mindern dieselben Termine den Startsaldo,
    sodass die Summe unverändert bleibt.
- In der Depotliste steht für den gewählten Zeitraum diese Stückzahl und der
  dazu passende Wert. Die Veränderung daneben bleibt die der schon gehaltenen
  Stücke.
- Startsaldo und Endsaldo stehen in derselben Reihe.
  - Darunter steht der liquide Saldo ohne Depot, in derselben Zifferngröße.
  - Die Zahl darf leicht schrumpfen, damit beide Kacheln nebeneinander passen.
  - Kacheln in einer Reihe sind gleich hoch, auch wenn eine Zahl oder der
    Hinweis darunter umbricht.
- Das Endsaldo ist der Startsaldo plus die Prognose-Differenz. Unter dem
  Endsaldo steht keine weitere Differenzzahl. Die Prognose-Differenz ist
  gebuchte plus offene Einnahmen abzüglich gebuchter plus offener Ausgaben.
- Er heißt „Endsaldo (Prognose)“, solange der Zeitraum läuft oder noch kommt,
  und „Endsaldo“, sobald er vorbei ist, weil dann nichts mehr prognostiziert
  wird.
- Im laufenden Zeitraum steht unter der Differenz das Wort **Prognose** in einer
  eigenen Zeile und der Betrag darunter, ebenfalls allein.
  - **Offen** steht bei Einnahmen, Ausgaben, Fixkosten und variablen Kosten
    genauso: Überschrift oben, Betrag darunter.
  - Der große Betrag bleibt dort der schon gebuchte.
  - Bei den Einnahmen enthält der große Betrag die Prognose bereits, Offen zeigt
    nur den noch offenen Teil.
- Liegt der ganze Zeitraum in der Zukunft, gibt es kein Offen.
  - Der große Betrag ist dann der normale Wert, also gebucht plus noch offen.
  - Bei den Fixkosten steht dieser Betrag direkt in der Kachel Fixkosten.
  - Die Differenz zeigt direkt die Prognose, ohne eine zweite Zeile.
- Die Fixkostenkachel zeigt nur, wie viel gebucht ist und wie viel offen ist.
  - Ein Tipp öffnet die Fixkostenliste.
  - Die Sparpläne stehen dort in einer Zeile, mit derselben Übersicht wie in der
    Sparplanansicht: pro Woche, pro Monat und die Abbuchungstage.
  - Ein Tipp auf diese Zeile öffnet die Sparplanansicht, dort werden Pläne
    angelegt.
  - Die übrigen Fixkosten bleiben in der Liste.
- Ein abgeschlossener Zeitraum zeigt nur Gebuchtes, ohne Offen und ohne
  Prognosezeile.
- Während die Finanzkacheln zum ersten Mal oder nach einem Wechsel von Zeitraum
  oder Konto rechnen, steht dort eine Ladeanzeige.
  - Kurze Datenänderungen beim Start werden zu diesem einen Ladevorgang
    zusammengezogen.
  - Danach bleiben die Kacheln stehen und die Zahlen aktualisieren sich, ohne
    die Ansicht erneut zu leeren.
  - Die Filter bleiben benutzbar.
  - In der Finanzansicht bleiben die Buchungen darunter sichtbar.
- Ist **Depot** gewählt, zeigt die Karte Gesamtvermögen den Depotwert am Ende
  des gewählten Zeitraums, inklusive noch nicht gebuchter Sparpläne, und die
  Veränderung.
  - Die Positionen stehen direkt darunter.
  - Beides erscheint, ohne auf die übrigen Kacheln zu warten.
  - Einnahmen, Ausgaben, Startsaldo und Endsaldo entfallen dort.
  - Weitere Bereiche entfallen ebenfalls.

### Einnahmen und Ausgaben

#### Alle Konten

Einnahmen sind:

- Eingänge von einer fremden IBAN oder einem fremden Konto
- Dividenden (Ertrag)
- Zinsen
- die positive Kursdifferenz eines Aktienverkaufs

Nicht als Einnahme zählen Eingänge von der eigenen IBAN, der volle
Verkaufserlös und eine Rückerstattung.

Ein Verkauf wird mit Einstand und Gebühren verglichen. Der Erlös ist der
Zahlungsbetrag nach Gebühr, der Einstand ist der durchschnittliche Kaufpreis
der verkauften Stücke inklusive Kaufgebühren. Nur die Differenz erscheint:

- positiv als Einnahme
- negativ als Ausgabe
- null wird nicht gezeigt

- Aktienkäufe und Sparpläne sind bei allen Konten keine Ausgaben.
- Das Geld wechselt nur vom Girokonto ins Depot.
- Andere Umbuchungen zwischen eigenen Konten zählen ebenfalls nicht als Einnahme
  oder Ausgabe.

#### Verknüpftes Girokonto

- Ist das Girokonto gewählt, das mit dem Depot verknüpft ist, zählen Käufe,
  Sparpläne und Verkäufe mit dem vollen Betrag.
- Ein Abfluss ist eine Ausgabe, ein Zufluss eine Einnahme.
- Die Kursdifferenz wird dann nicht noch einmal extra gezählt.

#### Einzelnes anderes Konto

Umbuchungen, die dieses Konto berühren, zählen dort voll mit. Depotkäufe eines
anderen Girokontos erscheinen nicht.

#### Einnahmeprognosen

- Eine Prognose mit Konto gilt nur für dieses Konto.
- In der Einnahmenliste und in der Einnahmenkachel eines einzelnen Kontos
  erscheinen nur dessen Prognosen.
- Eine Prognose ohne Konto erscheint nur bei allen Konten, nicht auf einem
  einzelnen Konto.
- Dasselbe gilt für den Startsaldo: jedes Konto rechnet nur mit seinen eigenen
  Prognosen.

- In der Einnahmenansicht steht jeder noch offene Termin des Zeitraums, nicht
  nur der nächste.
- Ist genau ein Konto gewählt, stehen dort zusätzlich die Umbuchungsprognosen,
  bei denen das Geld auf diesem Konto ankommt.
- Bei allen Konten und im Depot stehen dort keine Umbuchungen.
- Neue Einnahmeprognosen legt man in der Finanzansicht über das Plus im Bereich
  Prognosen an.
- In der Einnahmenansicht gibt es dafür kein Plus mehr.
- Eine Prognose, der schon eine Buchung zugeordnet ist, bleibt in der Liste und
  ist ausgegraut.

### Depot und Einzelpositionen

- Jede Positionszeile zeigt links ein rundes Symbol ihrer Art (ETF, Aktie,
  Derivat, Krypto; `SecurityKind`), den Namen, die Art mit Stücke × Kurs, den
  Einstand Ø je gehaltenem Stück (gezahlt ÷ Stücke) und rechts Wert und
  Gewinn. Krypto erkennt Lifify an der Pseudo-ISIN, Derivate an ihren
  Knock-out-Daten oder dem Titel, Fonds an den Fondsregeln oder einer
  Anteilsklasse wie „(Acc)“ im Namen.
- Jeder Kauf derselben ISIN bleibt eine eigene Position mit Datum, Stückzahl
  und Kurs.
- In der Detailansicht der Position zeigt jeder Kauf seinen Gewinn: Stücke ×
  heutiger Kurs minus gezahlter Betrag, in ganzen Cent. Geschenke und Cashback
  zählen ab null; Verkäufe zeigen keinen Gewinn (`HoldingLotGain`).
- Ein Sparplan für einen Fonds oder eine Aktie, die noch nicht im Depot ist,
  bekommt beim Start eine leere Position (keine Stücke), die Yahoo Finance
  bepreist. Das heutige Depot blendet sie aus; künftige Zeiträume zeigen sie ab
  der ersten geplanten Ausführung (`SavingsPlanPositions`).
- An einem künftigen Tag zeigt auch jeder prognostizierte Sparplankauf seinen
  Gewinn: Stücke × Prognosekurs des Tages minus Sparrate. Ohne Renditeszenario
  bewegt sich der Kurs nicht, daher steht dort ±0.
- **Laufender Zeitraum:** Das Depot wird zum heutigen Tag bewertet
  (`ForecastPeriod.depotValuationDay`). Sparplan-Ausführungen, die im Zeitraum
  noch kommen, stehen in den Details einer Position als Prognose, zählen aber
  nicht in Depotwert, Gesamtvermögen und Anteilsdiagramm. Ein künftiger
  Zeitraum zählt alle Prognosen bis zu seinem letzten Tag; ein vergangener zeigt
  seinen Schlussstand. Der prognostizierte Endsaldo des Zeitraums enthält die
  geplanten Käufe weiter, weil ihr Geld in derselben Prognose vom Girokonto
  abgeht.
- **Knock-outs:** Yahoo Finance hat keine Kurse für Knock-out-Zertifikate. Die
  Trade-Republic-Sitzung nennt ihre Kenndaten (Richtung, Basispreis,
  Bezugsverhältnis, Basiswert); sie werden je ISIN des Produkts gespeichert
  (Modell `StoredKnockOutTerms`, im Finanz-Backup als Verknüpfungsart
  `derivativeTerms`), und das Produkt wird
  über seinen Basiswert bewertet: (Basiswert − Basispreis) × Bezugsverhältnis
  bei Long, (Basispreis − Basiswert) × Bezugsverhältnis bei Short, nie unter
  null, in Euro umgerechnet. Indizes als Basiswert nutzen ihr Yahoo-Indexsymbol
  (Nasdaq 100 ^NDX, S&P 500 ^GSPC, DAX ^GDAXI und einige mehr). Das ist der
  innere Wert; das kleine Aufgeld des Emittenten fehlt. Faktor-Zertifikate
  lassen sich so nicht bewerten und behalten ihren gespeicherten Kurs.
- Der Einstand ist die Summe der Zahlungen geteilt durch die verbleibenden
  Stücke, einmal gerundet.
- Der Stückpreis eines importierten Kaufs ist der Zahlungsbetrag geteilt durch
  die Quantity.
- Eine Gebühr erhöht den Kauf und mindert den Verkaufserlös. Sie gilt einmal
  pro Buchung.
- Ein Kauf ist eine Umbuchung vom Girokonto ins Depot. Ein Verkauf ist eine
  Umbuchung vom Depot auf das Girokonto.
- Ein Übertrag verändert das Depot, ohne das Girokonto zu belasten.
- Verkaufen geht nach Stückzahl oder nach Prozent, einschließlich 25 %, 50 %,
  75 % und 100 %.
- Eine vollständig verkaufte Position verschwindet aus dem Depot. Die Buchung
  bleibt. Die Kaufhistorie bleibt erhalten, damit die Kursdifferenz gerechnet
  werden kann.
- Die Liste sortiert nach Wert, Kaufzeitpunkt oder Name. Die Veränderung steht
  wahlweise seit dem Vortag oder seit dem Kauf, in Euro oder in Prozent.
- Kurse aktualisieren steht links in einer eigenen Blase, das Plus für eine
  neue Position rechts in einer eigenen Blase, mit Abstand dazwischen. Dieselben
  begrenzten Blasen gelten für die Suche und das Plus bei den Buchungen.
- Kurse kommen von Yahoo Finance.
  - Eine deutsche Notierung, etwa Xetra, Frankfurt, gettex oder Tradegate, wird
    bevorzugt.
  - Lang & Schwarz hat keine öffentliche Kurs-API.
  - Gibt es mehrere Treffer, wird nicht abgebrochen.
- Beim Aktualisieren werden tägliche Euro-Schlusskurse gespeichert. Fehlt ein
  Tag, gilt der letzte gespeicherte Kurs davor, sonst der aktuelle Kurs.
- Die Schlusskurse sind ein Cache: je Position eine Datei unter
  `PriceHistory` im App-Ordner, die erst gelesen wird, wenn diese Position
  bewertet wird, und die nicht ins Backup gehört. Beim Start werden Dateien
  von Positionen gelöscht, die es nicht mehr gibt (ein Trade-Republic-Import
  legt seine Positionen mit neuen Kennungen an). Bis 0.6.0 lagen alle Verläufe
  in einem UserDefaults-Eintrag; er wird einmal umgezogen und entfernt. Die
  Umrechnung in Euro läuft neben dem Main-Thread, und ein Tag ohne eigenen
  Wechselkurs findet den letzten früheren per binärer Suche.
- Ein Kursabruf lädt erst alle Positionen und trägt dann alle Kurse mit einem
  Speichern ein, so dass offene Ansichten einmal statt einmal pro Position neu
  zeichnen.
- Kurse laden nach dem ersten Bild eines Kaltstarts, über den Knopf, nach
  einem Trade-Republic-Abgleich und bei der Rückkehr in die App, wenn der
  letzte Abruf mit geladenen Kursen 15 Minuten oder länger zurückliegt
  (`MarketDataService.refreshIfStale`, `isStale`). Ein Abruf, der nichts
  geladen hat, etwa ohne Netz, zählt nicht, so dass die nächste Rückkehr es
  erneut versucht.
- Schlägt der Abruf fehl, bleibt der manuelle Fallbackkurs. Die Stückzahl zum
  Stichtag wird trotzdem verwendet.
- Unter den Sparplänen öffnet **Anteile** ein Kreisdiagramm.
  - Jede Position zeigt ihren Anteil am Depotwert, mit demselben Wert wie in der
    Depotliste.
  - 1.000 € ETF, 500 € Tesla und 500 € Amazon sind 50 %, 25 % und 25 %.
  - Ein Tipp auf ein Stück zeigt den Namen, den Eurobetrag und den Prozentwert.

**Stand-Zeile des Depots.** Das Depot-Vermögen zeigt die Kurszeiten des
Anbieters aus der letzten Kursaktualisierung als Spanne von der ältesten bis
zur neuesten Position. Gleiche Minute: eine Zeit. Gleicher Tag: ein Datum mit
zwei Zeiten. Verschiedene Tage: beide vollen Daten. Die Regel steckt in
`PriceTimeLine` (LififyFinance). ETF- und europäische Kurse sind der
Börsenschluss um 17:30 Uhr, US-Aktien werden bis 22:00 Uhr gehandelt, und
Trade Republic zeigt abends Live-Kurse von Lang & Schwarz bis 23:00 Uhr;
deshalb können Lifify und Trade Republic am Abend um etwa 0,5 bis 1 %
abweichen. Die Zeiten sind ein Cache (`lifify.prices.oldestQuoteTime`,
`lifify.prices.lastQuoteTime`) und nicht im Backup. Die Detailansicht jeder
Position zeigt ihre eigene Kurszeit als „Kursstand“.

### Derivate-Verkäufe

Knock-outs und andere Derivate haben keine eigene ISIN und keine Lots. Lifify
liest sie deshalb aus ihren Buchungen (`DerivativeTrades`). Eine Buchung zählt,
wenn ihr Titel ohne „Kauf:“/„Verkauf:“ (oder „Buy:“/„Sale:“) ein Derivat-Titel
ist. Geld hinaus ist ein Kauf, Geld herein ein Verkauf; eine Depot-Umbuchung
aus einer Bankmitteilung erkennt Lifify am Präfix. Kauf und Verkauf eines
Produkts werden über den Titel gepaart (Groß-/Kleinschreibung, Akzente und
Leerzeichen egal) und nach Datum verrechnet, bei gleichem Zeitpunkt Käufe
zuerst. Ein Verkauf zieht den Durchschnittspreis ab: nach Stück (Kosten ×
verkauft ÷ offene Stück), wenn alle Käufe der offenen Position und der Verkauf
eine Zeile „Stück“/„Quantity“ haben, sonst schließt der Verkauf die ganze
offene Position. Ergebnis = Verkaufsbetrag − abgezogene Kosten, Gebühren in
beiden Beträgen enthalten. Ist nichts mehr offen, ist die Runde geschlossen und
steht unter „Geschlossene Derivate“; der nächste Kauf beginnt eine neue.
Beispiel: Kauf 100 €, Kauf 50 €, Verkauf 180 € → +30 €. Ein Verkauf ohne
früheren Kauf zeigt kein Ergebnis. Aktien-Lots haben Vorrang, und die
zeitgewichtete Depotrendite enthält keine Derivate.

Eine Knock-out-Position ist nie ein Geschenk. Ihr Posten nutzt den
durchschnittlichen Einstandskurs und das Datum des Kaufs in der Zeitleiste mit
gleichem Produktnamen, weil die Zeile die ISIN des Basiswerts trägt. Ohne
passende Zeile bekommt sie einen einfachen Bestandsposten.

### Sparpläne

- Ein Sparplan entsteht aus den Ausführungen im Auszug.
- Der Betrag ist der letzte Zahlungsausgang. Liegen am selben Tag mehrere
  Ausführungen, gilt der größte Betrag.
- Der Rhythmus ergibt sich aus dem Abstand der Ausführungstage: bis 10 Tage
  wöchentlich, bis 18 zweiwöchentlich, bis 45 monatlich, sonst jährlich. Eine
  einzelne Ausführung gilt als monatlich.
- Der Plan wird übernommen, wenn die letzte Ausführung nah am Auszugsende liegt
  und die Position noch Bestand hat. Ein beendeter Plan wird gelöscht und nicht
  angezeigt. Es gibt keinen Schalter zwischen Aktiv und Beendet.
- Im Depot ist **Sparpläne** ein Link in eine eigene Liste, kein aufklappbarer
  Block.
  - Wischen bearbeitet oder löscht einen Plan.
  - Beim Bearbeiten lässt sich das Konto wählen, von dem der Plan abgebucht oder
    prognostiziert wird.
  - Ist noch keins gespeichert, gilt das Girokonto aus den Einstellungen.
- Oben stehen die Kosten aller aktiven Pläne pro Woche und pro Monat. Eine
  Woche ist ein Viertel des Monats, weil ein Monat vier Abbuchungstermine hat.
- Unten stehen die im gewählten Finanzzeitraum gebuchten Ausführungen, mit
  Name, Datum und Betrag. Der Zeitraum ist derselbe wie in der Finanzansicht.
- Trade Republic bucht am 2., 9., 16. und 23. Wöchentlich sind alle vier Tage,
  zweiwöchentlich der 2. und der 16., monatlich und jährlich nur der 2. Ist
  das kein Bankarbeitstag, gilt der nächste Bankarbeitstag.
- Die Sparpläne im Depot sind die Vorlage.
  - Jeder Plan bleibt intern eine Fixkosten auf dem verknüpften Girokonto, damit
    die Prognose weiterläuft.
  - Die Fixkostenliste wiederholt die einzelnen Pläne nicht.
  - Eine Zeile zeigt den Wochenbetrag, den Monatsbetrag und die Abbuchungstage
    und öffnet die Sparplanansicht.
  - Dort bearbeitet oder löscht Wischen einen Plan.
  - Ist ein Abbuchungstag vorbei, legt Lifify keine Buchung an.
  - Der Termin bleibt eine Prognose und zählt als offen, bis eine echte Buchung,
    etwa der Auszug, ihn deckt.
  - Erst dann wird er ausgegraut.
  - Eine früher dafür angelegte Buchung wird wieder entfernt, einschließlich der
    Stücke, die sie hinzugefügt hatte.
- Eine bereits gebuchte Ausführung zählt nicht noch einmal als offene Fixkosten.
  Sie steht aber im gebuchten Fixkostenbetrag des Zeitraums, auch wenn sie vor
  der letzten Ausführung lag.
- Bei allen Konten werden diese Fixkosten angezeigt. In der Prognose-Differenz
  zählen offene Sparpläne als offene Ausgaben. Im Depotwert desselben
  Zeitpunkts stehen sie als Zugang, auf dem Girokonto als Abgang.
- Auf einem anderen Konto erscheinen sie nur, wenn es das verknüpfte Girokonto
  ist.
- In der Fixkostenliste steht bei normalen Fixkosten der nächste Abbuchungstag
  und wie viele Termine im gewählten Zeitraum noch offen sind.
  - Ein Tipp öffnet die Detailansicht: alle bisher zugeordneten Buchungen, ob
    von Hand oder automatisch erkannt, und die nächsten drei Termine.
  - Eine Buchung lässt sich dort antippen, bearbeiten oder aus der Zuweisung
    nehmen.
  - Die Buchung selbst bleibt dabei stehen.
  - Wischen nach rechts bearbeitet die Fixkosten, Wischen nach links löscht sie.
  - Ist ein Konto gewählt, zeigt die Zuweisung nur Buchungen dieses Kontos.
- Dieselben offenen Termine stehen in den Ausgaben als Prognoseausgaben, je an
  ihrem Tag, so wie die Fixkostenkachel sie zählt.
  - Auf dem Hauptkonto sind das die Haushalts-Fixkosten, auf einem anderen Konto
    nur dessen Sparpläne.
  - In derselben Liste stehen der noch offene Rest jeder variablen Kosten und
    die geplanten, noch nicht gekauften Einträge des Einkaufszettels.
  - Einkäufe nur bei allen Konten und auf dem Hauptkonto.
  - Ist genau ein Konto gewählt, stehen dort auch die Umbuchungsprognosen, die
    von diesem Konto abgehen.
  - Bei allen Konten und im Depot stehen dort keine Umbuchungen.
  - Schon zugeordnete Termine bleiben in diesen Listen und sind ausgegraut.

### Buchungen in der Finanzansicht

- Unten stehen die Buchungen des gewählten Zeitraums und Kontos, nicht mehr eine
  eigene Ereignisliste.
- Darüber stehen die Prognosen. Ein Zeitraum, der vor heute endete, hat keine
  mehr, deshalb fehlt dort der Prognosebereich (`ForecastPeriod.isPast`).
- Darüber sucht ein Feld nach Titel oder Notiz.
- Rechts daneben, mit Abstand, legt das Plus eine Buchung an.
- Beide liegen in eigenen Blasen.
- Jede Zeile zeigt Icon, Kategorie, Datum und Betrag, öffnet die Buchung und
  lässt sich wischen: links löschen, rechts bearbeiten.

- Über den Buchungen steht ein eigener Bereich **Prognosen**.
- Darin liegen die Einnahmen, Fixkosten, variablen Kosten und Einkäufe des
  Zeitraums, gefiltert wie in der Einnahmen- und Ausgabenansicht.
- Ist genau ein Konto gewählt, liegen dort auch die Umbuchungen, Abgang negativ
  und Zugang positiv.
- Darüber sucht ein eigenes Feld, rechts daneben legt das Plus eine Prognose an.
- Zur Auswahl stehen Einnahmeprognose, Umbuchungsprognose, Sparplan, Fixkosten
  und variable Kosten.
- Jedes öffnet sein eigenes Formular.
- Die Überschrift nennt die Art: Neue Einnahmenprognose, Neue
  Umbuchungsprognose, Neuer Sparplan, Neue Fixkosten, Neue variable Kosten.
- Beim Bearbeiten entsprechend Einnahmenprognose bearbeiten und so weiter.
- Die Buchungssuche filtert diesen Bereich nicht.
- Ein Tipp öffnet die Detailansicht.
- Dort lässt sich eine echte Buchung zuweisen.
- Ist ein Konto gewählt, stehen nur Buchungen dieses Kontos zur Auswahl.
- Bei Einnahmen, Fixkosten, Umbuchungen und dem Einkaufszettel ersetzt die
  Zuweisung die Prognose für den ganzen Zeitraum, die anderen Termine bleiben.
- Eine schon zugeordnete Prognose, von Hand oder automatisch, bleibt sichtbar
  und ist ausgegraut.
- Ein Termin, der schon vorbei ist, wird nicht in die Buchungen übernommen.
- Er bleibt bei den Prognosen und zählt im laufenden Zeitraum weiter als offen,
  bis eine echte Buchung ihn deckt.
- Prognosen, Fixkosten und variable Kosten werden nie von selbst gebucht.
- In einem zukünftigen Zeitraum zählen sie weiterhin vollständig in den großen
  Beträgen.
- Ein abgeschlossener Zeitraum zeigt nur echte Buchungen.
- Variable Kosten sind in einem Punkt anders: jede weitere Buchung mindert nur
  den noch reservierten Betrag, und die Zeile bleibt stehen, bis dieser Rest
  null ist.
- Wischen nach rechts bearbeitet die Serie, Wischen nach links löscht nur diesen
  Termin.
- Im Depot entfällt der Bereich.
- Die Zeilen stehen nicht zwischen den Buchungen.

- Alle Sparpläne in diesem Bereich stehen in einem Topf.
- Der Topf ist zuerst eingeklappt.
- Eine Suche klappt ihn auf, damit die passenden Termine sichtbar sind.
- Die Überschrift zeigt Gesamt, gebucht und offen.
- Gesamt ist die Summe des gewählten Zeitraums, also gebucht plus noch offen.
- Gebucht ist, was schon abgebucht wurde.
- Offen ist der Rest.
- Die bisherige Angabe pro Woche und Zeitraum steht dort nicht mehr.

- Unten bei den Buchungen wählt das Plus zuerst die Kategorie: Einnahme, Zinsen,
  Dividende, Ausgabe, Rückerstattung, Umbuchung oder Saldo-Korrektur.
- Danach öffnet sich nur das Formular dieser Kategorie, ohne weitere Kategorien
  in demselben Formular.
- Die Überschrift ist zum Beispiel Neue Ausgabe.
- Beim Bearbeiten bleibt die Kategorie fest, die Überschrift lautet Ausgabe
  bearbeiten.
- Dieselbe Vorauswahl steht in der Buchungsliste.

Die angezeigte Kategorie ist keine eigene Speicherart. Gespeichert bleibt
Einnahme, Ausgabe, Umbuchung oder Saldo-Korrektur. Angezeigt wird:

- Einnahme, Zinsen, Dividende, Ausgabe, Rückerstattung, Depotkauf,
  Depotverkauf, Sparplan, Umbuchung
- Eine Saldo-Korrektur bleibt eine Saldo-Korrektur.

Jedes davon hat ein eigenes Symbol. Dieselben Symbole stehen in den Listen für
Einnahmen und Ausgaben und bei den Buchungen auf der Home-Seite.

- Einnahme ist ein Geldschein, Ausgabe ein Einkaufswagen, Rückerstattung ein
  Pfeil zurück.
- Depotkauf ist ein steigender Chart, Depotverkauf ein fallender Chart.
- Sparplan und Umbuchung behalten ihre bisherigen Symbole.

Die Farbe von Depotkauf, Sparplan und Depotverkauf hängt vom Filter ab:

- Girokonto: Depotkauf und Sparplan sind rot, Icon und Betrag. Ein Verkauf ist
  grün. Unter dem Betrag steht die Differenz kleiner, grün wenn positiv und rot
  wenn negativ.
- Alle Konten: Depotkauf, Sparplan und der Verkaufsbetrag bleiben in der
  Textfarbe, auch das Icon. Nur die Differenz unter dem Verkauf ist rot oder
  grün.
- Depot: Depotkauf und Sparplan sind grün, Icon und Betrag. Ein Verkauf ist rot.

- Einnahme, Zinsen und Dividende bleiben grün, eine Ausgabe rot.
- Eine Rückerstattung bleibt in der Textfarbe, Icon und Betrag, und zeigt die
  ganze Summe.
- In der Einnahmen- oder Ausgabenliste ist die Kursdifferenz selbst der Betrag
  und trägt deren Farbe.
- Dort steht keine zweite Differenz darunter.

- Ein Sparplan erkennt man am Titel „Sparplan:“.
- Ein Depotkauf geht auf ein Depot, ein Depotverkauf kommt von einem Depot.
- Zinsen und Dividenden stehen in der Notiz als Typ Zinsen oder Typ Ertrag.

- Eine Umbuchung zwischen eigenen Konten heißt bei allen Konten Umbuchung.
- Ist genau ein Konto gewählt, ist sie dort eine Ausgabe, wenn das Geld das
  Konto verlässt, und eine Einnahme, wenn es ankommt.
- Depotkauf, Depotverkauf und Sparplan behalten ihre Kategorie, auch auf einem
  einzelnen Konto.
- Die Zählregeln bleiben dieselben: bei allen Konten zählt ein Depotverkauf nur
  mit der positiven Kursdifferenz als Einnahme und mit der negativen als
  Ausgabe.
- Auf dem verknüpften Girokonto zählt der volle Betrag.

- Die Detailansicht einer Umbuchung zeigt beide Seiten, den Abgang auf dem einen
  Konto und den Zugang auf dem anderen.
- Ein Depotverkauf zeigt zusätzlich immer Einkaufspreis, Verkaufspreis und
  Differenz.
- Beim Anlegen einer gewöhnlichen Buchung wählt das Plus zuerst die Kategorie,
  danach kommt nur dieses Formular.
- Depotkauf, Depotverkauf und Sparplan stehen in dieser Auswahl nicht, auch
  nicht beim Bearbeiten.
- Diese drei entstehen nur, wenn eine Depotposition angelegt, nachgekauft oder
  verkauft wird, oder wenn ein Sparplan angelegt wird.
- Öffnet man eine bestehende Buchung dieser Art, bleibt die Kategorie fest und
  lässt sich dort nicht umstellen.
- Ein Depotverkauf wird weiter als Umbuchung vom Depot auf das Konto
  gespeichert, damit die Kursdifferenz gilt.

Das Depot steht bei gewöhnlichen Buchungen, Fixkosten, Einnahmeprognosen,
Umbuchungsprognosen, variablen Kosten und Budgetpools nicht zur Auswahl. Nur
Depotkauf, Depotverkauf und Sparplan nutzen es, und dort nur auf der Depotseite.

### Rückerstattung

- Eine Rückerstattung ist eine eigene Kategorie.
- Sie braucht immer eine ursprüngliche Ausgabe.
- Die Verknüpfung liegt in den lokalen Einstellungen, nicht in der Buchung
  selbst.

- In der Buchungsliste steht die Rückerstattung mit ihrer ganzen Summe. Sie
  zählt nicht in den Einnahmentopf und erscheint nicht in der Einnahmenliste.
- Die ursprüngliche Ausgabe bleibt eine Ausgabe.
  - Unter ihrem Betrag steht der Rest, der noch zählt, kleiner und wie die
    Kursdifferenz bei einem Verkauf.
  - Eine Ausgabe von 100 € mit einer Rückerstattung von 30 € zählt als 70 €.
  - Mehrere Rückerstattungen werden addiert.
  - Übersteigt die Summe die Ausgabe, zählt die Ausgabe als null.
- Der Kontostand behält beide Bewegungen: die Ausgabe geht ab, die
  Rückerstattung kommt an.
- In der Detailansicht der Ausgabe stehen die verknüpften Rückerstattungen.
  In der Detailansicht der Rückerstattung steht die ursprüngliche Buchung.
- In der Detailansicht einer normalen Ausgabe legt ein Button eine
  Rückerstattung an, die schon mit dieser Ausgabe verknüpft ist.
  - Der Betrag wird dort eingegeben.
  - Weitere Rückerstattungen derselben Ausgabe bleiben möglich.
  - Eine Umbuchung, die auf einem einzelnen Konto wie eine Ausgabe aussieht,
    bekommt diesen Button nicht.
- Eine importierte Einnahme lässt sich als Rückerstattung mit einer früheren
  Ausgabe verknüpfen („Als Rückerstattung verknüpfen“). Eine Box „Vorschläge“
  zeigt Ausgaben mit demselben Empfängernamen oder an die IBAN, von der die
  Einnahme kam; darunter stehen in „Alle Ausgaben“ die übrigen des letzten
  Jahres, die neuesten zuerst. In der
  Detailansicht der Rückerstattung lässt sich die Verknüpfung wieder lösen.
- Eine Buchung aus einer Bankmitteilung wartet auf ihren Bankimport: Eine
  Zeile auf demselben Konto mit demselben Betrag, am selben Tag und mit
  demselben Namen oder derselben IBAN füllt die Mitteilungsbuchung (Titel,
  Notizen, Datum), statt doppelt zu buchen. Die Buchung behält ihre ID, damit
  bleiben alle Zuordnungen, Splits, Pools und Rückerstattungen (`NoticeBookings`).
- **PayPal-Konto:** Der PayPal-Aktivitäten-Export (CSV, unter Bankimport
  geöffnet) bucht abgeschlossene Euro-Zahlungen und Erstattungen auf ein Konto
  „PayPal“, das beim ersten Mal entsteht; Aufladungen von und Auszahlungen an
  eine Bank bleiben außen vor. Eine Kurzbefehle-Automation auf die
  Zahlungs-E-Mails von PayPal bucht jede Zahlung ebenfalls dort (Konto
  „PayPal“); der Export füllt diese Buchung später. Eine Lastschrift vom
  Girokonto an PayPal wird zur Umbuchung auf das PayPal-Konto, sobald dort eine
  Zahlung desselben Betrags von bis zu drei Tagen vorher steht; ihre Fixkosten,
  variablen Kosten, Splits, Pools und Rückerstattungen wandern zur Zahlung.
  Lastschriften ohne Zahlung bleiben Ausgaben (`PayPalAccount`, `PayPalCSV`,
  `PayPalMail`).
- **PayPal:** Buchungen mit PayPal als Gegenpartei heißen nach dem echten
  Empfänger aus dem Verwendungszweck („… Ihr Einkauf bei Netflix.com“ ergibt
  „Netflix.com (PayPal)“), beim Import und einmalig für ältere Buchungen; ohne
  genannten Empfänger heißt sie „PayPal“. Regeln und Fixkosten nutzen diesen
  Empfänger, nicht die gemeinsame PayPal-IBAN (`PayPalBookings`).
- Eine Buchung aus einem Bankimport behält alles, was die Person an ihr
  eingestellt hat, auch wenn derselbe Auszug erneut importiert wird:
  Rückerstattungen, Zuordnungen zu Fixkosten, Budgets und Einkaufszettel,
  Splits und gewählte Symbole wandern über den Import-Fingerabdruck auf die neu
  angelegte Buchung (`ImportCarryOver`). Eine Buchung, die zur Umbuchung
  geworden war, etwa eine PayPal-Lastschrift, bleibt eine Umbuchung.
- **Fixkosten aus einer Buchung:** Bei einer Ausgabe ohne Fixkosten listet „Als
  Fixkosten anlegen“ die Zahlungen an denselben Empfänger auf demselben Konto:
  dieselbe Empfänger-IBAN, wenn die Notizen eine tragen, sonst derselbe
  Empfängername. Beträge dürfen abweichen. Oben stehen alle Felder des
  normalen Fixkosten-Formulars, vorausgefüllt: Betrag, Konto und Tag aus der
  neuesten Zahlung, der Rhythmus aus den Abständen (monatlich, wenn unklar),
  die erste Fälligkeit aus der ältesten. Die Zahlungen stehen ganz unten; die
  gewählten werden verknüpft. Der Empfänger wird gespeichert, so dass spätere
  Importe seine neuen Buchungen den Fixkosten zuordnen, nur solange sie keine
  haben (`FixedCostFromBooking`). Buchungszeilen zeigen das Symbol ihrer
  Fixkosten oder variablen Kosten.

### Ausgaben teilen

- Eine Ausgabe lässt sich auf Personen aufteilen (Buchung › Ausgabe teilen).
  Der Anteil jeder Person wird eine Schuld „Bekomme ich“ unter Schulden,
  verknüpft mit der Ausgabe (`ExpenseSplit`, Link-Arten `splitShare` und
  `debtRepayment`). „Gleich aufteilen“ teilt den Betrag durch die Personen,
  plus eins, wenn man selbst mitträgt; übrige Cent bleiben bei einem selbst.
  Zusammen dürfen die Anteile den Betrag nicht übersteigen.
- **Was zählt:** Eine Ausgabe zählt in Budgets, im Zeitraum und im
  Ausgaben-Kalender mit Betrag − Rückerstattungen − offene Anteile. Ein Anteil
  ist offen, soweit ihn noch keine Rückzahlungsbuchung deckt. Die Buchung
  zeigt diesen Rest.
- **Rückzahlung:** Unter Schulden eine geteilte Schuld wischen und die
  Rückzahlung buchen. Sie ist eine neue Einnahme auf dem Konto der Ausgabe,
  der Ausgabe als Rückerstattung und der Schuld zugeordnet; ist der Anteil
  ganz zurückgezahlt, ist die Schuld beglichen. Die Rückzahlung verschiebt
  ihren Betrag vom offenen Anteil zu den Rückerstattungen, so zählt nichts
  doppelt, und sie ist keine Einnahme.
- Eine von Hand beglichene Schuld (etwa bar bezahlt) hält ihren Anteil
  weiter aus dem Budget heraus, denn er war nie die eigene Ausgabe.
- Schulden und beide Link-Arten liegen im vollen und im Finanz-Backup. Das
  Löschen einer Schuld entfernt ihren Anteil; die Aufräumroutine entfernt
  auch Links, deren Ausgabe oder Schuld fehlt.

### Umbuchungsprognosen

- Neben Einnahme- und Ausgabenprognosen gibt es Umbuchungsprognosen.
- Anlegen läuft über das Plus im Bereich Prognosen der Finanzansicht, nicht mehr
  über eine eigene Liste in Weitere Bereiche.
- Jede Prognose hat zwei Konten, beide ohne Depot, einen Betrag und einen
  Rhythmus.

- Termine des gewählten Zeitraums stehen im Bereich Prognosen über den
  Buchungen.
  - In der Einnahmenansicht nur die Zugänge, in der Ausgabenansicht nur die
    Abgänge.
  - Das gilt nur, wenn genau ein Konto gewählt ist.
  - Bei allen Konten und im Depot fehlt die Umbuchung in diesen Listen.
  - Ein Tipp öffnet die Detailansicht.
  - Dort kann die Prognose einer echten Buchung zugewiesen werden.
  - Ist ein Konto gewählt, bietet die Liste nur dessen Buchungen an.
  - Die Zuweisung gilt für den ganzen Zeitraum.
  - Die Termine bleiben sichtbar und werden ausgegraut.
  - Dieselbe Zuweisung gilt für Einnahmen, Fixkosten und den Einkaufszettel.
  - Bei variablen Kosten mindert jede Buchung nur den reservierten Rest, weitere
    Buchungen bleiben möglich.
  - Eine Buchung, die schon automatisch erkannt wird, zum Beispiel über die
    IBAN, ersetzt die Prognose weiter von selbst und graut sie ebenfalls aus.
  - Wischen löscht nur den einzelnen Termin, nicht die ganze Serie.
- Weist man die Prognose einer echten Umbuchung zu, ersetzt diese Buchung die
  Prognose für den ganzen Zeitraum. Die Termine bleiben ausgegraut stehen, die
  Buchung bleibt.
- In der Prognose des Kontostands bewegt ein offener Termin Geld vom einen Konto
  auf das andere.
  - Liegen beide Konten in der Ansicht, bleibt die Summe null.
  - Eine schon ersetzte, aber noch zukünftige Umbuchung zählt einmal mit ihrem
    echten Betrag.
  - Sparpläne und Depotkäufe sind davon ausgenommen.
- Auf einem einzelnen Konto zählt ein noch offener Termin zusätzlich als offene
  Einnahme, wenn das Geld dort ankommt, und als offene Ausgabe, wenn es von dort
  geht.
  - Im laufenden Zeitraum steht das unter Offen.
  - In einem zukünftigen Zeitraum steckt es im normalen Einnahmen- oder
    Ausgabenbetrag.
  - Termine vor dem Zeitraum liegen schon im Startsaldo und werden dort nicht
    noch einmal gezählt.
  - Eine echte Umbuchung, die der Prognose im Zeitraum zugeordnet ist, ersetzt
    die Termine.
- Bei allen Konten und im Depot zählen Umbuchungsprognosen nicht als Einnahme
  oder Ausgabe.
- Das Endsaldo bleibt Startsaldo plus Prognose-Differenz. Auf einem einzelnen
  Konto verschiebt die offene Umbuchung deshalb das Endsaldo.

### Variable Kosten

- **Im Buchungsformular** hält der Abschnitt „Direkte Zuordnung“ Fixkosten und
  Einkauf. Variable Kosten stehen immer im Split-Abschnitt: eine mit dem vollen
  Betrag, mehrere teilen ihn. Eine Kostenstelle mit allem wird direkt an der
  Buchung gespeichert, mehrere als Splits (`VariableShares`); eine einzelne
  folgt einem geänderten Betrag.
- **Automatische Zuordnung:** Eine variable Kosten kann IBANs und
  Empfängernamen führen. Eine neue Ausgabe aus Bankimport oder Mitteilung
  kommt zu ihr, wenn ihre Empfänger-IBAN dabei ist oder ihr Empfängername
  einen der Namen enthält („rewe“ passt zu „REWE Markt GmbH“), egal auf welchem
  Konto. Eine Regel gehört zu genau einer variablen Kosten; wird sie bei einer
  anderen gespeichert, wechselt sie dorthin. Nimmt eine auf einige Konten
  begrenzte variable Kosten eine Buchung eines anderen Kontos, kommt dieses
  Konto zu ihren Konten dazu. Die Empfängerregel einer Fixkosten geht vor. Nur
  Buchungen ohne Zuordnung werden angefasst; einzelne Buchungen lassen sich
  jederzeit von Hand umhängen oder lösen (`BudgetPayeeRules`,
  `BookingAutoAssign`).
- Regeln gelten auch rückwirkend: Beim Speichern wird jede bisherige Ausgabe
  ohne Zuordnung, die zu einer Regel passt, der variablen Kosten zugeordnet.
- Regeln können aus alten Buchungen kommen: „Aus Buchungen wählen“ listet jeden
  Abbucher einmal (seine Empfänger-IBAN, sonst seinen Namen ohne angehängten
  Ort) mit Anzahl und letzter Zahlung, durchsuchbar.
- Das Plus oben rechts in der Detailansicht einer variablen Kosten fügt
  einzelne Buchungen von Hand aus allen Ausgaben hinzu; eine gewählte Buchung
  wechselt hierher, auch wenn sie woanders zugeordnet war, und die Liste zeigt
  diese bisherige Zuordnung.
- **Zuordnungen prüfen:** Nach einem Bankimport listet ein Blatt die
  Buchungen, die die Regeln zugeordnet haben; jede kann ihre Zuordnung
  behalten oder andere Fixkosten, variable Kosten oder keine bekommen.
  Buchungen aus Mitteilungen erscheinen beim nächsten Öffnen der App,
  zugeordnet oder nicht. „Fertig“ leert die Liste, „Später“ behält sie
  (`AssignmentInbox`, nicht Teil eines Backups).
- Rechtswischen bearbeitet eine variable Kosten, Linkswischen löscht sie.
- Ein Tipp öffnet die Buchungen, die ihr im gewählten Zeitraum zugeordnet sind.
  Ist ein Konto gewählt, nur die Buchungen dieses Kontos. Der Zeitraum ist
  derselbe wie in der Finanzansicht.
- Beim Anlegen lassen sich mehrere Konten wählen. Der Monatsbetrag wird
  gleichmäßig aufgeteilt, Restcents auf die ersten Konten. Ohne Auswahl gilt
  der Betrag für alle Konten außer Depot.
- Alle Konten zeigen den vollen Betrag. Ein einzelnes Konto zeigt nur seinen
  Anteil, und die Zeile nur, wenn das Konto beteiligt ist.
- Die gewählten Konten liegen nicht im Datenmodell, sondern in den lokalen
  Einstellungen. So bleibt eine bestehende Datendatei lesbar.
- Ist eine zugeordnete Ausgabe teilweise erstattet, zählt bei den variablen
  Kosten nur derselbe Anteil.
- In der Prognose ersetzt eine zugeordnete Buchung den Zeitraum nicht.
  - Jede Buchung mindert den reservierten Betrag, weitere Buchungen können
    dazukommen.
  - Die Zeile bleibt sichtbar, bis der Rest null ist, und wird erst dann
    ausgegraut.
  - Eine ältere Zuweisung für den Zeitraum zählt dabei mit ihrem Buchungsbetrag,
    nicht als komplette Erledigung.
  - Ein gelöschter Termin bleibt ausgeblendet.

### Budgetpools

- **Automatische Zuordnung:** Ein Pool hat dieselben IBAN- und Namensregeln wie
  eine variable Kosten, getippt oder aus den Abbuchern alter Buchungen
  gewählt. Beim Speichern zählt jede bisherige Ausgabe, die passt und noch in
  keinem Pool ist, mit ihrem ganzen Betrag für den Pool; danach jede neue aus
  Bankimport oder Mitteilung. Pools sind eine eigene Ebene: Eine Buchung kann
  zugleich für einen Pool zählen und zu Fixkosten oder variablen Kosten
  gehören (`PoolPayeeRules`). Die Prüfung nach Import und Mitteilungen nennt
  den Pool.
- Das Plus oben rechts in der Detailansicht eines Pools verknüpft einzelne
  Buchungen von Hand.
- In der Detailansicht eines Pools oder einer variablen Kosten löst Linkswischen
  eine Buchung (die Buchung bleibt), Rechtswischen bearbeitet die Buchung
  selbst.

- Ein Pool hängt an keinem Konto, das Formular fragt nicht danach.
- Ein Tipp öffnet den Pool. Wischen nach rechts bearbeitet ihn, Wischen nach
  links löscht ihn.
- In der Detailansicht lässt sich eine bestehende Buchung zuordnen.
  - Es wird keine neue Buchung angelegt.
  - Die Buchung wird dem Pool im Zeitraum ihres Datums zugeordnet.
  - Mehrere können zugleich zugeordnet werden.
  - Das Lösen entfernt nur die Zuordnung.
- Es gibt keinen Starttag. Der Gehaltszeitraum ist der Kalendermonat, das
  Kalenderjahr das Kalenderjahr. Ein älterer Pool mit gespeichertem Starttag
  zählt diese Zuweisungen in dem Kalendermonat, in dem der alte Zeitraum
  beginnt.
- Die Option heißt skalierbar. Ist sie an und bleibt Geld übrig, wird dieser
  Rest in den nächsten Zeitraum mitgenommen. Ist sie aus, beginnt der nächste
  Zeitraum wieder mit dem Poolbetrag.
- Eine zugeordnete Buchung bleibt außerhalb des Pools unverändert. Der Pool
  zählt nur den zugeordneten Betrag in seinem eigenen Zeitraum.

### Ausgabengruppen

- Ein Tipp öffnet die Gruppe. Wischen nach rechts bearbeitet sie, Wischen nach
  links löscht sie.
- Positionen legt man nicht frei an. Der Gruppe werden bestehende Buchungen
  zugewiesen, auch mehrere auf einmal. Eine Buchung gehört zu einer Gruppe.
- Die Gruppe wirkt nur innerhalb der Ausgabengruppen. Außerhalb behält die
  Buchung Betrag, Kategorie und ihre Wirkung auf die Summen.
- Die Zuweisung liegt neben dem Datenmodell, damit eine bestehende Datendatei
  lesbar bleibt.
- In der Detailansicht einer Buchung steht eine Zuweisung zu einem Budgetpool,
  einer Ausgabengruppe, Fixkosten, variablen Kosten, einem Einkauf oder einer
  vergleichbaren Prognose. Die Buchung selbst bleibt unverändert.

### Einkaufszettel

- In der Finanzansicht steht **Geplant** ohne Plus und in der Textfarbe.
  **Angewendet** ist rot. Dieselben zwei Werte stehen oben in der
  Einkaufsliste für den gewählten Finanzzeitraum.
- Ein abgelaufener Zeitraum zeigt nur **Angewendet**: In ihm lässt sich nichts
  mehr planen.
- Wird der Prognose eine Buchung zugewiesen, zählt bei Angewendet der Betrag der
  Buchung, nicht der geplante Artikelbetrag.
  - Mehrere Buchungen werden addiert.
  - Ist der Artikel nur abgehakt und hat keine Buchung, zählt der Artikelbetrag.
  - Nicht abgehakte Artikel ohne Buchung bleiben bei Geplant.
- Die Zuweisung hakt den Artikel ab, in der Liste und in der Detailansicht.
  - Ein Tipp öffnet die Detailansicht.
  - Dort stehen die zugewiesenen Buchungen, und ein Tipp auf eine Buchung öffnet
    sie.
  - Rechtswischen bearbeitet den Artikel, Linkswischen löscht ihn.

### Home-Budget

- Das Budget auf der Home-Seite ist nicht dieselbe Summe wie die Finanzansicht.
- Ein Tipp öffnet die Aufschlüsselung, nicht die Finanzansicht.
- Dort stehen die Einnahmen, die Prognosen und die Buchungen, aus denen Gesamt
  und Verbraucht entstehen.
- Die Karte zeigt Gesamt, Verbraucht und Verbleibend. „Verbleibend“ statt
  „Offen“, damit es als noch verfügbares Budget gelesen wird und nicht als
  noch anstehende Kosten.

- Einnahmen sind nur fremde Eingänge. Die eigene IBAN, Dividenden, Zinsen und
  Rückerstattungen zählen nicht. Offene Gehaltsprognosen im Zeitraum zählen
  weiter.
- Verbrauch sind normale Ausgaben plus Aktienkäufe und Sparplan-Ausführungen.
  Eine erstattete Ausgabe zählt nur mit dem Rest. Andere Umbuchungen zählen
  nicht.
- Das Tagesbudget ist das verbleibende Budget geteilt durch die Tage bis zum
  nächsten Gehalt.

### Trade-Republic-Import

- Der Import ist vom Bankimport getrennt.
- In der Einrichtung kommt er nach dem Hauptkonto und nach dem optionalen CSV-
  oder CAMT-Import.
- Unter Einstellungen steht er in einem eigenen Abschnitt.
- Ein Zielkonto gibt es nur für CSV und CAMT.
- Ein PDF wird dort nicht automatisch erkannt.

Gelesen wird die Umsatzübersicht mit Datum, Typ, Beschreibung, Zahlungseingang,
Zahlungsausgang und Saldo.

- Handel verändert das Depot und das verknüpfte Girokonto.
- Saveback ist Cashback, kein Handel: Die Stücke kommen als Einnahme ins Depot,
  das Girokonto wird nicht belastet, und die Stücke haben keinen Einstand, wie
  ein Depotgeschenk. Die Sitzung liest Saveback wie einen Kauf, um die Stücke zu
  bestimmen, und schreibt es vor dem Kontoabgleich in Cashback um; Buchungen
  früherer Versionen werden beim Start umgeschrieben.
- Kartentransaktion ist eine Ausgabe des Girokontos. Eine Erstattung, die den
  Saldo erhöht, bleibt positiv.
- Ertrag und Zinsen sind Einnahmen des Girokontos, keine Depotbuchung.
- Eine Überweisung auf ein eigenes Konto wird nicht mehr automatisch eine
  Umbuchung. Nach dem Import von Trade-Republic-PDF oder Sparkasse-CAMT, auch
  in der Einrichtung, erscheint ein Dialog.
- Unter „Mögliche Umbuchung“ stehen Zeilen mit gleichem Betrag, bekannter IBAN
  und Datum im Abstand von höchstens drei Tagen. Der Schalter ist aus. Nur wenn
  er an ist, werden die beiden Seiten eine Umbuchung und die doppelte Buchung
  auf dem anderen Konto entfällt.
- Unter „Noch nicht gebucht“ stehen Zeilen an Tagen, an denen die Datei mehr
  Buchungen hat als das Konto, etwa zwei PayPal-Zahlungen mit unterschiedlicher
  End-to-End-Referenz.
  - Übernehmen ist an.
  - Unter „Ähnliche Buchungen“ stehen Treffer am letzten Buchungstag.
  - Der Bereich ist eingeklappt.
  - Ältere Tage, deren Anzahl schon stimmt, fallen ohne Nachfrage raus.
  - Aufklappen und anhaken übernimmt eine ähnliche Zeile trotzdem.
  - Der Kontostand wird erst nach Übernehmen gesetzt.
- Ein erneuter Import ersetzt den vorherigen Auszug dieses Girokontos und baut
  das verknüpfte Depot neu auf.

Damit die Kursdifferenz bereits vollständig verkaufter Papiere stimmt, muss der
Auszug nach einer Regeländerung neu importiert werden.

### Trade-Republic-Sitzung

- Eine manuelle Anmeldung kann Positionen aus der privaten Web-Sitzung ins Depot
  legen.
- Knock-outs, deren Titel nur Richtung und Basispreis nennt, etwa „Long
  126,3992 $“ oder „Short 27.342,4319 Pt.“, sind Derivate wie
  Faktor-Optionsscheine: Sie bewegen Geld und werden nicht als Aktien des
  Basiswerts gebucht, dessen Logo sie tragen. Vorher konnte so ein Handel als
  Kauf und Verkauf der Aktie erscheinen.
- Eine IPO-Zuteilung (`IPO_SUBSCRIPTION_ALLOCATION`) ist der Kauf zum
  Ausgabepreis mit Stückzahl, damit ein späterer Verkauf seinen Einstand hat.
  Eine Zeichnung, die nur Geld reserviert, bleibt eine Geldbuchung.
- Eine Anmeldung baut die Buchungen der vorigen Sitzung neu auf; falsche
  frühere Buchungen ersetzt also die nächste Anmeldung.
- Sie setzt die Menge und den Einstand, wenn die Sitzung ihn liefert.
- Die Rechnung oben ändert sich nicht.
- Der PDF-Import bleibt.
- Eine Aktualisierung läuft nur über den Knopf unter Finanzen.
- Andere Positionen bleiben stehen, wenn die Sitzung sie nicht nennt.

### Zeitraumsrückblick

- Der Rückblick zeigt den letzten abgeschlossenen Zeitraum des gewählten Modus.
- Ausgaben zählen nach Erstattungen. Ein Split zählt für sein Budget oder seinen
  Pool.
- Eine Buchung ohne Plan zählt als Sonstiges.
- Der Durchschnitt nutzt bis zu sechs frühere Zeiträume. Ein Zeitraum ohne
  Ausgaben in einer Kategorie zählt dort als null.

### Ausgaben-Kalender

- Die Ausgaben eines Tages sind die Summe seiner Ausgaben nach verknüpften
  Erstattungen, wie im Zeitraumsrückblick. Einnahmen, Umbuchungen und das
  Depot zählen nicht.
- Der Kontofilter gilt: ein Konto oder alle Konten.
- Die Färbung vergleicht einen Tag mit den übrigen Ausgabentagen des Monats
  nach Quartilen (nächster Rang): bis zur 25-%-Marke die hellste Stufe, über
  der 75-%-Marke die kräftigste. Ein Tag ohne Ausgaben bleibt fast leer. So
  lässt ein großer Tag wie die Miete nicht alle anderen verblassen.

### Abo-Erkennung

- Ein Vorschlag braucht mindestens drei Ausgaben an denselben Empfänger.
- Beträge dürfen bis zu 10 % vom mittleren Betrag abweichen.
- Jeder Abstand muss zu einem Rhythmus passen: 6 bis 8, 13 bis 15, 27 bis 34 oder
  358 bis 372 Tage.
- Ein Muster entfällt, wenn die letzte Zahlung älter als anderthalb Rhythmen ist
  oder Fixkosten mit diesem Empfänger bestehen.
- Die Vorschläge stehen eingeklappt oben in den Fixkosten.

### Fixkosten pro Jahr

- Jahresbetrag = ein Betrag × Abbuchungen pro Jahr: wöchentlich 52,
  zweiwöchentlich 26, monatlich 12, jährlich 1.
- Eine Position zählt, solange sie aktiv ist und ihre letzte Abbuchung heute
  oder später liegt. Endet sie innerhalb des Jahres, steht trotzdem der volle
  Jahresbetrag.
- Sparpläne zählen nicht mit; sie sind Sparen, keine Ausgabe.
- Der Monatsanteil ist die Jahressumme ÷ 12, auf ganze Cent gerundet.

### Vertragsfristen

- Felder: der Tag, an dem die (Mindest- oder laufende) Laufzeit endet, die
  Kündigungsfrist in Tagen, Wochen oder Monaten, um wie viele Monate sich der
  Vertrag verlängert (0 = er endet einfach) und wie viele Tage vor dem letzten
  Kündigungstag die Erinnerung kommt. Standard: ein Monat Frist, Verlängerung
  um 12 Monate, Erinnerung 14 Tage vorher. Ohne den Schalter hat eine Position
  keine Fristen; Sparpläne haben keine.
- Letzter Kündigungstag = Laufzeitende minus Kündigungsfrist.
- Ist dieser Tag vorbei, rückt das Laufzeitende um die Verlängerung weiter,
  bis sein letzter Kündigungstag heute oder später liegt. Ohne Verlängerung
  hat der Vertrag dann keine Frist mehr.
- Verlängerungen zählen vom eingetragenen Laufzeitende (Laufzeitende + n ×
  Verlängerung), damit ein Ende am 31. auf dem letzten Tag des Monats bleibt.
- Die Erinnerung ist eine Mitteilung um 9:00 Uhr am letzten Kündigungstag
  minus die Erinnerungstage, nur für aktive Fixkosten. Die Erinnerungen werden
  bei jedem Start und nach dem Speichern einer Fixkosten-Position neu geplant.

### Notgroschen in Monaten

- Monatskosten = Fixkosten pro Jahr ÷ 12 (Regel oben) + die Monatsbeträge
  aller variablen Budgets. Budgetpools zählen nicht, weil sie das Geld der
  variablen Budgets teilen.
- Monate = Stand des Notgroschens ÷ Monatskosten, eine Nachkommastelle; ein
  negativer Stand zählt als 0. Ohne geplante Kosten erscheinen keine Monate.
- Ampel: rot unter der Gelb-Schwelle, gelb von der Gelb- bis zur
  Grün-Schwelle, grün darüber. Standard 3 und 6 Monate, einstellbar unter
  Einstellungen › Finanzen; die Grün-Schwelle liegt nie unter der Gelb-Schwelle.

### Warnung bei Preiserhöhung

- Bucht ein Import oder eine Mitteilung Fixkosten über ihrem geplanten Betrag,
  sendet Lifify eine Mitteilung („Netflix ist teurer geworden: 15,99 € statt
  13,99 €“). Jeder neue Preis warnt einmal (`FixedCostPriceWatch`); die
  Fixkosten selbst bleiben, bis man sie von Hand anpasst.

### Dividenden

- Einnahmen vom Typ Ertrag zählen als Dividenden.
- Eine Dividende gehört über ihre ISIN zu einer Position, sonst über den Namen.
- Die Prognose wiederholt jede Zahlung der letzten zwölf Monate ein Jahr später:
  Zahlung ÷ damaliger Bestand × Bestand am neuen Datum.
- Der Bestand am neuen Datum enthält künftige Sparplan-Ausführungen.
- Eine nicht mehr gehaltene Position hat keine Prognose.
- Erwartete Dividenden des gewählten Zeitraums stehen als Einträge bei den
  Einnahmeprognosen.
- Mit dem Schalter „Dividenden in Einnahmeprognose“ (Einstellungen, Finanzen,
  Depot; standardmäßig aus) zählt jede erwartete Zahlung nach heute als
  geplante Einnahme: in den Einnahmen des Zeitraums, im prognostizierten Saldo
  und in den Ereignissen des Zeitraums.
- Eine erwartete Dividende zählt auf dem Konto der letzten Zahlung dieser
  Position, erscheint also nur, wenn dieses Konto in der Ansicht ist.

### Zinsprognose

- Schalter „Zinsprognose Verrechnungskonto“ unter Einstellungen, Finanzen,
  Depot; standardmäßig aus, Zinssatz 2,5 % pro Jahr, solange nicht geändert.
- Sie gilt für das Girokonto für Käufe, sonst für ein Konto namens Trade
  Republic.
- Der prognostizierte Monatsend-Stand dieses Kontos bekommt ein Zwölftel des
  Satzes, ausgezahlt am nächsten Monatsersten. Frühere Auszahlungen sind Teil
  späterer Stände, es entsteht also Zinseszins. Es zählen nur Auszahlungen nach
  heute; gebuchte Zinsen bleiben.
- Ein negativer Stand bekommt keine Zinsen.

### Renditeszenario

- Das Szenario ist standardmäßig aus und liegt unter Einstellungen, Finanzen,
  Depot.
- Ohne Szenario nutzen künftige Sparplan-Stücke den heutigen Kurs, und die Kurse
  bleiben gleich.
- Mit Szenario wachsen nur ETFs und nur in Zeiträumen nach dem laufenden.
- Jeder ETF nutzt seinen eigenen Jahresdurchschnitt aus 10 Jahren, sonst aus 5
  Jahren, sonst 3 %.
- Das Wachstum wird monatlich verzinst. Heutige Stücke wachsen ab heute, jeder
  künftige Sparplan-Betrag ab seiner Ausführung.
- Ein ETF wird aus den Marktdaten erkannt und lässt sich von Hand korrigieren.
- Hebel-ETFs nutzen ihre eigene Historie ohne Sonderrechnung.
- Für heute ist „Heute“ die Änderung seit dem Schlusskurs des vorigen
  Handelstags (`MarketDataService.previousClose`), in dieser Reihenfolge:
  Yahoos Vortageskurs, wenn Yahoo ihn schickt; sonst, wenn die letzte
  Tageskerze nicht von heute ist (in der Zeitzone der Börse), deren Schluss,
  weil heute noch nichts gehandelt wurde und die Änderung null ist; sonst der
  vorletzte Tagesschluss. Yahoos `chartPreviousClose` ist der Schluss vor der
  ersten Kerze des abgefragten Zeitraums und gilt deshalb nur, wenn der
  Zeitraum eine einzige Kerze hat; bei einer Reihe über Jahre wäre er ein Kurs
  von vor Jahren. Ohne Zeitzone der Börse wird der Tag der Kerze nicht
  verglichen.
- In einem künftigen Zeitraum zeigt das Depot den Gewinn gegenüber allem
  Eingezahlten: heutiger Einstand plus jeder Sparplan-Betrag bis zum
  Zeitraumende. „Seit Kauf“ ist der Prognosewert minus diese Summe. „Heute“ ist
  das Wachstum ab dem heutigen Wert plus dem neuen Geld. Ohne Szenario bleiben
  beide beim heutigen Gewinn, weil neue Stücke zum heutigen Kurs gekauft werden.
- Mit Szenario kauft jede künftige Sparplan-Ausführung eines ETFs zum Kurs,
  der für ihren Tag erwartet wird: heutiger Kurs, bis zu diesem Tag gewachsen.
  Eine spätere Ausführung kauft weniger Stücke. Ohne Szenario bleibt es der
  heutige Kurs.
- Die Details einer Position zeigen nur die Einzelpositionen bis zum gewählten
  Tag. In einem künftigen Zeitraum folgen die erwarteten Sparplan-Käufe als
  „Sparplan (Prognose)“.

### Rebalancing

- Depot › Weitere › Rebalancing setzt die Zielaufteilung auf einer Seite in
  drei Ebenen: ein Ziel je Anlageklasse (ETFs und Fonds, Aktien und
  Sonstiges, Krypto; `AssetClass`: Krypto an einer ISIN, die mit XF000
  beginnt, Fonds wie in der Tiefenanalyse erkannt, der Rest Aktien), ein Ziel
  je Land als Anteil am ganzen Depot und die Positionen jeder Klasse als 100 %
  der Klasse. Das gespeicherte Ziel einer Position ist Klassenziel × Anteil in
  der Klasse und bleibt so ihr Anteil am ganzen Depot (`ClassRebalancing`,
  `ClassSplit`).
- Ändert sich ein Klassenziel, werden ihre Positionen im bisherigen
  Verhältnis skaliert; ohne bisherige Ziele nach dem heutigen Wert. „Nach
  heutigem Gewicht verteilen“ macht das gezielt. Rundung geht an die größte
  Position, so dass die Teile das Klassenziel ergeben.
- „Positionen automatisch verteilen“ (`CountryWeighting.distribute`) setzt
  alle Positionsziele aus Klassen- und Länderzielen. Jede Klasse beginnt beim
  heutigen Gewicht. In 200 Runden wird jede Position mit
  Π (Länderziel ÷ erreichter Länderanteil)^(Anteil der Position an dem Land)
  multipliziert, je Runde auf 0,8–1,25 begrenzt, und jede Klasse wird wieder
  auf ihr Ziel skaliert. Die Klassenziele gelten also immer; nur die Aufteilung
  in einer Klasse rückt zu den Länderzielen. Länder ohne Ziel sind frei. Der
  Länderanteil einer Position kommt aus den ETF-Daten (Durchsicht) und bei
  Einzelaktien aus der ISIN; ein Fonds auf zwei Konten zählt einmal.
- Hinweise (`CountryWeighting.warnings`) nennen: Klassenziele, die nicht
  100 % ergeben, eine Klasse, deren Positionen nicht 100 % der Klasse ergeben
  (mehr als 0,1 Punkte daneben), Länderziele über 100 % zusammen und jedes
  Land, dessen Anteil mit der Zielaufteilung (Σ Positionsziel ×
  Länderanteil) um mehr als die Toleranz vom Ziel abweicht. Jede Länderzeile
  zeigt den heutigen Anteil und den Anteil mit der Zielaufteilung.
- Ohne gespeicherte Klassenziele ist ein Klassenziel die Summe der Ziele
  seiner Positionen; eine Aufteilung von vorher gilt also weiter. Der erste
  Anteil, der innerhalb einer Klasse eingetippt wird, speichert diese Summen
  vorher als Klassenziele (`ClassRebalancing.freezeClassTargets`); die Ziele
  selbst ändern sich dabei nicht. Sonst würde jeder gespeicherte Anteil das
  Klassenziel verschieben, auf das er sich bezieht. Die Zielfelder auf dieser
  Seite speichern, wenn die Eingabe endet (Return oder Feld verlassen), nicht
  bei jedem Tastendruck. Klassen-,
  Länderziele und Optionen sind Zeilen derselben Tabelle mit den Schlüsseln
  `class:<Klasse>`, `country:<ISO-Code>` und `option:<Name>`.
- Positionsziele werden je ISIN gespeichert (`Rebalancing`, Modell `StoredRebalanceTarget`, im
  Finanz-Backup als Verknüpfungsart `rebalanceTarget`), ein Fonds auf zwei Konten zählt
  also einmal.
- „Ausgleich ansehen“ öffnet eine eigene Seite mit Anker, dem Umschalter
  **mit Verkauf** oder **über Sparraten** und dem Ergebnis.
- **Toleranz:** Im Rahmen ist eine Position, solange |heutiger Anteil − Ziel|
  höchstens die Toleranz ist, 0,25 Prozentpunkte, wenn in Einstellungen ›
  Finanzen › Depot nicht anders gesetzt (0,05–5 Punkte, `RebalanceOptions.toleranceBasisPoints`).
- **Anker** (optional, `RebalanceOptions.anchor`): Die Anker-Position behält
  ihren Wert und legt das Ziel-Depot fest = Anker-Wert ÷ Anker-Ziel. Ohne Anker
  ist das Ziel-Depot der heutige Depotwert. Der Anker bekommt keinen Ausgleich.
- **Mit Verkauf:** Kaufen (grün) = Zielanteil × Ziel-Depot − Positionswert,
  Verkaufen (rot) umgekehrt, für jede Position außerhalb der Toleranz, mit den
  Summen aus Käufen und Verkäufen. Werte von heute; Gebühren und Steuern sind
  nicht enthalten.
- Eine Position ohne Ziel zählt als 0 %, sobald es ein Ziel gibt. Ohne Ziele
  weicht nichts ab. Der Link im Depot zeigt, wie viele Positionen abweichen.
- Solange es kein Ziel gibt, erklärt ein Hinweis die Seite, und „Heutige
  Aufteilung als Ziel übernehmen“ füllt jedes Feld mit dem heutigen Anteil;
  Rundung wird bei der größten Position ausgeglichen, die Summe ist also genau
  100 % (`Rebalancing.currentSplit`).
- **Über Sparraten** (`SavingsRebalance`) rechnet je Woche: das Höchste, was
  pro Woche gespart wird, W (eingetragen; leer = heutige aktive Pläne,
  Monatskosten ÷ 4, weil Trade Republic einen Wochenplan viermal im Monat
  ausführt). ETFs werden immer bespart, Aktien und Krypto je per Schalter.
  Positionen anderer Klassen behalten ihren Wert und werden als nicht bespart
  genannt.
  - Das Bezugsdepot nach k Wochen ist (Wert der Positionen mit Ziel + k × W) ÷
    ihre Zielsumme, mit Anker (Anker-Wert + k × Anker-Rate) ÷ Anker-Ziel. Die
    Anker-Rate wird eingetragen und zuerst von W genommen.
  - Wochen k = das kleinste k (bis 520), bei dem das fehlende Geld aller
    besparten Positionen, Σ max(0, Ziel × Depot(k) − Wert), in k × (W −
    Anker-Rate) passt. Monate = k ÷ 4, aufgerundet.
  - Bis dahin bekommt jede besparte Position ihren Anteil am fehlenden Geld
    pro Woche; die Raten ergeben zusammen W − Anker-Rate, auf Cent nach den
    größten Resten gerundet. Positionen über ihrem Ziel bekommen nichts und
    werden verdünnt. Danach folgt das Geld der Zielaufteilung.
  - Heutige Kurse ohne Kursentwicklung; gespeichert werden nur die Optionen,
    die Pläne bleiben, wie sie sind.

### Was wäre wenn beim Sparplan

- Sparpläne › ein Plan › Was wäre wenn (`SavingsPlanWhatIf`) vergleicht den
  Plan, wie er ist, mit einem Testbetrag und auf Wunsch einer begrenzten
  Laufzeit, nach 1, 5, 10, 20 oder 30 Jahren: Eingezahlt, Wert und
  Unterschied.
- Ausführungen bis zum Prognosetag = ganze Ausführungen in den Laufzeitmonaten
  (Rhythmus × Monate ÷ 12). Ohne Renditeszenario kauft jede Ausführung zum
  heutigen Kurs, also Wert = heutiger Wert + Eingezahltes (Regel der
  Depot-Prognose). Mit eingeschaltetem Szenario und einer Position, die als
  ETF zählt, wachsen der heutige Wert und jede Ausführung ab ihrem Monat
  monatlich verzinst bis zum Prognosetag.
- Gespeichert wird nichts. „Betrag übernehmen“ schreibt nur den Testbetrag in
  den Plan; die Laufzeit bleibt ein Test, weil Pläne kein Enddatum haben.

### Vergleich mit dem MSCI World

- Depot › Vergleich mit MSCI World (`DepotBenchmark`) vergleicht die
  zeitgewichtete Rendite des Depots mit dem MSCI World über 1 Monat, das
  laufende Jahr, 1, 3 oder 5 Jahre: zwei Zahlen, ihr Abstand in Punkten und
  zwei Kurven.
- Zeitgewichtet: An jedem Handelstag des Index ist der Tagesfaktor (Depotwert
  − an dem Tag bewegter Wert) ÷ Vortageswert; die Faktoren werden verkettet.
  Der bewegte Wert ist die an dem Tag gekauften (minus verkauften) Stück ×
  Schlusskurs des Tages, nicht das gezahlte Geld. So ist ein Kauf, ein
  Verkauf, ein geschenkter oder Cashback-Anteil oder ein Kauf über dem
  Schlusskurs weder Gewinn noch Verlust. Nur ohne jeden Schlusskurs zählt das
  gezahlte Geld. Der Vergleich beginnt am ersten Tag des Zeitraums, an dem das
  Depot einen Wert hat.
- Depotwert = Σ gehaltene Stück × letzter gespeicherter Schlusskurs der
  Position. Eine Position ohne Schlusskurs wird mit ihrem Kaufkurs bewertet.
- Den MSCI World misst der iShares Core MSCI World auf Xetra (Yahoo-Symbol
  `EUNL.DE`, in Euro, Dividenden wieder angelegt), beim Öffnen für fünf Jahre
  geladen und nicht gespeichert. Sein Faktor ist Kurs ÷ erster Kurs des
  Zeitraums.
- Grenzen: Verkaufte und gelöschte Positionen haben keine Käufe mehr und
  fehlen; Ausschüttungen aufs Girokonto verlassen das Depot und zählen nicht.

### Kostenquote

- Depot › Kostenquote listet die Fonds (erkannt wie in der Tiefenanalyse) mit
  einem Prozentfeld für ihre laufenden Kosten (TER). Beim Öffnen fragt Lifify
  für jeden Fonds ohne Quote das Fondsprofil von Yahoo Finance ab (die vom
  Anbieter gemeldete Quote, dann die Netto-Quote, dann die Kennzahlen; bis zu
  vier Börsenplätze der ISIN) und speichert, was es findet
  (`FundCostFetcher`). Eine eingetippte Quote wird nie überschrieben; für
  viele kleinere Themen- und Xtrackers-Fonds kennt Yahoo keine Quote, sie
  bleiben zum Eintragen offen. Sie wird je ISIN gespeichert (Verknüpfungsart `fundCostRatio`, im
  Finanz-Backup); Werte außerhalb von 0–10 % werden nicht gespeichert.
- Jahreskosten eines Fonds = heutiger Wert × Quote. Gewichtete Quote = Σ Wert ×
  Quote ÷ Σ Wert über die Fonds mit Quote; Fonds ohne Quote werden genannt und
  zählen in keiner der beiden Zahlen. Einzelaktien haben keine Quote.
- Die Kosten werden im Fonds bezahlt und nicht gebucht.

### Tiefenanalyse des Depots

- Ein Fonds trägt zu jedem Einzelwert Positionswert × Hebel × Gewicht bei.
- Der Anteil eines Unternehmens ist sein Direktbestand plus sein Teil aus jedem
  Fonds, geteilt durch den Depotwert.
- Einzelwerte werden über ISIN, dann Ticker, dann normalisierten Firmennamen
  zusammengeführt, sodass Aktiengattungen wie Alphabet A und C ein Unternehmen
  sind.
- In der Liste stehen Einträge unter 0,1 % des Depots zusammen unter Sonstige.
  Die Grafik fasst alles unter 0,5 % zusammen.
- Ein Fonds wird zuerst über seine ISIN gefunden, damit auch Broker-Namen ohne
  Anbieter passen, sonst über den Namen.
- Quellen sind die offiziellen Dateien von Xtrackers, VanEck und iShares. Die
  iShares-Dateien kommen vom Produktdatendienst von BlackRock.
- Ein 2x-ETF zählt doppelt, die Summe kann also über 100 % liegen.
- Index-ETFs ohne eigene Datei nutzen einen Fonds auf denselben Index. Bei
  Swap-ETFs ist nur der Index aussagekräftig.
- Ein Fonds ohne Daten bleibt ein Eintrag, bis eine Datei importiert wird.

### Länder, Sektoren und Währungen

- Die Tiefenanalyse teilt das Depot nach Firmen, Ländern, Sektoren oder
  Währungen auf. Ein Fonds trägt Wert × Hebel × Gewicht jedes Einzelwerts zu
  dessen Land, Sektor oder Währung bei, so wie die Bestandsliste sie nennt.
- Spalten werden an ihrer Überschrift erkannt: Land (Country, Land, Standort,
  Location), Sektor (Sector, Sektor, Branche, Industry), Währung (Currency,
  Währung, Marktwährung). Eine leere Zelle oder ein Strich zählt als ohne
  Angabe.
- Eine Einzelaktie zählt mit dem Land ihrer ISIN (Land des Emittenten; eine
  chinesische Firma mit Sitz auf den Kaimaninseln zählt also dort) und mit
  Sektor und Währung von Yahoo Finance. Sie werden beim Öffnen der
  Tiefenanalyse oder beim Aktualisieren der ETF-Daten geladen, gesendet wird
  nur die ISIN, gespeichert in einer Cache-Datei außerhalb des Backups
  (`SecurityProfileStore`). Krypto (ISIN beginnt mit XF000) ist in allen drei
  Aufteilungen ein eigener Eintrag „Krypto“.
- Fonds ohne Bestandsliste, Einzelwerte ohne die Spalte und der Teil eines
  Fonds, den seine Liste nicht abdeckt, stehen unter „Ohne Angabe“; die Summe
  bleibt so das Depot.
- Fonds, deren Datei diese Spalte nicht hat, stehen unter der Liste. Vor 0.7.0
  gespeicherte Dateien bekommen die Spalten mit der nächsten wöchentlichen
  oder einer manuellen Aktualisierung.
- Ländernamen aller Anbieter werden einem ISO-Code zugeordnet (englische und
  deutsche Ländernamen und bekannte Schreibweisen wie „Vereinigte Staaten von
  Amerika“ oder „Großbritannien (UK)“) und in der App-Sprache gezeigt
  (`CountryNames`). Sektornamen werden den elf GICS-Sektoren zugeordnet
  (`SectorNames`); ein Name, der zu keinem passt, etwa eine Unterbranche,
  bleibt, wie er ist.
- Aktualisieren und eigene Dateien laden liegt unter Einstellungen ›
  Finanzen › ETF-Daten; das Depot lädt sie nur einmal pro Woche von selbst.

### Überschneidung der ETFs

- Für zwei Fonds ist die Überschneidung die Summe des kleineren Gewichts über
  alle Firmen. Firmen werden wie in der Tiefenanalyse zusammengeführt (ISIN,
  Ticker, Name).
- 100 % heißt gleiche Firmen mit gleichen Gewichten, 0 % keine gemeinsame
  Firma. Der Bildschirm listet jedes Paar von Fonds mit Bestandsdaten, das
  größte zuerst, eingestuft als stark (ab 50 %), mittel (ab 20 %) oder gering;
  Paare unter 1 % werden gezählt, aber ausgeblendet. Ein Paar klappt auf zu
  den Firmen, die beide Fonds halten, der größte gemeinsame Teil zuerst, mit
  dem Gewicht der Firma in jedem Fonds (`FundOverlap.sharedCompanies`); diese
  gemeinsamen Teile ergeben zusammen die Überschneidung. Der Link erscheint ab
  zwei solchen Fonds in der Tiefenanalyse unter der Ansichtswahl und über der
  Tabelle der Anteile.
