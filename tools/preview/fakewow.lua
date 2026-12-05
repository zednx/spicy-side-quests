-- tools/preview/fakewow.lua: a permissive fake WoW API that records how things are drawn
-- (anchors, sizes, colours, textures, text), for tools/preview/scene.lua. Taken from Spicy Kill
-- Streaks' smoke test; any unknown method or global is a harmless stub.
local errors = {}
-- Any unknown method/field on a fake object is a function returning another fake object.
-- PREVIEW (tools/preview): the same fake API also records how things are drawn (anchors, sizes,
-- colours, textures, text) so tools/preview can lay the UI out in a browser. The setters below
-- only record; the getters that change answers (text widths, scale, alpha) do so in preview only.
local PREVIEW = rawget(_G, "PREVIEW")
OBJECTS = {}
local objectCount = 0
local function textWidth(self)
  local text = tostring(self.__text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "WW")
  local size = self.__fontSize or 12
  local factor = tostring(self.__font or ""):lower():find("bangers") and 0.42 or 0.55
  return #text * size * factor
end
-- (preview) a frame's size from its anchors when it has none of its own: two points across
local function anchoredSize(self, horizontal, depth)
  depth = (depth or 0) + 1
  if depth > 30 then return 0 end
  local own = horizontal and self.__w or self.__h
  if (horizontal and self.__wset) or (not horizontal and self.__hset) or self.__isRoot then return own end
  local lo, hi
  for _, p in ipairs(self.__points or {}) do
    local rel = p.rel
    if type(rel) == "string" then rel = rawget(_G, rel) end
    rel = rel or self.__parent
    local relSize = rel and anchoredSize(rel, horizontal, depth) or 0
    local a, b = horizontal and "LEFT" or "TOP", horizontal and "RIGHT" or "BOTTOM"
    local function at(pt) return pt:find(a) and 0 or pt:find(b) and relSize or relSize / 2 end
    local off = horizontal and (p.x or 0) or -(p.y or 0)
    local pos = at(p.relPoint or p.point) + off
    if p.point:find(a) then lo = { rel = rel, pos = pos } elseif p.point:find(b) then hi = { rel = rel, pos = pos } end
  end
  if lo and hi and lo.rel == hi.rel then return math.max(0, hi.pos - lo.pos) end
  return own
