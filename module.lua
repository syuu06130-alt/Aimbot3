--[[
    ═══════════════════════════════════════════════════════════════
    Combat System v3.1 - ModuleScript版
    完全修正済み - PC/Mobile対応
    ═══════════════════════════════════════════════════════════════
]]--

local CombatModule = {}
CombatModule.__index = CombatModule

-- ═══════════════════════════════════════════════════════════════
-- SERVICES
-- ═══════════════════════════════════════════════════════════════

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

-- ═══════════════════════════════════════════════════════════════
-- PLATFORM DETECTION
-- ═══════════════════════════════════════════════════════════════

local IsMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local IsPC = UserInputService.KeyboardEnabled

-- ═══════════════════════════════════════════════════════════════
-- UTILITIES MODULE
-- ═══════════════════════════════════════════════════════════════

local Utils = {}

function Utils.GetCharacter(player)
    return player and player.Character
end

function Utils.GetRootPart(character)
    return character and (character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Torso"))
end

function Utils.GetHead(character)
    return character and character:FindFirstChild("Head")
end

function Utils.GetHumanoid(character)
    return character and character:FindFirstChildOfClass("Humanoid")
end

function Utils.IsAlive(player)
    local char = Utils.GetCharacter(player)
    local humanoid = Utils.GetHumanoid(char)
    return humanoid and humanoid.Health > 0
end

function Utils.WorldToScreen(position, camera)
    local screenPos, onScreen = camera:WorldToViewportPoint(position)
    return Vector2.new(screenPos.X, screenPos.Y), onScreen, screenPos.Z
end

function Utils.GetDistance(pos1, pos2)
    return (pos1 - pos2).Magnitude
end

CombatModule.Utils = Utils

-- ═══════════════════════════════════════════════════════════════
-- FOV CIRCLE CLASS
-- ═══════════════════════════════════════════════════════════════

local FOVCircle = {}
FOVCircle.__index = FOVCircle

function FOVCircle.new(color, filled, camera)
    local self = setmetatable({}, FOVCircle)
    
    self.Circle = Drawing.new("Circle")
    self.Circle.Thickness = 2
    self.Circle.NumSides = 100
    self.Circle.Filled = filled or false
    self.Circle.Transparency = filled and 0.1 or 0.8
    self.Circle.Color = color or Color3.fromRGB(255, 255, 255)
    self.Circle.Visible = false
    self.Circle.ZIndex = 999
    
    self.Radius = 100
    self.Enabled = false
    self.Camera = camera
    
    return self
end

function FOVCircle:Update()
    if not self.Enabled then
        self.Circle.Visible = false
        return
    end
    
    local screenSize = self.Camera.ViewportSize
    local center = Vector2.new(screenSize.X / 2, screenSize.Y / 2)
    
    self.Circle.Position = center
    self.Circle.Radius = self.Radius
    self.Circle.Visible = true
end

function FOVCircle:SetRadius(radius)
    self.Radius = radius
end

function FOVCircle:SetColor(color)
    self.Circle.Color = color
end

function FOVCircle:SetVisible(visible)
    self.Enabled = visible
    if not visible then
        self.Circle.Visible = false
    end
end

function FOVCircle:IsPointInside(point)
    local screenSize = self.Camera.ViewportSize
    local center = Vector2.new(screenSize.X / 2, screenSize.Y / 2)
    local distance = (point - center).Magnitude
    return distance <= self.Radius
end

function FOVCircle:Destroy()
    self.Circle:Remove()
end

CombatModule.FOVCircle = FOVCircle

-- ═══════════════════════════════════════════════════════════════
-- AIMBOT CLASS
-- ═══════════════════════════════════════════════════════════════

local Aimbot = {}
Aimbot.__index = Aimbot

function Aimbot.new(camera, localPlayer)
    local self = setmetatable({}, Aimbot)
    
    self.Camera = camera
    self.LocalPlayer = localPlayer
    
    self.Settings = {
        Enabled = false,
        FOV = 150,
        Smoothness = 0.15,
        MaxDistance = 5000,
        TargetPart = "Head",
        PredictionEnabled = true,
        PredictionMultiplier = 0.13,
        VisibleCheck = true,
        TeamCheck = true,
    }
    
    self.FOVCircle = FOVCircle.new(Color3.fromRGB(255, 255, 255), false, camera)
    self.CurrentTarget = nil
    self.LastUpdate = 0
    self.UpdateRate = 0.001
    
    return self
end

function Aimbot:UpdatePC()
    if not self.Settings.Enabled then
        self.FOVCircle:SetVisible(false)
        return
    end
    
    self.FOVCircle:SetVisible(true)
    self.FOVCircle:SetRadius(self.Settings.FOV)
    self.FOVCircle:Update()
    
    local now = tick()
    if now - self.LastUpdate < self.UpdateRate then return end
    self.LastUpdate = now
    
    local target = self:GetBestTarget()
    if not target then return end
    
    local targetPos = self:GetAimPosition(target)
    if not targetPos then return end
    
    self:AimAt(targetPos, false)
end

function Aimbot:UpdateMobile()
    if not self.Settings.Enabled then
        self.FOVCircle:SetVisible(false)
        return
    end
    
    self.FOVCircle:SetVisible(true)
    self.FOVCircle:SetRadius(self.Settings.FOV)
    self.FOVCircle:Update()
    
    local now = tick()
    if now - self.LastUpdate < self.UpdateRate then return end
    self.LastUpdate = now
    
    local target = self:GetBestTarget()
    if not target then return end
    
    local targetPos = self:GetAimPosition(target)
    if not targetPos then return end
    
    self:AimAt(targetPos, true)
end

function Aimbot:GetBestTarget()
    local myChar = Utils.GetCharacter(self.LocalPlayer)
    if not myChar then return nil end
    
    local myRoot = Utils.GetRootPart(myChar)
    if not myRoot then return nil end
    
    local bestTarget = nil
    local bestDistance = math.huge
    
    for _, player in ipairs(Players:GetPlayers()) do
        if player == self.LocalPlayer then continue end
        if not Utils.IsAlive(player) then continue end
        
        if self.Settings.TeamCheck and player.Team == self.LocalPlayer.Team then
            continue
        end
        
        local char = Utils.GetCharacter(player)
        local targetPart = char:FindFirstChild(self.Settings.TargetPart) or Utils.GetHead(char)
        if not targetPart then continue end
        
        local distance = Utils.GetDistance(myRoot.Position, targetPart.Position)
        if distance > self.Settings.MaxDistance then continue end
        
        local screenPos, onScreen = Utils.WorldToScreen(targetPart.Position, self.Camera)
        if not onScreen then continue end
        
        if not self.FOVCircle:IsPointInside(screenPos) then continue end
        
        if self.Settings.VisibleCheck and not self:IsVisible(targetPart) then
            continue
        end
        
        local screenSize = self.Camera.ViewportSize
        local center = Vector2.new(screenSize.X / 2, screenSize.Y / 2)
        local distFromCenter = (screenPos - center).Magnitude
        
        if distFromCenter < bestDistance then
            bestDistance = distFromCenter
            bestTarget = {
                Player = player,
                Part = targetPart,
                Distance = distance
            }
        end
    end
    
    return bestTarget
end

function Aimbot:GetAimPosition(target)
    if not target or not target.Part then return nil end
    
    local targetPos = target.Part.Position
    
    if self.Settings.PredictionEnabled then
        local rootPart = Utils.GetRootPart(target.Player.Character)
        if rootPart then
            local velocity = rootPart.AssemblyLinearVelocity or rootPart.Velocity or Vector3.new(0, 0, 0)
            local distance = target.Distance
            local predictionTime = (distance / 1000) * self.Settings.PredictionMultiplier
            targetPos = targetPos + (velocity * predictionTime)
        end
    end
    
    return targetPos
end

function Aimbot:AimAt(position, isMobile)
    local cameraCFrame = self.Camera.CFrame
    local targetCFrame = CFrame.new(cameraCFrame.Position, position)
    
    local smoothness = isMobile and (self.Settings.Smoothness * 1.5) or self.Settings.Smoothness
    local smoothedCFrame = cameraCFrame:Lerp(targetCFrame, smoothness)
    
    self.Camera.CFrame = smoothedCFrame
end

function Aimbot:IsVisible(targetPart)
    if not self.Settings.VisibleCheck then return true end
    
    local myChar = Utils.GetCharacter(self.LocalPlayer)
    if not myChar then return false end
    
    local origin = self.Camera.CFrame.Position
    local direction = (targetPart.Position - origin)
    
    local rayParams = RaycastParams.new()
    rayParams.FilterDescendantsInstances = {myChar, targetPart.Parent}
    rayParams.FilterType = Enum.RaycastFilterType.Blacklist
    rayParams.IgnoreWater = true
    
    local result = Workspace:Raycast(origin, direction, rayParams)
    
    return not result or result.Instance:IsDescendantOf(targetPart.Parent)
end

function Aimbot:Destroy()
    self.FOVCircle:Destroy()
end

CombatModule.Aimbot = Aimbot

-- ═══════════════════════════════════════════════════════════════
-- ESP CLASS
-- ═══════════════════════════════════════════════════════════════

local ESP = {}
ESP.__index = ESP

function ESP.new(camera, localPlayer)
    local self = setmetatable({}, ESP)
    
    self.Camera = camera
    self.LocalPlayer = localPlayer
    
    self.Settings = {
        Enabled = false,
        Boxes = true,
        Names = true,
        Health = true,
        Distance = true,
        Tracers = false,
        MaxDistance = 5000,
        TeamCheck = true,
        UpdateRate = 0.01,
    }
    
    self.Objects = {}
    self.LastUpdate = 0
    
    return self
end

function ESP:CreateDrawings(player)
    if self.Objects[player] then return end
    
    self.Objects[player] = {
        Box = Drawing.new("Square"),
        BoxOutline = Drawing.new("Square"),
        Name = Drawing.new("Text"),
        Health = Drawing.new("Text"),
        HealthBar = Drawing.new("Square"),
        HealthBarOutline = Drawing.new("Square"),
        Distance = Drawing.new("Text"),
        Tracer = Drawing.new("Line"),
    }
    
    local obj = self.Objects[player]
    
    obj.Box.Thickness = 1
    obj.Box.Filled = false
    obj.Box.Color = Color3.fromRGB(255, 255, 255)
    obj.Box.Transparency = 1
    obj.Box.Visible = false
    obj.Box.ZIndex = 2
    
    obj.BoxOutline.Thickness = 3
    obj.BoxOutline.Filled = false
    obj.BoxOutline.Color = Color3.fromRGB(0, 0, 0)
    obj.BoxOutline.Transparency = 1
    obj.BoxOutline.Visible = false
    obj.BoxOutline.ZIndex = 1
    
    obj.Name.Size = 13
    obj.Name.Center = true
    obj.Name.Outline = true
    obj.Name.Color = Color3.fromRGB(255, 255, 255)
    obj.Name.Visible = false
    obj.Name.ZIndex = 3
    
    obj.Health.Size = 12
    obj.Health.Center = false
    obj.Health.Outline = true
    obj.Health.Color = Color3.fromRGB(0, 255, 0)
    obj.Health.Visible = false
    obj.Health.ZIndex = 3
    
    obj.HealthBar.Thickness = 1
    obj.HealthBar.Filled = true
    obj.HealthBar.Color = Color3.fromRGB(0, 255, 0)
    obj.HealthBar.Transparency = 1
    obj.HealthBar.Visible = false
    obj.HealthBar.ZIndex = 2
    
    obj.HealthBarOutline.Thickness = 1
    obj.HealthBarOutline.Filled = false
    obj.HealthBarOutline.Color = Color3.fromRGB(0, 0, 0)
    obj.HealthBarOutline.Transparency = 1
    obj.HealthBarOutline.Visible = false
    obj.HealthBarOutline.ZIndex = 1
    
    obj.Distance.Size = 12
    obj.Distance.Center = true
    obj.Distance.Outline = true
    obj.Distance.Color = Color3.fromRGB(255, 255, 0)
    obj.Distance.Visible = false
    obj.Distance.ZIndex = 3
    
    obj.Tracer.Thickness = 1
    obj.Tracer.Color = Color3.fromRGB(255, 255, 255)
    obj.Tracer.Transparency = 0.7
    obj.Tracer.Visible = false
    obj.Tracer.ZIndex = 1
end

function ESP:RemoveDrawings(player)
    if not self.Objects[player] then return end
    
    for _, drawing in pairs(self.Objects[player]) do
        drawing:Remove()
    end
    
    self.Objects[player] = nil
end

function ESP:UpdatePC()
    if not self.Settings.Enabled then
        for player, _ in pairs(self.Objects) do
            self:RemoveDrawings(player)
        end
        return
    end
    
    local now = tick()
    if now - self.LastUpdate < self.Settings.UpdateRate then return end
    self.LastUpdate = now
    
    for _, player in ipairs(Players:GetPlayers()) do
        if player == self.LocalPlayer then continue end
        self:UpdatePlayer(player)
    end
end

function ESP:UpdateMobile()
    self:UpdatePC()
end

function ESP:UpdatePlayer(player)
    if not Utils.IsAlive(player) then
        if self.Objects[player] then
            for _, obj in pairs(self.Objects[player]) do
                obj.Visible = false
            end
        end
        return
    end
    
    if self.Settings.TeamCheck and player.Team == self.LocalPlayer.Team then
        if self.Objects[player] then
            for _, obj in pairs(self.Objects[player]) do
                obj.Visible = false
            end
        end
        return
    end
    
    local char = Utils.GetCharacter(player)
    local rootPart = Utils.GetRootPart(char)
    local head = Utils.GetHead(char)
    local humanoid = Utils.GetHumanoid(char)
    
    if not rootPart or not head or not humanoid then return end
    
    local myChar = Utils.GetCharacter(self.LocalPlayer)
    if not myChar then return end
    
    local myRoot = Utils.GetRootPart(myChar)
    if not myRoot then return end
    
    local distance = Utils.GetDistance(myRoot.Position, rootPart.Position)
    if distance > self.Settings.MaxDistance then
        if self.Objects[player] then
            for _, obj in pairs(self.Objects[player]) do
                obj.Visible = false
            end
        end
        return
    end
    
    if not self.Objects[player] then
        self:CreateDrawings(player)
    end
    
    local obj = self.Objects[player]
    
    local headPos = head.Position + Vector3.new(0, 0.5, 0)
    local footPos = rootPart.Position - Vector3.new(0, 3, 0)
    
    local headScreen, headOnScreen = Utils.WorldToScreen(headPos, self.Camera)
    local footScreen, footOnScreen = Utils.WorldToScreen(footPos, self.Camera)
    
    if not headOnScreen or not footOnScreen then
        for _, drawing in pairs(obj) do
            drawing.Visible = false
        end
        return
    end
    
    local height = math.abs(headScreen.Y - footScreen.Y)
    local width = height / 2
    
    local boxX = footScreen.X - width / 2
    local boxY = headScreen.Y
    
    if self.Settings.Boxes then
        obj.Box.Size = Vector2.new(width, height)
        obj.Box.Position = Vector2.new(boxX, boxY)
        obj.Box.Visible = true
        
        obj.BoxOutline.Size = Vector2.new(width, height)
        obj.BoxOutline.Position = Vector2.new(boxX, boxY)
        obj.BoxOutline.Visible = true
    else
        obj.Box.Visible = false
        obj.BoxOutline.Visible = false
    end
    
    if self.Settings.Names then
        obj.Name.Text = player.Name
        obj.Name.Position = Vector2.new(footScreen.X, headScreen.Y - 16)
        obj.Name.Visible = true
    else
        obj.Name.Visible = false
    end
    
    if self.Settings.Health then
        local healthPercent = humanoid.Health / humanoid.MaxHealth
        local healthBarHeight = height * healthPercent
        
        local barWidth = 3
        local barX = boxX - barWidth - 2
        local barY = boxY + height - healthBarHeight
        
        obj.HealthBar.Size = Vector2.new(barWidth, healthBarHeight)
        obj.HealthBar.Position = Vector2.new(barX, barY)
        obj.HealthBar.Color = Color3.fromRGB(
            255 * (1 - healthPercent),
            255 * healthPercent,
            0
        )
        obj.HealthBar.Visible = true
        
        obj.HealthBarOutline.Size = Vector2.new(barWidth + 2, height + 2)
        obj.HealthBarOutline.Position = Vector2.new(barX - 1, boxY - 1)
        obj.HealthBarOutline.Visible = true
        
        obj.Health.Text = tostring(math.floor(healthPercent * 100)) .. "%"
        obj.Health.Position = Vector2.new(barX - 2, boxY - 1)
        obj.Health.Color = Color3.fromRGB(
            255 * (1 - healthPercent),
            255 * healthPercent,
            0
        )
        obj.Health.Visible = true
    else
        obj.HealthBar.Visible = false
        obj.HealthBarOutline.Visible = false
        obj.Health.Visible = false
    end
    
    if self.Settings.Distance then
        obj.Distance.Text = math.floor(distance) .. "m"
        obj.Distance.Position = Vector2.new(footScreen.X, footScreen.Y + 2)
        obj.Distance.Visible = true
    else
        obj.Distance.Visible = false
    end
    
    if self.Settings.Tracers then
        local screenSize = self.Camera.ViewportSize
        local center = Vector2.new(screenSize.X / 2, screenSize.Y)
        
        obj.Tracer.From = center
        obj.Tracer.To = footScreen
        obj.Tracer.Visible = true
    else
        obj.Tracer.Visible = false
    end
end

function ESP:Destroy()
    for player, _ in pairs(self.Objects) do
        self:RemoveDrawings(player)
    end
end

CombatModule.ESP = ESP

-- ═══════════════════════════════════════════════════════════════
-- SILENT AIM CLASS (3 Types)
-- ═══════════════════════════════════════════════════════════════

local SilentAim = {}
SilentAim.__index = SilentAim

function SilentAim.new(camera, localPlayer)
    local self = setmetatable({}, SilentAim)
    
    self.Camera = camera
    self.LocalPlayer = localPlayer
    
    self.Type1 = {
        Enabled = false,
        FOV = 100,
        HitChance = 100,
        TargetPart = "Head",
        FOVCircle = FOVCircle.new(Color3.fromRGB(255, 0, 0), false, camera),
    }
    
    self.Type2 = {
        Enabled = false,
        FOV = 120,
        HitChance = 95,
        TargetPart = "UpperTorso",
        PredictionEnabled = true,
        PredictionMultiplier = 0.15,
        FOVCircle = FOVCircle.new(Color3.fromRGB(0, 255, 0), false, camera),
    }
    
    self.Type3 = {
        Enabled = false,
        FOV = 200,
        HitChance = 100,
        TargetPart = "Head",
        PredictionEnabled = true,
        PredictionMultiplier = 0.2,
        IgnoreWalls = true,
        FOVCircle = FOVCircle.new(Color3.fromRGB(0, 0, 255), false, camera),
    }
    
    return self
end

function SilentAim:UpdateType1PC()
    self.Type1.FOVCircle:SetVisible(self.Type1.Enabled)
    self.Type1.FOVCircle:SetRadius(self.Type1.FOV)
    self.Type1.FOVCircle:Update()
    
    if not self.Type1.Enabled then return nil end
    if math.random(1, 100) > self.Type1.HitChance then return nil end
    
    return self:GetTarget(self.Type1, false)
end

function SilentAim:UpdateType1Mobile()
    return self:UpdateType1PC()
end

function SilentAim:UpdateType2PC()
    self.Type2.FOVCircle:SetVisible(self.Type2.Enabled)
    self.Type2.FOVCircle:SetRadius(self.Type2.FOV)
    self.Type2.FOVCircle:Update()
    
    if not self.Type2.Enabled then return nil end
    if math.random(1, 100) > self.Type2.HitChance then return nil end
    
    return self:GetTarget(self.Type2, true)
end

function SilentAim:UpdateType2Mobile()
    return self:UpdateType2PC()
end

function SilentAim:UpdateType3PC()
    self.Type3.FOVCircle:SetVisible(self.Type3.Enabled)
    self.Type3.FOVCircle:SetRadius(self.Type3.FOV)
    self.Type3.FOVCircle:Update()
    
    if not self.Type3.Enabled then return nil end
    if math.random(1, 100) > self.Type3.HitChance then return nil end
    
    return self:GetTarget(self.Type3, true)
end

function SilentAim:UpdateType3Mobile()
    return self:UpdateType3PC()
end

function SilentAim:GetTarget(config, usePrediction)
    local myChar = Utils.GetCharacter(self.LocalPlayer)
    if not myChar then return nil end
    
    local myRoot = Utils.GetRootPart(myChar)
    if not myRoot then return nil end
    
    local bestTarget = nil
    local bestDistance = math.huge
    
    for _, player in ipairs(Players:GetPlayers()) do
        if player == self.LocalPlayer then continue end
        if not Utils.IsAlive(player) then continue end
        
        local char = Utils.GetCharacter(player)
        local targetPart = char:FindFirstChild(config.TargetPart) or Utils.GetHead(char)
        if not targetPart then continue end
        
        local targetPos = targetPart.Position
        
        if usePrediction and config.PredictionEnabled then
            local rootPart = Utils.GetRootPart(char)
            if rootPart then
                local velocity = rootPart.AssemblyLinearVelocity or rootPart.Velocity or Vector3.new(0, 0, 0)
                local distance = Utils.GetDistance(myRoot.Position, targetPos)
                local predictionTime = (distance / 1000) * config.PredictionMultiplier
                targetPos = targetPos + (velocity * predictionTime)
            end
        end
        
        local screenPos, onScreen = Utils.WorldToScreen(targetPos, self.Camera)
        if not onScreen then continue end
        
        if not config.FOVCircle:IsPointInside(screenPos) then continue end
        
        local screenSize = self.Camera.ViewportSize
        local center = Vector2.new(screenSize.X / 2, screenSize.Y / 2)
        local distFromCenter = (screenPos - center).Magnitude
        
        if distFromCenter < bestDistance then
            bestDistance = distFromCenter
            bestTarget = targetPos
        end
    end
    
    return bestTarget
end

function SilentAim:Destroy()
    self.Type1.FOVCircle:Destroy()
    self.Type2.FOVCircle:Destroy()
    self.Type3.FOVCircle:Destroy()
end

CombatModule.SilentAim = SilentAim

-- ═══════════════════════════════════════════════════════════════
-- TRIGGERBOT CLASS
-- ═══════════════════════════════════════════════════════════════

local Triggerbot = {}
Triggerbot.__index = Triggerbot

function Triggerbot.new(camera, localPlayer, mouse)
    local self = setmetatable({}, Triggerbot)
    
    self.Camera = camera
    self.LocalPlayer = localPlayer
    self.Mouse = mouse
    
    self.Settings = {
        Enabled = false,
        Delay = 0.05,
        TeamCheck = true,
    }
    
    self.LastShot = 0
    
    return self
end

function Triggerbot:UpdatePC()
    if not self.Settings.Enabled then return end
    
    local target = self.Mouse.Target
    if not target then return end
    
    local player = Players:GetPlayerFromCharacter(target.Parent)
    if not player or player == self.LocalPlayer then return end
    
    if not Utils.IsAlive(player) then return end
    
    if self.Settings.TeamCheck and player.Team == self.LocalPlayer.Team then
        return
    end
    
    local now = tick()
    if now - self.LastShot >= self.Settings.Delay then
        mouse1press()
        task.wait(0.01)
        mouse1release()
        self.LastShot = now
    end
end

function Triggerbot:UpdateMobile()
    if not self.Settings.Enabled then return end
    
    local screenSize = self.Camera.ViewportSize
    local center = Vector2.new(screenSize.X / 2, screenSize.Y / 2)
    
    local ray = self.Camera:ViewportPointToRay(center.X, center.Y)
    
    local rayParams = RaycastParams.new()
    rayParams.FilterDescendantsInstances = {Utils.GetCharacter(self.LocalPlayer)}
    rayParams.FilterType = Enum.RaycastFilterType.Blacklist
    
    local result = Workspace:Raycast(ray.Origin, ray.Direction * 1000, rayParams)
    
    if not result then return end
    
    local player = Players:GetPlayerFromCharacter(result.Instance.Parent)
    if not player or player == self.LocalPlayer then return end
    
    if not Utils.IsAlive(player) then return end
    
    if self.Settings.TeamCheck and player.Team == self.LocalPlayer.Team then
        return
    end
    
    local now = tick()
    if now - self.LastShot >= self.Settings.Delay then
        local VirtualInputManager = game:GetService("VirtualInputManager")
        VirtualInputManager:SendMouseButtonEvent(center.X, center.Y, 0, true, game, 0)
        task.wait(0.01)
        VirtualInputManager:SendMouseButtonEvent(center.X, center.Y, 0, false, game, 0)
        self.LastShot = now
    end
end

CombatModule.Triggerbot = Triggerbot

-- ═══════════════════════════════════════════════════════════════
-- MAIN CONSTRUCTOR
-- ═══════════════════════════════════════════════════════════════

function CombatModule.new(localPlayer, camera, mouse)
    local self = setmetatable({}, CombatModule)
    
    self.LocalPlayer = localPlayer or Players.LocalPlayer
    self.Camera = camera or Workspace.CurrentCamera
    self.Mouse = mouse or self.LocalPlayer:GetMouse()
    
    self.IsMobile = IsMobile
    self.IsPC = IsPC
    
    self.Aimbot = Aimbot.new(self.Camera, self.LocalPlayer)
    self.ESP = ESP.new(self.Camera, self.LocalPlayer)
    self.SilentAim = SilentAim.new(self.Camera, self.LocalPlayer)
    self.Triggerbot = Triggerbot.new(self.Camera, self.LocalPlayer, self.Mouse)
    
    return self
end

function CombatModule:Update()
    if self.IsPC then
        self.Aimbot:UpdatePC()
        self.ESP:UpdatePC()
        self.SilentAim:UpdateType1PC()
        self.SilentAim:UpdateType2PC()
        self.SilentAim:UpdateType3PC()
        self.Triggerbot:UpdatePC()
    else
        self.Aimbot:UpdateMobile()
        self.ESP:UpdateMobile()
        self.SilentAim:UpdateType1Mobile()
        self.SilentAim:UpdateType2Mobile()
        self.SilentAim:UpdateType3Mobile()
        self.Triggerbot:UpdateMobile()
    end
end

function CombatModule:Destroy()
    self.Aimbot:Destroy()
    self.ESP:Destroy()
    self.SilentAim:Destroy()
end

return CombatModule
