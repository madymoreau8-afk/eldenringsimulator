--!strict
-- Textes bilingues : { "français", "english" }.
local Loc = { lang = 1 }
export type Text = { string } | string

function Loc.set(locale: string)
	Loc.lang = if locale:sub(1, 2) == "fr" then 1 else 2
end

function Loc.t(v: any): string
	if type(v) == "table" then
		return v[Loc.lang] or v[1] or ""
	end
	return tostring(v or "")
end

return Loc
