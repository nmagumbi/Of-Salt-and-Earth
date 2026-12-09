local name, addon = ...
local passages = addon.passages
local db, frame, current, position, mode, searchBox, heading, body, scroll, page, note, noteScroll, prompt, status, mark
local bookButton, chapterButton, testamentButton, verseBox, mini, content, settings, fontButton, opacityButton
local matches, books, bookIndex, chapters, chapterIndex = {}, {}, 0, {}, 0
local testament, loadingNote = 0, false
local translation = addon.translation or "KJV"
local full = addon.fullBible == true
local iconPath = "Interface\\AddOns\\SaltAndLight\\Icon"
local order = {"Genesis","Exodus","Leviticus","Numbers","Deuteronomy","Joshua","Judges","Ruth","1 Samuel","2 Samuel","1 Kings","2 Kings","1 Chronicles","2 Chronicles","Ezra","Nehemiah","Esther","Job","Psalms","Proverbs","Ecclesiastes","Song of Solomon","Isaiah","Jeremiah","Lamentations","Ezekiel","Daniel","Hosea","Joel","Amos","Obadiah","Jonah","Micah","Nahum","Habakkuk","Zephaniah","Haggai","Zechariah","Malachi","Matthew","Mark","Luke","John","Acts","Romans","1 Corinthians","2 Corinthians","Galatians","Ephesians","Philippians","Colossians","1 Thessalonians","2 Thessalonians","1 Timothy","2 Timothy","Titus","Philemon","Hebrews","James","1 Peter","2 Peter","1 John","2 John","3 John","Jude","Revelation"}
local rank = {}; for i,b in ipairs(order) do rank[b]=i end
local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
local function clamp(v,lo,hi) return math.max(lo, math.min(hi,v)) end
local function plain(s) return (s or ""):gsub("|","||") end
local SCHEMA_VERSION, warnedSchema = 2, false
local rejectionReason, recoveryArmed
local function rejectSchema(reason)
    rejectionReason=reason
    if not warnedSchema then print("Of Salt and Earth: saved data not loaded ("..reason.."). Back up WTF. /bible recover explains a non-destructive recovery option."); warnedSchema=true end
    return false
end
local function init()
    local saved = SaltAndLightDB
    if saved == nil then saved = {} end
    if type(saved) ~= "table" then return rejectSchema("invalid database") end
    local version = saved.schemaVersion
    if version == nil then version = 0 end
    if version ~= 0 and version ~= 1 and version ~= SCHEMA_VERSION then return rejectSchema("unsupported schema") end
    for _,key in ipairs({"notes","bookmarks","settings"}) do
        if saved[key] ~= nil and type(saved[key]) ~= "table" then return rejectSchema("invalid "..key) end
    end
    for _,value in pairs(saved.notes or {}) do if type(value) ~= "string" then return rejectSchema("invalid note") end end
    if not addon.journal.validate(saved) or (version==SCHEMA_VERSION and not saved.entries) then return rejectSchema("invalid journal schema") end
    SaltAndLightDB = saved
    db = saved
    if type(db.notes) ~= "table" then db.notes = {} end
    if type(db.bookmarks) ~= "table" then db.bookmarks = {} end
    if type(db.last) ~= "string" then db.last = passages[1].id end
    if type(db.settings) ~= "table" then db.settings = {} end
    settings = db.settings
    if addon.speech then addon.speech.configure(settings) end
    settings.font = clamp(tonumber(settings.font) or 16,12,24)
    settings.opacity = clamp(tonumber(settings.opacity) or 1,.65,1)
    settings.width = clamp(tonumber(settings.width) or 800,720,1200)
    settings.height = clamp(tonumber(settings.height) or 600,540,900)
    if type(settings.minimapAngle) ~= "number" then settings.minimapAngle=210 end
    if full and not db.webpMigrated then
        local migration={ ["matthew-5-13-16"]="webp-mat-5",["psalm-23"]="webp-psa-23",["john-13-34-35"]="webp-jhn-13",["galatians-5-22-23"]="webp-gal-5",["philippians-2-3-4"]="webp-php-2",["matthew-11-28-30"]="webp-mat-11",["ephesians-6-10-18"]="webp-eph-6" }
        for old,new in pairs(migration) do
            if db.bookmarks[old] then db.bookmarks[new]=true end
            if type(db.notes[old])=="string" and db.notes[old]~="" then local prior=db.notes[new]; db.notes[new]=(prior and prior.."\n\n" or "").."[Imported alpha passage: "..old.."]\n"..db.notes[old] end
            if db.last==old then db.last=new end
        end
        db.webpMigrated=true
    end
    for _,p in ipairs(passages) do
        local b,c=p.ref:match("^(.-)%s+(%d+)")
        p.book=b=="Psalm" and "Psalms" or b; p.chapter=tonumber(c) or 1
    end
    addon.journal.initialize(db,passages); addon.journal.configure(db)
    db.schemaVersion=SCHEMA_VERSION
    rejectionReason=nil
    return true
