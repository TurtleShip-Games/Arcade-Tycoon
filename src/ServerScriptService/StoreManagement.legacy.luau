-- The server owns the inventory and validates all changes against the current shop.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local Layout = require(Shared:WaitForChild("StoreLayout"))
local remote = Shared:WaitForChild("ManageStore")
local templates = Shared:WaitForChild("StoreProducts")
local last = {}

local function prepare(shop)
    if not shop:FindFirstChild("Furnishings") then
        local folder = Instance.new("Folder")
        folder.Name = "Furnishings"
        folder.Parent = shop
    end
end

for _,plot in workspace.StorePlots:GetChildren() do
    local function added(v)
        if v.Name == "Store" then prepare(v) end
    end
    plot.ChildAdded:Connect(added)
    for _,v in plot:GetChildren() do added(v) end
end

-- Only an unclaimed, solo Studio session may use the island as a temporary interior.
if Run:IsStudio() then
    local test = workspace.MachineTestIsland.TestStore
    prepare(test)
    local function packUp()
        for _,item in test.Furnishings:GetChildren() do
            local owner = Players:GetPlayerByUserId(item:GetAttribute("OwnerUserId"))
            local count = owner and owner:FindFirstChild("Inventory") and owner.Inventory:FindFirstChild(item.Name)
            if count then count.Value += 1 end
            item:Destroy()
        end
    end
    local function watch(player)
        if #Players:GetPlayers()>1 then packUp() end
        player:GetAttributeChangedSignal("PlotId"):Connect(packUp)
    end
    Players.PlayerAdded:Connect(watch)
    Players.PlayerRemoving:Connect(packUp)
    for _,p in Players:GetPlayers() do watch(p) end
end

Players.PlayerRemoving:Connect(function(player) last[player]=nil end)

local function integer(x,max)
    return typeof(x)=="number" and x>=0 and x<=max and x%1==0
end
local function apply(player,shop,action,target,x,z,turn)
    if not shop or shop~=Layout.store(player) then return false,"Select your own store" end
    if not Layout.inside(player,shop) then return false,"Enter your store to edit" end
    local items = shop:FindFirstChild("Furnishings")
    local inv = player:FindFirstChild("Inventory")
    if not items or not inv or not shop:FindFirstChild("Floor") then return false,"Store loading" end
    local key, moving
    if action=="Build" and typeof(target)=="string" then
        key=target
    elseif (action=="Edit" or action=="Delete") and typeof(target)=="Instance"
        and target.Parent==items and target:GetAttribute("OwnerUserId")==player.UserId then
        key=target.Name
        moving=target
    else
        return false,"Select a placed item"
    end
    if not Layout.Products[key] then return false,"Unknown product" end
    local count=inv:FindFirstChild(key)
    if not count then return false,"Inventory unavailable" end
    if action=="Delete" then
        moving:Destroy()
        count.Value += 1
        return true,"Returned to inventory"
    end
    if not moving and count.Value<1 then return false,"None in inventory" end
    local grid=Layout.grid(shop)
    if not integer(x,grid.w) or not integer(z,grid.d) or not integer(turn,3) then return false,"Invalid grid position" end
    local rect=Layout.rect(key,x,z,turn)
    local ok,reason=Layout.check(grid,rect,items,moving)
    if not ok then return false,reason end
    -- No yields between stock/occupancy checks and committing the item.
    local item=moving or templates[key]:Clone()
    item:PivotTo(Layout.pivot(grid,rect,key,turn))
    item:SetAttribute("GridX",x)
    item:SetAttribute("GridZ",z)
    item:SetAttribute("Turn",turn)
    item:SetAttribute("OwnerUserId",player.UserId)
    if not moving then
        count.Value -= 1
        item.ModelStreamingMode=Enum.ModelStreamingMode.Atomic
        item.Parent=items
    end
    return true,if moving then "Moved" else "Placed"
end
remote.OnServerEvent:Connect(function(player,id,...)
    if not integer(id,1e9) then return end
    local now=os.clock()
    if now-(last[player] or -math.huge)<.12 then
        remote:FireClient(player,id,false,"Try again")
        return
    end
    last[player]=now
    local ok,message=apply(player,...)
    remote:FireClient(player,id,ok,message)
end)