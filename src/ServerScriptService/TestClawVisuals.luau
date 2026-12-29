-- Cosmetic parts for the solo Studio claw test. Nothing here collides or handles input.
local Art = {}
local V, C, R = Vector3.new, CFrame.new, CFrame.Angles
local hex = Color3.fromHex
local cream, ink, gold = hex("FFF6DE"), hex("24203C"), hex("FFBC32")
local jackets = {hex("0BC8B8"), hex("9962FF"), hex("FD6446")}
local skins = {hex("F7B783"), hex("A75D43"), hex("FFD1A3")}

local function group(parent, name)
    local m = Instance.new("Model")
    m.Name = name
    m.WorldPivot = CFrame.identity
    m.Parent = parent
    return m
end

local function part(parent, name, color, size, cf, shape)
    local p = Instance.new("Part")
    p.Name, p.Anchored = name, true
    p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
    p.Material, p.Color = Enum.Material.SmoothPlastic, color
    p.Shape = shape or Enum.PartType.Block
    p.Size, p.CFrame = size, cf
    p.Parent = parent
    return p
end

local function oval(parent, name, color, size, pos)
    return part(parent, name, color, size, C(pos), Enum.PartType.Ball)
end

-- The pivot sits at the center of the plush so the fingers can close around it.
function Art.bear(parent, color, cf)
    local bear = group(nil, "Teddy")
    oval(bear, "Head", color, V(.90,.72,.73), V(0,.10,0))
    oval(bear, "Belly", color, V(.67,.55,.58), V(0,-.23,.02))
    oval(bear, "Muzzle", cream, V(.39,.25,.16), V(0,.03,-.34))
    oval(bear, "Nose", ink, V(.12,.085,.07), V(0,.085,-.422))
    for _,s in {-1,1} do
        oval(bear, "Ear", color, V(.28,.29,.24), V(s*.32,.365,0))
        oval(bear, "Eye", ink, V(.086,.11,.07), V(s*.19,.16,-.335))
        oval(bear, "Paw", color, V(.26,.24,.3), V(s*.24,-.375,-.14))
    end
    bear:PivotTo(cf)
    bear.Parent = parent
    return bear
end

-- A little cap-wearing visitor. Each limb pivots about its own shoulder or hip.
function Art.visitor(parent, index)
    local guest = group(parent, "Customer")
    local jacket, skin = jackets[index], skins[index]
    local torso = group(guest, "Body")
    part(torso, "Hoodie", jacket, V(1.48,1.35,.84), C(0,2.07,0))
    part(torso, "Hem", ink, V(1.48,.17,.86), C(0,1.45,0))
    part(torso, "Hood", jacket, V(1.51,.33,1.03), C(0,2.68,.07))
    part(torso, "Backpack", gold, V(1.11,1.12,.42), C(0,2.04,.56))
    part(torso, "Pocket", hex("FF853E"), V(.94,.42,.15), C(0,1.83,.79))
    part(torso, "Badge", cream, V(.28,.28,.05), C(0,2.3,.79)*R(0,0,.785))
    part(torso, "Face", skin, V(1.53,1.27,1.29), C(0,3.42,0))
    part(torso, "Hair", ink, V(1.62,1.08,.39), C(0,3.60,.5))
    part(torso, "Fringe", ink, V(1.56,.28,.22), C(0,3.91,-.61))
    part(torso, "Cap", jacket, V(1.75,.55,1.53), C(0,4.22,0))
    part(torso, "Visor", cream, V(1.79,.12,.75), C(0,4.02,-.83))
    part(torso, "Patch", gold, V(.30,.30,.05), C(0,4.23,-.78)*R(0,0,.785))
    part(torso, "Smile", ink, V(.24,.052,.04), C(0,3.16,-.65))
    local arms, legs = {}, {}
    for _,s in {-1,1} do
        oval(torso, "Eyes", ink, V(.13,.22,.08), V(.32*s,3.48,-.65))
        part(torso, "Headphones", ink, V(.23,.68,.63), C(.83*s,3.47,.04))
        part(torso, "Earpad", gold, V(.11,.45,.40), C(.96*s,3.47,.04))
        local arm = group(guest, "Arm")
        part(arm,"Sleeve", jacket,V(.47,.93,.62),C(0,-.3,0))
        part(arm,"Cuff",cream,V(.48,.18,.63),C(0,-.78,0))
        part(arm,"Hand",skin,V(.43,.48,.49),C(0,-1.08,0))
        local leg = group(guest, "Leg")
        part(leg,"Jeans",hex("35456D"),V(.58,1.12,.66),C(0,-.49,0))
        part(leg,"Shoe",cream,V(.63,.36,.91),C(0,-1.2,-.1))
        part(leg,"Sole",ink,V(.64,.085,.92),C(0,-1.38,-.1))
        arms[s], legs[s] = arm, leg
    end

    -- Forward is -Z. The held bear leaves the store with the visitor.
    return function(root, stride, reach, held)
        local body = root * C(0,math.abs(stride)*.095,0)
        torso:PivotTo(body)
        for _,s in {-1,1} do
            local angle = s*stride*.55
            legs[s]:PivotTo(body * C(s*.355,1.42,0) * R(angle,0,0))
            local lift = if held then 1.23 else reach * (if s == -1 then 1.85 else 1.54) - angle
            arms[s]:PivotTo(body * C(s*(.97 - reach*.19),2.59,0) * R(lift,0,0)
                * R(0,0,if held then -.31*s else 0))
        end
        if held then held:PivotTo(body*C(0,2.32,-1.08)) end
    end
end

function Art.reward(parent, origin, amount)
    local coin = part(parent,"Payout",gold,V(.16,.82,.82),origin,Enum.PartType.Cylinder)
    local gui = Instance.new("BillboardGui")
    gui.Name, gui.Size = "Income", UDim2.fromOffset(126,46)
    gui.AlwaysOnTop, gui.MaxDistance, gui.LightInfluence = true, 65, 0
    gui.StudsOffsetWorldSpace = V(0,.88,0)
    gui.Parent = coin
    local label = Instance.new("TextLabel")
    label.Size, label.BackgroundTransparency = UDim2.fromScale(1,1), 1
    label.Text, label.TextColor3 = "+$"..amount, hex("83FFD1")
    label.Font, label.TextSize = Enum.Font.GothamBlack, 31
    label.Parent = gui
    local stroke = Instance.new("UIStroke")
    stroke.Color, stroke.Thickness, stroke.Parent = hex("093F38"), 3, label
    return function(t)
        coin.CFrame = origin * C(0,2.6*(1-(1-t)^3),0) * R(0,math.pi*5*t,0)
        local fade = math.clamp((t-.74)/.26,0,1)
        label.TextTransparency, stroke.Transparency, coin.Transparency = fade,fade,fade
    end
end

return Art
