-- Native local narration. No chat, network, microphone or global TTS settings.
local _, addon = ...
local speech = {}
addon.speech = speech
local settings, eventFrame, active, pending, utterance, chunks, cursor, nextChapter, passage, ready, deadline
local function tell(text) print("Salt & Light audio: "..text) end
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
-- Strip verse identifiers, not Scripture words. Skip deliberately empty records.
-- Bound chunks at word boundaries; refuse pathological overlong individual words.
function speech.makeChunks(p)
    local out, buffer={}, ""
    local function append(word)
        if #word>500 then return false end
        local joined=buffer=="" and word or buffer.." "..word
        if #joined>500 then out[#out+1]=buffer; buffer=word else buffer=joined end
        return true
    end
    for word in p.ref:gmatch("%S+") do if not append(word) then return nil end end
    if buffer~="" then buffer=buffer.."." end
    for row in (p.text.."\n"):gmatch("([^\n]*)\n") do
        local text=row:match("^%d+[%-%d]*[a-z]?%s+(.*)$")
        if text==nil then text=row end
        -- Escape XML-sensitive characters because native Windows TTS accepts XML markup.
        text=text:gsub("&","&amp;"):gsub("<","&lt;"):gsub(">","&gt;")
        for word in text:gmatch("%S+") do if not append(word) then return nil end end
    end
    if buffer~="" then out[#out+1]=buffer end
    return out
end
local function clear()
    active,pending,utterance,ready,deadline=false,false,nil,false,nil
    chunks,cursor,nextChapter,passage=nil,nil,nil,nil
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
        passage=p; chunks=speech.makeChunks(p); cursor=1
        if not chunks or #chunks==0 then fail("Unable to prepare next chapter."); return end
    end
    local id=voice()
    if id==nil then fail("No installed local voice available."); return end
    pending=true; utterance=nil; deadline=now()+180
    -- SPEAK_TEXT_UPDATE is documented as synchronous; bind the returned event ID
    -- only during our call. Never adopt an unrelated addon's asynchronous event.
    local ok=pcall(C_VoiceChat.SpeakText,id,chunks[cursor],settings.ttsRate,settings.ttsVolume,false)
    pending=false
    if not ok then fail("Native speech request failed."); return end
    if active and not utterance then fail("Could not identify playback request. Continuous playback disabled for this request."); return end
end
local function event(_,ev,a,b)
    if not active then return end
    if ev=="VOICE_CHAT_TTS_SPEAK_TEXT_UPDATE" and pending then
        if (a==0 or a==6) and type(b)=="number" then utterance=b
        else fail("Speech engine rejected request (status "..tostring(a)..").") end
    elseif ev=="VOICE_CHAT_TTS_PLAYBACK_FINISHED" and utterance~=nil and a==utterance then
        utterance=nil; cursor=cursor+1; ready=true; deadline=now()+180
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
    f:SetScript("OnEvent",event); eventFrame=f; return true
end
function speech.listen(p,following)
    if not settings or not p then tell("Open a Scripture passage first."); return end
    if not api() or not events() then tell("Native narration is unavailable on this client."); return end
    if voice()==nil then tell("No local TTS voice found. Install a Windows speech voice and restart WoW."); return end
    if active then speech.stop() end
    local list=speech.makeChunks(p)
    if not list or #list==0 then tell("Cannot prepare this reading."); return end
    passage,chunks,cursor,nextChapter=p,list,1,following
    active=true; eventFrame:SetScript("OnUpdate",onUpdate); pump()
end
function speech.command(cmd,p,following)
    if cmd=="listen" then speech.listen(p,following); return true end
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
    elseif option=="continuous" and (value=="on" or value=="off") then settings.ttsContinuous=value=="on"; tell("Continuous "..value)
    else tell("Commands: /bible listen, /bible stop, /bible audio voice [number], /bible audio rate -5..5, /bible audio volume 0..100, /bible audio continuous on|off. Stop may interrupt other native TTS; use one narration addon at a time.") end
    return true
end
