-- A successful escape empties this machine. Interruption or a hit saves the stock.
local Stock=require(script.Parent.TestClawStock)
local Art=require(script.Parent.TestClawVisuals)
local Club=require(script.Parent.TestClawClub)
local Master={}
Master.__index=Master
local C,R,V=CFrame.new,CFrame.Angles,Vector3.new
local up=Vector3.yAxis
local function ease(t) return t*t*(3-2*t) end

function Master.new(player,scene,machine,base)
    local pose,chest=Art.master(scene)
    local pack=machine.Prizes.PlushPack
    local prizes={}
    for _,bear in pack:GetChildren() do
        if not bear:IsA("Model") then continue end
        table.insert(prizes,{bear=bear,home=base:ToObjectSpace(bear:GetPivot())})
    end
    local raid=setmetatable({player=player,scene=scene,machine=machine,base=base,pack=pack,
        pose=pose,chest=chest,actor=scene.ClawMaster,prizes=prizes},Master)
    scene:SetAttribute("Role","ClawMaster")
    scene:SetAttribute("PrizeCount",#prizes)
    machine:SetAttribute("MasterBusy",true)
    return raid
end

-- Always run on cancellation, respawn, moving the machine, and ordinary completion.
function Master:close()
    Club.clear(self)
    local m=self.machine
    if not m.Parent then return end
    m:SetAttribute("MasterBusy",nil)
    if self.escaped then return end
    local base=m:GetPivot()
    for _,p in self.prizes do
        if p.bear.Parent==self.pack then p.bear:PivotTo(base*p.home) end
    end
end

local function stack(i,n)
    local row=math.floor((i-1)/3)
    local width=math.min(3,n-3*row)
    local x=(i-1)%3-(width-1)*.5
    return C(x*.94,2.45+row*.79,-1.52-row*.1)*R(0,x*.24,x*.13)
end

-- Pick a clear landing spot, even if the master is between a wall and a cabinet.
local function landing(raid,root)
    local params=RaycastParams.new()
    params.ExcludeInstances={raid.actor,raid.player.Character}
    params.RespectCanCollide=true
    local best,space=V(0,0,1),-1
    for _,dir in {V(0,0,1),V(1,0,0),V(-1,0,0),V(0,0,-1)} do
        local hit=workspace:Raycast(root.Position+up*1.4,root:VectorToWorldSpace(dir)*6,params)
        if not hit then return dir end
        if hit.Distance>space then best,space=dir,hit.Distance end
    end
    return best
end

function Master:run(facing,route,exit,animate,moveClaw)
    local scene,base,machine=self.scene,self.base,self.machine
    local pose,prizes=self.pose,self.prizes
    local motor=machine.Claw["Claw motor"].Position
    local button=machine.Controls["Push button"]
    local pressed=button.CFrame
    local root=facing
    local low=base*V(0,self.prizes[1].home.Y+.76,0)
    local high=V(low.X,motor.Y,low.Z)
    local drop=base*V(0,motor.Y-base.Y,-1.65)
    local retreat=facing*C(0,0,1.9)
    for i,p in prizes do
        p.start=base*p.home
        p.stack=stack(i,#prizes)
    end
    scene:SetAttribute("Phase","Scooping")
    if not animate(.76,function(t)
        moveClaw(if t<.4 then motor:Lerp(high,ease(t/.4)) else high:Lerp(low,ease((t-.4)/.6)),0)
    end) then return end
    if not animate(.22,function(t) moveClaw(low,ease(t)) end) then return end
    -- Lift the entire set at once, then sweep it out into the master's arms.
    if not animate(.82,function(t)
        local f=ease(t)
        moveClaw(low:Lerp(high,f),1)
        for _,p in prizes do
            p.lift=high+((p.start.Position-low)*V(.72,1,.72))
            p.bear:PivotTo(p.start+(p.lift-p.start.Position)*f)
        end
    end) then return end
    if not animate(.92,function(t)
        local f=ease(t)
        root=facing:Lerp(retreat,f)
        pose(root,.45*math.sin(math.pi*t*2),1)
        moveClaw(if t<.6 then high:Lerp(drop,ease(t/.6)) else drop:Lerp(motor,ease((t-.6)/.4)),1-f)
        button.CFrame=pressed+up*(.07*f)
        for _,p in prizes do
            p.bear:PivotTo((C(p.lift)*p.start.Rotation):Lerp(retreat*p.stack,f)+up*(.62*math.sin(t*math.pi)))
        end
    end) then return end

    scene:SetAttribute("Phase","Carrying")
    Club.warn(self)
    local function carry(at,stride)
        root=at
        pose(root,stride,1)
        for _,p in prizes do p.bear:PivotTo(root*p.stack+up*(math.abs(stride)*.09)) end
    end
    -- Turn to show the stack, pause, and then follow the same aisle back to the door.
    local turned=retreat*R(0,math.pi,0)
    local function leave()
        if not animate(.65,function(t)
            if self.hit then return false end
            carry(retreat:Lerp(turned,ease(t)),math.sin(t*math.pi))
        end) then return end
        if not animate(5,function(t)
            if self.hit then return false end
            carry(turned*R(0,.23*math.sin(4*math.pi*t),0),.25*math.sin(6*math.pi*t))
        end) then return end
        local function walk(goal)
            local start=root
            local delta=goal-start.Position
            if delta.Magnitude<.15 then return true end
            local direction=CFrame.lookAt(start.Position,start.Position+delta*V(1,0,1))
            return animate(delta.Magnitude/3.7,function(t)
                if self.hit then return false end
                carry(start:Lerp(direction,ease(math.min(1,5*t)))+delta*t,math.sin(t*delta.Magnitude*2.1))
            end)
        end
        for i=#route-1,1,-1 do if not walk(route[i]) then return end end
        return walk(exit)
    end
    local escaped=leave()
    if not self.hit and not escaped then return end
    if not self.hit then
        if not Stock.emptyAfterEscape(machine,self.pack) then return end
        self.escaped=true
        scene:SetAttribute("Phase","Escaped")
        self:finish(false)
        animate(1.42,function() end)
        return
    end
    self:finish(true)
    scene:SetAttribute("Phase","KnockedDown")
    for _,p in prizes do p.from=p.bear:GetPivot() end
    local dir=landing(self,root)
    -- Fall about the feet with a short bounce. The prizes fly back independently.
    if not animate(1.42,function(t)
        local a=math.min(1,3.35*t)
        local bounce=math.max(0,math.sin((t-.3)*math.pi*6))*(if t<.47 then .16 else 0)
        local offset=dir*(.35*a)+up*((if dir.X==0 then .8 else 1.13)*a+bounce)
        pose(root*C(offset)*CFrame.fromAxisAngle(up:Cross(dir),math.pi*.5*a*a),0,1-a)
        for i,p in prizes do
            local k=math.clamp((t-.07-i*.019)/.71,0,1)
            local height=math.sin(k*math.pi)*(1.7+(i%3)*.33)
            p.bear:PivotTo(p.from:Lerp(p.start,ease(k))+up*height)
        end
    end) then return end
    local parts={}
    for _,obj in self.actor:GetDescendants() do
        if obj:IsA("BasePart") then table.insert(parts,obj) end
    end
    animate(.43,function(t)
        for _,part in parts do part.Transparency=t end
    end)
end
return Master