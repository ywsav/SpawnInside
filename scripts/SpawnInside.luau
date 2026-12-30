-- Spawn Inside 0.1.4 | VISE | GTA VI 1.0.2.1 story mode
-- No keybinds. Reads only until one driver-seat request at the end of a delivery.
local N, read = vise.native, vise.memory.read
local call, u32 = N.call, buffer.readu32
local function log(s) vise.log("[Spawn Inside 0.1.4] "..s) end
local function valid(h)
    return type(h)=="string" and #h==16 and N.handle_valid(h)
        and call("ENTITY::DOES_ENTITY_EXIST","h->b",h)==true
end
local function ptr(b,i) return u32(b,i)+u32(b,i+4)*4294967296 end
local function pos(h)
    local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
    assert(math.abs(x)<1e6 and math.abs(y)<1e6 and math.abs(z)<1e6,"invalid coordinates")
    return {x,y,z}
end
local function distance2(a,b)
    return (a[1]-b[1])^2+(a[2]-b[2])^2+(a[3]-b[3])^2
end
local function phoneUp(p)
    return call("MOBILE::_GET_MOBILE_PHONE_STATE_FOR_PED","h->i32",p)~=-1
        or call("PED::IS_PED_RUNNING_MOBILE_PHONE_TASK","h,b->b",p,false)
end

-- gamemodes 2710FE and 271D47. The object includes an eight-byte VM header.
-- Locate the app only while the phone is up. A highlighted list row never arms it.
local APP, PHONE, LIST, SERVICE = 0xbb08193c,0xc44a10d7,0xb05c3242,0x3d4d7e7b
local needle=string.char(0x3c,0x19,0x08,0xbb)
local image,base,bytes,owner,cursor,retry=nil,0,0,nil,0,0
local first,scanned,phoneSeen,listSeen,serviceSeen=0,0,false,false,false
local function inside(p,n)
    return p%8==0 and p>=base and p+n<=base+bytes
end
local function active(b,tag)
    return b and buffer.readu8(b,8)==1 and u32(b,12)==tag
end
local function inspect(p)
    if not inside(p,0x190) then return end
    local a=read(p,0x190)
    if not active(a,APP) then return end
    local ph,sc=ptr(a,0x180),ptr(a,0x188)
    if not inside(ph,16) or not inside(sc,20) or not active(read(ph,16),PHONE) then return end
    local screen=read(sc,20)
    if not active(screen,APP) then return end
    local page=u32(screen,16)
    if page==LIST then return LIST end
    if page~=SERVICE then return end
    local serial,lo,hi=u32(a,0xd0),u32(a,0xe8),u32(a,0xec)
    if serial==0 or serial==0xffffffff or (lo==0 and hi==0)
        or (lo==0xffffffff and hi==0xffffffff) then return 0 end
    return page,string.format("0x%08X%08X",hi,lo),serial
end
local function focus(now)
    if not image then image=tonumber(call("VISE::_GAME_IMAGE_BASE","->u64")) end
    if not image or image<65536 or image>0x7FFF00000000 then return end
    local a,b=read(image+0xabce178,8),read(image+0xabce1b0,8)
    if not a or not b then return end
    local start,size=ptr(a,0),ptr(b,0)
    if start<65536 or start%8~=0 or size<4096 or size>67108864 or start+size>0x7FFFFFFFFFFF then return end
    if base~=start or bytes~=size then
        -- Prioritize the common phone allocation area, then wrap and check
        -- every other page once. Never assume an object lives at a fixed offset.
        first=if size>0x500000 then 0x500000 else 0
        base,bytes,owner,cursor,retry,scanned=start,size,nil,first,0,0
    end
    if owner then
        local page,key,id=inspect(owner)
        if page then return page,key,id end
        owner=nil
    end
    if now<retry then return end
    -- Plain byte search in bounded, aligned chunks. No per-word Lua heap walk.
    for _=1,64 do
        local n=math.min(4096,bytes-cursor,bytes-scanned)
        local addr=base+cursor
        local block=read(addr,n)
        cursor=(cursor+n)%bytes
        scanned+=n
        local done=scanned>=bytes
        if done then
            cursor,scanned,retry=first,0,now+0.12
        end
        if block then
            local data=buffer.readstring(block,0,n)
            local i=string.find(data,needle,1,true)
            while i do
                local p=addr+i-13
                local page,key,id=inspect(p)
                if page then
                    owner=p
                    return page,key,id
                end
                i=string.find(data,needle,i+4,true)
            end
        end
        if done then break end
    end
    return
