local QBCore = exports['qb-core']:GetCoreObject()

local guards = {} -- [id] = { ped, stash, name }
local guardMode = 'follow' -- 'follow' | 'standby'
local guardVehicle = 0
local lastDriveCmdAt = 0

local function IsPlayerOutside()
    local ped = PlayerPedId()
    if not ped or ped == 0 then return false end
    return GetInteriorFromEntity(ped) == 0
end

local function Cleanup()
    for _, g in pairs(guards) do
        local ped = g and g.ped
        if ped and DoesEntityExist(ped) then
            DeleteEntity(ped)
        end
    end

    if guardVehicle and guardVehicle ~= 0 and DoesEntityExist(guardVehicle) then
        DeleteEntity(guardVehicle)
    end
    guardVehicle = 0

    guards = {}
    guardMode = 'follow'
end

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

local function SpawnBodyguard(modelName, weaponName, spawnCoords, spawnHeading)
    local playerPed = PlayerPedId()
    if not playerPed or playerPed == 0 then return nil end

    local coords = spawnCoords or GetEntityCoords(playerPed)
    local heading = spawnHeading or GetEntityHeading(playerPed)

    local model = GetHashKey(modelName or 's_m_m_security_01')
    if not IsModelInCdimage(model) or not IsModelValid(model) then
        model = GetHashKey('s_m_m_security_01')
    end

    if not LoadModel(model) then
        model = GetHashKey('s_m_m_security_01')
        if not LoadModel(model) then return nil end
    end

    local ped = CreatePed(4, model, coords.x + 1.0, coords.y + 1.0, coords.z, heading, true, true)
    if not ped or ped == 0 then return nil end

    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedFleeAttributes(ped, 0, 0)

    local weapon = GetHashKey(weaponName or 'WEAPON_PISTOL')
    GiveWeaponToPed(ped, weapon, 250, false, true)

    -- Default gear / armor
    SetPedArmour(ped, 100)

    SetPedCombatAttributes(ped, 46, true)
    SetPedCombatRange(ped, 2)
    SetPedCombatMovement(ped, 2)

    SetPedAsGroupMember(ped, GetPedGroupIndex(playerPed))

    return ped
end

local function EnsureGuardVehicleUnlocked(vehicle)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then return end
    SetVehicleDoorsLocked(vehicle, 0)
    SetVehicleDoorsLockedForAllPlayers(vehicle, false)
    SetVehicleEngineOn(vehicle, true, true, false)
    SetVehicleUndriveable(vehicle, false)
end

local function GetWaypointCoords()
    local blip = GetFirstBlipInfoId(8) -- 8 = waypoint
    if blip and blip ~= 0 and DoesBlipExist(blip) then
        return GetBlipInfoIdCoord(blip)
    end
    return nil
end

local function GetBestGuardPed()
    for _, g in pairs(guards) do
        local ped = g and g.ped
        if ped and DoesEntityExist(ped) and not IsPedDeadOrDying(ped, true) then
            return ped
        end
    end
    return nil
end

local function BodyguardDriveToWaypoint()
    if next(guards) == nil then
        QBCore.Functions.Notify('No bodyguards hired.', 'error')
        return
    end

    local playerPed = PlayerPedId()
    if not IsPedInAnyVehicle(playerPed, false) then
        QBCore.Functions.Notify('Get in a vehicle first.', 'error')
        return
    end

    local wp = GetWaypointCoords()
    if not wp then
        QBCore.Functions.Notify('Set a waypoint first.', 'error')
        return
    end

    local veh = GetVehiclePedIsIn(playerPed, false)
    if veh == 0 or not DoesEntityExist(veh) then return end

    -- If player is driving, move them to a passenger seat so bodyguard can drive.
    if GetPedInVehicleSeat(veh, -1) == playerPed then
        local targetSeat = nil
        for seat = 0, 2 do
            if IsVehicleSeatFree(veh, seat) then
                targetSeat = seat
                break
            end
        end
        if not targetSeat then
            QBCore.Functions.Notify('No passenger seat available.', 'error')
            return
        end
        TaskWarpPedIntoVehicle(playerPed, veh, targetSeat)
        Wait(100)
    end

    local guardPed = GetBestGuardPed()
    if not guardPed then
        QBCore.Functions.Notify('No bodyguards available.', 'error')
        return
    end

    if not IsVehicleSeatFree(veh, -1) and GetPedInVehicleSeat(veh, -1) ~= guardPed then
        QBCore.Functions.Notify('Driver seat is occupied.', 'error')
        return
    end

    -- Put bodyguard in driver seat.
    if GetPedInVehicleSeat(veh, -1) ~= guardPed then
        TaskEnterVehicle(guardPed, veh, 8000, -1, 2.0, 1, 0)
        local waited = 0
        while waited < 40 and GetPedInVehicleSeat(veh, -1) ~= guardPed do
            Wait(100)
            waited = waited + 1
        end
        if GetPedInVehicleSeat(veh, -1) ~= guardPed then
            TaskWarpPedIntoVehicle(guardPed, veh, -1)
        end
    end

    -- Drive to waypoint similar to taxi behavior.
    ClearPedTasks(guardPed)
    TaskVehicleDriveToCoordLongrange(guardPed, veh, wp.x, wp.y, wp.z, 25.0, 786603, 5.0)
    QBCore.Functions.Notify('Bodyguard is driving to your waypoint.', 'success')
