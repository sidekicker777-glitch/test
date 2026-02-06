local QBCore = exports['qb-core']:GetCoreObject()

local lastIncidentAt = 0
local pendingBuyerTrap = false

local function NowMs()
    return GetGameTimer() or 0
end

local function Notify(line, t)
    if not line or line == '' then return end
    QBCore.Functions.Notify(line, t or 'primary', 20000)
end

local function PickWeighted(list)
    if type(list) ~= 'table' or #list == 0 then return nil end
    local total = 0
    for _, e in ipairs(list) do
        total = total + (tonumber(e.weight) or 0)
    end
    if total <= 0 then
        return list[math.random(1, #list)]
    end
    local roll = math.random() * total
    local acc = 0
    for _, e in ipairs(list) do
        acc = acc + (tonumber(e.weight) or 0)
        if roll <= acc then
            return e
        end
    end
    return list[#list]
end

local function PickRandom(list)
    if type(list) ~= 'table' or #list == 0 then return nil end
    return list[math.random(1, #list)]
end

local function GetPlayerTierKey(cb)
    QBCore.Functions.TriggerCallback('stoney-studio:getArtistProfile', function(profile)
        if not profile then
            cb(nil)
            return
        end
        cb(profile.artistTierKey)
    end)
end

local function CanTriggerIncident()
    local cfg = Config and Config.CrazyFans
    if not cfg or cfg.enabled ~= true then return false end

    local cd = math.floor(tonumber(cfg.cooldownMinutes) or 0)
    if cd <= 0 then
        return true
    end

    local ms = cd * 60 * 1000
    return (NowMs() - lastIncidentAt) >= ms
end

local function SpawnHostilePedNearPlayer(modelName, weaponName)
    local playerPed = PlayerPedId()
    if not playerPed or playerPed == 0 then return nil end

    local pcoords = GetEntityCoords(playerPed)
    local heading = math.rad(math.random(0, 359))
    local dist = math.random(18, 28)
    local x = pcoords.x + math.cos(heading) * dist
    local y = pcoords.y + math.sin(heading) * dist
    local z = pcoords.z

    local _, groundZ = GetGroundZFor_3dCoord(x, y, z + 50.0, false)
    if groundZ and groundZ > 0.0 then z = groundZ end

    local model = GetHashKey(modelName or 'a_m_m_soucent_02')
    if not IsModelInCdimage(model) or not IsModelValid(model) then
        model = GetHashKey('a_m_m_soucent_02')
    end

    RequestModel(model)
    while not HasModelLoaded(model) do
        Wait(10)
    end

    local ped = CreatePed(4, model, x, y, z, 0.0, true, true)
    if not ped or ped == 0 then return nil end

    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedFleeAttributes(ped, 0, 0)
    SetPedCombatAttributes(ped, 46, true) -- Always fight
    SetPedCombatRange(ped, 2)
    SetPedCombatMovement(ped, 2)

    local weapon = GetHashKey(weaponName or 'WEAPON_KNIFE')
    GiveWeaponToPed(ped, weapon, 250, false, true)

    SetPedDropsWeaponsWhenDead(ped, false)

    return ped
end

local function StartKnifeAmbush()
    local cfg = Config and Config.CrazyFans
    local pedModel = PickRandom(cfg and cfg.attackerPeds)
    local attacker = SpawnHostilePedNearPlayer(pedModel, 'WEAPON_KNIFE')
    if not attacker then return end

    local playerPed = PlayerPedId()
    TaskCombatPed(attacker, playerPed, 0, 16)

    lastIncidentAt = NowMs()
end

local function StartDriveBy()
    local cfg = Config and Config.CrazyFans
    local playerPed = PlayerPedId()
    if not playerPed or playerPed == 0 then return end

    local pcoords = GetEntityCoords(playerPed)
    local heading = math.rad(math.random(0, 359))
    local dist = math.random(60, 90)
    local x = pcoords.x + math.cos(heading) * dist
    local y = pcoords.y + math.sin(heading) * dist
    local z = pcoords.z

    local vehName = PickRandom(cfg and cfg.driveByVehicles) or 'asea'
    local vehModel = GetHashKey(vehName)
    if not IsModelInCdimage(vehModel) or not IsModelValid(vehModel) then
        vehModel = GetHashKey('asea')
    end

    RequestModel(vehModel)
    while not HasModelLoaded(vehModel) do
        Wait(10)
    end

    local _, groundZ = GetGroundZFor_3dCoord(x, y, z + 50.0, false)
    if groundZ and groundZ > 0.0 then z = groundZ end

    local vehicle = CreateVehicle(vehModel, x, y, z, 0.0, true, true)
    if not vehicle or vehicle == 0 then return end

    SetEntityAsMissionEntity(vehicle, true, true)

    local pedModel = GetHashKey(PickRandom(cfg and cfg.attackerPeds) or 'a_m_y_soucent_02')
    RequestModel(pedModel)
    while not HasModelLoaded(pedModel) do
        Wait(10)
    end

    local driver = CreatePedInsideVehicle(vehicle, 4, pedModel, -1, true, false)
    local shooter = CreatePedInsideVehicle(vehicle, 4, pedModel, 0, true, false)

    if driver and driver ~= 0 then
        SetBlockingOfNonTemporaryEvents(driver, true)
        SetPedCombatAttributes(driver, 46, true)
        TaskVehicleDriveToCoord(driver, vehicle, pcoords.x, pcoords.y, pcoords.z, 30.0, 0, vehModel, 786603, 5.0, true)
    end

    if shooter and shooter ~= 0 then
        SetBlockingOfNonTemporaryEvents(shooter, true)
        GiveWeaponToPed(shooter, GetHashKey('WEAPON_MICROSMG'), 300, false, true)
        SetPedCombatAttributes(shooter, 46, true)
        TaskCombatPed(shooter, playerPed, 0, 16)
    end

    -- Cleanup after ~45s
    CreateThread(function()
        Wait(45000)
        if DoesEntityExist(shooter) then DeleteEntity(shooter) end
        if DoesEntityExist(driver) then DeleteEntity(driver) end
        if DoesEntityExist(vehicle) then DeleteEntity(vehicle) end
    end)

    lastIncidentAt = NowMs()
end

local function ScheduleBuyerTrap()
    pendingBuyerTrap = true
    lastIncidentAt = NowMs()
end

local function TryTriggerIncident()
    if not CanTriggerIncident() then return end

    GetPlayerTierKey(function(tierKey)
        if not tierKey or tierKey == '' then return end

        local cfg = Config and Config.CrazyFans
        local chance = cfg and cfg.chanceByTier and tonumber(cfg.chanceByTier[tierKey])
        chance = chance or 0
        if chance <= 0 then return end

        if math.random() > chance then
            return
        end

        local line = PickRandom(cfg.warningLines) or 'Something feels off...'
        Notify(('New text: %s'):format(line), 'error')

        local picked = PickWeighted(cfg.types) or { key = 'knife' }
        if picked.key == 'driveby' then
            StartDriveBy()
        elseif picked.key == 'buyer_trap' then
            ScheduleBuyerTrap()
        else
            StartKnifeAmbush()
        end
    end)
end

RegisterNetEvent('stoney-studio:client:cdSaleSuccess', function(_payload)
    -- Trigger chances on *successful* sales.
    TryTriggerIncident()
end)

RegisterNetEvent('stoney-studio:client:buyerSpawned', function(ped)
    if not pendingBuyerTrap then return end
    if not ped or not DoesEntityExist(ped) then return end

    pendingBuyerTrap = false

    -- Turn the buyer into an attacker after they get close.
    SetEntityInvincible(ped, false)
    SetPedDropsWeaponsWhenDead(ped, false)
    GiveWeaponToPed(ped, GetHashKey('WEAPON_PISTOL'), 90, false, true)

    CreateThread(function()
        local playerPed = PlayerPedId()
        local timeoutAt = NowMs() + 20000
        while DoesEntityExist(ped) and NowMs() < timeoutAt do
            local d = #(GetEntityCoords(ped) - GetEntityCoords(playerPed))
            if d <= 6.0 then
                Notify('The "buyer" reaches for something...', 'error')
                TaskCombatPed(ped, playerPed, 0, 16)
                return
            end
            Wait(250)
        end
    end)
end)
