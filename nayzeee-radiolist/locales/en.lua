Locales = Locales or {}

Locales.en = {
    -- notifications
    name_set = 'Your radio name is now %s',
    name_reset = 'Your radio name was reset',
    name_short = 'That name is too short (min %d)',
    name_long = 'That name is too long (max %d)',
    name_blocked = 'You cannot use that name',
    name_disabled = 'Custom radio names are turned off',
    name_on_duty = 'You use your callsign on the radio while on duty',
    cooldown = 'Slow down, try again in %ds',

    cs_set = 'Your callsign is now %s',
    cs_reset = 'Your callsign was cleared',
    cs_denied = 'Your job does not use callsigns',
    cs_long = 'Callsign too long (max %d)',

    chan_need = 'You need to be on a radio channel',
    chan_locked = 'This channel name is locked',
    chan_disabled = 'Renaming channels is turned off',
    chan_set = '%s renamed the channel to %s',
    chan_reset = 'Channel name reset',
    chan_long = 'Channel name too long (max %d)',

    restricted = 'You are not allowed on %s',
    kicked = 'An admin removed you from the radio',
    moved = 'An admin moved you to %s',
    no_perm = 'You do not have permission',

    -- chat suggestions
    s_settings = 'Radio list settings (or: hide / show / toggle)',
    s_name = 'Set your name on the radio list (empty resets it)',
    s_name_arg = 'name',
    s_cs = 'Set your callsign (empty clears it)',
    s_cs_arg = 'callsign',
    s_chan = 'Rename the radio channel you are on (empty resets it)',
    s_chan_arg = 'name',
    s_admin = 'Monitor every radio channel',
    key_peek = 'Radio list: hold hide / tap expand',
}
