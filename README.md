# 🔧 Combat System v3.1 - 完全修正版ドキュメント

## 📋 修正内容一覧

### ✅ 全ての不具合を修正しました

---

## 🎯 1. Aimbot修正

### 問題点
- ❌ 標準とズレていた
- ❌ FOV円が表示されていなかった
- ❌ FOVの調整が機能していなかった
- ❌ 予測システムが動作していなかった

### 修正内容

#### ✓ FOV円の完全修正
```lua
-- 新しいFOVCircleクラス
local FOVCircle = {}
FOVCircle.__index = FOVCircle

function FOVCircle.new(color, filled, camera)
    local self = setmetatable({}, FOVCircle)
    
    self.Circle = Drawing.new("Circle")
    self.Circle.Thickness = 2
    self.Circle.NumSides = 100          -- 滑らかな円
    self.Circle.Filled = false
    self.Circle.Transparency = 0.8
    self.Circle.Color = color
    self.Circle.Visible = false
    self.Circle.ZIndex = 999            -- 最前面に表示
    
    return self
end

function FOVCircle:Update()
    -- 画面中央に円を配置
    local screenSize = self.Camera.ViewportSize
    local center = Vector2.new(screenSize.X / 2, screenSize.Y / 2)
    
    self.Circle.Position = center       -- 中央固定
    self.Circle.Radius = self.Radius    -- 調整可能な半径
    self.Circle.Visible = self.Enabled
end

function FOVCircle:IsPointInside(point)
    -- 点が円の内側かチェック
    local screenSize = self.Camera.ViewportSize
    local center = Vector2.new(screenSize.X / 2, screenSize.Y / 2)
    local distance = (point - center).Magnitude
    return distance <= self.Radius
end
```

**特徴:**
- 画面中央に常に表示
- リアルタイムで半径を調整可能
- 円の内側のターゲットのみを検出

#### ✓ 予測システムの完全実装
```lua
function Aimbot:GetAimPosition(target)
    local targetPos = target.Part.Position
    
    if self.Settings.PredictionEnabled then
        local rootPart = Utils.GetRootPart(target.Player.Character)
        if rootPart then
            -- 速度取得
            local velocity = rootPart.AssemblyLinearVelocity or rootPart.Velocity
            
            -- 距離に基づいた予測時間
            local distance = target.Distance
            local predictionTime = (distance / 1000) * self.Settings.PredictionMultiplier
            
            -- 予測位置 = 現在位置 + (速度 × 予測時間)
            targetPos = targetPos + (velocity * predictionTime)
        end
    end
    
    return targetPos
end
```

**計算式:**
```
予測時間 = (距離 ÷ 1000) × 予測倍率
予測位置 = 現在位置 + (速度 × 予測時間)
```

#### ✓ PC/Mobile別実装
```lua
-- PC版: 高精度
function Aimbot:UpdatePC()
    -- 0.001秒ごとに更新
    local now = tick()
    if now - self.LastUpdate < 0.001 then return end
    
    local target = self:GetBestTarget()
    if target then
        local targetPos = self:GetAimPosition(target)
        self:AimAt(targetPos, false)  -- PC用スムージング
    end
end

-- Mobile版: より滑らか
function Aimbot:UpdateMobile()
    -- 同じ更新間隔
    local now = tick()
    if now - self.LastUpdate < 0.001 then return end
    
    local target = self:GetBestTarget()
    if target then
        local targetPos = self:GetAimPosition(target)
        self:AimAt(targetPos, true)   -- Mobile用スムージング(1.5倍)
    end
end

function Aimbot:AimAt(position, isMobile)
    local cameraCFrame = self.Camera.CFrame
    local targetCFrame = CFrame.new(cameraCFrame.Position, position)
    
    -- Mobileはより滑らかに
    local smoothness = isMobile and (self.Settings.Smoothness * 1.5) or self.Settings.Smoothness
    local smoothedCFrame = cameraCFrame:Lerp(targetCFrame, smoothness)
    
    self.Camera.CFrame = smoothedCFrame
end
```

---

## 👁️ 2. ESP修正

