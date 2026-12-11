-- Synthetic native API events; not a real speech engine.
local scripts={}
local addon={}
local calls,stops= {},0
local serial=0
local function emit(ev,a,b) if scripts.OnEvent then scripts.OnEvent({},ev,a,b) end end
function CreateFrame() return {RegisterEvent=function() end, UnregisterAllEvents=function() end, SetScript=function(_,key,fn) scripts[key]=fn end} end
local clock=1
local delayed=false
function GetTime() return clock end
local function tick(dt) clock=clock+(dt or .4); if scripts.OnUpdate then scripts.OnUpdate() end end
C_VoiceChat={
 GetTtsVoices=function() return {{name="Test",voiceID=12}} end,
 SpeakText=function(id,text,rate,volume,overlap)
   assert(id==12 and overlap==false and #text<=500)
   serial=serial+1; calls[#calls+1]={text=text,rate=rate,volume=volume}
   if not delayed then emit("VOICE_CHAT_TTS_SPEAK_TEXT_UPDATE",0,serial) end
 end,
 StopSpeakingText=function() stops=stops+1 end,
}
assert(loadfile("SaltAndLight/Speech.lua"))("SaltAndLight",addon)
local speech=addon.speech
local p={id="synthetic-1",ref="Synthetic 1",text="1 "..string.rep("word ",150).."\n\n2 \n\n3 Last words."}
local nextp={id="synthetic-2",ref="Synthetic 2",text="1 More words."}
local cfg={ttsRate=999,ttsVolume=999,ttsContinuous=true}
speech.configure(cfg); assert(cfg.ttsRate==5 and cfg.ttsVolume==100)
local captions={}; addon.onSpeechCaption=function(p,segment) if p then captions[#captions+1]={ref=p.ref,verse=segment.verse,text=segment.text} end end
local chunks=speech.makeChunks(p); assert(#chunks>1)
local range=speech.makeSegments({ref="Synthetic 3",text="1–3 Words.\n\n4 Last."},2); assert(#range==2 and range[1].verse=="1–3")
local segments=speech.makeSegments(p,3); assert(#segments==1 and segments[1].verse=="3" and segments[1].text=="Last words.")
assert(not table.concat(chunks," "):find("2 ",1,true))
speech.listen(p,function(x) if x==p then return nextp end end)
assert(#calls==1 and #captions==0)
emit("VOICE_CHAT_TTS_PLAYBACK_STARTED",999); assert(#captions==0)
emit("VOICE_CHAT_TTS_PLAYBACK_STARTED",serial); assert(captions[1].verse=="1" and captions[1].text==calls[1].text)
emit("VOICE_CHAT_TTS_PLAYBACK_FINISHED",999); tick(); assert(#calls==1)
emit("VOICE_CHAT_TTS_PLAYBACK_FINISHED",serial); tick(); assert(#calls==2); emit("VOICE_CHAT_TTS_PLAYBACK_STARTED",serial)
while #calls<=#chunks do emit("VOICE_CHAT_TTS_PLAYBACK_FINISHED",serial); tick(); emit("VOICE_CHAT_TTS_PLAYBACK_STARTED",serial) end
assert(calls[#calls].text:find("More words.",1,true))
assert(captions[#captions].ref=="Synthetic 2" and cfg.ttsResume.id=="synthetic-2")
speech.stop(); assert(stops==1 and scripts.OnUpdate==nil)
emit("VOICE_CHAT_TTS_PLAYBACK_FINISHED",serial); assert(#calls==#chunks+1)
local group=speech.makeReadingSegments({id="short",ref="Short 1",text="1 First sentence.\n\n2 Next sentence.\n\n3 \n\n4 Last sentence."})
assert(#group==1 and group[1].verse=="1" and group[1].lastVerse=="4" and group[1].text=="First sentence. Next sentence. Last sentence.")
local before=#calls; delayed=true
speech.listen(p); assert(#calls==before+1 and speech.isActive())
tick(.5); assert(#calls==before+1)
emit("VOICE_CHAT_TTS_SPEAK_TEXT_UPDATE",6,serial); emit("VOICE_CHAT_TTS_PLAYBACK_STARTED",serial)
emit("VOICE_CHAT_TTS_PLAYBACK_FINISHED",serial); tick(.1); assert(#calls==before+1)
tick(.3); assert(#calls==before+2)
emit("VOICE_CHAT_TTS_SPEAK_TEXT_UPDATE",8,serial); tick(.2); assert(#calls==before+2)
tick(.5); assert(#calls==before+3)
emit("VOICE_CHAT_TTS_SPEAK_TEXT_UPDATE",6,serial); emit("VOICE_CHAT_TTS_PLAYBACK_STARTED",serial)
speech.stop(); assert(not speech.isActive())
-- Reordered STARTED/FINISHED are correlated only after the matching acknowledgement.
before=#calls
speech.listen(p)
emit("VOICE_CHAT_TTS_PLAYBACK_STARTED",serial)
emit("VOICE_CHAT_TTS_PLAYBACK_FINISHED",serial)
emit("VOICE_CHAT_TTS_SPEAK_TEXT_UPDATE",6,serial)
tick(.4); assert(#calls==before+2)
speech.stop()
-- A lost completion never silently skips Scripture.
before=#calls
speech.listen(p)
emit("VOICE_CHAT_TTS_SPEAK_TEXT_UPDATE",6,serial)
emit("VOICE_CHAT_TTS_PLAYBACK_STARTED",serial)
tick(181); assert(not speech.isActive() and #calls==before+1)
assert(cfg.ttsResume.id==p.id and cfg.ttsResume.verse=="1")
-- No acknowledgement: exit instead of blindly queuing another utterance.
before=#calls
speech.listen(p); tick(6)
assert(not speech.isActive() and #calls==before+1)
local stopped=#calls; delayed=false
C_VoiceChat.GetTtsVoices=function() return {} end
speech.listen(p); assert(#calls==stopped)
C_VoiceChat=nil; speech.listen(p); speech.stop()
print("Narration chunk, event ownership, sequence, stop and unavailable-API checks passed")
