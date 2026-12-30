"""Runs the addon against a small stand-in for the game. Needs: pip install lupa"""
import pathlib
from lupa.lua51 import LuaRuntime

CORE = (pathlib.Path(__file__).parent.parent / "TimewalkSkip" / "Core.lua").read_text()
MOCK = r'''
G = { members = 1, raid = false, inst = "none", log = {}, chat = {}, timers = {}, now = 0, click = false,
      name = "", apps = {}, entry = nil, quest = true, strict = false, max = 30, printed = {}, leader = true, lock = false }
local function log(x) table.insert(G.log, x) end
function G.fire(e, ...) for _, f in ipairs(G.frames) do if f.events and f.events[e] then f.scripts.OnEvent(f, e, ...) end end end
function G.needclick(what) if not G.click then G.fire("ADDON_ACTION_BLOCKED", "TimewalkSkip", what); return true end end
G.frames = {}
local M = {}
local function new(kind, name, parent)
  local f = { scripts = {}, shown = true, enabled = true, events = {}, attrs = {}, parent = parent, text = "", points = {} }
  setmetatable(f, { __index = function(_, k) return M[k] or function() end end })
  table.insert(G.frames, f); if name then _G[name] = f end
  return f
end
function M:SetScript(k, v) self.scripts[k] = v end
function M:GetScript(k) return self.scripts[k] end
function M:HookScript(k, v) local o = self.scripts[k]; self.scripts[k] = function(...) if o then o(...) end v(...) end end
function M:RegisterEvent(e) self.events[e] = true end
function M:SetShown(s) if s then self:Show() else self:Hide() end end
function M:Show() if not self.shown then self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end end
function M:Hide() if self.shown then self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end end
function M:IsShown() return self.shown end
M.IsVisible = M.IsShown
function M:SetFocus() G.focus = self end
function M:ClearFocus() if self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end end
function IsControlKeyDown() return true end
function M:SetText(t) self.text = t end
function M:GetText() return self.text end
function M:SetEnabled(e) self.enabled = e end
function M:SetParent(p) self.parent = p end
function M:SetPoint(...) table.insert(self.points, { ... }) end
function M:ClearAllPoints() self.points = {} end
function M:GetNumPoints() return #self.points end
function M:GetPoint(i) return unpack(self.points[i]) end
function M:GetFrameLevel() return 1 end
function M:SetAttribute(k, v) self.attrs[k] = v end
function M:CreateFontString() return new("FontString") end
function CreateFrame(k, name, parent) local f = new(k, name, parent); if k == "Frame" then f.CloseButton = new("Button") end return f end
function GetTime() return G.now + 1000 end
UIParent = new("Frame")
LFGListFrame = { EntryCreation = new("Frame") }
LFGListFrame.EntryCreation.shown = false
local box = new("EditBox", nil, LFGListFrame.EntryCreation); box:SetPoint("TOPLEFT", 5, -5)
box.GetText = function() return G.name end
box.SetText = function() error("the game forbids this") end
box.scripts.OnTextChanged = function() end
LFGListFrame.EntryCreation.Name = box
SlashCmdList, SOUNDKIT = {}, { READY_CHECK = 1 }
function PlaySound() log("sound") end
function print(t) table.insert(G.printed, t) end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function GetBuildInfo() return "12.1.7", "1" end
function InCombatLockdown() return false end
function GetNumGroupMembers() return G.members > 1 and G.members or 0 end
LE_PARTY_CATEGORY_HOME = 1
function IsInGroup() return G.members > 1 end
function IsInRaid() return G.raid end
function UnitIsGroupLeader() return G.leader end
function UnitIsGroupAssistant() return false end
function GetInstanceInfo() return "x", G.inst, 0, "", 0, 0, false, G.map or 0 end
function GetMoneyString(c) return math.floor(c / 10000) .. "g" end
function GetUnitName() return "Payer" end
function GetTargetTradeMoney() return G.theirs end
function GetPlayerTradeMoney() return G.mine or 0 end
ERR_TRADE_COMPLETE = "Trade complete."
function G.trade(gold, done, back)
  G.fire("TRADE_SHOW"); G.theirs, G.mine = gold * 10000, (back or 0) * 10000
  G.fire("TRADE_ACCEPT_UPDATE", 0, 1); G.theirs = 0; G.fire("TRADE_CLOSED")
  G.fire("UI_INFO_MESSAGE", 1, done and ERR_TRADE_COMPLETE or "Trade cancelled.")
end
function IsActivityLockedForCustomText() return G.locked or false end
Enum = { LFGEntryPlaystyle = { None = 0 }, LFGEntryGeneralPlaystyle = { FunRelaxed = 2 }, LFGEntryVoiceMode = { None = 0 } }
C_UnitAuras = { GetPlayerAuraBySpellID = function(id) return id == G.aura and {} or nil end }
C_Timer = { After = function(s, f) table.insert(G.timers, { at = G.now + s, f = f }) end }
function G.advance(s)
  local stop = G.now + s
  while true do
    local k
    for i, t in ipairs(G.timers) do if t.at <= stop and (not k or t.at < G.timers[k].at) then k = i end end
    if not k then break end
    local t = table.remove(G.timers, k); G.now = t.at; t.f()
  end
  G.now = stop
end
C_LFGList = {
  HasActiveEntryInfo = function() return G.entry ~= nil end,
  GetActiveEntryInfo = function() return G.entry end,
  GetAvailableActivities = function() return { 1, 2, 3, 4 } end,
  GetActivityInfoTable = function(id) return ({
    { mapID = 564, difficultyID = 4, maxNumPlayers = 40 }, { mapID = 564, difficultyID = 33, maxNumPlayers = G.max },
    { mapID = 603, difficultyID = 33, maxNumPlayers = 30 }, { mapID = 720, difficultyID = 33, maxNumPlayers = 30 }, { mapID = 2769, maxNumPlayers = 30 } })[id] end,
  GetApplicants = function() local r = {}; for id in pairs(G.apps) do r[#r + 1] = id end; table.sort(r); return r end,
  GetApplicantInfo = function(id) return G.apps[id] end,
  GetNumInvitedApplicantMembers = function() local n = 0; for _, a in pairs(G.apps) do if a.applicationStatus == "invited" then n = n + a.numMembers end end return n end,
  InviteApplicant = function(id) if G.needclick("InviteApplicant()") then return end; G.click = false; G.apps[id].applicationStatus = "invited"; log("invite " .. id) end,
  CreateListing = function(d) assert(G.click); G.data = d; log("list " .. d.activityIDs[1]); return true end,
  RemoveListing = function() assert(G.click); G.entry = nil; log("unlist"); G.fire("LFG_LIST_ACTIVE_ENTRY_UPDATE") end,
  SetEntryTitle = function() log("title") end,
}
C_PartyInfo = { ConvertToRaid = function() if G.strict and G.needclick("ConvertToRaid()") then return end; G.raid = true; log("raid") end,
  LeaveParty = function() log("leave " .. G.now); G.members, G.raid = 1, false; G.fire("GROUP_ROSTER_UPDATE") end }
C_QuestLog = { GetLogIndexForQuestID = function(q) return G.quest and q or nil end, IsQuestFlaggedCompleted = function() return true end,
  IsPushableQuest = function() return true end, SetSelectedQuest = function() end }
function QuestLogPushQuest(i) log("share " .. i) end
C_ChatInfo = { InChatMessagingLockdown = function() return G.lock end,
  SendChatMessage = function(m, c) table.insert(G.chat, { m, c, G.now }) end }
function G.press(text)
  for _, f in ipairs(G.frames) do if f.scripts.OnClick and f.shown and f.enabled and f.text:find(text, 1, true) then
    G.click = true; f.scripts.OnClick(f, "LeftButton", true); if f.attrs.type then f.scripts.OnClick(f, "LeftButton", false) end; G.click = false; return true end end
  return false
end
function G.join(n) G.members = G.members + n; for id, a in pairs(G.apps) do if a.applicationStatus == "invited" then G.apps[id] = nil end end; G.fire("GROUP_ROSTER_UPDATE") end
function G.apply(id, n) G.apps[id] = { applicationStatus = "applied", numMembers = n or 1 }; G.fire("LFG_LIST_APPLICANT_LIST_UPDATED") end
function G.listed(auto) G.entry = { autoAccept = auto, activityIDs = G.data and G.data.activityIDs or { 2 } }; G.fire("LFG_LIST_ACTIVE_ENTRY_UPDATE", true) end
'''
TEXT = "Thank you for joining this skip raid, tips are appreciated and welcomed on Blue"

