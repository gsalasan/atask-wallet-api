# Wallet API

Internal wallet / ledger API built with **Ruby on Rails 8.1 (API mode)** and **PostgreSQL**, written for the Atask Ruby on Rails take-home test.

Every entity (`User`, `Team`, `Stock`, or anything that includes `Walletable`) owns exactly one wallet. Money movements are append-only ledger rows (`Credit`, `Debit`, `Transfer`, via Single Table Inheritance). **A wallet's balance is never stored: it is always the sum of its ledger rows.**

- Ruby 4.0.5, Rails 8.1, PostgreSQL 17
- **No gems added** beyond a fresh `rails new --api --minimal` (rails, pg, puma, debug)
- Auth is implemented from scratch (no bcrypt/devise/jwt gems)
- `lib/latest_stock_price`: gem-style client for the RapidAPI "Latest Stock Price" API (Net::HTTP only)

## Requirements checklist

| Requirement | Where |
|---|---|
| Every entity has its own wallet | `Wallet` (polymorphic `owner`) + `Walletable` concern |
| Credit/debit requests are records in the DB | `transactions` table, one immutable row per operation |
| Validations on required fields and source/target wallet (Credit: source nil, Debit: target nil) | `Credit`, `Debit`, `Transfer` models **and** a PostgreSQL CHECK constraint |
| Records created inside DB transactions (ACID) | `Wallets::*` service objects wrap `ActiveRecord::Base.transaction` and lock the source wallet |
| Balance computed by summing records | `Wallet#balance_cents` (no balance column) |
| STI / design pattern | STI for transaction types, service objects for operations, concern for wallet ownership |
| Own sign-in, no external gem | `PasswordHasher` (PBKDF2 via OpenSSL), `Session` + Bearer token |
| `LatestStockPrice` library in `lib/` (gem style) | `lib/latest_stock_price/`, plus `latest_stock_price.gemspec` |

## Setup

```bash
bundle install
bin/rails db:create db:migrate db:seed
bin/rails test
bin/rails server
```

Requires a running PostgreSQL (the default `database.yml` connects through the local socket as your OS user).

Note: use Rails 8.1.4 or newer (the Gemfile allows it). Rails 8.1.3 combined with the `json` 3.x gem fails to parse JSON request bodies; if you must stay on 8.1.3, add `gem "json", "< 3.0"`.

Seed users (development only): `alice@example.com`, `bob@example.com`, `carol@example.com`, all with password `password123`. Alice and Bob are members of the team "Engineering".

### Stock prices (RapidAPI)

```bash
export RAPIDAPI_KEY=your-rapidapi-key   # or: bin/rails credentials:edit  (rapidapi: { key: ... })
```

Without a key the stock endpoints answer `503 stock_prices_not_configured`; everything else works. The library is fully covered by tests with a fake transport and a local TCP server, so the test suite never needs a key or internet access.

## Design

### Data model

```text
users --< memberships >-- teams        stocks
  \_____________  _____________/_________/
                \/  polymorphic owner (unique per owner)
              wallets
         ^                ^
 source_wallet_id   target_wallet_id
         \_______  _______/
                 \/
            transactions (STI on `type`)
```

| Type | `source_wallet` | `target_wallet` | Meaning |
|---|---|---|---|
| `Credit` | must be nil | required | money in (deposit) |
| `Debit` | required | must be nil | money out (withdrawal) |
| `Transfer` | required | required, different | money between wallets (one row) |

### Key decisions

- **Integer cents, single currency.** `amount_cents` is a `bigint`; the API rejects decimals and strings that are not integers. No float rounding anywhere. Multi-currency would add a `currency` column on wallets and forbid cross-currency transfers.
- **No stored balance.** `balance = SUM(incoming) - SUM(outgoing)`, as the task requires. It cannot drift from the ledger. For very large ledgers, add periodic balance snapshots and sum only the rows after the latest snapshot.
- **Transfers are one row** with both wallets, so a transfer can never be half-recorded.
- **Defense in depth:** model validations give friendly errors; CHECK constraints (`amount_cents > 0`, type-vs-wallet rules, source != target) and foreign keys protect the data even if validations are bypassed (`insert_all`, raw SQL, console).
- **Immutable ledger:** persisted transactions are read-only. Corrections are new, reversing rows.
- **Concurrency:** services run inside `ActiveRecord::Base.transaction` and lock the **source** wallet with `SELECT ... FOR NO KEY UPDATE` before the balance check, so two parallel withdrawals cannot spend the same money. `FOR NO KEY UPDATE` (instead of `FOR UPDATE`) is deliberate: inserting a ledger row takes `FOR KEY SHARE` on the referenced wallets, which conflicts with `FOR UPDATE` and makes opposite transfers (A to B and B to A) deadlock. The test suite includes threaded tests for both cases (verified: plain `FOR UPDATE` deadlocks, `FOR NO KEY UPDATE` does not).
- **Authorization:** a user can read and spend from their own wallet and the wallets of teams they belong to. `Stock` wallets are not controlled by anyone: they can only receive. Any wallet can be a transfer target (`GET /api/v1/wallets/directory` lists ids). Wallets the user may not touch respond `404`.

### Authentication without gems

`has_secure_password` and the Rails 8 authentication generator both require the `bcrypt` gem, which the task forbids. Instead:

