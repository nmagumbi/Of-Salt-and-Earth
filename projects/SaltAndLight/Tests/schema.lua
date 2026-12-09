-- Minimal WoW event stub: tests database initialization, not real UI or APIs.
local function load(saved, full)
    SaltAndLightDB = saved
    SaltAndLightRecoveryDB = nil
    SlashCmdList = {}
    local event
    function CreateFrame()
        return {RegisterEvent=function() end, UnregisterEvent=function() end,
                SetScript=function(_, _, cb) event=cb end}
    end
    local addon = {passages={{id="webp-mat-5",ref="Matthew 5",text="synthetic"}}, fullBible=full}
    assert(loadfile("SaltAndLight/Journal.lua"))("SaltAndLight",addon)
    assert(loadfile("SaltAndLight/Core.lua"))("SaltAndLight",addon)
    event({UnregisterEvent=function() end}, "ADDON_LOADED", "SaltAndLight")
    return SaltAndLightDB
end
local fresh=load(nil,false)
assert(fresh.schemaVersion==2 and type(fresh.notes)=="table")
local legacy={notes={["matthew-5-13-16"]="synthetic note"},bookmarks={["matthew-5-13-16"]=true},last="matthew-5-13-16"}
local migrated=load(legacy,true)
assert(migrated.schemaVersion==2 and migrated.webpMigrated)
assert(migrated.notes["matthew-5-13-16"]=="synthetic note")
assert(migrated.notes["webp-mat-5"]:find("synthetic note",1,true))
assert(migrated.bookmarks["webp-mat-5"] and migrated.last=="webp-mat-5")
local count=0; for _,e in pairs(migrated.entries) do count=count+1; assert(e.text:find("synthetic note",1,true)) end
assert(count==2)
local note=migrated.notes["webp-mat-5"]
assert(load(migrated,true).notes["webp-mat-5"]==note)
local again=0; for _ in pairs(migrated.entries) do again=again+1 end; assert(again==count)
local future={schemaVersion=99,notes={a="preserve"}}
assert(load(future,true)==future and future.settings==nil and future.notes.a=="preserve")
local invalid={notes="do not erase"}
assert(load(invalid,false)==invalid and invalid.notes=="do not erase" and invalid.schemaVersion==nil)
local rejected={schemaVersion=99,notes={a="preserve"}}
load(rejected,false)
SlashCmdList.SALTANDLIGHT("recover confirm")
assert(SaltAndLightDB==rejected and SaltAndLightRecoveryDB==nil)
SlashCmdList.SALTANDLIGHT("recover")
assert(SaltAndLightDB==rejected and SaltAndLightRecoveryDB==nil)
SlashCmdList.SALTANDLIGHT("recover confirm")
assert(SaltAndLightRecoveryDB.original==rejected and SaltAndLightRecoveryDB.original.notes.a=="preserve")
assert(SaltAndLightDB~=rejected and SaltAndLightDB.schemaVersion==2 and next(SaltAndLightDB.notes)==nil)
local archive=SaltAndLightRecoveryDB
SlashCmdList.SALTANDLIGHT("recover confirm")
assert(SaltAndLightRecoveryDB==archive)
print("SavedVariables initialization, migration and opt-in recovery checks passed")
