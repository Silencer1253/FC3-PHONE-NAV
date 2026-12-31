declare_plugin("SU25A_PHONE", {
    installed = true, dirName = current_mod_path,
    displayName = _("FC3 Phone Nav"), version = "1.3.0",
    state = "installed", developerName = "Silencer1253",
    info = _("Smartphone moving-map navigation for Su-25A, Su-27, J-11A, Su-33, Su-25T and FC MiG-29A/G/S"),
    load_immediately = true,
})
-- 3D phone model and its textures (shown through the main panel, see
-- Cockpit/Scripts/device_init.lua)
mount_vfs_model_path(current_mod_path .. "/Shapes")
mount_vfs_texture_path(current_mod_path .. "/Textures/Model")
add_plugin_systems("SU25A_PHONE", "*", current_mod_path .. "/Cockpit/Scripts/", {
    ["Su-25"] = {}, ["Su-25A"] = {}, ["Su-27"] = {}, ["J-11A"] = {}, ["Su-33"] = {}, ["Su-25T"] = {},
    ["MiG-29A"] = {}, ["MiG-29G"] = {}, ["MiG-29S"] = {},
})
plugin_done()
