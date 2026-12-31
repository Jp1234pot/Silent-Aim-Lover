--==============================================================
-- Another silentAim
--==============================================================
local Config = {
	Enabled = true,

	-- target
	FOV = 150,                    
	MaxDistance = 2000,
	TeamCheck = true,
	AliveCheck = true,
	VisibleCheck = true,
	RequireTool = false,          
	TargetToolCheck = false,      
	AimPart = "Head",             
  
	-- performance
	UpdateRate = 45,              -- hard-clamp to <= 45 Hz
	MaxTargets = 20,
	MaxPlayersScan = 64,
	VisibilityInterval = 0.12,
	MaxVisibilityChecks = 3,      

	-- 1 = Strong, 0 = Off.
	Humanization = 0.55,
	JitterRadius = 0.14,          -- studs before strength scaling
	HitboxSafety = 0.16,         
	SwitchAdvantage = 0.12,
	MinTargetHold = 0.12,

	-- applies only to FireServer / InvokeServer.
	-- Ray methods remain synced so it doesn't actually override the game behavior.
	TimingJitter = true,
	MaxShotDelay = 0.012,         -- hard-clamp to 30 ms

	-- ray
	CameraOriginTolerance = 14,   
	MinimumRayDot = 0.35,

	RemoteKeywords = {
		"fire", "shoot", "shot", "bullet", "projectile",
		"weapon", "gun", "raycast", "attack", "sword",
		"melee", "bow", "crossbow", "slingshot", "throw"
	},

	ToggleKey = Enum.KeyCode.RightShift,
	Debug = false
}

--// Delta API fallbacks
local getEnv = getgenv or function()
	return _G
end

local env = getEnv()
local oldAPI = env.UniversalSilentAim
if oldAPI and oldAPI.Destroy then
	pcall(oldAPI.Destroy)
end

local cloneRef = cloneref or function(object)
	return object
end

local newCClosure = newcclosure or function(callback)
	return callback
end

local checkCaller = checkcaller or function()
	return false
end

local unpackFn = table.unpack or unpack
local Players = cloneRef(game:GetService("Players"))
local Workspace = cloneRef(game:GetService("Workspace"))
local RunService = cloneRef(game:GetService("RunService"))
local UserInputService = cloneRef(game:GetService("UserInputService"))

local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse()
local RNG = Random.new()

local TWO_PI = math.pi * 2
local FALLBACK_PARTS = {
	"Head",
	"UpperTorso",
	"Torso",
	"LowerTorso",
	"HumanoidRootPart"
}

local states = {}
local playerList = {}
local connections = {}

local selected = nil
local activeCamera = Workspace.CurrentCamera
local switchNotBefore = 0
local scanning = false
local destroyed = false

local remoteCache = setmetatable({}, {
	__mode = "k"
})

local visibilityIgnore = {}
local visibilityCharacter = nil
local visibilityParams = RaycastParams.new()
visibilityParams.FilterType = Enum.RaycastFilterType.Exclude
visibilityParams.IgnoreWater = true

--==============================================================
-- stuff
--==============================================================

