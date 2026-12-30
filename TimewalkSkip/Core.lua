-- Timewalk Skip: runs a Timewalking raid skip group from one window.
-- The game only allows some steps from a real click (listing, removing the listing, the raid marker), and
-- it lets nobody but the player write a group's name. Everything else here happens by itself.
local ADDON = ...
local RAIDS = {
    { name = "Black Temple", map = 564, quest = 47523, aura = 335148 },
    { name = "Ulduar", map = 603, quest = 50316, aura = 335149 },
    { name = "Firelands", map = 720, quest = 57637, aura = 335150 },
}
local CATEGORY_RAIDS, TIMEWALKING_RAID = 3, 33
local BLUE, TIMES = 6, 3
local GAP, MAX_GAP = 10, 600     -- seconds between the messages, unless the player sets another number
local MIN_SIZE, MAX_SIZE = 10, 30
local MESSAGE = "Thank you for joining this skip raid, tips are appreciated and welcomed on Blue"

-- The game's fonts have no emoji, so the smileys are typed out.
local WELCOME = "Welcome all, when group is full I will share the quest :)"
local GOODBYE = "Thank you so much for joining and for the tips :) Bye."

local db, frame, ui
local state = "idle"        -- idle > listed > shared, then back to idle after leaving
local listing, noAutoAccept  -- a listing was sent and not confirmed yet; the game refused auto-accept
local asked, told = {}, false
local thanks = 0            -- changes to stop a running thank-you
local thanking = false
local Update

local function Say(text) print("|cff5fb8ffTimewalk Skip:|r " .. text) end
local function Raid() return RAIDS[db.raid] end
local function Title() return "TW " .. Raid().name .. " skip" end
local function Members() return math.max(GetNumGroupMembers() or 0, 1) end
local function Leads() return not IsInGroup() or UnitIsGroupLeader("player") end
local function Listed() return C_LFGList.HasActiveEntryInfo() end

-- Calls that the game may refuse without a click. A refusal is remembered for this game version,
-- and the window then shows a button for it.
local trying, refused
local function Try(what, fn, ...)
    trying, refused = what, false
    local ok, err = pcall(fn, ...)
    trying = nil
    if not ok then Say("The game refused a step (" .. what .. "): " .. tostring(err)) end
    return ok and not refused
end

-- The group finder's entry for the raid, the Timewalking one where the game has it.
local function Activity()
    local best, bestInfo, bestScore
    for _, id in ipairs(C_LFGList.GetAvailableActivities(CATEGORY_RAIDS) or {}) do
        local info = C_LFGList.GetActivityInfoTable(id)
        if info and info.mapID == Raid().map then
            local score = (info.difficultyID == TIMEWALKING_RAID and 1000 or 0) + (info.maxNumPlayers or 0)
            if not best or score > bestScore then best, bestInfo, bestScore = id, info, score end
        end
    end
    return best, bestInfo
end
local function Full()
    local _, info = Activity()
    local most = info and info.maxNumPlayers or 0
    return most > 0 and math.min(db.size, most) or db.size
end

