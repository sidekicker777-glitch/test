local QBCore = exports['qb-core']:GetCoreObject()

local sellers = {} -- [id] = { ped, name, mode, standCoords, standHeading }
local followThreadRunning = false
local vehicleThreadRunning = false

local function LoadModel(model)
    if not model then return false end
    if type(model) == 'string' then model = GetHashKey(model) end
    if not IsModelInCdimage(model) or not IsModelValid(model) then return false end
    RequestModel(model)
    local waited = 0
    while not HasModelLoaded(model) and waited < 300 do
        Wait(10)
        waited = waited + 1
    end
    return HasModelLoaded(model)
end

local function AddSellerTarget(ped, sellerId)
    if GetResourceState('qb-target') ~= 'started' then return end
    if not ped or ped == 0 then return end

    exports['qb-target']:AddTargetEntity(ped, {
        options = {
            {
                type = 'client',
                event = 'stoney-studio:client:entourageGive',
                icon = 'fas fa-compact-disc',
                label = 'Give CDs',
                sellerId = sellerId,
            },
            {
                type = 'client',
                event = 'stoney-studio:client:entourageStand',
                icon = 'fas fa-map-marker-alt',
                label = 'Set Stand Spot',
                sellerId = sellerId,
            },
            {
                type = 'client',
                event = 'stoney-studio:client:entourageFollow',
                icon = 'fas fa-walking',
                label = 'Follow Me',
                sellerId = sellerId,
            },
            {
                type = 'client',
                event = 'stoney-studio:client:entourageDismiss',
                icon = 'fas fa-user-slash',
                label = 'Dismiss Seller',
                sellerId = sellerId,
            },
        },
        distance = 2.0,
    })
end

local function StartFollowLoop()
    if followThreadRunning then return end
    followThreadRunning = true
    CreateThread(function()
        while next(sellers) ~= nil do
            local playerPed = PlayerPedId()
            for _, s in pairs(sellers) do
                local ped = s and s.ped
                if ped and DoesEntityExist(ped) and not IsPedDeadOrDying(ped, true) then
                    if s.mode == 'follow' then
                        TaskFollowToOffsetOfEntity(ped, playerPed, 0.0, -1.5, 0.0, 2.5, -1, 2.5, true)
                    end
                end
            end
            Wait(3500)
        end
        followThreadRunning = false
    end)
end

local function StartVehicleAssistLoop()
    if vehicleThreadRunning then return end
    vehicleThreadRunning = true
    CreateThread(function()
        while next(sellers) ~= nil do
            local playerPed = PlayerPedId()
            local playerVeh = IsPedInAnyVehicle(playerPed, false) and GetVehiclePedIsIn(playerPed, false) or 0

            if playerVeh ~= 0 and DoesEntityExist(playerVeh) then
                for _, s in pairs(sellers) do
                    local ped = s and s.ped
                    if ped and DoesEntityExist(ped) and not IsPedDeadOrDying(ped, true) then
                        if s.mode == 'follow' and not IsPedInVehicle(ped, playerVeh, false) then
                            local pedCoords = GetEntityCoords(ped)
                            local vehCoords = GetEntityCoords(playerVeh)
                            if #(pedCoords - vehCoords) < 25.0 then
                                for seat = 0, 2 do
                                    if IsVehicleSeatFree(playerVeh, seat) then
                                        TaskEnterVehicle(ped, playerVeh, 8000, seat, 2.0, 1, 0)
                                        break
                                    end
                                end
                            end
                        end
                    end
                end
            else
                for _, s in pairs(sellers) do
                    local ped = s and s.ped
                    if ped and DoesEntityExist(ped) and not IsPedDeadOrDying(ped, true) then
                        if s.mode == 'follow' and IsPedInAnyVehicle(ped, false) then
                            TaskLeaveVehicle(ped, GetVehiclePedIsIn(ped, false), 0)
                        end
                    end
                end
            end

            Wait(3000)
        end
        vehicleThreadRunning = false
    end)
end

local function SpawnSeller(data)
    local cfg = Config and Config.Entourage
    if not cfg or cfg.enabled ~= true then return end

    local playerPed = PlayerPedId()
    local coords = GetEntityCoords(playerPed)
    local heading = GetEntityHeading(playerPed)

    local modelName = data.model or cfg.model or 's_m_y_dealer_01'
    local model = GetHashKey(modelName)
    if not IsModelInCdimage(model) or not IsModelValid(model) then
        model = GetHashKey('s_m_y_dealer_01')
    end

    if not LoadModel(model) then return end

    local ped = CreatePed(4, model, coords.x + 1.0, coords.y + 1.0, coords.z, heading, true, true)
    if not ped or ped == 0 then return end

    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedFleeAttributes(ped, 0, 0)

    local sellerId = tonumber(data.id) or 1
    sellers[sellerId] = {
        ped = ped,
        name = data.name or ('Seller #' .. sellerId),
        mode = 'follow',
        standCoords = nil,
        standHeading = nil,
    }

    AddSellerTarget(ped, sellerId)
    TaskFollowToOffsetOfEntity(ped, playerPed, 0.0, -1.5, 0.0, 2.5, -1, 2.5, true)
    StartFollowLoop()
    StartVehicleAssistLoop()
end

RegisterNetEvent('stoney-studio:client:spawnEntourage', function(payload)
    local cfg = Config and Config.Entourage
    if not cfg or cfg.enabled ~= true then return end

    local list = payload and payload.sellers or {}
    for _, s in ipairs(list) do
        SpawnSeller(s)
        Wait(100)
    end
end)

