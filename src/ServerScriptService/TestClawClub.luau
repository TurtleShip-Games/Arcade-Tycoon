-- Solo Studio only. The client can request a swing, never supply a victim.
local Shared=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local Club={}
local V,C,R=Vector3.new,CFrame.new,CFrame.Angles
local remote=Instance.new("RemoteEvent")
remote.Name="TestClawClub"
local model=Instance.new("Model")
model.Name="WoodenClub"

-- The same model is used in the player's hand and the inventory preview.
local function cylinder(name,y,length,width,tint,material)
    local p=Instance.new("Part")
    p.Name,p.Shape=name,Enum.PartType.Cylinder
    p.Size,p.CFrame=V(length,width,width),C(0,y,0)*R(0,0,math.pi/2)
    p.CanCollide,p.CanQuery,p.CanTouch,p.Massless=false,false,false,true
    p.Material,p.Color=material or Enum.Material.Wood,Color3.fromHex(tint)
    p.Parent=model
    return p
end
local handle=cylinder("Handle",.07,1.24,.29,"8B4A26")
cylinder("Knob",-.51,.19,.43,"CD8546")
cylinder("Shoulder",.73,.38,.48,"A65B2F")
cylinder("Barrel",1.73,1.77,.69,"BF7134")
cylinder("End",2.63,.13,.62,"DF9C53")
cylinder("Core",2.7,.025,.32,"A65C31")
for i=0,5 do
    cylinder("Leather",-.34+i*.14,.122,.34,"502B22",Enum.Material.SmoothPlastic)
end
for _,p in model:GetChildren() do
    if p~=handle then
        local tie=Instance.new("WeldConstraint")
        tie.Part0,tie.Part1,tie.Parent=handle,p,handle
    end
end
model.WorldPivot=CFrame.identity
model.Parent=remote

local owner,weapon,grip,active,tester
local nextAction=0
local rest=C(.02,-.15,-.25)*R(-.55,0,.18)
local function stow()
    if weapon then weapon:Destroy() end
    weapon,grip=nil,nil
end
local function equip(player)
    local character=player.Character
    if not character then return end
    if weapon and weapon.Parent==character then return true end
    local hand=character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
    if not hand then return end
    stow()
    weapon=model:Clone()
    local offset=if hand.Name=="Right Arm" then C(0,-.82,0) else CFrame.identity
    weapon:PivotTo(hand.CFrame*offset*rest)
    grip=Instance.new("Weld")
    grip.Name="ClubGrip"
    grip.Part0,grip.Part1=hand,weapon.Handle
    grip.C0,grip.C1=offset*rest,weapon.Handle.CFrame:ToObjectSpace(weapon:GetPivot())
    grip.Parent=weapon.Handle
    weapon.Parent=character
    return true
end

function Club.update(player)
    if owner~=player then
        if owner and owner.Parent then owner:SetAttribute("ClubAvailable",nil) end
        stow()
        owner=player
        if player then player:SetAttribute("ClubAvailable",true) end
    end
end

local function inRange(player,raid)
    local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    if not root or not raid.chest:IsDescendantOf(workspace) then return false end
    local delta=raid.chest.Position-root.Position
    if delta.Magnitude>7 then return false end
    local filter=RaycastParams.new()
    filter.ExcludeInstances={player.Character,raid.actor}
    filter.RespectCanCollide=true
    return workspace:Raycast(root.Position,delta,filter)==nil
end

local function action(player,command)
    if player~=owner or os.clock()<nextAction or tester()~=player then return end
    nextAction=os.clock()+.16
    if command=="Equip" then equip(player) return end
    if command=="Stow" then stow() return end
    if command=="Strike" and active then
        equip(player)
    elseif command~="Swing" then
        return
    end
    if not weapon or weapon.Parent~=player.Character or not grip then return end
    nextAction=os.clock()+.48
    local joint=grip
    local home=joint.C0
    local swing=Tween:Create(joint,TweenInfo.new(.15,Enum.EasingStyle.Quad,Enum.EasingDirection.In,0,true),
        {C0=home*C(-.22,.28,-.78)*R(-1.48,0,.32)})
    swing.Completed:Once(function()
        if joint.Parent then joint.C0=home end
        swing:Destroy()
    end)
    swing:Play()
    -- Only the one active adult can be knocked down. No damage or contact handlers.
    local raid=active
    if raid and raid.player==player and not raid.hit and inRange(player,raid) then
        raid.hit=true
        raid.prompt.Enabled=false
    end
