--------------------------------------------------------------------------
--- local variables
--------------------------------------------------------------------------

local models = {}
local selectedIndex = 1
local status = "Loading model list..."

local messages = {}

local startText = ""
local inputRev = 0
local busy = false

function onClick()
	noctalia.togglePanel("gonzobonzogit/ollama-chat:drawer")
end


--------------------------------------------------------------------------
--- Helper functions
--------------------------------------------------------------------------

local function baseUrl()
	local url = noctalia.getConfig("ollama_base_url") or "http://127.0.0.1:11434"
	return (string.gsub(url, "/+$", ""))
end

local function currentModel()
	return models[selectedIndex]
end

local function messageRow(i, msg)
	local who = (msg.role == "user") and "Assistant" or (currentModel() or "Model")
	return ui.column({ key = "msg-" .. i, gap = 2 }, {
		ui.label({ text = who, fontWeight = "body", color = "primary" }),
		ui.label({ text = msg.content }),
	})
end

--------------------------------------------------------------------------
--- Render()
--------------------------------------------------------------------------

local function render()
	local children = {}

		--Header row & drop down model menu
	if #models == 0 then
		table.insert(children, ui.label({ text = status }))
	else
		table.insert(children, ui.select({
				key = "model-selector",
				options = models,
				selectedIndex = selectedIndex - 1,
				onChange = function(index)
					selectedIndex = (tonumber(index), 0) or + 1
					render()
				end,
			}))
	end

	local rows = {}
	if #messages == 0 then 
		 table.insert(rows, ui.label({ text = "Type to start chatting.", color = "on_surface/0.6" }))
	end
	for i, msg in ipairs(messages) do
		table.insert(rows, messageRow(i, msg))
	end
	if busy then 
		table.insert(rows, ui.label({ key = "thinking", text = "Thinking..." }))
	end

	table.insert(children, ui.scroll({
		key = "scroller",
		flexGrow = 1,
		gap = 10,
		stickToBottom = true,
	}, rows))

	table.insert(children, ui.row({ gap = 6 }, {
		ui.input({
			key = "draft-" .. inputRev,
			placeholder = "Message " .. (currentModel() or "a model"),
			submitOnEnter = true, 
			focus = true,
			flexGrow = 1,
			enabled = not busy,
			onChange = function(text)
				startText = text
			end,
			onSubmit = function(text)
				startText = text
				sendMessage()
			end,
		}),
		ui.button({
			text = "Send",
			variant = "primary",
			enabled = not busy,
			onClick = function()
				sendMessage()
			end,
		}),
	}))

	panel.render(ui.column({ gap = 8, padding = 8 }, children))
end


-----------------------------------------------------------------------
-- Contact Ollama server for cloud models
-----------------------------------------------------------------------
function loadModels()
	status = "Loading models..."
	models = {}
	render()

	noctalia.http({ url = baseUrl() .. "/api/tags" }, function(res)
		if not res.ok then
			status = "Ollama server at" .. baseUrl() .. "cannot be reached. Run `ollama serve` to start a new instance."
			render()
			return
		end

		local data = noctalia.json.decode(res.body)
		if data and data.models then
			for _, m in ipairs(data.models) do
				table.insert(models, m.name)
			end
		end
		table.sort(models)

		if #models == 0 then
			status = "No models found. Try `ollama pull gemma4:latest` in your terminal."
		end
		selectedIndex = 1
		render()
	end)
end



function sendMessage()
	local text = (string.gsub(startText, "^%s+", ""))
	text = (string.gsub(text, "%s+$", ""))
	if text == "" or busy or currentModel == nil then 
		return
	end

	table.insert(messages. { role = "user", content = text })
	draftText = ""
	inputRev = inputRev + 1
	busy = true
	render()

	local body = noctalia.json.encode({
		model = currentModel(),
		messages = messages,
		stream = false,

	})

	noctalia.http({
		url = baseUrl() .. "/api/chat",
		method = "POST",
		headers = { ["Content-Type"] = "application/json" },
		body = body,
	},  function(res)
		busy = false

		local data = noctalia.json.decode(res.body or "")
		
		if res.ok and data and data.message then
			table.insert(messages, data.message)
		else
			local reason = (data and data.error) or ("HTTP " .. 
			tostring(res.status))
			table.insert(messages, { role = "assistant", content = "⚠
			Error: " .. reason })
		end
		render()
	end)
end

function onOpen(drawer)
	if #models == 0 then 
		loadModels()
	else
		render()
	end
end

