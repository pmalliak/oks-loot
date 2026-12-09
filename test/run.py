import sys
import lupa.lua51 as lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
here = sys.path[0]
base = sys.argv[1]
L.execute(open(here + '/stub.lua').read())
toc = [l.strip() for l in open(base + '/OKSLoot.toc') if l.strip().endswith('.lua')]
L.execute('NS = {}; ALLOWED = {OKSLootDB=true, SLASH_OKSLOOT1=true, SLASH_OKSLOOT2=true, OKSLoot_OnCompartmentClick=true, OKSLootRollFrame=true, OKSLootMainFrame=true, OKSLootPopupFrame=true, OKSLootMinimapButton=true, OKSLootBuyFrame=true, AuctionHouseFrame=true, PREFIXES=true, SERVERTIME=true}; setmetatable(_G, {__newindex=function(t,k,v) if not ALLOWED[k] then print("NEWGLOBAL "..tostring(k)) end; rawset(t,k,v) end})')
for f in toc:
    src = open(base + '/' + f).read()
    fn = L.execute('return function(src, name) local f, err = loadstring(src, name); if not f then error(err) end; return f end')(src, f)
    fn('OKSLoot', L.globals().NS)
L.execute(open(here + '/scenario.lua').read())
print("ALL OK")