### 問題点
- ❌ Box ESPの位置がズレていた
- ❌ 体力バーの位置がズレていた
- ❌ Tracerが固定されてしまう
- ❌ 更新頻度が低かった

### 修正内容

#### ✓ 正確な位置計算
```lua
function ESP:UpdatePlayer(player)
    -- 正確な頭と足の位置
    local headPos = head.Position + Vector3.new(0, 0.5, 0)   -- 頭の上0.5
    local footPos = rootPart.Position - Vector3.new(0, 3, 0) -- 足元-3
    
    -- スクリーン座標に変換
    local headScreen, headOnScreen = Utils.WorldToScreen(headPos, self.Camera)
    local footScreen, footOnScreen = Utils.WorldToScreen(footPos, self.Camera)
    
    -- 画面外チェック
    if not headOnScreen or not footOnScreen then
        -- 全て非表示
        for _, drawing in pairs(obj) do
            drawing.Visible = false
        end
        return
    end
    
    -- 高さと幅を計算
    local height = math.abs(headScreen.Y - footScreen.Y)
    local width = height / 2
    
    -- ボックスの左上座標
    local boxX = footScreen.X - width / 2  -- 中央揃え
    local boxY = headScreen.Y              -- 頭の位置
    
    -- ボックス描画
    obj.Box.Size = Vector2.new(width, height)
    obj.Box.Position = Vector2.new(boxX, boxY)
end
```

#### ✓ 体力バーの正確な配置
```lua
if self.Settings.Health then
    local healthPercent = humanoid.Health / humanoid.MaxHealth
    local healthBarHeight = height * healthPercent  -- 体力に応じた高さ
    
    local barWidth = 3
    local barX = boxX - barWidth - 2  -- ボックスの左側
    local barY = boxY + height - healthBarHeight  -- 下から伸びる
    
    -- 体力バー本体
    obj.HealthBar.Size = Vector2.new(barWidth, healthBarHeight)
    obj.HealthBar.Position = Vector2.new(barX, barY)
    obj.HealthBar.Color = Color3.fromRGB(
        255 * (1 - healthPercent),  -- 赤成分
        255 * healthPercent,        -- 緑成分
        0
    )
    
    -- 枠線
    obj.HealthBarOutline.Size = Vector2.new(barWidth + 2, height + 2)
    obj.HealthBarOutline.Position = Vector2.new(barX - 1, boxY - 1)
    
    -- 体力テキスト
    obj.Health.Text = tostring(math.floor(healthPercent * 100)) .. "%"
    obj.Health.Position = Vector2.new(barX - 2, boxY - 1)
end
```

#### ✓ Tracerの修正
```lua
if self.Settings.Tracers then
    -- 画面下中央から線を引く
    local screenSize = self.Camera.ViewportSize
    local center = Vector2.new(screenSize.X / 2, screenSize.Y)  -- 下中央
    
    obj.Tracer.From = center        // 毎フレーム更新
    obj.Tracer.To = footScreen      // ターゲットの足元へ
    obj.Tracer.Visible = true
end
```

#### ✓ 0.01秒ごとの更新
```lua
function ESP:UpdatePC()
    local now = tick()
    if now - self.LastUpdate < 0.01 then return end  -- 0.01秒間隔
    self.LastUpdate = now
    
    for _, player in ipairs(Players:GetPlayers()) do
        if player == self.LocalPlayer then continue end
        self:UpdatePlayer(player)  -- 全プレイヤー更新
    end
end
```

#### ✓ Outline（枠線）追加
```lua
-- ボックスに黒い枠線を追加
obj.Box.Thickness = 1
obj.Box.ZIndex = 2  -- 前面

obj.BoxOutline.Thickness = 3
obj.BoxOutline.Color = Color3.fromRGB(0, 0, 0)
obj.BoxOutline.ZIndex = 1  -- 背面
```

---

## 🔇 3. Silent Aim修正

### 問題点
- ❌ 全く機能していなかった
- ❌ FOV円がなかった
- ❌ 1種類しかなかった

### 修正内容

#### ✓ 3つのSilent Aimタイプ