RegisterNetEvent('stoney-studio:client:entourageGive', function(data)
    local sellerId = data and data.sellerId
    if not sellerId then return end

    local cfg = Config and Config.Entourage
    if not cfg or cfg.enabled ~= true then return end

    local input = lib.inputDialog('Give CDs', {
        { type = 'number', label = 'Amount', default = 5, min = 1, max = 50 },
    })
    if not input or not input[1] then return end

    local amount = math.floor(tonumber(input[1]) or 0)
    if amount <= 0 then return end

    TriggerServerEvent('stoney-studio:server:entourageGive', {
        sellerId = sellerId,
        amount = amount,
    })
end)

local function StandSeller(sellerId)
    local seller = sellers[sellerId]
    if not seller or not seller.ped or not DoesEntityExist(seller.ped) then return end

    local cfg = Config and Config.Entourage
    local ped = seller.ped
    local coords = GetEntityCoords(PlayerPedId())
    local heading = GetEntityHeading(PlayerPedId())

    seller.mode = 'stand'
    seller.standCoords = coords
    seller.standHeading = heading

    ClearPedTasks(ped)
    TaskGoToCoordAnyMeans(ped, coords.x, coords.y, coords.z, 1.5, 0, 0, 786603, 0)

    CreateThread(function()
        local waited = 0
        while waited < 100 do
            if #(GetEntityCoords(ped) - coords) <= 1.5 then break end
            Wait(100)
            waited = waited + 1
        end
        SetEntityHeading(ped, heading)
        local scenario = (cfg and cfg.standScenario) or 'WORLD_HUMAN_AA_SMOKE'
        TaskStartScenarioInPlace(ped, scenario, 0, true)
    end)
end

RegisterNetEvent('stoney-studio:client:entourageStand', function(data)
    local sellerId = data and data.sellerId
    if not sellerId then return end
    StandSeller(sellerId)
end)

RegisterNetEvent('stoney-studio:client:entourageFollow', function(data)
    local sellerId = data and data.sellerId
    if not sellerId then return end

    local seller = sellers[sellerId]
    if not seller or not seller.ped or not DoesEntityExist(seller.ped) then return end

    seller.mode = 'follow'
    ClearPedTasks(seller.ped)
    TaskFollowToOffsetOfEntity(seller.ped, PlayerPedId(), 0.0, -1.5, 0.0, 2.5, -1, 2.5, true)
    StartFollowLoop()
    StartVehicleAssistLoop()
end)

RegisterNetEvent('stoney-studio:client:entourageDismiss', function(data)
    local sellerId = data and data.sellerId
    if not sellerId then return end

    local seller = sellers[sellerId]
    if seller and seller.ped and DoesEntityExist(seller.ped) then
        DeleteEntity(seller.ped)
    end
    sellers[sellerId] = nil

    TriggerServerEvent('stoney-studio:server:entourageDismissOne', sellerId)
end)

RegisterNetEvent('stoney-studio:client:entourageLowStock', function(data)
    local sellerName = (data and data.name) or 'Entourage'
    local remaining = tonumber(data and data.remaining) or 0
    QBCore.Functions.Notify(('%s needs more CDs (only %s left).'):format(sellerName, remaining), 'primary')
end)

RegisterCommand('hireentourage', function()
    local cfg = Config and Config.Entourage
    if not cfg or cfg.enabled ~= true then
        QBCore.Functions.Notify('Entourage sellers are disabled.', 'error')
        return
    end

    local function sampleNames(list, count)
        if type(list) ~= 'table' then return {} end
        local pool = {}
        for _, v in ipairs(list) do pool[#pool + 1] = v end
        local out = {}
        local limit = math.min(count, #pool)
        for _ = 1, limit do
            local idx = math.random(1, #pool)
            out[#out + 1] = pool[idx]
            table.remove(pool, idx)
        end
        return out
    end

    local function pickRandomModel(list)
        if type(list) ~= 'table' or #list == 0 then return nil end
        return list[math.random(1, #list)]
    end

    local options = {}
    local models = cfg.models or {}
    local pools = cfg.namePools or {}

    local maleNames = sampleNames(pools.male or {}, 4)
    for _, name in ipairs(maleNames) do
        options[#options + 1] = {
            title = name,
            onSelect = function()
                TriggerServerEvent('stoney-studio:server:hireEntourage', {
                    gender = 'male',
                    model = pickRandomModel(models.male),
                    name = name,
                })
            end,
        }
    end

    local femaleNames = sampleNames(pools.female or {}, 4)
    for _, name in ipairs(femaleNames) do
        options[#options + 1] = {
            title = name,
            onSelect = function()
                TriggerServerEvent('stoney-studio:server:hireEntourage', {
                    gender = 'female',
                    model = pickRandomModel(models.female),
                    name = name,
                })
            end,
        }
    end

    if #options == 0 then
        TriggerServerEvent('stoney-studio:server:hireEntourage')
        return
    end

    options[#options + 1] = {
        title = 'Random (any)',
        description = 'Random model + name',
        onSelect = function()
            TriggerServerEvent('stoney-studio:server:hireEntourage')
        end,
    }

    lib.registerContext({
        id = 'stoney_entourage_hire_menu',
        title = 'Hire Entourage Seller',
        options = options,
    })
    lib.showContext('stoney_entourage_hire_menu')
end, false)

RegisterCommand('dismissentourage', function()
    for id, s in pairs(sellers) do
        if s.ped and DoesEntityExist(s.ped) then
            DeleteEntity(s.ped)
        end
        sellers[id] = nil
    end
    TriggerServerEvent('stoney-studio:server:dismissEntourage')
    QBCore.Functions.Notify('Entourage dismissed.', 'primary')
end, false)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, s in pairs(sellers) do
        if s.ped and DoesEntityExist(s.ped) then
            DeleteEntity(s.ped)
        end
    end
    sellers = {}
end)
