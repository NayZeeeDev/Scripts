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
     index.html?talk        the banker at the counter
     index.html?site=maze   another bank: fleeca, pacific, blaine, maze, union
     index.html?light       the light site
     index.html?rail        the sidebar as icons only
     index.html?lang=fr     the banker in French
     index.html?nosignin    straight past the sign-in page
     index.html?pin         the ATM PIN pad (any four digits work)
     index.html?page=cards  open on a page (dashboard, transactions,
                            savings, pending, tiers, shared, cards,
                            society, loans, bills, scheduled, invest,
                            statements, settings)
   ═══════════════════════════════════════════════════════════ */
(function () {
  if (window.invokeNative) return;   // in game: do nothing

  const CFG = {"ui":{"accent":"#08afa2","logo":"logo.png","accentDark":"#067d74","mark":"mark.png","background":"#07080A","name":"Fleeca Bank","accentLight":"#0fd4c4","panel":"#0C0C0F","danger":"#e5484d"},"intro":{"enabled":false,"duration":1600,"tagline":"Secure Banking"},"serverName":"Los Santos","currency":"$","loanTiers":[{"label":"Standard","termDays":30,"interest":0.05,"amount":5000,"minCredit":300,"id":"standard","payment":175},{"label":"Premium","termDays":45,"interest":0.1,"amount":10000,"minCredit":450,"id":"premium","payment":245},{"label":"Diamond","termDays":60,"interest":0.15,"amount":20000,"minCredit":600,"id":"diamond","payment":384},{"label":"Platinum","termDays":80,"interest":0.2,"amount":50000,"minCredit":750,"id":"platinum","payment":750}],"cardTypes":[{"label":"Debit Card","blurb":"Spends from the account it is attached to.","item":"card_debit","dailyLimit":5000,"minCredit":0,"price":1000,"id":"debit","kind":"debit"},{"label":"Secured Card","item":"card_secured","blurb":"Backed by a deposit you put up. Builds credit from nothing.","id":"secured","deposit":{"max":50000,"multiplier":1.0,"min":2500},"dailyLimit":5000,"minCredit":0,"price":500,"apr":0.1,"kind":"secured"},{"label":"Unsecured Card","item":"card_credit","blurb":"A credit line with no deposit. Needs a decent score.","id":"unsecured","creditLimit":15000,"dailyLimit":10000,"minCredit":500,"price":1500,"apr":0.18,"kind":"credit"},{"label":"Platinum Credit","item":"card_platinum","blurb":"The big line. Low rate, high ceiling, strict entry.","id":"platinum","creditLimit":75000,"dailyLimit":50000,"minCredit":700,"price":5000,"apr":0.12,"kind":"credit"}],"cardSkins":["teal","noir","chrome","crimson"],"cardLimits":[1000,5000,25000,50000,100000],"cardPrice":1000,"maxCards":3,"tiers":[{"label":"Starter","checkingCap":15000,"tag":"Getting started","unlockAt":0,"perks":[],"id":"starter","savingsCap":5000},{"label":"Silver","checkingCap":100000,"tag":"Ride for less","unlockAt":5000,"perks":{"taxi":0.2},"id":"silver","savingsCap":10000},{"label":"Gold","checkingCap":500000,"tag":"Home and garage","unlockAt":10000,"perks":{"property":0.2},"id":"gold","savingsCap":100000},{"label":"Black","checkingCap":2000000,"tag":"Premium","unlockAt":100000,"perks":{"customs":0.1,"interest":true},"id":"black","savingsCap":2000000}],"assets":[{"label":"Bitcoin","floor":8000,"volatility":0.045,"start":45000,"about":"The big digital coin. Huge swings both ways — fortunes are made and lost fast.","ceiling":250000,"id":"BTC","kind":"crypto"},{"label":"Ethereum","floor":400,"volatility":0.05,"start":2800,"about":"The second coin. Even jumpier than Bitcoin, and cheaper to get into.","ceiling":20000,"id":"ETH","kind":"crypto"},{"label":"LS Index","floor":120,"volatility":0.022,"start":620,"about":"The whole Los Santos market in one buy. The steadiest thing here — slow, but calm.","ceiling":4000,"id":"LSX","kind":"index"},{"label":"Maze Bank","floor":20,"volatility":0.03,"start":145,"about":"Shares in the city's biggest bank. Moves with the economy, a middle-ground pick.","ceiling":1200,"id":"MZE","kind":"stock"},{"label":"Pisswasser","floor":8,"volatility":0.038,"start":62,"about":"The beer company. Cheap shares that move on hype — a fun gamble.","ceiling":600,"id":"PSQ","kind":"stock"}],"market":{"fee":null,"minTrade":100,"tickMinutes":5},"savingsRate":0.001,"settings":{"groups":[{"label":"General","items":[{"h":"The ATM screen, the PIN pad and papers","l":"City name","p":"ServerName","t":"text"},{"h":"The phone app and papers; each bank site has its own","l":"Bank name","p":"UI.name","t":"text"},{"max":3,"l":"Currency symbol","p":"Currency","t":"text"},{"h":"1 500$ instead of $1 500","l":"Symbol after the amount","p":"CurrencyRight","t":"bool"},{"h":"The phone app and this panel; bank sites use Config.Sites","l":"Accent colour","p":"UI.accent","t":"color"},{"l":"Accent hover","p":"UI.accentLight","t":"color"},{"l":"Accent shadow","p":"UI.accentDark","t":"color"},{"h":"Only the Close button and destructive actions","l":"Danger colour","p":"UI.danger","t":"color"},{"h":"A short loading screen when the bank opens (off by default)","l":"Boot intro","p":"Intro.enabled","t":"bool"},{"l":"Intro tagline","p":"Intro.tagline","t":"text"},{"t":"select","l":"Notifications","p":"Notify","o":["ox_lib","esx","qb","custom"]},{"r":true,"t":"text","h":"A file in locales/","p":"Locale","l":"Language file"},{"h":"Extra lines in the server console","l":"Debug output","p":"Debug","t":"bool"},{"max":100000,"t":"number","l":"Rows kept per account","h":"0 keeps everything","p":"MaxSavedTransactions","min":0}],"id":"general"},{"label":"Branches","items":[{"h":"Off draws a marker instead of a teller","l":"Tellers at branches","p":"SpawnPeds","t":"bool"},{"h":"They greet the player and open the right page","l":"Bankers talk","p":"Banker.enabled","t":"bool"},{"h":"A second option that skips the conversation","l":"\"Open banking\" too","p":"Banker.quickOpen","t":"bool"},{"t":"select","l":"Bankers speak","h":"auto follows the language file; each player can switch","p":"Banker.language","o":["auto","en","fr"]},{"max":1,"t":"number","l":"Voice volume","step":0.05,"p":"Banker.volume","min":0},{"h":"Each bank signs the player in before its site opens","l":"Sign-in page","p":"SignIn.enabled","t":"bool"},{"t":"select","l":"Sites open in","h":"Until a player picks for themselves","p":"SiteMode","o":["dark","light"]},{"l":"Map blips","p":"Blip.enabled","t":"bool"},{"h":"Each bank keeps its own name and colour on the map","l":"Blips per bank","p":"Blip.perBank","t":"bool"},{"l":"Blip name","p":"Blip.name","t":"text"},{"max":900,"t":"number","l":"Blip sprite","p":"Blip.sprite","min":0},{"max":85,"t":"number","l":"Blip colour","p":"Blip.colour","min":0},{"max":2,"t":"number","l":"Blip size","step":0.05,"p":"Blip.scale","min":0.2},{"h":"Branches close overnight; ATMs never do","l":"Opening hours","p":"WorkingHours.enabled","t":"bool"},{"max":23,"t":"number","l":"Opens at","p":"WorkingHours.openHour","min":0},{"max":23,"t":"number","l":"Closes at","p":"WorkingHours.closeHour","min":0},{"max":60,"t":"number","h":"How far from the teller still counts as inside","l":"Branch reach (m)","step":0.5,"p":"Security.branchRange","min":2},{"max":10,"t":"number","l":"Interaction reach (m)","step":0.1,"p":"TargetDistance","min":0.5},{"r":true,"t":"select","l":"Third-eye","p":"Target","o":["ox_target","qb-target","none"]}],"id":"branches"},{"label":"Teller counter","items":[{"h":"The teller counts cash through a machine and slides it over","l":"Cash over the counter","p":"Teller.enabled","t":"bool"},{"l":"Money counter model","p":"Teller.machineProp","t":"text"},{"l":"Cash model","p":"Teller.cashProp","t":"text"},{"max":180,"t":"number","l":"Machine turned (°)","p":"Teller.machineHeading","min":-180},{"max":1,"t":"number","l":"Notes height on machine (m)","step":0.01,"p":"Teller.machineTop","min":0},{"max":180,"t":"number","l":"Notes turned on machine (°)","p":"Teller.notesHeading","min":-180},{"max":15,"t":"number","l":"Counting time (s)","step":0.1,"p":"Teller.countSeconds","min":0.5},{"max":600,"t":"number","l":"Cash waits on counter (s)","p":"Teller.collectSeconds","min":10},{"max":30,"t":"number","l":"Walk-away distance (m)","step":0.5,"p":"Teller.walkAway","min":2}],"id":"teller"},{"label":"Physical cash","items":[{"r":true,"t":"bool","h":"Every dollar is a $1–$100 note in the inventory","p":"Cash.enabled","l":"Banknotes"},{"r":true,"t":"bool","h":"Keep framework cash equal to the notes carried","p":"Cash.mirror","l":"Shops and other scripts"},{"max":30,"t":"number","l":"Recount every (s)","p":"Cash.syncSeconds","min":1},{"l":"Change loose cash on join","p":"Cash.convertOnJoin","t":"bool"},{"max":100000,"t":"number","l":"Exact change up to","h":"Above this the largest notes go first","p":"Cash.exactUpTo","min":0}],"id":"cash"},{"label":"ATMs","items":[{"l":"Card needed","p":"ATM.requireCard","t":"bool"},{"l":"PIN needed","p":"ATM.requirePin","t":"bool"},{"h":"Off asks once per session","l":"PIN every use","p":"ATM.pinEveryUse","t":"bool"},{"max":10,"t":"number","l":"Wrong PINs before block","p":"ATM.pinAttempts","min":1},{"max":25,"t":"number","pct":true,"l":"Withdrawal fee","step":0.1,"p":"ATM.withdrawFee","min":0},{"max":10000000,"t":"number","l":"Most per withdrawal","p":"ATM.maxWithdraw","min":0},{"l":"Machine holds the card","p":"ATM.holdCard","t":"bool"},{"max":6,"t":"number","r":true,"l":"Use reach (m)","step":0.1,"p":"ATM.targetDistance","min":0.5},{"max":60,"t":"number","l":"Server timeout (s)","p":"ATM.timeoutSeconds","min":3},{"l":"Hide minimap at the machine","p":"ATM.hideRadar","t":"bool"},{"h":"Off opens the regular bank window at ATMs","l":"In-world screen","p":"ATM.screen.enabled","t":"bool"},{"max":2,"t":"number","l":"Camera distance (m)","step":0.05,"p":"ATM.screen.camera.back","min":0.3},{"max":0.5,"t":"number","l":"Camera height (m)","step":0.01,"p":"ATM.screen.camera.up","min":-0.5},{"max":80,"t":"number","l":"Camera field of view","p":"ATM.screen.camera.fov","min":20},{"l":"Card insert animation","p":"ATM.animation.enabled","t":"bool"},{"l":"Cash and receipts from the slots","p":"ATM.slots.enabled","t":"bool"},{"max":10,"t":"number","l":"ATM reach (m)","step":0.1,"p":"Security.atmRange","min":1}],"id":"atm"},{"label":"Accounts","items":[{"max":100000000,"t":"number","l":"Starting balance","p":"Accounts.startingBalance","min":0},{"max":25,"t":"number","pct":true,"l":"Transfer fee","step":0.1,"p":"Accounts.transferFee","min":0},{"max":1000000,"t":"number","l":"Smallest transfer","p":"Accounts.minTransfer","min":1},{"max":1000000000,"t":"number","l":"Largest transfer","p":"Accounts.maxTransfer","min":1},{"l":"Allow negative balances","p":"Accounts.allowNegative","t":"bool"},{"max":50,"t":"number","l":"Shared accounts per player","p":"Accounts.maxShared","min":0},{"max":100,"t":"number","l":"People per shared account","p":"Accounts.maxSharedMembers","min":1},{"max":10000000,"t":"number","l":"Shared account cost","p":"Accounts.sharedCreationCost","min":0},{"max":10000000,"t":"number","l":"Savings account cost","p":"Accounts.savingsCreationCost","min":0},{"max":10000000,"t":"number","l":"New account number cost","p":"Accounts.numberChangeCost","min":0},{"max":50,"t":"number","l":"Standing orders per player","p":"Accounts.maxScheduled","min":0},{"max":1000000000,"t":"number","l":"Personal withdrawal cap","h":"0 = no cap","p":"Accounts.withdrawLimits.personal","min":0},{"max":1000000000,"t":"number","l":"Shared withdrawal cap","p":"Accounts.withdrawLimits.shared","min":0},{"max":1000000000,"t":"number","l":"Society withdrawal cap","p":"Accounts.withdrawLimits.society","min":0},{"max":1000000000,"t":"number","l":"Savings withdrawal cap","p":"Accounts.withdrawLimits.savings","min":0}],"id":"accounts"},{"label":"Cards & credit","items":[{"h":"Off removes cards and the Cards tab","l":"Cards","p":"Cards.enabled","t":"bool"},{"max":20,"t":"number","l":"Cards per account","p":"Cards.maxPerAccount","min":1},{"max":1000000,"t":"number","l":"Replacement price","p":"Cards.replacementPrice","min":0},{"max":1000000,"t":"number","l":"PIN change price","p":"Cards.pinChangePrice","min":0},{"max":168,"t":"number","l":"Spend limit window (h)","p":"Cards.limitResetHours","min":1},{"max":120,"t":"number","l":"Card lifetime (months)","p":"Cards.expiryMonths","min":1},{"r":true,"l":"Cards as items","p":"Cards.physicalItem","t":"bool"},{"l":"Cards can be stolen","p":"Cards.stealable","t":"bool"},{"l":"Contactless","p":"Cards.express.enabled","t":"bool"},{"max":1000000,"t":"number","l":"Contactless up to","p":"Cards.express.threshold","min":0},{"max":100000,"t":"number","l":"Statement every (min)","p":"CreditCards.statementMinutes","min":5},{"max":100000,"t":"number","l":"Time to pay (min)","p":"CreditCards.dueMinutes","min":5},{"max":100,"t":"number","l":"Minimum payment","pct":true,"p":"CreditCards.minPaymentPct","min":0},{"max":1000000,"t":"number","l":"Late fee","p":"CreditCards.lateFee","min":0},{"max":20,"t":"number","l":"Missed before freeze","p":"CreditCards.missedBeforeFreeze","min":1},{"max":2000,"t":"number","l":"Starting credit score","p":"Credit.starting","min":0},{"max":2000,"t":"number","l":"Lowest score","p":"Credit.min","min":0},{"max":2000,"t":"number","l":"Highest score","p":"Credit.max","min":1}],"id":"cards"},{"label":"Loans","items":[{"h":"Off closes lending and removes the Loans tab","l":"Loans","p":"Loans.enabled","t":"bool"},{"max":10,"t":"number","l":"Loans per player","p":"Loans.maxActive","min":1},{"max":100000,"t":"number","l":"Cooldown after paying (min)","p":"Loans.cooldownMinutes","min":0},{"max":50,"t":"number","pct":true,"l":"Origination fee","step":0.1,"p":"Loans.originationFee","min":0},{"max":100000,"t":"number","l":"Instalment every (min)","p":"Loans.paymentIntervalMin","min":5},{"l":"Take instalments automatically","p":"Loans.autoPay","t":"bool"},{"l":"Charge while offline","p":"Loans.chargeOffline","t":"bool"},{"max":20,"t":"number","l":"Missed before default","p":"Loans.missedBeforeDefault","min":1},{"max":200,"t":"number","l":"Default penalty","pct":true,"p":"Loans.defaultPenalty","min":0},{"max":100,"t":"number","l":"Early payoff discount","pct":true,"p":"Loans.earlyPayoffDiscount","min":0},{"l":"No new loans after a default","p":"Loans.blacklistOnDefault","t":"bool"}],"id":"loans"},{"label":"Savings & overdraft","items":[{"h":"Off removes the Savings tab","l":"Savings","p":"Savings.enabled","t":"bool"},{"max":10,"t":"number","pct":true,"l":"Interest per payout","step":0.01,"p":"Savings.interestRate","min":0},{"max":100000,"t":"number","l":"Payout every (min)","p":"Savings.payoutMinutes","min":5},{"max":10000000000,"t":"number","l":"Most in savings","p":"Savings.maxBalance","min":0},{"max":25,"t":"number","pct":true,"l":"Withdrawal fee","step":0.1,"p":"Savings.withdrawFee","min":0},{"l":"Interest only while online","p":"Savings.requireOnline","t":"bool"},{"l":"Overdraft","p":"Overdraft.enabled","t":"bool"},{"l":"Players switch it on themselves","p":"Overdraft.optIn","t":"bool"},{"l":"Cover from savings first","p":"Overdraft.savingsFirst","t":"bool"},{"max":100000000,"t":"number","l":"Overdraft line","p":"Overdraft.limit","min":0},{"max":100000000,"t":"number","l":"Smallest line","p":"Overdraft.minLimit","min":0},{"max":1000000,"t":"number","l":"Overdrawn fee","p":"Overdraft.fee","min":0},{"max":100000,"t":"number","l":"Interest-free (min)","p":"Overdraft.graceMinutes","min":0},{"max":100,"t":"number","pct":true,"l":"Interest per charge","step":0.1,"p":"Overdraft.interestRate","min":0}],"id":"savings"},{"label":"Tiers & Vault","items":[{"r":true,"t":"bool","h":"Checking caps, Pending money and the locked Vault","p":"Tiers.enabled","l":"Account tiers"},{"h":"Gold keeps Silver's discounts","l":"Perks carry up","p":"Tiers.stackPerks","t":"bool"},{"max":365,"t":"number","l":"Pending kept (days)","h":"Then it lands over the cap anyway. 0 = never","p":"Tiers.pendingDays","min":0},{"l":"Tier 1 name","p":"Tiers.levels.1.label","t":"text"},{"max":10000000000,"t":"number","l":"Tier 1 checking cap","p":"Tiers.levels.1.checkingCap","min":0},{"max":10000000000,"t":"number","l":"Tier 1 Vault cap","p":"Tiers.levels.1.savingsCap","min":0},{"l":"Tier 2 name","p":"Tiers.levels.2.label","t":"text"},{"max":10000000000,"t":"number","l":"Tier 2 unlocks at","h":"Vault balance that reaches it","p":"Tiers.levels.2.unlockAt","min":0},{"max":10000000000,"t":"number","l":"Tier 2 checking cap","p":"Tiers.levels.2.checkingCap","min":0},{"max":10000000000,"t":"number","l":"Tier 2 Vault cap","p":"Tiers.levels.2.savingsCap","min":0},{"l":"Tier 3 name","p":"Tiers.levels.3.label","t":"text"},{"max":10000000000,"t":"number","l":"Tier 3 unlocks at","h":"Vault balance that reaches it","p":"Tiers.levels.3.unlockAt","min":0},{"max":10000000000,"t":"number","l":"Tier 3 checking cap","p":"Tiers.levels.3.checkingCap","min":0},{"max":10000000000,"t":"number","l":"Tier 3 Vault cap","p":"Tiers.levels.3.savingsCap","min":0},{"l":"Tier 4 name","p":"Tiers.levels.4.label","t":"text"},{"max":10000000000,"t":"number","l":"Tier 4 unlocks at","h":"Vault balance that reaches it","p":"Tiers.levels.4.unlockAt","min":0},{"max":10000000000,"t":"number","l":"Tier 4 checking cap","p":"Tiers.levels.4.checkingCap","min":0},{"max":10000000000,"t":"number","l":"Tier 4 Vault cap","p":"Tiers.levels.4.savingsCap","min":0},{"h":"Off lets players release money with a cooldown and penalty","l":"Vault locked for good","p":"Vault.lock","t":"bool"},{"max":720,"t":"number","l":"Release cooldown (h)","p":"Vault.release.cooldownHours","min":0},{"max":100,"t":"number","pct":true,"l":"Release penalty","step":0.5,"p":"Vault.release.penalty","min":0},{"max":100000000,"t":"number","l":"Pocket cash cap","h":"Most cash out of an ATM or teller. 0 = none","p":"Pocket.cap","min":0},{"h":"Or call WipePocketCash from your death script","l":"Lose cash on death","p":"Pocket.autoWipe","t":"bool"},{"max":100000000,"t":"number","l":"Bank-only from","h":"Purchases at or over this must be paid by bank","p":"Digital.threshold","min":0}],"id":"tiers"},{"label":"Bills & payroll","items":[{"h":"Off removes the Bills tab","l":"Bills","p":"Bills.enabled","t":"bool"},{"max":1000000,"t":"number","l":"Overdue after (min)","p":"Bills.overdueMinutes","min":5},{"max":200,"t":"number","l":"Late penalty","pct":true,"p":"Bills.latePenalty","min":0},{"max":1000000000,"t":"number","l":"Largest bill","p":"Bills.maxAmount","min":1},{"l":"Auto-pay allowed","p":"Bills.autoPay","t":"bool"},{"max":1000000000,"t":"number","l":"Auto-pay up to","h":"0 = no cap","p":"Bills.autoPayMax","min":0},{"r":true,"l":"Watch other billing scripts","p":"Bridge.watch.enabled","t":"bool"},{"l":"Tell players about new invoices","p":"Bridge.watch.notify","t":"bool"},{"max":500,"t":"number","l":"Bill reach (m)","h":"0 = anywhere","p":"Bridge.maxDistance","min":0},{"r":true,"t":"select","h":"esx = the framework, bank = this bank","l":"Who pays wages","p":"Payroll.mode","o":["esx","bank"]},{"max":10000000,"t":"number","l":"Highest wage","p":"Payroll.maxWage","min":0},{"l":"Players pick bank or cash wages","p":"DirectDeposit.enabled","t":"bool"}],"id":"bills"},{"label":"Investments","items":[{"h":"Off removes the Investments tab","l":"Investments","p":"Market.enabled","t":"bool"},{"max":1440,"t":"number","r":true,"l":"Prices move every (min)","p":"Market.tickMinutes","min":1},{"max":25,"t":"number","pct":true,"l":"Trade fee","step":0.1,"p":"Market.tradeFee","min":0},{"max":10000000,"t":"number","l":"Smallest order","p":"Market.minTrade","min":1},{"max":10000000000,"t":"number","l":"Most per asset","p":"Market.maxHolding","min":1}],"id":"market"},{"label":"Phone, papers & sound","items":[{"r":true,"l":"Phone app","p":"Phone.enabled","t":"bool"},{"l":"Business account on the phone","p":"Phone.business","t":"bool"},{"max":100000000,"t":"number","l":"Largest money request","p":"Phone.maxRequest","min":0},{"r":true,"t":"bool","h":"Receipts, statements and credit reports as items","p":"Paper.enabled","l":"Printed papers"},{"max":100000,"t":"number","l":"Print price","p":"Paper.price","min":0},{"l":"Statements","p":"Statements.enabled","t":"bool"},{"max":100000,"t":"number","l":"Statement fee","p":"Statements.fee","min":0},{"l":"Sounds","p":"Sounds.enabled","t":"bool"},{"max":100,"t":"number","l":"Volume","pct":true,"p":"Sounds.volume","min":0},{"l":"Discord logs","p":"Logs.enabled","t":"bool"},{"t":"text","s":true,"h":"Kept on the server, never sent to players","p":"Logs.webhook","l":"Discord webhook"}],"id":"extras"}],"values":{"ServerName":"Los Santos","UI.name":"Fleeca Bank","Currency":"$","CurrencyRight":false,"UI.accent":"#08afa2","UI.accentLight":"#0fd4c4","UI.accentDark":"#067d74","UI.danger":"#e5484d","Intro.enabled":false,"Intro.tagline":"Secure Banking","Notify":"ox_lib","Locale":"en","Debug":false,"MaxSavedTransactions":250,"SpawnPeds":true,"Banker.enabled":true,"Banker.quickOpen":true,"Banker.language":"auto","Banker.volume":0.8,"SignIn.enabled":true,"SiteMode":"dark","Blip.enabled":true,"Blip.perBank":true,"Blip.name":"Bank","Blip.sprite":108,"Blip.colour":2,"Blip.scale":0.7,"WorkingHours.enabled":false,"WorkingHours.openHour":6,"WorkingHours.closeHour":22,"Security.branchRange":12.0,"TargetDistance":2.0,"Target":"ox_target","Teller.enabled":true,"Teller.machineProp":"bkr_prop_money_counter","Teller.cashProp":"prop_anim_cash_pile_01","Teller.machineHeading":0.0,"Teller.machineTop":0.22,"Teller.notesHeading":90.0,"Teller.countSeconds":4.1,"Teller.collectSeconds":60,"Teller.walkAway":6.0,"Cash.enabled":false,"Cash.mirror":true,"Cash.syncSeconds":2,"Cash.convertOnJoin":true,"Cash.exactUpTo":5000,"ATM.requireCard":true,"ATM.requirePin":true,"ATM.pinEveryUse":true,"ATM.pinAttempts":3,"ATM.withdrawFee":0.0,"ATM.maxWithdraw":25000,"ATM.holdCard":true,"ATM.targetDistance":2.5,"ATM.timeoutSeconds":10,"ATM.hideRadar":true,"ATM.screen.enabled":true,"ATM.screen.camera.back":0.7,"ATM.screen.camera.up":0.1,"ATM.screen.camera.fov":45.0,"ATM.animation.enabled":true,"ATM.slots.enabled":true,"Security.atmRange":3.5,"Accounts.startingBalance":2500,"Accounts.transferFee":0.0,"Accounts.minTransfer":1,"Accounts.maxTransfer":5000000,"Accounts.allowNegative":false,"Accounts.maxShared":3,"Accounts.maxSharedMembers":8,"Accounts.sharedCreationCost":5000,"Accounts.savingsCreationCost":0,"Accounts.numberChangeCost":250,"Accounts.maxScheduled":5,"Accounts.withdrawLimits.personal":0,"Accounts.withdrawLimits.shared":250000,"Accounts.withdrawLimits.society":500000,"Accounts.withdrawLimits.savings":0,"Cards.enabled":true,"Cards.maxPerAccount":3,"Cards.replacementPrice":500,"Cards.pinChangePrice":0,"Cards.limitResetHours":24,"Cards.expiryMonths":24,"Cards.physicalItem":false,"Cards.stealable":true,"Cards.express.enabled":true,"Cards.express.threshold":2500,"CreditCards.statementMinutes":120,"CreditCards.dueMinutes":60,"CreditCards.minPaymentPct":0.1,"CreditCards.lateFee":500,"CreditCards.missedBeforeFreeze":3,"Credit.starting":300,"Credit.min":0,"Credit.max":850,"Loans.enabled":true,"Loans.maxActive":1,"Loans.cooldownMinutes":120,"Loans.originationFee":0.02,"Loans.paymentIntervalMin":60,"Loans.autoPay":true,"Loans.chargeOffline":true,"Loans.missedBeforeDefault":3,"Loans.defaultPenalty":0.25,"Loans.earlyPayoffDiscount":0.1,"Loans.blacklistOnDefault":true,"Savings.enabled":true,"Savings.interestRate":0.001,"Savings.payoutMinutes":60,"Savings.maxBalance":5000000,"Savings.withdrawFee":0.0,"Savings.requireOnline":false,"Overdraft.enabled":true,"Overdraft.optIn":true,"Overdraft.savingsFirst":true,"Overdraft.limit":2500,"Overdraft.minLimit":500,"Overdraft.fee":35,"Overdraft.graceMinutes":60,"Overdraft.interestRate":0.05,"Tiers.enabled":true,"Tiers.stackPerks":true,"Tiers.pendingDays":0,"Tiers.levels.1.label":"Starter","Tiers.levels.1.checkingCap":15000,"Tiers.levels.1.savingsCap":5000,"Tiers.levels.2.label":"Silver","Tiers.levels.2.unlockAt":5000,"Tiers.levels.2.checkingCap":100000,"Tiers.levels.2.savingsCap":10000,"Tiers.levels.3.label":"Gold","Tiers.levels.3.unlockAt":10000,"Tiers.levels.3.checkingCap":500000,"Tiers.levels.3.savingsCap":100000,"Tiers.levels.4.label":"Black","Tiers.levels.4.unlockAt":100000,"Tiers.levels.4.checkingCap":2000000,"Tiers.levels.4.savingsCap":2000000,"Vault.lock":true,"Vault.release.cooldownHours":24,"Vault.release.penalty":0.1,"Pocket.cap":20000,"Pocket.autoWipe":false,"Digital.threshold":1000,"Bills.enabled":true,"Bills.overdueMinutes":2880,"Bills.latePenalty":0.15,"Bills.maxAmount":500000,"Bills.autoPay":true,"Bills.autoPayMax":25000,"Bridge.watch.enabled":true,"Bridge.watch.notify":true,"Bridge.maxDistance":15.0,"Payroll.mode":"esx","Payroll.maxWage":25000,"DirectDeposit.enabled":true,"Market.enabled":true,"Market.tickMinutes":5,"Market.tradeFee":0.01,"Market.minTrade":100,"Market.maxHolding":5000000,"Phone.enabled":true,"Phone.business":true,"Phone.maxRequest":25000,"Paper.enabled":true,"Paper.price":0,"Statements.enabled":true,"Statements.fee":0,"Sounds.enabled":true,"Sounds.volume":0.6,"Logs.enabled":false,"Logs.webhook":""},"overridden":{"ServerName":false,"UI.name":false,"Currency":false,"CurrencyRight":false,"UI.accent":true,"UI.accentLight":false,"UI.accentDark":false,"UI.danger":false,"Intro.enabled":false,"Intro.tagline":false,"Notify":false,"Locale":false,"Debug":false,"MaxSavedTransactions":false,"SpawnPeds":false,"Banker.enabled":false,"Banker.quickOpen":false,"Banker.language":false,"Banker.volume":false,"SignIn.enabled":false,"SiteMode":false,"Blip.enabled":false,"Blip.perBank":false,"Blip.name":false,"Blip.sprite":false,"Blip.colour":false,"Blip.scale":false,"WorkingHours.enabled":false,"WorkingHours.openHour":false,"WorkingHours.closeHour":false,"Security.branchRange":false,"TargetDistance":false,"Target":false,"Teller.enabled":false,"Teller.machineProp":false,"Teller.cashProp":false,"Teller.machineHeading":false,"Teller.machineTop":false,"Teller.notesHeading":false,"Teller.countSeconds":false,"Teller.collectSeconds":false,"Teller.walkAway":false,"Cash.enabled":false,"Cash.mirror":false,"Cash.syncSeconds":false,"Cash.convertOnJoin":false,"Cash.exactUpTo":false,"ATM.requireCard":false,"ATM.requirePin":false,"ATM.pinEveryUse":false,"ATM.pinAttempts":false,"ATM.withdrawFee":true,"ATM.maxWithdraw":false,"ATM.holdCard":false,"ATM.targetDistance":false,"ATM.timeoutSeconds":false,"ATM.hideRadar":false,"ATM.screen.enabled":false,"ATM.screen.camera.back":false,"ATM.screen.camera.up":false,"ATM.screen.camera.fov":false,"ATM.animation.enabled":false,"ATM.slots.enabled":false,"Security.atmRange":false,"Accounts.startingBalance":false,"Accounts.transferFee":false,"Accounts.minTransfer":false,"Accounts.maxTransfer":false,"Accounts.allowNegative":false,"Accounts.maxShared":false,"Accounts.maxSharedMembers":false,"Accounts.sharedCreationCost":false,"Accounts.savingsCreationCost":false,"Accounts.numberChangeCost":false,"Accounts.maxScheduled":false,"Accounts.withdrawLimits.personal":false,"Accounts.withdrawLimits.shared":false,"Accounts.withdrawLimits.society":false,"Accounts.withdrawLimits.savings":false,"Cards.enabled":false,"Cards.maxPerAccount":false,"Cards.replacementPrice":false,"Cards.pinChangePrice":false,"Cards.limitResetHours":false,"Cards.expiryMonths":false,"Cards.physicalItem":false,"Cards.stealable":false,"Cards.express.enabled":false,"Cards.express.threshold":false,"CreditCards.statementMinutes":false,"CreditCards.dueMinutes":false,"CreditCards.minPaymentPct":false,"CreditCards.lateFee":false,"CreditCards.missedBeforeFreeze":false,"Credit.starting":false,"Credit.min":false,"Credit.max":false,"Loans.enabled":false,"Loans.maxActive":false,"Loans.cooldownMinutes":false,"Loans.originationFee":false,"Loans.paymentIntervalMin":false,"Loans.autoPay":false,"Loans.chargeOffline":false,"Loans.missedBeforeDefault":false,"Loans.defaultPenalty":false,"Loans.earlyPayoffDiscount":false,"Loans.blacklistOnDefault":false,"Savings.enabled":false,"Savings.interestRate":false,"Savings.payoutMinutes":false,"Savings.maxBalance":false,"Savings.withdrawFee":false,"Savings.requireOnline":false,"Overdraft.enabled":false,"Overdraft.optIn":false,"Overdraft.savingsFirst":false,"Overdraft.limit":false,"Overdraft.minLimit":false,"Overdraft.fee":false,"Overdraft.graceMinutes":false,"Overdraft.interestRate":false,"Tiers.enabled":false,"Tiers.stackPerks":false,"Tiers.pendingDays":false,"Tiers.levels.1.label":false,"Tiers.levels.1.checkingCap":false,"Tiers.levels.1.savingsCap":false,"Tiers.levels.2.label":false,"Tiers.levels.2.unlockAt":false,"Tiers.levels.2.checkingCap":false,"Tiers.levels.2.savingsCap":false,"Tiers.levels.3.label":false,"Tiers.levels.3.unlockAt":false,"Tiers.levels.3.checkingCap":false,"Tiers.levels.3.savingsCap":false,"Tiers.levels.4.label":false,"Tiers.levels.4.unlockAt":false,"Tiers.levels.4.checkingCap":false,"Tiers.levels.4.savingsCap":false,"Vault.lock":false,"Vault.release.cooldownHours":false,"Vault.release.penalty":false,"Pocket.cap":false,"Pocket.autoWipe":false,"Digital.threshold":false,"Bills.enabled":false,"Bills.overdueMinutes":false,"Bills.latePenalty":false,"Bills.maxAmount":false,"Bills.autoPay":false,"Bills.autoPayMax":false,"Bridge.watch.enabled":false,"Bridge.watch.notify":false,"Bridge.maxDistance":false,"Payroll.mode":false,"Payroll.maxWage":false,"DirectDeposit.enabled":false,"Market.enabled":false,"Market.tickMinutes":false,"Market.tradeFee":false,"Market.minTrade":false,"Market.maxHolding":false,"Phone.enabled":false,"Phone.business":false,"Phone.maxRequest":false,"Paper.enabled":false,"Paper.price":false,"Statements.enabled":false,"Statements.fee":false,"Sounds.enabled":false,"Sounds.volume":false,"Logs.enabled":false,"Logs.webhook":false}},"banks":[{"label":"Fleeca Bank","y":-1042.33,"x":149.43,"w":341.65,"site":"fleeca","ped":"ig_bankman","z":29.37},{"label":"Fleeca Bank","y":-331.92,"x":-1211.93,"w":28.03,"site":"fleeca","ped":"ig_bankman","z":37.78},{"label":"Fleeca Bank","y":482.95,"x":-2961.1,"w":89.7,"site":"fleeca","ped":"ig_bankman","z":15.7},{"label":"Fleeca Bank","y":-280.55,"x":313.82,"w":350.46,"site":"fleeca","ped":"ig_bankman","z":54.16},{"label":"Fleeca Bank","y":-51.33,"x":-351.39,"w":341.78,"site":"fleeca","ped":"ig_bankman","z":49.04},{"label":"Fleeca Bank","y":2708.28,"x":1174.94,"w":187.29,"site":"fleeca","ped":"ig_bankman","z":38.09},{"label":"Fleeca Bank","y":-1691.89,"x":-437.07,"w":151.59,"site":"fleeca","ped":"ig_bankman","z":20.92},{"label":"Pacific Standard","y":224.72,"x":247.97,"w":162.74,"site":"pacific","ped":"ig_bankman","z":106.29},{"label":"Blaine County Savings","y":6470.14,"x":-111.11,"w":140.34,"site":"blaine","ped":"ig_bankman","z":31.63}],"sites":{"fleeca":{"accent":"#2fbf71","match":["fleeca"],"accentLight":"#4fdc8f","name":"Fleeca","gameLogo":["CHAR_BANK_FLEECA","CHAR_BANK_FLEECA"],"tagline":{"en":"Banking that keeps up with you","fr":"La banque qui suit votre rythme"},"points":{"en":["Personal and shared accounts","Instant transfers","Cards ready the same day"],"fr":["Comptes personnels et partagés","Virements instantanés","Cartes prêtes le jour même"]},"domain":"www.fleeca-online.ls","style":"fleeca","blip":2,"accentDark":"#10733f","voice":"marcus"},"blaine":{"accent":"#e0834e","match":["blaine","paleto","sandy","grapeseed"],"accentLight":"#f2a274","name":"Blaine County Savings","accentDark":"#a34e1e","points":{"en":["Farm and truck loans","Savings that stay put","No city nonsense"],"fr":["Prêts agricoles et véhicules","Une épargne à l'abri","Sans les manières de la ville"]},"domain":"www.blainecountysavings.ls","style":"blaine","blip":47,"tagline":{"en":"Honest money, north of the city","fr":"L'argent honnête, au nord de la ville"},"voice":"walt"},"maze":{"accent":"#e8414f","match":["maze"],"accentLight":"#ff6b76","name":"Maze Bank","gameLogo":["CHAR_BANK_MAZE","CHAR_BANK_MAZE"],"tagline":{"en":"A machine on every corner","fr":"Un distributeur à chaque coin de rue"},"points":{"en":["Cash day and night","Statements on the spot","Every card welcome"],"fr":["Du liquide jour et nuit","Relevés sur place","Toutes les cartes acceptées"]},"domain":"www.mazebank-direct.ls","style":"maze","blip":1,"accentDark":"#b81f30","voice":"marcus"},"pacific":{"accent":"#d6ab52","match":["pacific"],"accentLight":"#ecc878","name":"Pacific Standard","accentDark":"#8a6416","points":{"en":["Vault savings","Investment desk","A banker who knows your name"],"fr":["Épargne au coffre","Service investissement","Un conseiller qui vous connaît"]},"domain":"www.pacificstandard.ls","style":"pacific","blip":46,"tagline":{"en":"Private banking since the first gold bar","fr":"La banque privée depuis le premier lingot"},"voice":"george"},"union":{"accent":"#6c8cff","match":["union"],"accentLight":"#93abff","name":"Union Depository","accentDark":"#3350c4","points":{"en":["Business and payroll accounts","Scheduled transfers","Reserves you can count on"],"fr":["Comptes professionnels et paie","Virements programmés","Des réserves solides"]},"domain":"www.uniondepository.ls","style":"union","blip":3,"tagline":{"en":"Built to be kept","fr":"Conçue pour durer"},"voice":"claire"}},"bankers":{"fr":{"menu":{"leave_sub":"Quitter le guichet","savings_sub":"Mettre de l'argent de côté","loan":"Un prêt","loan_sub":"Emprunter ou rembourser","bills_sub":"Voir ce que vous devez","savings":"Mon épargne","leave":"Rien, merci","account":"Mon compte","card_sub":"Commander, bloquer ou payer","bills":"Payer une facture","role":"Conseiller","account_sub":"Solde, dépôts et virements","card":"Une carte"},"signin":{"skip":"Cliquez ou appuyez sur une touche pour passer","button":"Se connecter","title":"Connexion à votre compte","sub":"Banque en ligne","busy":"Connexion en cours","id":"Identifiant client","password":"Mot de passe"},"name":"Français","lines":{"welcome_union":"Bienvenue chez Union Depository. Comment puis-je vous aider ?","greet_evening":"Bonsoir.","greet_afternoon":"Bon après-midi.","savings":"Excellente idée. Voici votre épargne.","welcome_fleeca":"Bienvenue chez Fleeca. Que puis-je faire pour vous ?","account":"Très bien, voici votre compte.","bye":"Merci, et bonne journée.","greet_back":"Déjà de retour ? Que puis-je faire d'autre pour vous ?","closed":"Désolé, la banque est fermée. Revenez plus tard.","loan":"Un prêt ? Voyons ce que nous pouvons vous proposer.","cash_in":"Je vais compter les billets.","welcome_blaine":"Bienvenue à la banque de Blaine County. Que puis-je faire pour vous ?","nevermind":"Pas de problème. Revenez quand vous voulez.","welcome_maze":"Bienvenue chez Maze Bank. Comment puis-je vous aider ?","greet_morning":"Bonjour.","card":"Une carte, bien sûr. Je vous montre vos cartes.","bills":"Très bien, réglons ces factures.","welcome":"Bienvenue. Que puis-je faire pour vous ?","cash_out":"Un instant, je prépare votre argent.","welcome_pacific":"Bienvenue à la Pacific Standard. Comment puis-je vous aider ?"}},"en":{"menu":{"leave_sub":"Step away from the counter","savings_sub":"Put money out of reach","loan":"A loan","loan_sub":"Borrow, or pay one back","bills_sub":"See what you owe","savings":"My savings","leave":"Nothing, thanks","account":"My account","card_sub":"Order, freeze or pay a card","bills":"Pay a bill","role":"Banker","account_sub":"Balance, deposits and transfers","card":"A card"},"signin":{"skip":"Click or press any key to skip","button":"Sign in","title":"Sign in to your account","sub":"Online banking","busy":"Signing in","id":"Customer ID","password":"Password"},"name":"English","lines":{"welcome_union":"Welcome to Union Depository. How may I help you?","greet_evening":"Good evening.","greet_afternoon":"Good afternoon.","savings":"Smart thinking. I'll open your savings.","welcome_fleeca":"Welcome to Fleeca. What can I do for you?","account":"Alright, let me pull up your account.","bye":"Thank you. Have a good day.","greet_back":"Back already? What else can I do for you?","closed":"Sorry, we're closed. Please come back later.","loan":"A loan? Let's see what we can offer you.","cash_in":"Let me count that for you.","welcome_blaine":"Welcome to Blaine County Savings. What can I do for you?","nevermind":"No problem. Come back any time.","welcome_maze":"Welcome to Maze Bank. How can I help?","greet_morning":"Good morning.","card":"A card, of course. Let me bring up your wallet.","bills":"Let's get those bills out of the way.","welcome":"Welcome in. What can I do for you?","cash_out":"One moment, I'll get your cash.","welcome_pacific":"Welcome to Pacific Standard. How may I help you today?"}}},"voices":["marcus","george","walt","claire"],"names":{"george":"George","marcus":"Marcus","walt":"Walt","claire":"Claire"},"options":["account","card","loan","savings","bills"],"signin":{"enabled":true,"seconds":2.4}};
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

  /* the bank being shown, and the banker at its counter */
  const siteId = CFG.sites[Q.get('site')] ? Q.get('site') : Q.has('atm') || Q.has('pin') ? 'maze' : 'fleeca';
  let rail = Q.has('rail');
  let mode = Q.has('light') ? 'light' : 'dark', lang = CFG.bankers[Q.get('lang')] ? Q.get('lang') : 'en';
  const say = (v) => (v && !Array.isArray(v) && typeof v === 'object') ? (v[lang] || v.en) : v;
  function site() {
    const s = CFG.sites[siteId];
    return { id: siteId, style: s.style, name: s.name, domain: s.domain, accent: s.accent, accentLight: s.accentLight, accentDark: s.accentDark,
      logo: Q.get('logo') || null, rail, tagline: say(s.tagline), points: say(s.points), mode,
      signin: Q.has('nosignin') ? null : { seconds: CFG.signin.seconds, text: CFG.bankers[lang].signin } };
  }
  function banker() {
    const v = CFG.sites[siteId].voice;
    return { name: CFG.names[v], voice: v, lang, volume: 0.8, subtitles: true,
      langs: Object.keys(CFG.bankers).sort().map(id => ({ id, name: CFG.bankers[id].name, lines: CFG.bankers[id].lines, menu: CFG.bankers[id].menu })) };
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
        serverName: CFG.serverName, site: site(), ui: Object.assign({}, CFG.ui, { logo: '', mark: '' }), intro: Object.assign({}, CFG.intro, { enabled: Q.has('intro') }),
        features: { cards: true, savings: true, loans: true, bills: true, market: true, overdraft: true, statements: true, business: true, tiers: true },
        pocketCap: 20000, digitalAt: 1000, currency: CFG.currency, currencyRight: false, paper: true, statementFee: 25, expressThreshold: 500,
        numberChangeCost: 2500, payrollMode: 'bank', hours: null, transferFee: 0, maxSharedMembers: 8, sharedCost: 5000,
        cardPrice: CFG.cardPrice, cardLimits: CFG.cardLimits, cardSkins: CFG.cardSkins, maxCards: CFG.maxCards, loanTiers: CFG.loanTiers,
        savingsRate: CFG.savingsRate,
        intervals: [{ id: 'hourly', label: 'Every hour', minutes: 60 }, { id: 'daily', label: 'Every 24 hours', minutes: 1440 }, { id: 'weekly', label: 'Every 7 days', minutes: 10080 }],
        statementPeriods: [{ id: 'day', label: 'Last 24 hours' }, { id: 'week', label: 'Last 7 days' }, { id: 'month', label: 'Last 30 days' }, { id: 'all', label: 'Everything' }],
        atmMax: 5000, jointCardLimit: 2500, cardTypes, creditCards: { minPaymentPct: 0.1, dueMinutes: 4320, lateFee: 150 }, version: '1.4.0'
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
    branches: () => ({ ok: true, data: { rows: banks.map((b, i) => Object.assign({ i: i + 1 }, b)), edited: false, voices: CFG.voices,
      sites: Object.keys(CFG.sites).map(id => ({ id, name: CFG.sites[id].name })),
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
    if (name === 'prefs') { if (body.mode) mode = body.mode; if ('rail' in body) rail = body.rail; if (body.lang) lang = body.lang; return json({ ok: true }); }
    if (name === 'talkPick') { setTimeout(() => openBank(TALK_PAGE[body.id]), 250); return json({ ok: true }); }
    if (name === 'talkLeave') { setTimeout(() => { closed = true; }, 60); return json({ ok: true }); }
    if (name === 'pinResult') { setTimeout(openBank, 200); return json({ ok: true }); }
    if (name === 'close' || name === 'mgrClose') { setTimeout(() => { closed = true; }, 60); if (name === 'close' && Q.has('talk')) post({ action: 'say', line: 'bye', banker: banker() }); return json({ ok: true }); }
    return json({ ok: true });
  };

  /* ── opening it ─────────────────────────────────────────── */
  let closed = false;
  function openBank(page) {
    post({ action: 'open', data: payload(), page: (typeof page === 'string' && page) || Q.get('page') || null });
  }
  function openTalk() {
    const h = new Date().getHours();
    post({ action: 'talk', site: site(), banker: banker(), options: CFG.options,
      greet: [h >= 5 && h < 12 ? 'greet_morning' : h >= 12 && h < 18 ? 'greet_afternoon' : 'greet_evening', 'welcome_' + siteId] });
  }
  const TALK_PAGE = { account: 'dashboard', card: 'cards', loan: 'loans', savings: 'savings', bills: 'bills' };
  function openManager() {
    post({ action: 'manager', data: { me: 'NayZeee', currency: CFG.currency, ui: CFG.ui, version: '1.4.0', framework: 'qbox', inventory: 'ox_inventory' }, page: Q.get('page') || 'overview' });
  }
  function start() {
    closed = false;
    if (Q.has('manager')) openManager();
    else if (Q.has('pin')) post({ action: 'pinpad', data: { card: { id: 1, number: '4921773011864410' }, serverName: CFG.serverName, ui: CFG.ui, site: site() } });
    else if (Q.has('talk')) openTalk();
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
