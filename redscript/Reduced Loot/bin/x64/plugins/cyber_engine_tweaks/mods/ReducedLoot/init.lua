local function readQuery(request, query)
    local candidates = TweakDB:Query(query)
    if type(candidates) ~= "table" then return end

    local count = #candidates
    if count == 0 then return end

    local entries = 0
    for index in pairs(candidates) do
        if type(index) ~= "number" or index < 1 or index > count or index % 1 ~= 0 then return end
        entries = entries + 1
    end
    if entries ~= count then return end

    request.candidates = candidates
    request.count = count
end

registerForEvent("onInit", function()
    local reportedError = false
    ObserveAfter("ReducedLoot.ReducedLootQueryRequest", "Read", function(request, query)
        local ok, err = pcall(readQuery, request, query)
        if not ok and not reportedError then
            reportedError = true
            print("[Reduced Loot] Could not read world loot query: " .. tostring(err))
        end
    end)
end)
