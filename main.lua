local addon = ...
local frame = CreateFrame("Frame", nil, UIParent)
frame:EnableMouse(false)
frame:SetFrameStrata("LOW")
frame:Hide()
local sprite = frame:CreateTexture(nil, "ARTWORK")
sprite:SetAllPoints()
local path = "Interface\\AddOns\\"..addon.."\\art.tga"
local db, homeX, homeY, offset
local function move(x)
    if offset == x then return end
    offset=x
    frame:ClearAllPoints()
    frame:SetPoint("CENTER",UIParent,"CENTER",homeX+x*db.size/48,homeY)
end
local function bound(n,limit)
    return math.min(math.max(0,limit),math.max(-math.max(0,limit),n))
end
local function layout()
    -- Keep the whole walk on screen, even after a UI scale change.
    homeX=bound(db.x, UIParent:GetWidth()/2-db.size*56/48-2)
    homeY=bound(db.y, UIParent:GetHeight()/2-db.size/2-2)
    frame:SetSize(db.size,db.size)
    local old=offset or 0
    offset=nil
    move(old)
    frame:SetShown(db.visible)
end
local function settings(saved)
    local defaults={size=48,x=470,y=-240,visible=true,walks=true,naps=true}
    if type(saved)=="table" then
        for k,v in pairs(defaults) do
            local value=saved[k]
            if type(value)==type(v) and value==value then defaults[k]=value end
        end
    end
    defaults.size=math.min(192,math.max(24,defaults.size))
    db=defaults
    RuCompanionDB=db
end
local function say(msg) print("|cff86ceffRu|r "..msg) end
local function restricted(value)
    return issecretvalue and issecretvalue(value)
