local addon={}
assert(loadfile("SaltAndLight/Journal.lua"))("SaltAndLight",addon)
local j=addon.journal
local db={notes={old="legacy note"}}
assert(j.validate(db)); assert(j.initialize(db,{})); assert(j.validate(db))
local n1=j.add(db,"First","One","John 3"); local n2=j.add(db,"Second","Two","John 3"); local n3=j.add(db,"Prayer","Three","")
assert(n1~=n2 and n2~=n3 and db.entries[n1].text=="One")
assert(j.edit(db,n1,"Edited","Changed","John 3:16")); assert(db.entries[n2].text=="Two")
assert(db.entries[n1].ref=="John 3:16" and db.notes.old=="legacy note")
assert(j.add(db," "," ","")==nil)
assert(not j.edit(db,n1," "," ","") and db.entries[n1].text=="Changed")
assert(j.archive(db,n1,true) and db.entries[n1].archived and db.entries[n1].text=="Changed")
assert(not j.edit(db,n1,"Bad","Overwrite",""))
assert(j.archive(db,n1,false) and not db.entries[n1].archived and db.entries[n1].text=="Changed")
assert(j.validate(db))
local count=0; for _ in pairs(db.entries) do count=count+1 end
assert(count==4 and j.initialize(db,{}))
local again=0; for _ in pairs(db.entries) do again=again+1 end; assert(again==count)
assert(not j.validate({entries={broken={id="wrong"}},journalImported=true,journalNextId=2}))
print("Journal model: migration, multiple entries, editing, standalone and idempotence passed")