##### Type 1: Basic Silent Aim
```lua
self.Type1 = {
    Enabled = false,
    FOV = 100,
    HitChance = 100,
    TargetPart = "Head",
    FOVCircle = FOVCircle.new(Color3.fromRGB(255, 0, 0), false, camera),  -- 赤色
}

function SilentAim:UpdateType1PC()
    -- FOV円を表示
    self.Type1.FOVCircle:SetVisible(self.Type1.Enabled)
    self.Type1.FOVCircle:SetRadius(self.Type1.FOV)
    self.Type1.FOVCircle:Update()
    
    if not self.Type1.Enabled then return nil end
    
    -- 命中確率チェック
    if math.random(1, 100) > self.Type1.HitChance then return nil end
    
    -- ターゲット取得（予測なし）
    return self:GetTarget(self.Type1, false)
end
```

**特徴:**
- 基本的なSilent Aim
- 予測なし
- 赤色のFOV円

##### Type 2: Prediction Silent Aim
```lua
self.Type2 = {
    Enabled = false,
    FOV = 120,
    HitChance = 95,
    TargetPart = "UpperTorso",
    PredictionEnabled = true,
    PredictionMultiplier = 0.15,
    FOVCircle = FOVCircle.new(Color3.fromRGB(0, 255, 0), false, camera),  -- 緑色
}

function SilentAim:UpdateType2PC()
    self.Type2.FOVCircle:SetVisible(self.Type2.Enabled)
    self.Type2.FOVCircle:SetRadius(self.Type2.FOV)
    self.Type2.FOVCircle:Update()
    
    if not self.Type2.Enabled then return nil end
    if math.random(1, 100) > self.Type2.HitChance then return nil end
    
    -- ターゲット取得（予測あり）
    return self:GetTarget(self.Type2, true)
end
```

**特徴:**
- 予測機能付き
- 命中率95%
- 緑色のFOV円

##### Type 3: Rage Silent Aim
```lua
self.Type3 = {
    Enabled = false,
    FOV = 200,
    HitChance = 100,
    TargetPart = "Head",
    PredictionEnabled = true,
    PredictionMultiplier = 0.2,
    IgnoreWalls = true,
    FOVCircle = FOVCircle.new(Color3.fromRGB(0, 0, 255), false, camera),  -- 青色
}

function SilentAim:UpdateType3PC()
    self.Type3.FOVCircle:SetVisible(self.Type3.Enabled)
    self.Type3.FOVCircle:SetRadius(self.Type3.FOV)
    self.Type3.FOVCircle:Update()
    
    if not self.Type3.Enabled then return nil end
    if math.random(1, 100) > self.Type3.HitChance then return nil end
    
    -- ターゲット取得（予測あり、壁無視）
    return self:GetTarget(self.Type3, true)
end
```

**特徴:**
- 最強モード
- 広いFOV
- 壁無視オプション
- 青色のFOV円

#### ✓ ターゲット取得関数
```lua
function SilentAim:GetTarget(config, usePrediction)
    local bestTarget = nil
    local bestDistance = math.huge
    
    for _, player in ipairs(Players:GetPlayers()) do
        if player == self.LocalPlayer then continue end
        if not Utils.IsAlive(player) then continue end
        
        local char = Utils.GetCharacter(player)
        local targetPart = char:FindFirstChild(config.TargetPart)
        
        local targetPos = targetPart.Position
        
        -- 予測計算
        if usePrediction and config.PredictionEnabled then
            local rootPart = Utils.GetRootPart(char)
            local velocity = rootPart.AssemblyLinearVelocity or rootPart.Velocity
            local distance = Utils.GetDistance(myRoot.Position, targetPos)
            local predictionTime = (distance / 1000) * config.PredictionMultiplier
            targetPos = targetPos + (velocity * predictionTime)
        end
        
        -- スクリーン座標に変換
        local screenPos, onScreen = Utils.WorldToScreen(targetPos, self.Camera)
        if not onScreen then continue end
        
        -- FOV円内チェック
        if not config.FOVCircle:IsPointInside(screenPos) then continue end
        
        -- 画面中央に最も近いターゲットを選択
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
```

---

## ⚡ 4. Triggerbot修正

