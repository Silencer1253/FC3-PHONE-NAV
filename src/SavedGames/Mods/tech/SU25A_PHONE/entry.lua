declare_plugin("SU25A_PHONE", {
    installed = true, dirName = current_mod_path,
    displayName = _("Su-25A Phone Nav"), version = "1.2.0",
    state = "installed", developerName = "Silencer1253",
    info = _("Smartphone moving-map navigation in the Flaming Cliffs Su-25A cockpit"),
    load_immediately = true,
})
-- 3D phone model and its textures (shown through the main panel, see
-- Cockpit/Scripts/device_init.lua)
mount_vfs_model_path(current_mod_path .. "/Shapes")
mount_vfs_texture_path(current_mod_path .. "/Textures/Model")
add_plugin_systems("SU25A_PHONE", "*", current_mod_path .. "/Cockpit/Scripts/", {
    ["Su-25"] = {}, ["Su-25A"] = {},
})
plugin_done()