end

-- VISE handles are opaque 16-byte values. Copy the VM array on the same tick.
local out=buffer.create(16)
local function nearby(p)
    buffer.fill(out,0,0)
    call("PED::GET_PED_NEARBY_VEHICLES","h,buf->",p,out)
    local addr=ptr(out,0)
    if addr<65536 or addr>0x7FFFFFFFF000 then return end
    local head=read(addr,40)
    if not head or u32(head,16)~=16 then return end
    local n=u32(head,8)
    if n>32 then return end
    local cars={}
    if n==0 then return cars end
    local data=read(addr+40,n*16)
    if not data then return end
    for i=0,n-1 do
        local h=buffer.readstring(data,16*i,16)
        if N.handle_valid(h) then cars[h]=true end
    end
    return cars
end
local function model(h)
    local raw=call("ENTITY::GET_ENTITY_MODEL","h->u64",h)
    if type(raw)~="string" then return end
    local hex=string.match(raw,"^0[xX](%x+)$") or string.match(raw,"^(%x+)$")
    if hex and #hex<=16 then return "0x"..string.rep("0",16-#hex)..string.upper(hex) end
    return nil
end
-- The ped's perception array can omit parked cars. Compare exact model hashes
-- across independent sources and deduplicate by the full 16-byte entity handle.
local emptyHandle=string.rep("\0",16)
local function collect(p,key,here,full)
    local around=nearby(p)
    local seen,hits={},{}
    local n,world,direct,spatial,total=0,0,0,0,0
    local function add(h,source)
        if not h or seen[h] then return end
        seen[h]=true
        if valid(h) and model(h)==key then
            hits[h]={at=pos(h),source=source}
        end
    end
    -- The host can query the full vehicle pool by position even when the
    -- requested car is outside our bounded snapshot. Exclude the first hit
    -- once so a closer, unrelated parked car cannot hide the delivery.
    local exclude=emptyHandle
    for rank=1,2 do
        local ok,h=pcall(call,"VISE::_POOL_FIND_NEAREST","i32,f32,f32,f32,f32,h->h",
            1,here[1],here[2],here[3],24.0,exclude)
        if not ok or h==exclude or not valid(h) then break end
        add(h,"spatial/"..rank)
        if hits[h] then spatial=rank end
        exclude=h
    end
    if around then
        for h in pairs(around) do
            n+=1
            add(h,"nearby")
        end
    end
    -- Only called in a loaded world, never during a switch, cutscene or fade.
    for _,flags in ipairs({70,0,127}) do
        local h=call("VEHICLE::GET_CLOSEST_VEHICLE","v3,f32,u64,i32->h",
            here[1],here[2],here[3],24.0,key,flags)
        add(h,"direct/"..flags)
        if hits[h] then direct+=1 end
    end
    if full then
        local ok,count=pcall(call,"VISE::_POOL_SNAPSHOT","i32->i32",1)
        if ok and type(count)=="number" and count>0 then
            total=count
            world=math.min(512,total)
            for i=0,world-1 do
                local h=call("VISE::_POOL_SNAPSHOT_AT","i32,i32->h",1,i)
                add(h,"pool")
            end
        end
    end
    local info=string.format("near=%d spatial=%d direct=%d pool=%d/%d",around and n or -1,spatial,direct,world,total)
    if not around and world==0 and direct==0 and spatial==0 then return nil,info end
    return hits,info
