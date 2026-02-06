Config = {}

-- How the Studio Assistant shop opens.
-- 'inventory' = opens via qb-inventory shop UI (TriggerServerEvent('qb-inventory:server:openShop', ...))
-- 'menu'      = opens an ox_lib context menu and purchases server-side
-- NOTE: If you have issues with shop UI not opening, set this to 'menu'.
Config.AssistantShopOpenMode = 'menu'

Config.CDBurnCost = 500
Config.MinCDsPerBurn = 10
Config.MaxCDsPerBurn = 100
Config.BlankCDItem = 'blank_cd'
-- Street sale pricing (per CD). Tune alongside burn cost + blank CD price to control grind.
-- With defaults (burn cost 500 + blank_cd price 5), a 10-CD batch costs ~550 ($55/CD).
Config.CDSellPriceMin = 60
Config.CDSellPriceMax = 95

-- How many CDs can be sold in a single buyer interaction / sell action.
Config.CDSellQtyMin = 1
Config.CDSellQtyMax = 4

-- Ped models used for the /sellcd street buyers.
-- Add/remove models here to control the "vibe" of buyers (female, urban, etc).
Config.BuyerPeds = {
    models = {
        -- male
        'a_m_m_afriamer_01',
        'a_m_m_beach_01',
        'a_m_m_eastsa_01',
        'a_m_m_eastsa_02',
        'a_m_m_soucent_01',
        'a_m_m_soucent_02',
        'a_m_m_skater_01',
        'a_m_y_downtown_01',
        'a_m_y_hipster_01',
        'a_m_y_soucent_01',
        'a_m_y_soucent_02',

        -- female
        'a_f_m_beach_01',
        'a_f_m_eastsa_01',
        'a_f_m_eastsa_02',
        'a_f_m_soucentmc_01',
        'a_f_y_hipster_01',
        'a_f_y_soucent_01',
        'a_f_y_soucent_02',
    }
}

-- How CD street sales pay the seller.
-- mode:
--   'cash' = Player gets money directly
--   'item' = Player gets an inventory item with metadata worth
Config.CDSalesPayout = {
    -- 'cash' = uses QB money API (Player.Functions.AddMoney('cash', ...)).
    --          If your qb-core is set up for "cash as an item" (like qb-core-money-item),
    --          this will show up as the inventory 'cash' item automatically.
    -- 'item' = adds an inventory item with metadata (e.g. moneybag)
    mode = 'cash',
    item = 'moneybag', -- only used when mode='item'
    metaKey = 'worth', -- metadata key that stores the payout value
    fallbackToCash = true, -- if inventory add fails (full), pay cash instead
    redeemAccount = 'bank', -- 'cash' or 'bank' when opening the payout item
}

-- Buyer negotiation (primarily used for in-car street sales).
-- When it triggers, buyer may ask for a discount; player can accept discount (C) or sell at normal (E).
Config.CDNegotiation = {
    enabled = true,
    chance = 0.55, -- 55% chance a buyer tries to negotiate
    discountMultiplierMin = 0.75, -- buyer offers 75% of normal price
    discountMultiplierMax = 0.90, -- buyer offers 90% of normal price
}

-- CD sale royalty split when someone other than the artist sells the CD.
-- Seller gets a fraction immediately; the rest is credited to the artist's Box Office balance.
-- NOTE: This applies to the street selling loop (stoney-studio:sellCDs).
Config.CDRoyalties = {
    enabled = true,
    sellerPercent = 0.40, -- 40% to the seller
    artistPercent = 0.60, -- 60% credited to artist at Box Office
}

-- Where royalties are paid out when claimed.
Config.RoyaltiesPayoutAccount = 'cash' -- 'cash' or 'bank'
Config.LaptopItem = 'studio_laptop'

