-- The Blaine County Savings Bank in Paleto Bay, from the game's own scripts rural_bank_heist.c and rural_bank_setup.c. The bank is part of
-- the base game. areas: { from, to, width }, the lobby, the way in, behind the counter and in front of the gate.
Paleto = {
    centre = vector3(-109.62, 6467.93, 31.6),
    front = vector3(-114.39, 6458.7, 31.47),
    areas = {
        { vector3(-116.802, 6472.056, 30.0), vector3(-111.182, 6466.363, 34.5), 7.75 },
        { vector3(-102.218, 6471.64, 30.0), vector3(-110.667, 6463.194, 34.5), 5.0 },
        { vector3(-106.227, 6467.968, 30.0), vector3(-101.954, 6471.887, 34.5), 4.75 },
    },
    back = { pos = vector3(-105.4, 6473.2, 31.6), radius = 5.0 }, -- the gate and the vault behind it
    computer = vector3(-112.22, 6471.01, 31.63),                  -- behind the counter; an estimate, not in the scripts
    meet = vector3(1391.68, 3582.98, 34.75),                      -- behind the liquor store in Sandy Shores, where the story plans this heist
}

-- The people in the bank. anim: the end of their animation names in missheistpaletoscore2mcs_2_pt1 (start_loop_, walk_in_bank_, end_loop_).
Paleto.people = {
    { model = 's_f_y_airhostess_01', anim = 'F' },
    { model = 'a_m_m_business_01', anim = 'M1' },
    { model = 'a_m_m_business_01', anim = 'M2' },
    { model = 'a_m_m_business_01', anim = 'M3' },
    { model = 'a_m_m_business_01', anim = 'M4' },
}
Paleto.scene = { pos = vector3(-109.622, 6467.932, 30.712), turn = -45.0 } -- where those animations are played from
Paleto.shotAt = 0.148 -- the part of walk_in_bank_ at which the robbers fire into the ceiling and everybody gets down

-- Doors. front: always open. counter: shut unless there is a heist.
Paleto.doors = {
    front = { { model = 'v_ilev_bank4door01', pos = vector3(-109.65, 6462.11, 31.985) }, { model = 'v_ilev_bank4door02', pos = vector3(-111.48, 6463.94, 31.985) } },
    counter = { model = 'v_ilev_cbankcountdoor01', pos = vector3(-108.9147, 6469.1045, 31.9103) },
    vault = { model = 'v_ilev_cbankvauldoor01', pos = vector3(-104.6, 6473.44, 31.8), shut = 45.72, open = 130.72 }, -- headings; open is not in the scripts
    gate = { model = 'v_ilev_cbankvaulgate01', pos = vector3(-104.81, 6473.65, 31.95) },                            -- burned through
    inner = { model = 'v_ilev_cbankvaulgate02', pos = vector3(-106.47, 6476.16, 31.95) },                           -- behind the safe, stands open
}

-- The gate and the safe: both sets of animations are played from this point.
Paleto.work = { pos = vector3(-105.414, 6474.93, 30.63), turn = -45.0 }
Paleto.burn = { dict = 'missheistpaletoscore2mcs_2_p5', intro = 'burn_door_intro_gunman', loop = 'burn_door_loop_gunman', kick = 'burn_door_player0',
    gateShut = 'burn_door_loop_VaultGate', gateKick = 'burn_door_VaultGate' }
Paleto.fill = { dict = 'missheistpaletoscore2mcs_2_p6', places = {
    { ped = 'Empty_Safe_Loop_gunman', bag = 'Empty_Safe_Loop_gunman_bag' },
    { ped = 'Empty_Safe_Loop_Player0', bag = 'Empty_Safe_Loop_Player0_bag' },
} }

-- Where the sheriffs stop: position and heading.
Paleto.stops = {
    vector4(-102.638, 6442.348, 30.4864, 11.66),
    vector4(-126.5993, 6447.234, 30.236, 4.05),
    vector4(-137.9823, 6460.2036, 30.5964, 227.7),
    vector4(-116.0, 6439.5, 30.6, 301.5),
}