-- Applicants ------------------------------------------------------------------------------
local function Waiting()
    local list = {}
    for _, id in ipairs(C_LFGList.GetApplicants() or {}) do
        local a = C_LFGList.GetApplicantInfo(id)
        if a and a.applicationStatus == "applied" then list[#list + 1] = { id = id, size = a.numMembers or 1 } end
    end
    return list
end
-- A party has to become a raid before a sixth player fits.
local function MakeRaid(clicked)
    if state ~= "listed" or not Leads() or not IsInGroup() or IsInRaid() then return end
    if clicked or not db.blocked.raid then Try("raid", C_PartyInfo.ConvertToRaid) end
end
-- From a click only: the game accepts one applicant per click and refuses more.
local function AcceptNext()
    local room = (IsInRaid() and Full() or math.min(Full(), 5)) - Members() - (C_LFGList.GetNumInvitedApplicantMembers() or 0)
    if room < 1 and IsInGroup() and not IsInRaid() then return MakeRaid(true) end
    for _, a in ipairs(Waiting()) do
        -- The list can lag behind quick clicks, so the same player isn't tried twice in a row.
        if a.size <= room and GetTime() - (asked[a.id] or -10) > 3 then
            asked[a.id] = GetTime()
            return Try("invite", C_LFGList.InviteApplicant, a.id)
        end
    end
end
-- Takes up an open listing for one of the three raids: after a /reload, or one made in the game's own window.
local function Adopt()
    if state ~= "idle" or not Listed() or not Leads() then return end
    local entry = C_LFGList.GetActiveEntryInfo()
    local info = entry and entry.activityIDs and C_LFGList.GetActivityInfoTable(entry.activityIDs[1])
    for i, raid in ipairs(RAIDS) do
        if info and info.mapID == raid.map then db.raid, state = i, "listed" end
    end
end

-- Steps -----------------------------------------------------------------------------------
local function NameBox()
    return LFGListFrame and LFGListFrame.EntryCreation and LFGListFrame.EntryCreation.Name
end
local function NameLocked(id)
    return IsActivityLockedForCustomText and IsActivityLockedForCustomText(CATEGORY_RAIDS, id) or false
end
local function NameFits()
    local box = NameBox()
    local text = box and box:GetText() or ""
    return strtrim(text):lower() == Title():lower()
end

local function List()
    if Listed() then return Say("You already have a listing. Close it first.") end
    if not Leads() then return Say("Only the group leader can list the group.") end
    local id, info = Activity()
    if not id then return Say("The group finder has no entry for " .. Raid().name .. " right now.") end
    if NameLocked(id) then
        -- Without an authenticator the game writes the name itself, so "skip" can't be in it.
        C_LFGList.SetEntryTitle(id, info.groupFinderActivityGroupID or 0, nil, Enum.LFGEntryGeneralPlaystyle.FunRelaxed)
        Say("The game doesn't let your account write its own group name, so the listing has no \"skip\" in it. An authenticator fixes that.")
    elseif not NameFits() then
        return Say("Type the group name first: " .. Title())
    end
    asked, told, listing = {}, false, true
    local ok = C_LFGList.CreateListing({
        activityIDs = { id },
        questID = 0,
        isAutoAccept = not noAutoAccept,
        isCrossFactionListing = info.allowCrossFaction == true,
        isPrivateGroup = false,
        playstyle = Enum.LFGEntryPlaystyle.None,
        generalPlaystyle = Enum.LFGEntryGeneralPlaystyle.FunRelaxed,
        requiredItemLevel = 0,
        requiredDungeonScore = 0,
        requiredPvpRating = 0,
        voiceMode = Enum.LFGEntryVoiceMode and Enum.LFGEntryVoiceMode.None or 0,
    })
    if not ok then
        listing = false
        Say("The game didn't take the listing.")
    end
end

local function Share()
    local raid = Raid()
    state = "shared"
    local index = C_QuestLog.GetLogIndexForQuestID(raid.quest)
    if not index then
        if C_QuestLog.IsQuestFlaggedCompleted(raid.quest) then
            Say("You already finished this week's " .. raid.name .. " quest, so you can't share it. The others can get it from Vormu.")
        else
            Say("You don't have the " .. raid.name .. " quest. Get it from Vormu, then click step 2 again.")
        end
    elseif not C_QuestLog.IsPushableQuest(raid.quest) then
        Say("The game says this quest can't be shared. The others can get it from Vormu.")
    else
        C_QuestLog.SetSelectedQuest(raid.quest)
        if Try("share", QuestLogPushQuest, index) then Say("Quest shared.") end
    end
    Say("Now talk to Vormu to queue for the raid, and press Enter when the game asks. Your group gets the same question.")
end
-- From a click only, since the game needs one to remove a listing.
local function CloseAndShare()
    if not IsInGroup() then return Say("There is nobody in your group yet.") end
    if not Leads() then return Say("Only the group leader can do this.") end
    state = "shared"            -- first, so the listing's end isn't taken for a surprise
    if Listed() then C_LFGList.RemoveListing() end
    Share()
end

-- A raid warning needs the lead or an assistant. Without it the text goes to the raid's chat.
local function Send(text)
    local canWarn = not IsInRaid() or UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")
    return Try("message", C_ChatInfo.SendChatMessage, text, canWarn and "RAID_WARNING" or "RAID")
end
-- One line to the group.
local function Chat(text)
    if not IsInGroup() then return Say("You aren't in a group.") end
    if C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
        return Say("The game blocks addon messages during a boss fight. Try again after it.")
    end
    Send(text)
end
local function Leave()
    if not IsInGroup() then return Say("You aren't in a group.") end
    thanks, thanking = thanks + 1, false    -- also ends a thank-you that is still running
    state = "idle"
    Say("Leaving the group.")
    Try("leave", C_PartyInfo.LeaveParty)
end
local function InRaid()
    local _, kind = GetInstanceInfo()
    return kind == "raid" and IsInGroup()
end
local function Thank(run, n)
    if run ~= thanks then return end
    if not InRaid() then
        thanking = false
        Say("You are no longer in the raid, so the thank-you stopped.")
        return Update()
    end
    -- During a boss fight the game blocks addon messages. Wait for the end of it.
    if C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
        if not told then told = true; Say("A boss fight is on. The message goes out after it.") end
        C_Timer.After(1, function() Thank(run, n) end)
        return
    end
    if not Send(db.message) then
        thanking = false
        Say("The message didn't go out.")
        return Update()
    end
    if n == TIMES then
        thanking = false
        Say("Thank-you sent. Click step 5 when you want to leave.")
        return Update()
    end
    C_Timer.After(db.gap, function() Thank(run, n + 1) end)
end
local function StartThanks()
    if thanking then return end
    ui.message:ClearFocus()     -- a text or number still being typed counts too
    ui.gap:ClearFocus()
    if not InRaid() then return Say("Step 4 works inside the raid, with your group.") end
    thanks, thanking, told = thanks + 1, true, false
    Thank(thanks, 1)
    Update()
end
local function Stop()
    thanks = thanks + 1
    if thanking then
        thanking = false
        Say("Stopped the thank-you.")
    else
        state, listing = "idle", false
        if Listed() and Leads() then C_LFGList.RemoveListing() end
        Say("Started over.")
    end
    Update()
end

-- Tips ------------------------------------------------------------------------------------
-- Gold that players trade during skip runs, counted until the Reset tips button. What you give back in the same trade is taken off.
local offered, giver = 0, nil
local function Money(copper) return GetMoneyString(copper, true) end
local function OnSkip()
    if state ~= "idle" then return true end
    local _, _, _, _, _, _, _, map = GetInstanceInfo()
    for _, raid in ipairs(RAIDS) do
        if raid.map == map then return IsInGroup() end
    end
    return false
end
local function Tip()
    if offered > 0 and OnSkip() then
        db.tips = db.tips + offered
        Say("Tip from " .. (giver or "a player") .. ": " .. Money(offered) .. ". This session: " .. Money(db.tips))
    end
    offered = 0
end

-- Window ----------------------------------------------------------------------------------
local function Button(text, width, onClick, template)
    local b = CreateFrame("Button", nil, frame, template or "UIPanelButtonTemplate")
    b:SetSize(width, 24)
    b:SetText(text)
    if onClick then b:SetScript("OnClick", function() onClick(); Update() end) end
    return b
end
local function Label(text, font)
    local l = frame:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    l:SetJustifyH("LEFT")
    l:SetText(text or "")
    return l
end

-- The name goes in the game's own box, the only one it takes a group name from. It sits in this
-- window while the group finder doesn't need it.
local borrowed
local function ReturnBox()
    if not borrowed then return end
    local box, was = NameBox(), borrowed
    borrowed = nil
    box:ClearFocus()
    box:SetParent(LFGListFrame.EntryCreation)
    box:ClearAllPoints()
    for _, p in ipairs(was.points) do box:SetPoint(unpack(p, 1, 5)) end
    box:SetScript("OnTextChanged", was.changed)
    box:SetFrameLevel(was.level)
end
local function BorrowBox()
    local box = NameBox()
    if borrowed or not box or not frame:IsShown() or LFGListFrame.EntryCreation:IsVisible() then return end
    borrowed = { points = {}, changed = box:GetScript("OnTextChanged"), level = box:GetFrameLevel() }
    for i = 1, box:GetNumPoints() do borrowed.points[i] = { box:GetPoint(i) } end
    box:SetScript("OnTextChanged", function(self)
        if InputBoxInstructions_OnTextChanged then InputBoxInstructions_OnTextChanged(self) end
        Update()
    end)
    ui.holder.selectedCategory, ui.holder.selectedActivity = CATEGORY_RAIDS, (Activity())
    box:SetParent(ui.holder)
    box:ClearAllPoints()
    box:SetPoint("LEFT", ui.holder, "LEFT", 5, 0)
    box:SetFrameLevel(ui.holder:GetFrameLevel() + 2)
    box:Show()
end

function Update()
    if not frame then return end
    for i, b in ipairs(ui.raids) do
        if i == db.raid then b:LockHighlight() else b:UnlockHighlight() end
        b:SetEnabled(state == "idle" and not Listed())
    end
    ui.name:SetText("Group name: |cffffd100" .. Title() .. "|r" .. (borrowed and NameFits() and "  |cff40ff40OK|r" or ""))
    ui.size:SetText("Full at " .. Full() .. " players")
    local count, full, listed = Members(), Full(), Listed()
    ui.list:SetEnabled(state == "idle" and not listed and not listing)
    ui.close:SetEnabled(IsInGroup() and not thanking)
    ui.close:SetText(state == "listed" and string.format("2. Close, share quest (%d/%d)", count, full) or "2. Share quest")
    local waiting = state == "listed" and #Waiting() or 0
    ui.accept:SetText("Accept applicants (" .. waiting .. ")")
    ui.accept:SetEnabled(waiting > 0 and Leads())
    ui.stop:SetText(thanking and "Stop" or "Start over")
    local text
    if ui.copy:IsShown() then text = "Press Ctrl+C, then Ctrl+V."
    elseif thanking then text = "Thanking the group. Stop ends it."
    elseif listing then text = "Listing the group..."
    elseif state == "listed" then
        text = count >= full and "|cff40ff40The group is full. Click step 2.|r" or "Waiting for players. Step 2 also works before the group is full."
    elseif InRaid() then text = "When everyone is in, click step 4. Step 5 leaves the group."
    elseif state == "shared" then text = "Step 3: talk to Vormu, queue, and press Enter."
    else text = "Pick a raid, type the name, click step 1." end
    ui.status:SetText(text)
    ui.tips:SetText("Tips this session: " .. Money(db.tips))
end

local function Build()
    frame = CreateFrame("Frame", "TimewalkSkipFrame", UIParent, "BasicFrameTemplateWithInset")
    ui = { raids = {} }
    frame:Hide()
    frame:SetSize(350, 462)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    -- The marker button makes the whole window protected, so in combat it can't move or close.
    frame:SetScript("OnDragStart", function(self) if not InCombatLockdown() then self:StartMoving() end end)
    frame:SetScript("OnDragStop", function(self) if not InCombatLockdown() then self:StopMovingOrSizing() end end)
    frame.CloseButton:SetScript("OnClick", function() TimewalkSkip_Toggle() end)
    local title = Label("Timewalk Skip", "GameFontNormal")
    title:SetPoint("TOP", 0, -6)

    for i, raid in ipairs(RAIDS) do
        local b = Button(raid.name, 104, function()
            db.raid = i
            if borrowed then ui.holder.selectedActivity = (Activity()) end
        end)
        b:SetPoint("TOPLEFT", 16 + (i - 1) * 107, -34)
        ui.raids[i] = b
    end
    ui.name = Label()
    ui.name:SetPoint("TOPLEFT", 18, -68)
    ui.name:SetWidth(240)
    -- The game keeps the clipboard from addons, so the button selects the name for Ctrl+C and then
    -- moves to the group's name box for Ctrl+V.
    local copy = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    copy:Hide()
    copy:SetSize(236, 20)
    copy:SetPoint("TOPLEFT", 23, -62)
    copy:SetAutoFocus(false)
    copy:SetScript("OnTextChanged", function(self, typed)
        if typed then self:SetText(Title()); self:HighlightText() end
    end)
    copy:SetScript("OnKeyDown", function(self, key)
        if key ~= "C" or not IsControlKeyDown() then return end
        C_Timer.After(0.1, function()      -- after the game has copied it
            if not self:IsShown() then return end
            self:Hide()
            ui.name:Show()
            if borrowed then
                NameBox():SetFocus()
                NameBox():HighlightText()  -- so that pasting replaces an older name
            end
        end)
    end)
    copy:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    copy:SetScript("OnEditFocusLost", function(self) self:Hide(); ui.name:Show(); Update() end)
    ui.copy = copy
    local copyButton = Button("Copy", 66, function()
        ui.name:Hide()
        copy:Show()
        copy:SetText(Title())
        copy:SetFocus()
        copy:HighlightText()
    end)
    copyButton:SetPoint("TOPLEFT", 268, -60)

    ui.holder = CreateFrame("Frame", nil, frame)
    ui.holder:SetSize(300, 24)
    ui.holder:SetPoint("TOPLEFT", 18, -86)

    ui.size = Label()
    ui.size:SetPoint("TOPLEFT", 18, -120)
    local function Resize(by) db.size = math.max(MIN_SIZE, math.min(MAX_SIZE, db.size + by)) end
    local less = Button("-", 26, function() Resize(-1) end)
    less:SetPoint("TOPLEFT", 150, -114)
    local more = Button("+", 26, function() Resize(1) end)
    more:SetPoint("LEFT", less, "RIGHT", 4, 0)

    ui.list = Button("1. List the group", 318, List)
    ui.list:SetPoint("TOPLEFT", 16, -146)
    ui.accept = Button("", 318, AcceptNext)
    ui.accept:SetPoint("TOPLEFT", 16, -172)
    ui.close = Button("", 196, CloseAndShare)
    ui.close:SetPoint("TOPLEFT", 16, -198)
    ui.welcome = Button("Share quest text", 118, function() Chat(WELCOME) end)
    ui.welcome:SetPoint("LEFT", ui.close, "RIGHT", 4, 0)
    local three = Label("3. Talk to Vormu, queue, and press Enter.")
    three:SetPoint("TOPLEFT", 22, -230)

    ui.thank = Button("4. Blue mark, thank you", 318, nil, "SecureActionButtonTemplate,UIPanelButtonTemplate")
    ui.thank:SetPoint("TOPLEFT", 16, -250)
    ui.thank:RegisterForClicks("AnyUp", "AnyDown")
    ui.thank:SetAttribute("type", "raidtarget")
    ui.thank:SetAttribute("action", "set")
    ui.thank:SetAttribute("unit", "player")
    ui.thank:SetAttribute("marker", BLUE)
    ui.goodbye = Button("Goodbye", 157, function() Chat(GOODBYE) end)
    ui.goodbye:SetPoint("TOPLEFT", 16, -276)
    ui.leave = Button("5. Leave group", 157, Leave)
    ui.leave:SetPoint("LEFT", ui.goodbye, "RIGHT", 4, 0)
    ui.thank:HookScript("OnClick", function(_, _, down) if not down then StartThanks() end end)

    local box = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    box:SetSize(308, 22)
    box:SetPoint("TOPLEFT", 22, -306)
    box:SetAutoFocus(false)
    box:SetMaxLetters(255)
    box:SetText(db.message)
    box:SetCursorPosition(0)
    local function Save(self)
        local text = strtrim(self:GetText())
        db.message = text ~= "" and text or MESSAGE
        self:SetText(db.message)
        self:SetCursorPosition(0)
    end
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEscapePressed", function(self) self:SetText(db.message); self:ClearFocus() end)
    box:SetScript("OnEditFocusLost", Save)
    ui.message = box

    local seconds = Label("Seconds between the messages:")
    seconds:SetPoint("TOPLEFT", 18, -339)
    local gap = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    gap:SetSize(44, 22)
    gap:SetPoint("LEFT", seconds, "RIGHT", 12, 0)
    gap:SetAutoFocus(false)
    gap:SetNumeric(true)
    gap:SetMaxLetters(3)
    gap:SetText(tostring(db.gap))
    gap:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    gap:SetScript("OnEscapePressed", function(self) self:SetText(tostring(db.gap)); self:ClearFocus() end)
    gap:SetScript("OnEditFocusLost", function(self)
        -- Empty or 0 goes back to the default.
        local n = tonumber(self:GetText()) or 0
        db.gap = n < 1 and GAP or math.min(n, MAX_GAP)
        self:SetText(tostring(db.gap))
    end)
    ui.gap = gap

    ui.status = Label()
    ui.status:SetPoint("TOPLEFT", 18, -366)
    ui.status:SetWidth(314)
    ui.tips = Label()
    ui.tips:SetPoint("BOTTOMLEFT", 18, 48)
    ui.reset = Button("Reset tips", 90, function() db.tips = 0 end)
    ui.reset:SetPoint("BOTTOMLEFT", 16, 14)
    ui.stop = Button("Start over", 90, Stop)
    ui.stop:SetPoint("BOTTOMRIGHT", -14, 14)

    frame:SetScript("OnShow", function() BorrowBox(); Update() end)
    frame:SetScript("OnHide", ReturnBox)
    if NameBox() then
        LFGListFrame.EntryCreation:HookScript("OnShow", ReturnBox)
        LFGListFrame.EntryCreation:HookScript("OnHide", function() BorrowBox(); Update() end)
    end
end

function TimewalkSkip_Toggle()
    if InCombatLockdown() then return Say("The window can't open or close during combat.") end
    if not frame then Build() end
    frame:SetShown(not frame:IsShown())
end

-- Events ----------------------------------------------------------------------------------
-- The raid whose Timewalking week it is, from the buff everyone has during the event.
local function ThisWeek()
    for i, raid in ipairs(RAIDS) do
        local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, raid.aura)
        if ok and aura then return i end
    end
