-- ═══════════════════════════════════════════════════════════
--  WHAT THE BANKERS SAY
--
--  One block per language. Each line in `lines` is shown as a
--  subtitle and spoken from
--
--      web/sounds/voice/<language>/<voice>/<line>.ogg
--
--  Change a subtitle here and the recording still says the old
--  words, so replace the .ogg too (or delete it: a line with no
--  recording is shown as a subtitle on its own).
--
--  Adding a language: copy a block, translate it, and name it in
--  Config.Banker.language. Record it, or leave it subtitles only.
-- ═══════════════════════════════════════════════════════════
Bankers = {}

Bankers.en = {
    name = 'English',

    lines = {
        greet_morning    = 'Good morning.',
        greet_afternoon  = 'Good afternoon.',
        greet_evening    = 'Good evening.',
        greet_back       = 'Back already? What else can I do for you?',

        -- after the greeting: welcome_<site> when there is one, or plain welcome
        welcome          = 'Welcome in. What can I do for you?',
        welcome_fleeca   = 'Welcome to Fleeca. What can I do for you?',
        welcome_pacific  = 'Welcome to Pacific Standard. How may I help you today?',
        welcome_blaine   = 'Welcome to Blaine County Savings. What can I do for you?',
        welcome_union    = 'Welcome to Union Depository. How may I help you?',
        welcome_maze     = 'Welcome to Maze Bank. How can I help?',
        welcome_lombank  = 'Welcome to Lombank. What can I do for you?',

        account          = 'Alright, let me pull up your account.',
        card             = 'A card, of course. Let me bring up your wallet.',
        loan             = 'A loan? Let\'s see what we can offer you.',
        savings          = 'Smart thinking. I\'ll open your savings.',
        bills            = 'Let\'s get those bills out of the way.',

        cash_in          = 'Let me count that for you.',
        cash_out         = 'One moment, I\'ll get your cash.',
        bye              = 'Thank you. Have a good day.',
        nevermind        = 'No problem. Come back any time.',
        closed           = 'Sorry, we\'re closed. Please come back later.',
    },

    -- the choices beside the banker
    menu = {
        role     = 'Banker',
        account  = 'My account',
        card     = 'A card',
        loan     = 'A loan',
        savings  = 'My savings',
        bills    = 'Pay a bill',
        leave    = 'Nothing, thanks',
        account_sub = 'Balance, deposits and transfers',
        card_sub    = 'Order, freeze or pay a card',
        loan_sub    = 'Borrow, or pay one back',
        savings_sub = 'Put money out of reach',
        bills_sub   = 'See what you owe',
        leave_sub   = 'Step away from the counter',
    },

    -- the sign-in page
    signin = {
        title    = 'Sign in to your account',
        sub      = 'Online banking',
        id       = 'Customer ID',
        password = 'Password',
        button   = 'Sign in',
        busy     = 'Signing in',
        skip     = 'Click or press any key to skip',
    },
}

Bankers.fr = {
    name = 'Français',

    lines = {
        greet_morning    = 'Bonjour.',
        greet_afternoon  = 'Bon après-midi.',
        greet_evening    = 'Bonsoir.',
        greet_back       = 'Déjà de retour ? Que puis-je faire d\'autre pour vous ?',

        welcome          = 'Bienvenue. Que puis-je faire pour vous ?',
        welcome_fleeca   = 'Bienvenue chez Fleeca. Que puis-je faire pour vous ?',
        welcome_pacific  = 'Bienvenue à la Pacific Standard. Comment puis-je vous aider ?',
        welcome_blaine   = 'Bienvenue à la banque de Blaine County. Que puis-je faire pour vous ?',
        welcome_union    = 'Bienvenue chez Union Depository. Comment puis-je vous aider ?',
        welcome_maze     = 'Bienvenue chez Maze Bank. Comment puis-je vous aider ?',
        welcome_lombank  = 'Bienvenue chez Lombank. Que puis-je faire pour vous ?',

        account          = 'Très bien, voici votre compte.',
        card             = 'Une carte, bien sûr. Je vous montre vos cartes.',
        loan             = 'Un prêt ? Voyons ce que nous pouvons vous proposer.',
        savings          = 'Excellente idée. Voici votre épargne.',
        bills            = 'Très bien, réglons ces factures.',

        cash_in          = 'Je vais compter les billets.',
        cash_out         = 'Un instant, je prépare votre argent.',
        bye              = 'Merci, et bonne journée.',
        nevermind        = 'Pas de problème. Revenez quand vous voulez.',
        closed           = 'Désolé, la banque est fermée. Revenez plus tard.',
    },

    menu = {
        role     = 'Conseiller',
        account  = 'Mon compte',
        card     = 'Une carte',
        loan     = 'Un prêt',
        savings  = 'Mon épargne',
        bills    = 'Payer une facture',
        leave    = 'Rien, merci',
        account_sub = 'Solde, dépôts et virements',
        card_sub    = 'Commander, bloquer ou payer',
        loan_sub    = 'Emprunter ou rembourser',
        savings_sub = 'Mettre de l\'argent de côté',
        bills_sub   = 'Voir ce que vous devez',
        leave_sub   = 'Quitter le guichet',
    },

    signin = {
        title    = 'Connexion à votre compte',
        sub      = 'Banque en ligne',
        id       = 'Identifiant client',
        password = 'Mot de passe',
        button   = 'Se connecter',
        busy     = 'Connexion en cours',
        skip     = 'Cliquez ou appuyez sur une touche pour passer',
    },
}
