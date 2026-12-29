-- Trading account sign-up and sign-in. Nothing on the terminal works until the
-- player has created an account and entered its PIN; only a hash of the PIN is stored.

Accounts = { signedIn = {}, names = {} }   -- names: owner -> username, for the logs

local RULES = Config.Account
local attempts = {}      -- owner -> { count, lockedUntil }
local reserved = {}      -- lower-case usernames being registered right now

local function cleanName(value)
    local name = Security.cleanText(value, RULES.nameMax)
    if not name or #name < RULES.nameMin or not name:match('^[%w_%.%-]+$') then return nil end
    return name
end

local function validPin(pin) return type(pin) == 'string' and #pin >= RULES.pinMin and #pin <= RULES.pinMax and pin:match('^%d+$') ~= nil end
local function pinRule() return ('Use a PIN of %d to %d digits'):format(RULES.pinMin, RULES.pinMax) end

function Accounts.isSignedIn(src) return Accounts.signedIn[src] == true end
function Accounts.signOut(src) Accounts.signedIn[src] = nil end

-- Creates the profile row. Returns an error message when something is not allowed.
function Accounts.register(src, owner, d, watchlists)
    local name = cleanName(d.name)
    if not name then return ('Use %d to %d letters, numbers, dots, dashes or underscores'):format(RULES.nameMin, RULES.nameMax) end
    if not validPin(d.pin) then return pinRule() end
    if d.terms ~= true then return 'Accept the risk notice first' end
    local key = name:lower()
    if reserved[key] then return 'That username is taken' end
    reserved[key] = true
    local taken = Database.nameTaken(name)
    if not taken then Database.createProfile(owner, name, GetPasswordHash(d.pin), watchlists) end
    reserved[key] = nil
    if taken then return 'That username is taken' end
    Accounts.signedIn[src] = true
end

local function checkPin(owner, profile, pin)
    local now, tries = os.time(), attempts[owner] or { count = 0, lockedUntil = 0 }
    attempts[owner] = tries
    if tries.lockedUntil > now then return ('Too many attempts. Try again in %d seconds'):format(tries.lockedUntil - now) end
    if type(pin) == 'string' and #pin <= RULES.pinMax and VerifyPasswordHash(pin, profile.pinHash) then
        attempts[owner] = nil
        return nil
    end
    tries.count = tries.count + 1
    if tries.count >= RULES.maxAttempts then
        tries.count, tries.lockedUntil = 0, now + RULES.lockSeconds
        Logs.send('alerts', { title = 'Sign-in locked', color = 'warn', owner = owner, text = ('%d wrong PINs in a row.'):format(RULES.maxAttempts) })
        return ('Too many attempts. Try again in %d seconds'):format(RULES.lockSeconds)
    end
    return ('Wrong PIN. %d attempts left'):format(RULES.maxAttempts - tries.count)
end

local function setPin(owner, profile, pin)
    if not validPin(pin) then return pinRule() end
    profile.pinHash = GetPasswordHash(pin)
    Database.savePin(owner, profile.pinHash)
end

-- Profiles without a PIN (made before PINs existed, or reset by an admin) choose one here.
function Accounts.signIn(src, owner, profile, pin)
    local problem
    if profile.pinHash then problem = checkPin(owner, profile, pin) else problem = setPin(owner, profile, pin) end
    if problem then return problem end
    Accounts.signedIn[src] = true
end

function Accounts.changePin(owner, profile, old, new)
    local problem = checkPin(owner, profile, old) or setPin(owner, profile, new)
    if not problem then Logs.send('accounts', { title = 'PIN changed', owner = owner }) end
    return problem
end

function Accounts.resetPin(src, owner, profile)
    profile.pinHash, attempts[owner] = nil, nil
    Accounts.signOut(src)
    Database.clearPin(owner)
end
