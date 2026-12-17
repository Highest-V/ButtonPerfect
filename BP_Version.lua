-- ============================================================
--  ButtonPerfect Version Check (Private)
-- ============================================================

local BP_addonVersion  = "1.5"
local BP_requestPrefix = "BP_HV_REQ"
local BP_replyPrefix   = "BP_HV_ANS"

local versionFrame = CreateFrame("Frame")
versionFrame:RegisterEvent("CHAT_MSG_ADDON")
versionFrame:SetScript("OnEvent", function(self, event, prefix, message, channel, sender)
    if prefix == BP_requestPrefix then
        local requester = (message and message ~= "") and message or sender or ""
        local replyChannel = channel
        if replyChannel ~= "RAID" and replyChannel ~= "PARTY" and replyChannel ~= "BATTLEGROUND" and replyChannel ~= "GUILD" then
            if GetNumRaidMembers() > 0 then replyChannel = "RAID"
            elseif GetNumPartyMembers() > 0 then replyChannel = "PARTY"
            else replyChannel = "GUILD" end
        end
        SendAddonMessage(BP_replyPrefix, BP_addonVersion .. "|" .. requester, replyChannel)
    end
end)
