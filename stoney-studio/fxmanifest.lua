fx_version 'cerulean'
game 'gta5'

author 'TySoulo'
description 'Stoney Studio - Hip Hop RP Studio Script'
version '1.0.0'

dependency 'qb-core'
dependency 'ox_lib'
dependency 'qb-target'
dependency 'oxmysql'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua'
}

client_scripts {
    'client/main.lua',
    'client/fans.lua',
    'client/bodyguard.lua',
    'client/entourage.lua',
    'client/ui.lua'
}

server_scripts {
    'server/main.lua'
}

ui_page 'html/index.html'

files {
    'html/**/*',
    'html/index.html',
    'html/style.css',
    'html/script.js',
    'html/background.jpg',
    'html/studio_icon.png',
    'html/studio_bg.jpg',
    'database.sql'
}
