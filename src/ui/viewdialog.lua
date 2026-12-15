local T = require("src.i18n")
local Buttons = require("src.ui.buttons")
local Modals = require("src.ui.modals")
local Canvas = require("src.canvas.canvas")

local ViewDialog = {}

function ViewDialog.new(ed)
	local m = Modals.newModal(ed, 120, 40, 560, 248, T("Zoom e fundo"))
	m.dismissOutside = true
	local list = {}
	local function button(col, row, w, label, onTap, isActive)
		list[#list + 1] = Buttons.new({
			x = 135 + col * 134,
			y = 80 + row * 64,
			w = w,
			h = 54,
			label = label,
			onTap = onTap,
			isActive = isActive,
		})
	end
	for i, z in ipairs({ 0.50, 0.75, 1, 2, 4, 8, 16, 32, 64 }) do
		button((i - 1) % 4, math.floor((i - 1) / 4), 128, z .. "x", function()
			ed:setZoom(z)
			ed:closeModal()
		end, function()
			return ed.view.zoom == z
		end)
	end
	button(3, 1, 128, T("Ajustar"), function()
		ed.view:fit()
		ed:closeModal()
	end)
	button(0, 2, 396, function()
		return T("Fundo: ") .. T(Canvas.BACKGROUNDS[ed.view.background].name)
	end, function()
		ed.view:cycleBackground()
	end)
	button(3, 2, 128, T("Fechar"), function()
		ed:closeModal()
	end)
	m.group = Buttons.group(list)
	return m
end

return ViewDialog
