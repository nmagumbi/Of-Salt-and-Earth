-- Native local narration. No chat, network, microphone or global TTS settings.
local _, addon = ...
local speech = {}
addon.speech = speech
local settings, eventFrame, active, pending, utterance, chunks, cursor, nextChapter, passage, ready, deadline
local segmentNow, startedEvent, dragging, shownSegment
local readyAt, ackUntil, retryCount, traceEnabled
local startUntil, earlyStarted, earlyFinished
local function trace(message) if traceEnabled then print("Of Salt and Earth audio trace: "..message) end end
local function tell(text) print("Of Salt and Earth audio: "..text) end
local function api()
    return C_VoiceChat and type(C_VoiceChat.SpeakText)=="function" and type(C_VoiceChat.GetTtsVoices)=="function" and type(C_VoiceChat.StopSpeakingText)=="function"
end
local function number(v,default,lo,hi)
    v=tonumber(v)
    if not v or v~=v then v=default end
    return math.max(lo,math.min(hi,math.floor(v)))
end
function speech.configure(s)
    settings=s
    settings.ttsRate=number(settings.ttsRate,0,-5,5)
    settings.ttsVolume=number(settings.ttsVolume,70,0,100)
    settings.ttsContinuous=settings.ttsContinuous==true
    settings.ttsCaptions=settings.ttsCaptions~=false
    settings.ttsCaptionWidth=number(settings.ttsCaptionWidth,640,420,900)
    settings.ttsCaptionFont=number(settings.ttsCaptionFont,18,14,28)
    settings.ttsCaptionContrast=settings.ttsCaptionContrast==true