end
local function choose(s,here,now)
    local full=now>=s.nextPool
    if full then s.nextPool=now+0.55 end
    local cars,info=collect(s.ped,s.key,here,full)
    if not cars then return nil,"lookup unavailable "..info end
    local found,reason,closest,old=nil,nil,math.huge,0
    for h,hit in pairs(cars) do
        local at,prior=hit.at,s.before[h]
        local d=distance2(here,at)
        closest=math.min(closest,d)
        if prior then old+=1 end
        -- A switch can relocate the same stored vehicle. A parked one that
        -- stayed put remains excluded, regardless of how far the player moved.
        local moved=prior and s.switched and distance2(prior.at,at)>10^2
        if (not prior or moved) and d<=(s.switched and 22 or 14)^2 and math.abs(here[3]-at[3])<3 then
            if found then return nil,"ambiguous cars" end
            found=h
            reason=string.format("%s %s %.1fm",hit.source,moved and "relocated" or "new",math.sqrt(d))
        end
    end
    if full then
        s.summary=info.." previous="..old.." closest="..(closest<math.huge and string.format("%.1fm",math.sqrt(closest)) or "none")
    end
    if found then log("match "..reason) end
    return found
end

local now,wake,state,blocked=0,0,nil,false
-- One read-only cross-check against the first occupied car after loading.
local checked=false
local function checkDriver(p)
    if now<1 or checked or now>90 then return end
    local car=call("PED::GET_VEHICLE_PED_IS_USING","h,b->h",p,false)
    if not valid(car) or call("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",car,-1)~=p then return end
    if call("STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS","->b")~=false
        or call("CAMERA::IS_SCREEN_FADED_IN","->b")~=true
        or call("CAMERA::IS_GAMEPLAY_CAM_RENDERING","->b")~=true
        or call("ANIMSCENE::_IS_CUTSCENE_PLAYING","->b")~=false then return end
    checked=true
    local key=model(car)
    if not key then
        log("driver check: invalid model")
        return
    end
    local found,info=collect(p,key,pos(p),true)
    log("driver check "..key.." "..info.." source="..(found and found[car] and found[car].source or "missing"))
end
local function finish(reason)
    log(reason)
    state,blocked,wake=nil,true,now+0.15
