-- Hide other claim prompts for the owner, including signs streamed in later.
-- The server independently checks all claims.
local player = game:GetService("Players").LocalPlayer
local tags = game:GetService("CollectionService")
local function hideIfOwned(prompt)
    if player:GetAttribute("PlotId") then prompt.Enabled = false end
end

local function refresh()
    for _, prompt in tags:GetTagged("PlotClaimPrompt") do
        hideIfOwned(prompt)
    end
end

tags:GetInstanceAddedSignal("PlotClaimPrompt"):Connect(hideIfOwned)
player:GetAttributeChangedSignal("PlotId"):Connect(refresh)
game:GetService("ProximityPromptService").PromptShown:Connect(function(prompt)
    if prompt:HasTag("PlotClaimPrompt") then hideIfOwned(prompt) end
end)
refresh()
