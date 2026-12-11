-- Exercise actual reader and journal construction and interaction with a minimal UI stub.
-- This checks wiring and persistence paths, not game rendering or real API availability.
local objects={}
local methods={}
local function new(kind,name,parent)
    local f=setmetatable({kind=kind,parent=parent,text="",scripts={},shown=true,w=560,h=420},{__index=methods})
    objects[#objects+1]=f; if name then _G[name]=f end
    return f
end
function CreateFrame(kind,name,parent) return new(kind,name,parent) end
function methods:CreateFontString() return new("FontString",nil,self) end
function methods:CreateTexture() return new("Texture",nil,self) end
function methods:SetSize(w,h) self.w,self.h=w,h end
function methods:SetWidth(w) self.w=w end
function methods:SetHeight(h) self.h=h end
function methods:GetWidth() return self.w end
function methods:GetHeight() return self.h end
function methods:GetFrameLevel() return 1 end
function methods:GetFont() return "synthetic",16,"" end
function methods:GetStringHeight() return 40 end
function methods:SetText(s)
    self.text=s
    if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end
end
function methods:GetText() return self.text end
function methods:SetScript(k,fn) self.scripts[k]=fn end
function methods:GetScript(k) return self.scripts[k] end
function methods:Show() self.shown=true end
function methods:Hide()
    local was=self.shown; self.shown=false
    if was and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function methods:IsShown() return self.shown end
function methods:SetVerticalScroll(n) self.offset=n end
function methods:GetVerticalScroll() return self.offset or 0 end
function methods:SetScrollChild(child) self.child=child end
function methods:SetEnabled(v) self.disabled=not v end
function methods:Disable() self.disabled=true end
function methods:Enable() self.disabled=false end
for _,key in ipairs({
    "SetPoint","ClearAllPoints","SetFrameStrata","SetClampedToScreen","SetMovable","EnableMouse",
    "SetBackdrop","SetBackdropColor","RegisterForDrag","SetFontString","SetNormalFontObject",
    "SetHighlightFontObject","SetDisabledFontObject","SetAutoFocus","SetFrameLevel","SetNumeric",
    "SetMaxLetters","SetJustifyH","SetJustifyV","SetTextColor","SetSpacing","SetWordWrap","SetFont",
    "SetFontObject","SetMultiLine","SetAlpha","SetColorTexture","SetFocus","ClearFocus",
    "RegisterEvent","UnregisterEvent"
}) do methods[key]=function() end end
UIParent=new("Frame")
UISpecialFrames={}
SlashCmdList={}
local clock=0
function GetTime() return clock end
function time() return math.floor(clock) end
local addon={translation="WEBP",fullBible=true,passages={
    {id="j1",ref="John 1",text="1 First words.\n\n2 Next words."},
    {id="j2",ref="John 2",text="1 Second chapter."},
    {id="p1",ref="Psalms 23",text="1 Psalm.\n\n2 \n\n3 Other words."},
}}
SaltAndLightDB={bookmarks={j1=true},notes={j1="old reflection"}}
assert(loadfile("SaltAndLight/Journal.lua"))("SaltAndLight",addon)
assert(loadfile("SaltAndLight/Core.lua"))("SaltAndLight",addon)
local function click(text,parent)
    for _,f in ipairs(objects) do
        if f.kind=="Button" and f.text==text and f.shown and not f.disabled and (not parent or f.parent==parent) and f.scripts.OnClick then f.scripts.OnClick(f); return f end
    end
    error("Missing button "..text)
end
SlashCmdList.SALTANDLIGHT("John 2")
assert(SaltAndLightFrame:IsShown() and SaltAndLightDB.last=="j2")
click("Next"); assert(SaltAndLightDB.last=="p1")
SlashCmdList.SALTANDLIGHT("journal")
assert(SaltAndLightJournalFrame:IsShown())
local journal=SaltAndLightJournalFrame
local editboxes={}
for _,f in ipairs(objects) do
    if f.kind=="EditBox" and (f.parent==journal or (f.parent and f.parent.parent==journal)) then editboxes[#editboxes+1]=f end
end
local title,ref,body=editboxes[1],editboxes[2],editboxes[3]
assert(title and ref and body)
title:SetText("First"); body:SetText("Reflection one"); clock=2; journal.scripts.OnUpdate(journal)
click("+ New",journal)
title:SetText("Second"); ref:SetText("John 2"); body:SetText("Reflection two"); clock=4; journal.scripts.OnUpdate(journal)
local n=0; local entries={}
for _,e in pairs(SaltAndLightDB.entries) do n=n+1; entries[e.title]=e end
assert(n==3 and entries.First.text=="Reflection one" and entries.Second.text=="Reflection two")
assert(entries.First.ref=="" and entries.Second.ref=="John 2")
assert(SaltAndLightDB.notes.j1=="old reflection" and SaltAndLightDB.bookmarks.j1)
title:SetText(""); body:SetText(""); click("+ New",journal)
assert(entries.Second.text=="Reflection two")
journal:Hide()
print("Reader construction, navigation, journal autosave, multiple entries and preservation passed")

-- Daily and random verse actions use exact source records and preserve the full reader.
function date(fmt) if fmt=="%Y-%m-%d" then return "2026-12-11" elseif fmt=="%Y" then return "2026" elseif fmt=="%j" then return "345" end end
local daily=assert(addon.verseSelection.daily(1))
assert(daily.passage.id=="p1" and daily.text=="Psalm." and daily.verse=="1")
for i=1,60 do
    local v=assert(addon.verseSelection.random())
    assert(v.text:match("%S") and v.passage.text:find(v.verse.." "..v.text,1,true))
end
SlashCmdList.SALTANDLIGHT("daily"); assert(SaltAndLightDB.last=="p1")
SlashCmdList.SALTANDLIGHT("random"); assert(SaltAndLightFrame:IsShown())
-- A continuous speech chapter follows only while the reader is following that session.
SlashCmdList.SALTANDLIGHT("John 1")
addon.onSpeechCaption(addon.passages[1],{verse="1",lastVerse="2"})
addon.onSpeechCaption(addon.passages[2],{verse="1"})
assert(SaltAndLightDB.last=="j2")
SlashCmdList.SALTANDLIGHT("John 1")
addon.onSpeechCaption(addon.passages[3],{verse="1"})
assert(SaltAndLightDB.last=="j1")
addon.onSpeechCaption(nil)
SaltAndLightDB.settings.followAudio=false
addon.onSpeechCaption(addon.passages[1],{verse="1"})
addon.onSpeechCaption(addon.passages[2],{verse="1"})
assert(SaltAndLightDB.last=="j1")
addon.onSpeechCaption(nil)
-- Daily verse login is local, once per day, including repeated PLAYER_LOGIN on reload.
local loader
for _,obj in ipairs(objects) do if obj.scripts.OnEvent then loader=obj; break end end
assert(loader)
local originalPrint=print; local logs={}
print=function(msg) logs[#logs+1]=msg end
loader.scripts.OnEvent(loader,"PLAYER_LOGIN")
assert(#logs==1 and logs[1]:find("Psalm.",1,true))
loader.scripts.OnEvent(loader,"PLAYER_LOGIN")
assert(#logs==1)
SaltAndLightDB.settings.dailySeen=nil; SaltAndLightDB.settings.dailyVerse=false
loader.scripts.OnEvent(loader,"PLAYER_LOGIN")
assert(#logs==1)
print=originalPrint
print("Daily, random, login suppression and audio chapter follow tests passed")