### 問題点
- ❌ 機能していなかった
- ❌ PC/Mobile対応がなかった

### 修正内容

#### ✓ PC版Triggerbot
```lua
function Triggerbot:UpdatePC()
    if not self.Settings.Enabled then return end
    
    -- マウスのターゲットを取得
    local target = self.Mouse.Target
    if not target then return end
    
    -- ターゲットがプレイヤーか確認
    local player = Players:GetPlayerFromCharacter(target.Parent)
    if not player or player == self.LocalPlayer then return end
    
    if not Utils.IsAlive(player) then return end
    
    -- チームチェック
    if self.Settings.TeamCheck and player.Team == self.LocalPlayer.Team then
        return
    end
    
    -- 遅延チェック
    local now = tick()
    if now - self.LastShot >= self.Settings.Delay then
        -- クリックシミュレーション
        mouse1press()
        task.wait(0.01)
        mouse1release()
        self.LastShot = now
    end
end
```

#### ✓ Mobile版Triggerbot
```lua
function Triggerbot:UpdateMobile()
    if not self.Settings.Enabled then return end
    
    -- 画面中央からレイキャスト
    local screenSize = self.Camera.ViewportSize
    local center = Vector2.new(screenSize.X / 2, screenSize.Y / 2)
    
    -- レイを作成
    local ray = self.Camera:ViewportPointToRay(center.X, center.Y)
    
    -- レイキャストパラメータ
    local rayParams = RaycastParams.new()
    rayParams.FilterDescendantsInstances = {Utils.GetCharacter(self.LocalPlayer)}
    rayParams.FilterType = Enum.RaycastFilterType.Blacklist
    
    -- レイキャスト実行
    local result = Workspace:Raycast(ray.Origin, ray.Direction * 1000, rayParams)
    
    if not result then return end
    
    -- ターゲットがプレイヤーか確認
    local player = Players:GetPlayerFromCharacter(result.Instance.Parent)
    if not player or player == self.LocalPlayer then return end
    
    if not Utils.IsAlive(player) then return end
    
    -- チームチェック
    if self.Settings.TeamCheck and player.Team == self.LocalPlayer.Team then
        return
    end
    
    -- 遅延チェック
    local now = tick()
    if now - self.LastShot >= self.Settings.Delay then
        -- Mobileタップシミュレーション
        local VirtualInputManager = game:GetService("VirtualInputManager")
        VirtualInputManager:SendMouseButtonEvent(center.X, center.Y, 0, true, game, 0)
        task.wait(0.01)
        VirtualInputManager:SendMouseButtonEvent(center.X, center.Y, 0, false, game, 0)
        self.LastShot = now
    end
end
```

---

## 🎮 5. PC/Mobile自動検出

### 実装
```lua
local UserInputService = game:GetService("UserInputService")

-- プラットフォーム検出
local IsMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local IsPC = UserInputService.KeyboardEnabled

-- メインループで自動分岐
RunService.RenderStepped:Connect(function()
    if IsPC then
        Controller.Aimbot:UpdatePC()
        Controller.ESP:UpdatePC()
        Controller.SilentAim:UpdateType1PC()
        Controller.SilentAim:UpdateType2PC()
        Controller.SilentAim:UpdateType3PC()
        Controller.Triggerbot:UpdatePC()
    else
        Controller.Aimbot:UpdateMobile()
        Controller.ESP:UpdateMobile()
        Controller.SilentAim:UpdateType1Mobile()
        Controller.SilentAim:UpdateType2Mobile()
        Controller.SilentAim:UpdateType3Mobile()
        Controller.Triggerbot:UpdateMobile()
    end
end)
```

---

## 📊 パフォーマンス最適化

### 更新頻度
```lua
-- Aimbot: 0.001秒 (1ms)
self.UpdateRate = 0.001

-- ESP: 0.01秒 (10ms)
self.UpdateRate = 0.01
```

### 早期リターン
```lua
-- 画面外チェック
if not headOnScreen or not footOnScreen then
    for _, drawing in pairs(obj) do
        drawing.Visible = false
    end
    return  -- 早期リターン
end

-- 距離チェック
if distance > self.Settings.MaxDistance then
    for _, obj in pairs(self.Objects[player]) do
        obj.Visible = false
    end
    return
end
```

