# Fizz Sort Worker

Remote settings, install counts, push announcements and a Telegram admin panel (in Persian), on one Cloudflare Worker.

## How a request is trusted

1. **App Attest.** Apple vouches once for a key created in the device's Secure Enclave. Later requests carry an assertion signed by that key over the exact parameters and a single-use challenge. Registering a push token requires it, with no fallback.
2. **HMAC-SHA256** over `event|uuid|timestamp`, with a 5-minute window and a constant-time compare. Used for remote settings, so the Simulator still works.
3. **AES-256-GCM** on the response. The app discards anything that will not decrypt and keeps its cached settings.

Layers 2 and 3 share `APP_SECRET` with the app. It can be extracted from the binary, so it is not treated as real authentication.

The admin panel accepts only requests carrying Telegram's secret header. Without `TELEGRAM_WEBHOOK_SECRET` every update is refused, and without `OWNER_TELEGRAM_ID` nobody is the owner.

## Deploy

```bash
cp wrangler.toml.example wrangler.toml
npx wrangler kv namespace create FIZZSORT_KV   # put the id in wrangler.toml
npx wrangler queues create fizzsort-push
npx wrangler queues create fizzsort-push-dlq
```

Fill in the rest of `wrangler.toml`, then set the secrets. Wrangler prompts for each value, so nothing lands in your shell history.

```bash
npx wrangler secret put APP_SECRET                # same value as Secrets.swift
npx wrangler secret put BOT_TOKEN                 # from @BotFather
npx wrangler secret put TELEGRAM_WEBHOOK_SECRET   # e.g. from: openssl rand -hex 32
npx wrangler secret put OWNER_TELEGRAM_ID         # your numeric Telegram id
npx wrangler secret put APNS_PRIVATE_KEY          # contents of AuthKey_*.p8
npx wrangler deploy
```

Connect the bot once. Put the values in shell variables first, so they stay out of your history:

```bash
read -rs BOT_TOKEN
read -rs TELEGRAM_WEBHOOK_SECRET
read -r WORKER_URL
curl "https://api.telegram.org/bot$BOT_TOKEN/setWebhook" \
  --data-urlencode "url=$WORKER_URL" \
  --data-urlencode "secret_token=$TELEGRAM_WEBHOOK_SECRET"
```

## Testing from Xcode

Builds run from Xcode get development App Attest keys, which production refuses. Set `APP_ATTEST_ALLOW_DEV = "true"` on a separate test Worker, and keep it `"false"` on the live one.
