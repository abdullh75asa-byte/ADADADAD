fx_version 'cerulean'
game 'gta5'

name 'mt_dispatch'
description 'Dispatch & CAD & Roster System'
author 'MystreyTown'
version '1.0.0'

lua54 'yes'

shared_scripts {
    '@ox_lib/init.lua',
    'shared/sh_config.lua',
    'shared/sh_roster.lua',
}

client_scripts {
    'client/cl_interface.lua',
    'client/cl_main.lua',
    'client/cl_alerts.lua',
    'client/cl_detection.lua',
    'client/cl_ui.lua',
    'client/cl_roster.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/sv_view.lua',
    'server/sv_main.lua',
    'server/sv_roster.lua',
}

ui_page 'web/build/index.html'

files {
    'web/build/index.html',
    'web/build/overrides.css',
    'web/build/**/*',
}

dependencies {
    'ox_lib',
    'oxmysql',
    'qb-core',
}

dependency '/assetpacks'
