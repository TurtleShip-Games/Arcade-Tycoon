-- Client-only store management controls.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage")
local Input = game:GetService("UserInputService")
local Run = game:GetService("RunService")
local player = Players.LocalPlayer
local gui = script.Parent
local Layout = require(Shared:WaitForChild("StoreLayout"))
local remote = Shared:WaitForChild("ManageStore")
local products = Shared:WaitForChild("StoreProducts")
local stock
local V,C,U = Vector3.new,CFrame.new,UDim2.fromOffset
local color = Color3.fromHex
local function new(kind,parent,name,props)
    local o=Instance.new(kind)
    o.Name=name
    for k,v in props or {} do o[k]=v end
    o.Parent=parent
    return o
end

-- Read the authored controls and keep Studio's normal-state styling.
local dock=gui:WaitForChild("Toolbar")
local panel=gui:WaitForChild("Inventory")
local close=panel.Close
local empty,tip,list=panel.Empty,panel.Tip,panel.Items
local notice,rotate=dock.Hint,dock.Rotate
local message=notice.Message
panel.Visible=false
rotate.Visible=false
notice.Visible=false
local keys={"Build","Delete","Edit"}
local buttons,styles,colors={},{},{}
for _,name in keys do
    local b=dock:WaitForChild(name)
    buttons[name]=b
    styles[name]={bg=b.BackgroundColor3,title=b.Title.TextColor3,key=b.Key.BackgroundColor3}
    colors[name]=b.Key.BackgroundColor3:ToHex()
end

local toolbarScale,panelScale=dock.Scale,panel.InventoryScale
local baseScale,baseZoom=toolbarScale.Scale,panelScale.Scale
local hintPos,rotatePos,panelPos=notice.Position,rotate.Position,panel.Position
local function resize()
    local size=gui.AbsoluteSize
    if size.X<24 or size.Y<24 then return end
    local wide=size.X>=600
    local factor=math.min(1,(size.X-20)/(if wide then 878 else 420))
    toolbarScale.Scale=baseScale*factor
    local extra=if wide then 0 else 90
    notice.Position=hintPos-U(0,extra/factor)
    rotate.Position=rotatePos-U(0,extra/factor)
    local bottom=18+66*factor+extra+(if wide then 42*factor else 8)
    panel.Position=panelPos+U(0,126-bottom)
    local w=panel.Size.X.Scale*size.X+panel.Size.X.Offset
    local h=panel.Size.Y.Scale*size.Y+panel.Size.Y.Offset
    panelScale.Scale=math.max(.1,math.min(baseZoom,(size.X-24)/math.max(w,1),(size.Y-bottom-12)/math.max(h,1)))
end
resize()
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)

local tiles={}
local choose
local function makeTile(key)
    local entry=list:WaitForChild(key,10)
    if not entry then
        warn("Missing inventory tile: "..key)
        return
    end
    entry.Activated:Connect(function() choose(key) end)
    tiles[key]={entry,entry.Quantity.Count}

    -- Studio's preview camera may not be present in the player's GUI.
    -- The thumbnail is optional and must never delay the controls.
    local viewport=entry:FindFirstChild("Preview")
    if viewport and viewport:IsA("ViewportFrame") then
        local cam=viewport.CurrentCamera or viewport:FindFirstChildOfClass("Camera")
        if not cam then
            cam=new("Camera",viewport,"Camera",{
                FieldOfView=viewport:GetAttribute("PreviewFOV") or 36,
                CFrame=viewport:GetAttribute("PreviewCFrame") or CFrame.lookAt(V(-9,8,-16),V(0,4,0)),
            })
        end
        viewport.CurrentCamera=cam
    end
end
-- Studio-only supply card. A full set is one action, never eight individual placements.
local packTile,packRemote
local refilling=false
local function refresh()
    local current=packTile and Layout.store(player)
    local showPack=current and current.Name=="TestStore" and Layout.inside(player,current) or false
    if packTile then packTile.Visible=showPack end
    local any=showPack
    for key,t in tiles do
        local n=stock[key].Value
        t[1].Visible=n>0 or showPack
        if key=="BasicClaw" then
            t[1]:FindFirstChild("Size").Text=if n==0 and showPack then "Buy at the display" else "5 × 6 studs"
        end
        t[2].Text="×"..n
        if n>0 then any=true end
    end
    empty.Visible=not any
    tip.Visible=not any
