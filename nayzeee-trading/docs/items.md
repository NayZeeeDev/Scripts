# Item definitions

**ox_inventory** — `data/items.lua`
```lua
['trading_laptop'] = { label = 'Trading Laptop', weight = 2000, stack = false, close = true, client = { export = 'nayzeee-trading.useLaptop' } },
['trading_tablet'] = { label = 'Trading Tablet', weight = 800, stack = false, close = true, client = { export = 'nayzeee-trading.useTablet' } },
```
If you rename the resource folder, change the export names to match.

**qb-core / qb-inventory** — `qb-core/shared/items.lua`
```lua
trading_laptop = { name = 'trading_laptop', label = 'Trading Laptop', weight = 2000, type = 'item', image = 'trading_laptop.png', unique = true, useable = true, shouldClose = true, description = 'Place it on a desk and trade' },
trading_tablet = { name = 'trading_tablet', label = 'Trading Tablet', weight = 800, type = 'item', image = 'trading_tablet.png', unique = true, useable = true, shouldClose = true, description = 'Trade from anywhere' },
```

**ESX (without ox_inventory)**
```sql
INSERT INTO items (name, label, weight) VALUES ('trading_laptop', 'Trading Laptop', 2), ('trading_tablet', 'Trading Tablet', 1);
```
