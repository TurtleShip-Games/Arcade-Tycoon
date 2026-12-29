-- Shared rules. Coordinates are whole studs from the front-left corner of the usable grid.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Layout = {}
Layout.Products = {
    BasicClaw = {name = "Basic Claw", width = 5, depth = 6, center = CFrame.new(0,0,-.5)},
}
function Layout.store(player)
    local id = player:GetAttribute("PlotId")
    if id then
        local plots = workspace:FindFirstChild("StorePlots")
        local plot = plots and plots:FindFirstChild(string.format("Plot%02d",id))
        if plot and plot:GetAttribute("OwnerUserId") == player.UserId then
            return plot:FindFirstChild("Store")
        end
    elseif RunService:IsStudio() and #Players:GetPlayers()==1 then
        local island = workspace:FindFirstChild("MachineTestIsland")
        return island and island:FindFirstChild("TestStore")
    end
    return nil
end

-- Test the avatar's position in floor-local coordinates on both sides of the street.
function Layout.inside(player,store)
    local character=player.Character
    local root=character and character:FindFirstChild("HumanoidRootPart")
    local humanoid=character and character:FindFirstChildOfClass("Humanoid")
    local floor=store and store:FindFirstChild("Floor")
    if not root or not humanoid or humanoid.Health<=0 or not floor then return false end
    local point=floor.CFrame:PointToObjectSpace(root.Position)
    local height=point.Y-floor.Size.Y/2
    return height>0 and height<13.5
        and math.abs(point.X)<floor.Size.X/2-.8
        and point.Z> -floor.Size.Z/2+.8 and point.Z<floor.Size.Z/2-.8
end

function Layout.grid(store)
    local floor = store.Floor
    -- Leave space for the walls, display windows and entry frame.
    local w,d = math.floor(floor.Size.X)-3,math.floor(floor.Size.Z)-3
    local start = floor.CFrame * CFrame.new(-w/2, floor.Size.Y/2, .5-d/2)
    local blocks = {{x=w/2-4, z=0, w=8,d=4}}
    if store.Name == "TestStore" then
        local fixture = store.Parent:FindFirstChild("BasicClaw")
        if fixture then
            local point = start:PointToObjectSpace(fixture:GetPivot().Position)
            table.insert(blocks,{x=math.floor(point.X-2.5),z=math.floor(point.Z-3.5),w=6,d=7})
        end
    end
    return {start=start,w=w,d=d,blocks=blocks}
end

function Layout.rect(key,x,z,turn)
    local product = Layout.Products[key]
    local w,d = product.width,product.depth
    if turn%2==1 then w,d=d,w end
    return {x=x,z=z,w=w,d=d}
end
function Layout.pivot(grid,rect,key,turn)
    return grid.start * CFrame.new(rect.x+rect.w/2,0,rect.z+rect.d/2)
        * CFrame.Angles(0,math.rad(90*turn),0) * Layout.Products[key].center:Inverse()
end
local function overlap(a,b)
    return a.x < b.x+b.w and b.x < a.x+a.w and a.z < b.z+b.d and b.z < a.z+a.d
end
function Layout.check(grid,r,items,moving)
    if r.x<0 or r.z<0 or r.x+r.w>grid.w or r.z+r.d>grid.d then return false,"Stay inside the grid" end
    for i,b in grid.blocks do
        if overlap(r,b) then return false, if i==1 then "Keep the doorway clear" else "Display area" end
    end
    for _,item in items:GetChildren() do
        if item ~= moving and Layout.Products[item.Name] then
            local x,z,t = item:GetAttribute("GridX"),item:GetAttribute("GridZ"),item:GetAttribute("Turn")
            if x and z and t and overlap(r,Layout.rect(item.Name,x,z,t)) then return false,"Space occupied" end
        end
    end
    for _,plr in Players:GetPlayers() do
        local char = plr.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if root then
            local v = grid.start:PointToObjectSpace(root.Position)
            if v.Y>0 and v.Y<10 and overlap(r,{x=v.X-1,z=v.Z-1,w=2,d=2}) then return false,"Player in the way" end
        end
    end
    return true
end
return Layout