resource_name    = "map_editor"
resource_version = "1.0.0"
resource_author  = "MTAX"

resource_info = {
    description = "MTAX - Map Editor",
    repository = "https://github.com/mtaxsa/mtax-resources",
}

ui_page = "web/build/index.html"

shared_files = {
    ":tunnel/shared/main.lua",
    "config.lua",
    "locales/en-US.lua",
    "locales/pt-BR.lua",
    "shared/language.lua",
    "shared/types.lua",
}

client_files = {
    "client/data/sizes.lua",
    "client/data/lines.lua",
    "client/geometry.lua",
    "client/camera.lua",
    "client/bare.lua",
    "client/scene.lua",
    "client/far.lua",
    "client/gizmo.lua",
    "client/placing.lua",
    "client/arrange.lua",
    "client/area.lua",
    "client/spot.lua",
    "client/adding.lua",
    "client/coordinates.lua",
    "client/shortcuts.lua",
    "client/preferences.lua",
    "client/page.lua",
    "client/nudge.lua",
    "client/actions.lua",
    "client/overlay.lua",
    "client/input.lua",
    "client/main.lua",
}

server_files = {
    "server/items.lua",
    "server/files.lua",
    "server/main.lua",
}

files = {
    "web/build/index.html",
    "web/build/**/*",
}
