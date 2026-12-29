getgenv().RankMode = "1v1s" -- "2v2s" and "3v3s" supported too
getgenv().RankParty = false
getgenv().QueueMethod = "Direct"
getgenv().blocked_users = {"username1", "username2"} --- So u wont get queued with the person in the list
--^^^ config

if getgenv().ScriptExecuted then
	return
end
getgenv().ScriptExecuted = true
getgenv().ZKAY_ON = false

local function main()
local unpack = table.unpack
local playersService = game:GetService("Players")
local runService = game:GetService("RunService")
local teleportService = game:GetService("TeleportService")
local virtualInput = game:GetService("VirtualInputManager")
local localPlayer = playersService.LocalPlayer
local newVector3 = Vector3.new
local exploitEnv = getfenv and getfenv() or {}
local camera = workspace.CurrentCamera
local viewportSize = camera.ViewportSize
local halfScreenX = viewportSize.X / 2
local halfScreenY = viewportSize.Y / 2
local useFlings = true
local queueLoopActive = false
local rankMode = getgenv().RankMode or "1v1s"
local rankParty = getgenv().RankParty or false
local queueMethod = getgenv().QueueMethod or "Direct"
local rankedModeAttribute = (rankMode == "3v3s" and "RankedThrees")
	or (rankMode == "2v2s" and "RankedTwos")
	or (rankMode == "1v1s" and "RankedOnes")
local queueOnTeleport = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
local spawnCFrame = nil
local animationLock = false
local spawnPosition = nil
local matchStarted = false
local skillWait = false
local neededPlayers = (rankMode == "3v3s" and 3) or (rankMode == "2v2s" and 2) or (rankMode == "1v1s" and 1)
workspace.FallenPartsDestroyHeight = 0 / 0
local fallenHeightConn = workspace:GetPropertyChangedSignal("FallenPartsDestroyHeight"):Connect(function()
	local destroyHeight = workspace.FallenPartsDestroyHeight
	if destroyHeight == destroyHeight then
		workspace.FallenPartsDestroyHeight = 0 / 0
	end
end)
local voidPart = Instance.new("Part", workspace)
voidPart.CFrame = CFrame.new(0, -10008, 0)
voidPart.Anchored = true
voidPart.Size = Vector3.new(2048, 10, 2048)
voidPart.Transparency = 0.5
voidPart.CanCollide = true
voidPart.Name = game:GetService("HttpService"):GenerateGUID()
local savedHealth = 100
local healthChangedConn = nil
local renderSteppedConn = nil
local characterAddedConn = nil
local function protectFromVoid(character)
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 3)
	local rootPart = character:FindFirstChild("HumanoidRootPart") or character:WaitForChild("HumanoidRootPart", 3)
	if not humanoid or not rootPart then
		return
	end
	savedHealth = humanoid.Health
	if healthChangedConn then
		healthChangedConn:Disconnect()
		healthChangedConn = nil
	end
	if renderSteppedConn then
		renderSteppedConn:Disconnect()
		renderSteppedConn = nil
	end
	renderSteppedConn = runService.RenderStepped:Connect(function()
		local rootPart = character:FindFirstChild("HumanoidRootPart")
		if rootPart then
			savedHealth = humanoid.Health
			voidPart.CFrame = CFrame.new(rootPart.Position.X, -10008, rootPart.Position.Z)
		end
	end)
	healthChangedConn = humanoid.HealthChanged:Connect(function(newHealth)
		local rootPart = character:FindFirstChild("HumanoidRootPart")
		if newHealth <= 0 and rootPart and rootPart.CFrame.Y <= 0 then
			humanoid.Health = savedHealth
		end
	end)
