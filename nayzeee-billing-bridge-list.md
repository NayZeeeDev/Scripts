# nayzeee-billing: still missing in nayzeee-bridge (build 10)

Billing keeps its own code for each of these until the bridge has them.

1. **`RemoveBankMoney` that may go below zero.** Billing takes an issuer's share back on a refund even when they can't cover it, and `Config.Overdue.AllowNegative = true` collects overdue invoices into the negative. The bridge refuses removals above the balance, so billing writes the offline balance itself (`users.accounts` / `players.money`). Ask: an `allowNegative` flag on `RemoveBankMoney` (offline at least).

2. **Personal bank accounts in nayzeee-banking.** `GetBankMoney` / `AddBankMoney` / `RemoveBankMoney` use the framework's bank. When nayzeee-banking keeps its own personal accounts, billing calls `getBalance` / `addMoney` / `removeMoney` there directly, so payments show in its ledger as "Invoice LSPD-7KQ2MZ4P". Ask: route these three through nayzeee-banking when it runs, with the reason as the ledger label.

3. **Bank statements.** Billing writes a statement line in qb-banking (`CreateBankStatement`) and Renewed-Banking (`handleTransaction`) for each payment. Ask: something like `AddBankStatement(who, amount, title, kind)` for the banking scripts that have statements.

4. **`Log` to a webhook address.** `Log` only takes a channel name from `config/server.lua`. Billing has a webhook per event and per society (set in billing's config), so it still sends to Discord itself. It now also has `Config.Logs.System = 'bridge'` (channel `billing`). Ask: accept a full webhook URL as the channel.

5. **Usable items on ox_inventory.** There's no ox adapter for `RegisterUsableItem`; it falls back to the framework's own registration. Billing keeps the ox client export (`client = { export = 'nayzeee-billing.useInvoice' }`), so nothing is broken. Ask: confirm whether `RegisterUsableItem` fires on ox_inventory under ESX and Qbox. If it does, billing can drop that README step.

6. **Debug outline on target zones.** `AddTargetZone` has no debug option, so the register zone outline that `Config.Registers.Debug` used to draw with ox_target is gone (the placement debug output still works). Ask: an optional `debug` on `AddTargetZone` / `AddTargetBox`.
