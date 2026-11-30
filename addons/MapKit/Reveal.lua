-- 안 가 본 곳 보이기: 게임이 가 본 곳 지도 조각을 그린 뒤(MapExplorationPin:RefreshOverlays),
-- 같은 방식으로 나머지 조각(Data.lua 의 ns.Overlays)을 그 위에 덧그린다.
local _, ns = ...

local hooked = {}
-- 핀마다 우리가 만든 텍스처 목록. 블리자드 핀 표에 필드를 쓰지 않으려고 따로 둔다 (전투 중 차단 방지)
local pools = setmetatable({}, { __mode = "k" })

local function layerOf(pin, mapID)
  local layers = C_Map.GetMapArtLayers and C_Map.GetMapArtLayers(mapID)
  if not layers then return nil end
  local idx = 1
  local map = pin.GetMap and pin:GetMap()
  local canvas = map and map.GetCanvasContainer and map:GetCanvasContainer()
  if canvas and canvas.GetCurrentLayerIndex then
    local ok, v = pcall(canvas.GetCurrentLayerIndex, canvas)
    if ok and v then idx = v end
  end
  return layers[idx] or layers[1]
end

local function exploredSet(mapID)
  local set = {}
  local list = C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures and C_MapExplorationInfo.GetExploredMapTextures(mapID)
  for _, e in ipairs(list or {}) do
    set[e.offsetX .. ":" .. e.offsetY] = true
  end
  return set
end

-- 2의 거듭제곱 텍스처 파일 크기 (게임 코드와 같은 계산)
local function fileSize(px)
  local s = 16
  while s < px do s = s * 2 end
  return s
end

local function draw(pin)
  local pool = pools[pin]
  if not pool then
    pool = {}
    pools[pin] = pool
  end
  for _, t in ipairs(pool) do t:Hide() end
  if not ns.Enabled("reveal") then return end
  local map = pin.GetMap and pin:GetMap()
  local mapID = map and map:GetMapID()
  local data = mapID and ns.Overlays[mapID]
  if not data then return end
  local layer = layerOf(pin, mapID)
  if not layer then return end
  local TW, TH = layer.tileWidth or 256, layer.tileHeight or 256
  local explored = exploredSet(mapID)
  local r, g, b = 1, 1, 1
  if ns.Enabled("tint") then r, g, b = 0.6, 0.78, 1 end

  local n = 0
  for key, files in pairs(data) do
    local w, h, ox, oy = key:match("^(%d+):(%d+):(%d+):(%d+)$")
    w, h, ox, oy = tonumber(w), tonumber(h), tonumber(ox), tonumber(oy)
    if w and not explored[ox .. ":" .. oy] then
      local ids = {}
      for id in files:gmatch("%d+") do ids[#ids + 1] = tonumber(id) end
      local wide, tall = math.ceil(w / TW), math.ceil(h / TH)
      for j = 1, tall do
        local ph, fh = TH, TH
        if j == tall then
          ph = h % TH
          if ph == 0 then ph = TH end
          fh = fileSize(ph)
        end
        for k = 1, wide do
          local fid = ids[(j - 1) * wide + k]
          if fid then
            local pw, fw = TW, TW
            if k == wide then
              pw = w % TW
              if pw == 0 then pw = TW end
              fw = fileSize(pw)
            end
            n = n + 1
            local t = pool[n]
            if not t then
              local layer = "ARTWORK"
              local dp = pin.dataProvider
              if dp and dp.GetDrawLayer then
                local ok, l = pcall(dp.GetDrawLayer, dp)
                if ok and l then layer = l end
              end
              t = pin:CreateTexture(nil, layer)
              pool[n] = t
            end
            t:ClearAllPoints()
            t:SetSize(pw, ph)
            t:SetTexCoord(0, pw / fw, 0, ph / fh)
            t:SetPoint("TOPLEFT", ox + TW * (k - 1), -(oy + TH * (j - 1)))
            t:SetTexture(fid, nil, nil, "TRILINEAR")
            t:SetVertexColor(r, g, b)
            t:Show()
          end
        end
      end
    end
  end
end

local function hookPins()
  if not WorldMapFrame or not WorldMapFrame.EnumeratePinsByTemplate then return end
  for pin in WorldMapFrame:EnumeratePinsByTemplate("MapExplorationPinTemplate") do
    if not hooked[pin] and pin.RefreshOverlays then
      hooked[pin] = true
      hooksecurefunc(pin, "RefreshOverlays", draw)
    end
  end
end

function ns.RedrawReveal()
  hookPins()
  for pin in pairs(hooked) do draw(pin) end
end

function ns.HookReveal()
  hookPins()
  WorldMapFrame:HookScript("OnShow", ns.RedrawReveal)
end
