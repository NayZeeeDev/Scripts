-- nayzeee-police link (client). While an officer is on duty there, that script shows the alert card and the map blips.
function Linked() return LocalPlayer.state.nzpDuty and Started('nayzeee-police') or false end

exports('LinkFeatures', function() return { sirens = Config.Sirens == true, alpr = Config.ALPR.enabled == true, service = MDT.service } end)
exports('LinkOpen', function() if not MDT.open then Open('tablet') end end)
exports('LinkAlpr', function() return ALPRToggle() end)