def game(**kw):
    lua = LuaRuntime()
    lua.execute(MOCK)
    G = lua.globals().G
    for k, v in kw.items(): G[k] = v
    lua.eval("function(s) return assert(loadstring(s, 'Core'))('TimewalkSkip') end")(CORE)
    G.fire("ADDON_LOADED", "TimewalkSkip"); G.fire("PLAYER_ENTERING_WORLD")
    lua.globals().TimewalkSkip_Toggle()
    return lua, G

log = lambda G: list(G.log.values())
said = lambda G: " | ".join(G.printed.values())

def start(G, auto=False, name="TW Black Temple skip"):
    G.name = name
    assert G.press("1. List"); G.listed(auto)

def test_whole_run():
    lua, G = game(); start(G)
    assert G.data.isAutoAccept is True and list(G.data.activityIDs.values()) == [2]
    G.apply(1); assert G.press("Accept applicants (1)"); assert log(G)[-1] == "invite 1"
    G.join(1); assert "raid" in log(G)
    for i in range(2, 40): G.apply(i)
    for _ in range(45): G.press("Accept applicants")
    assert sum(x.startswith("invite") for x in log(G)) == 29   # 30 with the leader, nobody over it
    G.join(28); assert G.members == 30 and "sound" in log(G)
    assert G.press("2. "); assert log(G)[-2:] == ["unlist", "share 47523"]
    G.inst = "raid"; G.fire("PLAYER_ENTERING_WORLD")
    assert G.press("4. Blue"); G.advance(60)
    assert [tuple(c.values()) for c in G.chat.values()] == [(TEXT, "RAID_WARNING", t) for t in (0, 10, 20)]
    assert not any(x.startswith("leave") for x in log(G))      # leaving is its own button
    assert G.press("5. Leave"); assert log(G)[-1].startswith("leave")

