-- One server-side bundle per Basic Claw. Only loaded by the solo Studio test.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage")
local Layout = require(Shared.StoreLayout)
local Art = require(script.Parent.TestClawVisuals)
local island = workspace.MachineTestIsland
local store = island.TestStore
local items = store:WaitForChild("Furnishings")
local display = island.BasicClaw
local Stock = {}

-- Positions relative to the top of the bed. Leave the prize chute clear.
local slots = {
    {-1.32,-.72,"FF8EAB"}, {-.05,.16,"FFCB5C"}, {1.32,.38,"82EAD2"},
    {-1.3,1.39,"BA92FF"}, {.03,1.43,"7CC9FF"}, {1.34,1.52,"FFA071"},
    {-.23,-1.55,"FFBED7"}, {-1.47,-1.75,"9CF1A7"},
}

local refill = Instance.new("RemoteEvent")
refill.Name = "TestClawPack"
refill:SetAttribute("Capacity",#slots)
local template = Instance.new("Model")
template.Name = "PlushPack"
template.WorldPivot = CFrame.identity
for i,slot in slots do
    local bear = Art.bear(template,Color3.fromHex(slot[3]),
        CFrame.new(slot[1],.5,slot[2])*CFrame.Angles(0,math.sin(i)*.26,0))
    bear.Name = "Bear"..i
end
template.Parent = refill

local function valid(m)
    return m:IsA("Model") and m.Name=="BasicClaw" and m:FindFirstChild("Prizes")~=nil
        and m:FindFirstChild("Claw")~=nil and m:FindFirstChild("Cabinet")~=nil
end

function Stock.owns(player,m)
    return m.Parent==items and m:GetAttribute("OwnerUserId")==player.UserId and valid(m)
end

local function count(m)
    local bag = m.Prizes:FindFirstChild("PlushPack")
    local n = if bag then #bag:GetChildren() else 0
    m:SetAttribute("PlushCount",n)
    local cap = m.Cabinet["Top case"]
    local label = cap:FindFirstChild("OutOfPrizes")
    if n==0 and not label then
        label = Instance.new("BillboardGui")
        label.Name, label.Size = "OutOfPrizes",UDim2.fromOffset(155,30)
        label.StudsOffsetWorldSpace = Vector3.new(0,.93,0)
        label.MaxDistance, label.AlwaysOnTop = 40,true
        local title = Instance.new("TextLabel")
        title.Size, title.Text = UDim2.fromScale(1,1),"EMPTY  •  Build to refill"
        title.TextSize, title.Font = 13,Enum.Font.GothamBold
        title.TextColor3, title.BackgroundColor3 = Color3.fromHex("FFE6AB"),Color3.fromHex("482B24")
        Instance.new("UICorner",title).CornerRadius=UDim.new(0,9)
        title.Parent, label.Parent = label,cap
    elseif n>0 and label then
        label:Destroy()
    end
    return n
end

local function fill(m)
    local old = m.Prizes:FindFirstChild("PlushPack")
    if old and #old:GetChildren()>=#slots then return false,"Already full" end
    local bed = m.Cabinet["Prize bed"]
    local pack = template:Clone()
    pack:PivotTo(bed.CFrame*CFrame.new(0,bed.Size.Y/2,0))
    if old then
        -- Keep the bear being lifted and fill only the missing spots.
        for _,bear in pack:GetChildren() do
            if not old:FindFirstChild(bear.Name) then bear.Parent=old end
        end
        pack:Destroy()
    else
        pack.Parent = m.Prizes
    end
    count(m)
    return true,"Loaded  "..#slots.." / "..#slots.."  plushies"
end

local function setup(m)
    if not valid(m) then return end
    if m:GetAttribute("Tier")==nil then m:SetAttribute("Tier",1) end
    if not m.Prizes:FindFirstChild("PlushPack") then fill(m) end
end

-- New machines start with one set. Never refill a sold-out machine by scanning it.
items.ChildAdded:Connect(setup)
for _,m in items:GetChildren() do setup(m) end
setup(display)

function Stock.take(m,teddy,scene)
    if not teddy.Parent or teddy.Parent~=m.Prizes:FindFirstChild("PlushPack") then return false end
    teddy.Parent = scene
    if count(m)==0 and m==display then fill(m) end
    return true
end

-- Commit an escape once. Bypass the display's normal automatic restock.
function Stock.emptyAfterEscape(m,pack)
    if not m.Parent or not m:GetAttribute("MasterBusy") or pack.Parent~=m.Prizes then return false end
    pack:ClearAllChildren()
    count(m)
    return true
end

function Stock.candidates(player)
    local choices = {}
    for _,m in items:GetChildren() do
        if Stock.owns(player,m) and (m:GetAttribute("PlushCount") or 0)>0 then
            table.insert(choices,m)
        end
    end
    if display.Parent then table.insert(choices,display) end
    return choices
end

function Stock.choose(m)
    local pack = m.Prizes:FindFirstChild("PlushPack")
    if not pack then return end
    for i=1,#slots do
        local teddy = pack:FindFirstChild("Bear"..i)
        if teddy then return teddy end
    end
end

local last = {}
refill.OnServerEvent:Connect(function(player,id,m)
    if type(id)~="number" or id%1~=0 or id<1 or id>1e9 then return end
    local function reply(ok,text) refill:FireClient(player,id,ok,text) end
    if os.clock()-(last[player] or -1)<.15 then return reply(false,"Try again") end
    last[player]=os.clock()
    if #Players:GetPlayers()~=1 or Layout.store(player)~=store or not Layout.inside(player,store)
        or typeof(m)~="Instance" or not (Stock.owns(player,m) or (m==display and display.Parent==island)) then
        return reply(false,"Select your own claw machine")
    end
    if m:GetAttribute("MasterBusy") then return reply(false,"Wait for the Claw Master") end
    reply(fill(m))
end)
Players.PlayerRemoving:Connect(function(p) last[p]=nil end)
refill.Parent = Shared
return Stock