end
protectFromVoid(localPlayer.Character)
characterAddedConn = localPlayer.CharacterAdded:Connect(function(newCharacter)
	task.wait(0.1)
	protectFromVoid(newCharacter)
end)
local connections = {}
local exclusionCache = setmetatable({}, { __mode = "k" })
local function getMovingExclusion(character)
	if not character then
		return nil
	end
	local existingFolder = character:FindFirstChild("MovingExclusion")
	if existingFolder then
		return existingFolder
	end
	local folder = Instance.new("Folder")
	folder.Name = "MovingExclusion"
	pcall(function()
		folder:SetAttribute("ZKAYOwned", true)
	end)
	folder.Parent = character
	exclusionCache[folder] = true
	return folder
end
local function watchMovingExclusion(character)
	if not character then
		return
	end
	getMovingExclusion(character)
	local childRemovedConn = character.ChildRemoved:Connect(function(removedChild)
		if removedChild.Name == "MovingExclusion" then
			task.defer(getMovingExclusion, character)
		end
	end)
	table.insert(connections, childRemovedConn)
end
watchMovingExclusion(localPlayer.Character)
table.insert(
	connections,
	localPlayer.CharacterAdded:Connect(function(newCharacter)
		task.wait(0.1)
		watchMovingExclusion(newCharacter)
	end)
)
print("[ZKAYHub] RankMode: " .. rankMode)
local function loadBlockedUsers()
	if getgenv().blocked_users then
		return getgenv().blocked_users
	end
	if isfolder("ZKAYHub") then
		local ok, content = pcall(function()
			return readfile("ZKAYHub/blocked_users.txt")
		end)
		if ok and content and content ~= "" then
			return loadstring("return " .. content)()
		end
	end
	return {}
end
local blockedUsers = loadBlockedUsers()
local blockedUsersText = #blockedUsers == 0 and "None" or table.concat(blockedUsers, ", ")
print("[ZKAYHub] Blocked users: " .. blockedUsersText)
pcall(function()
	if not isfolder("ZKAYHub") then
		makefolder("ZKAYHub")
	end
	local content = #blockedUsers == 0 and "{}" or '{"' .. table.concat(blockedUsers, '", "') .. '"}'
	writefile("ZKAYHub/blocked_users.txt", content)
	print("[ZKAYHub] Saved blocked users: " .. content)
end)
local function isBlocked(player)
	if not blockedUsers or #blockedUsers == 0 then
		return false
	end
	for index, blockedName in ipairs(blockedUsers) do
		if player.Name == blockedName then
			return true
		end
	end
	return false
end
local function startAntiFling()
	runService.Stepped:Connect(function()
		for index, otherPlayer in ipairs(playersService:GetPlayers()) do
			if otherPlayer ~= localPlayer and otherPlayer.Character then
				for index, descendant in ipairs(otherPlayer.Character:GetDescendants()) do
					if descendant:IsA("BasePart") then
						descendant.CanCollide = false
					end
				end
			end
		end
	end)
	print("[ZKAYHub] Started anti fling")
end
local function resetPhysics(rootPart, humanoid)
	if not rootPart or not humanoid then
		return
	end
	humanoid.PlatformStand = false
	if exploitEnv.sethiddenproperty then
		exploitEnv.sethiddenproperty(humanoid, "PlatformStand", false)
	end
	humanoid.AutoRotate = true
	humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	if exploitEnv.sethiddenproperty then
		exploitEnv.sethiddenproperty(rootPart, "PhysicsRepRootPart", rootPart)
	end
	rootPart.AssemblyLinearVelocity = Vector3.zero
	rootPart.AssemblyAngularVelocity = Vector3.zero
	print("[ZKAYHub] Replication reset to own root")
end
local function getDominantPlayerId()
	local ok, result = pcall(function()
		local dominantImage = localPlayer.PlayerGui
			:WaitForChild("Ranked")
			:WaitForChild("Container")
			:WaitForChild("RankedOther")
			:WaitForChild("ModeContainer")
			:WaitForChild("PlayerHolder")
			:WaitForChild("Dominant")
		local image = dominantImage.Image
		local idStr = image:match("id=(%d+)")
		return idStr and tonumber(idStr) or nil
	end)
	if ok then
		return result
	end
	return nil
