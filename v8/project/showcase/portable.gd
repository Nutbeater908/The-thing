extends RefCounted
## The OpenGL launcher uses an adjacent override.cfg. Both renderers must
## continue to see the same portable campaign, presets and test directories.
static func root() -> String:
    var exe := OS.get_executable_path()
    var folder := exe.get_base_dir()
    if folder.get_file() in ["R5-GL","R6-GL"] and FileAccess.file_exists(folder.get_base_dir().path_join(exe.get_file())):
        return folder.get_base_dir()
    return folder
