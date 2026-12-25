-- yall holy loader: shows the script picker and, in a supported game, starts its script straight away.
-- The loader window stays open. Universal scripts work in any game.
local env = getgenv and getgenv() or _G
local previousLoader = env.__YallHolyLoader
if previousLoader and previousLoader.lib and previousLoader.lib.alive then previousLoader.lib:unload() end

local statusColors = {
	Supported = Color3.fromRGB(82, 224, 159),
	Updating = Color3.fromRGB(255, 190, 83),
	Soon = Color3.fromRGB(255, 190, 83),
	Discontinued = Color3.fromRGB(245, 78, 103),
	Universal = Color3.fromRGB(150, 170, 255),
}
local games = {
	{ id = 3203685552, name = "BEAR (Alpha)", status = "Supported", icon = "rbxassetid://129894077297837", url = "https://flowauth.net/v1/loaders/bear-alphax.lua" },
	{ id = 7239319209, name = "Ohio.", status = "Supported", icon = "rbxassetid://135219069939611", url = "https://flowauth.net/v1/loaders/ohio.lua" },
	{ id = 142823291, name = "Murder Mystery 2", status = "Supported", icon = "rbxassetid://71121811939888", url = "https://flowauth.net/v1/loaders/xmm2.lua" },
	{ id = "cat-animations", name = "Cat Animations", status = "Universal", universal = true, icon = "rbxassetid://83915542949991", url = "https://flowauth.net/v1/loaders/cat-animations.lua" },
}
local byId = {}
for _, entry in ipairs(games) do entry.color = statusColors[entry.status]; byId[entry.id] = entry end
local current = byId[game.PlaceId]

-- the card of the game we are in goes first, universal scripts stay last
if current then
	table.sort(games, function(a, b)
		local rankA, rankB = a == current and 0 or (a.universal and 2 or 1), b == current and 0 or (b.universal and 2 or 1)
		if rankA ~= rankB then return rankA < rankB end
		return a.name < b.name
	end)
end

-- download the UI library and show the picker
local host = (type(gethui) == "function" and gethui()) or game:GetService("CoreGui")
local preserved = {}
for _, gui in ipairs(host:GetChildren()) do
	if gui:IsA("ScreenGui") and gui.Name == "yall_holy_ui" then
		preserved[#preserved + 1] = gui
		gui.Name = "yall_holy_preserved_ui"
	end
end
local LIB_URL = "https://raw.githubusercontent.com/Rem1Sec/yall-holy/main/yall_holy.lua"
local fetched, libSource = pcall(function() return game:HttpGet(LIB_URL) end)
local lib
if fetched and type(libSource) == "string" and #libSource > 0 then
	local boundary = libSource:find("local ok2, err = xpcall(function()", 1, true)
	if boundary then libSource = libSource:sub(1, boundary - 1) end
	local libChunk, libErr = loadstring(libSource .. "\nreturn lib", "=yall holy lib")
	if libChunk then
		local okLib, result = pcall(libChunk)
		if okLib then lib = result else warn("[yall holy loader] library error: " .. tostring(result)) end
	else
		warn("[yall holy loader] library compile error: " .. tostring(libErr))
	end
else
	warn("[yall holy loader] could not download the library from GitHub: " .. tostring(libSource))
end
for _, gui in ipairs(preserved) do if gui.Parent then gui.Name = "yall_holy_ui" end end
if not lib then return end
lib.scr.Name = "yall_holy_loader"
lib.autosave = false
lib._autocfg = function() end
lib._gamedir = lib:rootdir() .. "/Loader"
lib:setwatermark(false)
lib:sethotkeys(false)

local loader = {
	lib = lib,
	games = games,
	loading = false,
}
env.__YallHolyLoader = loader
lib:onunload(function()
	if env.__YallHolyLoader == loader then env.__YallHolyLoader = nil end
end)

local function buildLoaderUI()
	local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1024, 768)
	local phone = lib.mobile and true or false
	local width = phone and math.min(math.max(280, math.floor(viewport.X * 0.94)), 680) or math.min(780, viewport.X - 24)
	local height = phone and math.min(math.max(240, math.floor(viewport.Y * 0.8)), 560) or math.min(500, viewport.Y - 24)
	local side = phone and math.clamp(math.floor(width * 0.30), 110, 150) or math.min(170, math.max(124, math.floor(width * 0.22)))
	local win = lib:window({ title = "yall holy", bind = "RightControl", size = Vector2.new(width, height), side = side })
