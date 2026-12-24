/* ═══════════════════════════════════════════════════════════
   NAYZEEE BANKING — BROWSER PREVIEW DATA

   Loaded by index.html only when window.invokeNative is missing,
   so in game this file is never run. Opened in a normal browser
   it answers every NUI callback with sample data and opens the
   bank by itself, so the menu can be looked at and clicked through
   without a server.

     index.html             the bank
     index.html?manager     the Banking Manager (/bankingmanager)
     index.html?atm         the bank as seen from an ATM
     index.html?pin         the ATM PIN pad (any four digits work)
     index.html?page=cards  open on a page (dashboard, transactions,
                            savings, pending, tiers, shared, cards,
                            society, loans, bills, scheduled, invest,
                            statements, settings)
   ═══════════════════════════════════════════════════════════ */
(function () {
  if (window.invokeNative) return;   // in game: do nothing

  const CFG = {"ui":{"accent":"#08afa2","accentDark":"#067d74","accentLight":"#0fd4c4","logo":"logo.png","background":"#07080A","panel":"#0C0C0F","danger":"#e5484d","name":"Fleeca Bank","mark":"mark.png"},"intro":{"tagline":"Secure Banking","duration":1600,"enabled":false},"serverName":"Los Santos","currency":"$","loanTiers":[{"label":"Standard","id":"standard","amount":5000,"termDays":30,"interest":0.05,"minCredit":300,"payment":175},{"label":"Premium","id":"premium","amount":10000,"termDays":45,"interest":0.1,"minCredit":450,"payment":245},{"label":"Diamond","id":"diamond","amount":20000,"termDays":60,"interest":0.15,"minCredit":600,"payment":384},{"label":"Platinum","id":"platinum","amount":50000,"termDays":80,"interest":0.2,"minCredit":750,"payment":750}],"cardTypes":[{"label":"Debit Card","id":"debit","kind":"debit","blurb":"Spends from the account it is attached to.","dailyLimit":5000,"price":1000,"minCredit":0,"item":"card_debit"},{"blurb":"Backed by a deposit you put up. Builds credit from nothing.","deposit":{"max":50000,"min":2500,"multiplier":1.0},"price":500,"label":"Secured Card","id":"secured","kind":"secured","apr":0.1,"dailyLimit":5000,"minCredit":0,"item":"card_secured"},{"blurb":"A credit line with no deposit. Needs a decent score.","price":1500,"label":"Unsecured Card","id":"unsecured","kind":"credit","apr":0.18,"dailyLimit":10000,"creditLimit":15000,"minCredit":500,"item":"card_credit"},{"blurb":"The big line. Low rate, high ceiling, strict entry.","price":5000,"label":"Platinum Credit","id":"platinum","kind":"credit","apr":0.12,"dailyLimit":50000,"creditLimit":75000,"minCredit":700,"item":"card_platinum"}],"cardSkins":["teal","noir","chrome","crimson"],"cardLimits":[1000,5000,25000,50000,100000],"cardPrice":1000,"maxCards":3,"tiers":[{"label":"Starter","id":"starter","savingsCap":5000,"unlockAt":0,"checkingCap":15000,"tag":"Getting started","perks":[]},{"label":"Silver","id":"silver","savingsCap":10000,"unlockAt":5000,"checkingCap":100000,"tag":"Ride for less","perks":{"taxi":0.2}},{"label":"Gold","id":"gold","savingsCap":100000,"unlockAt":10000,"checkingCap":500000,"tag":"Home and garage","perks":{"property":0.2}},{"label":"Black","id":"black","savingsCap":2000000,"unlockAt":100000,"checkingCap":2000000,"tag":"Premium","perks":{"customs":0.1,"interest":true}}],"assets":[{"label":"Bitcoin","id":"BTC","kind":"crypto","about":"The big digital coin. Huge swings both ways — fortunes are made and lost fast.","start":45000,"ceiling":250000,"volatility":0.045,"floor":8000},{"label":"Ethereum","id":"ETH","kind":"crypto","about":"The second coin. Even jumpier than Bitcoin, and cheaper to get into.","start":2800,"ceiling":20000,"volatility":0.05,"floor":400},{"label":"LS Index","id":"LSX","kind":"index","about":"The whole Los Santos market in one buy. The steadiest thing here — slow, but calm.","start":620,"ceiling":4000,"volatility":0.022,"floor":120},{"label":"Maze Bank","id":"MZE","kind":"stock","about":"Shares in the city's biggest bank. Moves with the economy, a middle-ground pick.","start":145,"ceiling":1200,"volatility":0.03,"floor":20},{"label":"Pisswasser","id":"PSQ","kind":"stock","about":"The beer company. Cheap shares that move on hype — a fun gamble.","start":62,"ceiling":600,"volatility":0.038,"floor":8}],"market":{"fee":null,"minTrade":100,"tickMinutes":5},"savingsRate":0.001,"settings":{"groups":[{"label":"General","id":"general","items":[{"h":"The ATM screen, the PIN pad and papers","p":"ServerName","l":"City name","t":"text"},{"h":"The ATM screen and the phone app","p":"UI.name","l":"Bank name","t":"text"},{"max":3,"p":"Currency","l":"Currency symbol","t":"text"},{"h":"1 500$ instead of $1 500","p":"CurrencyRight","l":"Symbol after the amount","t":"bool"},{"h":"Buttons, highlights and charts","p":"UI.accent","l":"Accent colour","t":"color"},{"p":"UI.accentLight","l":"Accent hover","t":"color"},{"p":"UI.accentDark","l":"Accent shadow","t":"color"},{"h":"Only the Close button and destructive actions","p":"UI.danger","l":"Danger colour","t":"color"},{"h":"A short loading screen when the bank opens (off by default)","p":"Intro.enabled","l":"Boot intro","t":"bool"},{"p":"Intro.tagline","l":"Intro tagline","t":"text"},{"o":["ox_lib","esx","qb","custom"],"p":"Notify","l":"Notifications","t":"select"},{"t":"text","r":true,"p":"Locale","h":"A file in locales/","l":"Language file"},{"h":"Extra lines in the server console","p":"Debug","l":"Debug output","t":"bool"},{"max":100000,"t":"number","min":0,"p":"MaxSavedTransactions","h":"0 keeps everything","l":"Rows kept per account"}]},{"label":"Branches","id":"branches","items":[{"h":"Off draws a marker instead of a teller","p":"SpawnPeds","l":"Tellers at branches","t":"bool"},{"p":"Blip.enabled","l":"Map blips","t":"bool"},{"p":"Blip.name","l":"Blip name","t":"text"},{"max":900,"t":"number","p":"Blip.sprite","min":0,"l":"Blip sprite"},{"max":85,"t":"number","p":"Blip.colour","min":0,"l":"Blip colour"},{"max":2,"t":"number","step":0.05,"p":"Blip.scale","min":0.2,"l":"Blip size"},{"h":"Branches close overnight; ATMs never do","p":"WorkingHours.enabled","l":"Opening hours","t":"bool"},{"max":23,"t":"number","p":"WorkingHours.openHour","min":0,"l":"Opens at"},{"max":23,"t":"number","p":"WorkingHours.closeHour","min":0,"l":"Closes at"},{"max":60,"t":"number","step":0.5,"min":2,"p":"Security.branchRange","h":"How far from the teller still counts as inside","l":"Branch reach (m)"},{"max":10,"t":"number","step":0.1,"p":"TargetDistance","min":0.5,"l":"Interaction reach (m)"},{"t":"select","r":true,"o":["ox_target","qb-target","none"],"p":"Target","l":"Third-eye"}]},{"label":"Teller counter","id":"teller","items":[{"h":"The teller counts cash through a machine and slides it over","p":"Teller.enabled","l":"Cash over the counter","t":"bool"},{"p":"Teller.machineProp","l":"Money counter model","t":"text"},{"p":"Teller.cashProp","l":"Cash model","t":"text"},{"max":180,"t":"number","p":"Teller.machineHeading","min":-180,"l":"Machine turned (°)"},{"max":1,"t":"number","step":0.01,"p":"Teller.machineTop","min":0,"l":"Notes height on machine (m)"},{"max":180,"t":"number","p":"Teller.notesHeading","min":-180,"l":"Notes turned on machine (°)"},{"max":15,"t":"number","step":0.1,"p":"Teller.countSeconds","min":0.5,"l":"Counting time (s)"},{"max":600,"t":"number","p":"Teller.collectSeconds","min":10,"l":"Cash waits on counter (s)"},{"max":30,"t":"number","step":0.5,"p":"Teller.walkAway","min":2,"l":"Walk-away distance (m)"}]},{"label":"Physical cash","id":"cash","items":[{"t":"bool","r":true,"p":"Cash.enabled","h":"Every dollar is a $1–$100 note in the inventory","l":"Banknotes"},{"t":"bool","r":true,"p":"Cash.mirror","h":"Keep framework cash equal to the notes carried","l":"Shops and other scripts"},{"max":30,"t":"number","p":"Cash.syncSeconds","min":1,"l":"Recount every (s)"},{"p":"Cash.convertOnJoin","l":"Change loose cash on join","t":"bool"},{"max":100000,"t":"number","min":0,"p":"Cash.exactUpTo","h":"Above this the largest notes go first","l":"Exact change up to"}]},{"label":"ATMs","id":"atm","items":[{"p":"ATM.requireCard","l":"Card needed","t":"bool"},{"p":"ATM.requirePin","l":"PIN needed","t":"bool"},{"h":"Off asks once per session","p":"ATM.pinEveryUse","l":"PIN every use","t":"bool"},{"max":10,"t":"number","p":"ATM.pinAttempts","min":1,"l":"Wrong PINs before block"},{"max":25,"t":"number","step":0.1,"min":0,"p":"ATM.withdrawFee","pct":true,"l":"Withdrawal fee"},{"max":10000000,"t":"number","p":"ATM.maxWithdraw","min":0,"l":"Most per withdrawal"},{"p":"ATM.holdCard","l":"Machine holds the card","t":"bool"},{"max":6,"t":"number","r":true,"step":0.1,"p":"ATM.targetDistance","min":0.5,"l":"Use reach (m)"},{"max":60,"t":"number","p":"ATM.timeoutSeconds","min":3,"l":"Server timeout (s)"},{"p":"ATM.hideRadar","l":"Hide minimap at the machine","t":"bool"},{"h":"Off opens the regular bank window at ATMs","p":"ATM.screen.enabled","l":"In-world screen","t":"bool"},{"max":2,"t":"number","step":0.05,"p":"ATM.screen.camera.back","min":0.3,"l":"Camera distance (m)"},{"max":0.5,"t":"number","step":0.01,"p":"ATM.screen.camera.up","min":-0.5,"l":"Camera height (m)"},{"max":80,"t":"number","p":"ATM.screen.camera.fov","min":20,"l":"Camera field of view"},{"p":"ATM.animation.enabled","l":"Card insert animation","t":"bool"},{"p":"ATM.slots.enabled","l":"Cash and receipts from the slots","t":"bool"},{"max":10,"t":"number","step":0.1,"p":"Security.atmRange","min":1,"l":"ATM reach (m)"}]},{"label":"Accounts","id":"accounts","items":[{"max":100000000,"t":"number","p":"Accounts.startingBalance","min":0,"l":"Starting balance"},{"max":25,"t":"number","step":0.1,"min":0,"p":"Accounts.transferFee","pct":true,"l":"Transfer fee"},{"max":1000000,"t":"number","p":"Accounts.minTransfer","min":1,"l":"Smallest transfer"},{"max":1000000000,"t":"number","p":"Accounts.maxTransfer","min":1,"l":"Largest transfer"},{"p":"Accounts.allowNegative","l":"Allow negative balances","t":"bool"},{"max":50,"t":"number","p":"Accounts.maxShared","min":0,"l":"Shared accounts per player"},{"max":100,"t":"number","p":"Accounts.maxSharedMembers","min":1,"l":"People per shared account"},{"max":10000000,"t":"number","p":"Accounts.sharedCreationCost","min":0,"l":"Shared account cost"},{"max":10000000,"t":"number","p":"Accounts.savingsCreationCost","min":0,"l":"Savings account cost"},{"max":10000000,"t":"number","p":"Accounts.numberChangeCost","min":0,"l":"New account number cost"},{"max":50,"t":"number","p":"Accounts.maxScheduled","min":0,"l":"Standing orders per player"},{"max":1000000000,"t":"number","min":0,"p":"Accounts.withdrawLimits.personal","h":"0 = no cap","l":"Personal withdrawal cap"},{"max":1000000000,"t":"number","p":"Accounts.withdrawLimits.shared","min":0,"l":"Shared withdrawal cap"},{"max":1000000000,"t":"number","p":"Accounts.withdrawLimits.society","min":0,"l":"Society withdrawal cap"},{"max":1000000000,"t":"number","p":"Accounts.withdrawLimits.savings","min":0,"l":"Savings withdrawal cap"}]},{"label":"Cards & credit","id":"cards","items":[{"h":"Off removes cards and the Cards tab","p":"Cards.enabled","l":"Cards","t":"bool"},{"max":20,"t":"number","p":"Cards.maxPerAccount","min":1,"l":"Cards per account"},{"max":1000000,"t":"number","p":"Cards.replacementPrice","min":0,"l":"Replacement price"},{"max":1000000,"t":"number","p":"Cards.pinChangePrice","min":0,"l":"PIN change price"},{"max":168,"t":"number","p":"Cards.limitResetHours","min":1,"l":"Spend limit window (h)"},{"max":120,"t":"number","p":"Cards.expiryMonths","min":1,"l":"Card lifetime (months)"},{"t":"bool","p":"Cards.physicalItem","l":"Cards as items","r":true},{"p":"Cards.stealable","l":"Cards can be stolen","t":"bool"},{"p":"Cards.express.enabled","l":"Contactless","t":"bool"},{"max":1000000,"t":"number","p":"Cards.express.threshold","min":0,"l":"Contactless up to"},{"max":100000,"t":"number","p":"CreditCards.statementMinutes","min":5,"l":"Statement every (min)"},{"max":100000,"t":"number","p":"CreditCards.dueMinutes","min":5,"l":"Time to pay (min)"},{"max":100,"t":"number","min":0,"p":"CreditCards.minPaymentPct","pct":true,"l":"Minimum payment"},{"max":1000000,"t":"number","p":"CreditCards.lateFee","min":0,"l":"Late fee"},{"max":20,"t":"number","p":"CreditCards.missedBeforeFreeze","min":1,"l":"Missed before freeze"},{"max":2000,"t":"number","p":"Credit.starting","min":0,"l":"Starting credit score"},{"max":2000,"t":"number","p":"Credit.min","min":0,"l":"Lowest score"},{"max":2000,"t":"number","p":"Credit.max","min":1,"l":"Highest score"}]},{"label":"Loans","id":"loans","items":[{"h":"Off closes lending and removes the Loans tab","p":"Loans.enabled","l":"Loans","t":"bool"},{"max":10,"t":"number","p":"Loans.maxActive","min":1,"l":"Loans per player"},{"max":100000,"t":"number","p":"Loans.cooldownMinutes","min":0,"l":"Cooldown after paying (min)"},{"max":50,"t":"number","step":0.1,"min":0,"p":"Loans.originationFee","pct":true,"l":"Origination fee"},{"max":100000,"t":"number","p":"Loans.paymentIntervalMin","min":5,"l":"Instalment every (min)"},{"p":"Loans.autoPay","l":"Take instalments automatically","t":"bool"},{"p":"Loans.chargeOffline","l":"Charge while offline","t":"bool"},{"max":20,"t":"number","p":"Loans.missedBeforeDefault","min":1,"l":"Missed before default"},{"max":200,"t":"number","min":0,"p":"Loans.defaultPenalty","pct":true,"l":"Default penalty"},{"max":100,"t":"number","min":0,"p":"Loans.earlyPayoffDiscount","pct":true,"l":"Early payoff discount"},{"p":"Loans.blacklistOnDefault","l":"No new loans after a default","t":"bool"}]},{"label":"Savings & overdraft","id":"savings","items":[{"h":"Off removes the Savings tab","p":"Savings.enabled","l":"Savings","t":"bool"},{"max":10,"t":"number","step":0.01,"min":0,"p":"Savings.interestRate","pct":true,"l":"Interest per payout"},{"max":100000,"t":"number","p":"Savings.payoutMinutes","min":5,"l":"Payout every (min)"},{"max":10000000000,"t":"number","p":"Savings.maxBalance","min":0,"l":"Most in savings"},{"max":25,"t":"number","step":0.1,"min":0,"p":"Savings.withdrawFee","pct":true,"l":"Withdrawal fee"},{"p":"Savings.requireOnline","l":"Interest only while online","t":"bool"},{"p":"Overdraft.enabled","l":"Overdraft","t":"bool"},{"p":"Overdraft.optIn","l":"Players switch it on themselves","t":"bool"},{"p":"Overdraft.savingsFirst","l":"Cover from savings first","t":"bool"},{"max":100000000,"t":"number","p":"Overdraft.limit","min":0,"l":"Overdraft line"},{"max":100000000,"t":"number","p":"Overdraft.minLimit","min":0,"l":"Smallest line"},{"max":1000000,"t":"number","p":"Overdraft.fee","min":0,"l":"Overdrawn fee"},{"max":100000,"t":"number","p":"Overdraft.graceMinutes","min":0,"l":"Interest-free (min)"},{"max":100,"t":"number","step":0.1,"min":0,"p":"Overdraft.interestRate","pct":true,"l":"Interest per charge"}]},{"label":"Tiers & Vault","id":"tiers","items":[{"t":"bool","r":true,"p":"Tiers.enabled","h":"Checking caps, Pending money and the locked Vault","l":"Account tiers"},{"h":"Gold keeps Silver's discounts","p":"Tiers.stackPerks","l":"Perks carry up","t":"bool"},{"max":365,"t":"number","min":0,"p":"Tiers.pendingDays","h":"Then it lands over the cap anyway. 0 = never","l":"Pending kept (days)"},{"p":"Tiers.levels.1.label","l":"Tier 1 name","t":"text"},{"max":10000000000,"t":"number","p":"Tiers.levels.1.checkingCap","min":0,"l":"Tier 1 checking cap"},{"max":10000000000,"t":"number","p":"Tiers.levels.1.savingsCap","min":0,"l":"Tier 1 Vault cap"},{"p":"Tiers.levels.2.label","l":"Tier 2 name","t":"text"},{"max":10000000000,"t":"number","min":0,"p":"Tiers.levels.2.unlockAt","h":"Vault balance that reaches it","l":"Tier 2 unlocks at"},{"max":10000000000,"t":"number","p":"Tiers.levels.2.checkingCap","min":0,"l":"Tier 2 checking cap"},{"max":10000000000,"t":"number","p":"Tiers.levels.2.savingsCap","min":0,"l":"Tier 2 Vault cap"},{"p":"Tiers.levels.3.label","l":"Tier 3 name","t":"text"},{"max":10000000000,"t":"number","min":0,"p":"Tiers.levels.3.unlockAt","h":"Vault balance that reaches it","l":"Tier 3 unlocks at"},{"max":10000000000,"t":"number","p":"Tiers.levels.3.checkingCap","min":0,"l":"Tier 3 checking cap"},{"max":10000000000,"t":"number","p":"Tiers.levels.3.savingsCap","min":0,"l":"Tier 3 Vault cap"},{"p":"Tiers.levels.4.label","l":"Tier 4 name","t":"text"},{"max":10000000000,"t":"number","min":0,"p":"Tiers.levels.4.unlockAt","h":"Vault balance that reaches it","l":"Tier 4 unlocks at"},{"max":10000000000,"t":"number","p":"Tiers.levels.4.checkingCap","min":0,"l":"Tier 4 checking cap"},{"max":10000000000,"t":"number","p":"Tiers.levels.4.savingsCap","min":0,"l":"Tier 4 Vault cap"},{"h":"Off lets players release money with a cooldown and penalty","p":"Vault.lock","l":"Vault locked for good","t":"bool"},{"max":720,"t":"number","p":"Vault.release.cooldownHours","min":0,"l":"Release cooldown (h)"},{"max":100,"t":"number","step":0.5,"min":0,"p":"Vault.release.penalty","pct":true,"l":"Release penalty"},{"max":100000000,"t":"number","min":0,"p":"Pocket.cap","h":"Most cash out of an ATM or teller. 0 = none","l":"Pocket cash cap"},{"h":"Or call WipePocketCash from your death script","p":"Pocket.autoWipe","l":"Lose cash on death","t":"bool"},{"max":100000000,"t":"number","min":0,"p":"Digital.threshold","h":"Purchases at or over this must be paid by bank","l":"Bank-only from"}]},{"label":"Bills & payroll","id":"bills","items":[{"h":"Off removes the Bills tab","p":"Bills.enabled","l":"Bills","t":"bool"},{"max":1000000,"t":"number","p":"Bills.overdueMinutes","min":5,"l":"Overdue after (min)"},{"max":200,"t":"number","min":0,"p":"Bills.latePenalty","pct":true,"l":"Late penalty"},{"max":1000000000,"t":"number","p":"Bills.maxAmount","min":1,"l":"Largest bill"},{"p":"Bills.autoPay","l":"Auto-pay allowed","t":"bool"},{"max":1000000000,"t":"number","min":0,"p":"Bills.autoPayMax","h":"0 = no cap","l":"Auto-pay up to"},{"t":"bool","p":"Bridge.watch.enabled","l":"Watch other billing scripts","r":true},{"p":"Bridge.watch.notify","l":"Tell players about new invoices","t":"bool"},{"max":500,"t":"number","min":0,"p":"Bridge.maxDistance","h":"0 = anywhere","l":"Bill reach (m)"},{"t":"select","r":true,"o":["esx","bank"],"p":"Payroll.mode","h":"esx = the framework, bank = this bank","l":"Who pays wages"},{"max":10000000,"t":"number","p":"Payroll.maxWage","min":0,"l":"Highest wage"},{"p":"DirectDeposit.enabled","l":"Players pick bank or cash wages","t":"bool"}]},{"label":"Investments","id":"market","items":[{"h":"Off removes the Investments tab","p":"Market.enabled","l":"Investments","t":"bool"},{"max":1440,"t":"number","r":true,"p":"Market.tickMinutes","min":1,"l":"Prices move every (min)"},{"max":25,"t":"number","step":0.1,"min":0,"p":"Market.tradeFee","pct":true,"l":"Trade fee"},{"max":10000000,"t":"number","p":"Market.minTrade","min":1,"l":"Smallest order"},{"max":10000000000,"t":"number","p":"Market.maxHolding","min":1,"l":"Most per asset"}]},{"label":"Phone, papers & sound","id":"extras","items":[{"t":"bool","p":"Phone.enabled","l":"Phone app","r":true},{"p":"Phone.business","l":"Business account on the phone","t":"bool"},{"max":100000000,"t":"number","p":"Phone.maxRequest","min":0,"l":"Largest money request"},{"t":"bool","r":true,"p":"Paper.enabled","h":"Receipts, statements and credit reports as items","l":"Printed papers"},{"max":100000,"t":"number","p":"Paper.price","min":0,"l":"Print price"},{"p":"Statements.enabled","l":"Statements","t":"bool"},{"max":100000,"t":"number","p":"Statements.fee","min":0,"l":"Statement fee"},{"p":"Sounds.enabled","l":"Sounds","t":"bool"},{"max":100,"t":"number","min":0,"p":"Sounds.volume","pct":true,"l":"Volume"},{"p":"Logs.enabled","l":"Discord logs","t":"bool"},{"s":true,"t":"text","p":"Logs.webhook","h":"Kept on the server, never sent to players","l":"Discord webhook"}]}],"values":{"ServerName":"Los Santos","UI.name":"Fleeca Bank","Currency":"$","CurrencyRight":false,"UI.accent":"#08afa2","UI.accentLight":"#0fd4c4","UI.accentDark":"#067d74","UI.danger":"#e5484d","Intro.enabled":false,"Intro.tagline":"Secure Banking","Notify":"ox_lib","Locale":"en","Debug":false,"MaxSavedTransactions":250,"SpawnPeds":true,"Blip.enabled":true,"Blip.name":"Bank","Blip.sprite":108,"Blip.colour":2,"Blip.scale":0.7,"WorkingHours.enabled":false,"WorkingHours.openHour":6,"WorkingHours.closeHour":22,"Security.branchRange":12.0,"TargetDistance":2.0,"Target":"ox_target","Teller.enabled":true,"Teller.machineProp":"bkr_prop_money_counter","Teller.cashProp":"prop_anim_cash_pile_01","Teller.machineHeading":0.0,"Teller.machineTop":0.22,"Teller.notesHeading":90.0,"Teller.countSeconds":4.1,"Teller.collectSeconds":60,"Teller.walkAway":6.0,"Cash.enabled":false,"Cash.mirror":true,"Cash.syncSeconds":2,"Cash.convertOnJoin":true,"Cash.exactUpTo":5000,"ATM.requireCard":true,"ATM.requirePin":true,"ATM.pinEveryUse":true,"ATM.pinAttempts":3,"ATM.withdrawFee":0.0,"ATM.maxWithdraw":25000,"ATM.holdCard":true,"ATM.targetDistance":2.5,"ATM.timeoutSeconds":10,"ATM.hideRadar":true,"ATM.screen.enabled":true,"ATM.screen.camera.back":0.7,"ATM.screen.camera.up":0.1,"ATM.screen.camera.fov":45.0,"ATM.animation.enabled":true,"ATM.slots.enabled":true,"Security.atmRange":3.5,"Accounts.startingBalance":2500,"Accounts.transferFee":0.0,"Accounts.minTransfer":1,"Accounts.maxTransfer":5000000,"Accounts.allowNegative":false,"Accounts.maxShared":3,"Accounts.maxSharedMembers":8,"Accounts.sharedCreationCost":5000,"Accounts.savingsCreationCost":0,"Accounts.numberChangeCost":250,"Accounts.maxScheduled":5,"Accounts.withdrawLimits.personal":0,"Accounts.withdrawLimits.shared":250000,"Accounts.withdrawLimits.society":500000,"Accounts.withdrawLimits.savings":0,"Cards.enabled":true,"Cards.maxPerAccount":3,"Cards.replacementPrice":500,"Cards.pinChangePrice":0,"Cards.limitResetHours":24,"Cards.expiryMonths":24,"Cards.physicalItem":false,"Cards.stealable":true,"Cards.express.enabled":true,"Cards.express.threshold":2500,"CreditCards.statementMinutes":120,"CreditCards.dueMinutes":60,"CreditCards.minPaymentPct":0.1,"CreditCards.lateFee":500,"CreditCards.missedBeforeFreeze":3,"Credit.starting":300,"Credit.min":0,"Credit.max":850,"Loans.enabled":true,"Loans.maxActive":1,"Loans.cooldownMinutes":120,"Loans.originationFee":0.02,"Loans.paymentIntervalMin":60,"Loans.autoPay":true,"Loans.chargeOffline":true,"Loans.missedBeforeDefault":3,"Loans.defaultPenalty":0.25,"Loans.earlyPayoffDiscount":0.1,"Loans.blacklistOnDefault":true,"Savings.enabled":true,"Savings.interestRate":0.001,"Savings.payoutMinutes":60,"Savings.maxBalance":5000000,"Savings.withdrawFee":0.0,"Savings.requireOnline":false,"Overdraft.enabled":true,"Overdraft.optIn":true,"Overdraft.savingsFirst":true,"Overdraft.limit":2500,"Overdraft.minLimit":500,"Overdraft.fee":35,"Overdraft.graceMinutes":60,"Overdraft.interestRate":0.05,"Tiers.enabled":true,"Tiers.stackPerks":true,"Tiers.pendingDays":0,"Tiers.levels.1.label":"Starter","Tiers.levels.1.checkingCap":15000,"Tiers.levels.1.savingsCap":5000,"Tiers.levels.2.label":"Silver","Tiers.levels.2.unlockAt":5000,"Tiers.levels.2.checkingCap":100000,"Tiers.levels.2.savingsCap":10000,"Tiers.levels.3.label":"Gold","Tiers.levels.3.unlockAt":10000,"Tiers.levels.3.checkingCap":500000,"Tiers.levels.3.savingsCap":100000,"Tiers.levels.4.label":"Black","Tiers.levels.4.unlockAt":100000,"Tiers.levels.4.checkingCap":2000000,"Tiers.levels.4.savingsCap":2000000,"Vault.lock":true,"Vault.release.cooldownHours":24,"Vault.release.penalty":0.1,"Pocket.cap":20000,"Pocket.autoWipe":false,"Digital.threshold":1000,"Bills.enabled":true,"Bills.overdueMinutes":2880,"Bills.latePenalty":0.15,"Bills.maxAmount":500000,"Bills.autoPay":true,"Bills.autoPayMax":25000,"Bridge.watch.enabled":true,"Bridge.watch.notify":true,"Bridge.maxDistance":15.0,"Payroll.mode":"esx","Payroll.maxWage":25000,"DirectDeposit.enabled":true,"Market.enabled":true,"Market.tickMinutes":5,"Market.tradeFee":0.01,"Market.minTrade":100,"Market.maxHolding":5000000,"Phone.enabled":true,"Phone.business":true,"Phone.maxRequest":25000,"Paper.enabled":true,"Paper.price":0,"Statements.enabled":true,"Statements.fee":0,"Sounds.enabled":true,"Sounds.volume":0.6,"Logs.enabled":false,"Logs.webhook":""},"overridden":{"ServerName":false,"UI.name":false,"Currency":false,"CurrencyRight":false,"UI.accent":true,"UI.accentLight":false,"UI.accentDark":false,"UI.danger":false,"Intro.enabled":false,"Intro.tagline":false,"Notify":false,"Locale":false,"Debug":false,"MaxSavedTransactions":false,"SpawnPeds":false,"Blip.enabled":false,"Blip.name":false,"Blip.sprite":false,"Blip.colour":false,"Blip.scale":false,"WorkingHours.enabled":false,"WorkingHours.openHour":false,"WorkingHours.closeHour":false,"Security.branchRange":false,"TargetDistance":false,"Target":false,"Teller.enabled":false,"Teller.machineProp":false,"Teller.cashProp":false,"Teller.machineHeading":false,"Teller.machineTop":false,"Teller.notesHeading":false,"Teller.countSeconds":false,"Teller.collectSeconds":false,"Teller.walkAway":false,"Cash.enabled":false,"Cash.mirror":false,"Cash.syncSeconds":false,"Cash.convertOnJoin":false,"Cash.exactUpTo":false,"ATM.requireCard":false,"ATM.requirePin":false,"ATM.pinEveryUse":false,"ATM.pinAttempts":false,"ATM.withdrawFee":true,"ATM.maxWithdraw":false,"ATM.holdCard":false,"ATM.targetDistance":false,"ATM.timeoutSeconds":false,"ATM.hideRadar":false,"ATM.screen.enabled":false,"ATM.screen.camera.back":false,"ATM.screen.camera.up":false,"ATM.screen.camera.fov":false,"ATM.animation.enabled":false,"ATM.slots.enabled":false,"Security.atmRange":false,"Accounts.startingBalance":false,"Accounts.transferFee":false,"Accounts.minTransfer":false,"Accounts.maxTransfer":false,"Accounts.allowNegative":false,"Accounts.maxShared":false,"Accounts.maxSharedMembers":false,"Accounts.sharedCreationCost":false,"Accounts.savingsCreationCost":false,"Accounts.numberChangeCost":false,"Accounts.maxScheduled":false,"Accounts.withdrawLimits.personal":false,"Accounts.withdrawLimits.shared":false,"Accounts.withdrawLimits.society":false,"Accounts.withdrawLimits.savings":false,"Cards.enabled":false,"Cards.maxPerAccount":false,"Cards.replacementPrice":false,"Cards.pinChangePrice":false,"Cards.limitResetHours":false,"Cards.expiryMonths":false,"Cards.physicalItem":false,"Cards.stealable":false,"Cards.express.enabled":false,"Cards.express.threshold":false,"CreditCards.statementMinutes":false,"CreditCards.dueMinutes":false,"CreditCards.minPaymentPct":false,"CreditCards.lateFee":false,"CreditCards.missedBeforeFreeze":false,"Credit.starting":false,"Credit.min":false,"Credit.max":false,"Loans.enabled":false,"Loans.maxActive":false,"Loans.cooldownMinutes":false,"Loans.originationFee":false,"Loans.paymentIntervalMin":false,"Loans.autoPay":false,"Loans.chargeOffline":false,"Loans.missedBeforeDefault":false,"Loans.defaultPenalty":false,"Loans.earlyPayoffDiscount":false,"Loans.blacklistOnDefault":false,"Savings.enabled":false,"Savings.interestRate":false,"Savings.payoutMinutes":false,"Savings.maxBalance":false,"Savings.withdrawFee":false,"Savings.requireOnline":false,"Overdraft.enabled":false,"Overdraft.optIn":false,"Overdraft.savingsFirst":false,"Overdraft.limit":false,"Overdraft.minLimit":false,"Overdraft.fee":false,"Overdraft.graceMinutes":false,"Overdraft.interestRate":false,"Tiers.enabled":false,"Tiers.stackPerks":false,"Tiers.pendingDays":false,"Tiers.levels.1.label":false,"Tiers.levels.1.checkingCap":false,"Tiers.levels.1.savingsCap":false,"Tiers.levels.2.label":false,"Tiers.levels.2.unlockAt":false,"Tiers.levels.2.checkingCap":false,"Tiers.levels.2.savingsCap":false,"Tiers.levels.3.label":false,"Tiers.levels.3.unlockAt":false,"Tiers.levels.3.checkingCap":false,"Tiers.levels.3.savingsCap":false,"Tiers.levels.4.label":false,"Tiers.levels.4.unlockAt":false,"Tiers.levels.4.checkingCap":false,"Tiers.levels.4.savingsCap":false,"Vault.lock":false,"Vault.release.cooldownHours":false,"Vault.release.penalty":false,"Pocket.cap":false,"Pocket.autoWipe":false,"Digital.threshold":false,"Bills.enabled":false,"Bills.overdueMinutes":false,"Bills.latePenalty":false,"Bills.maxAmount":false,"Bills.autoPay":false,"Bills.autoPayMax":false,"Bridge.watch.enabled":false,"Bridge.watch.notify":false,"Bridge.maxDistance":false,"Payroll.mode":false,"Payroll.maxWage":false,"DirectDeposit.enabled":false,"Market.enabled":false,"Market.tickMinutes":false,"Market.tradeFee":false,"Market.minTrade":false,"Market.maxHolding":false,"Phone.enabled":false,"Phone.business":false,"Phone.maxRequest":false,"Paper.enabled":false,"Paper.price":false,"Statements.enabled":false,"Statements.fee":false,"Sounds.enabled":false,"Sounds.volume":false,"Logs.enabled":false,"Logs.webhook":false}},"banks":[{"label":"Fleeca Bank","y":-1042.33,"z":29.37,"w":341.65,"x":149.43,"ped":"ig_bankman"},{"label":"Fleeca Bank","y":-331.92,"z":37.78,"w":28.03,"x":-1211.93,"ped":"ig_bankman"},{"label":"Fleeca Bank","y":482.95,"z":15.7,"w":89.7,"x":-2961.1,"ped":"ig_bankman"},{"label":"Fleeca Bank","y":-280.55,"z":54.16,"w":350.46,"x":313.82,"ped":"ig_bankman"},{"label":"Fleeca Bank","y":-51.33,"z":49.04,"w":341.78,"x":-351.39,"ped":"ig_bankman"},{"label":"Fleeca Bank","y":2708.28,"z":38.09,"w":187.29,"x":1174.94,"ped":"ig_bankman"},{"label":"Fleeca Bank","y":-1691.89,"z":20.92,"w":151.59,"x":-437.07,"ped":"ig_bankman"},{"label":"Pacific Bank","y":224.72,"z":106.29,"w":162.74,"x":247.97,"ped":"ig_bankman"},{"label":"Paleto Bank","y":6470.14,"z":31.63,"w":140.34,"x":-111.11,"ped":"ig_bankman"}]};
  const Q = new URLSearchParams(location.search);
  const RES = 'nayzeee-banking';
  window.GetParentResourceName = () => RES;

  /* the same numbers on every load */
  let seed = 7;
  const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  const pick = (a) => a[Math.floor(rnd() * a.length)];
  const now = () => Math.floor(Date.now() / 1000);
  const clone = (v) => JSON.parse(JSON.stringify(v));
  const MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  const stamp = (secAgo) => {
    const d = new Date(Date.now() - secAgo * 1000);
    return `${d.getDate()} ${MON[d.getMonth()]} - ${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
  };

  /* ── the player's world ─────────────────────────────────── */
  const ME = 'char1:7f3a91c2';
  const tiers = CFG.tiers;
  const acc = {
    1: { id: 1, number: 'NZB-PSL-A1B2C3D4', type: 'personal', label: 'Personal', balance: 12850, frozen: false, owner: ME, role: 'owner',
         can: { deposit: true, withdraw: true, transfer: true }, meta: {} },
    2: { id: 2, number: 'NZB-SAV-77QX81PL', type: 'savings', label: 'Vault', balance: 7400, frozen: false, owner: ME, role: 'owner',
         can: { deposit: true, withdraw: true, transfer: true }, meta: {} },
    3: { id: 3, number: 'NZB-SHR-9KD02MMA', type: 'shared', label: 'Moretti Family', balance: 48200, frozen: false, owner: ME, role: 'owner',
         can: { deposit: true, withdraw: true, transfer: true }, meta: {} },
    4: { id: 4, number: 'NZB-SOC-MECH0001', type: 'society', label: 'Benny\'s Motorworks', balance: 186400, frozen: false, owner: 'mechanic', role: 'boss',
         can: { deposit: true, withdraw: true, transfer: true }, meta: {} },
  };
  const W = { cash: 8450, pending: [
    { id: 1, amount: 4200, category: 'payroll', label: 'Paycheck · Mechanic', from_name: 'Benny\'s Motorworks', stamp: stamp(3600 * 5) },
    { id: 2, amount: 2500, category: 'transfer', label: 'Transfer from Dre Walker', from_name: 'Dre Walker', stamp: stamp(3600 * 3) },
  ] };

  const CATS = [
    ['deposit', 'in', 'Cash deposit · Fleeca Legion Square', [300, 2500]],
    ['withdraw', 'out', 'ATM withdrawal · Vespucci Blvd', [100, 1500]],
    ['transfer', 'out', 'Transfer to Dre Walker', [200, 4000]],
    ['transfer', 'in', 'Transfer from Lana Ortiz', [150, 3000]],
    ['card', 'out', '24/7 Supermarket', [12, 180]],
    ['card', 'out', 'Ammu-Nation', [250, 1800]],
    ['card', 'out', 'LS Customs', [400, 6000]],
    ['payroll', 'in', 'Paycheck · Mechanic', [1800, 4200]],
    ['bill', 'out', 'LSPD fine · Speeding', [250, 900]],
    ['interest', 'in', 'Vault interest', [8, 60]],
    ['fee', 'out', 'Transfer fee', [5, 25]],
    ['loan', 'out', 'Loan payment · Standard', [175, 175]],
  ];
  const ledger = {};
  for (const id of [1, 2, 3, 4]) {
    let bal = acc[id].balance, t = 600;
    ledger[id] = Array.from({ length: 46 }, (_, i) => {
      const c = id === 2 ? (i % 3 ? ['interest', 'in', 'Vault interest', [8, 60]] : ['savings', 'in', 'Locked in the Vault', [500, 2500]]) : pick(CATS);
      const amount = Math.round(c[3][0] + rnd() * (c[3][1] - c[3][0]));
      t += Math.round(900 + rnd() * 14000);
      const row = { id: id * 1000 + i, category: c[0], direction: c[1], amount, label: c[2], balance_after: bal,
        actor_name: id === 3 && i % 3 === 0 ? 'Gina Moretti' : null, stamp: stamp(t), at: now() - t };
      bal += c[1] === 'in' ? -amount : amount;
      return row;
    });
  }
  const sum = (rows, dir) => rows.filter(r => r.direction === dir).reduce((a, r) => a + r.amount, 0);

  const cf = (n, label) => Array.from({ length: n }, (_, i) => {
    const income = Math.round(3200 + Math.sin(i * 0.9) * 1900 + i * 260 + rnd() * 900);
    return { label: label(i), full: label(i, true), income, spending: Math.round(income * (0.42 + rnd() * 0.4)) };
  });
  const dayLabel = (back) => { const d = new Date(Date.now() - back * 86400000); return `${d.getDate()} ${MON[d.getMonth()]}`; };
  const cashflow = {
    daily: cf(14, (i) => dayLabel(13 - i)),
    weekly: cf(12, (i, full) => full ? `Week of ${dayLabel((11 - i) * 7)}` : `W${i + 1}`),
    monthly: cf(12, (i, full) => { const m = MON[(new Date().getMonth() + 1 + i) % 12]; return full ? `${m} ${new Date().getFullYear()}` : m; }),
  };

  const cardTypes = CFG.cardTypes;
  const cards = [
    { id: 1, kind: 'debit', type: 'debit', typeLabel: 'Debit Card', skin: 'teal', number: '4921 7730 1186 4410', holder: 'Tony Moretti',
      account: 1, accountId: 1, accountLabel: 'Personal', status: 'active', limit: 5000, spent: 820, balance: 0, available: 0,
      expires: '08/29', express: true, contactless: true },
    { id: 2, kind: 'credit', type: 'unsecured', typeLabel: 'Unsecured Card', skin: 'noir', number: '4485 1192 7730 0918', holder: 'Tony Moretti',
      account: 1, accountId: 1, accountLabel: 'Personal', status: 'active', limit: 15000, spent: 0, balance: 2640, available: 12360,
      minPay: 264, dueIn: 86400 * 3, expires: '11/29', express: true },
    { id: 3, kind: 'credit', type: 'platinum', typeLabel: 'Platinum Credit', skin: 'chrome', number: '3782 8224 6310 0005', holder: 'Tony Moretti',
      account: 3, accountId: 3, accountLabel: 'Moretti Family', status: 'blocked', limit: 50000, spent: 0, balance: 0, available: 50000,
      minPay: 0, expires: '05/31', express: false },
  ];

  const hist = (a) => {
    let p = a.start * (0.9 + rnd() * 0.2);
    return Array.from({ length: 288 }, () => (p = Math.min(a.ceiling, Math.max(a.floor, p * (1 + (rnd() - 0.48) * a.volatility * 0.35)))))
      .map(v => Math.round(v * 100) / 100);
  };
  const assets = CFG.assets.map(a => {
    const h = hist(a), price = h[h.length - 1], open = h[h.length - 13];
    const v = a.volatility || 0.03;
    return { id: a.id, label: a.label, kind: a.kind, about: a.about, risk: v < 0.025 ? 'low' : v < 0.04 ? 'medium' : 'high',
      price, open, change: Math.round(((price - open) / open) * 10000) / 100, change24: Math.round(((price - h[0]) / h[0]) * 10000) / 100,
      high: Math.max(...h), low: Math.min(...h), history: h, floor: a.floor, ceiling: a.ceiling, start: a.start, volatility: a.volatility };
  });
  const holding = (id, units, avg) => {
    const a = assets.find(x => x.id === id);
    return { asset: id, label: a.label, units, avgPrice: avg, price: a.price, value: Math.floor(units * a.price), pl: Math.floor(units * (a.price - avg)) };
  };
  const holdings = [holding('BTC', 0.12, assets[0].price * 0.93), holding('LSX', 14, assets[2].price * 1.04)];
  const market = () => {
    const value = holdings.reduce((s, h) => s + h.value, 0), cost = holdings.reduce((s, h) => s + Math.floor(h.units * h.avgPrice), 0);
    return { assets, holdings, value, cost, pl: value - cost, realised: 1240, fee: 0.01, minTrade: CFG.market.minTrade || 100,
      tick: CFG.market.tickMinutes || 5, history: 288,
      trades: [
        { asset: 'BTC', label: 'Bitcoin', side: 'buy', units: 0.12, price: holdings[0].avgPrice, total: Math.round(0.12 * holdings[0].avgPrice), fee: 54, pl: 0, ago: 2900 },
        { asset: 'MZE', label: 'Maze Bank', side: 'sell', units: 20, price: 152.4, total: 3048, fee: 30, pl: 412, ago: 190 },
        { asset: 'LSX', label: 'LS Index', side: 'buy', units: 14, price: holdings[1].avgPrice, total: Math.round(14 * holdings[1].avgPrice), fee: 90, pl: 0, ago: 46 },
      ] };
  };

  const bills = [
    { id: 11, reason: 'Speeding · Great Ocean Hwy', issuer_label: 'LSPD', sender_name: 'Officer Hale', amount: 650, status: 'overdue', dueIn: 0, stamp: stamp(86400 * 2) },
    { id: 12, reason: 'Engine rebuild', issuer_label: 'LS Customs', sender_name: 'Marco Diaz', amount: 4800, status: 'pending', dueIn: 42, stamp: stamp(7200) },
    { id: 13, reason: 'Ambulance callout', issuer_label: 'EMS', sender_name: null, amount: 1200, status: 'pending', dueIn: 380, stamp: stamp(3600) },
  ];
  const loan = { id: 31, tier: 'Standard', principal: 5000, remaining: 3325, payment: 175, daysLeft: 19, missed: 0, nextIn: 34, status: 'active' };
  const scheduled = [
    { id: 41, label: 'Rent · Alta Street apartment', from_label: 'Personal', to_number: 'NZB-PSL-DYN4STY1', amount: 1500, nextIn: 610, enabled: true, interval: 'weekly' },
    { id: 42, label: 'Gina allowance', from_label: 'Moretti Family', to_number: 'NZB-PSL-GMOR3771', amount: 400, nextIn: 95, enabled: false, interval: 'daily' },
  ];

  const tierIndex = () => { let n = 1; tiers.forEach((l, i) => { if (acc[2].balance >= l.unlockAt) n = i + 1; }); return n; };
  function tierState() {
    const i = tierIndex(), cur = tiers[i - 1], next = tiers[i] || null;
    return { index: i, id: cur.id, label: cur.label, tag: cur.tag, checkingCap: cur.checkingCap, savingsCap: cur.savingsCap,
      balance: acc[1].balance, vault: acc[2].balance, perks: cur.perks || {}, next: next && { label: next.label, unlockAt: next.unlockAt },
      pending: W.pending, pendingTotal: W.pending.reduce((s, p) => s + p.amount, 0), lock: true,
      release: { wait: 0, penalty: 0.1, min: 100 }, levels: tiers };
  }

  function payload() {
    const atm = Q.has('atm');
    const p = ledger[1];
    const list = atm ? [acc[1], acc[2]] : [acc[1], acc[2], acc[3], acc[4]];
    return clone({
      context: atm ? 'atm' : 'bank',
      player: { name: 'Tony Moretti', job: 'Mechanic', grade: 'Lead Tech', jobs: [{ name: 'mechanic', label: 'Mechanic' }, { name: 'taxi', label: 'Downtown Cab Co.' }], cash: W.cash },
      accounts: list, primary: 1, savingsId: 2,
      summary: { balance: acc[1].balance, savings: acc[2].balance, income: sum(p, 'in'), spending: sum(p, 'out') },
      cashflow, cards: atm ? cards.slice(0, 1) : cards,
      loans: { active: loan.status === 'active' ? [loan] : [], defaulted: 0, defaultedOwed: 0 },
      credit: { score: 712, band: 'Good', onTime: 14, late: 1, report: {
        min: 300, max: 850,
        bands: [{ label: 'Poor', min: 300, top: 580 }, { label: 'Fair', min: 580, top: 670 }, { label: 'Good', min: 670, top: 740 },
                { label: 'Very good', min: 740, top: 800 }, { label: 'Excellent', min: 800, top: 850 }],
        factors: [{ label: 'Payment history', value: '14 on time · 1 late', impact: 'good', note: 'The biggest part of your score.' },
                  { label: 'Card use', value: '18% of your limits', impact: 'good', note: 'Under 30% helps.' },
                  { label: 'Open loans', value: '1 running', impact: 'ok', note: 'Pay it on time to keep climbing.' },
                  { label: 'Defaults', value: 'None', impact: 'good', note: 'A default costs the most.' }],
        history: [{ reason: 'Loan repaid', delta: 18, score: 668, stamp: stamp(86400 * 14) },
                  { reason: 'Missed a loan payment', delta: -25, score: 643, stamp: stamp(86400 * 9) },
                  { reason: 'Card paid in full', delta: 4, score: 702, stamp: stamp(86400 * 3) },
                  { reason: 'Loan payment on time', delta: 10, score: 712, stamp: stamp(86400) }] } },
      savings: { open: true, id: 2, number: acc[2].number, balance: acc[2].balance, deposited: 7000, earned: 400, rate: CFG.savingsRate,
        cap: tierState().savingsCap, earns: true, nextIn: 22, goal: 10000 },
      tier: tierState(),
      overdraft: { enabled: true, optIn: true, on: false, limit: 2500, used: 0, available: 2500, fee: 50, rate: 0.015, rateEvery: 60, fees: 0, savings: false, graceLeft: null },
      bills: { count: bills.length, total: bills.reduce((s, b) => s + b.amount, 0), rows: bills },
      scheduled, market: market(),
      payees: [{ id: 1, label: 'Dre Walker', account_number: 'NZB-PSL-DRW90021' }, { id: 2, label: 'Alta St. landlord', account_number: 'NZB-PSL-DYN4STY1' }],
      payroll: null,
      settings: { directDeposit: true, autoPayBills: false, autoPayLoans: true, notifications: true },
      config: {
        serverName: CFG.serverName, ui: Object.assign({}, CFG.ui, { logo: '', mark: '' }), intro: Object.assign({}, CFG.intro, { enabled: Q.has('intro') }),
        features: { cards: true, savings: true, loans: true, bills: true, market: true, overdraft: true, statements: true, business: true, tiers: true },
        pocketCap: 20000, digitalAt: 1000, currency: CFG.currency, currencyRight: false, paper: true, statementFee: 25, expressThreshold: 500,
        numberChangeCost: 2500, payrollMode: 'bank', hours: null, transferFee: 0, maxSharedMembers: 8, sharedCost: 5000,
        cardPrice: CFG.cardPrice, cardLimits: CFG.cardLimits, cardSkins: CFG.cardSkins, maxCards: CFG.maxCards, loanTiers: CFG.loanTiers,
        savingsRate: CFG.savingsRate,
        intervals: [{ id: 'hourly', label: 'Every hour', minutes: 60 }, { id: 'daily', label: 'Every 24 hours', minutes: 1440 }, { id: 'weekly', label: 'Every 7 days', minutes: 10080 }],
        statementPeriods: [{ id: 'day', label: 'Last 24 hours' }, { id: 'week', label: 'Last 7 days' }, { id: 'month', label: 'Last 30 days' }, { id: 'all', label: 'Everything' }],
        atmMax: 5000, jointCardLimit: 2500, cardTypes, creditCards: { minPaymentPct: 0.1, dueMinutes: 4320, lateFee: 150 }, version: '1.2.0'
      }
    });
  }

  /* ── money that moves ───────────────────────────────────── */
  const ok = (msg, extra) => Object.assign({ ok: true, msg }, extra || {});
  const no = (msg) => ({ ok: false, msg });
  const fmt = (n) => '$' + Math.round(n).toLocaleString('en-US');
  const book = (id, category, direction, amount, label) => {
    acc[id].balance += direction === 'in' ? amount : -amount;
    ledger[id].unshift({ id: Date.now(), category, direction, amount, label, balance_after: acc[id].balance, actor_name: null, stamp: stamp(0), at: now() });
  };
  const amt = (v) => Math.floor(Number(v) || 0);

  const BANK = {
    'nz_bank:getData': () => payload(),
    'nz_bank:getTransactions': (id, page, search, category) => {
      let rows = ledger[id] || [];
      if (search) rows = rows.filter(r => r.label.toLowerCase().includes(String(search).toLowerCase()));
      if (category && category !== 'all') rows = rows.filter(r => r.category === category);
      const per = 10, pages = Math.max(1, Math.ceil(rows.length / per)), p = Math.min(pages, Math.max(1, page || 1));
      return { rows: rows.slice((p - 1) * per, p * per), page: p, pages, total: rows.length, income: sum(rows, 'in'), spending: sum(rows, 'out') };
    },
    'nz_bank:deposit': (id, v) => { v = amt(v); if (v <= 0) return no('Enter an amount.'); if (v > W.cash) return no('You do not carry that much cash.');
      W.cash -= v; book(id, 'deposit', 'in', v, 'Cash deposit'); return ok(`Deposited ${fmt(v)}.`); },
    'nz_bank:withdraw': (id, v) => { v = amt(v); if (v <= 0) return no('Enter an amount.'); if (v > acc[id].balance) return no('Not enough in the account.');
      if (W.cash + v > 20000) return no('You can only carry $20,000 in cash.');
      W.cash += v; book(id, 'withdraw', 'out', v, 'Cash withdrawal'); return ok(`Withdrew ${fmt(v)}.`); },
    'nz_bank:transfer': (from, to, v) => { v = amt(v); if (v <= 0) return no('Enter an amount.'); if (v > acc[from].balance) return no('Not enough in the account.');
      book(from, 'transfer', 'out', v, `Transfer to ${to}`); return ok(`Sent ${fmt(v)} to ${to}.`); },
    'nz_bank:vaultDeposit': (v) => { v = amt(v); if (v <= 0 || v > acc[1].balance) return no('That amount is not available.');
      const before = tierIndex(); book(1, 'savings', 'out', v, 'Locked in the Vault'); book(2, 'savings', 'in', v, 'Locked in the Vault');
      if (tierIndex() > before) setTimeout(() => post({ action: 'tierUp', data: tiers[tierIndex() - 1] }), 600);
      return ok(`${fmt(v)} is locked in the Vault.`); },
    'nz_bank:vaultRelease': () => no('The Vault on this server is locked for good.'),
    'nz_bank:claimPending': (id) => { const i = W.pending.findIndex(p => !id || p.id === id); if (i < 0) return no('Nothing waiting.');
      const p = W.pending.splice(i, 1)[0]; book(1, p.category, 'in', p.amount, p.label); return ok(`${fmt(p.amount)} moved into checking.`); },
    'nz_bank:payBill': (id) => { const i = bills.findIndex(b => String(b.id) === String(id)); if (i < 0) return no('That bill is gone.');
      const b = bills[i]; if (b.amount > acc[1].balance) return no('Not enough in checking.');
      bills.splice(i, 1); book(1, 'bill', 'out', b.amount, `${b.issuer_label} · ${b.reason}`); return ok(`Paid ${fmt(b.amount)} to ${b.issuer_label}.`); },
    'nz_bank:payLoan': () => { book(1, 'loan', 'out', loan.payment, 'Loan payment · Standard'); loan.remaining -= loan.payment; loan.daysLeft--; return ok(`Paid ${fmt(loan.payment)}.`); },
    'nz_bank:payOffLoan': () => { if (loan.remaining > acc[1].balance) return no('Not enough in checking.');
      book(1, 'loan', 'out', loan.remaining, 'Loan paid off'); loan.remaining = 0; loan.status = 'paid'; return ok('Loan paid off.'); },
    'nz_bank:requestLoan': () => loan.status === 'active' ? no('One loan at a time.') : ok('Loan approved.'),
    'nz_bank:getMembers': () => [
      { identifier: ME, name: 'Tony Moretti', role: 'owner', can_deposit: 1, can_withdraw: 1, can_transfer: 1 },
      { identifier: 'char1:gina', name: 'Gina Moretti', role: 'manager', can_deposit: 1, can_withdraw: 1, can_transfer: 0 },
      { identifier: 'char1:paulie', name: 'Paulie Moretti', role: 'member', can_deposit: 1, can_withdraw: 0, can_transfer: 0 },
    ],
    'nz_bank:getPayroll': (job) => ({ mode: 'bank', job, nextIn: 18, onShift: 4, balance: acc[4].balance, rows: [
      { grade: 0, label: 'Trainee', amount: 450, interval: 'hourly', enabled: true, nextIn: 18 },
      { grade: 1, label: 'Mechanic', amount: 700, interval: 'hourly', enabled: true, nextIn: 18 },
      { grade: 2, label: 'Lead Tech', amount: 950, interval: 'hourly', enabled: true, nextIn: 18 },
      { grade: 3, label: 'Manager', amount: 1300, interval: 'hourly', enabled: false, nextIn: 0 },
      { grade: 4, label: 'Owner', amount: 0, interval: 'daily', enabled: false, nextIn: 0 },
    ] }),
    'nz_bank:getStatement': (cardId) => cardId === 2 ? [
      { label: 'LS Customs', stamp: stamp(3600 * 20), direction: 'charge', amount: 1840 },
      { label: 'Ammu-Nation', stamp: stamp(3600 * 9), direction: 'charge', amount: 1100 },
      { label: 'Payment from Personal', stamp: stamp(3600 * 4), direction: 'payment', amount: 300 },
    ] : [],
    'nz_bank:accountStatement': (id, period) => {
      const rows = ledger[id].slice(0, period === 'day' ? 6 : 18);
      const byCat = {};
      rows.forEach(r => { const k = r.category + r.direction; (byCat[k] = byCat[k] || { label: r.category[0].toUpperCase() + r.category.slice(1), direction: r.direction, count: 0, amount: 0 }); byCat[k].count++; byCat[k].amount += r.amount; });
      const inc = sum(rows, 'in'), out = sum(rows, 'out');
      return ok('Statement ready.', { statement: { account: { label: acc[id].label, number: acc[id].number },
        period: { id: period, label: ({ day: 'Last 24 hours', week: 'Last 7 days', month: 'Last 30 days', all: 'Everything' })[period] || 'Last 7 days' },
        opening: acc[id].balance - inc + out, closing: acc[id].balance, income: inc, spending: out, net: inc - out, count: rows.length,
        issued: stamp(0), breakdown: Object.values(byCat), rows: rows.map(r => ({ label: r.label, stamp: r.stamp, direction: r.direction, amount: r.amount, balance: r.balance_after })),
        truncated: false } });
    },
    'nz_bank:verifyPin': (_, pin) => /^\d{4}$/.test(String(pin)) ? ok('Card accepted.') : no('Wrong PIN.'),
    'nz_bank:trade': () => ok('Order filled.'),
  };
  const DONE = { createCard: 'Your new card is ready.', updateCard: 'Card updated.', reportCard: 'Card reported lost and blocked.', payCard: 'Card payment made.',
    createShared: 'Shared account opened.', closeShared: 'Shared account closed.', addMember: 'Member added.', removeMember: 'Member removed.',
    setMemberPerms: 'Permissions saved.', renameAccount: 'Account renamed.', changeNumber: 'New account number issued.', openSavings: 'Savings opened.',
    setSavingsGoal: 'Goal saved.', createScheduled: 'Standing transfer created.', updateScheduled: 'Standing transfer updated.', savePayee: 'Payee saved.',
    deletePayee: 'Payee removed.', issueBill: 'Invoice sent.', setPayroll: 'Payroll saved.', saveSettings: 'Settings saved.', setOverdraft: 'Overdraft updated.',
    settleDefault: 'Default settled.', printPaper: 'Printed.' };

  /* ── the Banking Manager ────────────────────────────────── */
  const NAMES = ['Tony Moretti', 'Lana Ortiz', 'Dre Walker', 'Gina Moretti', 'Marco Diaz', 'Officer Hale', 'Kim Park', 'Rosa Vega', 'Sam Kowalski', 'Ivy Chen', 'Jamal Reed', 'Nora Blake'];
  const JOBS = ['Mechanic', 'LSPD', 'EMS', 'Taxi', 'Unemployed', 'Real Estate'];
  const players = NAMES.map((n, i) => ({ identifier: i ? `char1:${(0x1a2b3c + i * 7919).toString(16)}` : ME, name: n, src: i < 9 ? i + 3 : null,
    job: i < 9 ? JOBS[i % JOBS.length] : null, cash: i < 9 ? Math.round(200 + rnd() * 12000) : null, bank: Math.round(400 + rnd() * 90000) }));
  const allAccounts = [Object.values(acc).map(a => ({ id: a.id, account_number: a.number, type: a.type, owner: a.owner, label: a.label, balance: a.balance, frozen: false }))]
    .concat(players.slice(1).map((p, i) => ({ id: 10 + i, account_number: `NZB-PSL-${(0x9f0000 + i * 4111).toString(16).toUpperCase()}`, type: 'personal',
      owner: p.identifier, label: 'Personal', balance: p.bank, frozen: i === 5 })))
    .flat()
    .concat([['police', 'Los Santos Police', 412000], ['ambulance', 'Pillbox EMS', 228500], ['taxi', 'Downtown Cab Co.', 31800], ['realestate', 'Dynasty 8', 96400]]
      .map(([o, l, b], i) => ({ id: 40 + i, account_number: `NZB-SOC-${o.toUpperCase().slice(0, 4)}0001`, type: 'society', owner: o, label: l, balance: b, frozen: false })))
    .concat([{ id: 60, account_number: 'NZB-SHR-CREW7781', type: 'shared', owner: players[2].identifier, label: 'Grove crew', balance: -340, frozen: false },
             { id: 61, account_number: 'NZB-SAV-LANA0042', type: 'savings', owner: players[1].identifier, label: 'Vault', balance: 22000, frozen: false }]);
  const audits = [
    ['NayZeee', 'Adjusted balance', 'NZB-PSL-9F1A0F', '+$2,500 · refund for a lost car'], ['NayZeee', 'Changed setting', 'ATM.withdrawFee', '0 → 5'],
    ['Mod Ricky', 'Froze account', 'NZB-PSL-9F5A5B', 'Under investigation'], ['NayZeee', 'Moved teller', 'Fleeca Bank', 'Legion Square'],
    ['Mod Ricky', 'Cancelled bill', '#204', 'Issued by mistake'], ['NayZeee', 'Set market price', 'PSQ', '$58'],
    ['Mod Ricky', 'Gave cash', 'Dre Walker', '$1,000'], ['NayZeee', 'Set credit score', 'Lana Ortiz', '640 → 700'],
  ].map(([admin_name, action, target, detail], i) => ({ admin_name, action, target, detail, at: now() - (i + 1) * 5400 }));
  const mgrTx = (id) => (ledger[id] || ledger[1]).slice(0, 40).map(r => Object.assign({ account_id: id, account_number: (allAccounts.find(a => a.id === id) || {}).account_number }, r));
  const byType = {};
  allAccounts.forEach(a => { byType[a.type] = byType[a.type] || { n: 0, sum: 0 }; byType[a.type].n++; byType[a.type].sum += a.balance; });
  const banks = CFG.banks;

  const MGR = {
    overview: (range) => {
      range = [7, 14, 30].includes(range) ? range : 7;
      const days = Array.from({ length: range }, (_, i) => { const d = new Date(Date.now() - (range - 1 - i) * 86400000);
        const inn = Math.round(90000 + rnd() * 160000); return { d: d.toISOString().slice(0, 10), inn, out: Math.round(inn * (0.55 + rnd() * 0.45)), n: Math.round(140 + rnd() * 260) }; });
      return { ok: true, data: { total: allAccounts.reduce((s, a) => s + a.balance, 0), byType, online: 64, branches: banks.length,
        loans: { n: 23, owed: 184300, bad: 2 }, bills: { n: 41, sum: 38900, late: 6 }, cards: { live: 118, stopped: 9, owed: 61200 },
        days, top: allAccounts.slice().sort((a, b) => b.balance - a.balance).slice(0, 8), audits, range,
        health: { frozen: 1, overdrawn: 1, below: -340, fresh: 12 }, today: { n: 318, sum: 412800, accounts: 87 } } };
    },
    players: (q) => ({ ok: true, rows: players.filter(p => !q || p.name.toLowerCase().includes(String(q).toLowerCase())) }),
    player: (identifier) => {
      const p = players.find(x => x.identifier === identifier) || players[0];
      const own = allAccounts.filter(a => a.owner === p.identifier);
      return { ok: true, player: Object.assign({}, p, {
        credit: { score: 712, band: 'Good', min: 300, max: 850 },
        accounts: own.length ? own : [allAccounts[0]],
        tx: mgrTx(own.length ? own[0].id : 1).slice(0, 14),
        cards: p.identifier === ME ? cards.map(c => ({ id: c.id, card_number: '•••• ' + c.number.slice(-4), card_type: c.type, kind: c.kind, holder: c.holder,
          status: c.status, balance: c.balance, credit_limit: c.kind === 'credit' ? c.limit : 0, account_number: acc[c.accountId].number })) : [],
        loans: p.identifier === ME ? [{ id: loan.id, tier: 'standard', principal: 5000, remaining: loan.remaining, payment: 175, missed: 0, status: loan.status, next_payment: now() + 2000 }] : [],
        bills: p.identifier === ME ? bills.map(b => ({ id: b.id, issuer_label: b.issuer_label, amount: b.amount, reason: b.reason, status: b.status })) : [],
      }) };
    },
    transactions: (id) => ({ ok: true, rows: mgrTx(id) }),
    societies: () => ({ ok: true, rows: allAccounts.filter(a => a.type === 'society').map((a, i) => Object.assign({ members: [9, 6, 4, 3, 5][i] || 2 }, a)) }),
    accounts: (q, kind) => {
      const rows = allAccounts.filter(a => (!kind || kind === 'all' || a.type === kind) &&
        (!q || (a.account_number + a.label + a.owner).toLowerCase().includes(String(q).toLowerCase()))).sort((a, b) => b.balance - a.balance);
      const counts = {}; allAccounts.forEach(a => { counts[a.type] = (counts[a.type] || 0) + 1; });
      return { ok: true, rows, counts };
    },
    audit: (page) => ({ ok: true, rows: audits.concat(audits.map(a => Object.assign({}, a, { at: a.at - 86400 }))), page: 1, pages: 1, total: 16 }),
    settings: () => ({ ok: true, data: CFG.settings }),
    setting: (path, value, reset) => { CFG.settings.values[path] = value; CFG.settings.overridden[path] = !reset; return { ok: true, msg: reset ? 'Back to config.lua.' : 'Saved.' }; },
    resetSettings: () => { Object.keys(CFG.settings.overridden).forEach(k => { CFG.settings.overridden[k] = false; }); return { ok: true, msg: 'Every setting is back to config.lua.' }; },
    export: () => ({ ok: true, text: "Config.ATM.withdrawFee = 5\nConfig.UI.accent = '#08afa2'" }),
    branches: () => ({ ok: true, data: { rows: banks.map((b, i) => Object.assign({ i: i + 1 }, b)), edited: false,
      default: { machine: { x: 0.0, y: 0.6, z: 0.0 }, machineHeading: 0, counter: { x: 0.0, y: 0.4, z: 0.95 } } } }),
    market: () => ({ ok: true, rows: assets.map(a => ({ id: a.id, label: a.label, kind: a.kind, price: a.price, open: a.open, floor: a.floor,
      ceiling: a.ceiling, start: a.start, volatility: a.volatility, history: a.history.slice(-60), holders: Math.round(3 + rnd() * 40),
      units: Math.round(rnd() * 900), invested: Math.round(rnd() * 400000) })) }),
  };
  const MDONE = { adjust: 'Balance adjusted.', freeze: 'Account updated.', rename: 'Account renamed.', wallet: 'Cash updated.', credit: 'Credit score set.',
    loan: 'Loan updated.', card: 'Card updated.', bill: 'Bill cancelled.', branchSave: 'Branch saved.', branchDelete: 'Branch removed.',
    branchesReset: 'Branches are back to config.lua.', counterSave: 'Counter saved.', marketSet: 'Price set.' };

  /* ── the NUI bridge ─────────────────────────────────────── */
  const post = (msg) => window.postMessage(msg, '*');
  const json = (v) => Promise.resolve({ ok: true, status: 200, json: async () => clone(v), text: async () => JSON.stringify(v) });
  const real = window.fetch.bind(window);

  window.fetch = (url, opt) => {
    const u = String(url);
    const m = u.match(/^https:\/\/[^/]+\/([A-Za-z]+)/);
    if (!m || /^https:\/\/cfx-nui/.test(u)) return real(url, opt);
    let body = {};
    try { body = JSON.parse((opt && opt.body) || '{}'); } catch (e) { body = {}; }
    const name = m[1];

    if (name === 'request') {
      const fn = BANK[body.name];
      const short = String(body.name || '').replace('nz_bank:', '');
      return json(fn ? fn(...(body.args || [])) : ok(DONE[short] || 'Done.'));
    }
    if (name === 'mgr') {
      const fn = MGR[body.name];
      return json(fn ? fn(...(body.args || [])) : ok(MDONE[body.name] || 'Done.'));
    }
    if (name === 'mgrWorld') {
      if (body.what === 'here') return json({ ok: true, pos: { x: 160.2, y: -1030.4, z: 29.3 } });
      return json(ok('Done in the preview.'));
    }
    if (name === 'notify') { if (window.showToast) window.showToast(body.title, body.description, body.type); return json({ ok: true }); }
    if (name === 'findAtm') return json({ ok: true, distance: 240, street: 'Vespucci Blvd' });
    if (name === 'pinResult') { setTimeout(openBank, 200); return json({ ok: true }); }
    if (name === 'close' || name === 'mgrClose') { closed = true; return json({ ok: true }); }
    return json({ ok: true });
  };

  /* ── opening it ─────────────────────────────────────────── */
  let closed = false;
  function openBank() {
    post({ action: 'open', data: payload() });
    const page = Q.get('page');
    if (page) setTimeout(() => { if (window.S) { S.page = page; chrome(); render(); } }, 60);
  }
  function openManager() {
    post({ action: 'manager', data: { me: 'NayZeee', currency: CFG.currency, ui: CFG.ui, version: '1.2.0', framework: 'qbox', inventory: 'ox_inventory' }, page: Q.get('page') || 'overview' });
  }
  function start() {
    closed = false;
    if (Q.has('manager')) openManager();
    else if (Q.has('pin')) post({ action: 'pinpad', data: { card: { id: 1, number: '4921773011864410' }, serverName: CFG.serverName, ui: CFG.ui } });
    else openBank();
  }
  window.addEventListener('load', () => {
    // a dark backdrop stands in for the game behind the menu
    document.documentElement.style.background = 'radial-gradient(120% 90% at 30% 20%,#1b2a33 0%,#0b0f14 55%,#050608 100%)';
    start();
  });
  // closed in the preview: a click anywhere opens it again
  document.addEventListener('click', () => { if (closed && !document.body.classList.contains('up') && !document.body.classList.contains('mgr-up')) start(); });
})();
