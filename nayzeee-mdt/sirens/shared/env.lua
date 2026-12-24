-- The siren controller keeps all its names (Config, Lights, Keys ...) in this table, so they can never mix with the MDT's.
Sirens = setmetatable({ ON = Config.Sirens ~= false }, { __index = _G })
