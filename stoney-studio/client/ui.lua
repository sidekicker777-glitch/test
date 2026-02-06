local QBCore = exports['qb-core']:GetCoreObject()

local CdPodsEntity = nil

local function StopCdPods()
    if CdPodsEntity and DoesEntityExist(CdPodsEntity) then
        DeleteEntity(CdPodsEntity)
    end
    CdPodsEntity = nil
end

local function StartCdPods()
    local ped = PlayerPedId()
    if not ped or ped == 0 then return end
    if CdPodsEntity and DoesEntityExist(CdPodsEntity) then return end

    local modelName = 'modz_pods'
    local model = GetHashKey(modelName)
    if not model or model == 0 or not IsModelInCdimage(model) then
        return
    end

    RequestModel(model)
    local waited = 0
    while not HasModelLoaded(model) and waited < 2000 do
        Wait(10)
        waited = waited + 10
    end
    if not HasModelLoaded(model) then
        return
    end

    CdPodsEntity = CreateObject(model, 0.0, 0.0, 0.0, true, true, false)
    if not CdPodsEntity or CdPodsEntity == 0 then
        CdPodsEntity = nil
        return
    end

    local boneIndex = GetPedBoneIndex(ped, 31086) -- SKEL_Head
    AttachEntityToEntity(CdPodsEntity, ped, boneIndex, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(model)
end

-- Simple handshake so we don't set focus before the NUI page is loaded.
StoneyStudioNuiReady = StoneyStudioNuiReady or false
StoneyStudioPendingNuiPayload = StoneyStudioPendingNuiPayload or nil

-- More reliable: NUI tells us when it actually displayed something.
StoneyStudioUiShown = StoneyStudioUiShown or false

RegisterNUICallback('nuiReady', function(_, cb)
    StoneyStudioNuiReady = true

    print('[stoney-studio] NUI ready')

    cb('ok')
end)

RegisterNUICallback('uiShown', function(_, cb)
    StoneyStudioUiShown = true
    print('[stoney-studio] NUI shown')
    cb('ok')
end)

RegisterNUICallback('uiClosed', function(_, cb)
    StoneyStudioUiShown = false
    print('[stoney-studio] NUI closed')
    cb('ok')
end)

RegisterNUICallback('nuiError', function(data, cb)
    local msg = (data and (data.message or data.msg)) or 'unknown'
    local src = (data and data.source) or ''
    local line = (data and data.line) or ''
    print(('[stoney-studio] NUI error: %s (%s:%s)'):format(tostring(msg), tostring(src), tostring(line)))
    cb('ok')
end)

RegisterNUICallback('close', function(_, cb)
    -- Release focus and tell the NUI to hide itself
    StoneyStudioOpenToken = (StoneyStudioOpenToken or 0) + 1
    StoneyStudioPendingNuiPayload = nil
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    TriggerEvent('stoney-studio:client:tabletStop')
    StopCdPods()
    StoneyStudioBurnFree = false
    cb('ok')
end)

RegisterNUICallback('closeUI', function(_, cb)
    StoneyStudioOpenToken = (StoneyStudioOpenToken or 0) + 1
    StoneyStudioPendingNuiPayload = nil
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    TriggerEvent('stoney-studio:client:tabletStop')
    StopCdPods()
    StoneyStudioBurnFree = false
    cb('ok')
end)

RegisterNUICallback('cdStopped', function(_, cb)
    StopCdPods()
    SetNuiFocus(false, false)
    SetNuiFocusKeepInput(false)
    cb('ok')
end)

RegisterNUICallback('cdUnfocus', function(_, cb)
    SetNuiFocus(false, false)
    SetNuiFocusKeepInput(false)
    cb('ok')
end)

RegisterNUICallback('burnCD', function(data, cb)
    data = data or {}
    data.freeBurn = (StoneyStudioBurnFree == true)
    TriggerServerEvent('stoney-studio:burnCD', data)
    -- Optionally close the UI after sending the burn request
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    TriggerEvent('stoney-studio:client:tabletStop')
    StopCdPods()
    StoneyStudioBurnFree = false
    cb('ok')
end)

RegisterNetEvent('stoney-studio:playCD', function(link)
    link = tostring(link or '')
    if link == '' then return end

    StartCdPods()

    -- Show NUI (desktop) and open the CD player.
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open' })
    SendNUIMessage({ action = 'playCD', link = link })
end)

RegisterNUICallback('sellCDs', function(_, cb)
    TriggerServerEvent('stoney-studio:sellCDs')
    cb('ok')
end)

RegisterNUICallback('getPopularity', function(_, cb)
    QBCore.Functions.TriggerCallback('stoney-studio:getPopularity', function(data)
        cb(data)
    end)
end)

RegisterNUICallback('getSongs', function(_, cb)
    QBCore.Functions.TriggerCallback('stoney-studio:getSongs', function(data)
        cb(data)
    end)
end)

RegisterNUICallback('getAllSales', function(_, cb)
    QBCore.Functions.TriggerCallback('stoney-studio:getAllSales', function(data)
        cb(data)
    end)
end)

RegisterNUICallback('getReviews', function(_, cb)
    QBCore.Functions.TriggerCallback('stoney-studio:getReviews', function(data)
        cb(data)
    end)
end)

RegisterNUICallback('registerArtist', function(data, cb)
    local artistName = (data and data.name) or ''
    QBCore.Functions.TriggerCallback('stoney-studio:registerArtist', function(result)
        cb(result or { ok = false, message = 'Registration failed' })
    end, artistName)
end)

RegisterNUICallback('convertToVinyl', function(data, cb)
    local title = (data and data.title) or ''
    QBCore.Functions.TriggerCallback('stoney-studio:convertToVinyl', function(result)
        cb(result or { ok = false, message = 'Conversion failed' })
    end, title)
end)

RegisterNUICallback('pickupPlaque', function(data, cb)
    TriggerServerEvent('stoney-studio:pickupPlaque', data)
    cb('ok')
end)

RegisterNUICallback('purchaseLabel', function(_, cb)
    TriggerServerEvent('stoney-studio:purchaseLabel')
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

RegisterNUICallback('getLabel', function(_, cb)
    QBCore.Functions.TriggerCallback('stoney-studio:getLabel', function(data)
        cb(data)
    end)
end)

RegisterNUICallback('signArtist', function(data, cb)
    local serverId = (data and data.serverId) or ''
    QBCore.Functions.TriggerCallback('stoney-studio:signArtist', function(result)
        cb(result or { ok = false, message = 'Sign failed' })
    end, serverId)
end)

RegisterNUICallback('releaseArtist', function(data, cb)
    local owner = (data and data.owner) or ''
    QBCore.Functions.TriggerCallback('stoney-studio:releaseArtist', function(result)
        cb(result or { ok = false, message = 'Release failed' })
    end, owner)
end)

RegisterNUICallback('getMonthlyNews', function(_, cb)
    QBCore.Functions.TriggerCallback('stoney-studio:getMonthlyNews', function(data)
        cb(data)
    end)
end)

RegisterNUICallback('claimMonthlyPlaque', function(data, cb)
    local title = (data and data.title) or ''
    QBCore.Functions.TriggerCallback('stoney-studio:claimMonthlyPlaque', function(result)
        cb(result or { ok = false, message = 'Claim failed' })
    end, title)
end)

RegisterNUICallback('claimYearlyAward', function(data, cb)
    local title = (data and data.title) or ''
    QBCore.Functions.TriggerCallback('stoney-studio:claimYearlyAward', function(result)
        cb(result or { ok = false, message = 'Claim failed' })
    end, title)
end)
