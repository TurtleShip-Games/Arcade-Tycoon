-- StarterGui.MoneyHUD.WalletController (LocalScript)
local player = game:GetService("Players").LocalPlayer
local Shared = game:GetService("ReplicatedStorage")
local dollars = require(Shared:WaitForChild("Dollars"))
local wallet = script.Parent:WaitForChild("Wallet")
local amount = wallet.Card.Amount
local notice = wallet.Notice

-- Match the toolbar's scale while keeping the toolbar centered independently.
local function resize()
    local size = script.Parent.AbsoluteSize
    local wide = size.X >= 600
    local factor = math.min(1, (size.X-20)/(if wide then 878 else 420))
    wallet.AnchorPoint = Vector2.new(1,.5)
    if wide then
        wallet.ResponsiveScale.Scale = factor
        wallet.Position = UDim2.new(.5,-224*factor,1,-18-33*factor)
    else
        -- On narrow phones, keep the wallet clear of the three centered controls.
        wallet.ResponsiveScale.Scale = math.min(.72, factor)
        wallet.Position = UDim2.new(.5,-8,1,-18-66*factor-30)
    end
    notice.Position = UDim2.fromOffset(0,-41)
end
script.Parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
resize()

local function update()
    local value = player:GetAttribute("Dollars")
    amount.Text = if value then dollars(value) else "..."
end
player:GetAttributeChangedSignal("Dollars"):Connect(update)
update()

local purchase = Shared:WaitForChild("Purchase")
local failure = Shared:WaitForChild("Bad_Purchase_Sound")
local ticket = 0
Shared:WaitForChild("PurchaseFeedback").OnClientEvent:Connect(function(paid, value)
    purchase:Stop()
    failure:Stop()
    local sound = if paid then purchase else failure
    sound:Play()
    ticket += 1
    local current = ticket
    notice.Text = if paid then "Purchased   " .. dollars(-value) else "Need " .. dollars(value) .. " more"
    notice.TextColor3 = Color3.fromHex(if paid then "beffdb" else "ffd4c1")
    notice.BackgroundColor3 = Color3.fromHex(if paid then "113b30" else "552a32")
    notice.Visible = true
    task.delay(2.2, function()
        if current == ticket then notice.Visible = false end
    end)
end)
