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
    {id="p1",ref="Psalms 1",text="1 Psalm."},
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
