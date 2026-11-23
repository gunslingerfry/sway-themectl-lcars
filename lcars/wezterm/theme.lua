-- LCARS overrides for wezterm.lua: the generated palette; an empty table if it is missing.
local ok, theme = pcall(dofile, os.getenv('HOME') .. '/.config/themes/active/generated/wezterm-colors.lua')
return ok and type(theme) == 'table' and theme or {}
