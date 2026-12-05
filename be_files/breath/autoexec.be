print('level: Channel1/2/3 (0-100) by slider, no auto breathe')
tasmota.cmd('Backlog Fade 1; Speed 6')
tasmota.cmd('Backlog Power1 1; Power2 1; Power3 1')
