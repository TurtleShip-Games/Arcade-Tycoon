-- StarterPlayer > StarterPlayerScripts > Sprint (LocalScript)
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local SPEED_MULTIPLIER = 2

local context = Instance.new("InputContext")
context.Name = "MovementInputs"
context.Enabled = true

local sprint = Instance.new("InputAction")
sprint.Name = "Sprint"
sprint.Type = Enum.InputActionType.Bool
sprint.Parent = context

for _, key in {Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift} do
    local binding = Instance.new("InputBinding")
    binding.Name = key.Name
    binding.KeyCode = key
    binding.Parent = sprint
end
context.Parent = ReplicatedStorage

local runner
local walkingSpeed
local function stopRunning()
    if runner and runner.Parent then
        runner.WalkSpeed = walkingSpeed
    end
    runner = nil
end

local function startRunning()
    if runner or UserInputService:GetFocusedTextBox() then
        return
    end
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if humanoid and humanoid.Health > 0 then
        runner = humanoid
        walkingSpeed = humanoid.WalkSpeed
        humanoid.WalkSpeed = walkingSpeed * SPEED_MULTIPLIER
    end
end

sprint.Pressed:Connect(startRunning)
sprint.Released:Connect(stopRunning)
UserInputService.WindowFocusReleased:Connect(stopRunning)
UserInputService.TextBoxFocused:Connect(stopRunning)
player.CharacterRemoving:Connect(stopRunning)
