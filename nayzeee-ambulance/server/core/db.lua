--[[ Database: creates the tables from sql/install.sql on start; EMS.DB.Ready() waits for them. ]]

EMS.DB = { ready = false }

function EMS.DB.Ready()
    while not EMS.DB.ready do Wait(50) end
end

MySQL.ready(function()
    local sql = LoadResourceFile(EMS.Resource, 'sql/install.sql') or ''
    sql = sql:gsub('%-%-[^\n]*', '')
    for statement in sql:gmatch('[^;]+') do
        if statement:find('%S') then
            local ok, err = pcall(MySQL.query.await, statement)
            if not ok then print('^1[ems]^7 could not create a table, run sql/install.sql by hand: ' .. tostring(err)) end
        end
    end
    EMS.DB.ready = true
    EMS.Bus.Emit('db:ready')
end)
