-- Synthetic native API events; not a real speech engine.
local scripts={}
local addon={}
local calls,stops= {},0
local serial=0
local function emit(ev,a,b) if scripts.OnEvent then scripts.OnEvent({},ev,a,b) end end
function CreateFrame() return {RegisterEvent=function() end, UnregisterAllEvents=function() end, SetScript=function(_,key,fn) scripts[key]=fn end} end
function GetTime() return 1 end
C_VoiceChat={
 GetTtsVoices=function() return {{name="Test",voiceID=12}} end,
 SpeakText=function(id,text,rate,volume,overlap)
   assert(id==12 and overlap==false and #text<=500)
   serial=serial+1; calls[#calls+1]={text=text,rate=rate,volume=volume}
   emit("VOICE_CHAT_TTS_SPEAK_TEXT_UPDATE",0,serial)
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
emit("VOICE_CHAT_TTS_PLAYBACK_FINISHED",999); scripts.OnUpdate(); assert(#calls==1)
emit("VOICE_CHAT_TTS_PLAYBACK_FINISHED",serial); scripts.OnUpdate(); assert(#calls==2); emit("VOICE_CHAT_TTS_PLAYBACK_STARTED",serial)
while #calls<=#chunks do emit("VOICE_CHAT_TTS_PLAYBACK_FINISHED",serial); scripts.OnUpdate(); emit("VOICE_CHAT_TTS_PLAYBACK_STARTED",serial) end
assert(calls[#calls].text:find("More words.",1,true))
assert(captions[#captions].ref=="Synthetic 2" and cfg.ttsResume.id=="synthetic-2")
speech.stop(); assert(stops==1 and scripts.OnUpdate==nil)
emit("VOICE_CHAT_TTS_PLAYBACK_FINISHED",serial); assert(#calls==#chunks+1)
C_VoiceChat.GetTtsVoices=function() return {} end
speech.listen(p); assert(#calls==#chunks+1)
C_VoiceChat=nil; speech.listen(p); speech.stop()
print("Narration chunk, event ownership, sequence, stop and unavailable-API checks passed")