end

local mode,shop,grid,view,items
local chosen,turn,ghost,moving,hover,footprint,glow
local requestId,pending=0,nil
local hintUntil=0
local function hint(s,seconds)
    message.Text=s
    notice.Visible=true
    hintUntil=os.clock()+(seconds or 0)
end
local function advice(s)
    if os.clock()>=hintUntil then hint(s) end
end
local function markMode(name)
    mode=name
    for k,b in buttons do
        local style=styles[k]
        b.BackgroundColor3=if name==k then style.key else style.bg
        b.Title.TextColor3=if name==k then b.Key.Number.TextColor3 else style.title
        b.Key.BackgroundColor3=if name==k then style.title else style.key
    end
end
local function gridPart(name,cf,size,hex,alpha)
    return new("Part",view,name,{Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,
        Size=size,CFrame=cf,Transparency=alpha,Color=color(hex),Material=Enum.Material.SmoothPlastic})
end
local function clearSelection()
    refilling=false
    if moving then
        for _,obj in moving:GetDescendants() do
            if obj:IsA("BasePart") then obj.LocalTransparencyModifier=0 end
        end
    end
    if ghost then ghost:Destroy() end
    if footprint then footprint:Destroy() end
    if glow then glow.Adornee=nil end
    chosen,turn,ghost,moving,hover,footprint=nil,0,nil,nil,nil,nil
    rotate.Visible=false
end
local function cancel()
    pending=nil
    clearSelection()
    if view then view:Destroy() end
    shop,view,grid,items,glow=nil,nil,nil,nil,nil
    panel.Visible=false
    notice.Visible=false
    hintUntil=0
    markMode(nil)
end
local function openGrid()
    local current=Layout.store(player)
    if not current or not current:FindFirstChild("Floor") or not current:FindFirstChild("Furnishings") then
        cancel()
        hint(if player:GetAttribute("PlotId") then "Store loading. Try again shortly." else "Claim a plot to manage your store.",2)
        return false
    end
    panel.Visible=false
    shop=current
    grid=Layout.grid(shop)
    items=shop.Furnishings
    view=new("Folder",workspace,"LocalStoreGrid")
    local start=grid.start
    for x=0,grid.w do
        gridPart("Line",start*C(x,.035,grid.d/2),V(.05,.03,grid.d),"315661",if x%5==0 then .26 else .66)
    end
    for z=0,grid.d do
        gridPart("Line",start*C(grid.w/2,.035,z),V(grid.w,.03,.05),"315661",if z%5==0 then .26 else .66)
    end
    for _,r in grid.blocks do
        gridPart("Reserved",start*C(r.x+r.w/2,.055,r.z+r.d/2),V(r.w,.03,r.d),"f1a156",.48)
    end
    glow=new("Highlight",view,"Selection",{FillTransparency=.69,OutlineTransparency=.04})
    return true
end
local function selectItem(key,item)
    clearSelection()
    chosen=key
    moving=item
    turn=if moving then moving:GetAttribute("Turn") else 0
    if moving then
        for _,obj in moving:GetDescendants() do
            if obj:IsA("BasePart") then obj.LocalTransparencyModifier=.84 end
        end
    end
    ghost=products[key]:Clone()
    ghost.Name="Preview"
    for _,part in ghost:GetDescendants() do
        if part:IsA("BasePart") then
            part.CanCollide=false
            part.CanQuery=false
            part.CanTouch=false
            part.CastShadow=false
            part.LocalTransparencyModifier=.38
        end
    end
    footprint=gridPart("Footprint",grid.start,V(1,.06,1),"41dd9a",.23)
    ghost.Parent=view
    glow.DepthMode=Enum.HighlightDepthMode.Occluded
    glow.Adornee=ghost
    rotate.Visible=true
end
choose=function(key)
    if stock[key].Value<=0 then
        cancel()
        hint("Buy a Basic Claw at the display",2)
    elseif openGrid() then
        selectItem(key)
    end