- Passwords: PBKDF2-HMAC-SHA256 (`OpenSSL::KDF`, Ruby stdlib), 600,000 iterations, 16-byte random salt, constant-time comparison. The iteration count is stored in the digest so it can be raised later. The same code path runs for unknown emails to equalise timing.
- Sessions: a `sessions` table with a random 256-bit token sent as `Authorization: Bearer <token>`. Only the SHA-256 digest of the token is stored. Sessions expire after 24 hours and sign-out deletes them.
- Trade-off: bcrypt/argon2 are the more common choice in production; PBKDF2 was chosen because it needs no dependency.

### `LatestStockPrice` library

```ruby
LatestStockPrice.configure { |c| c.api_key = ENV.fetch("RAPIDAPI_KEY") }

LatestStockPrice.price(identifier: "RELIANCE")                    # GET /price?Identifier=RELIANCE
LatestStockPrice.price(indices: "NIFTY 50")                       # GET /price?Indices=NIFTY%2050
LatestStockPrice.prices(identifiers: %w[RELIANCE TCS])            # GET /prices?Identifier=RELIANCE%2CTCS
LatestStockPrice.price_all                                        # GET /priceAll
```

- Layout: `version.rb`, `errors.rb`, `configuration.rb`, `transport.rb` (the only code touching `Net::HTTP`), `client.rb`; loadable without Rails (`ruby -r./lib/latest_stock_price`) and buildable with `gem build latest_stock_price.gemspec`.
- Errors: `ConfigurationError`, `InvalidRequestError`, `ConnectionError` (timeouts, DNS, TLS), `ApiError` with `AuthenticationError` (401/403), `NotFoundError`, `RateLimitError` (429), `ServerError` (5xx). The HTTP layer maps them to 503/400/504/502/429.
- Host `latest-stock-price.p.rapidapi.com`, headers `X-RapidAPI-Key` and `X-RapidAPI-Host`. The endpoint names (`price`, `prices`, `priceAll`) and the `Indices` / `Identifier` query parameters come from the public RapidAPI listing and tutorials. I could not verify the exact semantics of `prices` against a live subscription, so `prices` sends a comma separated `Identifier` list; this lives in one method of `client.rb` if it needs adjusting.

## API

Base path `/api/v1`. All endpoints except sign-in need `Authorization: Bearer <token>`. Errors look like `{"error": {"code": "...", "message": "...", "details": {...}}}`.

| Method and path | Description |
|---|---|
| `POST /session` | sign in with `email`, `password` |
| `DELETE /session` | sign out |
| `GET /wallets` | wallets I can use (mine + my teams) with balances |
| `GET /wallets/directory` | every wallet (id and owner, no balance) |
| `GET /wallets/:id` | one wallet with balance |
| `GET /wallets/:id/transactions` | history, newest first (`limit`, `before_id`) |
| `POST /wallets/:id/deposit` | `amount_cents`, `description` (creates a `Credit`) |
| `POST /wallets/:id/withdraw` | `amount_cents`, `description` (creates a `Debit`) |
| `POST /wallets/:id/transfer` | `target_wallet_id`, `amount_cents`, `description` (creates a `Transfer`) |
| `GET /stock_prices/price` | `identifier` and/or `indices` |
| `GET /stock_prices/prices` | `identifiers` (comma separated), optional `indices` |
| `GET /stock_prices/price_all` | all stocks |

Example session:

```bash
BASE=http://localhost:3000/api/v1

TOKEN=$(curl -s -X POST $BASE/session -H 'Content-Type: application/json' \
  -d '{"email":"alice@example.com","password":"password123"}' | jq -r .token)

curl -s $BASE/wallets -H "Authorization: Bearer $TOKEN" | jq

# deposit 25.00 (amounts are integer cents)
curl -s -X POST $BASE/wallets/1/deposit -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' -d '{"amount_cents":2500,"description":"top up"}' | jq

# withdraw
curl -s -X POST $BASE/wallets/1/withdraw -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' -d '{"amount_cents":1000}' | jq

# transfer to another wallet (ids from /wallets/directory)
curl -s -X POST $BASE/wallets/1/transfer -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' -d '{"target_wallet_id":5,"amount_cents":30000}' | jq

# history
curl -s "$BASE/wallets/1/transactions?limit=10" -H "Authorization: Bearer $TOKEN" | jq

# stock prices (needs RAPIDAPI_KEY on the server)
curl -s "$BASE/stock_prices/price?identifier=RELIANCE" -H "Authorization: Bearer $TOKEN" | jq
curl -s "$BASE/stock_prices/prices?identifiers=RELIANCE,TCS" -H "Authorization: Bearer $TOKEN" | jq
curl -s "$BASE/stock_prices/price_all" -H "Authorization: Bearer $TOKEN" | jq
```

## Tests

`bin/rails test` runs models (validations, STI rules, DB constraints, immutability, balance), service objects, concurrency (threads against real PostgreSQL), the `LatestStockPrice` library (fake transport, plus a local TCP server for the real `Net::HTTP` path) and the HTTP API (authentication, authorization, validation errors, pagination, stock price error mapping).

## Known limitations and next steps

- No idempotency keys on write endpoints (a retried POST creates a second row). Next step: an `Idempotency-Key` header with a unique index.
- Single currency; no per-wallet limits; no admin role (seeds create users, there is no sign-up by design).
- Balance is computed on read. For large ledgers, add balance snapshots.
- No rate limiting on sign-in (Rails 8 `rate_limit` needs a real cache store configured).
- `UPDATE`/`DELETE` on `transactions` is blocked at model level; a production setup would also revoke those privileges from the application database role.
