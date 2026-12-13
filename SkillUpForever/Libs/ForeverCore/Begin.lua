local addon, host = ...
host.ForeverCoreCopy = ForeverCoreLoader.Begin(addon, 1018009, "eb23de9cffa09ef8c649c0db04d77ac298c1c7a3006385ce670aadc3f37897b4", 38)
local offered, reason = ForeverCoreLoader.OfferStore(addon, "SkillUpForeverDB")
assert(offered or reason == "late", reason)