end

local on = {}
function on.ADDON_LOADED(name)
    if name ~= ADDON then return end
    TimewalkSkipDB = TimewalkSkipDB or {}
    db = TimewalkSkipDB
    db.raid = RAIDS[db.raid] and db.raid or 1
    db.size = db.size or MAX_SIZE
    -- 0.1.0 saved its default text with a typo.
    if not db.message or db.message == MESSAGE:gsub("appreciated", "appriciated") then db.message = MESSAGE end
    db.gap = db.gap or GAP
    db.tips = db.tips or 0
    local _, build = GetBuildInfo()
    if db.build ~= build then db.build, db.blocked = build, {} end
end
function on.ADDON_ACTION_BLOCKED(name)
    if name == ADDON and trying and not refused then
        refused = true
        if trying == "raid" then
            db.blocked.raid = true
            Say("The game wants a click to make the group a raid. The Accept button does it when the party is full.")
        else
            Say("The game refused a step: " .. trying .. ".")
        end
    end
end
on.ADDON_ACTION_FORBIDDEN = on.ADDON_ACTION_BLOCKED
function on.PLAYER_ENTERING_WORLD()
    Adopt()
    if state == "idle" and not Listed() then db.raid = ThisWeek() or db.raid end
    if state == "shared" and InRaid() and not InCombatLockdown() then
        if not frame then Build() end
        frame:Show()
        Say("You are in. When everyone is here, click step 4.")
    end
