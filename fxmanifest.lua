fx_version 'cerulean'
game 'gta5'
name 'rsg-paletoheist'
author 'RexShack'
version '1.0.1'
repository 'https://github.com/Rexshack-FiveM/rsg-paletoheist'
description 'RSG Paleto Bay bank heist for FiveM for GTA V Enhanced: hold up the Blaine County Savings Bank, burn through the vault gate, bag the cash and get past the sheriffs'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua', 'shared/locations.lua' }
client_scripts { 'client/main.lua', 'client/bank.lua', 'client/robbery.lua', 'client/sheriffs.lua', 'client/outside.lua' }
server_scripts { '@rsg-core/shared/economy.lua', 'server/main.lua', 'server/sheriffs.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core' }
