Utils = {}

function Utils.trim(value)
    return (tostring(value):gsub('^%s+', ''):gsub('%s+$', ''))
end

--- Whole number inside [min, max] or nil. Rejects NaN, infinity, fractions and strings that are not numbers.
function Utils.toInt(value, min, max)
    local number = tonumber(value)
    if not number or number ~= number or number == math.huge or number == -math.huge then return nil end
    if number % 1 ~= 0 then return nil end
    number = math.tointeger(number)
    if not number then return nil end
    if min and number < min then return nil end
    if max and number > max then return nil end
    return number
end

--- Trimmed single-line string within a length limit, or nil when empty or not text.
function Utils.toText(value, maxLength)
    if type(value) ~= 'string' then return nil end
    local text = Utils.trim(value:gsub('[%c]', ' '))
    if text == '' then return nil end
    if #text <= maxLength then return text end
    local cut = maxLength
    -- step back so a multi-byte character is never split
    while cut > 0 and (text:byte(cut + 1) or 0) >= 0x80 and (text:byte(cut + 1) or 0) < 0xC0 do cut = cut - 1 end
    return text:sub(1, cut)
end

function Utils.toBool(value)
    return value == true or value == 1
end

function Utils.toCoord(value)
    local number = tonumber(value)
    if not number or number ~= number or math.abs(number) > 20000 then return nil end
    return math.floor(number * 1000 + 0.5) / 1000
end

function Utils.isJobName(value)
    return type(value) == 'string' and #value >= 2 and #value <= 40 and value:match('^[a-z0-9_%-]+$') ~= nil
end

function Utils.slug(value)
    local slug = tostring(value):lower():gsub('[^a-z0-9]+', '_'):gsub('^_+', ''):gsub('_+$', '')
    if slug == '' then return 'grade' end
    return slug:sub(1, 40)
end

function Utils.distance(a, b)
    local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

function Utils.money(amount)
    local sign = amount < 0 and '-' or ''
    local digits = ('%d'):format(math.abs(amount))
    local grouped = digits:reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', '')
    return sign .. Config.currency .. grouped
end

function Utils.decode(value, fallback)
    if type(value) == 'table' then return value end
    if type(value) ~= 'string' or value == '' then return fallback end
    local ok, result = pcall(json.decode, value)
    if not ok or type(result) ~= 'table' then return fallback end
    return result
end

function Utils.debug(message, ...)
    if not Config.debug then return end
    print(('[bossmenu] ' .. message):format(...))
end