loader.window = win
local tab = win:tab({ name = "Loader", icon = "gamepad-2", tip = "all scripts" })
local pg = tab._pg
pg.left.Size = UDim2.new(1, 0, 1, -44)
pg.right.Visible = false
for _, header in ipairs(tab.page:GetChildren()) do
	if header:IsA("Frame") and header:FindFirstChildOfClass("TextBox") then
		local searchButton = header:FindFirstChildOfClass("ImageButton")
		if searchButton then searchButton.Visible = false end
	end
end

local function fail(entry, message)
	loader.loading = false
	loader.lastError = tostring(message)
	if not lib.alive then return end
	win:toggle(true)
	lib:popup({ title = "Launch failed", text = entry.name .. "\n" .. tostring(message), icon = "bug" })
	warn("[yall holy loader] " .. entry.name .. ": " .. tostring(message))
end

-- a game hub opens in the middle of the screen, so the loader moves to the left edge and stays below it
local function stepAside()
	lib.scr.DisplayOrder = 3
	if phone then return end
	win.shell.Position = UDim2.new(0, math.floor(width / 2) + 12, 0.5, 0)
end

local function launch(id)
	local entry = byId[id]
	if not entry or not lib.alive or loader.loading then return end
	if entry.url == "" then
		lib:notify({ title = entry.name, text = "Soon — the script is not available yet.", icon = "clock", tone = entry.color, life = 5 })
		return
	end
	loader.loading = true
	loader.token = (loader.token or 0) + 1
	local token = loader.token
	loader.lastError = nil
	if not entry.universal then stepAside() end
	lib:notify({ title = entry.name, text = entry.status == "Discontinued" and "Launching through Flowauth. Discontinued — no more updates." or "Launching through Flowauth...", icon = "rocket", tone = entry.color, life = 4 })
	task.spawn(function()
		if not lib.alive then loader.loading = false; return end
		if type(loadstring) ~= "function" then fail(entry, "This executor does not support loadstring."); return end
		local fetched, source = pcall(function() return game:HttpGet(entry.url) end)
		if not lib.alive then loader.loading = false; return end
		if not fetched then fail(entry, source); return end
		if source:match("^%s*$") then fail(entry, "Flowauth returned an empty response."); return end
		local compiled, chunk, compileError = pcall(loadstring, source, "=Flowauth / " .. entry.name)
		if not compiled or not chunk then fail(entry, compiled and compileError or chunk); return end
		-- a game script may keep running inside this call, so the picker is unlocked after a while anyway
		task.delay(20, function() if token == loader.token then loader.loading = false end end)
		local success, result = pcall(chunk)
		if token == loader.token then loader.loading = false end
		if not success then fail(entry, result); return end
		loader.lastLaunch = entry.id
		if entry.universal and lib.alive then win:toggle(false) end
	end)
end
loader.launch = launch

local items = {}
for _, entry in ipairs(loader.games) do items[#items + 1] = { Name = entry.name, Value = entry.id, Image = entry.icon } end
local gallery = tab:gallery({
	name = "Scripts", icon = "gamepad-2", side = "left", height = 290, cell = 166, gap = 8,
	search = true, tools = false, list = items, empty = "No scripts found.",
	callback = function(id) launch(id) end,
})
loader.gallery = gallery
local grid = gallery.cells[1].frame.Parent
local layout = grid:FindFirstChildOfClass("UIGridLayout")
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.VerticalAlignment = Enum.VerticalAlignment.Top
grid.ClipsDescendants = true
local padding = Instance.new("UIPadding")
padding.PaddingLeft = UDim.new(0, 6)
padding.PaddingRight = UDim.new(0, 6)
padding.PaddingTop = UDim.new(0, 6)
padding.PaddingBottom = UDim.new(0, 6)
padding.Parent = grid
local tools = grid.Parent:FindFirstChildOfClass("Frame")
local searchBox = tools:FindFirstChildOfClass("TextBox")
searchBox.Name = "GameSearch"
searchBox.PlaceholderText = "Search scripts..."
searchBox.Size = UDim2.fromScale(1, 1)
loader.searchBox = searchBox
local empty = grid:FindFirstChildOfClass("TextLabel")
empty.Parent = grid.Parent
empty.LayoutOrder = 4
empty.Size = UDim2.new(1, 0, 0, 32)
empty.TextSize = 12
for _, cell in ipairs(gallery.cells) do
	local entry = byId[cell.item.value]
	local frame = cell.frame
	frame.Name = "Game_" .. tostring(entry.id)
	frame.ClipsDescendants = true
	local shade = Instance.new("Frame")
	shade.Name = "Shade"
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BorderSizePixel = 0
	shade.ZIndex = 9
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.62, 1),
		NumberSequenceKeypoint.new(0.8, 0.08), NumberSequenceKeypoint.new(1, 0),
	})
	fade.Parent = shade
	local round = frame:FindFirstChildOfClass("UICorner")
	if round then round:Clone().Parent = shade end
	shade.Parent = frame
	frame:SetAttribute("PlaceId", entry.id)
	frame:SetAttribute("Status", entry.status)
	cell.st.Enabled = false
	local border = Instance.new("UIStroke")
	border.Name = "CardBorder"
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Transparency = 0.55
	border.Color = lib.theme.line
	border.Parent = frame
	lib.conns[#lib.conns + 1] = cell.st:GetPropertyChangedSignal("Color"):Connect(function()
		border.Color = lib.theme.line
	end)
	for _, child in ipairs(frame:GetChildren()) do
		if child:IsA("ImageLabel") then
			child.Name = "GameIcon"
			child.Position = UDim2.new()
			child.Size = UDim2.fromScale(1, 1)
			child.ScaleType = Enum.ScaleType.Crop
			if round then round:Clone().Parent = child end
		elseif child:IsA("TextLabel") then
			child.Position = UDim2.new(0, 4, 1, -18)
			child.Size = UDim2.new(1, -8, 0, 14)
			child.TextSize = 11
			child.TextColor3 = Color3.new(1, 1, 1)
			child.ZIndex = 10
		end
	end
	local badge = Instance.new("TextLabel")
	badge.Name = "GameStatus"
	badge.AnchorPoint = Vector2.new(0, 1)
	badge.Position = UDim2.new(0, 4, 1, -5)
	badge.Size = UDim2.new(1, -8, 0, 14)
	badge.BackgroundTransparency = 1
	badge.Font = Enum.Font.GothamBold
	badge.TextSize = 10
	badge.TextColor3 = entry.color
	badge.Text = entry.status
	badge.ZIndex = 10
	badge.Parent = frame
