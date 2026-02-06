local QBCore = exports['qb-core']:GetCoreObject()

local StoneyAssistantPeds = {}

local function WithQbTarget(cb)
    if GetResourceState('qb-target') == 'started' then
        cb()
        return
    end

    CreateThread(function()
        local waited = 0
        while GetResourceState('qb-target') ~= 'started' and waited < 20000 do
            Wait(500)
            waited = waited + 500
        end

        if GetResourceState('qb-target') == 'started' then
            cb()
        end
    end)
end

local TabletEntity = nil
local TabletDict = 'amb@world_human_seat_wall_tablet@female@base'
local TabletAnim = 'base'

-- forward declare (used before definition in this file)
local PlaySellTransactionAnim

local function GetTabletOpenDelayMs()
    local delay = (Config and tonumber(Config.TabletOpenDelayMs)) or 800
    if delay < 0 then delay = 0 end
    return math.floor(delay)
end

local function RunAfter(ms, fn)
    ms = math.floor(tonumber(ms) or 0)
    if ms <= 0 then
        fn()
        return
    end

    if type(SetTimeout) == 'function' then
        SetTimeout(ms, fn)
        return
    end

    CreateThread(function()
        Wait(ms)
        fn()
    end)
end

local function OpenNuiAfterTablet(payload)
    RunAfter(GetTabletOpenDelayMs(), function()
        StoneyStudioOpenToken = (StoneyStudioOpenToken or 0) + 1
        local myToken = StoneyStudioOpenToken

        StoneyStudioUiShown = false
        StoneyStudioPendingNuiPayload = payload

        -- Focus first so the NUI can render and receive messages.
        SetNuiFocus(true, true)

        -- Retry the open message while we wait for NUI to load and confirm it displayed.
        CreateThread(function()
            local waited = 0
            local maxWait = (Config and tonumber(Config.NuiOpenTimeoutMs)) or 15000
            if maxWait < 3000 then maxWait = 3000 end
            maxWait = math.floor(maxWait)

            while waited < maxWait do
                if myToken ~= StoneyStudioOpenToken then
                    return
                end

                SendNUIMessage(payload)

                if StoneyStudioUiShown then
                    StoneyStudioPendingNuiPayload = nil
                    return
                end

                -- If NUI hasn't reported ready yet, give it more breathing room.
                -- (On some machines, CEF/UI load can be slower than the old 5s window.)
                if not StoneyStudioNuiReady then
                    Wait(250)
                    waited = waited + 250
                else
                    Wait(150)
                    waited = waited + 150
                end
            end

            -- Fail safe: don't leave the player stuck with cursor.
            if myToken == StoneyStudioOpenToken then
                StoneyStudioPendingNuiPayload = nil
            end
            SetNuiFocus(false, false)
            SetNuiFocusKeepInput(false)
            SendNUIMessage({ action = 'close' })
            TriggerEvent('stoney-studio:client:tabletStop')
            if StoneyStudioNuiReady then
                QBCore.Functions.Notify('Studio UI failed to load (NUI did not show)', 'error')
            else
                QBCore.Functions.Notify('Studio UI failed to load (NUI not ready)', 'error')
            end
        end)
    end)
end

local function StartTabletAnim()
    local ped = PlayerPedId()
    if not ped or ped == 0 then return end

    if TabletEntity and DoesEntityExist(TabletEntity) then
        return
    end

    RequestAnimDict(TabletDict)
    while not HasAnimDictLoaded(TabletDict) do
        Wait(10)
    end

    local model = GetHashKey('prop_cs_tablet')
    RequestModel(model)
    while not HasModelLoaded(model) do
        Wait(10)
    end

    TabletEntity = CreateObject(model, 1.0, 1.0, 1.0, true, true, false)
    AttachEntityToEntity(TabletEntity, ped, GetPedBoneIndex(ped, 60309), 0.03, 0.002, -0.02, 10.0, 160.0, 0.0, true, true, false, true, 1, true)
    TaskPlayAnim(ped, TabletDict, TabletAnim, 8.0, -8.0, -1, 49, 0, false, false, false)
end

local function StopTabletAnim()
    local ped = PlayerPedId()
    if ped and ped ~= 0 then
        StopAnimTask(ped, TabletDict, TabletAnim, 1.0)
        ClearPedSecondaryTask(ped)
    end

    if TabletEntity and DoesEntityExist(TabletEntity) then
        DeleteEntity(TabletEntity)
    end
    TabletEntity = nil
end

RegisterNetEvent('stoney-studio:client:tabletStart', function()
    StartTabletAnim()
end)

RegisterNetEvent('stoney-studio:client:tabletStop', function()
    StopTabletAnim()
end)

local SpawnedBuyers = {}
local SellingMode = false
local SellLoopRunning = false
local SellIntervalMs = 6000
local MaxActiveBuyers = 2

local SellingInteraction = false

local InCarBuyer = {
    peds = {},
    vehicle = nil,
    active = false,
}