end

local function FollowLoop()
    CreateThread(function()
        while next(guards) ~= nil do
            local playerPed = PlayerPedId()
            local playerVeh = IsPedInAnyVehicle(playerPed, false) and GetVehiclePedIsIn(playerPed, false) or 0

            if guardMode == 'follow' and playerVeh == 0 then
                for _, g in pairs(guards) do
                    local ped = g and g.ped
                    if ped and DoesEntityExist(ped) then
                        if not IsPedDeadOrDying(ped, true) then
                            if not IsPedInGroup(ped) then
                                SetPedAsGroupMember(ped, GetPedGroupIndex(playerPed))
                            end
                            -- If player is on foot, ensure guards exit any escort vehicle.
                            if guardVehicle ~= 0 and DoesEntityExist(guardVehicle) and IsPedInVehicle(ped, guardVehicle, false) then
                                TaskLeaveVehicle(ped, guardVehicle, 0)
                                Wait(250)
                            end
                            TaskFollowToOffsetOfEntity(ped, playerPed, 0.0, -1.5, 0.0, 3.0, -1, 2.5, true)
                            local dist = #(GetEntityCoords(ped) - GetEntityCoords(playerPed))
                            if dist > 25.0 then
                                TaskGoToEntity(ped, playerPed, -1, 2.0, 3.0, 0, 0)
                            end
                        end
                    end
                end
            end
            Wait(4000)
        end
    end)
end

local function VehicleAssistLoop()
    CreateThread(function()
        local lastFollowOrder = 0
        while next(guards) ~= nil do
            local playerPed = PlayerPedId()
            local playerVeh = IsPedInAnyVehicle(playerPed, false) and GetVehiclePedIsIn(playerPed, false) or 0

            if playerVeh ~= 0 and DoesEntityExist(playerVeh) then
                if guardVehicle and guardVehicle ~= 0 and DoesEntityExist(guardVehicle) then
                    EnsureGuardVehicleUnlocked(guardVehicle)
                    local driver = GetPedInVehicleSeat(guardVehicle, -1)
                    if not driver or driver == 0 or IsPedDeadOrDying(driver, true) then
                        local best = GetBestGuardPed()
                        if best and DoesEntityExist(best) then
                            ClearPedTasks(best)
                            SetPedKeepTask(best, true)
                            SetPedCanBeDraggedOut(best, false)
                            SetPedStayInVehicleWhenJacked(best, true)
                            TaskWarpPedIntoVehicle(best, guardVehicle, -1)
                            driver = best
                        end
                    end

                    -- Get other guards into the escort vehicle if nearby
                    for _, g in pairs(guards) do
                        local ped = g and g.ped
                        if ped and DoesEntityExist(ped) and not IsPedDeadOrDying(ped, true) then
                            if IsPedInGroup(ped) then
                                RemovePedFromGroup(ped)
                            end
                            if not IsPedInVehicle(ped, guardVehicle, false) then
                                EnsureGuardVehicleUnlocked(guardVehicle)
                                local pedCoords = GetEntityCoords(ped)
                                local vehCoords = GetEntityCoords(guardVehicle)
                                if #(pedCoords - vehCoords) < 25.0 then
                                    for seat = 0, 2 do
                                        if IsVehicleSeatFree(guardVehicle, seat) then
                                            ClearPedTasks(ped)
                                            SetPedKeepTask(ped, true)
                                            TaskEnterVehicle(ped, guardVehicle, 8000, seat, 2.0, 1, 0)
                                            break
                                        end
                                    end
                                end
                            end
                        end
                    end

                    if driver and driver ~= 0 and DoesEntityExist(driver) then
                        local now = GetGameTimer()
                        if now - lastFollowOrder > 2000 then
                            lastFollowOrder = now
                            SetDriverAbility(driver, 1.0)
                            SetDriverAggressiveness(driver, 0.0)
                            TaskVehicleFollow(driver, guardVehicle, playerVeh, 25.0, 786603, 10.0)
                        end
                    end
                else
                    -- Fallback: let guards hop into player vehicle
                    for _, g in pairs(guards) do
                        local ped = g and g.ped
                        if ped and DoesEntityExist(ped) and not IsPedDeadOrDying(ped, true) then
                            if not IsPedInVehicle(ped, playerVeh, false) then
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
                end
            end

            Wait(1500)
        end
    end)