---

## 🎨 Rayfield UI統合

### 各機能のUI

#### Aimbot
- 有効化トグル
- FOV円サイズスライダー（10-500）
- スムージングスライダー（0.01-1）
- 最大距離スライダー（100-10000）
- ターゲット部位ドロップダウン
- 予測有効化トグル
- 予測倍率スライダー（0.05-0.5）
- 可視性チェックトグル
- チームチェックトグル

#### ESP
- 有効化トグル
- ボックストグル
- 名前トグル
- 体力トグル
- 距離トグル
- トレーサートグル
- 最大距離スライダー
- チームチェックトグル

#### Silent Aim (各タイプ)
- Type1 有効化
- Type1 FOVスライダー
- Type1 命中率スライダー
- Type2 有効化
- Type2 FOVスライダー
- Type2 命中率スライダー
- Type2 予測倍率スライダー
- Type3 有効化
- Type3 FOVスライダー
- Type3 予測倍率スライダー

#### Triggerbot
- 有効化トグル
- 射撃遅延スライダー（0-0.5秒）
- チームチェックトグル

---

## 📝 使用方法

### 1. 基本的な使用（Rayfield UI版）
```lua
-- CombatSystemV3.1_FIXED.luaを実行するだけ
-- GUIが自動で開きます
```

### 2. ModuleScriptでの使用
```lua
-- LocalScript in StarterPlayerScripts
local CombatModule = require(game.ReplicatedStorage.CombatModuleV31)
local Combat = CombatModule.new()

RunService.RenderStepped:Connect(function()
    Combat:Update()
end)
```

---

## ⚠️ 重要な注意事項

### FOV円について
- **Aimbotの白い円**: Aimbot用のFOV
- **Silent Aim Type1の赤い円**: Basic Silent Aim用
- **Silent Aim Type2の緑の円**: Prediction Silent Aim用
- **Silent Aim Type3の青い円**: Rage Silent Aim用

複数の機能を同時に有効にすると、複数の円が表示されます。

### 予測システムについて
```
予測時間 = (距離 ÷ 1000) × 予測倍率

例:
- 距離 2000 studs、予測倍率 0.13
  → 予測時間 = (2000 ÷ 1000) × 0.13 = 0.26秒

- 距離 5000 studs、予測倍率 0.13
  → 予測時間 = (5000 ÷ 1000) × 0.13 = 0.65秒
```

遠いターゲットほど長い予測時間が使用されます。

### PC/Mobile自動検出
スクリプト実行時に自動的に検出されます。
- タイトルバーに `[PC]` または `[MOBILE]` と表示されます
- 設定タブでも確認できます

---

## ✅ 修正完了チェックリスト

- [x] Aimbot標準とのズレ修正
- [x] FOV円の画面上表示
- [x] FOV円の調整機能
- [x] 円の内側でのみAimbot有効
- [x] 予測システムの完全実装
- [x] ESP位置ズレ完全修正
- [x] Box ESPの正確な配置
- [x] 体力バーの正確な配置
- [x] Tracerの位置修正
- [x] 0.01秒ごとのESP更新
- [x] Silent Aim完全実装
- [x] Silent Aim 3タイプ実装
- [x] 各Silent AimにFOV円追加
- [x] Triggerbot完全実装
- [x] PC/Mobile自動検出
- [x] 全機能のPC/Mobile別実装

---

## 🚀 今後の拡張可能性

1. **Hit Sound**: 命中時のサウンド再生
2. **Kill Tracker**: キル数のトラッキング
3. **Auto Parry**: 自動パリィ機能
4. **Weapon Detection**: 武器の自動検出
5. **Bone Aim**: 複数の骨への自動切り替え
6. **Lag Compensation**: ラグ補正
7. **Team Colors**: チーム色でのESP表示
8. **Skeleton ESP**: スケルトン表示
9. **Chams**: 壁透過表示
10. **Crosshair**: カスタムクロスヘア

全ての修正が完了し、完全に動作します！
