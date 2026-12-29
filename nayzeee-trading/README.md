# Day trading

A trading terminal for FiveM, played on a laptop you place on any desk or on a handheld tablet.

## Install

1. You need `ox_lib`, `oxmysql` and OneSync. ESX, QBCore, Qbox and standalone are detected automatically, as are ox_inventory, qb-inventory, ox_target and qb-target.
2. Copy the folder into your resources and add `ensure nayzeee-trading` after those dependencies.
3. Add the two items from [docs/items.md](docs/items.md).
4. Start the server. The tables are created on first start from `sql/migrations`. The first start also builds two months of price history, which takes a few seconds.

Standalone servers have no bank, so they only offer paper trading.

## In game

| | |
|---|---|
| **Laptop item** | Aim at a surface: `E` places, scroll rotates, `Shift` for fine rotation, `Backspace` cancels. It lies flat on sloped surfaces. Next to your own laptop, the item opens it, turns it on or starts it instead |
| **Placed laptop** | Open the lid, turn it on, then use it. It can also be turned off, closed (sleep) and picked up. With no target resource the keys are `E`, `K` power, `H` lid and `G` pick up |
| **Tablet item** or `/trading` | Opens the terminal anywhere |
| **Terminal keys** | `B` buy, `S` sell, `Shift+B` / `Shift+S` join bid / ask, `R` reverse, `Q` / `W` close 25% / 50%, `C` cancel entries, `X` flatten everything, `F` fullscreen on the laptop, `Esc` close |
| **Chart** | Wheel zooms, drag pans, drag the price axis to scale, double-click resets, right-click for orders and alerts. Drag stop, target and limit lines to change them. Right-click a drawing tool for its variants |

## Trading accounts

Nobody can trade until they create an account on the laptop, tablet or terminal: a username, a PIN and a starting account type. The server refuses every other request until then.

- Players stay signed in until they sign out, shut the laptop down or leave the server. Closing the lid keeps them signed in.
- Open positions, stops and alerts keep working while a player is signed out.
- Five wrong PINs lock sign-in for a minute. Only a hash of the PIN is stored.
- Forgotten PIN: `tradingadmin resetpin <player id>`. They choose a new one at the next sign-in.
- Limits are in `Config.Account`. Players from earlier versions keep everything and choose a PIN once.

## Money limits and tax

Set in `Config.Bank` (`shared/config.lua`). Limits count per character and real-life day, over all of their accounts.

| Setting | Default | |
|---|---|---|
| `maxDeposit` | $250,000 | Largest single deposit |
| `dailyDeposit` | $500,000 | `false` for no limit |
| `dailyWithdraw` | $250,000 | Includes challenge payouts. A larger payout is paid up to the limit, and the rest stays in the account |
| `resetHour` | 6 | Hour of the server's clock when the day starts over |
| `profitTax` | 0.10 | `0` for no tax |

Tax applies only to money taken out beyond everything the player ever put in, so deposits are never taxed and the same profit is never taxed twice. Challenge fees count as money put in. To pay the tax into a government account, fill in `ServerConfig.onTax` in `server/settings.lua`.

## Discord logs

1. In Discord: channel settings, Integrations, Webhooks, New Webhook, Copy Webhook URL.
2. Paste it into `webhook` in `server/settings.lua`, or add `set trading_webhook "<link>"` to `server.cfg`. Never put it in `shared/config.lua`: players can read that file.
3. Restart the script and run `tradingadmin testlog`.

| Channel | What is logged |
|---|---|
| `money` | Deposits and withdrawals from $10,000, challenge payouts and fees |
| `trades` | Closed trades of $50,000 or more either way, liquidations |
| `accounts` | New and closed accounts, challenge results, PIN changes |
| `alerts` | More than $250,000 trading profit in a day, daily limits hit, PIN lockouts |
| `admin` | Every `tradingadmin` command |

Each kind can have its own webhook or be turned off. Paper trading is not logged.

## The desktop

- **Icon rail:** opens apps. Click the active app's icon to minimise it, the house for the desktop, and the red power icon to leave it on, close the lid, shut down or sign out.
- **Windows:** drag the title bar to move, drag to the left or right edge to fill half the screen, and drag to the top or double-click to maximise. Sizes and positions are remembered.
- **Trading keys** only work while the terminal is the active window.
- **Wallpaper and window reset** are in Settings.
- On the tablet, apps always fill the screen.

## Files

| File | Job |
|---|---|
| `shared/config.lua` | Instruments, sessions, leverage, fees, challenges, laptop screen geometry, keys, news |
| `shared/math.lua` | P&L, margin, liquidation price, book walking, indicators |
| `server/market_engine.lua` | Prices, order book, tape, candles, halts, news and calendar |
| `server/broker.lua` | Accounts, matching, brackets, margin calls, settlement, risk limits, journal |
| `server/security.lua` | Rate limits, device sessions, distance checks |
| `server/accounts.lua` | Sign-up, sign-in and PINs |
| `server/treasury.lua` | Daily money limits and profit tax |
| `server/settings.lua`, `logs.lua` | Server-only settings and Discord logs |
| `server/alerts.lua`, `props.lua`, `database.lua`, `api.lua` | Alerts, placed laptops, SQL, request routing |
| `client/prop_cam.lua`, `dui.lua`, `nui.lua`, `tablet.lua` | Placement and camera, live screen preview, terminal page, tablet |
| `html/js/desktop.js` | Laptop desktop: icon rail, windows, status bar, home widgets |
| `stream/` | The laptop model |
| `html/sounds/order-filled.ogg` | The order-filled sound. Replace the file to change it |

## Settings worth knowing

- **`Config.Sessions`** — equity hours in your server's timezone (`utcOffset`). Futures, FX, commodities and coins always trade. Set `enabled = false` for equities around the clock.
- **`Config.Market.volHorizonMinutes`** — lower it for faster markets.
- **`Config.LaptopModels`** — where the screen sits on the prop. The included laptop is already set up. See [docs/blender-export.md](docs/blender-export.md) to use your own model.
- **`Config.PhoneHook`** — forwards alerts, stop-outs and margin calls to a phone. lb-phone works as shipped.

## For other scripts

```lua
-- target: a symbol, a sector ('energy'), a class ('coin') or 'all'
exports['nayzeee-trading']:marketEvent('FLEE', -0.06, 'Fleeca branch robbed in broad daylight')
```
Client exports: `useLaptop`, `useTablet`.

## Admin commands

Console, or players with the `command.tradingadmin` ace:
```
tradingadmin news <symbol|sector|class|all> <percent> [headline]
tradingadmin halt <symbol> [seconds]
tradingadmin regime <symbol> <TREND_UP|TREND_DOWN|RANGE_CHOP|VOLATILITY_EXPANSION|LIQUIDITY_SWEEP>
tradingadmin margincall <player id>     (paper account only)
tradingadmin resetpin <player id>
tradingadmin testlog
```

## Previewing the interface

Open `html/index.html` in a browser. It runs on sample data. Add `?device=tablet`, `?device=terminal` `?new=1` (sign-up) or `?lock=1` (sign-in, PIN 1234).