end
local function recover(confirm)
    if db or not rejectionReason then print("Of Salt and Earth: recovery is only available after saved data is rejected."); return end
    if SaltAndLightRecoveryDB ~= nil then print("Of Salt and Earth: a recovery archive already exists. No data changed. Back up WTF, exit WoW, and safely export the previous archive before manually moving it out of the local recovery variable. Use a compatible version to recover it."); return end
    if not confirm then recoveryArmed=true; print("Of Salt and Earth: recovery archives the entire rejected database locally and starts an empty journal. Back up WTF first. Type /bible recover confirm to proceed."); return end
    if not recoveryArmed then print("Of Salt and Earth: first type /bible recover to read the instructions."); return end
    SaltAndLightRecoveryDB={original=SaltAndLightDB,reason=rejectionReason}
    SaltAndLightDB=nil; recoveryArmed=false; warnedSchema=false
    if init() then print("Of Salt and Earth: recovery archive preserved locally. Use /reload to persist both databases; /bible to open the new journal.") end
end
local function saveNote() addon.journal.flush() end
local function label(parent, template, text, x, y)
    local f=parent:CreateFontString(nil,"OVERLAY",template); f:SetPoint("TOPLEFT",x,y); f:SetText(text); return f
end
local function button(parent,text,w,x,y,click)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate"); b:SetSize(w,25); b:SetPoint("TOPLEFT",x,y); b:SetText(text); b:SetScript("OnClick",click); return b
end
local function input(parent,w,x,y)
    local e=CreateFrame("EditBox",nil,parent,"InputBoxTemplate"); e:SetSize(w,25); e:SetPoint("TOPLEFT",x,y); e:SetAutoFocus(false)
    e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end); return e
end
local function verseRecord(line)
    local n,t=line:match("^(%d+[%-%d]*[a-z]?)%s+(.*)$")
    if not n then n,t=line:match("^(%d+–%d+[a-z]?)%s+(.*)$") end
    return n,t
end
local function verseContains(n,verse)
    if not n or not verse then return false end
    local first=tonumber(n:match("^%d+"))
    local last=tonumber(n:match("%-(%d+)") or n:match("–(%d+)")) or first
    return first and last and verse>=first and verse<=last
