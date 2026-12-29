-- ServerScriptService.Economy | Session balances and inventory.
local Players = game:GetService("Players")
local Tags = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage")
local feedback = Shared:WaitForChild("PurchaseFeedback")
local dollars = require(Shared:WaitForChild("Dollars"))

local Layout = require(Shared:WaitForChild("StoreLayout"))
local STARTING_BALANCE = 500
local BASIC_CLAW_PRICE = 200
local SALE_TAG = "BasicClawForSale"
local lastAttempt = {}
local attachments = {}

local function openWallet(player)
    if not player:FindFirstChild("Inventory") then
        local inventory = Instance.new("Folder")
        inventory.Name = "Inventory"
        for key in Layout.Products do
            local count = Instance.new("IntValue")
            count.Name = key
            count.Value = 0
            count.Parent = inventory
        end
        inventory.Parent = player
    end
    if player:GetAttribute("Dollars") == nil then
        player:SetAttribute("Dollars", STARTING_BALANCE)
    end
end

Players.PlayerAdded:Connect(openWallet)
for _, player in Players:GetPlayers() do openWallet(player) end
Players.PlayerRemoving:Connect(function(player)
    lastAttempt[player] = nil
end)

local function offer(machine)
    if attachments[machine] or not machine:IsDescendantOf(workspace) then return end
    local deck = machine.Controls:FindFirstChild("Screen")
    local target = Instance.new("Attachment")
    target.Name = "PurchasePoint"
    target.Position = Vector3.new(0, 1.45, -.75)
    target.Parent = deck
    attachments[machine] = target

    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "Purchase"
    prompt.ObjectText = "Basic Claw"
    prompt.ActionText = "Buy  ·  " .. dollars(BASIC_CLAW_PRICE)
    prompt.MaxActivationDistance = 8
    prompt.HoldDuration = .45
    -- Third-person cameras can sit behind storefront glass. Distance is checked on the server.
    prompt.RequiresLineOfSight = false
    prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
    prompt.KeyboardKeyCode = Enum.KeyCode.E
    prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
    prompt.Parent = target

    prompt.Triggered:Connect(function(player)
        if player.Parent ~= Players or not prompt.Enabled then return end
        if not machine:IsDescendantOf(workspace) or not machine:HasTag(SALE_TAG) then return end
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if not root or not humanoid or humanoid.Health <= 0 then return end
        if (root.Position - target.WorldPosition).Magnitude > prompt.MaxActivationDistance + 1 then return end
        local now = os.clock()
        if now - (lastAttempt[player] or -math.huge) < .65 then return end
        lastAttempt[player] = now

        -- The server chooses the price, checks funds and deducts without yielding.
        local balance = player:GetAttribute("Dollars")
        if not balance then return end
        if balance < BASIC_CLAW_PRICE then
            feedback:FireClient(player, false, BASIC_CLAW_PRICE - balance)
            return
        end
        local count = player.Inventory.BasicClaw
        player:SetAttribute("Dollars", balance - BASIC_CLAW_PRICE)
        count.Value += 1
        feedback:FireClient(player, true, BASIC_CLAW_PRICE)
    end)
end

Tags:GetInstanceAddedSignal(SALE_TAG):Connect(offer)
Tags:GetInstanceRemovedSignal(SALE_TAG):Connect(function(machine)
    local target = attachments[machine]
    if target then target:Destroy() end
    attachments[machine] = nil
end)
for _, machine in Tags:GetTagged(SALE_TAG) do offer(machine) end
