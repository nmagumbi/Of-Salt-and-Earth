-- Local journal model and independent editor; no chat or external access.
local _, addon = ...
local journal={}
addon.journal=journal
local db, frame, titleBox, refBox, editor, scroll, listLabel, stateLabel, rows, activeId, loading, page, searchBox, selectedRef
local archiveView, armedId, archiveButton, viewButton, measure, fontButton
local function trim(s) return (s:gsub("^%s+",""):gsub("%s+$","")) end
local function stamp() return type(time)=="function" and time() or 0 end
local function plain(s) return (s or ""):gsub("|","||") end
function journal.validate(saved)
    if saved.entries==nil then return saved.journalNextId==nil and saved.journalImported==nil end
    if type(saved.entries)~="table" or type(saved.journalNextId)~="number" or saved.journalNextId<1 or saved.journalNextId%1~=0 or saved.journalNextId>9007199254740990 or saved.journalImported~=true then return false end
    for id,e in pairs(saved.entries) do
        if type(id)~="string" or type(e)~="table" or e.id~=id or type(e.title)~="string" or type(e.text)~="string" or type(e.ref)~="string" or type(e.created)~="number" or type(e.modified)~="number" or (e.archived~=nil and type(e.archived)~="boolean") then return false end
    end
    return true
end
local function allocate(saved)
    local id
    repeat
        if saved.journalNextId>9007199254740990 then return nil end
        id="entry-"..string.format("%.0f",saved.journalNextId)
        saved.journalNextId=saved.journalNextId+1
    until saved.entries[id]==nil
    return id
end
function journal.add(saved,title,text,ref)
    if trim(title)=="" and trim(text)=="" then return nil end
    local id=allocate(saved); if not id then return nil end
    local t=stamp()
    saved.entries[id]={id=id,title=title,text=text,ref=ref or "",created=t,modified=t}
    return id
end
function journal.edit(saved,id,title,text,ref)
    local e=saved.entries[id]; if not e or e.archived or (trim(title)=="" and trim(text)=="") then return false end
    if e.title~=title or e.text~=text or e.ref~=ref then
        e.title,e.text,e.ref,e.modified=title,text,ref,stamp()
    end
    return true
end
function journal.archive(saved,id,archived)
    local e=saved.entries[id]; if not e then return false end
    e.archived=archived and true or nil; e.modified=stamp(); return true