end

local function SetStandbyMode(enabled)
    enabled = enabled == true
    if enabled then
        guardMode = 'standby'
        for _, g in pairs(guards) do
            local ped = g and g.ped
            if ped and DoesEntityExist(ped) and not IsPedDeadOrDying(ped, true) then
                ClearPedTasks(ped)
                TaskStandStill(ped, -1)
            end
        end
        QBCore.Functions.Notify('Bodyguards: Standby', 'primary')
    else
        guardMode = 'follow'
        QBCore.Functions.Notify('Bodyguards: Recall', 'success')
    end
end

RegisterCommand('bgstandby', function()
    if next(guards) == nil then
        QBCore.Functions.Notify('No bodyguards hired.', 'error')
        return
    end
    SetStandbyMode(true)
end, false)

RegisterCommand('bgrecall', function()
    if next(guards) == nil then
        QBCore.Functions.Notify('No bodyguards hired.', 'error')
        return
    end
    SetStandbyMode(false)
end, false)

-- Bodyguard driver controls
RegisterCommand('bodyguarddriver', function()
    BodyguardDriveToWaypoint()
end, false)

-- Common misspelling alias
RegisterCommand('bodygaurddriver', function()
    BodyguardDriveToWaypoint()
end, false)

local function ThreatDefenseLoop()
    CreateThread(function()
        while next(guards) ~= nil do
            local cfg = Config and Config.Bodyguards
            local scanMs = (cfg and tonumber(cfg.threatScanMs)) or 1000
            if scanMs < 250 then scanMs = 250 end
            if scanMs > 5000 then scanMs = 5000 end

            local playerPed = PlayerPedId()
            if playerPed and playerPed ~= 0 then
                local pcoords = GetEntityCoords(playerPed)
                local maxDist = (cfg and tonumber(cfg.threatDetectDistance)) or 35.0
                if maxDist < 5.0 then maxDist = 5.0 end
                if maxDist > 80.0 then maxDist = 80.0 end

                local allowPlayers = (cfg and cfg.defendAgainstPlayers == true) or false

                local attacker = nil
                local peds = GetGamePool('CPed')
                for _, ped in ipairs(peds) do
                    if ped and ped ~= playerPed and DoesEntityExist(ped) then
                        if not IsPedDeadOrDying(ped, true) then
                            local isPlayer = IsPedAPlayer(ped)
                            if allowPlayers or (not isPlayer) then
                                local d = #(GetEntityCoords(ped) - pcoords)
                                if d <= maxDist then
                                    if IsPedInCombat(ped, playerPed) then
                                        attacker = ped
                                        break
                                    end
                                    if IsPedShooting(ped) and HasEntityClearLosToEntity(ped, playerPed, 17) then
                                        attacker = ped
                                        break
                                    end
                                end
                            end
                        end
                    end
                end

                if attacker and DoesEntityExist(attacker) then
                    for _, g in pairs(guards) do
                        local gp = g and g.ped
                        if gp and DoesEntityExist(gp) and not IsPedDeadOrDying(gp, true) then
                            if not IsPedInCombat(gp, attacker) then
                                ClearPedTasks(gp)
                                TaskCombatPed(gp, attacker, 0, 16)
                            end
                        end
                    end
                end
            end

            Wait(scanMs)
        end
    end)
end

