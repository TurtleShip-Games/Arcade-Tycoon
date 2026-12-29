-- Runs only in a solo Studio session. The existing Economy script owns the wallet.
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end

local Players = game:GetService("Players")
local Pathfinding = game:GetService("PathfindingService")
local Stock = require(script.Parent.TestClawStock)
local Art = require(script.Parent.TestClawVisuals)
local Master = require(script.Parent.TestClawMaster)
local Club = require(script.Parent.TestClawClub)
local island = workspace:WaitForChild("MachineTestIsland")
local platform = island["Test Platform"]["Test floor"]
local floor = island.TestStore.Floor
local display = island.BasicClaw
local V, C = Vector3.new, CFrame.new
local up = Vector3.yAxis
-- Balance settings for the solo prototype. Tier 1 through 5, in percent.
local payout = 25 -- Per completed regular play, including a miss.
local MASTER_PERCENT = 5
local WIN_PERCENT = {75, 60, 45, 30, 15}
local rng = Random.new()
local function machineTier(m)
    local tier = m:GetAttribute("Tier")
    if type(tier)~="number" or tier~=tier then return 1 end
    return math.clamp(math.floor(tier),1,#WIN_PERCENT)
end

local function tester()
    local players = Players:GetPlayers()
    if #players ~= 1 then return end
    local p = players[1]
    if p.Presence ~= Enum.PlayerPresence.Connected or typeof(p:GetAttribute("Dollars")) ~= "number" then return end
    local char = p.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not root or not hum or hum.Health <= 0 then return end
    local pos = platform.CFrame:PointToObjectSpace(root.Position)
    if math.abs(pos.X) <= platform.Size.X/2 and math.abs(pos.Z) <= platform.Size.Z/2
        and pos.Y > 0 and pos.Y < 28 then return p end
end

-- Snapshot relative to the cabinet so moving or rotating it mid-visit is safe.
local function bindClaw(machine,base,teddy)
    local claw = machine.Claw
    local bearHome = teddy:GetPivot()
    local button, motor, cable = machine.Controls["Push button"], claw["Claw motor"], claw.Cable
    local home, buttonHome, cableSize = motor.Position, button.CFrame, cable.Size
    local original = {}
    for _,p in claw:GetChildren() do
        if p:IsA("BasePart") then original[p] = p.CFrame end
    end

    -- Use the machine's original transforms on every frame so repeated visits never drift.
    local function moveClaw(center, grip)
        local delta = center - home
        local slide = V(delta.X,0,delta.Z)
        for p,cf in original do
            local name = p.Name
            if name == "Runner" then continue end
            if name == "Guide rail" then
                p.CFrame = cf + base.LookVector*base.LookVector:Dot(slide)
            elseif name == "Carriage" or name == "Carriage stripe" or name == "Cable drum" then
                p.CFrame = cf + slide
            elseif p == cable then
                p.Size = cableSize - V(delta.Y,0,0)
                p.CFrame = cf + slide + up*delta.Y*.5
            else
                local radial = (cf.Position - home)*V(1,0,1)
                local offset = cf
                if grip > 0 and radial.Magnitude > .25 then
                    local hinge = home + radial.Unit*.21 - up*.04
                    local axis = up:Cross(radial.Unit)
                    offset = C(hinge)*CFrame.fromAxisAngle(axis,grip*.32)*C(-hinge)*cf
                end
                p.CFrame = offset + delta
            end
        end
    end

    local function reset()
        if not machine.Parent then return end
        local transform = machine:GetPivot()*base:Inverse()
        for p,cf in original do
            if p.Parent then p.CFrame = transform*cf end
        end
        cable.Size, button.CFrame = cableSize, transform*buttonHome
        if teddy:IsDescendantOf(machine) then teddy:PivotTo(transform*bearHome) end
    end
    return moveClaw,reset
end

local door = floor.CFrame * V(0,floor.Size.Y/2,-floor.Size.Z/2)
local outside = door + floor.CFrame.LookVector*6 - up*.3
local inside = door - floor.CFrame.LookVector*5

-- Plan through the aisle, then step up to the controls. Skip blocked cabinets.
local function routeTo(base)
    local goal = base*V(.91,0,-5.7)
    local path = Pathfinding:CreatePath({AgentRadius=1.3,AgentHeight=5,AgentCanJump=false,WaypointSpacing=12})
    local ok = pcall(function() path:ComputeAsync(inside+up*2,goal+up*2) end)
    if not ok or path.Status~=Enum.PathStatus.Success then path:Destroy() return end
    local route = {inside}
    for _,point in path:GetWaypoints() do
        local flat = V(point.Position.X,inside.Y,point.Position.Z)
        if (flat-route[#route]).Magnitude>.35 then table.insert(route,flat) end
    end
    path:Destroy()
    if (route[#route]-goal).Magnitude>1.8 then return end
    return route
end

local function ease(t)
    return t*t*(3-2*t)
end

local function validTarget(player,machine,base)
    return (machine==display and display.Parent==island or Stock.owns(player,machine))
        and machine:GetPivot():FuzzyEq(base,.001)
end

local function visit(player,scene,turn,machine,base,route,teddy,moveClaw,releaseMachine,raid)
    local index = (turn-1)%3+1
    local button = machine.Controls["Push button"]
    local buttonHome = button.CFrame
    local home = machine.Claw["Claw motor"].Position
    local held = nil
    local char = player.Character
    local function animate(duration, draw)
        local elapsed = 0
        while elapsed < duration do
            local dt = Run.Heartbeat:Wait()
            if tester() ~= player or player.Character ~= char or (not held and not validTarget(player,machine,base)) then
                return false
            end
            elapsed += math.min(dt,.1)
            if draw(math.min(elapsed/duration,1))==false then return false end
        end
        return true
    end

    local pose = if raid then raid.pose else Art.visitor(scene,index)
    local console = base*V(.91,0,-4.22)
    local facing = CFrame.lookAt(console,console-base.LookVector)
    local entrance = outside-floor.CFrame.RightVector*1.75
    local root = CFrame.lookAt(entrance,entrance-floor.CFrame.LookVector)
    local function walk(target)
        local start = root
        local d = target-start.Position
        if d.Magnitude<.05 then return true end
        local direction = CFrame.lookAt(start.Position,start.Position+d*V(1,0,1))
        local strideCount = math.max(1,math.round(d.Magnitude/2.9))
        return animate(d.Magnitude/8.5,function(t)
            root = start:Lerp(direction,ease(math.min(1,t*5))) + d*t
            pose(root,math.sin((t*strideCount)*math.pi*2),0,held)
        end)
    end
    pose(root,0,0)
    scene:SetAttribute("Phase","Entering")
    if not walk(inside-floor.CFrame.RightVector*1.75) then return end
    for i=2,#route do if not walk(route[i]) then return end end
    if not walk(console) then return end
    scene:SetAttribute("Phase","Playing")
    if not animate(.36,function(t)
        pose(root:Lerp(facing,ease(t)),0,ease(t))
        button.CFrame = buttonHome - up*(.07*ease(t))
    end) then return end

    if raid then
        raid:run(facing,route,outside+floor.CFrame.RightVector*1.75,animate,moveClaw)
        return
    end

    local start = teddy:GetPivot()
    local catch = start.Position + up*.69
    local above = V(catch.X,home.Y,catch.Z)
    local drop = base*V(.89,home.Y-base.Y,-1.58)
    local function travel(a,b,seconds,carry)
        return animate(seconds,function(t)
            local position = a:Lerp(b,ease(t))
            moveClaw(position,if carry then 1 else 0)
            if carry then teddy:PivotTo(start + (position-catch)) end
        end)
    end
    if not travel(home,above,.73,false) or not travel(above,catch,.79,false) then return end
    if not animate(.29,function(t) moveClaw(catch,ease(t)) end) then return end
    scene:SetAttribute("Phase","Lifting")
    local stepBack = facing*C(0,0,.9)
    local won = rng:NextInteger(1,100) <= WIN_PERCENT[machineTier(machine)]
    if won then
        if not travel(catch,above,.83,true) or not travel(above,drop,.91,true) then return end
        if not animate(.2,function(t) moveClaw(drop,1-ease(t)) end) then return end

        local release = teddy:GetPivot()
        local hatch = machine.FrontHardware["Chute flap"].CFrame.Position
        if not animate(.48,function(t)
            teddy:PivotTo(release + (hatch-release.Position)*(t*t))
            moveClaw(drop:Lerp(home,ease(t)),0)
            button.CFrame = buttonHome - up*(.07*(1-t))
            pose(facing:Lerp(stepBack,ease(t)),math.sin(t*math.pi)*.4,1-t)
        end) then return end
        local handoff = stepBack*C(0,2.32,-1.08)
        local pickup = C(hatch+base.LookVector*.45)*base.Rotation
        if not animate(.4,function(t)
            teddy:PivotTo(pickup:Lerp(handoff,ease(t)))
            pose(stepBack,0,ease(t))
        end) then return end
    else
        -- The grip slips before the claw reaches the chute. Leave the same bear in its slot.
        local slip = catch:Lerp(above,.65)
        if not travel(catch,slip,.59,true) then return end
        scene:SetAttribute("Phase","Missed")
        local lifted = teddy:GetPivot()
        if not animate(.48,function(t)
            moveClaw(slip:Lerp(above,ease(t)),1-math.min(1,t*4))
            teddy:PivotTo(lifted:Lerp(start,t*t))
        end) then return end
        if not animate(.74,function(t)
            local f = ease(t)
            moveClaw(above:Lerp(home,f),0)
            button.CFrame = buttonHome - up*(.07*(1-f))
            pose(facing:Lerp(stepBack,f),math.sin(t*math.pi)*.4,1-f)
        end) then return end
    end

    -- Only this server can finish a visit. Read the latest balance, including purchases.
    if tester() ~= player or not validTarget(player,machine,base) then return end
    if won then
        if not Stock.take(machine,teddy,scene) then return end
        held = teddy
    end
    root = stepBack
    scene:SetAttribute("Result",if won then "Won" else "Missed")
    player:SetAttribute("Dollars",player:GetAttribute("Dollars")+payout)
    scene:SetAttribute("Phase","Paid")
    local reward = Art.reward(scene,base*C(-1.4,6.4,-2.8),payout)
    if not animate(1.42,function(t)
        local lift = if won then .38*math.sin(math.pi*math.min(1,t*2.4)) else -.12*math.sin(t*math.pi)
        pose(root + up*lift,0,0,held)
        reward(t)
    end) then return end
    scene:SetAttribute("Phase","Leaving")
    if not walk(route[#route]) then return end
    -- The next visitor can choose this claw while the previous guest walks out.
    releaseMachine()
    for i=#route-1,2,-1 do if not walk(route[i]) then return end end
    if not walk(inside+floor.CFrame.RightVector*1.75) then return end
    walk(outside+floor.CFrame.RightVector*1.75)
end

-- Weighted draw without replacement. Only free, stocked machines enter a draw.
local MAX_VISITORS = 6
local function attraction(m)
    return 2 ^ (machineTier(m)-1)
end

local function draw(choices)
    local total = 0
    for _,m in choices do total += attraction(m) end
    local ticket = rng:NextInteger(1,total)
    for i,m in choices do
        ticket -= attraction(m)
        if ticket<=0 then return table.remove(choices,i) end
    end
end

local function capacity(n)
    return math.min(n,MAX_VISITORS)
end

local visitors = Instance.new("Folder")
visitors.Name, visitors.Parent = "TestVisitors",island
local busy = {}
local masterScene
Club.start(tester)
local active, serial = 0,0
local blockedUntil = setmetatable({}, {__mode="k"})

local function dispatch(player,machine,base,route,teddy)
    serial += 1
    local id = serial
    local scene = Instance.new("Folder")
    scene.Name = "Visit"..id
    local target = Instance.new("ObjectValue")
    target.Name, target.Value, target.Parent = "Target",machine,scene
    busy[machine] = scene
    active += 1
    -- Only one warning and club target can be active at a time.
    local special = not masterScene and rng:NextInteger(1,100) <= MASTER_PERCENT
    if special then masterScene=scene end
    scene.Parent = visitors

    task.spawn(function()
        local reset,raid
        local function release()
            -- An old departure must never reset the next guest's moving claw.
            if busy[machine]~=scene then return end
            busy[machine] = nil
            target.Value = nil
            if reset then reset() end
        end
        local ok,message = pcall(function()
            local move
            move,reset = bindClaw(machine,base,teddy)
            if special then raid=Master.new(player,scene,machine,base) end
            visit(player,scene,id,machine,base,route,teddy,move,release,raid)
        end)
        if raid then
            local restored,why=pcall(raid.close,raid)
            if not restored then warn("Master cleanup: "..tostring(why)) end
        end
        if special then masterScene=nil end
        local clean,reason = pcall(release)
        scene:Destroy()
        active -= 1
        if not ok or not clean then
            warn("Test claw customer: "..tostring(if ok then reason else message))
        end
    end)
end

local prompt = display.Controls.Screen:FindFirstChildWhichIsA("ProximityPrompt",true)
if prompt then prompt.UIOffset = Vector2.new(0,98) end

local function admit(player)
    local stocked = Stock.candidates(player)
    local choices = {}
    local now = os.clock()
    local available = 0
    for _,m in stocked do
        if (blockedUntil[m] or 0)<=now and (m:GetAttribute("PlushCount") or 0)>0 then
            available += 1
            if not busy[m] then table.insert(choices,m) end
        end
    end
    if active>=capacity(available) then return end
    while #choices>0 do
        local m = draw(choices)
        if not m.Parent then continue end
        local base = m:GetPivot()
        local route = routeTo(base)
        if tester()~=player then return end
        if not validTarget(player,m,base) then continue end
        if not route then
            blockedUntil[m] = os.clock()+4
            available -= 1
            if active>=capacity(available) then break end
            continue
        end
        local teddy = Stock.choose(m)
        if not teddy then continue end
        dispatch(player,m,base,route,teddy)
        return true
    end
end

-- Stagger arrivals at the doorway, even when several machines open together.
while island.Parent do
    local player = tester()
    Club.update(player)
    if player and active<MAX_VISITORS and admit(player) then
        task.wait(rng:NextNumber(1.5,2.65))
    else
        task.wait(.35)
    end
end
