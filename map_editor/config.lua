Config = {}
Locales = {}

--- Access

Config.Command = "editor"
Config.AllowCommand = "editor_liberar"
Config.AdminGroups = { "Console", "Admin" }

--- Server

Config.AutosaveInterval = 60000
Config.HistoryLimit = 300
Config.BatchLimit = 5000
Config.Crowds = { "peds", "traffic", "parked", "trains", "planes", "boats" }

--- Language, until the player picks one in the editor: "pt-BR" or "en-US"

Config.Language = "pt-BR"

--- Interface

Config.Scale = { Usual = 0.75, Min = 0.5, Max = 1.3 }
Config.View = { Usual = 3000, Min = 200, Max = 6000 }

--- Actions, in menu order. Up to two keys each. The names are in locales/.

Config.Actions = {
    { Id = "new", Group = "file", Keys = { "ctrl+n" } },
    { Id = "open", Group = "file", Keys = { "ctrl+o" } },
    { Id = "save", Group = "file", Keys = { "ctrl+s" } },
    { Id = "saveAs", Group = "file", Keys = { "ctrl+shift+s" } },
    { Id = "saveCopy", Group = "file", Keys = { "ctrl+alt+s" } },
    { Id = "test", Group = "file", Keys = { "f5" } },
    { Id = "leave", Group = "file", Keys = {} },

    { Id = "undo", Group = "edit", Keys = { "ctrl+z" } },
    { Id = "redo", Group = "edit", Keys = { "ctrl+y", "ctrl+shift+z" } },
    { Id = "copy", Group = "edit", Keys = { "ctrl+c" } },
    { Id = "cut", Group = "edit", Keys = { "ctrl+x" } },
    { Id = "paste", Group = "edit", Keys = { "ctrl+v" } },
    { Id = "pasteThere", Group = "edit", Keys = { "ctrl+shift+v" } },
    { Id = "duplicate", Group = "edit", Keys = { "ctrl+d" } },
    { Id = "copyPlace", Group = "edit", Keys = { "ctrl+shift+c" } },
    { Id = "copyTurn", Group = "edit", Keys = {} },
    { Id = "copyBoth", Group = "edit", Keys = {} },
    { Id = "copyLine", Group = "edit", Keys = {} },
    { Id = "delete", Group = "edit", Keys = { "delete", "x" } },
    { Id = "rename", Group = "edit", Keys = { "f2" } },
    { Id = "group", Group = "edit", Keys = { "ctrl+g" } },
    { Id = "ungroup", Group = "edit", Keys = { "ctrl+shift+g" } },
    { Id = "lock", Group = "edit", Keys = { "l" } },
    { Id = "hide", Group = "edit", Keys = { "h" } },
    { Id = "showAll", Group = "edit", Keys = { "alt+h" } },

    { Id = "all", Group = "select", Keys = { "ctrl+a" } },
    { Id = "none", Group = "select", Keys = { "ctrl+shift+a" } },
    { Id = "invert", Group = "select", Keys = { "ctrl+shift+i" } },
    { Id = "sameModel", Group = "select", Keys = { "shift+l" } },

    { Id = "move", Group = "tools", Keys = { "w" } },
    { Id = "turn", Group = "tools", Keys = { "e" } },
    { Id = "size", Group = "tools", Keys = { "r" } },
    { Id = "axes", Group = "tools", Keys = { "shift+x" } },
    { Id = "snap", Group = "tools", Keys = { "j" } },
    { Id = "measure", Group = "tools", Keys = { "m" } },
    { Id = "sight", Group = "tools", Keys = { "tab" } },
    { Id = "search", Group = "tools", Keys = { "f3" } },

    { Id = "grabMove", Group = "mouse", Keys = { "g" } },
    { Id = "grabTurn", Group = "mouse", Keys = { "t" } },
    { Id = "grabSize", Group = "mouse", Keys = { "s" } },
    { Id = "surface", Group = "mouse", Keys = { "shift+s" } },
    { Id = "lean", Group = "mouse", Keys = { "shift+n" } },

    { Id = "drop", Group = "arrange", Keys = { "end" } },
    { Id = "zeroTurn", Group = "arrange", Keys = { "alt+t" } },
    { Id = "level", Group = "arrange", Keys = { "alt+e" } },
    { Id = "zeroSize", Group = "arrange", Keys = { "alt+s" } },

    { Id = "frame", Group = "view", Keys = { "f" } },
    { Id = "front", Group = "view", Keys = { "1", "num_1" } },
    { Id = "right", Group = "view", Keys = { "3", "num_3" } },
    { Id = "top", Group = "view", Keys = { "7", "num_7" } },
    { Id = "back", Group = "view", Keys = { "ctrl+num_1" } },
    { Id = "left", Group = "view", Keys = { "ctrl+num_3" } },
    { Id = "grid", Group = "view", Keys = { "shift+g" } },
    { Id = "boxes", Group = "view", Keys = { "k" } },
    { Id = "passThrough", Group = "view", Keys = { "n" } },
    { Id = "onlyMap", Group = "view", Keys = { "b" } },
    { Id = "isolate", Group = "view", Keys = { "/", "num_div" } },
    { Id = "fog", Group = "view", Keys = {} },
    { Id = "npcs", Group = "view", Keys = {} },
    { Id = "smaller", Group = "view", Keys = { "ctrl+-", "ctrl+num_sub" } },
    { Id = "bigger", Group = "view", Keys = { "ctrl+=", "ctrl+num_add" } },

    { Id = "panels", Group = "panels", Keys = { "p" } },
    { Id = "modeScene", Group = "panels", Keys = { "shift+1" } },
    { Id = "modeObjects", Group = "panels", Keys = { "shift+2", "ctrl+f" } },
    { Id = "modeVehicles", Group = "panels", Keys = { "shift+3" } },
    { Id = "modePeople", Group = "panels", Keys = { "shift+4" } },
    { Id = "modeMarks", Group = "panels", Keys = { "shift+5" } },
    { Id = "modeRemoved", Group = "panels", Keys = { "shift+6" } },
    { Id = "modeMaps", Group = "panels", Keys = { "shift+7" } },
    { Id = "tabItem", Group = "panels", Keys = { "ctrl+1" } },
    { Id = "tabArrange", Group = "panels", Keys = { "ctrl+2" } },
    { Id = "tabRepeat", Group = "panels", Keys = { "ctrl+3" } },
    { Id = "tabWorld", Group = "panels", Keys = { "ctrl+4" } },
    { Id = "tabReview", Group = "panels", Keys = { "ctrl+5" } },

    { Id = "shortcuts", Group = "help", Keys = {} },
    { Id = "help", Group = "help", Keys = { "f1" } },
}