def test_leaving_ends_the_thank_you():
    lua, G = game(members=5, raid=True, inst="raid"); G.press("4. Blue"); G.press("5. Leave"); G.advance(60)
    assert len(G.chat) == 1 and sum(x.startswith("leave") for x in log(G)) == 1

def test_seconds_between_messages():
    lua, G = game(members=5, raid=True, inst="raid")
    box = [f for f in G.frames.values() if f.text == "10"][0]
    for typed, used in (("3", 3), ("", 10), ("0", 10), ("999", 600)):
        G.chat = lua.table(); G.now = 0
        box.text = typed; G.press("4. Blue"); G.advance(2000)     # typed, never confirmed with Enter
        assert [c[3] for c in G.chat.values()] == [0, used, 2 * used], typed

def test_chat_buttons():
    lua, G = game(members=3)
    sent = lambda: [tuple(c.values())[:2] for c in G.chat.values()]
    assert G.press("Share quest text"); G.raid = True; assert G.press("Goodbye")
    assert sent() == [("Welcome all, when group is full I will share the quest :)", "RAID_WARNING"),
                      ("Thank you so much for joining and for the tips :) Bye.", "RAID_WARNING")]
    assert not any(x.startswith("leave") for x in log(G))
    G.lock = True; G.press("Goodbye"); G.lock = False; G.members = 1; G.press("Goodbye"); assert len(sent()) == 2

def test_old_typo_is_replaced():
    lua, G = game(); lua.globals().TimewalkSkipDB.message = TEXT.replace("appreciated", "appriciated")
    G.fire("ADDON_LOADED", "TimewalkSkip"); assert lua.globals().TimewalkSkipDB.message == TEXT

def test_marker_button():
    lua, G = game()
    b = [f for f in G.frames.values() if f.text and "4. Blue" in f.text][0]
    assert (b.attrs.type, b.attrs.unit, b.attrs.marker, b.attrs.action) == ("raidtarget", "player", 6, "set")

def test_name_must_be_typed():
    lua, G = game(); G.name = "Black Temple skip"
    G.press("1. List"); assert log(G) == [] and "Type the group name" in said(G)