end
local function stub(name)
  objectCount = objectCount + 1
  local o = { __name = name, __scripts = {}, __shown = false, __w = 100, __h = 100, __id = objectCount, __points = {} }
  OBJECTS[#OBJECTS + 1] = o
  return setmetatable(o, { __call = function() return nil end, __index = function(t, k)
    -- recording, for tools/preview
    if k == "SetPoint" then return function(self, point, a, b, c, d)
      if type(a) == "number" then a, b, c, d = nil, nil, a, b end
      if type(b) == "number" then b, c, d = nil, b, c end
      table.insert(self.__points, { point = point, rel = a, relPoint = b or point, x = c or 0, y = d or 0 })
    end end
    if k == "ClearAllPoints" then return function(self) self.__points = {} end end
    if k == "SetAllPoints" then return function(self, rel)
      self.__points = { { point = "TOPLEFT", rel = rel, relPoint = "TOPLEFT", x = 0, y = 0 },
        { point = "BOTTOMRIGHT", rel = rel, relPoint = "BOTTOMRIGHT", x = 0, y = 0 } }
    end end
    if k == "SetScale" then return function(self, v) self.__scale = v end end
    if k == "SetAlpha" then return function(self, v) self.__alpha = v end end
    if k == "SetColorTexture" then return function(self, r, g, b, a) self.__color, self.__tex, self.__grad = { r, g, b, a or 1 }, nil, nil end end
    if k == "SetTexture" then return function(self, path) self.__tex, self.__color = path, nil end end
    if k == "SetVertexColor" then return function(self, r, g, b, a) self.__vc = { r, g, b, a or 1 } end end
    if k == "SetGradient" then return function(self, orient, c1, c2, ...)
      if type(c1) == "table" and type(c2) == "table" then self.__grad = { orient, c1, c2 } else error("old SetGradient") end
    end end
    if k == "SetBlendMode" then return function(self, v) self.__blend = v end end
    if k == "SetBackdrop" then return function(self, t) self.__backdrop = t end end
    if k == "SetBackdropColor" then return function(self, r, g, b, a) self.__bdc = { r, g, b, a or 1 } end end
    if k == "SetBackdropBorderColor" then return function(self, r, g, b, a) self.__bdb = { r, g, b, a or 1 } end end
    if k == "SetTextColor" then return function(self, r, g, b, a) self.__tc = { r, g, b, a or 1 } end end
    if k == "SetShadowOffset" then return function(self, x, y) self.__so = { x, y } end end
    if k == "SetJustifyH" then return function(self, v) self.__jh = v end end
    if k == "SetJustifyV" then return function(self, v) self.__jv = v end end
    if k == "SetWordWrap" then return function(self, v) self.__ww = v end end
    if k == "SetFrameLevel" then return function(self, v) self.__level = v end end
    if k == "SetFrameStrata" then return function(self, v) self.__strata = v end end
    if k == "SetDrawLayer" then return function(self, layer, sub) self.__layer, self.__sub = layer, sub end end
    if k == "AddMaskTexture" then return function(self) self.__round = true end end
    if k == "SetClipsChildren" then return function(self, v) self.__clip = v end end
    if k == "SetEnabled" then return function(self, v) self.__disabled = not v end end
    if k == "EnableMouse" then return function(self, v) self.__nomouse = not v end end
    if k == "SetRotation" then return function(self, v) self.__rot = v end end
    if k == "SetDesaturated" then return function(self, v) self.__desat = v and true or nil end end
    if k == "SetScrollChild" then return function(self, child) child.__scrollParent, self.__clip, self.__scrollChild = self, true, child end end
    if k == "SetVerticalScroll" then return function(self, v) self.__vscroll = v end end
    if PREVIEW then
      if k == "GetScale" then return function(self) return self.__scale or 1 end end
      if k == "GetAlpha" then return function(self) return self.__alpha or 1 end end
      if k == "GetFrameLevel" then return function(self) return self.__level or 1 end end
      if k == "GetStringWidth" or k == "GetTextWidth" or k == "GetUnboundedStringWidth" then return function(self) return textWidth(self) end end
      if k == "GetStringHeight" then return function(self)
        local size = self.__fontSize or 12
        local w = textWidth(self)
        local lines = (self.__wset and self.__w > 0 and self.__ww ~= false) and math.max(1, math.ceil(w / self.__w)) or 1
        return lines * size * 1.2
      end end
    end
    if k == "GetWidth" then return function(self) if PREVIEW then return anchoredSize(self, true) end return self.__w end end
    if k == "GetHeight" then return function(self) if PREVIEW then return anchoredSize(self, false) end return self.__h end end
    if k == "SetWidth" then return function(self, v) self.__w, self.__wset = v, true end end
    if k == "SetHeight" then return function(self, v) self.__h, self.__hset = v, true end end
    if k == "SetSize" then return function(self, w, h) self.__w, self.__h, self.__wset, self.__hset = w, h, true, true end end
    if k == "RegisterEvent" then return function(self, e) self.__events = self.__events or {}; self.__events[e] = true end end
    if k == "SetScript" then return function(self, n, f) self.__scripts[n] = f end end
    if k == "HookScript" then return function(self, n, f)
      local old = self.__scripts[n]
      self.__scripts[n] = old and function(...) old(...) f(...) end or f
    end end
    if k == "GetScript" then return function(self, n) return self.__scripts[n] end end
    if k == "Show" then return function(self) self.__shown, self.__hid = true, nil; if self.__scripts.OnShow then self.__scripts.OnShow(self) end end end
    if k == "Hide" then return function(self) self.__shown, self.__hid = false, true end end
    if k == "IsShown" or k == "IsVisible" then return function(self) return self.__shown end end
    if k == "SetShown" then return function(self, v) self.__shown = v and true or false; self.__hid = not v or nil end end
    if k == "GetText" then return function(self) return self.__text or "" end end
    -- (as in game: a font string without a font can't take text)
    if k == "SetText" then return function(self, v)
      if self.__name == "CreateFontString" and not self.__font and not self.__template then error("Font not set", 2) end
      self.__text = v
      if self.__name == "EditBox" and self.__scripts.OnTextChanged then self.__scripts.OnTextChanged(self, false) end
    end end
    if k == "SetFont" then return function(self, path, size, flags) self.__font, self.__fontSize, self.__flags = path, size, flags return true end end
    if k == "SetFontObject" then return function(self, o) self.__font = o end end
    if k == "GetCenter" then return function() return 500, 400 end end
    if k == "GetTop" then return function() return 450 end end
    if k == "GetBottom" then return function() return 350 end end
    if k == "GetLeft" then return function() return 0 end end
    if k == "GetRight" then return function() return 1000 end end
    if k == "GetEffectiveScale" or k == "GetScale" then return function() return 1 end end
    if k == "GetNumPoints" then return function() return 0 end end
    if k == "GetPoint" then return function() return "CENTER", nil, "CENTER", 0, 0 end end
    if k == "GetFrameLevel" then return function() return 1 end end
    if k == "GetStringWidth" or k == "GetStringHeight" or k == "GetTextWidth" then return function() return 10 end end
    if k == "IsMouseOver" then return function() return false end end
    if k == "GetFont" then return function() return "Fonts\\FRIZQT__.TTF", 12, "" end end
    if k == "GetObjectType" then return function() return "Frame" end end
    if k == "GetName" then return function(self) return self.__gname end end
    if k == "GetParent" then return function(self) return self.__parent or UIParent end end
    if k == "SetParent" then return function(self, p) self.__parent = p end end
    if k == "GetChildren" or k == "GetRegions" then return function() return end end
    if k == "GetVerticalScrollRange" or k == "GetVerticalScroll" then return function() return 0 end end
    if k == "GetValue" then return function(self) return self.__value or 0 end end
    if k == "SetValue" then return function(self, v) self.__value = v end end
    if k == "GetMinMaxValues" then return function() return 0, 1 end end
    if k == "GetChecked" then return function(self) return self.__checked end end
    if k == "IsEnabled" then return function() return true end end
    -- (preview) a button's state textures belong to it and fill it; only the normal one and,
    -- when checked, the checked one are drawn
    if k == "SetNormalTexture" or k == "SetPushedTexture" or k == "SetCheckedTexture" or k == "SetHighlightTexture" or k == "SetDisabledTexture" then
      return function(self, v)
        local t = self["Get" .. k:sub(4)](self)
        if type(v) == "string" then t.__tex, t.__color = v, nil end
      end
    end
    if k == "SetChecked" then return function(self, v)
      self.__checked = v
      local ct = rawget(self, "__GetCheckedTexture")
      if ct then ct.__hid = not v or nil end
    end end
    if k == "GetFontString" or k == "GetNormalTexture" or k == "GetHighlightTexture" or k == "GetPushedTexture" or k == "GetDisabledTexture" or k == "GetCheckedTexture" or k == "GetThumbTexture" or k == "GetFontObject" or k == "GetScrollChild" then
      return function(self)
        local t = self["__" .. k]
        if not t then
          t = stub(k)
          self["__" .. k] = t
          if k:match("Texture$") and k ~= "GetThumbTexture" then
            t.__name, t.__parent, t.__layer = "CreateTexture", self, k == "GetHighlightTexture" and "HIGHLIGHT" or "ARTWORK"
            t.__points = { { point = "TOPLEFT", relPoint = "TOPLEFT", x = 0, y = 0 }, { point = "BOTTOMRIGHT", relPoint = "BOTTOMRIGHT", x = 0, y = 0 } }
            if k == "GetPushedTexture" or k == "GetDisabledTexture" then t.__hid = true end
            if k == "GetCheckedTexture" then t.__hid = not self.__checked or nil end
          end
        end
        return t
      end end
    if type(k) == "string" and k:match("^Create") then return function(self, ...) local c = stub(k); c.__parent = self; if k == "CreateFontString" then c.__template = select(3, ...) end; if k == "CreateTexture" or k == "CreateFontString" then c.__layer = select(2, ...); c.__sub = select(4, ...) end; if k == "CreateFontString" then FONTSTRINGS[#FONTSTRINGS + 1] = c end; return c end end
    if type(k) == "string" and k:match("^%u") then return function() end end
    return nil
  end })
end
-- globals
setmetatable(_G, { __index = function(t, k)
  if type(k) == "string" and (k:match("^%u") or k:match("^C_")) and not k:match("^Lib") and not k:match("^Ace") and not k:match("^SpicySideQuests") then
    local v = stub(k); rawset(t, k, v); return v
  end
end })
UIParent = stub("UIParent"); Minimap = stub("Minimap"); WorldFrame = stub("WorldFrame")
UIParent.__w, UIParent.__h, UIParent.__wset, UIParent.__hset, UIParent.__isRoot = 1366, 768, true, true, true
CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a or 1 } end
GameTooltip = stub("GameTooltip")
ALLFRAMES = {}
FONTSTRINGS = {} -- every font string made, to find text shown on screen
-- Forget the text shown so far (button labels stay, to find the buttons by)
function clearShown()
  for _, f in ipairs(FONTSTRINGS) do if not (f.__parent and f.__parent.__scripts.OnClick) then f.__text = nil end end
end
function CreateFrame(kind, name, parent) local f = stub(kind); f.__gname = name; f.__parent = parent; if name then rawset(_G, name, f) end ALLFRAMES[#ALLFRAMES + 1] = f return f end
function CreateFont(n) local f = stub("Font"); rawset(_G, n, f); return f end
issecretvalue = nil
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
table.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
UISpecialFrames = {}; tinsert = table.insert; tremove = table.remove; wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
strsplit = function(sep, s, n) local out = {} for part in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = part end return unpack(out) end
string.split = function(sep, s) return strsplit(sep, s) end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
strlower, strupper, strsub, strmatch, strfind, strlen, strrep, format, gsub = string.lower, string.upper, string.sub, string.match, string.find, string.len, string.rep, string.format, string.gsub
floor, ceil, abs, min, max, sqrt = math.floor, math.ceil, math.abs, math.min, math.max, math.sqrt
atan2 = math.atan2
date = os.date; time = os.time
GetTime = function() return os.clock() end
GetLocale = function() return "enUS" end
GetBuildInfo = function() return "1.60.1", "12345", "", 16001 end
UnitName = function() return "Tester" end
RegionalUniqueNamesEnabled = function() return false end
UnitNameUnmodified = function() return "Tester" end
UnitFactionGroup = function() return "Horde", "Horde" end
UnitSex = function() return 2 end
GetRealmName = function() return "Realm" end
UnitRace = function() return "Orc", "Orc" end
UnitClass = function() return "Warrior", "WARRIOR" end
GetCurrentRegion = function() return 1 end
GetCurrentRegionName = function() return "US" end
UnitGUID = function() return "Player-1-0001" end
UnitLevel = function() return 60 end
UnitExists = function() return false end
IsInInstance = function() return false, "none" end
IsInGuild = function() return true end
GetGuildInfo = function() return "Spice Guild" end
IsShiftKeyDown = function() return false end
IsInGroup = function() return false end
IsInRaid = function() return false end
GetCursorPosition = function() return 600, 500 end
PlaySoundFile = function() return true end
PlaySound = function() return true end
SendChatMessage = function() end
Screenshot = function() end
hooksecurefunc = function() end
geterrorhandler = function() return function(e) errors[#errors + 1] = tostring(e) .. "\n" .. debug.traceback("", 2) end end
securecallfunction = function(f, ...) return f(...) end
-- WoW's xpcall passes extra arguments on (Lua 5.1's does not)
do
  local xp = xpcall
  xpcall = function(f, handler, ...)
    local args, n = { ... }, select("#", ...)
    return xp(function() return f(unpack(args, 1, n)) end, handler)
  end
end
-- Timers queue up; runTimers() runs the ones waiting (new ones wait for the next call)
local timerQueue = {}
C_Timer = { After = function(_, fn) timerQueue[#timerQueue + 1] = fn end, NewTicker = function() return stub("ticker") end }
local function runTimers()
  local due = timerQueue
  timerQueue = {}
  for _, fn in ipairs(due) do fn() end
end
C_ChatInfo = { RegisterAddonMessagePrefix = function() return true end, SendAddonMessage = function() return true end }
Settings = nil
SlashCmdList = {}
local printed = {}
print = function(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring(select(i, ...)) end printed[#printed + 1] = table.concat(t, " ") end


return { stub = stub, runTimers = runTimers }
