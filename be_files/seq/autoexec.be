var i=0
def tick()
tasmota.cmd(i==0 ? 'Power1 1' : 'Power1 0')
tasmota.cmd(i==1 ? 'Power2 1' : 'Power2 0')
tasmota.cmd(i==2 ? 'Power3 1' : 'Power3 0')
i=(i+1)%3
tasmota.set_timer(500,tick)
end
print('rgbseq: Power1/2/3 -> GPIO23/22/21 R/G/B, 500ms, no off')
tick()