end
local function toggle(name)
    local same=mode==name
    cancel()
    if same then return end
    markMode(name)
    if name=="Build" then
        refresh()
        panel.Visible=true
    else
        openGrid()
    end
end

-- Cast from the live camera. Never change the camera, character controls or store shell.
local rayParams=RaycastParams.new()
local function aim(point)
    local camera=workspace.CurrentCamera
    local ray=camera:ViewportPointToRay(point.X,point.Y)
    local ignore={view}
    if player.Character then table.insert(ignore,player.Character) end
    if moving then table.insert(ignore,moving) end
    rayParams.FilterDescendantsInstances=ignore
    local result=workspace:Raycast(ray.Origin,ray.Direction*150,rayParams)
    local inside=Layout.inside(player,shop)
    if chosen then
        -- A wall, another product or an off-floor aim keeps the preview but cannot place it.
        local onFloor=result and result.Instance==shop.Floor
        local position=if result then result.Position else ray.Origin+ray.Direction*14
        local pointLocal=grid.start:PointToObjectSpace(position)
        local rect=Layout.rect(chosen,0,0,turn)
        rect.x=math.round(pointLocal.X-rect.w/2)
        rect.z=math.round(pointLocal.Z-rect.d/2)
        local valid,reason=false,"Aim at your store floor"
        if not inside then
            reason="Enter your store to place items"
        elseif onFloor then
            valid,reason=Layout.check(grid,rect,items,moving)
        elseif result and result.Instance:IsDescendantOf(items) then
            reason="Space occupied"
        end
        local pivot=Layout.pivot(grid,rect,chosen,turn)
        local plane=grid.start*C(rect.x+rect.w/2,.10,rect.z+rect.d/2)
        if not onFloor then
            -- Follow the pointer even off the grid. Keep invalid positions strictly local.
            local offset=V(0,if inside and result then 0 else pointLocal.Y,0)
            pivot+=offset
            plane+=offset
        end
        ghost:PivotTo(pivot)
        local tint=color(if valid then "23d986" else "ff424c")
        glow.Enabled=true
        glow.FillColor=tint
        glow.OutlineColor=tint
        footprint.Color=tint
        footprint.Size=V(rect.w,.06,rect.d)
        footprint.CFrame=plane
        advice(if valid then "Click to place  •  R to rotate" else reason)
        return if valid then rect else nil
    end
    hover=nil
    if inside and result and result.Instance:IsDescendantOf(items) then
        hover=result.Instance
        while hover and hover.Parent~=items do hover=hover.Parent end
        if hover and hover:GetAttribute("OwnerUserId")~=player.UserId then hover=nil end
    end
    if refilling then
        if hover and hover.Name~="BasicClaw" then hover=nil end
        if hover then
            local count=hover:GetAttribute("PlushCount") or 0
            local capacity=packRemote:GetAttribute("Capacity")
            advice(if count>=capacity then "Already full  •  "..count.."/"..capacity
                else "Refill this claw  •  "..count.."/"..capacity)
        else
            advice("Select a placed claw to load the set")
        end
    end
    glow.Enabled=hover~=nil
    glow.DepthMode=Enum.HighlightDepthMode.Occluded
    glow.Adornee=hover
    glow.FillColor=color(colors[mode])
    glow.OutlineColor=glow.FillColor
    if refilling then return end
    if not inside then
        advice("Enter your store to edit")
    else
        advice(if mode=="Delete" then "Click an item to return it to inventory" else "Click an item to move or rotate it")
    end
end

Run.RenderStepped:Connect(function()
    if not view then
        if not mode and notice.Visible and os.clock()>hintUntil then notice.Visible=false end
        return
    end
    if Layout.store(player)~=shop or not items.Parent or (moving and moving.Parent~=items) then cancel() return end
    if not pending then aim(Input:GetMouseLocation()) end
end)
local function interact(point)
    if not view or pending or Layout.store(player)~=shop or not Layout.inside(player,shop) then return end
    local rect=aim(point)
    if not chosen and mode=="Edit" and hover then selectItem(hover.Name,hover) return end
    if not rect and (not hover or (mode~="Delete" and not refilling)) then return end
    requestId+=1
    pending=requestId
    if refilling then
        packRemote:FireServer(requestId,hover)
    elseif rect then
        remote:FireServer(requestId,shop,mode,moving or chosen,rect.x,rect.z,turn)
    else
        remote:FireServer(requestId,shop,mode,hover)
    end
