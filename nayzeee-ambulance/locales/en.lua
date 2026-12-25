-- English. Copy this file, translate the right-hand side and remove the original to change the language.
EMS.AddLocale({
    -- bridge
    ['bridge.target_prompt'] = '[%s] %s',
    ['bridge.target_more']   = ' +%s more',
    ['bridge.target_menu']   = 'Interact',

    -- body regions and injuries
    ['region.head'] = 'Head', ['region.neck'] = 'Neck', ['region.chest'] = 'Chest', ['region.abdomen'] = 'Abdomen',
    ['region.l_arm'] = 'Left arm', ['region.r_arm'] = 'Right arm', ['region.l_leg'] = 'Left leg', ['region.r_leg'] = 'Right leg',
    ['injury.laceration'] = 'Laceration', ['injury.gunshot'] = 'Gunshot wound', ['injury.shrapnel'] = 'Shrapnel wound',
    ['injury.burn'] = 'Burn', ['injury.fracture'] = 'Suspected fracture', ['injury.internal'] = 'Internal bleeding',
    ['injury.contusion'] = 'Contusion',
    ['severity.1'] = 'Minor', ['severity.2'] = 'Moderate', ['severity.3'] = 'Serious', ['severity.4'] = 'Critical',

    -- treatments
    ['treat.bleed'] = 'Stop the bleeding', ['treat.bind'] = 'Apply an abdominal binder', ['treat.ice'] = 'Cool the bruise',
    ['treat.splint'] = 'Splint the limb', ['treat.cast'] = 'Apply a cast', ['treat.suture'] = 'Close the wound',
    ['treat.burn'] = 'Burn care', ['treat.extract'] = 'Remove the fragment', ['treat.xray'] = 'Take an X-ray', ['treat.carm'] = 'Seal the vessel',
    ['treat.done'] = '%s: done (%s%%)', ['treat.done_pay'] = '%s: done (%s%%) · $%s',
    ['treat.paused'] = 'Progress kept. Use the same option again to carry on.',

    -- refusals
    ['err.request'] = 'That did not work.', ['err.you_are_down'] = 'You cannot do that right now.',
    ['err.not_allowed'] = 'Your rank does not allow this.', ['err.dead'] = 'It is too late for this patient.',
    ['err.arrest'] = 'No pulse. Start CPR first.', ['err.not_needed'] = 'That is not needed here.',
    ['err.too_far'] = 'You are too far away.', ['err.where_exam'] = 'Lay the patient on an exam bed or in the ambulance bay first.',
    ['err.where_xray'] = 'Lay the patient on the X-ray table first.', ['err.where_procedure'] = 'Lay the patient on the procedure table first.',
    ['err.missing_item'] = 'You need: %s', ['err.busy'] = 'Somebody is already treating this patient.',
    ['err.session'] = 'The treatment was stopped.', ['err.too_fast'] = 'That was too fast to be done properly.',
    ['err.items_gone'] = 'The supplies are gone.', ['err.failed'] = 'That did not hold. Try again.',

    -- bottom dock
    ['dock.finish_move'] = 'Finish this move first, then step away.',
    ['dock.step_away'] = 'Step away', ['dock.hold_stop'] = 'Hold to stop', ['dock.cancel'] = 'Cancel',
})
