-- Local journal model and independent editor; no chat or external access.
local _, addon = ...
local journal={}
addon.journal=journal
local db, frame, titleBox, refBox, editor, scroll, listLabel, stateLabel, rows, activeId, loading, page, searchBox, selectedRef
local archiveView, armedId, archiveButton, viewButton, measure, fontButton
local dirty, saveAt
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
    dirty=false; saveAt=nil
    local title,text,ref=titleBox:GetText() or "",editor:GetText() or "",refBox:GetText() or ""
    if activeId then
        if db.entries[activeId] and db.entries[activeId].archived then return true end
        if not journal.edit(db,activeId,title,text,ref) then stateLabel:SetText("Empty edit discarded; original kept"); return true end
    else activeId=journal.add(db,title,text,ref) end
    if activeId then stateLabel:SetText("Saved") else stateLabel:SetText("New reflection") end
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
    stateLabel:SetText(e and (e.archived and "Archived" or "Saved") or "New reflection")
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
local function changed()
    if loading then return end
    dirty=true; saveAt=(type(GetTime)=="function" and GetTime() or 0)+.8
    if stateLabel then stateLabel:SetText("Writing…") end
end
local function build(parent)
    frame=CreateFrame("Frame","SaltAndLightJournalFrame",UIParent,"BackdropTemplate")
    frame:SetSize(570,480); frame:SetFrameStrata("DIALOG"); frame:SetClampedToScreen(true); frame:SetMovable(true); frame:EnableMouse(true)
    frame:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",edgeSize=20,insets={left=5,right=5,top=5,bottom=5}})
    frame:SetBackdropColor(.10,.09,.075,.98)
    if parent then frame:SetPoint("TOPLEFT",parent,"TOPRIGHT",8,0) else frame:SetPoint("CENTER") end
    local drag=CreateFrame("Frame",nil,frame); drag:SetPoint("TOPLEFT",12,-5); drag:SetPoint("TOPRIGHT",-40,-5); drag:SetHeight(34); drag:EnableMouse(true); drag:RegisterForDrag("LeftButton"); drag:SetScript("OnDragStart",function() frame:StartMoving() end); drag:SetScript("OnDragStop",function() frame:StopMovingOrSizing() end)
    label(drag,"GameFontNormalLarge","Journal",8,-9)
    local close=CreateFrame("Button",nil,frame,"UIPanelCloseButton"); close:SetPoint("TOPRIGHT",-4,-4)
    if UISpecialFrames then table.insert(UISpecialFrames,"SaltAndLightJournalFrame") end
    button(frame,"+ New",130,18,-43,function()
        searchBox:SetText(""); page=1; selectEntry(nil,""); titleBox:SetFocus()
    end)
    listLabel=label(frame,"GameFontHighlightSmall","",19,-81)
    rows={}
    for i=1,10 do
        local b=CreateFrame("Button",nil,frame); b:SetSize(145,27); b:SetPoint("TOPLEFT",16,-102-(i-1)*27)
        local t=b:CreateFontString(nil,"ARTWORK","GameFontNormal"); t:SetPoint("LEFT",5,0); t:SetWidth(132); t:SetJustifyH("LEFT")
        b:SetFontString(t); b:SetNormalFontObject(GameFontNormal); b:SetHighlightFontObject(GameFontHighlight); b:SetDisabledFontObject(GameFontDisable)
        b:SetScript("OnClick",function(self) selectEntry(self.entryId) end); rows[i]=b
    end
    button(frame,"<",32,18,-380,function() journal.flush(); page=page-1; refresh() end)
    button(frame,">",32,54,-380,function() journal.flush(); page=page+1; refresh() end)
    viewButton=button(frame,"Archived",90,18,-420,function()
        if not journal.flush() then return end
        archiveView=not archiveView; activeId=nil; armedId=nil; loading=true
        titleBox:SetText(""); editor:SetText(""); refBox:SetText("")
        for _,box in ipairs({titleBox,refBox,editor}) do if box.SetEnabled then box:SetEnabled(not archiveView) end end
        loading=false; dirty=false; stateLabel:SetText(archiveView and "Archived entries" or "New reflection"); page=1; refresh()
    end)
    local separator=frame:CreateTexture(nil,"ARTWORK"); separator:SetColorTexture(.6,.54,.42,.22); separator:SetPoint("TOPLEFT",174,-42); separator:SetPoint("BOTTOMLEFT",174,30); separator:SetWidth(1)
    label(frame,"GameFontNormalSmall","Title",195,-46); titleBox=input(frame,348,195,-61)
    label(frame,"GameFontNormalSmall","Scripture reference (optional)",195,-95); refBox=input(frame,348,195,-110)
    button(frame,"Use current passage",152,195,-140,function() if selectedRef~="" then refBox:SetText(selectedRef) end end)
    scroll=CreateFrame("ScrollFrame",nil,frame,"UIPanelScrollFrameTemplate"); scroll:SetPoint("TOPLEFT",195,-181); scroll:SetPoint("BOTTOMRIGHT",-38,67)
    editor=CreateFrame("EditBox",nil,scroll); editor:SetMultiLine(true); editor:SetAutoFocus(false); editor:SetFontObject(ChatFontNormal); editor:SetSize(320,150); scroll:SetScrollChild(editor)
    measure=frame:CreateFontString(nil,"ARTWORK","GameFontHighlight"); measure:SetPoint("TOPLEFT",0,0); measure:SetWordWrap(true); measure:SetAlpha(0)
    local font=editor:GetFont(); if font then editor:SetFont(font,db.settings.journalFont,""); measure:SetFont(font,db.settings.journalFont,"") end
    editor:SetScript("OnTextChanged",function() resize(); changed() end); editor:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    titleBox:SetScript("OnTextChanged",changed); refBox:SetScript("OnTextChanged",changed)
    editor:SetScript("OnCursorChanged",function(_,x,y,w,h) local off=scroll:GetVerticalScroll(); local top=-y; if top<off then scroll:SetVerticalScroll(math.max(0,top)) elseif top+h>off+scroll:GetHeight() then scroll:SetVerticalScroll(math.max(0,top+h-scroll:GetHeight())) end end)
    stateLabel=label(frame,"GameFontHighlightSmall","",195,-430)
    -- Search remains available without occupying the writing surface.
    searchBox=input(frame,120,18,-452); searchBox:Hide()
    archiveButton=button(frame,"Archive",86,460,-422,function()
        if not activeId then return end
        if armedId~=activeId then armedId=activeId; archiveButton:SetText("Confirm"); stateLabel:SetText(archiveView and "Confirm restore" or "Confirm archive"); return end
        journal.flush(); journal.archive(db,activeId,not archiveView)
        activeId=nil; armedId=nil; loading=true
        titleBox:SetText(""); editor:SetText(""); refBox:SetText("")
        for _,box in ipairs({titleBox,refBox,editor}) do if box.SetEnabled then box:SetEnabled(not archiveView) end end
        loading=false; dirty=false; stateLabel:SetText("Entry moved"); refresh()
    end)
    frame:SetScript("OnUpdate",function()
        if dirty and saveAt and type(GetTime)=="function" and GetTime()>=saveAt then journal.flush(); refresh() end
    end)
    frame:SetScript("OnHide",function() armedId=nil; journal.flush(); titleBox:ClearFocus(); refBox:ClearFocus(); editor:ClearFocus(); searchBox:ClearFocus() end)
    page=1; frame:Hide()
end
function journal.open(p,parent)
    if not db then return end
    selectedRef=p and p.ref or ""
    if not frame then build(parent); selectEntry(nil,"") end
    frame:Show(); refresh()
end
