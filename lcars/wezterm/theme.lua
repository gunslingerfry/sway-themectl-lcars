-- LCARS overrides for wezterm.lua: the generated palette; an empty table if it is missing.
--
-- A theme switch points ~/.config/themes/active somewhere new, which WezTerm's watch on this file
-- does not see. So this also has WezTerm watch the plain file that sway-themectl writes again at
-- every switch, and its open windows then take the new colours.
local home = os.getenv('HOME')
local in_wezterm, wezterm = pcall(require, 'wezterm')
if in_wezterm and wezterm.add_to_config_reload_watch_list then
  wezterm.add_to_config_reload_watch_list(home .. '/.local/state/sway-themectl/current')
end
local ok, theme = pcall(dofile, home .. '/.config/themes/active/generated/wezterm-colors.lua')
return ok and type(theme) == 'table' and theme or {}