-- Street buyers can sometimes request a specific song.
-- If you don't have that song, they may refuse to buy.
Config.CustomerRequests = {
    enabled = true,
    -- Chance a buyer will request a specific song at all.
    requestChanceMin = 0.25,
    requestChanceMax = 0.55,
    refuseChanceMin = 0.15,
    refuseChanceMax = 0.35,
    -- Buyers will only request songs that have recorded sales for that artist.
    -- (If none exist, they won't request a title and will just buy a random CD.)
    refuseLines = {
        "Nah, that's not the one I wanted.",
        "You got the wrong song.",
        "I'm looking for a different track.",
        "Come back when you got the right CD.",
        "Not today. I want a specific song.",
    },
}

-- Customer review feed (shows in News app)
Config.CustomerReviews = {
    enabled = true,
    chanceMin = 0.35,
    chanceMax = 0.65,
    maxReturn = 60,
    customerNames = {
        'DJ Rando', 'Lil V', 'Mia', 'Jay', 'Chris', 'Tasha', 'Ben', 'Kiki', 'Nate', 'Ari',
        'Gabe', 'Zo', 'Sam', 'Lex', 'Bree', 'Noah',
    },
    positiveLines = {
        "This track is hard.",
        "Been replaying this all day.",
        "The hook is stuck in my head.",
        "This is a vibe in the whip.",
        "Instant classic.",
        "That chorus hits every time.",
        "Production is clean, vocals are crisp.",
        "Turned this on and the whole car lit up.",
        "I can’t stop running this back.",
        "This is going straight to my playlist.",
        "You can hear the grind in this one.",
        "Top-tier energy, no skips.",
        "Hook + drums = perfect combo.",
        "This one’s gonna blow up.",
    },
    neutralLines = {
        "It's cool, not bad.",
        "Decent track, I can ride to this.",
        "Not my favorite but it's alright.",
        "Solid, could grow on me.",
        "I’ll give it a few more listens.",
        "The vibe is there, needs more punch.",
        "Middle of the pack, still listenable.",
        "Good effort, just not my style.",
        "A little repetitive, but not terrible.",
        "Sounds better on bigger speakers.",
        "Catchy enough for the cruise.",
        "It’s cool, might add it later.",
    },
    negativeLines = {
        "Skip.",
        "Not feeling this one.",
        "The mix sounds off.",
        "Could've been better.",
        "This ain't it.",
        "I expected more from this one.",
        "The hook didn’t land for me.",
        "Needs a cleaner mix.",
        "Not my vibe at all.",
        "The beat carries but the rest doesn’t.",
        "Feels unfinished.",
        "Won’t be replaying this.",
    },
}

-- Delay between pulling out the tablet prop and opening the NUI.
-- This lets the animation/prop show before the UI appears.
Config.TabletOpenDelayMs = 800
Config.SalesNotifications = {
    { threshold = 65,  message = "A few people are starting to notice your sound." },
    { threshold = 80,  message = "Word is spreading on the block." },
    { threshold = 95,  message = "Your CDs are moving faster than before." },

    { threshold = 115, message = "Your single is getting popular!" },
    { threshold = 130, message = "Los Santos is loving your new heat!" },

    { threshold = 155, message = "Your track is climbing the charts!" },
    { threshold = 180, message = "You're becoming a regular name in the city." },
    { threshold = 205, message = "You're going citywide!" },

    { threshold = 230, message = "People recognize you before you speak." },
    { threshold = 255, message = "Your grind is paying off — this is more than buzz." },

    { threshold = 305, message = "You are a Los Santos legend!" },
    { threshold = 355, message = "Your music is certified street classic status." },
    { threshold = 455, message = "You've cemented your name in Los Santos history." },
    { threshold = 555, message = "All-time great — they’ll be talking about you forever." }
}

-- Career tiers ("levels") based on TOTAL CDs sold across all your songs.
-- These are not QB jobs; they're an artist progression system local to stoney-studio.
-- Tuning: set how many TOTAL sales you consider a "week" of progress.
-- If you want a slower grind, increase this number.
Config.SalesPerTierWeek = 500

Config.CareerTiers = {
    { key = 'underground', label = 'Underground Artist', minTotalSales = 0 },
    { key = 'bandlab', label = 'BandLab Artist', minTotalSales = 1 * Config.SalesPerTierWeek },
    { key = 'soundcloud', label = 'SoundCloud Artist', minTotalSales = 2 * Config.SalesPerTierWeek },
    { key = 'youtube_music', label = 'YouTube Music Artist', minTotalSales = 3 * Config.SalesPerTierWeek },
    { key = 'tiktok', label = 'TikTok Artist', minTotalSales = 4 * Config.SalesPerTierWeek },
    { key = 'mainstream', label = 'Mainstream Radio', minTotalSales = 5 * Config.SalesPerTierWeek },
    { key = 'superstar', label = 'Superstar', minTotalSales = 6 * Config.SalesPerTierWeek },
    { key = 'legend', label = 'Legend', minTotalSales = 7 * Config.SalesPerTierWeek },
}

-- Milestone notifications are triggered when you cross thresholds.
-- Message can vary by tier; if a tier is missing, falls back to a generic message.
Config.CareerMilestones = {
    50, 100, 150, 200, 250, 300, 400,
    500, 750, 1000, 1250, 1500, 1750, 2000,
    2250, 2500, 2750, 3000, 3250, 3500,
}

Config.CareerMilestoneMessages = {
    underground = {
        title = 'The streets are listening',
        message = function(total, songTitle)
            return ('Underground buzz building (%s total sold).'):format(total)
        end,
    },
    bandlab = {
        title = 'Studio grind',
        message = function(total, songTitle)
            return ('BandLab sessions paying off — %s total sold.'):format(total)
        end,
    },
    soundcloud = {
        title = 'SoundCloud motion',
        message = function(total, songTitle)
            return ('Your SoundCloud plays are climbing (%s total sold).'):format(total)
        end,
    },
    youtube_music = {
        title = 'YouTube is pushing it',
        message = function(total, songTitle)
            return ('Your track is racking up likes/views (%s total sold).'):format(total)
        end,
    },
    tiktok = {
        title = 'TikTok trend',
        message = function(total, songTitle)
            return ('Your sound is getting used in clips (%s total sold).'):format(total)
        end,
    },
    mainstream = {
        title = 'Radio rotation',
        message = function(total, songTitle)
            return ('You just hit mainstream rotation (%s total sold).'):format(total)
        end,
    },
    superstar = {
        title = 'Superstar numbers',
        message = function(total, songTitle)
            return ('Superstar run — the city can’t ignore you (%s total sold).'):format(total)
        end,
    },
    legend = {
        title = 'Legacy status',
        message = function(total, songTitle)
            return ('Legend status unlocked (%s total sold).'):format(total)
        end,
    },
    generic = {
        title = 'Milestone',
        message = function(total, songTitle)
            return ('You hit %s total sales!'):format(total)
        end,
    },
}

-- Static CD buyer ped(s) (disabled). CD sales should be handled via the /sellcd street selling flow.
-- If you ever want to re-enable a static buyer, add entries here.
Config.NPCs = {}

-- Pickup point (Box Office): players must be near this ped to claim awards.
-- Set coords to your Vinewood box office window when you have them.
Config.PlaqueNPC = {
    enabled = true,
    model = 'a_m_m_business_01',
    coords = vector4(-488.218079, 41.301147, 46.303848, 165.422745),
    targetDistance = 2.0,
    claimDistance = 3.0,
}

-- Optional: multiple Box Office pickup points (supports multiple studios)
Config.PlaqueNPCs = {
    Config.PlaqueNPC,
    {
        enabled = true,
        model = 'a_m_m_business_01',
        coords = vector4(-1004.816895, -270.226044, 39.039570, 26.402033),
        targetDistance = 2.0,
        claimDistance = 3.0,
    },
}

-- Studio blip location (set to the studio area; blip color is controlled client-side)
Config.Studios = {
    {
        coords = vector3(-488.218079, 41.301147, 46.303848),
        heading = 165.422745,
        blip = true,
        name = 'Davis Records',
        color = 2,
    },
    {
        coords = vector3(-1006.727905, -289.200714, 44.797356),
        heading = 79.598763,
        blip = true,
        name = 'Rockford Studios',
        color = 3,
    },
}

-- Assistant NPC (sells studio sessions + snacks/blunts)
Config.AssistantNPC = {
    enabled = true,
    model = 'a_f_y_business_02',
    coords = vector4(-484.489777, 40.964142, 46.303848, 175.949188),
    targetDistance = 2.0,
}

-- Optional: multiple assistants (supports multiple studios)
Config.AssistantNPCs = {
    Config.AssistantNPC,
    {
        enabled = true,
        model = 'a_f_y_business_02',
        coords = vector4(-1007.863892, -272.828156, 39.039627, 30.507553),
        targetDistance = 2.0,
    },
}

-- In-studio DAW / burn station for players without the laptop
Config.DawStation = {
    enabled = true,
    coords = vector4(-462.111359, 56.099514, 46.703884, 273.904297),
    targetDistance = 2.0,
    -- When true, burns initiated at the station are free (server validates proximity)
    freeBurn = true,
    validateDistance = 3.0,
}

-- Optional: multiple DAW stations (supports multiple studios)
Config.DawStations = {
    Config.DawStation,
    {
        enabled = true,
        coords = vector4(-1012.843262, -285.427521, 44.835457, 208.860260),
        targetDistance = 2.0,
        freeBurn = true,
        validateDistance = 3.0,
    },
}

-- Simple roleplay interaction points
Config.RoleplaySpots = {
    enabled = true,
    mic = vector4(-445.477722, 51.651722, 46.703892, 118.356834),
    producer = vector4(-463.546600, 53.474693, 46.703884, 147.269684),
    targetDistance = 2.0,
}

-- Optional: multiple roleplay spot sets (supports multiple studios)
Config.RoleplaySpotsList = {
    Config.RoleplaySpots,
    {
        enabled = true,
        mic = vector4(-1006.727905, -289.200714, 44.797356, 79.598763),
        producer = vector4(-1010.607666, -289.136780, 44.801289, 215.130020),
        targetDistance = 2.0,
    },
}

-- Paid studio session (currently just a paywall + timer; can be expanded later)
Config.StudioSession = {
    enabled = true,
    price = 500,
    durationMinutes = 60,
    payAccount = 'cash', -- 'cash' or 'bank'
}

-- Shops (admin can add more items in-game)
Config.Shops = {
    assistant = {
        title = 'Studio Assistant',
        account = 'cash',
        items = {
            { name = 'studio_laptop', price = 2500, max = 1 },
            { name = 'blank_cd', price = 5, max = 100 },
            -- Radio host equipment (stoney-radio-station)
            { name = 'newsmic', price = 250, max = 1 },
            { name = 'newsbmic', price = 250, max = 1 },
            { name = 'sandwich', price = 10, max = 25 },
            { name = 'water_bottle', price = 10, max = 25 },
            { name = 'spicy_chicken_sandwich_combo', price = 25, max = 25 },
            { name = 'tosti', price = 12, max = 25 },
            { name = 'kurkakola', price = 12, max = 25 },
            { name = 'chocolate', price = 8, max = 25 },
            { name = 'chips', price = 8, max = 25 },
            { name = 'joint', price = 50, max = 25 },
            -- Drugs
            { name = 'tr36ix_sip', price = 350, max = 10 }, -- lean
            { name = 'stoneyland_lunar_drip', price = 125, max = 10 }, -- preroll
        },
    },
}

Config.VinylConversionThreshold = 100 -- Sales needed to convert to vinyl
Config.PlaqueThresholds = {
    gold = 150,
    platinum = 250,
    diamond = 500
}

-- Digital/Online sales (IRL time, server-side only)
Config.DigitalSales = {
    enabled = true,
    intervalSeconds = 7200, -- 2 hours IRL
    unitsPerTick = 200, -- 100 units/hour x 2 hours
    pricePerUnit = 2,
    payoutAccount = 'bank', -- 'cash' or 'bank'
    notifyDistance = 80.0, -- players within this distance of a studio get notifications
}

-- Monthly plaque awards are based on how well a song sold THIS MONTH compared to everyone else.
-- Ranks are from the monthly leaderboard (1 = best selling song of the month).
-- MinSales prevents tiny servers from handing out top plaques too easily.
Config.MonthlyPlaque = {
    enabled = true,
    topRanks = {
        diamond = 1,
        platinum = 5,
        gold = 10,
    },
    minSales = {
        gold = 50,
        platinum = 150,
        diamond = 300,
    },
    -- How many songs to show in the monthly news feed
    newsTop = 15,
}

-- Bonus cash paid when you CLAIM an award (standard plaque / monthly plaque / yearly trophy).
-- Scales up by your career tier.
Config.AwardBonus = {
    base = 10000,
    multipliers = {
        underground = 1.0,
        bandlab = 1.15,
        soundcloud = 1.30,
        youtube_music = 1.45,
        tiktok = 1.60,
        mainstream = 1.80,
        superstar = 2.10,
        legend = 2.50,
    }
}

-- Yearly awards (Song of the Year is the #1 selling song of the year).
-- NOTE: "plays" in this script = recorded sales events (CD sales).
Config.YearlyAward = {
    enabled = true,
    minSales = 250,
    brandName = 'TR36IX RP Music Awards',
}

-- Costs
-- Artist registration is required before starting a label.
-- Label purchase is the "register/start your own label" fee.
Config.ArtistRegistrationFee = 5000
Config.ArtistRegistrationAccount = 'bank' -- 'cash' or 'bank'

Config.LabelPurchasePrice = 500000 -- Price to start a record label (tune to your economy)
Config.LabelLaptopItem = 'label_laptop' -- Item given upon purchase
Config.MaxArtistsPerLabel = 0 -- 0 for unlimited

Config.Genres = {
    'Hip Hop',
    'Rap',
    'R&B',
    'Pop',
    'Rock',
    'Country',
    'Electronic',
    'Jazz',
    'Classical'
}

-- Optional gameplay: "crazy fans" who can attack you while street-selling CDs.
Config.CrazyFans = {
    enabled = true,

    -- Cooldown between fan incidents per player (real time minutes).
    cooldownMinutes = 20,

    -- Chance per *successful* sale to schedule an incident (scaled by tier).
    chanceByTier = {
        underground = 0.00,
        bandlab = 0.01,
        soundcloud = 0.02,
        youtube_music = 0.03,
        tiktok = 0.04,
        mainstream = 0.05,
        superstar = 0.06,
        legend = 0.08,
    },

    warningLines = {
        'You feel like someone is watching you...',
        'Your phone buzzes: "We saw you selling."',
        'A random text: "You better watch your back."',
    },

    -- Weighted incident types.
    types = {
        { key = 'knife', weight = 50 },
        { key = 'driveby', weight = 30 },
        { key = 'buyer_trap', weight = 20 },
    },

    -- Ped/vehicle setup for attackers
    attackerPeds = {
        'a_m_m_soucent_02',
        'a_m_y_soucent_02',
        'a_m_y_stbla_01',
    },
    driveByVehicles = {
        'asea',
        'primo',
        'oracle',
    },
}

-- Optional gameplay: hireable bodyguard(s) unlocked by tier.
Config.Bodyguards = {
    enabled = true,
    requiredTierKey = 'bandlab', -- legacy fallback if classes are not configured

    -- Max number of active bodyguards at once
    maxActive = 2,

    -- Charged each time you hire (per-session / "daily" fee via Studio Assistant).
    dailyFee = 25000,
    -- Legacy fallback (used if dailyFee is nil)
    hireCost = 25000,
    payAccount = 'bank', -- 'cash' or 'bank'
    model = 's_m_m_security_01', -- legacy fallback
    weapon = 'WEAPON_PISTOL', -- legacy fallback
    count = 2,
    assistantArrivalDelaySeconds = 30,

    -- Bodyguard personal stash (qb-inventory named inventory)
    stashSlots = 20,
    stashMaxWeight = 20000,

    -- Basic defense AI
    threatDetectDistance = 35.0,
    threatScanMs = 1000,
    defendAgainstPlayers = true,

    -- Random names (used when the server doesn't provide one)
    namePool = {
        'Reggie', 'Marcos', 'Darius', 'Lance', 'Trey', 'Malik', 'Andre', 'Jalen',
        'Sofia', 'Nina', 'Bri', 'Jade', 'Tasha', 'Kendra',
    },

    -- Tiered "classes". If present, Assistant can pick a class to hire.
    -- `requiredTierKey` is compared against Config.CareerTiers ordering.
    classes = {
        {
            key = 'street',
            label = 'Street Security',
            requiredTierKey = 'bandlab',
            price = 25000,
            weapons = { 'WEAPON_PISTOL' },
            models = { 's_m_m_security_01', 's_m_y_dealer_01' },
            vehicles = { 'xls2', 'baller6', 'granger2' },
        },
        {
            key = 'elite',
            label = 'Elite Detail',
            requiredTierKey = 'superstar',
            price = 60000,
            weapons = { 'WEAPON_PISTOL', 'WEAPON_SMG' },
            models = { 's_m_m_highsec_01', 's_m_m_highsec_02' },
            vehicles = { 'baller6', 'patriot2', 'jubilee' },
        },
    },
}

-- Optional gameplay: hireable entourage sellers for CD street sales.
Config.Entourage = {
    enabled = true,

    -- Max number of active entourage sellers per player
    maxActive = 2,

    -- Cost per hire session (set to 0 for free)
    hireCost = 5000,
    payAccount = 'cash', -- 'cash' or 'bank'

    -- Ped setup (fallback)
    model = 's_m_y_dealer_01',
    standScenario = 'WORLD_HUMAN_AA_SMOKE',

    -- Selling cadence
    sellIntervalMs = 9000,
    sellChance = 0.65, -- 0.0-1.0 chance to sell each tick
    salesPerTickMin = 1,
    salesPerTickMax = 2,

    -- Price multiplier applied on top of normal CD price range
    priceMultiplierMin = 0.8,
    priceMultiplierMax = 1.0,

    -- When stock <= threshold, notify the owner (cooldown applies)
    lowStockThreshold = 5,
    lowStockNotifyCooldownSec = 120,

    -- Apply the same royalty split as player sellers
    useRoyaltySplit = true,
    -- If true, the seller cut goes to the hirer's Box Office balance
    depositSellerCutToEmployerBoxOffice = false,

    -- Allowed ped models + names by gender (used by /hireentourage menu)
    models = {
        male = {
            's_m_y_dealer_01',
            's_m_m_security_01',
            'a_m_m_bevhills_02',
            'a_m_y_hippy_01',
        },
        female = {
            'a_f_y_business_01',
            'a_f_y_soucent_01',
            'a_f_y_hippie_01',
            'a_f_y_bevhills_02',
        },
    },

    namePools = {
        male = {
            'Marcus “Marz” Bell',
            'Darius Cole',
            'Terrence Knox',
            'Jaylen Rivers',
            'Andre “Dre” Whitmore',
            'Malik Stone',
            'Devon Carter',
            'Isaiah Brooks',
            'Kelvin Price',
            'Rico Alvarez',
            'Lamar Washington',
            'Quentin Moss',
            'Troy Bennett',
            'Noah Franklin',
            'Deshawn Porter',
        },
        female = {
            'Keisha Monroe',
            'Alana Pierce',
            'Brielle Jackson',
            'Nia Thompson',
            'Tasha Reynolds',
            'Simone Harper',
            'Raven Collins',
            'Maya Lawson',
            'Kendra Fields',
            'Aaliyah Brooks',
            'Jasmine Carter',
            'Tiana Lewis',
            'Naomi Wright',
            'Lexi Coleman',
            'Patrice Hill',
        },
    },

    -- Fallback random names (used if namePools are missing)
    namePool = {
        'Maya', 'Tyrell', 'Kobe', 'Jasmine', 'Rico', 'Cam', 'Lola', 'Dre',
        'Skye', 'Nico', 'Zay', 'Reese', 'Jules', 'Tori',
    },
}