local function GetActiveInCarBuyerPeds(vehicle)
    local list = {}
    if not vehicle or vehicle == 0 then return list end
    local now = GetGameTimer()
    for ped, meta in pairs(InCarBuyer.peds) do
        if (not ped) or (not DoesEntityExist(ped)) or (not SpawnedBuyers[ped]) then
            InCarBuyer.peds[ped] = nil
        else
            if IsPedInVehicle(ped, vehicle, false) then
                list[#list + 1] = ped
            else
                -- Don't drop the buyer immediately; they may still be walking to / entering the vehicle.
                if type(meta) ~= 'table' then meta = {} end
                meta.addedAt = meta.addedAt or now
                if (now - meta.addedAt) > 15000 then
                    InCarBuyer.peds[ped] = nil
                else
                    InCarBuyer.peds[ped] = meta
                end
            end
        end
    end
    return list
end

local function ShowHelpText(text)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayHelp(0, false, true, 0)
end

local function GetRandomBuyerPedModel()
    local fallback = GetHashKey('a_m_m_business_01')
    local list = Config and Config.BuyerPeds and Config.BuyerPeds.models
    if type(list) ~= 'table' or #list == 0 then
        return fallback
    end

    -- Try a few times in case a bad model name sneaks in.
    for _ = 1, 8 do
        local entry = list[math.random(1, #list)]
        local model = type(entry) == 'number' and entry or GetHashKey(entry)
        if model and model ~= 0 and IsModelInCdimage(model) and IsModelValid(model) then
            return model
        end
    end

    return fallback
end

local function GetPlayerVehicleIfDriver(playerPed)
    if not playerPed or playerPed == 0 then return nil end
    if not IsPedInAnyVehicle(playerPed, false) then return nil end
    local veh = GetVehiclePedIsIn(playerPed, false)
    if not veh or veh == 0 then return nil end
    if GetPedInVehicleSeat(veh, -1) ~= playerPed then
        return nil
    end
    return veh
end

local function FindFreePassengerSeat(vehicle)
    if not vehicle or vehicle == 0 then return nil end
    local seats = { 0, 1, 2 }
    for _, seat in ipairs(seats) do
        if IsVehicleSeatFree(vehicle, seat) then
            return seat
        end
    end
    return nil
end

local function CleanupBuyerPed(ped)
    if not ped or not DoesEntityExist(ped) then return end
    SpawnedBuyers[ped] = nil
    FreezeEntityPosition(ped, false)
    TaskWanderStandard(ped, 10.0, 10)
    RunAfter(15000, function()
        if DoesEntityExist(ped) then
            DeleteEntity(ped)
        end
    end)
end

local function StartInCarSaleInteraction(ped, vehicle, seat)
    if not ped or not DoesEntityExist(ped) then return end
    if not vehicle or vehicle == 0 then return end

    -- One active in-car buyer interaction at a time.
    if InCarBuyer.active then
        return
    end

    if InCarBuyer.active then
        -- Different vehicle; ignore.
        return
    end

    InCarBuyer.active = true
    InCarBuyer.vehicle = vehicle
    InCarBuyer.peds = {}
    do
        local ncfg = Config and Config.CDNegotiation
        local negotiate = (ncfg and ncfg.enabled ~= false) and (math.random() < (tonumber(ncfg.chance) or 0.55))
        local dmin = tonumber(ncfg and ncfg.discountMultiplierMin) or 0.75
        local dmax = tonumber(ncfg and ncfg.discountMultiplierMax) or 0.90
        if dmax < dmin then dmin, dmax = dmax, dmin end
        local mult = dmin + (dmax - dmin) * math.random()
        if mult < 0 then mult = 0 end
        if mult > 1.0 then mult = 1.0 end

        InCarBuyer.peds[ped] = { seat = seat, negotiate = negotiate, discountMult = mult, addedAt = GetGameTimer() }
    end

    CreateThread(function()
        local startedAt = GetGameTimer()
        local timeoutAt = startedAt + 45000

        while InCarBuyer.active do
            Wait(0)

            if not SellingMode then
                break
            end

            if GetGameTimer() > timeoutAt then
                break
            end

            local playerPed = PlayerPedId()
            local veh = GetPlayerVehicleIfDriver(playerPed)
            if not veh or veh ~= InCarBuyer.vehicle then
                -- player left vehicle or changed vehicle
                break
            end

            local buyers = GetActiveInCarBuyerPeds(veh)
            if #buyers == 0 then
                -- Buyer might still be entering; give a short grace period.
                local pending = 0
                for _, _ in pairs(InCarBuyer.peds) do pending = pending + 1 end
                if pending > 0 and (GetGameTimer() - startedAt) < 8000 then
                    ShowHelpText('Customer is getting in...')
                else
                    -- no buyers left in car
                    break
                end
                -- Don't show sell prompt or accept input until buyer is in the car.
                goto continue
            end

            local buyerPed = buyers[1]
            local meta = buyerPed and InCarBuyer.peds[buyerPed] or nil
            if not (buyerPed and DoesEntityExist(buyerPed) and IsPedInVehicle(buyerPed, veh, false)) then
                ShowHelpText('Customer is getting in...')
                goto continue
            end
            local help
            if meta and meta.negotiate then
                local pct = math.floor((1.0 - (meta.discountMult or 1.0)) * 100.0 + 0.5)
                help = ('Press ~INPUT_CONTEXT~ (E) to sell at your price, or ~INPUT_COVER~ (Q) to accept %d%% off'):format(pct)
            else
                help = 'Press ~INPUT_CONTEXT~ (E) or ~INPUT_COVER~ (Q) to sell'
            end
            ShowHelpText(help)

            local pressedE = IsControlJustReleased(0, 38) -- E
            local pressedQ = IsControlJustReleased(0, 44) -- Q (Cover)
            if pressedE or pressedQ then
                if not SellingInteraction then
                    SellingInteraction = true

                    -- Do NOT freeze/eject player; just play quick give/take on the buyer.
                    if buyerPed and DoesEntityExist(buyerPed) then
                        PlaySellTransactionAnim(buyerPed)

                        local useDiscount = (meta and meta.negotiate) and pressedQ
                        if useDiscount then
                            TriggerServerEvent('stoney-studio:sellCdToBuyer', { priceMultiplier = meta.discountMult })
                        else
                            TriggerServerEvent('stoney-studio:sellCdToBuyer')
                        end

                        -- Buyer leaves the vehicle after purchase.
                        InCarBuyer.peds[buyerPed] = nil
                        TaskLeaveVehicle(buyerPed, veh, 0)
                        RunAfter(900, function()
                            CleanupBuyerPed(buyerPed)
                        end)
                    end

                    SellingInteraction = false
                end
            end

            ::continue::
        end

        -- Cleanup state if we exited early
        local pedsToCleanup = GetActiveInCarBuyerPeds(InCarBuyer.vehicle)
        InCarBuyer.active = false
        InCarBuyer.peds = {}
        InCarBuyer.vehicle = nil

        for _, pedToCleanup in ipairs(pedsToCleanup) do
            if pedToCleanup and DoesEntityExist(pedToCleanup) and SpawnedBuyers[pedToCleanup] then
                CleanupBuyerPed(pedToCleanup)
            end
        end
    end)
end

PlaySellTransactionAnim = function(buyerPed)
    local playerPed = PlayerPedId()
    if not playerPed or playerPed == 0 then return end
    if not buyerPed or not DoesEntityExist(buyerPed) then return end

    local dict = 'mp_common'
    local playerAnim = 'givetake1_a'
    local buyerAnim = 'givetake1_b'

    RequestAnimDict(dict)
    while not HasAnimDictLoaded(dict) do
        Wait(10)
    end

    local playerVeh = GetVehiclePedIsIn(playerPed, false)
    local inVehicle = playerVeh and playerVeh ~= 0 and IsPedInAnyVehicle(playerPed, false)

    if not inVehicle then
        TaskTurnPedToFaceEntity(playerPed, buyerPed, 400)
        TaskTurnPedToFaceEntity(buyerPed, playerPed, 400)
        Wait(250)

        FreezeEntityPosition(playerPed, true)
        FreezeEntityPosition(buyerPed, true)

        TaskPlayAnim(playerPed, dict, playerAnim, 8.0, -8.0, 900, 49, 0, false, false, false)
        TaskPlayAnim(buyerPed, dict, buyerAnim, 8.0, -8.0, 900, 49, 0, false, false, false)

        Wait(900)

        FreezeEntityPosition(playerPed, false)
        FreezeEntityPosition(buyerPed, false)
    else
        -- In-car: don't freeze the driver (can cause weird ejections). Just play the buyer side briefly.
        TaskPlayAnim(buyerPed, dict, buyerAnim, 8.0, -8.0, 650, 49, 0, false, false, false)
        Wait(650)
    end
end

local function AddBuyerTarget(ped)
    if GetResourceState('qb-target') ~= 'started' then
        return
    end

    exports['qb-target']:AddTargetEntity(ped, {
        options = {
            {
                type = 'client',
                event = 'stoney-studio:client:sellOneCdToBuyer',
                icon = 'fas fa-compact-disc',
                label = 'Sell 1 CD',
            }
        },
        distance = 2.0,
    })
end

local function AddPlaqueRepTarget(ped)
    WithQbTarget(function()
        exports['qb-target']:AddTargetEntity(ped, {
            options = {
                {
                    type = 'client',
                    event = 'stoney-studio:client:openPlaqueRep',
                    icon = 'fas fa-award',
                    label = 'Box Office: Collect Awards',
                },
                {
                    type = 'client',
                    event = 'stoney-studio:client:claimRoyalties',
                    icon = 'fas fa-money-bill-wave',
                    label = 'Box Office: Claim Royalties',
                },
                {
                    type = 'client',
                    event = 'stoney-studio:client:claimDigitalSales',
                    icon = 'fas fa-globe',
                    label = 'Box Office: Claim Online Sales',
                }
            },
            distance = (Config.PlaqueNPC and Config.PlaqueNPC.targetDistance) or 2.0,
        })
    end)
end

local function AddAssistantTarget(ped)
    WithQbTarget(function()
        exports['qb-target']:AddTargetEntity(ped, {
            options = {
                {
                    type = 'client',
                    event = 'stoney-studio:client:openAssistantShop',
                    icon = 'fas fa-store',
                    label = 'Assistant: Shop',
                },
                {
                    type = 'client',
                    event = 'stoney-studio:client:assistantRegisterArtist',
                    icon = 'fas fa-id-card',
                    label = 'Assistant: Register as Artist',
                },
                {
                    type = 'client',
                    event = 'stoney-studio:client:assistantPurchaseLabel',
                    icon = 'fas fa-building',
                    label = 'Assistant: Start Record Label',
                },
                {
                    type = 'client',
                    event = 'stoney-studio:client:assistantStartBeef',
                    icon = 'fas fa-fire',
                    label = 'Assistant: Start Beef',
                },
                {
                    type = 'client',
                    event = 'stoney-studio:client:buyStudioSession',
                    icon = 'fas fa-receipt',
                    label = 'Assistant: Buy Studio Session',
                },
                {
                    type = 'client',
                    event = 'stoney-studio:client:assistantHireBodyguardDaily',
                    icon = 'fas fa-user-shield',
                    label = 'Assistant: Hire Bodyguard (Daily)',
                },
            },
            distance = (Config.AssistantNPC and Config.AssistantNPC.targetDistance) or 2.0,
        })
    end)
end

local function IsPlayerOutside()
    local ped = PlayerPedId()
    if not ped or ped == 0 then return false end
    return GetInteriorFromEntity(ped) == 0
end

RegisterNetEvent('stoney-studio:client:assistantRegisterArtist', function()
    local fee = (Config and tonumber(Config.ArtistRegistrationFee)) or 0
    local account = (Config and Config.ArtistRegistrationAccount) or 'bank'

    local title = (fee > 0) and (('Register as Artist ($%d %s)'):format(fee, account)) or 'Register as Artist'
    local input = lib.inputDialog(title, {
        { type = 'input', label = 'Artist Name', required = true, min = 3, max = 32 },
    })
    if not input then return end

    local artistName = input[1]
    QBCore.Functions.TriggerCallback('stoney-studio:registerArtist', function(result)
        if result and result.ok then
            QBCore.Functions.Notify(('Registered as %s'):format(result.artistName or artistName), 'success')
        else
            QBCore.Functions.Notify((result and result.message) or 'Registration failed', 'error')
        end
    end, artistName)
end)

RegisterNetEvent('stoney-studio:client:assistantPurchaseLabel', function()
    local price = (Config and tonumber(Config.LabelPurchasePrice)) or 0
    local input = lib.inputDialog(('Start Record Label ($%d bank)'):format(price), {
        { type = 'input', label = 'Label Name', required = true, min = 3, max = 32 },
    })
    if not input then return end

    local labelName = input[1]
    TriggerServerEvent('stoney-studio:purchaseLabel', labelName)
end)

RegisterNetEvent('stoney-studio:client:assistantStartBeef', function()
    local input = lib.inputDialog('Start Beef', {
        { type = 'input', label = 'Your Artist Name', required = true, min = 3, max = 32 },
        { type = 'input', label = 'Rival Artist Name', required = true, min = 3, max = 32 },
    })
    if not input then return end

    local myArtist = input[1]
    local rivalArtist = input[2]

    TriggerServerEvent('stoney-studio:server:assistantStartBeef', myArtist, rivalArtist)
end)

RegisterNetEvent('stoney-studio:client:assistantHireBodyguardDaily', function()
    local cfg = Config and Config.Bodyguards
    if not cfg or cfg.enabled ~= true then
        QBCore.Functions.Notify('Bodyguards are disabled.', 'error')
        return
    end

    if not IsPlayerOutside() then
        QBCore.Functions.Notify('Hire confirmed. Step outside so your bodyguard can find you.', 'primary')
    end

    -- If bodyguard classes are configured, show a picker.
    if type(cfg.classes) == 'table' and #cfg.classes > 0 then
        TriggerEvent('stoney-studio:client:assistantHireBodyguardChooseClass')
        return
    end

    TriggerServerEvent('stoney-studio:server:hireBodyguard', { delayed = true })
end)

RegisterNetEvent('stoney-studio:client:assistantHireBodyguardChooseClass', function()
    local cfg = Config and Config.Bodyguards
    if not cfg or cfg.enabled ~= true then
        QBCore.Functions.Notify('Bodyguards are disabled.', 'error')
        return
    end

    if not IsPlayerOutside() then
        QBCore.Functions.Notify('Hire confirmed. Step outside so your bodyguard can find you.', 'primary')
    end

    local classes = cfg.classes
    if type(classes) ~= 'table' or #classes == 0 then
        QBCore.Functions.Notify('No bodyguard classes configured.', 'error')
        return
    end

    local opts = {}
    for _, c in ipairs(classes) do
        if c and c.key and c.label then
            local price = tonumber(c.price) or tonumber(cfg.dailyFee or cfg.hireCost) or 0
            local weapons = (type(c.weapons) == 'table' and #c.weapons > 0) and table.concat(c.weapons, ', ') or (cfg.weapon or 'WEAPON_PISTOL')
            local tier = tostring(c.requiredTierKey or cfg.requiredTierKey or '')
            if tier == '' then tier = 'mainstream' end

            local vehicleList = (type(c.vehicles) == 'table' and #c.vehicles > 0) and c.vehicles or { nil }
            for _, veh in ipairs(vehicleList) do
                local vehicleModel = (type(veh) == 'string' and veh ~= '') and veh or nil
                local vehicleLabel = vehicleModel and ('Vehicle: %s'):format(vehicleModel) or 'Vehicle: None'
                opts[#opts + 1] = {
                    title = vehicleModel and (('%s (%s)'):format(tostring(c.label), vehicleModel)) or tostring(c.label),
                    description = ((price > 0) and (('$%d'):format(price)) or 'Free') .. (' | Tier: %s | Weapons: %s | %s'):format(tier, weapons, vehicleLabel),
                    onSelect = function()
                        TriggerServerEvent('stoney-studio:server:hireBodyguard', {
                            delayed = true,
                            classKey = tostring(c.key),
                            vehicleModel = vehicleModel,
                        })
                    end,
                }
            end
        end
    end

    if #opts == 0 then
        QBCore.Functions.Notify('No valid bodyguard classes configured.', 'error')
        return
    end

    lib.registerContext({
        id = 'stoney_studio_bodyguard_class',
        title = 'Hire Bodyguard',
        options = opts,
    })
    lib.showContext('stoney_studio_bodyguard_class')
end)

local function OpenShop(shopKey)
    local shopCfg = (Config and Config.Shops and Config.Shops[shopKey]) or nil
    if not shopCfg then
        QBCore.Functions.Notify('Shop not configured', 'error')
        return
    end

    local responded = false
    local timeoutToken = (GetGameTimer() .. ':' .. tostring(math.random(1000, 9999)))
    StoneyStudioShopCbToken = timeoutToken

    -- If the server-side callback never returns (e.g. server/main.lua crashed or resource server-side didn't start),
    -- don't leave the player with only a notification and no UI.
    RunAfter(2500, function()
        if StoneyStudioShopCbToken ~= timeoutToken then return end
        if responded then return end

        if shopKey == 'assistant' and (GetResourceState('qb-inventory') == 'started' or GetResourceState('qs-inventory') == 'started') and shopCfg.items then
            QBCore.Functions.Notify('Shop server not responding; opening via inventory...', 'primary')
            TriggerServerEvent('stoney-studio:server:openAssistantShop')
        else
            QBCore.Functions.Notify('Shop server not responding (check stoney-studio server console)', 'error')
        end
    end)

    QBCore.Functions.TriggerCallback('stoney-studio:getShopItems', function(items)
        responded = true
        items = items or {}
        local options = {}

        if #items == 0 then
            if shopKey == 'assistant' then
                QBCore.Functions.Notify('No shop items returned (are you near the Assistant ped?)', 'error')
            else
                QBCore.Functions.Notify('No shop items returned', 'error')
            end
            return
        end

        for _, item in ipairs(items) do
            local title = item.label or item.name or 'Item'
            local price = tonumber(item.price) or 0
            local max = tonumber(item.max) or 1

            options[#options + 1] = {
                title = title,
                description = (price > 0) and (('$%d'):format(price)) or 'Free',
                onSelect = function()
                    local amount = 1
                    if max and max > 1 then
                        local input = lib.inputDialog(title, {
                            { type = 'number', label = 'Amount', default = 1, min = 1, max = max }
                        })
                        if not input then return end
                        amount = math.floor(tonumber(input[1]) or 1)
                    end
                    TriggerServerEvent('stoney-studio:server:buyShopItem', shopKey, item.name, amount)
                end,
            }
        end

        lib.registerContext({
            id = 'stoney_shop_' .. tostring(shopKey),
            title = shopCfg.title or 'Shop',
            options = options,
        })

        lib.showContext('stoney_shop_' .. tostring(shopKey))
    end, shopKey)
end

RegisterNetEvent('stoney-studio:client:openAssistantShop', function()
    QBCore.Functions.Notify('Opening assistant shop...', 'primary')
    local shopCfg = (Config and Config.Shops and Config.Shops.assistant) or nil
    if not shopCfg or not shopCfg.items then
        QBCore.Functions.Notify('Shop not configured', 'error')
        return
    end

    local mode = (Config and Config.AssistantShopOpenMode) or 'menu'
    mode = tostring(mode):lower()

    if mode == 'menu' then
        OpenShop('assistant')
        return
    end

    -- Prefer inventory handler when running.
    if GetResourceState('qb-inventory') == 'started' or GetResourceState('qs-inventory') == 'started' then
        TriggerServerEvent('stoney-studio:server:openAssistantShop')
        return
    end

    -- Fallback for servers running AK47 inventory instead.
    if GetResourceState('ak47_qb_inventory') == 'started' or GetResourceState('ak47_inventory') == 'started' then
        TriggerServerEvent('stoney-studio:server:openAssistantShop')
        return
    end

    QBCore.Functions.Notify('No supported inventory found (start qs-inventory or qb-inventory)', 'error')
end)

RegisterCommand('stoney_assistantshop', function()
    TriggerEvent('stoney-studio:client:openAssistantShop')
end, false)

-- Troubleshooting helpers:
-- - /stoney_assistantshop_menu opens the menu shop even if qb-inventory is installed.
-- - /stoney_assistantshop_inv forces qb-inventory shop UI.
RegisterCommand('stoney_assistantshop_menu', function()
    OpenShop('assistant')
end, false)

RegisterCommand('stoney_assistantshop_inv', function()
    local shopCfg = (Config and Config.Shops and Config.Shops.assistant) or nil
    if not shopCfg or not shopCfg.items then
        QBCore.Functions.Notify('Shop not configured', 'error')
        return
    end
    if GetResourceState('qb-inventory') ~= 'started' and GetResourceState('qs-inventory') ~= 'started' then
        QBCore.Functions.Notify('No supported inventory started', 'error')
        return
    end
    TriggerServerEvent('stoney-studio:server:openAssistantShop')
end, false)

RegisterNetEvent('stoney-studio:client:buyStudioSession', function()
    TriggerServerEvent('stoney-studio:server:buyStudioSession')
end)

RegisterNetEvent('stoney-studio:client:openPlaqueRep', function()
    TriggerEvent('stoney-studio:openNews')
end)

RegisterNetEvent('stoney-studio:client:claimRoyalties', function()
    TriggerServerEvent('stoney-studio:claimRoyalties')
end)

RegisterNetEvent('stoney-studio:client:claimDigitalSales', function()
    TriggerServerEvent('stoney-studio:claimDigitalSales')
end)

AddEventHandler('onResourceStart', function(resName)
    if resName ~= GetCurrentResourceName() then return end
    TriggerServerEvent('stoney-studio:syncCdDescriptions')
end)

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    TriggerServerEvent('stoney-studio:syncCdDescriptions')
end)

RegisterNetEvent('stoney-studio:client:sellOneCdToBuyer', function(data)
    if GetResourceState('qb-target') ~= 'started' then
        QBCore.Functions.Notify('qb-target is not started', 'error')
        return
    end

    if SellingInteraction then
        return
    end

    local entity = (data and (data.entity or data.ped))

    SellingInteraction = true

    if entity and DoesEntityExist(entity) then
        PlaySellTransactionAnim(entity)
    end

    TriggerServerEvent('stoney-studio:sellCdToBuyer')

    if entity and DoesEntityExist(entity) and SpawnedBuyers[entity] then
        CleanupBuyerPed(entity)
    end

    SellingInteraction = false
end)

local function OpenStudioLaptopUi()
    -- Debounce: prevent double-opens from duplicate item use / event triggers
    local now = GetGameTimer()
    if StoneyStudioLastOpenAt and (now - StoneyStudioLastOpenAt) < 1500 then
        return
    end
    StoneyStudioLastOpenAt = now

    print('[stoney-studio] Opening studio UI')
    TriggerEvent('stoney-studio:client:tabletStart')

    local opened = false
    local function openOnce(payload)
        if opened then return end
        opened = true
        OpenNuiAfterTablet(payload)
    end

    -- Open immediately; profile will hydrate the header when it returns.
    openOnce({ action = 'open' })

    QBCore.Functions.TriggerCallback('stoney-studio:getArtistProfile', function(profile)
        if profile and profile.artistName then
            -- If we already opened, refresh the header info.
            if opened then
                SendNUIMessage({ action = 'open', artistName = profile.artistName, artistTier = profile.artistTier })
                return
            end
            openOnce({ action = 'open', artistName = profile.artistName, artistTier = profile.artistTier })
        else
            -- If not registered, open registration UI. If we already opened, re-open into registration.
            if opened then
                SendNUIMessage({ action = 'open', needsRegistration = true })
                return
            end
            openOnce({ action = 'open', needsRegistration = true })
        end
    end)
end

RegisterNetEvent('stoney-studio:openLaptop', function()
    StoneyStudioBurnFree = false
    OpenStudioLaptopUi()
end)

RegisterNetEvent('stoney-studio:client:openLaptopFreeBurn', function()
    StoneyStudioBurnFree = true
    OpenStudioLaptopUi()
end)

RegisterNetEvent('stoney-studio:openLabelLaptop', function()
    print('[stoney-studio] Opening label UI')
    TriggerEvent('stoney-studio:client:tabletStart')
    OpenNuiAfterTablet({ action = 'openLabel' })
end)

-- DAW / Studio spots (qb-target)

RegisterNetEvent('stoney-studio:client:openDawStation', function()
    -- Mark this open as a station open so server can allow free burn.
    StoneyStudioBurnFree = true
    TriggerEvent('stoney-studio:openLaptop')
end)

RegisterNetEvent('stoney-studio:client:rpMic', function()
    local ped = PlayerPedId()
    if not ped or ped == 0 then return end
    ClearPedTasks(ped)
    TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_MUSICIAN', 0, true)
end)

RegisterNetEvent('stoney-studio:client:rpProducer', function()
    local ped = PlayerPedId()
    if not ped or ped == 0 then return end
    ClearPedTasks(ped)
    TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_CLIPBOARD', 0, true)
end)

CreateThread(function()
    if GetResourceState('qb-target') ~= 'started' then
        return
    end

    if Config and Config.DawStation and Config.DawStation.enabled and Config.DawStation.coords then
        local c = Config.DawStation.coords
        exports['qb-target']:AddBoxZone('stoney_daw_station', vector3(c.x, c.y, c.z), 1.0, 1.0, {
            name = 'stoney_daw_station',
            heading = c.w or 0.0,
            debugPoly = false,
            minZ = c.z - 1.0,
            maxZ = c.z + 1.0,
        }, {
            options = {
                {
                    type = 'client',
                    event = 'stoney-studio:client:openDawStation',
                    icon = 'fas fa-laptop',
                    label = 'Studio DAW (Producer Laptop)',
                },
            },
            distance = (Config.DawStation.targetDistance) or 2.0,
        })
    end

    if Config and Config.RoleplaySpots and Config.RoleplaySpots.enabled then
        if Config.RoleplaySpots.mic then
            local c = Config.RoleplaySpots.mic
            exports['qb-target']:AddBoxZone('stoney_rp_mic', vector3(c.x, c.y, c.z), 1.0, 1.0, {
                name = 'stoney_rp_mic',
                heading = c.w or 0.0,
                debugPoly = false,
                minZ = c.z - 1.0,
                maxZ = c.z + 1.0,
            }, {
                options = {
                    {
                        type = 'client',
                        event = 'stoney-studio:client:rpMic',
                        icon = 'fas fa-microphone',
                        label = 'Recording Booth: Use Mic (RP)',
                    },
                },
                distance = (Config.RoleplaySpots.targetDistance) or 2.0,
            })
        end

        if Config.RoleplaySpots.producer then
            local c = Config.RoleplaySpots.producer
            exports['qb-target']:AddBoxZone('stoney_rp_producer', vector3(c.x, c.y, c.z), 1.0, 1.0, {
                name = 'stoney_rp_producer',
                heading = c.w or 0.0,
                debugPoly = false,
                minZ = c.z - 1.0,
                maxZ = c.z + 1.0,
            }, {
                options = {
                    {
                        type = 'client',
                        event = 'stoney-studio:client:rpProducer',
                        icon = 'fas fa-headphones',
                        label = 'Producer Seat: Start Session (RP)',
                    },
                },
                distance = (Config.RoleplaySpots.targetDistance) or 2.0,
            })
        end
    end
end)

RegisterNetEvent('stoney-studio:openNews', function()
    print('[stoney-studio] Opening music news UI')
    TriggerEvent('stoney-studio:client:tabletStart')
    OpenNuiAfterTablet({ action = 'openNews' })
end)

RegisterNetEvent('stoney-studio:playCD', function(link)
    print('[stoney-studio] Playing CD')
    TriggerEvent('stoney-studio:client:tabletStart')
    OpenNuiAfterTablet({ action = 'playCD', link = link })
end)

-- Debug/test command: /openstudio
RegisterCommand('openstudio', function()
    TriggerEvent('stoney-studio:openLaptop')
end, false)

-- Force close UI command: /closestudio
RegisterCommand('closestudio', function()
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    TriggerEvent('stoney-studio:client:tabletStop')
end, false)

-- Placeholder "phone app" command (can be wired into qb-phone later)
RegisterCommand('musicnews', function()
    TriggerEvent('stoney-studio:openNews')
end, false)

-- Recovery commands
RegisterCommand('openmusicnews', function()
    TriggerEvent('stoney-studio:openNews')
end, false)

RegisterCommand('closemusicnews', function()
    SetNuiFocus(false, false)
    SetNuiFocusKeepInput(false)
    SendNUIMessage({ action = 'close' })
    TriggerEvent('stoney-studio:client:tabletStop')
end, false)

CreateThread(function()
    while true do
        if IsNuiFocused() then
            -- When NUI has focus, game controls can be disabled, so check both.
            if IsDisabledControlJustReleased(0, 322) or IsControlJustReleased(0, 322) then -- ESC
                SetNuiFocus(false, false)
                SetNuiFocusKeepInput(false)
                SendNUIMessage({ action = 'close' })
                TriggerEvent('stoney-studio:client:tabletStop')
            end
        end
        Wait(0)
    end
end)

-- Sell CDs command: /sellcd
RegisterCommand('sellcd', function()
    if SellingMode then
        QBCore.Functions.Notify('CD selling already started. Use /stopsellcd to stop.', 'primary')
        return
    end
    if GetResourceState('qb-target') ~= 'started' then
        QBCore.Functions.Notify('qb-target is not started', 'error')
        return
    end

    SellingMode = true
    QBCore.Functions.Notify('CD selling started. Customers will walk up to you. Use /stopsellcd to stop.', 'success')

    if not SellLoopRunning then
        SellLoopRunning = true
        CreateThread(function()
            while SellingMode do
                local activeCount = 0
                for _, _ in pairs(SpawnedBuyers) do
                    activeCount = activeCount + 1
                end

                if activeCount < MaxActiveBuyers then
                    TriggerEvent('stoney-studio:spawnBuyer')
                end

                Wait(SellIntervalMs)
            end
            SellLoopRunning = false
        end)
    end
end, false)

RegisterCommand('stopsellcd', function()
    if not SellingMode then
        QBCore.Functions.Notify('CD selling is not running.', 'primary')
        return
    end

    SellingMode = false
    QBCore.Functions.Notify('CD selling stopped.', 'success')

    for ped, _ in pairs(SpawnedBuyers) do
        if ped and DoesEntityExist(ped) then
            DeleteEntity(ped)
        end
    end
    SpawnedBuyers = {}
end, false)

RegisterNetEvent('stoney-studio:spawnBuyer', function()
    if GetResourceState('qb-target') ~= 'started' then
        return
    end

    local playerPed = PlayerPedId()
    local playerCoords = GetEntityCoords(playerPed)

    local playerVeh = GetPlayerVehicleIfDriver(playerPed)
    local freeSeat = playerVeh and FindFreePassengerSeat(playerVeh) or nil

    local pedModel = GetRandomBuyerPedModel()
    RequestModel(pedModel)
    while not HasModelLoaded(pedModel) do
        Wait(10)
    end

    local spawnDistance = math.random(12, 18)
    local heading = math.rad(math.random(0, 359))
    local x = playerCoords.x + math.cos(heading) * spawnDistance
    local y = playerCoords.y + math.sin(heading) * spawnDistance
    local z = playerCoords.z
    local _, groundZ = GetGroundZFor_3dCoord(x, y, z + 50.0, false)
    if groundZ and groundZ > 0.0 then
        z = groundZ
    end

    local ped = CreatePed(4, pedModel, x, y, z, 0.0, false, true)
    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedFleeAttributes(ped, 0, 0)
    SetEntityInvincible(ped, true)

    -- Hook for optional gameplay modules (e.g., "crazy fans" attacks).
    TriggerEvent('stoney-studio:client:buyerSpawned', ped)

    TaskGoToEntity(ped, playerPed, -1, 2.0, 1.0, 1073741824, 0)

    SpawnedBuyers[ped] = true

    -- If the player is driving a vehicle and there is a free passenger seat, do an in-car sale.
    -- Otherwise, fall back to qb-target interaction.
    if playerVeh and freeSeat ~= nil then
        -- Keep them from running away while entering
        TaskEnterVehicle(ped, playerVeh, -1, freeSeat, 1.2, 1, 0)
        StartInCarSaleInteraction(ped, playerVeh, freeSeat)
    else
        AddBuyerTarget(ped)
    end

    CreateThread(function()
        local timeoutAt = GetGameTimer() + 45000
        while DoesEntityExist(ped) do
            if not SellingMode then
                DeleteEntity(ped)
                return
            end
            if GetGameTimer() > timeoutAt then
                DeleteEntity(ped)
                SpawnedBuyers[ped] = nil
                return
            end
            Wait(1000)
        end
    end)
end)

RegisterNetEvent('stoney-studio:spawnBuyers', function()
    local playerCoords = GetEntityCoords(PlayerPedId())
    for i = 1, 3 do
        local pedModel = GetRandomBuyerPedModel()
        RequestModel(pedModel)
        while not HasModelLoaded(pedModel) do
            Wait(10)
        end

        local x = playerCoords.x + math.random(-3, 3)
        local y = playerCoords.y + math.random(-3, 3)
        local z = playerCoords.z
        local _, groundZ = GetGroundZFor_3dCoord(x, y, z + 50.0, false)
        if groundZ and groundZ > 0.0 then
            z = groundZ
        end

        local ped = CreatePed(4, pedModel, x, y, z, 0.0, false, true)
        SetEntityAsMissionEntity(ped, true, true)
        SetBlockingOfNonTemporaryEvents(ped, true)
        SetPedFleeAttributes(ped, 0, 0)
        SetEntityInvincible(ped, true)
        FreezeEntityPosition(ped, true)

        TriggerEvent('stoney-studio:client:buyerSpawned', ped)

        SpawnedBuyers[ped] = true
        AddBuyerTarget(ped)
    end
end)

CreateThread(function()
    if not Config.NPCs then return end
    for _, npc in pairs(Config.NPCs) do
        local model = GetHashKey(npc.model)
        RequestModel(model)
        while not HasModelLoaded(model) do
            Wait(10)
        end

        local coords = npc.coords
        local ped = CreatePed(4, model, coords.x, coords.y, coords.z - 1.0, coords.w, false, true)
        SetEntityAsMissionEntity(ped, true, true)
        SetBlockingOfNonTemporaryEvents(ped, true)
        SetPedFleeAttributes(ped, 0, 0)
        SetEntityInvincible(ped, true)
        FreezeEntityPosition(ped, true)
        AddBuyerTarget(ped)
    end
end)

CreateThread(function()
    local plaqueList = nil
    if Config and type(Config.PlaqueNPCs) == 'table' then
        plaqueList = Config.PlaqueNPCs
    elseif Config and Config.PlaqueNPC then
        plaqueList = { Config.PlaqueNPC }
    end

    if not plaqueList then return end

    for _, cfg in pairs(plaqueList) do
        if cfg and cfg.enabled and cfg.coords then
            local model = GetHashKey(cfg.model or 'a_m_m_business_01')
            RequestModel(model)
            while not HasModelLoaded(model) do
                Wait(10)
            end

            local coords = cfg.coords
            local ped = CreatePed(4, model, coords.x, coords.y, coords.z - 1.0, coords.w or 0.0, false, true)
            SetEntityAsMissionEntity(ped, true, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            SetPedFleeAttributes(ped, 0, 0)
            SetEntityInvincible(ped, true)
            FreezeEntityPosition(ped, true)

            AddPlaqueRepTarget(ped)
        end
    end
end)

CreateThread(function()
    local assistantList = nil
    if Config and type(Config.AssistantNPCs) == 'table' then
        assistantList = Config.AssistantNPCs
    elseif Config and Config.AssistantNPC then
        assistantList = { Config.AssistantNPC }
    end

    if not assistantList then return end

    for _, cfg in pairs(assistantList) do
        if cfg and cfg.enabled and cfg.coords then
            local model = GetHashKey(cfg.model or 'a_f_y_business_02')
            RequestModel(model)
            while not HasModelLoaded(model) do
                Wait(10)
            end

            local coords = cfg.coords
            local ped = CreatePed(4, model, coords.x, coords.y, coords.z - 1.0, coords.w or 0.0, false, true)
            SetEntityAsMissionEntity(ped, true, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            SetPedFleeAttributes(ped, 0, 0)
            SetEntityInvincible(ped, true)
            FreezeEntityPosition(ped, true)

            AddAssistantTarget(ped)
            StoneyAssistantPeds[#StoneyAssistantPeds + 1] = ped
        end
    end
end)

AddEventHandler('onClientResourceStart', function(resName)
    if resName ~= 'qb-target' then return end
    for i = #StoneyAssistantPeds, 1, -1 do
        local ped = StoneyAssistantPeds[i]
        if ped and DoesEntityExist(ped) then
            AddAssistantTarget(ped)
        else
            table.remove(StoneyAssistantPeds, i)
        end
    end
end)

CreateThread(function()
    if GetResourceState('qb-target') ~= 'started' then
        return
    end

    do
        local stations = nil
        if Config and type(Config.DawStations) == 'table' then
            stations = Config.DawStations
        elseif Config and Config.DawStation then
            stations = { Config.DawStation }
        end

        if stations then
            for i, station in ipairs(stations) do
                if station and station.enabled and station.coords then
                    local c = station.coords
                    local zoneName = ('stoney_daw_station_%s'):format(i)
                    exports['qb-target']:AddBoxZone(zoneName, vector3(c.x, c.y, c.z), 1.2, 1.2, {
                        name = zoneName,
                        heading = c.w or 0.0,
                        minZ = (c.z - 1.0),
                        maxZ = (c.z + 1.5),
                    }, {
                        options = {
                            {
                                type = 'client',
                                event = 'stoney-studio:client:useDawStation',
                                icon = 'fas fa-compact-disc',
                                label = 'Studio DAW (Burn CDs)',
                            },
                        },
                        distance = (station.targetDistance or 2.0),
                    })
                end
            end
        end
    end

    do
        local spotSets = nil
        if Config and type(Config.RoleplaySpotsList) == 'table' then
            spotSets = Config.RoleplaySpotsList
        elseif Config and Config.RoleplaySpots then
            spotSets = { Config.RoleplaySpots }
        end

        if spotSets then
            for i, spots in ipairs(spotSets) do
                if spots and spots.enabled then
                    local dist = spots.targetDistance or 2.0

                    if spots.mic then
                        local m = spots.mic
                        local zoneName = ('stoney_roleplay_mic_%s'):format(i)
                        exports['qb-target']:AddBoxZone(zoneName, vector3(m.x, m.y, m.z), 1.0, 1.0, {
                            name = zoneName,
                            heading = m.w or 0.0,
                            minZ = (m.z - 1.0),
                            maxZ = (m.z + 1.5),
                        }, {
                            options = {
                                {
                                    type = 'client',
                                    event = 'stoney-studio:client:roleplayMic',
                                    icon = 'fas fa-microphone',
                                    label = 'Roleplay: Microphone',
                                },
                            },
                            distance = dist,
                        })
                    end

                    if spots.producer then
                        local p = spots.producer
                        local zoneName = ('stoney_roleplay_producer_%s'):format(i)
                        exports['qb-target']:AddBoxZone(zoneName, vector3(p.x, p.y, p.z), 1.0, 1.0, {
                            name = zoneName,
                            heading = p.w or 0.0,
                            minZ = (p.z - 1.0),
                            maxZ = (p.z + 1.5),
                        }, {
                            options = {
                                {
                                    type = 'client',
                                    event = 'stoney-studio:client:roleplayProducer',
                                    icon = 'fas fa-sliders-h',
                                    label = 'Roleplay: Producer Seat',
                                },
                            },
                            distance = dist,
                        })
                    end
                end
            end
        end
    end
end)

RegisterNetEvent('stoney-studio:client:useDawStation', function()
    local function IsNearFreeBurnStation()
        local stations = nil
        if Config and type(Config.DawStations) == 'table' then
            stations = Config.DawStations
        elseif Config and Config.DawStation then
            stations = { Config.DawStation }
        end
        if not stations then return false end

        local ped = PlayerPedId()
        local pcoords = GetEntityCoords(ped)
        for _, station in ipairs(stations) do
            if station and station.enabled and station.freeBurn and station.coords then
                local sc = station.coords
                local maxDist = (station.validateDistance and tonumber(station.validateDistance)) or 3.0
                if #(pcoords - vector3(sc.x, sc.y, sc.z)) <= maxDist then
                    return true
                end
            end
        end
        return false
    end

    if IsNearFreeBurnStation() then
        TriggerEvent('stoney-studio:client:openLaptopFreeBurn')
        return
    end

    TriggerEvent('stoney-studio:openLaptop')
end)

RegisterNetEvent('stoney-studio:client:roleplayMic', function()
    QBCore.Functions.Notify('Mic spot (RP)', 'primary')
end)

RegisterNetEvent('stoney-studio:client:roleplayProducer', function()
    QBCore.Functions.Notify('Producer spot (RP)', 'primary')
end)

Citizen.CreateThread(function()
    for _, studio in pairs(Config.Studios) do
        if studio.blip then
            local blip = AddBlipForCoord(studio.coords.x, studio.coords.y, studio.coords.z)
            SetBlipSprite(blip, 614)
            SetBlipColour(blip, studio.color or 2)
            SetBlipScale(blip, 0.8)
            SetBlipAsShortRange(blip, true)
            BeginTextCommandSetBlipName("STRING")
            AddTextComponentString(studio.name or "Recording Studio")
            EndTextCommandSetBlipName(blip)
        end
        -- Spawn studio ped
        --[[
        local pedModel = GetHashKey('a_m_m_business_01')
        RequestModel(pedModel)
        while not HasModelLoaded(pedModel) do
            Citizen.Wait(10)
        end
        local ped = CreatePed(4, pedModel, studio.coords.x, studio.coords.y, studio.coords.z, studio.heading or 0.0, false, true)
        SetEntityAsMissionEntity(ped, true, true)
        SetPedFleeAttributes(ped, 0, 0)
        SetBlockingOfNonTemporaryEvents(ped, true)
        SetEntityInvincible(ped, true)
        FreezeEntityPosition(ped, true)
        --]]
    end
end)

RegisterNUICallback('purchaseLabel', function(_, cb)
    QBCore.Functions.Notify('Go to the Studio Assistant to start a label.', 'error')
    cb('ok')
end)

RegisterNUICallback('setLabelName', function(data, cb)
    TriggerServerEvent('stoney-studio:setLabelName', data.name)
    cb('ok')
end)

RegisterNUICallback('setLabelIcon', function(data, cb)
    TriggerServerEvent('stoney-studio:setLabelIcon', data.icon)
    cb('ok')
end)

RegisterNetEvent('stoney-studio:openPlaqueInput', function(plaqueType, title, artwork)
    local input = lib.inputDialog('Plaque Details', {
        {type = 'input', label = 'Artist Name', required = true},
        {type = 'input', label = 'Song/Album Name', required = true}
    })
    if input then
        TriggerServerEvent('stoney-studio:submitPlaqueInfo', plaqueType, title, input[1], input[2], artwork)
    end
end)