end

function Club.start(findTester)
    tester=findTester
    remote.OnServerEvent:Connect(action)
    remote.Parent=Shared
end

function Club.warn(raid)
    local player=raid.player
    local ko=player.LocaleId:sub(1,2)=="ko"
    local prompt=Instance.new("ProximityPrompt")
    prompt.Name="StopMaster"
    prompt.ActionText=if ko then "몽둥이 휘두르기" else "Swing club"
    prompt.ObjectText=if ko then "은둔고수" else "Claw Master"
    prompt.KeyboardKeyCode=Enum.KeyCode.F
    prompt.MaxActivationDistance=7
    prompt.RequiresLineOfSight=false
    prompt.ClickablePrompt=true
    prompt.UIOffset=Vector2.new(0,-68)
    prompt.Triggered:Connect(function(p)
        if active==raid then action(p,"Strike") end
    end)
    prompt.Parent=raid.chest
    raid.prompt=prompt
    local glow=Instance.new("Highlight")
    glow.Name="MasterOutline"
    glow.FillColor,glow.OutlineColor=Color3.fromHex("F24D26"),Color3.fromHex("FFCC6D")
    glow.FillTransparency=.84
    glow.Adornee,glow.Parent=raid.actor,raid.actor

    local gui=Instance.new("ScreenGui")
    raid.warning=gui
    gui.Name,gui.ResetOnSpawn,gui.DisplayOrder="MasterWarning",false,15
    local banner=Instance.new("Frame")
    banner.Size,banner.AnchorPoint,banner.Position=UDim2.new(.91,0,0,72),Vector2.new(.5,0),UDim2.new(.5,0,0,9)
    banner.BackgroundColor3,banner.BorderSizePixel=Color3.fromHex("421B32"),0
    banner.Parent=gui
    Instance.new("UISizeConstraint",banner).MaxSize=Vector2.new(492,72)
    Instance.new("UICorner",banner).CornerRadius=UDim.new(0,15)
    local border=Instance.new("UIStroke",banner)
    border.Thickness,border.Color=2,Color3.fromHex("FF865A")
    local function line(y,h,text,tint,size)
        local t=Instance.new("TextLabel")
        t.Size,t.Position=UDim2.new(1,-24,0,h),UDim2.fromOffset(12,y)
        t.BackgroundTransparency,t.TextScaled,t.TextColor3=1,true,Color3.fromHex(tint)
        t.Font,t.Text=Enum.Font.GothamBold,text
        Instance.new("UITextSizeConstraint",t).MaxTextSize=size
        t.Parent=banner
        return t
    end
    local title=line(7,29,if ko then "은둔고수가 인형을 전부 가져가요!" else "Claw Master is taking every prize!", "FFBD74",22)
    local help=line(39,24,if ko then "빨리 다가가서 몽둥이로 때리세요!  [F]  /  터치" else "Get close and swing!   [F]   /   Tap", "FFF6F1",16)
    gui.Parent=player:FindFirstChildOfClass("PlayerGui")
    active=raid
    equip(player)
    player:SetAttribute("ClawWarning",true)
    function raid:finish(hit)
        if active==self then active=nil end
        prompt.Enabled=false
        glow.Enabled=false
        player:SetAttribute("ClawWarning",nil)
        banner.BackgroundColor3=Color3.fromHex("133B40")
        border.Color,title.TextColor3=Color3.fromHex("6FEDCA"),Color3.fromHex("93FFE0")
        title.Text=if hit then (if ko then "은둔고수 제압!" else "Master stopped!") else (if ko then "은둔고수가 달아났어요" else "The master escaped")
        if hit then
            help.Text=if ko then "인형이 제자리로 돌아옵니다  •  손실 없음" else "Returning all prizes  •  Nothing lost"
        else
            help.Text=if ko then "인형을 모두 잃었어요  •  건설에서 보충하세요" else "All prizes lost  •  Use Build to refill"
        end
    end
end

function Club.clear(raid)
    if active==raid then
        active=nil
        if raid.player.Parent then raid.player:SetAttribute("ClawWarning",nil) end
    end
    if raid.warning then raid.warning:Destroy() end
end
return Club