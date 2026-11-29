# DoraHacks form — copy field by field

Copy each block into the field with the same name on dorahacks.io → Even Realities hackathon → Submit BUIDL.

---

## BUIDL name

TeleGift Glance

## Logo / cover

`release/cover.jpg` (1920×1080) — or `release/logo.png` (512×512) where a square logo is asked.

## Vision (short description, one or two sentences)

Underpriced Telegram Gifts appear right on your Even G2 glasses. Hold to send the deal to your Telegram, buy in two taps — no more staring at your phone all day.

## Category / tags

Messaging, Telegram, Glasses app, NFT, Trading signals

## Track

01 · Messaging (Telegram). Also applying for: Best Telegram integration.

## GitHub repository

https://github.com/adalat777/Telefeed-gifts-g2

## Demo link (works in any browser, no glasses needed)

https://adalat777.github.io/Telefeed-gifts-g2/?demo

## Demo video

https://youtu.be/rYmDRrlaFl4

## Telegram bot

https://t.me/telefeedgifts_ai_bot

## Details (the long description — paste as Markdown)

### The problem
Telegram Gifts are collectible NFT gifts that people buy and resell on Telegram Market, MRKT, Portals, Tonnel and on-chain marketplaces. Telegram Market alone has about 16,000 sales a day. The rare good deals — a gift listed far below what the same model and backdrop usually sells for — are bought within seconds or minutes. To catch them, a trader keeps a phone in hand and refreshes marketplaces all day.

### Who it is for
Telegram Gift flippers who want to catch good listings without staring at their phone — at work, on a walk, or on the beach.

### How it works
1. Our data engine (TeleFeed) watches new listings on 7 marketplaces and compares each one with the sales history of the same model + backdrop (4.4M past sales, fake and outlier sales removed).
2. A listing at least ×1.75 cheaper than the top clean sale becomes a signal.
3. **Read** — the freshest signal appears on the G2 lens: the animated gift, `↗ N×`, the resell estimate, how far below market, the price in Stars or GRAM with dollars, the marketplace and how fresh it is. Swipe to flip deals. **Tap** opens the full info: rarity and floors, all past sales of this model + backdrop, and who sells the same gift right now.
4. **Write — one gesture: hold.** Our bot @telefeedgifts_ai_bot sends the deal to your own Telegram chat with a big gift preview and buttons **Open gift**, **Open in TeleFeed**, **Price chart**, **Watch**. You buy in Telegram in two taps. **Double tap** — the bot watches the lot and writes when it gets cheaper or is sold.
5. Pairing is one step: the glasses show a 6-digit code, you send it to the bot. No logins or passwords on the glasses.

### Telegram integration
- Bot API: pairing by code, deals delivered with a large preview and inline buttons; `/settings` (minimum ×, minimum profit, marketplaces, quiet hours, animation) and `/collections` decide what reaches the glasses.
- **Open in TeleFeed** opens our Telegram Mini App right on the gift's full info.
- Inline mode: `@telefeedgifts_ai_bot <gift>` in any chat shares a live deal with the sender's referral link.
- Listings come from Telegram itself through the official MTProto API.

### Try it in 2 minutes
1. Open https://adalat777.github.io/Telefeed-gifts-g2/?demo — the real lens app with live deals. Keys: ↑ / ↓ swipe, Enter tap, D double tap, H hold.
2. Press H on a deal — the lens shows a 6-digit code; send it to @telefeedgifts_ai_bot. Then H sends the deal to your Telegram.
3. In Telegram tap **Open in TeleFeed**, or send `/settings`.

### Technology
- Glasses app: TypeScript + Vite + Even Hub SDK; the screen is drawn on canvas into grayscale tiles tuned to the G2 display; the gift animation (Lottie) is pre-rendered frame by frame.
- Backend: one Python file, standard library only — read-only signal feed, pairing, sending through the Bot API.
- Data: TeleFeed (our project, built before the hackathon) — live listings and sales history.

### Safety
Market data is read-only — nothing buys, sells or touches wallets. The bot token never leaves the server; the glasses get only a random pairing token. Every message says "Data, not financial advice".

### Built during the hackathon
Everything in the repository — the G2 app, the backend with pairing and sending, the bot flow. Before Nov 23 existed only TeleFeed: the listing collectors, the sales database and the profitability estimate.

### Business model
A TeleFeed subscription paid in Telegram Stars or GRAM (from 49 ⭐ a day, the first 3 days free) opens the full deal feed and the Mini App.
