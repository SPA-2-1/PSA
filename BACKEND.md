# PSA: Supabase Auth + existing wallet + SePay

## 1. Supabase SQL
Project schema already contains:
- profiles.id: BIGINT IDENTITY BY DEFAULT
- profiles.auth_user_id: UUID
- wallet_topups and wallet_transactions

Run in SQL Editor, in this order:
1. supabase/migrations/001_psa_wallet.sql
2. supabase/migrations/002_secure_sepay_topup.sql

These migrations are additive and do not replace profiles or wallet tables. The wallet balance is calculated from wallet_transactions; successful top-ups create one ledger row. Do not run older versions that create a separate profiles UUID table or a separate topups table.

## 2. Auth
The UI uses username/password mapped to the internal alias username@users.psa.app. In Authentication → Providers → Email, turn off Confirm email for this username-only flow. An internal alias cannot receive verification email. If email verification is required, change signup to collect a real email.

## 3. Bank QR
In assets/config.js, set PAYMENT.BANK_ID, BANK_NAME, ACCOUNT_NO, ACCOUNT_NAME. Never put a service-role key in browser code.

## 4. Deploy webhook
Deploy:
```sh
supabase functions deploy psa-topup-webhook --project-ref egkvdhjgoadkelldhwpa
supabase secrets set SEPAY_WEBHOOK_API_KEY=<YOUR_SEPAY_WEBHOOK_API_KEY> --project-ref egkvdhjgoadkelldhwpa
```
Set the SePay incoming-transfer webhook URL to:
`https://egkvdhjgoadkelldhwpa.supabase.co/functions/v1/psa-topup-webhook`
Use JSON and API Key authentication. Keep the API key only in Supabase Secrets and SePay settings.

## 5. Test before live use
Create a test account, create a top-up, send a matching incoming test event, verify one topup and one wallet_transactions row. Replay the same SePay event and verify no second credit. Do not accept live deposits until webhook logs and ledger behavior have been verified.
