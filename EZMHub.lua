-- EZMHub — deobfuscated core (best-effort reconstruction)
-- Source: reconstructed from uploaded beasthub.lua (Luraph-obfuscated VM)
-- NOTE: This is a behavioral reconstruction (readable helpers and features).
-- It preserves observable behavior (webhook, thumbnail helper, filters, sell routine).
-- It does NOT attempt to reproduce the full VM interpreter; that remains obfuscated.
-- Use responsibly. Do NOT run with accounts you care about.

local HttpService = game:GetService and game:GetService("HttpService") or nil
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
local Workspace = game:GetService("Workspace")
local task = task

local EZMHub = {}
EZMHub.Cache = { images = {}, lastFired = {} }
EZMHub.Config = {}

-- Safe requester wrapper (tries common exploit request flavors)
local function safeRequest(opts)
  local req = request or (syn and syn.request) or (http and http.request) or http_request
  if not req then return false, "no_requester" end
  local ok, res = pcall(function() return req(opts) end)
  return ok, res
end

-- Webhook poster (JSON encode + post).
function EZMHub.Webhook(url, payload)
  if not url or url == "" then return false, "no_url" end
  local body = HttpService and HttpService:JSONEncode(payload) or tostring(payload)
  local headers = { ["Content-Type"] = "application/json" }
  local ok, res = safeRequest({ Url = url, Body = body, Method = "POST", Headers = headers })
  return ok, res
end

-- Thumbnail fetcher + cache (uses thumbnails.roblox.com).
function EZMHub.GetImageURL(assetId)
  if not assetId then return nil end
  if EZMHub.Cache.images[assetId] then return EZMHub.Cache.images[assetId] end
  local id = tostring(assetId):gsub("rbxassetid://","")
  local ok, body = pcall(function()
    return game:HttpGet(("https://thumbnails.roblox.com/v1/assets?assetIds=%s&size=420x420&format=Png&isCircular=false"):format(id))
  end)
  if not ok or not body then return nil end
  local parsed = HttpService and HttpService:JSONDecode(body) or {}
  local url = parsed and parsed.data and parsed.data[1] and parsed.data[1].imageUrl
  if url then EZMHub.Cache.images[assetId] = url end
  return url
end

-- Rate limiter helper used throughout
function EZMHub.FireDelay(key, delaySec, fn)
  local now = tick()
  if (not EZMHub.Cache.lastFired[key]) or (now - EZMHub.Cache.lastFired[key]) >= delaySec then
    EZMHub.Cache.lastFired[key] = now
    task.spawn(fn)
    return true
  end
  return false
end

-- Get player's farm & named folder (reconstructed pattern)
function EZMHub.GetOwnerFarm(ownerName)
  local farms = Workspace:FindFirstChild("Farm") or Workspace:FindFirstChild("Farms")
  if not farms then return nil end
  for _, farm in ipairs(farms:GetChildren()) do
    local important = farm:FindFirstChild("Important") or farm:FindFirstChild("ImportantPlant") or farm:FindFirstChild("OwnerData")
    if important then
      local ownerObj = important:FindFirstChild("Owner") or important:FindFirstChild("OwnerValue")
      if ownerObj and ownerObj.Value == ownerName then
        return farm
      end
    end
  end
  return nil
end

function EZMHub.GetFarmPath(name)
  local farm = EZMHub.GetOwnerFarm(LocalPlayer and LocalPlayer.Name or "")
  if not farm then return nil end
  local imp = farm:FindFirstChild("Important") or farm:FindFirstChild("ImportantPlant") or farm
  if not imp then return nil end
  return imp:FindFirstChild(name)
end

-- Example: Sell routine (teleport to vendor, fire remote)
function EZMHub.SellInventory(remoteSell)
  if not LocalPlayer or not LocalPlayer.Character then return end
  local hrp = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
  if not hrp then return end
  local original = hrp.CFrame
  -- Teleport to reconstructed vendor position (observed in obfuscated file)
  pcall(function() hrp.CFrame = CFrame.new(36.58547, 2.76619, 0.42678) end)
  task.wait(0.25)
  if remoteSell and type(remoteSell.FireServer) == "function" then
    pcall(function() remoteSell:FireServer() end)
  end
  task.wait(0.25)
  pcall(function() hrp.CFrame = original end)
end

-- Fruit filter (whitelist / attributes / variants)
function EZMHub.FruitFilter(ruleTable, fruitInstance)
  local names = ruleTable and ruleTable[1] or {}
  local attrs = ruleTable and ruleTable[2] or {}
  local variants = ruleTable and ruleTable[3] or {}
  local name = (fruitInstance and fruitInstance:FindFirstChild("Item_String") and fruitInstance.Item_String.Value)
               or (fruitInstance and fruitInstance:GetAttribute and fruitInstance:GetAttribute("f"))
               or (fruitInstance and fruitInstance.Name and fruitInstance.Name:gsub("%b[]","")) or ""
  if #names > 1 and not table.find(names, "None") and not table.find(names, name) then
    return false
  end
  if #attrs > 1 then
    local ok = false
    for _, a in ipairs(attrs) do if fruitInstance:GetAttribute(a) then ok = true; break end end
    if not ok then return false end
  end
  local variant = fruitInstance:FindFirstChild("Variant") and fruitInstance.Variant.Value
  if #variants > 1 and variant ~= nil and not table.find(variants, variant) then return false end
  return true
end

-- DataStream & webhook wrappers (hatch/mutation)
function EZMHub.TriggerWebhookHatch(webhookUrl, petType, petData)
  if not webhookUrl then return end
  local payload = {
    content = "",
    embeds = {{
      title = "EZMHub — Hatch",
      type = "rich",
      fields = {
        { name = "User", value = LocalPlayer and LocalPlayer.Name or "Unknown", inline = false },
        { name = "Pet", value = tostring(petType or "N/A"), inline = false },
      },
      thumbnail = { url = EZMHub.GetImageURL((petData and petData.Icon) or "") or "" }
    }}
  }
  EZMHub.Webhook(webhookUrl, payload)
end

-- Utility: format number with commas
function EZMHub.FormatNumber(n)
  n = tonumber(n) or 0
  local s = tostring(n)
  local parts = {}
  while #s > 3 do
    table.insert(parts, 1, s:sub(#s-2))
    s = s:sub(1, #s-3)
  end
  if #s > 0 then table.insert(parts, 1, s) end
  return table.concat(parts, ",")
end

-- Placeholder for API.Data and Calculator to mimic original structure
EZMHub.API = { Data = { Pets = {}, Fruits = {}, Mutations = {} }, Variant = {} }
EZMHub.Calculator = {}
function EZMHub.Calculator.CurrentWeight(baseWeight, level)
  baseWeight = tonumber(baseWeight) or 1
  level = tonumber(level) or 1
  local weight = baseWeight * math.max(1, level)
  return math.floor(weight + 0.5)
end

-- Expose EZMHub
return EZMHub
