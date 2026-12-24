# EMS calls from nayzeee-ambulance

Every /911, NPC call and downed player in nayzeee-ambulance can also show up on the MDT dispatch board. Three small edits, all in its open files.

**1.** `nayzeee-ambulance/bridge/shared.lua`, in `Bridge.Priority`, put the MDT first:

```lua
dispatch = {
    'nayzeee-mdt', 'lb-tablet', 'cd_dispatch', -- keep the rest
```

and in `Bridge.Resources`, inside `dispatch = {`:

```lua
['nayzeee-mdt'] = 'nayzeee-mdt',
```

**2.** `nayzeee-ambulance/bridge/server/dispatch.lua`, under `Bridge.DispatchAdapters = D`:

```lua
D['nayzeee-mdt'] = {
    server = function(call)
        exports['nayzeee-mdt']:CreateCall({
            service = 'ems', code = call.code, priority = call.priority, title = call.title,
            message = call.message, coords = call.coords, street = call.street, caller = call.caller
        })
        return true
    end,
}
```

**3.** `nayzeee-ambulance/config/modules/bridge.lua`:

```lua
externalDispatch = true,
```

What syncs: new calls. Responding or closing on one side does not change the other side.

Read by the MDT without any edit: insurance plans (Coverage, pharmacy discount), the treatment log (Clinical timeline) and waiting tickets. For tickets, set `ambulanceId` in `config/ems.lua` to the hospital id from `/nzadmin`.
