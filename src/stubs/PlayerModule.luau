-- Remplace le PlayerModule de Roblox : les contrôles et la caméra sont dans Client/Controllers.
local M = {}
function M.GetControls(_)
	return { Enable = function() end, Disable = function() end, GetMoveVector = function()
		return Vector3.zero
	end }
end
function M.GetCameras(_)
	return nil
end
return M