end
function journal.initialize(saved,passages)
    if saved.entries then return true end
    saved.entries={}; saved.journalNextId=1
    local refs={}; for _,p in ipairs(passages) do refs[p.id]=p.ref end
    local legacyRefs={["matthew-5-13-16"]="Matthew 5:13-16",["psalm-23"]="Psalm 23",["john-13-34-35"]="John 13:34-35",["galatians-5-22-23"]="Galatians 5:22-23",["philippians-2-3-4"]="Philippians 2:3-4",["matthew-11-28-30"]="Matthew 11:28-30",["ephesians-6-10-18"]="Ephesians 6:10-18"}
    local keys={}; for id,text in pairs(saved.notes or {}) do if type(id)=="string" and type(text)=="string" and text~="" then keys[#keys+1]=id end end
    table.sort(keys)
    -- Import every original record verbatim, including previously merged chapter records.
    -- Do not guess whether differently keyed entries are duplicates.
    for _,id in ipairs(keys) do
        local ref=refs[id] or legacyRefs[id] or id
        local new=journal.add(saved,"Imported reflection",saved.notes[id],ref)
        saved.entries[new].legacyId=id
        saved.entries[new].created=0 -- original timestamp unknown
    end
    saved.journalImported=true
    return true
end
function journal.configure(saved)
    db=saved
    local n=tonumber(saved.settings and saved.settings.journalFont) or 16
    if n~=n then n=16 end
    saved.settings=saved.settings or {}; saved.settings.journalFont=math.max(12,math.min(24,math.floor(n)))
end
local function label(parent,template,text,x,y)
    local f=parent:CreateFontString(nil,"OVERLAY",template); f:SetPoint("TOPLEFT",x,y); f:SetText(text); return f
end
local function button(parent,text,w,x,y,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate"); b:SetSize(w,25); b:SetPoint("TOPLEFT",x,y); b:SetText(text); b:SetScript("OnClick",fn); return b
end
local function input(parent,w,x,y)
    local e=CreateFrame("EditBox",nil,parent,"InputBoxTemplate"); e:SetSize(w,25); e:SetPoint("TOPLEFT",x,y); e:SetAutoFocus(false); e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end); return e
end
local function resize()
    if not editor then return end
    local w=math.max(100,scroll:GetWidth()-8)
    editor:SetWidth(w)
    local font=db.settings.journalFont
    local text=editor:GetText() or ""
    local height
    if measure then
        measure:SetWidth(w); measure:SetText(plain(text.."\n "))
        height=measure:GetStringHeight()
    end
    if not height or height<=0 then
        local chars=math.max(10,math.floor(w/(font*.55))); local lines=0
        for line in (text.."\n"):gmatch("([^\n]*)\n") do lines=lines+math.max(1,math.ceil(#line/chars)) end
        height=lines*(font+4)
    end
    editor:SetHeight(math.max(scroll:GetHeight(),height+24))
end
local refresh
function journal.flush()
    if not db or not frame or loading then return true end
    local title,text,ref=titleBox:GetText() or "",editor:GetText() or "",refBox:GetText() or ""
    if activeId then
        if db.entries[activeId] and db.entries[activeId].archived then return true end
        if not journal.edit(db,activeId,title,text,ref) then stateLabel:SetText("Blank edit not saved • original retained"); return false end
    else activeId=journal.add(db,title,text,ref) end
    if activeId then stateLabel:SetText("Saved locally • "..activeId) else stateLabel:SetText("New entry • not yet saved") end
    return true
end
local function selectEntry(id,ref)
    if not journal.flush() then return end
    if id==nil then archiveView=false end
    armedId=nil; archiveButton:SetText(archiveView and "Restore" or "Archive")
    loading=true
    activeId=id
    local e=id and db.entries[id]
    titleBox:SetText(e and e.title or ""); editor:SetText(e and e.text or ""); refBox:SetText(e and e.ref or ref or "")
    for _,box in ipairs({titleBox,refBox,editor}) do if box.SetEnabled then box:SetEnabled(not (e and e.archived)) end end
    loading=false; titleBox:ClearFocus(); refBox:ClearFocus(); editor:ClearFocus(); scroll:SetVerticalScroll(0); resize()
    stateLabel:SetText(e and (e.archived and "Archived • restore to edit" or "Saved locally • "..id) or "New entry • write a title or reflection")
    refresh()
end
refresh=function()
    if not frame then return end
    local q=(searchBox:GetText() or ""):lower(); local list={}
    for id,e in pairs(db.entries) do
        if (e.archived==true)==(archiveView==true) and (q=="" or (e.title.." "..e.ref.." "..e.text):lower():find(q,1,true)) then list[#list+1]=e end
    end
    table.sort(list,function(a,b) if a.modified==b.modified then return (tonumber(a.id:match("^entry%-(%d+)$")) or 0)>(tonumber(b.id:match("^entry%-(%d+)$")) or 0) else return a.modified>b.modified end end)
    page=math.max(1,math.min(page or 1,math.max(1,math.ceil(#list/#rows))))
    for i,b in ipairs(rows) do
        local e=list[(page-1)*#rows+i]; b.entryId=e and e.id
        if e then
            local title=e.title~="" and e.title or "Untitled"
            -- Limit by font-string width rather than splitting UTF-8 bytes.
            b:SetText(plain(title)); b:Show(); if e.id==activeId then b:Disable() else b:Enable() end
        else b:Hide() end
    end
    listLabel:SetText(#list..(archiveView and " archived" or " entries").." • "..page.."/"..math.max(1,math.ceil(#list/#rows)))
    viewButton:SetText(archiveView and "Active" or "Archived")
    archiveButton:SetText(armedId==activeId and activeId and "Confirm" or (archiveView and "Restore" or "Archive"))
    if activeId then archiveButton:Enable() else archiveButton:Disable() end
end
local function build(parent)
    frame=CreateFrame("Frame","SaltAndLightJournalFrame",UIParent,"BackdropTemplate")
    frame:SetSize(430,580); frame:SetFrameStrata("DIALOG"); frame:SetClampedToScreen(true); frame:SetMovable(true); frame:EnableMouse(true)
    frame:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",edgeSize=24,insets={left=7,right=7,top=7,bottom=7}})
    frame:SetBackdropColor(.105,.078,.052,.98)
    if parent then frame:SetPoint("TOPLEFT",parent,"TOPRIGHT",8,0) else frame:SetPoint("CENTER",200,0) end
    local drag=CreateFrame("Frame",nil,frame); drag:SetPoint("TOPLEFT",12,-5); drag:SetPoint("TOPRIGHT",-40,-5); drag:SetHeight(34); drag:EnableMouse(true); drag:RegisterForDrag("LeftButton"); drag:SetScript("OnDragStart",function() frame:StartMoving() end); drag:SetScript("OnDragStop",function() frame:StopMovingOrSizing() end)
    label(drag,"GameFontNormalLarge","My Journal",8,-9)
    local close=CreateFrame("Button",nil,frame,"UIPanelCloseButton"); close:SetPoint("TOPRIGHT",-4,-4)
    if UISpecialFrames then table.insert(UISpecialFrames,"SaltAndLightJournalFrame") end
    button(frame,"New entry",108,20,-44,function() selectEntry(nil,selectedRef) end)
    button(frame,"Standalone",108,132,-44,function() selectEntry(nil,"") end)
    button(frame,"Save entry",108,244,-44,function() journal.flush(); refresh(); editor:ClearFocus() end)
    button(frame,"Revert",58,354,-44,function()
        local e=activeId and db.entries[activeId]; if not e then return end
        loading=true; titleBox:SetText(e.title); editor:SetText(e.text); refBox:SetText(e.ref); loading=false; resize(); stateLabel:SetText("Last saved version restored")
    end)
    label(frame,"GameFontNormalSmall","Title",20,-81); titleBox=input(frame,382,20,-95)
    label(frame,"GameFontNormalSmall","Linked Scripture (optional)",20,-129); refBox=input(frame,382,20,-143)
    label(frame,"GameFontNormalSmall","Reflection • private",20,-178)
    fontButton=button(frame,"Text "..db.settings.journalFont,82,320,-171,function()
        db.settings.journalFont=db.settings.journalFont>=24 and 12 or db.settings.journalFont+2
        local font=editor:GetFont(); if font then editor:SetFont(font,db.settings.journalFont,""); measure:SetFont(font,db.settings.journalFont,"") end
        fontButton:SetText("Text "..db.settings.journalFont); resize()
    end)
    scroll=CreateFrame("ScrollFrame",nil,frame,"UIPanelScrollFrameTemplate"); scroll:SetPoint("TOPLEFT",20,-194); scroll:SetPoint("BOTTOMRIGHT",-38,232)
    editor=CreateFrame("EditBox",nil,scroll); editor:SetMultiLine(true); editor:SetAutoFocus(false); editor:SetFontObject(ChatFontNormal); editor:SetSize(350,150); scroll:SetScrollChild(editor)
    measure=frame:CreateFontString(nil,"ARTWORK","GameFontHighlight"); measure:SetPoint("TOPLEFT",0,0); measure:SetWordWrap(true); measure:SetAlpha(0)
    local font=editor:GetFont(); if font then editor:SetFont(font,db.settings.journalFont,""); measure:SetFont(font,db.settings.journalFont,"") end
    editor:SetScript("OnTextChanged",resize); editor:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    editor:SetScript("OnCursorChanged",function(_,x,y,w,h) local off=scroll:GetVerticalScroll(); local top=-y; if top<off then scroll:SetVerticalScroll(math.max(0,top)) elseif top+h>off+scroll:GetHeight() then scroll:SetVerticalScroll(math.max(0,top+h-scroll:GetHeight())) end end)
    stateLabel=label(frame,"GameFontHighlightSmall","",20,-352)
    searchBox=input(frame,240,20,-375); searchBox:SetScript("OnEnterPressed",function(self) journal.flush(); page=1; refresh(); self:ClearFocus() end)
    button(frame,"Search",65,266,-375,function() journal.flush(); page=1; refresh() end)
    listLabel=label(frame,"GameFontHighlightSmall","",20,-405)
    rows={}
    for i=1,4 do local b=button(frame,"",300,20,-421-(i-1)*25,function(self) selectEntry(self.entryId) end); rows[i]=b end
    button(frame,"<",34,330,-421,function() journal.flush(); page=page-1; refresh() end)
    button(frame,">",34,367,-421,function() journal.flush(); page=page+1; refresh() end)
    viewButton=button(frame,"Archived",102,20,-532,function()
        if not journal.flush() then return end
        archiveView=not archiveView; activeId=nil; armedId=nil; loading=true; titleBox:SetText(""); editor:SetText(""); refBox:SetText(""); for _,box in ipairs({titleBox,refBox,editor}) do if box.SetEnabled then box:SetEnabled(not archiveView) end end; loading=false; page=1; refresh()
    end)
    archiveButton=button(frame,"Archive",104,128,-532,function()
        if not activeId then return end
        if armedId~=activeId then armedId=activeId; archiveButton:SetText("Confirm"); stateLabel:SetText(archiveView and "Confirm restore" or "Confirm archive • reversible"); return end
        if not archiveView then journal.flush() end
        journal.archive(db,activeId,not archiveView); activeId=nil; armedId=nil; loading=true; titleBox:SetText(""); editor:SetText(""); refBox:SetText(""); for _,box in ipairs({titleBox,refBox,editor}) do if box.SetEnabled then box:SetEnabled(not archiveView) end end; loading=false; stateLabel:SetText("Entry moved"); refresh()
    end)
    frame:SetScript("OnHide",function() armedId=nil; journal.flush(); titleBox:ClearFocus(); refBox:ClearFocus(); editor:ClearFocus(); searchBox:ClearFocus() end)
    page=1; frame:Hide()
end
function journal.open(p,parent)
    if not db then return end
    selectedRef=p and p.ref or ""
    if not frame then build(parent); selectEntry(nil,selectedRef) end
    frame:Show(); refresh()
end
