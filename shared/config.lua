Config = {}

-- Who can do it, and how often.
Config.MaxCrew = 4            -- players in one heist
Config.PlayerCooldown = 60    -- minutes before a character who took part can take part again
Config.BankCooldown = 90      -- minutes after a heist before the bank can be robbed again
Config.MinPolice = 1          -- officers on duty (rsg-police) needed before it can start (0: none). The staff test command skips this
Config.BlockedJobs = { 'police', 'ambulance' } -- whoever is working one of these cannot take part
Config.Harmless = { 'weapon_flashlight' }      -- items in hand that scare nobody

Config.AimSeconds = 1.0       -- hold a weapon on somebody in the bank this long to start. A shot starts it too
Config.AlarmSeconds = 2       -- from the start until the alarm goes off
Config.HeistMinutes = 8       -- from the start until the safe locks itself

-- The vault gate. The item is made when it does not exist yet; rsg-inventory 2.11.0 sells it at YouTool.
Config.Torch = {
    name = 'blowtorch',
    item = { label = 'Blowtorch', weight = 1200, stack = 2, description = 'Burns through a steel gate once, for example the one in front of the vault in Paleto Bay.' },
    seconds = 40,             -- to burn through. Somebody else can go on where one stopped
}

-- The safe. Two players can fill a bag at the same time.
Config.SafeMoney = 5000       -- dollars in the safe. rsg-economy's fare multiplier is applied on top
Config.BagMoney = 2500        -- dollars in one bag, one bag per player
Config.PerSecond = 25         -- dollars a player bags per second
Config.PayTo = 'cash'         -- 'cash' or 'bank'
Config.EscapeMinutes = 20     -- from the first money in a bag until it has to be at the meeting point
Config.MeetDistance = 8.0     -- metres from the meeting point

Config.UseTarget = true       -- rsg-target for the gate and the safe, next to the E key (which is quicker in a shoot-out)
Config.Reach = 1.6            -- metres from the place in front of the gate and the safe

-- The sheriffs who come when the alarm goes off. They only go after the crew.
Config.Sheriffs = {
    enabled = true,
    skipWithPolice = 2,       -- this many players working as police: they handle it, no sheriffs are sent (false: always send them)
    waves = {                 -- after: seconds from the alarm
        { after = 45, cars = 2 },
        { after = 120, cars = 2 },
        { after = 210, cars = 2 },
    },
    perCar = 2,               -- 1 or 2
    maxAlive = 8,             -- the next wave waits while more than this would be alive
    model = 's_m_y_sheriff_01',
    car = 'sheriff',
    weapons = { 'WEAPON_PISTOL', 'WEAPON_PISTOL', 'WEAPON_PUMPSHOTGUN' },
    health = 150,             -- 100 is dead, 200 is a normal player at full health
    accuracy = 12,            -- percent
}

-- The computer behind the counter. While the gate burns or the bags are filled, somebody of the crew can find its password once and send the
-- sheriffs the wrong way. Needs rsg-puzzles, and is only offered while more sheriffs would come. false for none.
Config.Hack = {
    puzzle = 'password',      -- 'password' (put letters in order) or 'circuit' (line up the blocks of a circuit board)
    level = 'normal',         -- 'easy', 'normal' or 'hard'. Tries and time are in the config of rsg-puzzles
    delay = 45,               -- seconds every wave that is still to come arrives later
    lock = 15,                -- seconds before the next try after it was not solved
}

-- Reputation for everybody who is paid, once per heist (needs rsg-reputation): points per track. Negative numbers take reputation away. false for none.
Config.Reputation = { street = 10, citizen = -10 }

-- Tells everybody working as police when the alarm goes off, and marks the bank on their map.
Config.Police = { job = 'police', alert = true, blip = { sprite = 161, colour = 47, scale = 1.1, seconds = 240 } }

Config.BankBlip = false       -- rsg-banking already shows the bank. For a mark of its own: { sprite = 500, colour = 47, scale = 0.8 }
Config.PanelPosition = 'right' -- the on-screen panel: 'right', 'left', 'top-left' or 'top'

Config.Ace = 'rsg.admin'      -- permission for the staff command
Config.TestCommand = 'paletoheist' -- /paletoheist: makes the bank ready again and clears your cooldown; /paletoheist open: also opens the vault (false for none)

-- Discord log (rsg-core webhook channel "paletoheist").
Config.LogStart = true
Config.LogPaid = true
Config.LogLost = true         -- money that was lost on the way
Config.LogAdmin = true        -- the staff command