end
local function tick(dt)
    now+=dt
    if now<wake then return end
    wake=now+0.12
    local p=call("PLAYER::PLAYER_PED_ID","->h")
    if not valid(p) or (state and (p~=state.ped or dt>1)) then
        if state then finish("cancelled: player changed or tick gap") end
        return
    end
    local s=state
    if s and s.sent then
        if valid(s.sent) and call("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",s.sent,-1)==p then
            finish("driver verified "..s.key)
        elseif now>=s.deadline then finish("seat unconfirmed, no retry") end
        return
    end
    local up=phoneUp(p)
    if not up then
        blocked,retry=false,0
        if phoneSeen and not serviceSeen then
            log(listSeen and "phone closed, list only" or "phone closed, no Scooter Bros page observed")
        end
        phoneSeen,listSeen,serviceSeen=false,false,false
    end
    if not s and (blocked or not up) then
        if not up and not checked then checkDriver(p) end
        return
    end
    -- Scooter Bros uses the switch sequence for some deliveries. Only an existing
    -- service selection can follow one. The original player handle must survive.
    local switching=call("STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS","->b")
    if switching==nil or call("ENTITY::IS_ENTITY_DEAD","h->b",p)~=false then
        if s then finish("cancelled: player unavailable") end
        return
    end
    if switching and not s then return end
    wake=now
    local page,key,id
    if up and (not s or not s.started) then
        phoneSeen=true
        page,key,id=focus(now)
        if page==LIST and not listSeen then
            listSeen=true
            log("Scooter Bros list detected")
        elseif page==SERVICE and not serviceSeen then
            serviceSeen=true
            log("request screen "..key)
        end
    end
    if not s and page~=SERVICE then return end
    local cut=call("ANIMSCENE::_IS_CUTSCENE_PLAYING","->b")
    local black=call("CAMERA::IS_SCREEN_FADED_OUT","->b")
    local gameCam=call("CAMERA::IS_GAMEPLAY_CAM_RENDERING","->b")
    local visible=call("CAMERA::IS_SCREEN_FADED_IN","->b")
    if not s then
        if cut or black or not visible or not key or call("VEHICLE::IS_THIS_MODEL_A_CAR","u64->b",key)~=true then return end
        local here=pos(p)
        local before,info=collect(p,key,here,true)
        if not before then return finish("skipped: no vehicle baseline") end
        state={ped=p,key=key,id=id,before=before,origin=here,hadCam=gameCam,
            last=now,refresh=now+0.18,deadline=now+60}
        log("service "..key.." "..info)
        return
    end
    if now>s.deadline then
        local stage=s.returned and ("no eligible car "..(s.summary or "")) or s.started and "transition incomplete" or "service expired"
        return finish(stage.." "..s.key)
    end
    if not s.started then
        if page==LIST or (page==SERVICE and (key~=s.key or id~=s.id)) then
            state=nil
            return
        end
        if page==SERVICE then
            s.last=now
            if gameCam and visible and now>=s.refresh then s.origin=pos(p) end
        end
        if now-s.last>3 then return finish("no transition, skipped") end
        if switching or cut or black or (s.hadCam and not gameCam and not up) then
            s.switched=switching
            s.started,s.deadline,s.hard=now,now+25,switching or cut or black
            log("transition "..(switching and "switch" or cut and "scene" or black and "fade" or "camera"))
        elseif now>=s.refresh and visible then
            s.refresh=now+0.18
            local here=pos(p)
            local cars=collect(p,s.key,here,false)
            if not cars then return finish("cancelled: lost baseline") end
            for h,hit in pairs(cars) do
                if not s.before[h] and distance2(here,hit.at)<=24^2 then return finish("ordinary arrival, skipped") end
                s.before[h]=hit
            end
        end
        return
    end
    if switching then s.switched=true end
    if switching or black or cut then s.hard=true end
    if switching or not visible or cut or black or not gameCam or up then
        if s.returned then return finish("cancelled: second transition") end
        return
    end
    if not s.returned then
        if now-s.started<0.08 then return finish("transition too short") end
        if not s.hard and (now-s.started<0.4 or distance2(pos(p),s.origin)<3^2) then
            return finish("camera only, skipped")
        end
        s.returned,s.deadline,s.nextPool,s.landing=now,now+(s.switched and 3.5 or 1.2),now,pos(p)
        log("gameplay resumed "..s.key)
    end
    if call("PED::IS_PED_ON_FOOT","h->b",p)~=true
        or call("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",p)~=false
        or call("PED::IS_PED_RAGDOLL","h->b",p)~=false then return finish("player busy") end
    local here=pos(p)
    if distance2(here,s.landing)>3^2 then return finish("player walked away") end
    local car,why=choose(s,here,now)
    if why then return finish(why) end
    if not car then
        wake=now+0.12
        return
    end
    if call("ENTITY::GET_ENTITY_SPEED","h->f32",car)>1.5
        or call("VEHICLE::IS_VEHICLE_DRIVEABLE","h,b,b->b",car,false,false)~=true
        or call("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",car,-1)~=true
        or valid(call("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",car,-1)) then
        return finish("car moving, unavailable or occupied")
    end
    s.sent,s.deadline=car,now+0.6
    call("PED::SET_PED_INTO_VEHICLE","h,h,i32->",p,car,-1)
    return
end
local lastError
vise.on_tick(function(dt)
    local ok,err=pcall(tick,dt)
    if not ok then
        state,blocked,wake=nil,true,now+2
        if err~=lastError then
            log("error "..tostring(err))
            lastError=err
        end
    end
end)
log("ready | transition deliveries only")
