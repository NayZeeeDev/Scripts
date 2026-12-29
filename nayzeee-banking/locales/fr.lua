Locales = Locales or {}

Locales['fr'] = {
    -- interface
    dashboard        = 'Aperçu',
    transactions     = 'Opérations',
    shared           = 'Comptes partagés',
    society          = 'Société',
    savings          = 'Épargne',
    loans            = 'Prêts',
    bills            = 'Factures',
    scheduled        = 'Programmés',
    settings         = 'Paramètres',

    deposit          = 'Déposer',
    withdraw         = 'Retirer',
    transfer         = 'Virement',
    close            = 'Fermer',

    -- notifications
    bank_title       = 'Banque',
    card_title       = 'Carte',
    atm_title        = 'Distributeur',

    no_card          = 'Il vous faut une carte bancaire active. Commandez-en une en agence.',
    pin_prompt       = 'Entrez votre code à 4 chiffres',
    pin_wrong        = 'Code erroné. Encore %s essais.',
    pin_blocked      = 'Trop de codes erronés. La carte est bloquée.',

    deposited        = '%s déposés.',
    withdrew         = '%s retirés.',
    sent             = '%s envoyés à %s.',
    received         = '%s de %s',

    not_enough_cash  = 'Vous n\'avez pas autant de liquide sur vous.',
    not_enough_funds = 'Le solde du compte est insuffisant.',
    frozen           = 'Ce compte est gelé.',
    no_rights        = 'Vous n\'avez pas les droits pour cela ici.',

    loan_approved    = '%s accordé. %s sont sur votre compte.',
    loan_cleared     = 'Le solde est réglé et votre cote de crédit s\'améliore.',
    loan_missed      = 'Échéance %s sur %s manquée. Votre cote de crédit baisse.',
    loan_defaulted   = 'Votre prêt est en défaut et une pénalité a été ajoutée.',

    bill_new         = '%s de %s',
    bill_overdue     = 'Des frais de retard de %s ont été ajoutés à votre facture %s.',
    interest_paid    = '%s ajoutés à votre épargne.',

    -- branches
    banking_title    = 'Banque',
    target_open      = 'Ouvrir la banque',
    target_talk      = 'Parler au conseiller',
    textui_open      = '[%s]  Ouvrir la banque',
    branch_closed    = 'Banque fermée',
    branch_opens     = 'L\'agence ouvre à %02dh00.',
    bank_no_answer   = 'La banque n\'a pas répondu. Réessayez dans un instant ; si cela continue, la console du serveur en donne la raison.',
    blocked_request  = 'Requête bloquée.',
    tellers_cleared  = '%s guichetier%s retiré(s) à moins de 60 m. Redémarrez la ressource pour les faire revenir.',

    -- card items
    card_blank       = 'Cette carte ne porte aucune information.',
    card_default     = 'Carte bancaire',
    card_no_holder   = 'Titulaire inconnu',

    -- phone
    phone_app_description = 'Solde, virements, cartes et factures',

    -- ATM
    atm_cant_now     = 'Vous ne pouvez pas faire cela maintenant.',
    atm_in_vehicle   = 'Sortez d\'abord du véhicule.',
    atm_no_card_on   = 'Vous n\'avez pas de carte bancaire sur vous.',
    atm_no_answer    = 'La machine n\'a pas répondu.',
    atm_moved        = 'Vous vous êtes éloigné de la machine.',
    atm_bank_silent  = 'La banque n\'a pas répondu.',
    atm_busy         = 'Cette machine est encore occupée. Réessayez dans un instant.',
    atm_which_card   = 'Quelle carte ?',
    atm_use          = 'Utiliser le distributeur',
    atm_card_refused = 'La machine refuse cette carte.',
    paper_blank      = 'Rien n\'est imprimé dessus.',

    -- teller's counter
    teller_collect   = 'Prendre l\'argent',
    teller_textui    = '[E] Prendre l\'argent',
    teller_put_away  = 'Le guichetier a rangé votre argent. Rien n\'a été débité.',
    teller_walked    = 'Vous vous êtes éloigné du guichet. Rien n\'a été débité.',
}