def test_accept_button_is_always_there():
    lua, G = game()
    button = [f for f in G.frames.values() if f.text == "Accept applicants (0)"][0]
    assert button.shown and not button.enabled
    start(G); G.apply(1, 3); G.apply(2)
    assert not any("invite" in x for x in log(G)) and button.enabled
    assert G.press("Accept applicants (2)"); assert log(G)[-1] == "invite 1"
    assert G.press("Accept applicants (1)"); assert log(G)[-1] == "invite 2"

def test_full_party_becomes_a_raid_by_click():
    lua, G = game(strict=True, members=5); start(G); G.apply(1)
    assert "raid" not in log(G)
    G.press("Accept applicants"); assert log(G)[-1] == "raid"
    G.press("Accept applicants"); assert log(G)[-1] == "invite 1"

def test_listing_survives_a_reload():
    for activity, taken in ((3, True), (5, False)):       # Ulduar, and a listing that is no skip raid
        lua, G = game(entry=None)
        G.data = lua.table(activityIDs=lua.table(activity)); G.listed(False); G.apply(1)
        assert G.press("Accept applicants (1)") is taken
        assert (lua.globals().TimewalkSkipDB.raid == 2) is taken

def test_game_removes_full_listing():
    lua, G = game(max=10); start(G); G.members, G.raid, G.entry = 10, True, None
    G.fire("LFG_LIST_ACTIVE_ENTRY_UPDATE"); assert log(G)[-1] == "share 47523"

def test_stop_keeps_you_in():
    lua, G = game(members=5, raid=True, inst="raid"); G.press("4. Blue"); G.advance(11)
    assert G.press("Stop"); G.advance(60)
    assert len(G.chat) == 2 and not any(x.startswith("leave") for x in log(G))

def test_waits_out_a_boss_fight():
    lua, G = game(members=5, raid=True, inst="raid", lock=True); G.press("4. Blue"); G.advance(20)
    assert len(G.chat) == 0; G.lock = False; G.advance(60); assert len(G.chat) == 3

def test_outside_the_raid_nothing_is_sent():
    lua, G = game(members=5, raid=True); G.press("4. Blue"); G.advance(60)
    assert len(G.chat) == 0 and "leave" not in " ".join(log(G))

def test_missing_quest_and_week():
    lua, G = game(aura=335149, quest=False); start(G, name="tw ulduar SKIP"); G.join(2)
    G.press("2. "); assert "already finished" in said(G) and "Ulduar" in said(G)

def test_copy_moves_on_to_the_name_box():
    lua, G = game(); assert G.press("Copy")
    assert G.focus.text == "TW Black Temple skip" and G.focus.shown
    copy = G.focus; copy.scripts.OnKeyDown(copy, "C"); G.advance(1)
    assert not copy.shown and lua.eval("G.focus == LFGListFrame.EntryCreation.Name")

def tips(lua): return lua.globals().TimewalkSkipDB.tips // 10000

def test_tips():
    lua, G = game(members=5, raid=True, inst="raid", map=564)
    G.trade(500, True); G.trade(300, False); G.trade(100, True, 40)
    assert tips(lua) == 560 and "Tip from Payer: 500g" in said(G)
    G.inst, G.map = "none", 0; start(G); G.trade(50, True)
    assert tips(lua) == 610                     # goes on over the next run
    G.fire("ADDON_LOADED", "TimewalkSkip"); assert tips(lua) == 610   # and a reload
    assert G.press("Reset tips"); assert tips(lua) == 0

def test_trades_elsewhere_are_not_tips():
    lua, G = game(members=5, raid=True, inst="raid", map=9999); G.trade(500, True); assert tips(lua) == 0

def test_name_box_goes_back():
    lua, G = game(); ec = lua.globals().LFGListFrame.EntryCreation
    home = lambda: lua.eval("LFGListFrame.EntryCreation.Name.parent == LFGListFrame.EntryCreation")
    assert not home()
    ec.Show(ec); assert home()
    assert list(ec.Name.points[1].values()) == ["TOPLEFT", 5, -5]

if __name__ == "__main__":
    for n, f in list(globals().items()):
        if n.startswith("test_"): f(); print("ok", n)