end
-- Only unconsumed world clicks place items. Mouse look, movement and GUI input stay native.
Input.InputBegan:Connect(function(input,processed)
    if not processed and input.UserInputType==Enum.UserInputType.MouseButton1 then
        interact(Input:GetMouseLocation())
    end
end)
Input.TouchTapInWorld:Connect(function(point,processed)
    if not processed then interact(point) end
end)
local function onReply(id,ok,reply)
    if not pending or id~=pending then return end
    pending=nil
    if not ok then hint(reply,1.6) return end
    if mode=="Build" then cancel() else clearSelection() end
    hint(reply,1.1)
end
remote.OnClientEvent:Connect(onReply)
local function spin()
    if chosen and not pending then turn=(turn+1)%4 end
end
rotate.Activated:Connect(spin)
close.Activated:Connect(cancel)
for name,button in buttons do button.Activated:Connect(function() toggle(name) end) end
local bindings=new("InputContext",gui,"ManagementKeys",{Enabled=true})
local function bind(name,key,fn)
    local action=new("InputAction",bindings,name,{Type=Enum.InputActionType.Bool})
    new("InputBinding",action,key.Name,{KeyCode=key})
    action.Pressed:Connect(function()
        if not Input:GetFocusedTextBox() then fn() end
    end)
end
for i,key in {Enum.KeyCode.One,Enum.KeyCode.Two,Enum.KeyCode.Three} do
    local name=keys[i]
    bind(name,key,function() toggle(name) end)
end
bind("Rotate",Enum.KeyCode.R,spin)
player.CharacterRemoving:Connect(cancel)

-- Inventory replication and preview setup are independent of toolbar initialization.
stock=player:WaitForChild("Inventory")
for key in Layout.Products do
    task.defer(function()
        local count=stock:WaitForChild(key)
        makeTile(key)
        count:GetPropertyChangedSignal("Value"):Connect(refresh)
        refresh()
    end)
end

if Run:IsStudio() then
    task.spawn(function()
        packRemote=Shared:WaitForChild("TestClawPack",15)
        if not packRemote then return end
        local source=packRemote:WaitForChild("PlushPack",10)
        if not source then return end
        local entry=list.BasicClaw:Clone()
        entry.Name="PlushPack"
        entry.Visible=false
        entry.BackgroundColor3=color("FFF3E1")
        entry.Quantity.BackgroundColor3=color("A24832")
        entry.Quantity.Count.Text="×"..packRemote:GetAttribute("Capacity")
        entry:FindFirstChild("Name").Text="Plush Pack"
        local subtitle=entry:FindFirstChild("Size")
        subtitle.Text="Refill one claw  •  Free"
        subtitle.TextColor3=color("86422E")

        local viewport=entry.Preview
        viewport:ClearAllChildren()
        local preview=source:Clone()
        preview.Parent=viewport
        -- Arrange the set in two rows for the small thumbnail.
        for _,bear in preview:GetChildren() do
            local n=tonumber(bear.Name:match("%d+"))-1
            local row=math.floor(n/4)
            bear:PivotTo(C((n%4-1.5)*.96+row*.19,row*.75,row*.74))
        end
        viewport.Ambient=color("DDD5D4")
        viewport.LightColor=color("FFF1E3")
        viewport.LightDirection=V(-.35,-1,.65)
        viewport.CurrentCamera=new("Camera",viewport,"PackCamera",{
            FieldOfView=29, CFrame=CFrame.lookAt(V(-.4,1.73,-4.85),V(.1,.4,.35)),
        })
        packRemote.OnClientEvent:Connect(onReply)
        entry.Activated:Connect(function()
            if not openGrid() then return end
            if shop.Name~="TestStore" or not items:FindFirstChild("BasicClaw") then
                cancel()
                hint("Place a Basic Claw first",2)
                return
            end
            refilling=true
            hint("Select a placed claw to load the set",.6)
        end)
        packTile=entry
        entry.Parent=list
        refresh()
    end)
end