local function addConnection(connection)
	connections[#connections + 1] = connection
	return connection
end

local function rebuildPlayerList()
	table.clear(playerList)

	for _, player in ipairs(Players:GetPlayers()) do
		playerList[#playerList + 1] = player
	end
end

local function getAimPart(character)
	local configured = character:FindFirstChild(Config.AimPart)
	if configured and configured:IsA("BasePart") then
		return configured
	end

	for index = 1, #FALLBACK_PARTS do
		local part = character:FindFirstChild(FALLBACK_PARTS[index])
		if part and part:IsA("BasePart") then
			return part
		end
	end

	return nil
end

local function getCurrentTarget()
	if not Config.Enabled then
		return nil
	end

	local state = selected
	if not state then
		return nil
	end

	local character = state.character
	local humanoid = state.humanoid
	local part = state.part

	if not character or not character.Parent then
		return nil
	end

	if not part or not part.Parent then
		return nil
	end

	if Config.AliveCheck and (not humanoid or humanoid.Health <= 0) then
		return nil
	end

	return state
end

--==============================================================
-- #2 stuff
--==============================================================

local function updateTargets()
	activeCamera = Workspace.CurrentCamera
	local camera = activeCamera

	if not camera then
		selected = nil
		return
	end

	for _, state in pairs(states) do
		state.seen = false
	end

	local localCharacter = LocalPlayer.Character
	if Config.RequireTool then
		if not localCharacter or not localCharacter:FindFirstChildOfClass("Tool") then
			selected = nil
			return
		end
	end

	if visibilityCharacter ~= localCharacter then
		visibilityCharacter = localCharacter
		visibilityIgnore[1] = localCharacter
		visibilityIgnore[2] = nil
		visibilityParams.FilterDescendantsInstances = visibilityIgnore
	end

	local now = os.clock()
	local cameraPosition = camera.CFrame.Position
	local viewport = camera.ViewportSize
	local centerX = viewport.X * 0.5
	local centerY = viewport.Y * 0.5

	local fov = math.max(10, Config.FOV)
	local maxDistance = math.max(1, Config.MaxDistance)
	local maxTargets = math.clamp(math.floor(Config.MaxTargets), 1, 64)
	local maxPlayers = math.clamp(math.floor(Config.MaxPlayersScan), 1, 100)
	local visibilityInterval = math.max(0.05, Config.VisibilityInterval)
	local maxVisibilityChecks = math.clamp(
		math.floor(Config.MaxVisibilityChecks),
		1,
		8
	)

	local humanization = math.clamp(Config.Humanization, 0, 1)
	local candidateCount = 0
	local visibilityChecks = 0

	local best = nil
	local bestScore = -1

	local weightedChoice = nil
	local totalWeight = 0

	local count = math.min(#playerList, maxPlayers)

	for index = 1, count do
		local player = playerList[index]

		if player ~= LocalPlayer then
			local character = player.Character

			if character and character.Parent then
				if not Config.TeamCheck
					or not LocalPlayer.Team
					or player.Team ~= LocalPlayer.Team
					or player.Neutral
				then
					local humanoid = character:FindFirstChildOfClass("Humanoid")

					if humanoid and (not Config.AliveCheck or humanoid.Health > 0) then
						if not Config.TargetToolCheck
							or character:FindFirstChildOfClass("Tool")
						then
							local part = getAimPart(character)

							if part then
								local position = part.Position
								local distance = (position - cameraPosition).Magnitude

								if distance <= maxDistance then
									local screenPoint, onScreen =
										camera:WorldToViewportPoint(position)

									if onScreen and screenPoint.Z > 0 then
										local dx = screenPoint.X - centerX
										local dy = screenPoint.Y - centerY
										local screenDistance =
											math.sqrt(dx * dx + dy * dy)

										if screenDistance <= fov then
											local state = states[player]

											if not state then
												state = {
													player = player,
													score = 0,
													seen = false,
													visible = false,
													nextVisibility = 0,
													lastOffset = nil,
													lastDelay = -1
												}
												states[player] = state
											end

											if state.character ~= character
												or state.humanoid ~= humanoid
											then
												state.character = character
												state.humanoid = humanoid
												state.part = part
												state.visible = false
												state.nextVisibility = 0
												state.lastOffset = nil
											elseif state.part ~= part then
												state.part = part
												state.visible = false
												state.nextVisibility = 0
											end

											candidateCount += 1

											if Config.VisibleCheck then
												if now >= state.nextVisibility
													and visibilityChecks < maxVisibilityChecks
												then
													visibilityChecks += 1

													state.nextVisibility =
														now
														+ visibilityInterval
														+ visibilityChecks * 0.002

													local result = Workspace:Raycast(
														cameraPosition,
														position - cameraPosition,
														visibilityParams
													)

													state.visible =
														not result
														or result.Instance:IsDescendantOf(character)
												end

												if not state.visible then
													if candidateCount >= maxTargets then
														break
													end
													continue
												end
											end

											local fovScore =
												1 - screenDistance / fov

											local distanceScore =
												1 - math.clamp(
													distance / maxDistance,
													0,
													1
												)

											local visibilityScore =
												state.visible and 1 or 0.6

											local exposure = math.clamp(
												(part.Size.Magnitude
													/ math.max(distance, 1)) * 18,
												0,
												1
											)

											local score = math.clamp(
												fovScore * 0.42
													+ distanceScore * 0.23
													+ visibilityScore * 0.20
													+ exposure * 0.15,
												0,
												1
											)

											state.score = score
											state.seen = true

											if score > bestScore then
												best = state
												bestScore = score
											end
                      
											if humanization > 0 and score > 0 then
												local exponent =
													2 + 8 * (1 - humanization)

												local weight = score ^ exponent
												totalWeight += weight

												if RNG:NextNumber() * totalWeight
													<= weight
												then
													weightedChoice = state
												end
											end

											if candidateCount >= maxTargets then
												break
											end
										end
									end
								end
							end
						end
					end
				end
			end
		end
	end

	if humanization <= 0 then
		-- deterministic
		selected = best
		return
	end

	local choice = weightedChoice or best

	if not choice then
		selected = nil
		return
	end

	if not selected or not selected.seen then
		selected = choice
		switchNotBefore =
			now + math.max(0, Config.MinTargetHold) * humanization
		return
	end

	if choice ~= selected
		and now >= switchNotBefore
		and choice.score >= selected.score
			+ math.max(0, Config.SwitchAdvantage)
				* (0.4 + 0.6 * humanization)
	then
		selected = choice
		switchNotBefore =
			now + math.max(0, Config.MinTargetHold) * humanization
	end
end

--==============================================================
-- humanization
--==============================================================

local function twoGaussian()
  -- Hmm, Hi.
	local u1 = math.max(1e-7, 1 - RNG:NextNumber())
	local u2 = RNG:NextNumber()
	local magnitude = math.sqrt(-2 * math.log(u1))
	local angle = TWO_PI * u2

	return math.clamp(
		magnitude * math.cos(angle),
		-2.5,
		2.5
	), math.clamp(
		magnitude * math.sin(angle),
		-2.5,
		2.5
	)
end

local function getAimPoint(state)
	local part = state.part
	local center = part.Position
	local strength = Config.Humanization
  
	if strength <= 0 then
		return center
	end

	local radius = math.max(0, Config.JitterRadius) * strength
	if radius <= 0.0001 then
		return center
	end

	local size = part.Size
	if size.Magnitude <= 0.05 then
		return center
	end

	local safety = math.clamp(Config.HitboxSafety, 0.05, 0.3)

	if part:IsA("MeshPart") then
		safety *= 0.65
	end

	-- every offset is bounded inside the local-space box.
	-- Thus the accuracy cap cannot push the aim point outside that box.
	local maxX = math.min(radius, size.X * safety)
	local maxY = math.min(radius, size.Y * safety)
	local maxZ = math.min(radius, size.Z * safety)

	if maxX + maxY + maxZ <= 0.003 then
		return center
	end

	local gaussianX, gaussianY = twoGaussian()
	local gaussianZ = twoGaussian()

	local offset = Vector3.new(
		math.clamp(gaussianX * 0.5 * maxX, -maxX, maxX),
		math.clamp(gaussianY * 0.5 * maxY, -maxY, maxY),
		math.clamp(gaussianZ * 0.5 * maxZ, -maxZ, maxZ)
	)

	local previous = state.lastOffset
	if previous and (offset - previous).Magnitude < 0.00001 then
		offset = Vector3.new(
			math.clamp(offset.X + maxX * 0.37, -maxX, maxX),
			math.clamp(offset.Y - maxY * 0.29, -maxY, maxY),
			math.clamp(offset.Z + maxZ * 0.31, -maxZ, maxZ)
		)
	end

	state.lastOffset = offset

	local aim = center + part.CFrame:VectorToWorldSpace(offset)

	-- non-finite fallback
	if aim.X ~= aim.X or aim.Y ~= aim.Y or aim.Z ~= aim.Z then
		return center
	end

	return aim
end

local function getShotDelay(state)
	local strength = Config.Humanization

	if strength <= 0 or not Config.TimingJitter then
		return 0
	end

	local maximum =
		math.clamp(Config.MaxShotDelay, 0, 0.03) * strength

	if maximum <= 0.0001 then
		return 0
	end

	local gaussian = twoGaussian()
	local delay = math.clamp(
		maximum * (0.35 + gaussian * 0.22),
		0,
		maximum
	)

	if delay == state.lastDelay then
		if delay < maximum then
			delay = math.min(maximum, delay + maximum * 0.013)
		else
			delay = math.max(0, delay - maximum * 0.013)
		end
	end

	state.lastDelay = delay
	return delay
end

--==============================================================
-- Eay
--==============================================================

local function isCameraShot(origin, direction)
	local camera = activeCamera
	if not camera then
		return false
	end

	if direction.Magnitude <= 0.0001 then
		return false
	end

	if (origin - camera.CFrame.Position).Magnitude
		> Config.CameraOriginTolerance
	then
		return false
	end

	return direction.Unit:Dot(camera.CFrame.LookVector)
		>= math.clamp(Config.MinimumRayDot, -1, 1)
end

local function rewriteDirection(origin, oldDirection, aim)
	local length = oldDirection.Magnitude
	local delta = aim - origin

	if length <= 0.0001 or delta.Magnitude <= 0.0001 then
		return oldDirection
	end

	-- preserve the games original ray length.
	return delta.Unit * length
end

--==============================================================
-- remote filters
--==============================================================

local function isWeaponRemote(remote)
	local cached = remoteCache[remote]
	if cached ~= nil then
		return cached
	end

	local allowed = false
	local success, path = pcall(remote.GetFullName, remote)

	if success then
		path = string.lower(path)

		for index = 1, #Config.RemoteKeywords do
			if string.find(
				path,
				Config.RemoteKeywords[index],
				1,
				true
			) then
				allowed = true
				break
			end
		end
	end

	remoteCache[remote] = allowed
	return allowed
end

local oldNamecall

local function rewriteRemote(remote, state, ...)
	local camera = activeCamera
	if not camera then
		return oldNamecall(remote, ...)
	end

	local arguments = table.pack(...)
	local scanCount = math.min(arguments.n, 16)

	local cameraPosition = camera.CFrame.Position
	local origin = cameraPosition
	local originVectorIndex = 0
	local originCFrameIndex = 0

	for index = 1, scanCount do
		local value = arguments[index]
		local valueType = typeof(value)

		if valueType == "Vector3"
			and value.Magnitude > 1.5
			and (value - cameraPosition).Magnitude
				<= Config.CameraOriginTolerance
			and typeof(arguments[index + 1]) == "Vector3"
		then
			origin = value
			originVectorIndex = index
			break
		elseif valueType == "CFrame"
			and (value.Position - cameraPosition).Magnitude
				<= Config.CameraOriginTolerance
			and typeof(arguments[index + 1]) == "Vector3"
		then
			origin = value.Position
			originCFrameIndex = index
			break
		end
	end

	local aim = getAimPoint(state)
	local changed = false
	local screenX, screenY

	for index = 1, scanCount do
		local value = arguments[index]
		local valueType = typeof(value)

		if valueType == "Vector3" then
			if index ~= originVectorIndex then
				local magnitude = value.Magnitude
				local followsOrigin =
					(originVectorIndex > 0
						and index == originVectorIndex + 1)
					or (originCFrameIndex > 0
						and index == originCFrameIndex + 1)

				local isDirection =
					(magnitude >= 0.65 and magnitude <= 1.35)
					or followsOrigin

				if isDirection then
					if magnitude > 0.0001 then
						arguments[index] =
							rewriteDirection(origin, value, aim)
						changed = true
					end
				else
					-- standalone non-unit Vector3 will be treated as position.
					arguments[index] = aim
					changed = true
				end
			end

		elseif valueType == "CFrame" then
			if index ~= originCFrameIndex then
				-- preserved rotation, replaced translation.
				arguments[index] = value + (aim - value.Position)
				changed = true
			end

		elseif valueType == "Vector2" then
			if not screenX then
				local viewportPoint =
					camera:WorldToViewportPoint(aim)
				screenX = viewportPoint.X
				screenY = viewportPoint.Y
			end

			arguments[index] = Vector2.new(screenX, screenY)
			changed = true

		elseif valueType == "Instance" then
			if value:IsA("BasePart") then
				arguments[index] = state.part
				changed = true
			elseif value:IsA("Player") then
				arguments[index] = state.player
				changed = true
			elseif value:IsA("Model")
				and value:FindFirstChildOfClass("Humanoid")
			then
				arguments[index] = state.character
				changed = true
			end
		end
	end

	if changed then
		local delay = getShotDelay(state)
		if delay > 0.0005 then
			task.wait(delay)
		end
	end

	return oldNamecall(
		remote,
		unpackFn(arguments, 1, arguments.n)
	)
end

--==============================================================
-- __index
--==============================================================

local oldIndex

local function indexHook(self, key)
	local value = oldIndex(self, key)

	if scanning
		or checkCaller()
		or self ~= Mouse
		or not Config.Enabled
	then
		return value
	end

	if key ~= "Hit" and key ~= "Target" and key ~= "UnitRay" then
		return value
	end

	local state = getCurrentTarget()
	if not state then
		return value
	end

	if key == "Target" then
		return state.part
	end

	local aim = getAimPoint(state)

	if key == "Hit" then
		return CFrame.new(aim)
	end

	if key == "UnitRay" and typeof(value) == "Ray" then
		return Ray.new(
			value.Origin,
			rewriteDirection(value.Origin, value.Direction, aim)
		)
	end

	return value
end

--==============================================================
-- workspace, camera, __namecall layers
--==============================================================

local function namecallHook(self, ...)
	if scanning or checkCaller() or not Config.Enabled then
		return oldNamecall(self, ...)
	end

	local method = getnamecallmethod()

	local isWorkspace = self == Workspace
	local isCamera = self == activeCamera

	local workspaceMethod =
		isWorkspace
		and (
			method == "Raycast"
			or method == "FindPartOnRay"
			or method == "FindPartOnRayWithIgnoreList"
			or method == "FindPartOnRayWithWhitelist"
			or method == "FindPartOnRayWithTerritory"
		)

	local cameraMethod =
		isCamera
		and (
			method == "ViewportPointToRay"
			or method == "ScreenPointToRay"
		)

	local remoteMethod =
		method == "FireServer" or method == "InvokeServer"

	if not workspaceMethod and not cameraMethod and not remoteMethod then
		return oldNamecall(self, ...)
	end

	local state = getCurrentTarget()
	if not state then
		return oldNamecall(self, ...)
	end

	-- Workspace:Raycast(origin, direction, params)
	if method == "Raycast" and isWorkspace then
		local origin, direction = ...

		if typeof(origin) == "Vector3"
			and typeof(direction) == "Vector3"
			and isCameraShot(origin, direction)
		then
			local aim = getAimPoint(state)

			return oldNamecall(
				self,
				origin,
				rewriteDirection(origin, direction, aim),
				select(3, ...)
			)
		end

		return oldNamecall(self, ...)
	end

	-- Legacy FindPartOnRay family
	if workspaceMethod then
		local ray = ...

		if typeof(ray) == "Ray"
			and isCameraShot(ray.Origin, ray.Direction)
		then
			local aim = getAimPoint(state)
			local newRay = Ray.new(
				ray.Origin,
				rewriteDirection(ray.Origin, ray.Direction, aim)
			)

			local hit, position, normal, material = oldNamecall(
				self,
				newRay,
				select(2, ...)
			)

			-- preserved whatevr is lefted
			return state.part, aim, normal, material
		end

		return oldNamecall(self, ...)
	end

	-- camera ray builders
	if cameraMethod then
		local ray = oldNamecall(self, ...)

		if typeof(ray) == "Ray" then
			local aim = getAimPoint(state)

			return Ray.new(
				ray.Origin,
				rewriteDirection(ray.Origin, ray.Direction, aim)
			)
		end

		return ray
	end

	-- remote traffic
	if remoteMethod
		and (
			self:IsA("RemoteEvent")
			or self:IsA("RemoteFunction")
		)
		and isWeaponRemote(self)
	then
		return rewriteRemote(self, state, ...)
	end

	return oldNamecall(self, ...)
end

--==============================================================
-- hookmetamethod with raw-metatable fallback
--==============================================================

local hookMode
local gameMetatable
local metatableWasReadonly = true

if hookmetamethod and getnamecallmethod then
	hookMode = "hookmetamethod"

	oldIndex = hookmetamethod(
		game,
		"__index",
		newCClosure(indexHook)
	)

	oldNamecall = hookmetamethod(
		game,
		"__namecall",
		newCClosure(namecallHook)
	)
else
	hookMode = "raw"
	gameMetatable = getrawmetatable(game)

	if isreadonly then
		metatableWasReadonly = isreadonly(gameMetatable)
	end

	setreadonly(gameMetatable, false)

	oldIndex = gameMetatable.__index
	oldNamecall = gameMetatable.__namecall

	gameMetatable.__index = newCClosure(indexHook)
	gameMetatable.__namecall = newCClosure(namecallHook)

	setreadonly(gameMetatable, metatableWasReadonly)
end

--==============================================================
-- runtime and clean disable/unhook
--==============================================================

local API = {
	Config = Config
}

function API.SetEnabled(enabled)
	Config.Enabled = not not enabled

	if not Config.Enabled then
		selected = nil
	end
end

function API.SetHumanization(strength)
	Config.Humanization =
		math.clamp(tonumber(strength) or 0, 0, 1)
end

function API.GetTarget()
	local state = getCurrentTarget()

	if state then
		return state.player, state.part
	end

	return nil, nil
end

function API.Destroy()
	if destroyed then
		return
	end

	destroyed = true
	Config.Enabled = false
	selected = nil

	for index = 1, #connections do
		pcall(function()
			connections[index]:Disconnect()
		end)
	end

	if hookMode == "hookmetamethod" then
		pcall(hookmetamethod, game, "__index", oldIndex)
		pcall(hookmetamethod, game, "__namecall", oldNamecall)
	elseif gameMetatable then
		pcall(function()
			setreadonly(gameMetatable, false)
			gameMetatable.__index = oldIndex
			gameMetatable.__namecall = oldNamecall
			setreadonly(gameMetatable, metatableWasReadonly)
		end)
	end

	table.clear(states)
	table.clear(playerList)

	if env.UniversalSilentAim == API then
		env.UniversalSilentAim = nil
	end
end

rebuildPlayerList()

addConnection(Players.PlayerAdded:Connect(function(player)
	playerList[#playerList + 1] = player
end))

addConnection(Players.PlayerRemoving:Connect(function(player)
	states[player] = nil

	for index = 1, #playerList do
		if playerList[index] == player then
			table.remove(playerList, index)
			break
		end
	end

	if selected and selected.player == player then
		selected = nil
	end
end))

addConnection(UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Config.ToggleKey then
		API.SetEnabled(not Config.Enabled)
	end
end))

local accumulator = 0
local lastErrorWarning = 0

addConnection(RunService.Heartbeat:Connect(function(deltaTime)
	if destroyed then
		return
	end

	if not Config.Enabled then
		accumulator = 0
		selected = nil
		return
	end

	accumulator += math.min(deltaTime, 0.1)

	local interval =
		1 / math.clamp(Config.UpdateRate, 1, 45)

	local updates = 0

	-- preventing clamped loops
	while accumulator >= interval and updates < 2 do
		accumulator -= interval
		updates += 1

		scanning = true
		local success, err = pcall(updateTargets)
		scanning = false

		if not success then
			selected = nil

			if Config.Debug and os.clock() - lastErrorWarning > 2 then
				lastErrorWarning = os.clock()
				warn("[Universal Silent Aim]", err)
			end
		end
	end

	if accumulator > interval * 2 then
		accumulator = interval * 2
	end
end))

env.UniversalSilentAim = API

print("[Universal Silent Aim] Loaded")
print("RightShift: toggle | API:", "getgenv().UniversalSilentAim")