end
local speakingPassage,speakingVerse
local function renderText(p, verse)
    if p==speakingPassage then verse=speakingVerse or verse end
    local result={}
    for line in (p.text.."\n"):gmatch("([^\n]*)\n") do
        local n,t=verseRecord(line)
        if n then
            local color=verseContains(n,verse) and "|cffffff80" or "|cffffcf68"
            result[#result+1]=color..n.."|r  "..plain(t)
        elseif line~="" then result[#result+1]=plain(line) end
    end
    return table.concat(result,"\n\n")
end
local function resizePage()
    if not body or not scroll then return end
    page:SetWidth(math.max(100,scroll:GetWidth())); body:SetWidth(math.max(90,scroll:GetWidth()-8))
    page:SetHeight(math.max(40,body:GetStringHeight()+16)); scroll:SetVerticalScroll(clamp(scroll:GetVerticalScroll(),0,math.max(0,page:GetHeight()-scroll:GetHeight())))

end
addon.onSpeechCaption=function(p,segment)
    speakingPassage=p; speakingVerse=segment and tonumber(segment.verse:match("^%d+")) or nil
    if frame and frame:IsShown() and current and body then body:SetText(renderText(current,verseBox and tonumber(verseBox:GetText()))); resizePage() end
end
local function updateAppearance()
    frame:SetBackdropColor(.12,.085,.055,settings.opacity)
    local f=body:GetFont(); if f then body:SetFont(f,settings.font,"") end
    fontButton:SetText("Text "..settings.font); opacityButton:SetText("Opacity "..math.floor(settings.opacity*100+.5).."%")
    resizePage()
end
local function syncSelectors()
    testamentButton:SetText(testament==0 and "All" or testament==1 and "Old" or "New")
    bookButton:SetText(books[bookIndex] or "All books"); chapterButton:SetText(chapters[chapterIndex] and ("Ch. "..chapters[chapterIndex]) or "All ch.")
end
local function buildBooks()
    books={}; local seen={}
    for _,p in ipairs(passages) do
        local r=rank[p.book] or 99
        if p.book and not seen[p.book] and (testament==0 or testament==1 and r<=39 or testament==2 and r>39) then seen[p.book]=true; books[#books+1]=p.book end
    end
    table.sort(books,function(a,b) return (rank[a] or 99)<(rank[b] or 99) end)
    bookIndex=0; chapters={}; chapterIndex=0
end
local function buildChapters()
    chapters={}; local seen={}
    for _,p in ipairs(passages) do if p.book==books[bookIndex] and not seen[p.chapter] then seen[p.chapter]=true; chapters[#chapters+1]=p.chapter end end
    table.sort(chapters); chapterIndex=0
end
local function render(index,verse)
    saveNote(); position=index or 1; current=matches[position]; loadingNote=true
    if verseBox then verseBox:SetText(verse and tostring(verse) or "") end
    if not current then
        heading:SetText("No matching readings"); body:SetText("Try a different search or selector."); prompt:SetText(""); mark:Disable(); status:SetText("0 results")
    else
        db.last=current.id; heading:SetText(plain(current.ref).."  |cffd0ad72("..translation..")|r  "..plain(current.title or "")); body:SetText(renderText(current,verse)); prompt:SetText(plain(current.prompt or "What does this passage teach, and how can I respond in faith?")); mark:Enable(); mark:SetText(db.bookmarks[current.id] and "Unbookmark" or "Bookmark"); status:SetText(position.." / "..#matches.." readings")
    end
    loadingNote=false; scroll:SetVerticalScroll(0); resizePage()
    if verse and current then
        -- Scroll approximately to the verse while keeping the actual verse number highlighted.
        local n,total=0,0; local found=false
        for line in (current.text.."\n"):gmatch("([^\n]*)\n") do local v=verseRecord(line); if v then total=total+1; if not found then if verseContains(v,verse) then found=true else n=n+1 end end end end
        if found and total>1 then scroll:SetVerticalScroll(clamp(n/total*page:GetHeight(),0,math.max(0,page:GetHeight()-scroll:GetHeight()))) end
    end
end
local function rebuild(preferred,verse)
    saveNote(); local q=trim(searchBox:GetText() or ""):lower(); matches={}; local chosen=1
    for _,p in ipairs(passages) do
        local r=rank[p.book] or 99; local valid=(testament==0 or testament==1 and r<=39 or testament==2 and r>39) and (bookIndex==0 or p.book==books[bookIndex]) and (chapterIndex==0 or p.chapter==chapters[chapterIndex])
        if mode=="Bookmarks" then valid=valid and db.bookmarks[p.id] elseif mode=="Study" and full then valid=valid and addon.studyIDs and addon.studyIDs[p.id] end
        if valid and (q=="" or (p.ref.." "..(p.title or "").." "..p.text):lower():find(q,1,true)) then matches[#matches+1]=p; if p.id==preferred then chosen=#matches end end
    end
    render(chosen,verse)
end
local tabs={}
local function setMode(m,preferred)
    saveNote(); mode=m; testament=0; buildBooks(); syncSelectors(); searchBox:SetText(""); verseBox:SetText("")
    for k,b in pairs(tabs) do if k==m then b:Disable() else b:Enable() end end
    rebuild(preferred)
end
local function find()
    local q=trim(searchBox:GetText() or ""); local b,c,v=q:match("^(.-)%s+(%d+):(%d+)$"); if not b then b,c=q:match("^(.-)%s+(%d+)$") end
    if b then
        testament=0; buildBooks(); for i,x in ipairs(books) do if x:lower()==b:lower() or (x=="Psalms" and b:lower()=="psalm") then bookIndex=i; break end end
        if bookIndex>0 then buildChapters(); for i,x in ipairs(chapters) do if x==tonumber(c) then chapterIndex=i; break end end end
        if bookIndex>0 and chapterIndex>0 then searchBox:SetText(""); verseBox:SetText(v or ""); syncSelectors(); rebuild(nil,tonumber(v)); return end
    end
    syncSelectors(); rebuild()
end
local function followingPassage(p)
    -- Independent of the reader's search results and tabs.
    for i,entry in ipairs(passages) do if entry==p then return passages[i+1] end end
end
local picker
local function choose(title,items,selected,callback)
    if not picker then
        picker=CreateFrame("Frame",nil,UIParent,"BackdropTemplate")
        picker:SetSize(290,380); picker:SetFrameStrata("FULLSCREEN_DIALOG"); picker:SetClampedToScreen(true)
        picker:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",edgeSize=24,insets={left=6,right=6,top=6,bottom=6}})
        picker:SetBackdropColor(.10,.075,.045,1)
        picker.title=label(picker,"GameFontNormalLarge","",18,-16)
        local close=CreateFrame("Button",nil,picker,"UIPanelCloseButton"); close:SetPoint("TOPRIGHT",-4,-4)
        picker.rows={}
        for i=1,10 do picker.rows[i]=button(picker,"",250,20,-44-(i-1)*27,function(self) local n=self.choice; if n then local cb=picker.callback; picker:Hide(); cb(n) end end) end
        local function draw()
            local pages=math.max(1,math.ceil(#picker.items/10)); picker.page=clamp(picker.page,1,pages)
            for i,b in ipairs(picker.rows) do local n=(picker.page-1)*10+i; local value=picker.items[n]; b.choice=value and n or nil; if value then b:SetText(tostring(value)); b:Show(); if n==picker.selected then b:Disable() else b:Enable() end else b:Hide() end end
            picker.counter:SetText(picker.page.." / "..pages)
        end
        picker.draw=draw
        button(picker,"Previous",88,20,-325,function() picker.page=picker.page-1; draw() end)
        button(picker,"Next",75,195,-325,function() picker.page=picker.page+1; draw() end)
        picker.counter=label(picker,"GameFontHighlightSmall","",130,-332)
    end
    picker:ClearAllPoints(); picker:SetPoint("TOPLEFT",frame,"TOPLEFT",390,-105)
    picker.title:SetText(title); picker.items=items; picker.selected=selected; picker.page=math.max(1,math.ceil(selected/10)); picker.callback=callback; picker.draw(); picker:Show()
end
local function build()
    frame=CreateFrame("Frame","SaltAndLightFrame",UIParent,"BackdropTemplate"); frame:SetSize(settings.width,settings.height); frame:SetPoint("CENTER"); frame:SetFrameStrata("DIALOG"); frame:SetClampedToScreen(true); frame:SetMovable(true); frame:EnableMouse(true)
    frame:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=false,edgeSize=24,insets={left=7,right=7,top=7,bottom=7}})
    local drag=CreateFrame("Frame",nil,frame); drag:SetPoint("TOPLEFT",14,-8); drag:SetPoint("TOPRIGHT",-45,-8); drag:SetHeight(34); drag:EnableMouse(true); drag:RegisterForDrag("LeftButton"); drag:SetScript("OnDragStart",function() frame:StartMoving() end); drag:SetScript("OnDragStop",function() frame:StopMovingOrSizing() end)
    local logo=drag:CreateTexture(nil,"ARTWORK"); logo:SetSize(27,27); logo:SetPoint("LEFT",0,0); logo:SetTexture(iconPath)
    label(drag,"GameFontNormalLarge","Of Salt and Earth",34,-8); label(drag,"GameFontHighlightSmall",full and "WEBP candidate • Offline" or "Alpha • 7 KJV readings",210,-12)
    local close=CreateFrame("Button",nil,frame,"UIPanelCloseButton"); close:SetPoint("TOPRIGHT",-4,-4)
    if UISpecialFrames then table.insert(UISpecialFrames,"SaltAndLightFrame") end
    for i,m in ipairs({"Scripture","Study","Bookmarks"}) do tabs[m]=button(frame,m,100,18+(i-1)*104,-45,function() setMode(m,db.last) end) end
    button(frame,"Daily",70,330,-45,function() local d=tonumber(date("%j")) or 1; setMode("Scripture",passages[(d-1)%#passages+1].id) end)
    button(frame,"Reset",65,404,-45,function() setMode("Scripture",db.last) end)
    button(frame,"Journal",84,473,-45,function() addon.journal.open(current,frame) end)
    button(frame,"Settings",91,561,-45,function() addon.toggleReaderSettings() end)
    label(frame,"GameFontNormalSmall","Search",22,-85); searchBox=input(frame,230,75,-78); searchBox:SetScript("OnEnterPressed",function(self) self:ClearFocus(); find() end)
    button(frame,"Find",60,312,-78,find)
    testamentButton=button(frame,"All",58,380,-78,function() choose("Testament",{"All","Old Testament","New Testament"},testament+1,function(n) testament=n-1; buildBooks(); syncSelectors(); rebuild() end) end)
    bookButton=button(frame,"All books",132,443,-78,function() local choices={"All books"}; for _,v in ipairs(books) do choices[#choices+1]=v end; choose("Choose book",choices,bookIndex+1,function(n) bookIndex=n-1; buildChapters(); syncSelectors(); rebuild() end) end)
    chapterButton=button(frame,"All ch.",74,580,-78,function() local choices={"All chapters"}; for _,v in ipairs(chapters) do choices[#choices+1]=v end; choose("Choose chapter",choices,chapterIndex+1,function(n) chapterIndex=n-1; syncSelectors(); rebuild() end) end)
    verseBox=input(frame,40,22,-111); verseBox:SetNumeric(true); verseBox:SetMaxLetters(3); verseBox:SetScript("OnEnterPressed",function(self) self:ClearFocus(); render(position,tonumber(self:GetText())) end)
    button(frame,"Verse",58,68,-111,function() render(position,tonumber(verseBox:GetText())) end)
    label(frame,"GameFontHighlightSmall","Choose book/chapter or search a reference: John 13:34",134,-119)
    heading=label(frame,"GameFontNormalLarge","",22,-148)
    local reading=CreateFrame("Frame",nil,frame,"BackdropTemplate"); reading:SetPoint("TOPLEFT",16,-171); reading:SetPoint("BOTTOMRIGHT",-16,105); reading:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12,insets={left=3,right=3,top=3,bottom=3}}); reading:SetBackdropColor(.24,.18,.10,.95); reading:SetBackdropBorderColor(.58,.39,.16,1)
    scroll=CreateFrame("ScrollFrame",nil,reading,"UIPanelScrollFrameTemplate"); scroll:SetPoint("TOPLEFT",12,-10); scroll:SetPoint("BOTTOMRIGHT",-28,10)
    page=CreateFrame("Frame",nil,scroll); page:SetSize(600,40); scroll:SetScrollChild(page)
    body=label(page,"GameFontHighlight","",0,0); body:SetWidth(590); body:SetJustifyH("LEFT"); body:SetJustifyV("TOP"); body:SetTextColor(1,.94,.81); body:SetSpacing(5); body:SetWordWrap(true)
    local refLabel=frame:CreateFontString(nil,"OVERLAY","GameFontNormal"); refLabel:SetPoint("BOTTOMLEFT",22,88); refLabel:SetText("Reflection (original commentary)")
    prompt=frame:CreateFontString(nil,"OVERLAY","GameFontHighlight"); prompt:SetPoint("TOPLEFT",refLabel,"BOTTOMLEFT",0,-5); prompt:SetPoint("TOPRIGHT",frame,"BOTTOMRIGHT",-25,70); prompt:SetJustifyH("LEFT"); prompt:SetHeight(34); prompt:SetJustifyV("TOP")
    local footer=CreateFrame("Frame",nil,frame); footer:SetPoint("BOTTOMLEFT",18,23); footer:SetPoint("BOTTOMRIGHT",-18,23); footer:SetHeight(26)
    button(footer,"Previous",76,0,0,function() if position>1 then render(position-1) elseif mode=="Scripture" and current then for i,p in ipairs(passages) do if p==current and i>1 then setMode("Scripture",passages[i-1].id); break end end end end); button(footer,"Next",58,80,0,function() if position<#matches then render(position+1) elseif mode=="Scripture" and current then local p=followingPassage(current); if p then setMode("Scripture",p.id) end end end)
    mark=button(footer,"Bookmark",98,142,0,function() if not current then return end; local id=current.id; db.bookmarks[id]=not db.bookmarks[id] or nil; if mode=="Bookmarks" then rebuild(id) else mark:SetText(db.bookmarks[id] and "Unbookmark" or "Bookmark") end end)
    button(footer,"Listen",73,244,0,function() if addon.speech then addon.speech.listen(current,followingPassage,tonumber(verseBox:GetText())) end end)
    button(footer,"Stop",62,321,0,function() if addon.speech then addon.speech.stop() end end)
    button(footer,"Journal",83,387,0,function() addon.journal.open(current,frame) end)
    status=label(footer,"GameFontHighlightSmall","",485,-7)
    local options=CreateFrame("Frame",nil,UIParent,"BackdropTemplate"); options:SetSize(320,235); options:SetFrameStrata("DIALOG"); options:SetClampedToScreen(true); options:SetPoint("CENTER")
    options:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",edgeSize=24,insets={left=6,right=6,top=6,bottom=6}}); options:SetBackdropColor(.10,.075,.045,.98)
    label(options,"GameFontNormalLarge","Reader settings",18,-17)
    local x=CreateFrame("Button",nil,options,"UIPanelCloseButton"); x:SetPoint("TOPRIGHT",-4,-4)
    fontButton=button(options,"Text",125,18,-48,function() settings.font=settings.font>=24 and 12 or settings.font+2; updateAppearance() end)
    opacityButton=button(options,"Opacity",140,150,-48,function() settings.opacity=settings.opacity<=.66 and 1 or math.max(.65,settings.opacity-.1); updateAppearance() end)
    button(options,"Window size",125,18,-80,function() if settings.width>=1000 then settings.width,settings.height=720,540 elseif settings.width<800 then settings.width,settings.height=800,600 else settings.width,settings.height=1000,740 end; frame:SetSize(settings.width,settings.height); resizePage() end)
    button(options,"Captions on/off",140,150,-80,function() if addon.speech then addon.speech.command("audio captions "..(settings.ttsCaptions==false and "on" or "off")) end end)
    button(options,"Continuous on/off",140,18,-112,function() if addon.speech then addon.speech.command("audio continuous "..(settings.ttsContinuous and "off" or "on")) end end)
    button(options,"Audio help",125,165,-112,function() if addon.speech then addon.speech.command("audio") end end)
    label(options,"GameFontHighlightSmall","Voice, rate and volume: /bible audio",18,-157)
    options:Hide(); addon.toggleReaderSettings=function() if options:IsShown() then options:Hide() else options:Show() end end
    if frame.SetResizable and frame.StartSizing and frame.StopMovingOrSizing and (frame.SetResizeBounds or (frame.SetMinResize and frame.SetMaxResize)) then
        frame:SetResizable(true); if frame.SetResizeBounds then frame:SetResizeBounds(720,540,1200,900) elseif frame.SetMinResize then frame:SetMinResize(720,540); if frame.SetMaxResize then frame:SetMaxResize(1200,900) end end
        local grip=CreateFrame("Button",nil,frame); grip:SetSize(18,18); grip:SetPoint("BOTTOMRIGHT",-6,6); grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up"); grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight"); grip:RegisterForDrag("LeftButton"); grip:SetScript("OnDragStart",function() frame:StartSizing("BOTTOMRIGHT") end); grip:SetScript("OnDragStop",function() frame:StopMovingOrSizing(); settings.width,settings.height=frame:GetWidth(),frame:GetHeight(); resizePage() end)
    end
    frame:SetScript("OnSizeChanged",function() resizePage() end); frame:SetScript("OnHide",function() saveNote(); if picker then picker:Hide() end; options:Hide(); searchBox:ClearFocus() end)
    updateAppearance(); buildBooks(); syncSelectors(); mode="Scripture"; tabs.Scripture:Disable(); frame:Hide()
end
local function toggle(msg)
    if not db and not init() then return end; if not frame then build() end; msg=trim(msg or "")
    if frame:IsShown() and msg=="" then frame:Hide(); return end
    frame:Show(); if msg~="" then setMode("Scripture"); searchBox:SetText(msg); find() elseif not current then setMode("Scripture",db.last) end
end
local function placeMini()
    local a=math.rad(settings.minimapAngle); local r=Minimap:GetWidth()/2+3; mini:ClearAllPoints(); mini:SetPoint("CENTER",Minimap,"CENTER",math.cos(a)*r,math.sin(a)*r)
end
local function buildMini()
    if mini or not Minimap then return end
    mini=CreateFrame("Button","SaltAndLightMinimapButton",Minimap); mini:SetSize(31,31); mini:SetFrameStrata("MEDIUM"); mini:SetFrameLevel(Minimap:GetFrameLevel()+8); mini:SetNormalTexture(iconPath); local tex=mini:GetNormalTexture(); tex:SetTexCoord(.04,.96,.04,.96)
    mini:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight"); mini:RegisterForClicks("LeftButtonUp","RightButtonUp"); mini:RegisterForDrag("LeftButton"); placeMini()
    mini:SetScript("OnClick",function(self,b) if b=="RightButton" then self:Hide(); settings.hideMinimap=true else toggle("") end end)
    mini:SetScript("OnDragStart",function(self) self:SetScript("OnUpdate",function() local x,y=GetCursorPosition(); local scale=Minimap:GetEffectiveScale(); local cx,cy=Minimap:GetCenter(); if cx and cy then local dx,dy=x/scale-cx,y/scale-cy; local a=math.atan2 and math.atan2(dy,dx) or (dx==0 and (dy>=0 and math.pi/2 or -math.pi/2) or math.atan(dy/dx)+(dx<0 and math.pi or 0)); settings.minimapAngle=math.deg(a); placeMini() end end) end)
    mini:SetScript("OnDragStop",function(self) self:SetScript("OnUpdate",nil) end)
    mini:SetScript("OnEnter",function(self) if GameTooltip then GameTooltip:SetOwner(self,"ANCHOR_LEFT"); GameTooltip:AddLine("Of Salt and Earth"); GameTooltip:AddLine("Left-click: read Scripture",1,1,1); GameTooltip:AddLine("Drag to move • Right-click to hide",1,1,1); GameTooltip:Show() end end); mini:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    if settings.hideMinimap then mini:Hide() end
end
local loader=CreateFrame("Frame"); loader:RegisterEvent("ADDON_LOADED"); loader:RegisterEvent("PLAYER_LOGIN"); loader:RegisterEvent("PLAYER_LOGOUT")
loader:SetScript("OnEvent",function(self,event,arg) if event=="ADDON_LOADED" and arg==name then init(); self:UnregisterEvent("ADDON_LOADED") elseif event=="PLAYER_LOGIN" then if not db and not init() then return end; buildMini() elseif event=="PLAYER_LOGOUT" then saveNote() end end)
local function diagnostics()
    local version,buildNumber,_,interface
    if type(GetBuildInfo)=="function" then version,buildNumber,_,interface=GetBuildInfo() end
    print("Of Salt and Earth: client "..tostring(version).." build "..tostring(buildNumber).." interface "..tostring(interface))
    print("Of Salt and Earth: schema "..(db and tostring(SCHEMA_VERSION) or "not loaded").."; passages "..tostring(#passages).."; translation "..translation)
    print("Of Salt and Earth: resize API "..tostring(frame and type(frame.SetResizeBounds)=="function" or false).."; minimap "..tostring(Minimap~=nil).."; timer "..tostring(type(debugprofilestop)=="function"))
    local mem=GetAddOnMemoryUsage or (C_AddOns and C_AddOns.GetAddOnMemoryUsage)
    local refresh=UpdateAddOnMemoryUsage or (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage)
    if type(refresh)=="function" then pcall(refresh) end
    if type(mem)=="function" then local ok,kb=pcall(mem,name); if ok and type(kb)=="number" then print("Of Salt and Earth: addon memory "..math.floor(kb).." KB") end end
    if type(debugprofilestop)=="function" then local start=debugprofilestop(); local hits=0; for _,p in ipairs(passages) do if p.text:lower():find("love",1,true) then hits=hits+1 end end; print("Of Salt and Earth: sample search "..string.format("%.2f",debugprofilestop()-start).." ms; "..hits.." matches") end
    if rejectionReason then print("Of Salt and Earth: "..rejectionReason) end
    print("Live test: open reader, use a synthetic note, bookmark, /reload, verify persistence. Diagnostics never print journal contents.")
end
SLASH_SALTANDLIGHT1="/saltlight"; SLASH_SALTANDLIGHT2="/bible"; SLASH_SALTANDLIGHT3="/ofsaltandearth"
SlashCmdList.SALTANDLIGHT=function(msg) local cmd=trim(msg or ""):lower(); if cmd=="resume" then if not db and not init() then return end; local r=settings.ttsResume; if type(r)=="table" then for _,p in ipairs(passages) do if p.id==r.id then addon.speech.listen(p,followingPassage,tonumber(tostring(r.verse):match("^%d+"))); return end end end; print("Of Salt and Earth: no saved narration position."); return end; if addon.speech and addon.speech.command(cmd,current,followingPassage,verseBox and tonumber(verseBox:GetText())) then return elseif cmd=="journal" then if db or init() then addon.journal.open(current,frame) end; return elseif cmd=="debug" or cmd=="test" then diagnostics(); return elseif cmd=="recover" or cmd=="recover confirm" then recover(cmd=="recover confirm"); return elseif cmd=="minimap" then if not db and not init() then return end; buildMini(); if mini then settings.hideMinimap=not settings.hideMinimap; if settings.hideMinimap then mini:Hide() else mini:Show() end end else toggle(msg) end end