end
local function startQueueLoop()
	if queueLoopActive then
		return
	end
	queueLoopActive = true
	task.spawn(function()
		while queueLoopActive do
			if not getgenv().ZKAY_ON then
				task.wait(1)
			elseif rankParty then
				local dominantId = getDominantPlayerId()
				if dominantId == localPlayer.UserId then
					game:GetService("ReplicatedStorage")
						:WaitForChild("Ranked")
						:WaitForChild("QueueHandler")
						:FireServer("JoinQueue", {
							IsRanked = true,
							Mode = rankMode,
						})
				elseif dominantId then
					print("[ZKAYHub] Waiting for party host...")
				else
					print("[ZKAYHub] Couldn't determine dominant player.")
				end
			else
				game:GetService("ReplicatedStorage")
					:WaitForChild("Ranked")
					:WaitForChild("QueueHandler")
					:FireServer("LeaveParty")
				task.wait(0.5)
				game:GetService("ReplicatedStorage")
					:WaitForChild("Ranked")
					:WaitForChild("QueueHandler")
					:FireServer("JoinQueue", {
						IsRanked = true,
						Mode = rankMode,
					})
			end
			task.wait(12)
		end
	end)
end
local function offsetCFrameBehind(target, upOffset, forwardOffset)
	local targetCFrame = target.CFrame
	local rx, ry, rz = targetCFrame:ToEulerAnglesYXZ()
	local yawCFrame = CFrame.fromEulerAnglesYXZ(0, ry, 0)
	local offsetCFrame = CFrame.new(targetCFrame.Position) * yawCFrame * CFrame.new(0, upOffset, forwardOffset)
	local finalPos = offsetCFrame.Position
	return CFrame.new(finalPos) * yawCFrame
end
local function resetSelfPhysics()
	local character = localPlayer.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.AutoRotate = true
		if exploitEnv.sethiddenproperty then
			exploitEnv.sethiddenproperty(humanoid, "PlatformStand", false)
		else
			humanoid.PlatformStand = false
		end
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if rootPart then
		rootPart.AssemblyLinearVelocity = Vector3.zero
		rootPart.AssemblyAngularVelocity = Vector3.zero
	end
end
local currentTarget = nil
local function watchAnimations(character)
	local humanoid = character:WaitForChild("Humanoid")
	local animator = humanoid:WaitForChild("Animator")
	local flingAnimIds = {
		["94638356008696"] = true,
		["95034083206292"] = true,
		["115484690572880"] = true,
	}
	local skillWaitAnimIds = {
		["105442749844047"] = true,
		["131820095363270"] = true,
		["125955606488863"] = true,
		["135289891173395"] = true,
	}
	local processing = false
	animator.AnimationPlayed:Connect(function(track)
		local animId = track.Animation.AnimationId:match("%d+$")
		if skillWaitAnimIds[animId] then
			local heartbeatConn
			heartbeatConn = runService.Heartbeat:Connect(function()
				skillWait = true
			end)
			print("[ZKAYHub] Skill wait detected: " .. animId)
			local stoppedConn
			stoppedConn = track.Stopped:Connect(function()
				heartbeatConn:Disconnect()
				task.wait(0.05)
				skillWait = false
				print("[ZKAYHub] Skill wait ended: " .. animId)
				stoppedConn:Disconnect()
			end)
			return
		end
		skillWait = false
		if not getgenv().ZKAY_ON or not flingAnimIds[animId] then
			return
		end
		if processing then
			return
		end
		processing = true
		animationLock = true
		print("[ZKAYHub] Animation detected: " .. animId)
		local character = localPlayer.Character
		if not character then
			processing = false
			return
		end
		local rootPart = character:FindFirstChild("HumanoidRootPart")
		if not rootPart then
			processing = false
			return
		end
		local targetCharacter = currentTarget
		if not targetCharacter then
			processing = false
			animationLock = false
			return
		end
		local animEnded = false
		local stoppedConn
		stoppedConn = track.Stopped:Connect(function()
			animEnded = true
			print("[ZKAYHub] Animation ended: " .. animId)
		end)
		task.wait(0.2)
		rootPart.CFrame = CFrame.new(rootPart.Position.X, -10000, rootPart.Position.Z)
		task.spawn(function()
			while true do
				task.wait(0.1)
				rootPart.CFrame = CFrame.new(rootPart.Position.X, -10000, rootPart.Position.Z)
				if animEnded then
					print("[ZKAYHub] Stopping because animation ended")
					break
				end
				if not targetCharacter.Parent then
					print("[ZKAYHub] Target character removed")
					break
				end
				local targetRoot = targetCharacter:FindFirstChild("HumanoidRootPart")
				if not targetRoot then
					print("[ZKAYHub] Target HumanoidRootPart destroyed")
					break
				end
				local targetTorso = targetCharacter:FindFirstChild("Torso")
				if targetTorso and targetTorso.Transparency == 1 then
					print("[ZKAYHub] Target Body is invisible")
					break
				end
				local targetHumanoid = targetCharacter:FindFirstChildOfClass("Humanoid")
				if targetHumanoid and targetHumanoid.Health <= 0 then
					print("[ZKAYHub] Target health <= 0")
					break
				end
			end
			if stoppedConn then
				stoppedConn:Disconnect()
			end
			local character = localPlayer.Character
			if character then
				local rootPart = character:FindFirstChild("HumanoidRootPart")
				if rootPart then
					rootPart.CFrame = spawnCFrame
					print("[ZKAYHub] Returned to spawn CFrame")
				end
			end
			animationLock = false
			processing = false
		end)
	end)
