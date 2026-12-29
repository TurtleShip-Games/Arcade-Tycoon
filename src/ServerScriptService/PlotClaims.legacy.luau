-- ServerScriptService.PlotClaims
-- Claims last for this server visit, including character resets.
local Players = game:GetService("Players")
local plots = workspace:WaitForChild("StorePlots")
local storage = game:GetService("ServerStorage")
local template = storage:WaitForChild("StarterShop")
local FRONT_SETBACK = 3
local owned = {}

-- Keep the original sign and its claim connection for the next owner.
local signs = {}
local function claim(player, plot)
    local sign = signs[plot].Frame
    local prompt = sign.ClaimPlot
    if owned[player] or plot:GetAttribute("OwnerUserId") or not prompt.Enabled then return end
    if player.Parent ~= Players then return end
    local character = player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not root or not humanoid or humanoid.Health <= 0 then return end
    if (root.Position - sign.Position).Magnitude > prompt.MaxActivationDistance + 1 then return end

    -- Keep check and assignment synchronous so two players cannot take the same plot.
    local pad = plot.BuildArea
    local depth = template.Floor.Size.Z
    local front = -pad.Size.Z / 2 + FRONT_SETBACK + depth / 2
    local shop = template:Clone()
    shop.Name = "Store"
    shop.StoreSign.Lettering.Caption.Text = player.Name .. "'s Store"
    shop:PivotTo(pad.BuildOrigin.WorldCFrame * CFrame.new(0, 0, front))
    owned[player] = plot
    plot:SetAttribute("OwnerUserId", player.UserId)
    player:SetAttribute("PlotId", plot:GetAttribute("PlotId"))
    prompt.Enabled = false
    signs[plot].Parent = storage
    shop.Parent = plot
end

Players.PlayerRemoving:Connect(function(player)
    local plot = owned[player]
    if not plot then return end
    owned[player] = nil
    local shop = plot:FindFirstChild("Store")
    if shop then shop:Destroy() end
    plot:SetAttribute("OwnerUserId", nil)
    local sign = signs[plot]
    sign.Frame.ClaimPlot.Enabled = true
    sign.Parent = plot
end)

for _, plot in plots:GetChildren() do
    signs[plot] = plot.VacancySign
    plot.VacancySign.Frame.ClaimPlot.Triggered:Connect(function(player)
        claim(player, plot)
    end)
end
