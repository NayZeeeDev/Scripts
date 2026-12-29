fx_version 'cerulean'
game 'gta5'

name 'nayzeee-salon-map'
author 'NayZeeeDev'
description 'Interior, shopfront and props for nayzeee-salon'
version '3.0.0'

-- Kept apart from nayzeee-salon on purpose: unloading an interior while someone is
-- standing in it can crash their game. nayzeee-salon can be restarted at any time.
-- Never restart this one with players online.
this_is_a_map 'yes'

files { 'stream/*.ytyp' }
data_file 'DLC_ITYP_REQUEST' 'stream/*.ytyp'