end
local scale = win.shell:FindFirstChildOfClass("UIScale")
local function resizeGrid()
	local available = grid.AbsoluteSize.X / scale.Scale
	if available < 1 then return end
	local columns = available >= 420 and 3 or (available >= 230 and 2 or 1)
	local size = math.floor((available - 12 - 8 * (columns - 1)) / columns)
	layout.CellSize = UDim2.fromOffset(size, size)
	layout.FillDirectionMaxCells = columns
	local count = 0
	for _, cell in ipairs(gallery.cells) do if cell.frame.Visible then count = count + 1 end end
	grid.Visible = count > 0
	grid.Size = UDim2.new(1, 0, 0, count > 0 and (math.ceil(count / columns) * (size + 8) - 8 + 12) or 0)
	empty.Visible = count == 0
end
function gallery:search(query)
	query = tostring(query or "")
	self.query = query
	for _, cell in ipairs(self.cells) do
		local text = string.lower(cell.item.name .. " " .. tostring(cell.item.value))
		local matches = true
		for word in string.lower(query):gmatch("%S+") do
			if not text:find(word, 1, true) then matches = false; break end
		end
		cell.frame.Visible = matches
	end
	grid.CanvasPosition = Vector2.new()
	pg.left.CanvasPosition = Vector2.new()
	resizeGrid()
end
lib.conns[#lib.conns + 1] = grid:GetPropertyChangedSignal("AbsoluteSize"):Connect(resizeGrid)
lib.conns[#lib.conns + 1] = scale:GetPropertyChangedSignal("Scale"):Connect(resizeGrid)
task.defer(resizeGrid)

local footerSection = tab:section({ name = "Loader", side = "left" })
local unloadButton = footerSection:button({ name = "Unload loader", icon = "power", callback = function() lib:unload() end })
local footer = Instance.new("Frame")
footer.Name = "LoaderFooter"
footer.BackgroundTransparency = 1
footer.AnchorPoint = Vector2.new(0, 1)
footer.Position = UDim2.fromScale(0, 1)
footer.Size = UDim2.new(1, 0, 0, 32)
footer.ZIndex = 6
footer.Parent = pg.cg
unloadButton.__frame.Parent = footer
unloadButton.__frame.Size = UDim2.fromScale(1, 1)
for i = #pg.elems, 1, -1 do if pg.elems[i].frame == unloadButton.__frame then table.remove(pg.elems, i) end end
for i = #pg.cards, 1, -1 do if pg.cards[i] == footerSection.card then table.remove(pg.cards, i) end end
pg.titles[footerSection.card] = nil
footerSection.card:Destroy()
loader.unloadButton = unloadButton
if lib.mobile then lib:openericon("rbxassetid://99293705721130") end

	task.defer(function()
		if not lib.alive then return end
		if current then launch(current.id); return end
		lib:notify({ title = "Choose a script", text = "No script for this game. Universal scripts work everywhere.", icon = "info", tone = statusColors.Universal, life = 8 })
	end)
end

buildLoaderUI()