end
local function voices()
    if not api() then return {} end
    local ok,list=pcall(C_VoiceChat.GetTtsVoices)
    if not ok or type(list)~="table" then return {} end
    local out={}
    for _,v in ipairs(list) do
        if type(v)=="table" and type(v.voiceID)=="number" then out[#out+1]=v end
    end
    return out
end
local function voice()
    local list=voices()
    for _,v in ipairs(list) do if settings.ttsVoice==v.voiceID then return v.voiceID end end
    return list[1] and list[1].voiceID
end
-- One verse (or bounded portion of a long verse) per utterance, with matching captions.
local function xml(s) return s:gsub("&","&amp;"):gsub("<","&lt;"):gsub(">","&gt;") end
local function plain(s) return s:gsub("|","||") end
function speech.makeSegments(p,startVerse)
    local out={}
    for row in (p.text.."\n"):gmatch("([^\n]*)\n") do
        local v,text=row:match("^(%d+[%-%d]*[a-z]?)%s+(.*)$")
        if not v then v,text=row:match("^(%d+–%d+[a-z]?)%s+(.*)$") end
        local first=v and tonumber(v:match("^%d+"))
        local last=v and tonumber(v:match("%-(%d+)") or v:match("–(%d+)")) or first
        if v and text:match("%S") and (not startVerse or (last and last>=startVerse)) then
            local buffer=""
            for word in text:gmatch("%S+") do
                if #xml(word)>500 then return nil end
                local joined=buffer=="" and word or buffer.." "..word
                if #xml(joined)>500 then out[#out+1]={verse=v,text=buffer,spoken=xml(buffer)}; buffer=word else buffer=joined end
            end
            if buffer~="" then out[#out+1]={verse=v,text=buffer,spoken=xml(buffer)} end
        elseif row~="" and not v then
            -- Unknown record shape: fail closed, do not narrate a mistaken identifier.
            return nil
        end
    end
    return out
end
-- Combine short adjacent verses into natural bounded utterances. This avoids unnecessary
-- engine transitions and minimum-duration errors. Captions describe the exact spoken group.
function speech.makeReadingSegments(p,startVerse)
    local verses=speech.makeSegments(p,startVerse)
    if not verses then return nil end
    local out={}
    for _,v in ipairs(verses) do
        local prev=out[#out]
        if prev and #prev.spoken+#v.spoken+1<=460 then
            prev.text=prev.text.." "..v.text; prev.spoken=prev.spoken.." "..v.spoken
            prev.lastVerse=v.verse
        else out[#out+1]={verse=v.verse,lastVerse=v.verse,text=v.text,spoken=v.spoken} end
    end
    return out
end
function speech.makeChunks(p)
    local segments=speech.makeReadingSegments(p)
    if not segments then return nil end
    local result={}; for _,entry in ipairs(segments) do result[#result+1]=entry.spoken end
    return result
end
local overlay
local function captionHide() if overlay then overlay:Hide() end end
local function captionShow(segment)
    if not segment or not passage then return end
    if not settings.ttsCaptions then captionHide(); return end
    if not UIParent then return end -- synthetic tests do not create UI
    if not overlay then
        overlay=CreateFrame("Frame","SaltAndLightNarrationFrame",UIParent,"BackdropTemplate")
        overlay:SetFrameStrata("HIGH"); overlay:SetClampedToScreen(true); overlay:SetMovable(true); overlay:EnableMouse(true)
        overlay:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",edgeSize=24,insets={left=7,right=7,top=7,bottom=7}})
        overlay:SetBackdropColor(.04,.04,.04,.76)
        overlay.title=overlay:CreateFontString(nil,"OVERLAY","GameFontNormalSmall"); overlay.title:SetPoint("TOP",0,-13); overlay.title:SetJustifyH("CENTER")
        overlay.text=overlay:CreateFontString(nil,"OVERLAY","GameFontHighlight"); overlay.text:SetPoint("TOPLEFT",22,-33); overlay.text:SetPoint("TOPRIGHT",-22,-33); overlay.text:SetJustifyH("CENTER"); overlay.text:SetJustifyV("TOP"); overlay.text:SetWordWrap(true); overlay.text:SetSpacing(4)
        local f=overlay.text:GetFont(); if f then overlay.text:SetFont(f,settings.ttsCaptionFont,"") end
        local stop=CreateFrame("Button",nil,overlay,"UIPanelButtonTemplate"); stop:SetSize(54,21); stop:SetPoint("TOPRIGHT",-12,-8); stop:SetText("Stop"); stop:SetScript("OnClick",function() speech.stop() end)
        local hide=CreateFrame("Button",nil,overlay,"UIPanelButtonTemplate"); hide:SetSize(54,21); hide:SetPoint("TOPLEFT",12,-8); hide:SetText("Hide"); hide:SetScript("OnClick",function() settings.ttsCaptions=false; captionHide() end)
        -- Stop stays discoverable and clickable; no parent/child hover flicker.
        hide:Hide()
        overlay:SetScript("OnEnter",function() hide:Show() end)
        overlay:SetScript("OnLeave",function() if not hide:IsMouseOver() then hide:Hide() end end)
        hide:SetScript("OnLeave",function() if not overlay:IsMouseOver() then hide:Hide() end end)
        overlay:RegisterForDrag("LeftButton"); overlay:SetScript("OnDragStart",function() dragging=true; overlay:StartMoving() end)
        overlay:SetScript("OnDragStop",function() overlay:StopMovingOrSizing(); dragging=false; local x,y=overlay:GetCenter(); local cx,cy=UIParent:GetCenter(); if x and y and cx and cy then settings.ttsCaptionX=x-cx; settings.ttsCaptionY=y-cy end end)
    end
    if not dragging then
    overlay:ClearAllPoints()
    if type(settings.ttsCaptionX)=="number" and type(settings.ttsCaptionY)=="number" then overlay:SetPoint("CENTER",UIParent,"CENTER",settings.ttsCaptionX,settings.ttsCaptionY)
    else overlay:SetPoint("BOTTOM",UIParent,"BOTTOM",0,180) end
    end
    local width=math.min(settings.ttsCaptionWidth, math.max(320,UIParent:GetWidth()-24))
    overlay:SetWidth(width)
    local f=overlay.text:GetFont(); if f then overlay.text:SetFont(f,settings.ttsCaptionFont,"") end
    if settings.ttsCaptionContrast then overlay:SetBackdropColor(0,0,0,.98); overlay.text:SetTextColor(1,1,1) else overlay:SetBackdropColor(.04,.04,.04,.76); overlay.text:SetTextColor(1,.97,.91) end
    local ref=segment.verse
    if segment.lastVerse and segment.lastVerse~=ref then ref=(ref:match("^%d+") or ref).."–"..(segment.lastVerse:match("(%d+)[a-z]?$") or segment.lastVerse) end
    overlay.title:SetText(plain(passage.ref)..":"..plain(ref))
    overlay.text:SetWidth(width-44); overlay.text:SetText(plain(segment.text))
    overlay:SetHeight(math.max(68,overlay.text:GetStringHeight()+49)); overlay:Show()
end
local function showStarted(segment)
    if not segment or shownSegment==segment then return end
    shownSegment=segment
    settings.ttsResume={id=passage.id,verse=segment.verse}
    if addon.onSpeechCaption then addon.onSpeechCaption(passage,segment,cursor,#chunks) end
    captionShow(segment)
end
local function clear()
    active,pending,utterance,ready,deadline=false,false,nil,false,nil
    readyAt,ackUntil,retryCount=nil,nil,0
    startUntil,earlyStarted,earlyFinished=nil,nil,nil
    if addon.onSpeechState then addon.onSpeechState(false) end
    chunks,cursor,nextChapter,passage=nil,nil,nil,nil
    segmentNow,shownSegment=nil,nil
    captionHide()
    if addon.onSpeechCaption then addon.onSpeechCaption(nil) end
    if eventFrame then eventFrame:SetScript("OnUpdate",nil) end
end
function speech.isActive() return active==true end
function speech.stop()
    local wasActive=active
    clear()
    if wasActive and api() then pcall(C_VoiceChat.StopSpeakingText) end
end
local function fail(reason)
    -- Stop our sequence; don't blindly stop unrelated speech after a failure.
    clear(); tell(reason)
end
local function now()
    return type(GetTime)=="function" and GetTime() or 0
end
local pump
local function onUpdate()
    if not active then return end
    if pending and ackUntil and now()>ackUntil then fail("Speech engine did not acknowledge the request. Try /bible audio trace on, then Listen."); return end
    if startUntil and now()>startUntil then fail("Playback did not report starting. Use /bible resume to retry the same passage; /bible audio trace on for diagnostics."); return end
    if deadline and now()>deadline then fail("Playback completion was not confirmed. Use /bible resume to retry the same passage."); return end
    if ready and now()>=(readyAt or 0) then ready=false; pump() end
end
pump=function()
    if not active then return end
    if cursor>#chunks then
        local p=settings.ttsContinuous and nextChapter and nextChapter(passage)
        if not p then clear(); tell("Reading finished."); return end
        passage=p; chunks=speech.makeReadingSegments(p); cursor=1
        if not chunks or #chunks==0 then fail("Unable to prepare next chapter."); return end
    end
    local id=voice()
    if id==nil then fail("No installed local voice available."); return end
    pending=true; utterance=nil; deadline=now()+180; ackUntil=now()+5
    startUntil=nil; earlyStarted=nil; earlyFinished=nil
    -- Accept a delayed acknowledgement only within the short request window.
    -- The client shares native speech events; run one TTS addon at a time.
    local segment=chunks[cursor]
    segmentNow=segment; shownSegment=nil
    -- Save the requested position before asking the engine; never skip an unconfirmed group.
    settings.ttsResume={id=passage.id,verse=segment.verse}
    trace("request "..cursor.." / "..#chunks)
    local ok=pcall(C_VoiceChat.SpeakText,id,segment.spoken,settings.ttsRate,settings.ttsVolume,false)
    if not ok then fail("Native speech request failed."); return end
end
local function complete()
    utterance=nil; startUntil=nil; cursor=cursor+1; ready=true; readyAt=now()+.35; retryCount=0; deadline=now()+180
    segmentNow,shownSegment=nil,nil
    -- Keep the last caption visible during the short transition, avoiding flicker.
end
local function event(_,ev,a,b)
    if not active then return end
    trace(ev.." "..tostring(a).." "..tostring(b))
    if ev=="VOICE_CHAT_TTS_SPEAK_TEXT_UPDATE" and pending then
        if (a==0 or a==6) and type(b)=="number" then
            utterance=b; pending=false; ackUntil=nil
            startUntil=startedEvent and now()+15 or nil
            if not startedEvent or earlyStarted==b then startUntil=nil; showStarted(segmentNow) end
            if earlyFinished==b then showStarted(segmentNow); complete() end
            earlyStarted,earlyFinished=nil,nil
        elseif a==8 and (retryCount or 0)<1 then
            retryCount=(retryCount or 0)+1; pending=false; ready=true; readyAt=now()+.65; ackUntil=nil
        else fail("Speech engine rejected request (status "..tostring(a)..").") end
    elseif ev=="VOICE_CHAT_TTS_PLAYBACK_STARTED" then
        if utterance~=nil and a==utterance then startUntil=nil; showStarted(segmentNow)
        elseif pending and type(a)=="number" then earlyStarted=a end
    elseif ev=="VOICE_CHAT_TTS_PLAYBACK_FINISHED" then
        if utterance~=nil and a==utterance then complete()
        elseif pending and type(a)=="number" then earlyFinished=a end
    elseif ev=="VOICE_CHAT_TTS_PLAYBACK_FAILED" and utterance~=nil and a==utterance then
        fail("Speech playback failed (status "..tostring(b)..").")
    elseif ev=="PLAYER_LOGOUT" then speech.stop() end
end
local function events()
    if eventFrame then return true end
    if type(CreateFrame)~="function" or type(GetTime)~="function" then return false end
    local f=CreateFrame("Frame")
    for _,ev in ipairs({"VOICE_CHAT_TTS_SPEAK_TEXT_UPDATE","VOICE_CHAT_TTS_PLAYBACK_FINISHED","VOICE_CHAT_TTS_PLAYBACK_FAILED","PLAYER_LOGOUT"}) do
        local ok=pcall(f.RegisterEvent,f,ev)
        if not ok then f:UnregisterAllEvents(); return false end
    end
    startedEvent=pcall(f.RegisterEvent,f,"VOICE_CHAT_TTS_PLAYBACK_STARTED")
    f:SetScript("OnEvent",event); eventFrame=f; return true
end
function speech.listen(p,following,startVerse)
    if not settings or not p then tell("Open a Scripture passage first."); return end
    if not api() or not events() then tell("Native narration is unavailable on this client."); return end
    if voice()==nil then tell("No local TTS voice found. Install a Windows speech voice and restart WoW."); return end
    if active then speech.stop() end
    local list=speech.makeReadingSegments(p,startVerse)
    if not list or #list==0 then tell("Cannot prepare this reading."); return end
    passage,chunks,cursor,nextChapter=p,list,1,following
    active=true; retryCount=0; if addon.onSpeechState then addon.onSpeechState(true) end; eventFrame:SetScript("OnUpdate",onUpdate); pump()
end
function speech.command(cmd,p,following,startVerse)
    if cmd=="listen" then speech.listen(p,following,startVerse); return true end
    if cmd=="stop" then speech.stop(); return true end
    if not cmd:match("^audio") then return false end
    if not settings then tell("Open the reader first."); return true end
    local option,value=cmd:match("^audio%s+(%S+)%s*(.-)$")
    if option=="voice" then
        local list=voices()
        if value=="" then for i,v in ipairs(list) do tell(i..": "..tostring(v.name or v.voiceID)) end
        else local i=tonumber(value); if i and list[i] then settings.ttsVoice=list[i].voiceID; tell("Voice: "..tostring(list[i].name or list[i].voiceID)) else tell("Choose a listed voice number.") end end
    elseif option=="trace" and (value=="on" or value=="off") then traceEnabled=value=="on"; tell("Event trace "..value.." (no Scripture or journal text).")
    elseif option=="rate" and tonumber(value) then settings.ttsRate=number(value,0,-5,5); tell("Rate "..settings.ttsRate)
    elseif option=="volume" and tonumber(value) then settings.ttsVolume=number(value,70,0,100); tell("Volume "..settings.ttsVolume)
    elseif option=="font" and tonumber(value) then settings.ttsCaptionFont=number(value,18,14,28); if shownSegment then captionShow(shownSegment) end; tell("Caption font "..settings.ttsCaptionFont)
    elseif option=="contrast" and (value=="on" or value=="off") then settings.ttsCaptionContrast=value=="on"; if shownSegment then captionShow(shownSegment) end; tell("Caption contrast "..value)
    elseif option=="captions" and (value=="on" or value=="off") then settings.ttsCaptions=value=="on"; if not settings.ttsCaptions then captionHide() elseif shownSegment then captionShow(shownSegment) end; tell("Captions "..value)
    elseif option=="continuous" and (value=="on" or value=="off") then settings.ttsContinuous=value=="on"; tell("Continuous "..value)
    else tell("Commands: /bible listen, /bible stop, /bible audio voice [number], /bible audio rate -5..5, /bible audio volume 0..100, /bible audio continuous on|off, /bible audio captions on|off, /bible audio font 14..28, /bible audio contrast on|off. Stop may interrupt other native TTS; use one narration addon at a time.") end
    return true
end