end
-- Each pair is a zero-based tile number and its hold in seconds.
local clips = {
    idle={0,.65,1,.20,2,.16,3,.22,4,.64,5,.06,6,.10,7,.45},
    settle={8,.48,9,.23,10,.36,11,.38},
    nap={12,.65,13,.56,14,.60,15,.68},
    wake={16,.20,17,.14,18,.24},
    alert={18,.45,19,.55,18,.45,19,.55},
    combat={18,.45,19,.55},
    cheer={20,.16,21,.11,22,.16,23,.16,20,.12,21,.11,22,.16,23,.44},
    sad={24,.42,25,.36,26,.40,27,.90},
    wait={27,1.4,26,.42,27,2.2},
}
-- Each planted paw travels one pixel per frame, opposite the frame motion.
local offsets = {}
local function route(name, direction)
    local clip, positions = {}, {}
    local function step(tile, hold, x)
        positions[#clip+1]=x
        clip[#clip+1]=tile
        clip[#clip+1]=hold
    end
    local out = direction==1 and 44 or 28
    local back = direction==1 and 28 or 44
    step(19,.16,0)
    step(out==44 and 61 or 60,.14,0)
    for n=0,31 do step(out+(n+2)%16,.06,direction*n) end
    step(out==44 and 61 or 60,.18,direction*32)
    step(0,.30,direction*32)
    step(back==44 and 61 or 60,.18,direction*32)
    for n=0,31 do step(back+(n+2)%16,.06,direction*(32-n)) end
    step(back==44 and 61 or 60,.14,0)
    clips[name],offsets[name]=clip,positions
end
route("left",-1)
route("right",1)
-- A single pass over all 62 tiles. Game events always take priority.
clips.test={}
offsets.test={}
local function preview(name)
    local start=#clips.test
    for i,v in ipairs(clips[name]) do
        clips.test[start+i]=v
        if offsets[name] then offsets.test[start+i]=offsets[name][i] end
    end
end
preview("idle")
preview("left")
preview("settle")
preview("nap")
preview("wake")
preview("alert")
preview("cheer")
preview("sad")
preview("wake")

local mode,index,remaining,quiet,nextWalk,napTime
local unlocked=false
local dead,fighting=false,false
local function display()
    local routeOffsets=offsets[mode]
    local tile=clips[mode][index]
    local x,y=tile%8*64+8,math.floor(tile/8)*64+8
    move(routeOffsets and routeOffsets[index] or 0)
    sprite:SetTexCoord(x/512,(x+48)/512,y/512,(y+48)/512)
    remaining=clips[mode][index+1]
end
local function play(name)
    mode,index=name,1
    display()
end
local function normal()
    nextWalk=math.random(45,85)
    quiet=math.random(90,180)
    play(dead and "wait" or fighting and "combat" or "idle")
end
local function walk()
    nextWalk=math.random(45,85)
    play(math.random(2)==1 and "left" or "right")
end
local function sleep() return mode=="nap" or mode=="settle" end
local function finish()
    if mode=="test" then
        say("Preview finished. If you saw all the poses, the artwork is loading.")
        normal()
    elseif offsets[mode] then play("idle")
    elseif mode=="settle" then
        napTime=math.random(12,25)
        play("nap")
    elseif mode=="wake" or mode=="alert" or mode=="cheer" or mode=="sad" then
        normal()
    else play(mode) end
end
frame:SetScript("OnUpdate",function(_,dt)
    if not mode then return end
    if mode=="idle" and not unlocked then
        if db.naps then
            quiet=quiet-dt
            if quiet<=0 then play("settle") return end
        end
        if db.walks then
            nextWalk=nextWalk-dt
            if nextWalk<=0 then walk() return end
        end
    elseif mode=="nap" then
        napTime=napTime-dt
        if napTime<=0 then play("wake") return end
    end
    remaining=remaining-math.min(dt,.25)
    while remaining<=0 do
        local extra=remaining
        index=index+2
        if index>#clips[mode] then finish() else display() end
        remaining=remaining+extra
    end
end)

frame:SetMovable(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart",function(self) if unlocked then self:StartMoving() end end)
frame:SetScript("OnDragStop",function(self)
    self:StopMovingOrSizing()
    local x,y=self:GetCenter()
    local ux,uy=UIParent:GetCenter()
    if x and ux then
        db.x,db.y=math.floor(x-ux+.5),math.floor(y-uy+.5)
    end
    offset=nil
    layout()
end)
local function setLock(open)
    unlocked=open
    frame:EnableMouse(open)
    if open then
        play("idle")
        say("Drag Ru where you want him, then type /ru lock.")
    else
        say("Ru is locked in place. Clicks pass through him again.")
        normal()
    end
end

local function sync()
    local life=UnitIsDeadOrGhost("player")
    if not restricted(life) then dead=not not life end
    fighting=not not InCombatLockdown()
    normal()
end
local events={"PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED",
    "PLAYER_DEAD","PLAYER_ALIVE","PLAYER_UNGHOST","ENCOUNTER_END","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED"}
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent",function(_,event,...)
    if event=="ADDON_LOADED" then
        if (...)~=addon then return end
        frame:UnregisterEvent(event)
        settings(RuCompanionDB)
        sprite:SetTexture(path,"CLAMP","CLAMP","NEAREST")
        layout()
        normal()
        for _,name in ipairs(events) do frame:RegisterEvent(name) end
    elseif event=="PLAYER_ENTERING_WORLD" then
        sync()
        layout()
    elseif event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then
        layout()
    elseif event=="PLAYER_DEAD" then
        dead=true
        play("sad")
    elseif event=="PLAYER_ALIVE" or event=="PLAYER_UNGHOST" then
        -- Releasing spirit can fire PLAYER_ALIVE while still a ghost.
        local life=UnitIsDeadOrGhost("player")
        if not restricted(life) then
            if life then
                if not dead then dead=true play("wait") end
            elseif dead then
                dead=false
                play("wake")
            end
        end
    elseif event=="PLAYER_REGEN_DISABLED" then
        fighting=true
        if not dead then play(sleep() and "wake" or "combat") end
    elseif event=="PLAYER_REGEN_ENABLED" then
        fighting=false
        if not dead and mode~="cheer" then normal() end
    elseif event=="ENCOUNTER_END" and not dead then
        local success=select(5,...)
        if not restricted(success) and success==1 then play("cheer") end
    end
end)

SLASH_RUCOMPANION1="/ru"
SLASH_RUCOMPANION2="/rucompanion"
SlashCmdList.RUCOMPANION=function(msg)
    if not db then return end
    local cmd,args=msg:lower():match("^%s*(%S*)%s*(.-)%s*$")
    if cmd=="" then
        if not db.visible then
            db.visible=true
            sync()
            layout()
        elseif dead or fighting then
            say("Ru is busy right now. Type /ru help for commands.")
        else
            play("cheer")
        end
    elseif cmd=="unlock" or cmd=="lock" then
        if not db.visible then say("Type /ru show first.") return end
        setLock(cmd=="unlock")
    elseif cmd=="status" then
        local _,_,_,build=GetBuildInfo()
        say(("1.6.3, Forever interface %s, %s, size %d, position %.0f %.0f"):format(
            tostring(build),db.visible and mode or "hidden",db.size,homeX,homeY))
        say("Walks "..(db.walks and "on" or "off")..", naps "..(db.naps and "on" or "off"))
    elseif cmd=="show" or cmd=="hide" then
        db.visible=cmd=="show"
        if db.visible then sync() end
        layout()
    elseif cmd=="move" then
        local x,y=args:match("^([+-]?%d+)%s+([+-]?%d+)$")
        if not x or #x>6 or #y>6 then say("Use /ru move 470 -240, or /ru unlock to drag him.") return end
        db.x,db.y=tonumber(x),tonumber(y)
        layout()
    elseif cmd=="size" then
        local size=tonumber(args)
        if not size or size<24 or size>192 or size~=math.floor(size) then
            say("Use /ru size 48 or a whole number from 24 to 192.") return
        end
        db.size=size
        layout()
    elseif cmd=="defaults" then
        settings()
        sync()
        layout()
    elseif cmd=="reset" then sync()
    elseif cmd=="walks" then
        db.walks=not db.walks
        nextWalk=math.random(45,85)
        if not db.walks and (mode=="left" or mode=="right") then play("idle") end
        say("Automatic walks "..(db.walks and "on" or "off"))
    elseif cmd=="auto" or cmd=="naps" then
        db.naps=not db.naps
        quiet=math.random(90,180)
        say("Automatic naps "..(db.naps and "on" or "off"))
    elseif cmd=="test" or cmd=="sleep" or cmd=="walk" or cmd=="wake" or cmd=="combat" or cmd=="cheer" or cmd=="sad" then
        if dead or fighting then say("Try previews when alive and out of combat.") return end
        if not db.visible then say("Type /ru show first.") return end
        if cmd=="test" then
            say("Previewing idle, walk, nap, wake, combat, cheer and sad. Use /ru reset to stop.")
            play("test")
        elseif cmd=="walk" then
            quiet=math.random(90,180)
            walk()
        elseif cmd=="sleep" then play("settle")
        elseif cmd=="combat" then play("alert")
        else play(cmd) end
    else
        say("Ru hangs out on his own and reacts to fights, boss kills and deaths.")
        say("/ru  call him over")
        say("/ru unlock  drag him anywhere, then /ru lock")
        say("/ru size 48  change his size, 24 to 192")
        say("/ru hide  or  /ru show  put him away or bring him back")
        say("/ru walks  or  /ru naps  turn his wandering or napping on and off")
        say("/ru test  watch all his animations, /ru reset to stop")
        say("/ru walk, sleep, cheer, sad, combat  play one animation")
        say("/ru defaults  reset his size, spot and settings")
        say("/ru status  details to share if something looks wrong")
    end
end