local function GetNearestGuard(maxDist)
    maxDist = tonumber(maxDist) or 3.0
    local playerPed = PlayerPedId()
    local pcoords = GetEntityCoords(playerPed)

    local best = nil
    local bestDist = nil

    for _, g in pairs(guards) do
        local ped = g and g.ped
        if ped and DoesEntityExist(ped) and not IsPedDeadOrDying(ped, true) then
            local d = #(GetEntityCoords(ped) - pcoords)
            if d <= maxDist and (not bestDist or d < bestDist) then
                best = g
                bestDist = d
            end
        end
    end

    return best
end

local function OpenNearestGuardStash()
    local cfg = Config and Config.Bodyguards
    if not cfg or cfg.enabled ~= true then
        QBCore.Functions.Notify('Bodyguards are disabled.', 'error')
        return
    end

    local g = GetNearestGuard(5.0)
    if not g or not g.stash or g.stash == '' then
        QBCore.Functions.Notify('No bodyguard nearby.', 'error')
        return
    end

    local stashId = g.stash
    if not stashId or stashId == '' then
        QBCore.Functions.Notify('No bodyguard stash available.', 'error')
        return
    end

    if GetResourceState('qs-inventory') == 'started' then
        TriggerServerEvent('inventory:server:OpenInventory', 'stash', stashId, {
            label = (g.name or 'Bodyguard') .. ' (Bodyguard)',
            slots = tonumber(cfg.stashSlots) or 20,
            maxweight = tonumber(cfg.stashMaxWeight) or 20000,
        })
        TriggerEvent('inventory:client:SetCurrentStash', stashId)
    else
        TriggerServerEvent('qb-inventory:server:openStash', stashId, {
            label = (g.name or 'Bodyguard') .. ' (Bodyguard)',
            slots = tonumber(cfg.stashSlots) or 20,
            maxweight = tonumber(cfg.stashMaxWeight) or 20000,
        })
    end
end

local function GetGuardByPed(ped)
    if not ped or ped == 0 then return nil end
    for _, g in pairs(guards) do
        if g and g.ped == ped then
            return g
        end
    end
    return nil
end

local function OpenGuardStash(guard)
    if not guard then
        QBCore.Functions.Notify('No bodyguard nearby.', 'error')
        return
    end
    local cfg = Config and Config.Bodyguards
    if not cfg or cfg.enabled ~= true then
        QBCore.Functions.Notify('Bodyguards are disabled.', 'error')
        return
    end

    local stashId = guard.stash
    if not stashId or stashId == '' then
        QBCore.Functions.Notify('No bodyguard stash available.', 'error')
        return
    end

    if GetResourceState('qs-inventory') == 'started' then
        TriggerServerEvent('inventory:server:OpenInventory', 'stash', stashId, {
            label = (guard.name or 'Bodyguard') .. ' (Bodyguard)',
            slots = tonumber(cfg.stashSlots) or 20,
            maxweight = tonumber(cfg.stashMaxWeight) or 20000,
        })
        TriggerEvent('inventory:client:SetCurrentStash', stashId)
    else
        TriggerServerEvent('qb-inventory:server:openStash', stashId, {
            label = (guard.name or 'Bodyguard') .. ' (Bodyguard)',
            slots = tonumber(cfg.stashSlots) or 20,
            maxweight = tonumber(cfg.stashMaxWeight) or 20000,
        })
    end
end

RegisterNetEvent('stoney-studio:client:openBodyguardStash', function(data)
    local ped = data and data.entity
    local guard = GetGuardByPed(ped) or GetNearestGuard(5.0)
    OpenGuardStash(guard)
end)

local function AddGuardTarget(ped)
    if GetResourceState('qb-target') ~= 'started' then return end
    if not ped or ped == 0 then return end

    exports['qb-target']:AddTargetEntity(ped, {
        options = {
            {
                type = 'client',
                event = 'stoney-studio:client:openBodyguardStash',
                icon = 'fas fa-box-open',
                label = 'Open Bodyguard Inventory',
            }
        },
        distance = 2.0,
    })
end

RegisterCommand('hirebodyguard', function()
    local cfg = Config and Config.Bodyguards
    if not cfg or cfg.enabled ~= true then
        QBCore.Functions.Notify('Bodyguards are disabled.', 'error')
        return
    end

    TriggerServerEvent('stoney-studio:server:hireBodyguard')
end, false)

RegisterCommand('dismissbodyguard', function()
    Cleanup()
    QBCore.Functions.Notify('Bodyguard dismissed.', 'primary')
end, false)