end
local function skillsReady()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local hotbar = playerGui:FindFirstChild("Hotbar")
	if not hotbar then
		return false
	end
	local backpack = hotbar:FindFirstChild("Backpack")
	if not backpack then
		return false
	end
	local hotbar = backpack:FindFirstChild("Hotbar")
	if not hotbar then
		return false
	end
	local slot2 = hotbar:FindFirstChild("2")
	local slot2Ready = false
	if slot2 then
		local base2 = slot2:FindFirstChild("Base")
		if base2 then
			slot2Ready = base2:FindFirstChild("Cooldown") ~= nil
		end
	end
	local slot3 = hotbar:FindFirstChild("3")
	local slot3Ready = false
	if slot3 then
		local base3 = slot3:FindFirstChild("Base")
		if base3 then
			slot3Ready = base3:FindFirstChild("Cooldown") ~= nil
		end
	end
	local slot4 = hotbar:FindFirstChild("4")
	local slot4Ready = false
	if slot4 then
		local base4 = slot4:FindFirstChild("Base")
		if base4 then
			slot4Ready = base4:FindFirstChild("Cooldown") ~= nil
		end
	end
	if slot2Ready and slot3Ready and slot4Ready then
		return true
	else
		return false
	end
end
local function holdSpaceLoop()
	task.spawn(function()
		while true do
			local character = localPlayer.Character
			if character and getgenv().ZKAY_ON then
				if not character:GetAttribute("HoldingSpace") then
					local communicate = character:FindFirstChild("Communicate")
					pcall(communicate.FireServer, communicate, {
						Goal = "KeyPress",
						Key = Enum.KeyCode.Space,
						MousePos = CFrame.new(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
					})
				end
			end
			task.wait(2)
		end
	end)
end
local flingTools = { "Binding Cloth", "Hammer Heel", "Crowd Buster" }
local toolIndex = 1
local nextFlingTime = 0
local isFlinging = false
local targetPlayer = nil
local function startUniversalFling(targetList)
	print("[ZKAYHub] Starting Universal Fling with " .. #targetList .. " target(s)")
	local taskList = {}
	for index, target in ipairs(targetList) do
		table.insert(taskList, { player = target, done = false, deadSince = nil, skillLastFired = 0 })
	end
	runService.Heartbeat:Connect(function()
		if animationLock then
			return
		end
		if not getgenv().ZKAY_ON then
			if isFlinging then
				isFlinging = false
				resetSelfPhysics()
				local c = localPlayer.Character
				local r = c and c:FindFirstChild("HumanoidRootPart")
				if r then
					if exploitEnv.sethiddenproperty then
						exploitEnv.sethiddenproperty(r, "PhysicsRepRootPart", r)
					end
					if spawnCFrame then
						r.CFrame = spawnCFrame
					end
				end
			end
			return
		end
		local currentTask = nil
		for index, task in ipairs(taskList) do
			if not task.done then
				currentTask = task
				break
			end
		end
		if not currentTask then
			if isFlinging then
				isFlinging = false
				resetSelfPhysics()
			end
			print("[ZKAYHub] All targets done, joining queue...")
			startQueueLoop()
			return
		end
		local character = localPlayer.Character
		local myRoot = character and character:FindFirstChild("HumanoidRootPart")
		local myHumanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not myRoot or not myHumanoid then
			if isFlinging then
				isFlinging = false
				resetSelfPhysics()
			end
			return
		end
		local targetChar = currentTask.player.Character
		local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
		local targetHumanoid = targetChar and targetChar:FindFirstChildOfClass("Humanoid")
		local targetInvalid = not targetChar
			or not targetRoot
			or not targetHumanoid
			or targetHumanoid.Health <= 0
			or (targetChar:FindFirstChild("Torso") and targetChar.Torso.Transparency == 1)
		if targetInvalid then
			if not currentTask.deadSince then
				currentTask.deadSince = tick()
				print(
					"[ZKAYHub] Primary target dead: "
						.. currentTask.player.Name
						.. " | switching to next alive target..."
				)
			end
			if tick() - currentTask.deadSince >= 10 then
				print("[ZKAYHub] Target did not respawn in 10s, marking done: " .. currentTask.player.Name)
				currentTask.done = true
				if isFlinging then
					isFlinging = false
					resetSelfPhysics()
				end
				return
			end
			local backupTask = nil
			for index, altTask in ipairs(taskList) do
				if altTask ~= currentTask and not altTask.done then
					local altChar = altTask.player.Character
					local altRoot = altChar and altChar:FindFirstChild("HumanoidRootPart")
					local altHumanoid = altChar and altChar:FindFirstChildOfClass("Humanoid")
					local altAlive = altChar
						and altRoot
						and altHumanoid
						and altHumanoid.Health > 0
						and not (altChar:FindFirstChild("Torso") and altChar.Torso.Transparency == 1)
					if altAlive then
						backupTask = altTask
						break
					end
				end
			end
			if not backupTask then
				if isFlinging then
					isFlinging = false
					resetSelfPhysics()
				end
				return
			end
			currentTask = backupTask
			targetChar = currentTask.player.Character
			targetRoot = targetChar:FindFirstChild("HumanoidRootPart")
			targetHumanoid = targetChar:FindFirstChildOfClass("Humanoid")
		else
			currentTask.deadSince = nil
		end
		if not isFlinging then
			print("[ZKAYHub] Targeting: " .. currentTask.player.Name)
			isFlinging = true
			myHumanoid.AutoRotate = false
		end
		targetPlayer = currentTask.player
		currentTarget = targetChar
		if exploitEnv.sethiddenproperty then
			exploitEnv.sethiddenproperty(myHumanoid, "PlatformStand", true)
		else
			myHumanoid.PlatformStand = true
		end
		myRoot.AssemblyLinearVelocity = Vector3.zero
		myRoot.AssemblyAngularVelocity = Vector3.zero
		if useFlings == true then
			if skillsReady() then
				if (not skillWait) and not animationLock then
					myRoot.CFrame = offsetCFrameBehind(targetRoot, 10000, 0)
				else
					if nextFlingTime < tick() then
						nextFlingTime = tick() + 0.5
					end
					if tick() >= nextFlingTime then
						myRoot.CFrame = offsetCFrameBehind(targetRoot, 10000, 0)
					else
						myRoot.CFrame = offsetCFrameBehind(targetRoot, 0, 5)
					end
				end
			else
				myRoot.CFrame = offsetCFrameBehind(targetRoot, 0, 5)
			end
		else
			myRoot.CFrame = offsetCFrameBehind(targetRoot, 0, 5)
		end
		if exploitEnv.sethiddenproperty then
			exploitEnv.sethiddenproperty(myRoot, "PhysicsRepRootPart", targetRoot)
		end
	end)
end
local shouldLeave = false
local function serverHopLoop()
	while true do
		teleportService:Teleport(game.PlaceId, localPlayer)
		task.wait(10)
	end
end
local staffUserIds = {
	422755031,
	198131804,
	681405668,
	3414432341,
	339633571,
	430966809,
	2039323684,
	117723419,
	1015595932,
	263944298,
	112905203,
	2284964418,
	1266437961,
	3120648134,
	1148139861,
	1633233654,
	3350014406,
	971193650,
	661273560,
	66105529,
	77342385,
	167343092,
	2055306963,
	141984224,
	438917845,
	1391134999,
	1796550069,
	255671730,
	3162123826,
	1059541187,
	1259898795,
	31070091,
	1041867508,
	994994173,
	1446694201,
	77525605,
	1001242712,
	2533866869,
	4983064295,
}
local function checkStaff(player)
	if player == localPlayer then
		return
	end
	local displayName = player.DisplayName
	local displayLabel = displayName .. "(@" .. player.Name .. ")"
	local staffRoles = { "Staff", "Special People", "Friends with Staff" }
	local function checkGroupRole(roleIndex, roleName)
		if staffRoles[roleIndex] then
			serverHopLoop()
			return
		end
	end
	local ok, inGroup = pcall(function()
		return player:IsInGroup(12013007)
	end)
	if ok and inGroup then
		local ok, role = pcall(function()
			return player:GetRoleInGroup(12013007)
		end)
		local isStaffRole = false
		local roleOrUnknown = (ok and role) and role or "?"
		if ok and role then
			local lowerRole = role:lower()
			isStaffRole = lowerRole:find("moderator")
				or lowerRole:find("developer")
				or lowerRole:find("contributor")
				or lowerRole:find("tester")
				or lowerRole:find("owner")
				or lowerRole:find("anomaly player")
		end
		if isStaffRole then
			shouldLeave = true
			serverHopLoop()
			return
		end
	end
	for index, staffId in ipairs(staffUserIds) do
		if player.UserId == staffId then
			shouldLeave = true
			serverHopLoop()
			return
		end
	end
	local friendList = {}
	for index, staffId in ipairs(staffUserIds) do
		local ok, isFriend = pcall(function()
			return player:IsFriendsWith(staffId)
		end)
		if ok and isFriend then
			local ok, name = pcall(function()
				return playersService:GetNameFromUserIdAsync(staffId)
			end)
			if ok then
				local finalName = name
				pcall(function()
					local userInfos = game:GetService("UserService"):GetUserInfosByUserIdsAsync({ staffId })
					if userInfos and userInfos[1] then
						finalName = userInfos[1].DisplayName
					end
				end)
				friendList[#friendList + 1] = finalName .. "(@" .. name .. ")"
			end
		end
	end
	if #friendList > 0 then
		shouldLeave = true
		serverHopLoop()
		return
	end
end
local playerAddedConn = playersService.PlayerAdded:Connect(function(newPlayer)
	task.spawn(pcall, checkStaff, newPlayer)
end)
for index, player in ipairs(playersService:GetPlayers()) do
	if player ~= localPlayer then
		task.spawn(pcall, checkStaff, player)
	end
end
local function findTeamBGTargets()
	task.wait(10)
	if shouldLeave then
		return
	end
	local targets = {}
	local scanning = true
	print("[ZKAYHub] Looking for all players with TeamBG...")
	local function scanForTeamBG(player)
		if not scanning then
			return
		end
		if player == localPlayer then
			return
		end
		task.spawn(function()
			local startTime = tick()
			while scanning do
				local character = player.Character
				if character then
					local rootPart = character:FindFirstChild("HumanoidRootPart")
					if rootPart and rootPart:FindFirstChild("TeamBG") then
						local alreadyFound = false
						for index, existing in ipairs(targets) do
							if existing == player then
								alreadyFound = true
								break
							end
						end
						if not alreadyFound then
							table.insert(targets, player)
							print("[ZKAYHub] Found TeamBG player: " .. player.Name .. " (Total: " .. #targets .. ")")
						end
						return
					end
				end
				if tick() - startTime > 15 then
					print("[ZKAYHub] Timeout waiting for TeamBG on: " .. player.Name)
					return
				end
				task.wait(0.5)
			end
		end)
	end
	for index, player in ipairs(playersService:GetPlayers()) do
		scanForTeamBG(player)
	end
	local playerAddedConn
	playerAddedConn = playersService.PlayerAdded:Connect(function(newPlayer)
		if not scanning then
			playerAddedConn:Disconnect()
			return
		end
		scanForTeamBG(newPlayer)
	end)
	task.spawn(function()
		local scanStart = tick()
		while (#targets < neededPlayers) and ((tick() - scanStart) < 20) do
			task.wait(0.5)
		end
		scanning = false
		if playerAddedConn then
			playerAddedConn:Disconnect()
		end
		if #targets == 0 then
			print("[ZKAYHub] No TeamBG players found, joining queue")
			startQueueLoop()
			return
		end
		print("[ZKAYHub] Found " .. #targets .. " target(s). Waiting for match start...")
		local matchWaitStart = tick()
		local matchFailed = false
		while true do
			if (tick() - matchWaitStart) > 30 then
				print("[ZKAYHub] Match failed to start → Joining queue")
				matchFailed = true
				startQueueLoop()
				break
			end
			if
				workspace:GetAttribute("RankedReadyLocked") == true
				and workspace:GetAttribute("GlobalStun") == false
			then
				if localPlayer.Character:GetAttribute("Character") ~= "Monster" then
					print("[ZKAYHub] Cant get monster form character → Back to main game")
					teleportService:Teleport(game.PlaceId, localPlayer)
					return
				end
				print("[ZKAYHub] Match started → Starting Universal Fling")
				break
			end
			task.wait(0.5)
		end
		if not matchFailed then
			for index, target in ipairs(targets) do
				local targetChar = target.Character
				if targetChar then
					task.spawn(function()
						task.wait(0.5)
						targetChar:SetAttribute("PYCanVoid", true)
					end)
				end
				target.CharacterAdded:Connect(function(newChar)
					task.wait(0.5)
					newChar:SetAttribute("PYCanVoid", true)
				end)
			end
			startUniversalFling(targets)
		end
	end)
end
local function setupAntiAfk()
	local virtualUser = game:GetService("VirtualUser")
	localPlayer.Idled:Connect(function()
		virtualUser:CaptureController()
		virtualUser:ClickButton2(Vector2.new())
	end)
end
setupAntiAfk()
local placeId = game.PlaceId
if placeId == 12360882630 then
	print("[ZKAYHub] Duel Lobby place detected")
	for index, player in ipairs(playersService:GetPlayers()) do
		if player ~= localPlayer and isBlocked(player) then
			print("[ZKAYHub] Blocked user found: " .. player.Name .. ", server hopping...")
			teleportService:Teleport(placeId, localPlayer)
			return
		end
	end
	print("[ZKAYHub] Server is clear, teleporting to hitbox")
	local hitbox = workspace:FindFirstChild("PvP") and workspace.PvP:FindFirstChild("Hitbox")
	if hitbox then
		local character = localPlayer.Character or localPlayer.CharacterAdded:Wait()
		local rootPart = character:WaitForChild("HumanoidRootPart")
		rootPart.CFrame = hitbox.CFrame
	end
	return
elseif placeId == 10449761463 then
	print("[ZKAYHub] Main place detected")
	task.spawn(function()
		while true do
			local character = localPlayer.Character
			local charAttribute = character and character:GetAttribute("Character")
			local communicate = character and character:FindFirstChild("Communicate")
			if getgenv().ZKAY_ON and communicate and charAttribute ~= "Monster" then
				pcall(communicate.FireServer, communicate, {
					Goal = "Change Character",
					Character = "Monster",
				})
			end
			task.wait(1)
		end
	end)
	local hasAttribute = workspace:GetAttribute(rankedModeAttribute) ~= nil
	if not hasAttribute then
		print("[ZKAYHub] No " .. rankedModeAttribute .. " attribute, joining queue")
		task.wait(0.2)
		startQueueLoop()
		return
	end
	print("[ZKAYHub] " .. rankedModeAttribute .. " found, starting main functions")
	local function addBlockedUser(blockedName)
		for index, existing in ipairs(blockedUsers) do
			if existing == blockedName then
				return
			end
		end
		table.insert(blockedUsers, blockedName)
		pcall(function()
			if not isfolder("ZKAYHub") then
				makefolder("ZKAYHub")
			end
			local content = #blockedUsers == 0 and "{}" or '{"' .. table.concat(blockedUsers, '", "') .. '"}'
			writefile("ZKAYHub/blocked_users.txt", content)
		end)
		print("[ZKAYHub] Added to blocked list: " .. blockedName)
	end
	startAntiFling()
	local character = localPlayer.Character or localPlayer.CharacterAdded:Wait()
	character:WaitForChild("HumanoidRootPart")
	task.wait(0.5)
	spawnCFrame = character.HumanoidRootPart.CFrame
	watchAnimations(character)
	holdSpaceLoop()
	findTeamBGTargets()
	localPlayer.CharacterAdded:Connect(function(newCharacter)
		task.wait(0.5)
		watchAnimations(newCharacter)
		findTeamBGTargets()
		useFlings = false
		local rootPart = newCharacter:WaitForChild("HumanoidRootPart")
		local humanoid = newCharacter:WaitForChild("Humanoid")
		if exploitEnv.sethiddenproperty then
			exploitEnv.sethiddenproperty(rootPart, "PhysicsRepRootPart", rootPart)
		end
		rootPart.AssemblyLinearVelocity = Vector3.zero
		rootPart.AssemblyAngularVelocity = Vector3.zero
		humanoid.PlatformStand = false
		if exploitEnv.sethiddenproperty then
			exploitEnv.sethiddenproperty(humanoid, "PlatformStand", false)
		end
		humanoid.AutoRotate = true
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end)
else
	print("[ZKAYHub] Unknown place id: " .. tostring(placeId))
end
end

local gui = Instance.new("ScreenGui")
gui.Name = "ZKAYButton"
gui.ResetOnSpawn = false
local okParent = pcall(function()
	gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
end)
if not okParent then
	gui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
end

local button = Instance.new("TextButton")
button.Size = UDim2.new(0, 90, 0, 36)
button.Position = UDim2.new(0, 10, 0.4, 0)
button.BackgroundColor3 = Color3.fromRGB(180, 50, 50)
button.TextColor3 = Color3.new(1, 1, 1)
button.Font = Enum.Font.GothamBold
button.TextSize = 14
button.Text = "START"
button.Active = true
button.Draggable = true
button.Parent = gui
Instance.new("UICorner", button).CornerRadius = UDim.new(0, 8)

local started = false
button.Activated:Connect(function()
	getgenv().ZKAY_ON = not getgenv().ZKAY_ON
	button.Text = getgenv().ZKAY_ON and "ON" or "OFF"
	button.BackgroundColor3 = getgenv().ZKAY_ON and Color3.fromRGB(50, 150, 70) or Color3.fromRGB(180, 50, 50)
	if getgenv().ZKAY_ON and not started then
		started = true
		task.spawn(main)
	end
end)
