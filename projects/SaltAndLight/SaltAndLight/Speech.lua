-- Native local narration. No chat, network, microphone or global TTS settings.
local _, addon = ...
local speech = {}
addon.speech = speech
local settings, eventFrame, active, pending, utterance, chunks, cursor, nextChapter, passage, ready, deadline
local segmentNow, startedEvent, dragging, shownSegment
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
function speech.makeChunks(p)
    local segments=speech.makeSegments(p)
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
        overlay:SetBackdropColor(.09,.075,.045,.91)
        local icon=overlay:CreateTexture(nil,"ARTWORK"); icon:SetSize(42,42); icon:SetPoint("TOPLEFT",16,-17); icon:SetTexture("Interface\\AddOns\\SaltAndLight\\Icon")
        overlay.title=overlay:CreateFontString(nil,"OVERLAY","GameFontNormal"); overlay.title:SetPoint("TOPLEFT",70,-17); overlay.title:SetPoint("TOPRIGHT",-125,-17); overlay.title:SetJustifyH("LEFT")
        overlay.text=overlay:CreateFontString(nil,"OVERLAY","GameFontHighlight"); overlay.text:SetPoint("TOPLEFT",70,-39); overlay.text:SetPoint("TOPRIGHT",-20,-39); overlay.text:SetJustifyH("LEFT"); overlay.text:SetJustifyV("TOP"); overlay.text:SetWordWrap(true); overlay.text:SetSpacing(3)
        local f=overlay.text:GetFont(); if f then overlay.text:SetFont(f,settings.ttsCaptionFont,"") end
        overlay.progress=overlay:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); overlay.progress:SetPoint("BOTTOMLEFT",20,15)
        local function button(text,x,fn)
            local b=CreateFrame("Button",nil,overlay,"UIPanelButtonTemplate"); b:SetSize(60,24); b:SetPoint("BOTTOMRIGHT",x,10); b:SetText(text); b:SetScript("OnClick",fn); return b
        end
        button("Stop",-15,function() speech.stop() end)
        button("Hide",-80,function() settings.ttsCaptions=false; captionHide() end)
        button("Width",-145,function() settings.ttsCaptionWidth=settings.ttsCaptionWidth>=840 and 420 or settings.ttsCaptionWidth+140; if shownSegment then captionShow(shownSegment) end end)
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
    if settings.ttsCaptionContrast then overlay:SetBackdropColor(0,0,0,.98); overlay.text:SetTextColor(1,1,1) else overlay:SetBackdropColor(.09,.075,.045,.91); overlay.text:SetTextColor(1,.95,.83) end
    overlay.title:SetText("OF SALT AND EARTH  •  "..plain(passage.ref).."  |cffd9b96e v."..plain(segment.verse).."|r")
    overlay.text:SetWidth(width-90); overlay.text:SetText(plain(segment.text))
    overlay.progress:SetText((addon.translation or "KJV").." • segment "..cursor.." / "..#chunks)
    overlay:SetHeight(math.max(125,overlay.text:GetStringHeight()+83)); overlay:Show()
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
    chunks,cursor,nextChapter,passage=nil,nil,nil,nil
    segmentNow,shownSegment=nil,nil
    captionHide()
    if addon.onSpeechCaption then addon.onSpeechCaption(nil) end
    if eventFrame then eventFrame:SetScript("OnUpdate",nil) end
end
function speech.stop()
    if active and api() then pcall(C_VoiceChat.StopSpeakingText) end
    clear()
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
    if deadline and now()>deadline then fail("Playback events timed out. Use Listen again or check installed voices."); return end
    if ready then ready=false; pump() end
end
pump=function()
    if not active then return end
    if cursor>#chunks then
        local p=settings.ttsContinuous and nextChapter and nextChapter(passage)
        if not p then clear(); tell("Reading finished."); return end
        passage=p; chunks=speech.makeSegments(p); cursor=1
        if not chunks or #chunks==0 then fail("Unable to prepare next chapter."); return end
    end
    local id=voice()
    if id==nil then fail("No installed local voice available."); return end
    pending=true; utterance=nil; deadline=now()+180
    -- SPEAK_TEXT_UPDATE is documented as synchronous; bind the returned event ID
    -- only during our call. Never adopt an unrelated addon's asynchronous event.
    local segment=chunks[cursor]
    segmentNow=segment; shownSegment=nil
    local ok=pcall(C_VoiceChat.SpeakText,id,segment.spoken,settings.ttsRate,settings.ttsVolume,false)
    pending=false
    if not ok then fail("Native speech request failed."); return end
    if active and not utterance then fail("Could not identify playback request. Continuous playback disabled for this request."); return end
    if active and not startedEvent then showStarted(segment) end
end
local function event(_,ev,a,b)
    if not active then return end
    if ev=="VOICE_CHAT_TTS_SPEAK_TEXT_UPDATE" and pending then
        if (a==0 or a==6) and type(b)=="number" then utterance=b
        else fail("Speech engine rejected request (status "..tostring(a)..").") end
    elseif ev=="VOICE_CHAT_TTS_PLAYBACK_STARTED" and utterance~=nil and a==utterance then
        showStarted(segmentNow)
    elseif ev=="VOICE_CHAT_TTS_PLAYBACK_FINISHED" and utterance~=nil and a==utterance then
        utterance=nil; cursor=cursor+1; ready=true; deadline=now()+180
        segmentNow,shownSegment=nil,nil; captionHide()
        if addon.onSpeechCaption then addon.onSpeechCaption(nil) end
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
    local list=speech.makeSegments(p,startVerse)
    if not list or #list==0 then tell("Cannot prepare this reading."); return end
    passage,chunks,cursor,nextChapter=p,list,1,following
    active=true; eventFrame:SetScript("OnUpdate",onUpdate); pump()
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
    elseif option=="rate" and tonumber(value) then settings.ttsRate=number(value,0,-5,5); tell("Rate "..settings.ttsRate)
    elseif option=="volume" and tonumber(value) then settings.ttsVolume=number(value,70,0,100); tell("Volume "..settings.ttsVolume)
    elseif option=="font" and tonumber(value) then settings.ttsCaptionFont=number(value,18,14,28); if shownSegment then captionShow(shownSegment) end; tell("Caption font "..settings.ttsCaptionFont)
    elseif option=="contrast" and (value=="on" or value=="off") then settings.ttsCaptionContrast=value=="on"; if shownSegment then captionShow(shownSegment) end; tell("Caption contrast "..value)
    elseif option=="captions" and (value=="on" or value=="off") then settings.ttsCaptions=value=="on"; if not settings.ttsCaptions then captionHide() elseif shownSegment then captionShow(shownSegment) end; tell("Captions "..value)
    elseif option=="continuous" and (value=="on" or value=="off") then settings.ttsContinuous=value=="on"; tell("Continuous "..value)
    else tell("Commands: /bible listen, /bible stop, /bible audio voice [number], /bible audio rate -5..5, /bible audio volume 0..100, /bible audio continuous on|off, /bible audio captions on|off, /bible audio font 14..28, /bible audio contrast on|off. Stop may interrupt other native TTS; use one narration addon at a time.") end
    return true
end