RegisterNetEvent('stoney-studio:client:spawnBodyguards', function(payload)
    local cfg = Config and Config.Bodyguards
    if not cfg or cfg.enabled ~= true then return end

    local delayed = payload and payload.delayed == true
    if delayed then
        QBCore.Functions.Notify("I'll be to you shortly.", 'primary')
        local delaySeconds = tonumber(cfg.assistantArrivalDelaySeconds) or 30
        if delaySeconds < 0 then delaySeconds = 0 end
        Wait(delaySeconds * 1000)

        if not IsPlayerOutside() then
            QBCore.Functions.Notify('Step outside and I will meet you there.', 'primary')
            local timeoutSeconds = tonumber(cfg.outsideWaitTimeoutSeconds) or 180
            if timeoutSeconds < 10 then timeoutSeconds = 10 end
            if timeoutSeconds > 600 then timeoutSeconds = 600 end

            local waited = 0
            while waited < timeoutSeconds and not IsPlayerOutside() do
                Wait(1000)
                waited = waited + 1
            end

            if not IsPlayerOutside() then
                QBCore.Functions.Notify('I could not reach you. Step outside and try again.', 'error')
                return
            end
        end
    end

    Cleanup()

    local guardList = payload and payload.guards

    local function spawnArrivalVehicle(vehicleName)
        local playerPed = PlayerPedId()
        local pcoords = GetEntityCoords(playerPed)

        local heading = math.rad(math.random(0, 359))
        local dist = math.random(60, 90)
        local x = pcoords.x + math.cos(heading) * dist
        local y = pcoords.y + math.sin(heading) * dist
        local z = pcoords.z

        local vehModel = GetHashKey(vehicleName or '')
        if not IsModelInCdimage(vehModel) or not IsModelValid(vehModel) then
            vehModel = GetHashKey('baller')
        end

        if not LoadModel(vehModel) then
            vehModel = GetHashKey('baller')
            if not LoadModel(vehModel) then return 0 end
        end

        local _, groundZ = GetGroundZFor_3dCoord(x, y, z + 50.0, false)
        if groundZ and groundZ > 0.0 then z = groundZ end

        local vehicle = CreateVehicle(vehModel, x, y, z, 0.0, true, true)
        if not vehicle or vehicle == 0 then return 0 end
        SetEntityAsMissionEntity(vehicle, true, true)

        -- Set a unique plate early so keys scripts can register it.
        local plate = ('BG%05d'):format(math.random(0, 99999))
        SetVehicleNumberPlateText(vehicle, plate)

        -- Unlock and make usable by the player
        SetVehicleDoorsLocked(vehicle, 1)
        SetVehicleDoorsLockedForAllPlayers(vehicle, false)
        SetVehicleDoorsLockedForPlayer(vehicle, PlayerId(), false)
        SetVehicleHasBeenOwnedByPlayer(vehicle, true)
        SetVehicleNeedsToBeHotwired(vehicle, false)

        -- Give the player keys (qb-vehiclekeys).
        CreateThread(function()
            Wait(250)
            local currentPlate = GetVehicleNumberPlateText(vehicle)
            if currentPlate and currentPlate ~= '' then
                TriggerServerEvent('qb-vehiclekeys:server:AcquireVehicleKeys', currentPlate)
            end
        end)

        SetVehicleEngineOn(vehicle, true, true, false)
        return vehicle
    end

    local vehicleModelName = nil
    if type(guardList) == 'table' and #guardList > 0 then
        vehicleModelName = guardList[1] and guardList[1].vehicleModel or nil
    end
    if type(vehicleModelName) ~= 'string' or vehicleModelName == '' then
        vehicleModelName = nil
    end

    if vehicleModelName then
        guardVehicle = spawnArrivalVehicle(vehicleModelName)
    end
    if type(guardList) ~= 'table' or #guardList == 0 then
        local count = (payload and tonumber(payload.count)) or tonumber(cfg.count) or 1
        if count < 1 then count = 1 end
        if count > 3 then count = 3 end

        for i = 1, count do
            local ped = SpawnBodyguard(cfg.model, cfg.weapon)
            if ped then
                guards[i] = { ped = ped, stash = nil, name = ('Bodyguard #%d'):format(i) }
                AddGuardTarget(ped)
            end
        end
    else
        for idx, g in ipairs(guardList) do
            local id = tonumber(g.id) or (#guards + 1)

            local ped = nil
            if guardVehicle ~= 0 and DoesEntityExist(guardVehicle) then
                local modelHash = GetHashKey(g.model or cfg.model or 's_m_m_security_01')
                if not LoadModel(modelHash) then
                    modelHash = GetHashKey('s_m_m_security_01')
                    if not LoadModel(modelHash) then
                        ped = nil
                    end
                end
                if modelHash and HasModelLoaded(modelHash) then
                    local seat = 0
                    if idx == 1 then
                        seat = -1
                    elseif idx == 2 then
                        seat = 0
                    elseif idx == 3 then
                        seat = 1
                    else
                        seat = 2
                    end
                    ped = CreatePedInsideVehicle(guardVehicle, 4, modelHash, seat, true, false)
                    if ped and ped ~= 0 then
                        SetEntityAsMissionEntity(ped, true, true)
                        SetBlockingOfNonTemporaryEvents(ped, true)
                        SetPedFleeAttributes(ped, 0, 0)
                        local weapon = GetHashKey(g.weapon or cfg.weapon or 'WEAPON_PISTOL')
                        GiveWeaponToPed(ped, weapon, 250, false, true)
                        SetPedArmour(ped, 100)
                        SetPedCombatAttributes(ped, 46, true)
                        SetPedCombatRange(ped, 2)
                        SetPedCombatMovement(ped, 2)
                        SetPedAsGroupMember(ped, GetPedGroupIndex(PlayerPedId()))
                    else
                        ped = nil
                    end
                end
            end

            if not ped then
                ped = SpawnBodyguard(g.model or cfg.model, g.weapon or cfg.weapon)
            end

            if ped then
                guards[id] = {
                    ped = ped,
                    stash = tostring(g.stash or ''),
                    name = tostring(g.name or ('Bodyguard #%d'):format(id)),
                }
                AddGuardTarget(ped)
            end
        end
    end

    if next(guards) ~= nil then
        QBCore.Functions.Notify('Bodyguard hired.', 'success')

        -- If they arrived by vehicle, drive near the player and then disembark.
        if guardVehicle and guardVehicle ~= 0 and DoesEntityExist(guardVehicle) then
            local driver = GetPedInVehicleSeat(guardVehicle, -1)
            if driver and driver ~= 0 and DoesEntityExist(driver) then
                local playerPed = PlayerPedId()
                local pcoords = GetEntityCoords(playerPed)
                TaskVehicleDriveToCoord(driver, guardVehicle, pcoords.x, pcoords.y, pcoords.z, 25.0, 0, GetEntityModel(guardVehicle), 786603, 5.0, true)

                CreateThread(function()
                    local arrived = false
                    local waited = 0
                    while not arrived and waited < 120 do
                        Wait(1000)
                        waited = waited + 1
                        if not DoesEntityExist(guardVehicle) then break end
                        local pc = GetEntityCoords(PlayerPedId())
                        local vc = GetEntityCoords(guardVehicle)
                        if #(vc - pc) <= 12.0 then
                            arrived = true
                            break
                        end
                    end

                    if arrived and DoesEntityExist(guardVehicle) then
                                -- Everyone out and follow on foot (vehicle will be used when you drive).
                                for _, g in pairs(guards) do
                                    local ped = g and g.ped
                                    if ped and DoesEntityExist(ped) and IsPedInVehicle(ped, guardVehicle, false) then
                                        TaskLeaveVehicle(ped, guardVehicle, 0)
                                    end
                                end
                                Wait(1500)
                                guardMode = 'follow'
                    end
                end)
            end
        end

        FollowLoop()
        VehicleAssistLoop()
        ThreatDefenseLoop()
    else
        QBCore.Functions.Notify('Could not spawn bodyguard.', 'error')
    end
end)

-- Allow passenger/backseat quick drive with E
CreateThread(function()
    while true do
        if next(guards) ~= nil then
            local playerPed = PlayerPedId()
            if IsPedInAnyVehicle(playerPed, false) then
                local veh = GetVehiclePedIsIn(playerPed, false)
                if veh ~= 0 and DoesEntityExist(veh) and GetPedInVehicleSeat(veh, -1) ~= playerPed then
                    if IsControlJustReleased(0, 38) then -- E
                        local now = GetGameTimer()
                        if now - lastDriveCmdAt > 1000 then
                            lastDriveCmdAt = now
                            BodyguardDriveToWaypoint()
                        end
                    end
                    Wait(0)
                else
                    Wait(200)
                end
            else
                Wait(500)
            end
        else
            Wait(1000)
        end
    end
end)

AddEventHandler('QBCore:Client:OnPlayerUnload', function()
    Cleanup()
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then
        Cleanup()
    end
end)