end
function on.LFG_LIST_ACTIVE_ENTRY_UPDATE()
    if Listed() then
        if listing then listing, state = false, "listed" end
        Adopt()
        MakeRaid()
    elseif state == "listed" then
        -- The game itself removes a listing when the group reaches the raid's limit.
        if Members() >= Full() then Share()
        else state = "idle"; Say("The listing is gone.") end
    end
end
function on.LFG_LIST_ENTRY_CREATION_FAILED()
    if not listing then return end
    listing = false
    if not noAutoAccept then
        noAutoAccept = true
        Say("The game didn't take the listing. Click step 1 again, this time without the game's own auto-accept.")
    else
        Say("The game didn't take the listing.")
    end
end
function on.GROUP_ROSTER_UPDATE()
    if state == "shared" and not IsInGroup() then state = "idle" end
    Adopt()
    MakeRaid()
    if state == "listed" and not told and Members() >= Full() then
        told = true
        PlaySound(SOUNDKIT.READY_CHECK)
        Say("The group is full. Click step 2 to close the listing and share the quest.")
        if not InCombatLockdown() then
            if not frame then Build() end
            frame:Show()
        end
    end
end
-- These only refresh the number on the Accept button.
on.LFG_LIST_APPLICANT_LIST_UPDATED = function() end
on.LFG_LIST_APPLICANT_UPDATED = function() end

function on.TRADE_SHOW() offered, giver = 0, GetUnitName("NPC") end
function on.TRADE_ACCEPT_UPDATE(mine, theirs)
    -- Any change to the trade takes back both accepts, so the sum is right when someone accepts.
    offered = (mine == 1 or theirs == 1) and (tonumber(GetTargetTradeMoney()) or 0) - (tonumber(GetPlayerTradeMoney()) or 0) or 0
end
function on.UI_INFO_MESSAGE(_, message)
    if message == ERR_TRADE_COMPLETE then Tip() end
end

local events = CreateFrame("Frame")
for event in pairs(on) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event, ...)
    on[event](...)
    if db then Update() end
end)

SLASH_TIMEWALKSKIP1, SLASH_TIMEWALKSKIP2 = "/tws", "/timewalkskip"
SlashCmdList.TIMEWALKSKIP = TimewalkSkip_Toggle
