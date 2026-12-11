local function copy(value)
  if type(value) ~= "table" then return value end
  local result = {}
  for key, field in pairs(value) do result[key] = copy(field) end
  return result
end

local function integer(value)
  if type(value) == "number" and math.type(value) == "integer" then return value end
  if type(value) ~= "string" or not value:match("^%d+$") then return end
  local parsed = tonumber(value)
  if math.type(parsed) == "integer" and tostring(parsed) == value then return parsed end
end

local function same(left, right)
  if type(left) ~= "table" or type(right) ~= "table" then return left == right end
  for key, value in pairs(left) do
    if not same(value, right[key]) then return false end
  end
  for key in pairs(right) do
    if left[key] == nil then return false end
  end
  return true
end

local function default(value)
  if value == nil or value == false or value == "" or value == 0 then return true end
  if type(value) ~= "table" then return false end
  for key, field in pairs(value) do
    if type(key) == "number" or not default(field) then return false end
  end
  return true
end

local function equivalent(left, right)
  if left == nil then return default(right) end
  if right == nil then return default(left) end
  if type(left) ~= "table" or type(right) ~= "table" then return left == right end
  for key, value in pairs(left) do
    if not equivalent(value, right[key]) then return false end
  end
  for key, value in pairs(right) do
    if left[key] == nil and not default(value) then return false end
  end
  return true
end

local function checksum(text)
  local hash = 2166136261
  for i = 1, #text do hash = ((hash ~ text:byte(i)) * 16777619) & 0xffffffff end
  return hash
end

local function pack(bytes)
  return (bytes:gsub(".", function(c) return ("%02x"):format(c:byte()) end))
end

local function unpackHex(record, label)
  assert(record.schemaVersion == 1 and record.bytesEncoding == "hex"
    and type(record.storedData) == "string" and integer(record.byteLength) and record.byteLength > 0
    and record.byteLength == #record.storedData / 2 and not record.storedData:find("[^0-9a-f]"),
    label .. "战报载荷损坏")
  local bytes = record.storedData:gsub("..", function(pair) return string.char(tonumber(pair, 16)) end)
  assert(checksum(bytes) == record.checksum, label .. "战报校验值不符")
  return bytes
end

local function formation(input, current, rules, cleanup)
  local config, getConfig, map, label = rules.config, rules.getConfig, rules.map, rules.label
  assert(type(input) == "table", "缺少" .. label .. "编队")
  local player = config(current.actor.level, "BasePlayerLevelUp")
  local roleSites, buildSites, cards, items = {}, {}, {}, {}
  local cardPositions, buildPositions, selected, usedPositions = {}, {}, {}, {}
  for index, pos in ipairs(map.role_site) do roleSites[pos] = map.role_site_type[index] end
  for _, pos in ipairs(map.building_site or {}) do buildSites[pos] = true end
  for _, card in ipairs(current.cardList or {}) do cards[assert(integer(card.cardUid))] = card end
  for _, item in ipairs(current.items or {}) do items[assert(integer(item.itemUid))] = item end

  local function editorPos(pos)
    assert(integer(pos) and pos > 0 and pos % 100 >= 1 and pos % 100 <= map.size[2]
      and pos // 100 >= 1 and pos // 100 <= map.size[1], label .. "编队站位无效")
    if not rules.defense then return pos end
    return (map.size[1] + 1 - pos // 100) * 100 + pos % 100
  end

  local function place(uid, pos)
    assert(not usedPositions[pos] and not cardPositions[uid] and not buildPositions[uid], label .. "编队位置或实体重复")
    usedPositions[pos] = true
  end

  local count, leader = 0, input.leaderCardId or 0
  local hasLeader = leader == 0
  assert(type(input.cardUid2Pos or {}) == "table" and type(input.buildUid2Pos or {}) == "table",
    label .. "编队站位需要原映射")
  for rawUid, pos in pairs(input.cardUid2Pos or {}) do
    local uid = integer(rawUid)
    local card = uid and cards[uid]
    if card or not cleanup then
      assert(card and integer(card.uin) == integer(current.actor.uin), label .. "编队卡牌不在当前存档")
      local job = config(card.cardId, "BaseCard").type
      local mask = roleSites[editorPos(pos)]
      assert(mask and integer(job) and job >= 1 and mask & (1 << (job - 1)) ~= 0, label .. "编队职业站位无效")
      place(uid, pos)
      cardPositions[uid], selected[uid] = pos, job
      count = count + 1
      if card.cardId == leader then hasLeader = true end
    end
  end
  assert(count <= math.min(player.arrange_num, rules.roleLimit or player.arrange_num), label .. "编队超过当前上阵卡数")
  assert(hasLeader or cleanup, label .. "编队队长必须已上阵")

  local cost, buildings = 0, {}
  for rawUid, pos in pairs(input.buildUid2Pos or {}) do
    local uid = integer(rawUid)
    local item = uid and items[uid]
    local descriptor = item and getConfig(item.itemId, "BaseItem")
    if descriptor and descriptor.type == 302 and integer(item.uin) == integer(current.actor.uin) and item.count > 0
        and (not item.expireStamp or item.expireStamp == 0 or item.expireStamp > rules.now()) then
      local building = config(tonumber(descriptor.effect_value), "BaseBuilding")
      if rules.buildingAllowed then rules.buildingAllowed(building) end
      assert(buildSites[editorPos(pos)], label .. "建筑站位无效")
      place(uid, pos)
      cost = cost + building.cost
      buildPositions[uid], buildings[uid] = pos, building
    elseif not cleanup then
      error(label .. "建筑不在当前存档库存", 0)
    end
  end
  assert(cost <= player.cost_num, label .. "建筑超过当前费用限制")

  local orders, jobs = {}, {}
  local function array(value)
    if value == nil then return {} end
    assert(type(value) == "table", label .. "总攻顺序需要原数组")
    local count = 0
    for key in pairs(value) do
      assert(integer(key) and type(key) == "number" and key >= 1 and key <= #value, label .. "总攻顺序数组无效")
      count = count + 1
    end
    assert(count == #value, label .. "总攻顺序数组有缺项")
    return value
  end
  for _, order in ipairs(array(input.burstOrderSetting)) do
    assert(type(order) == "table", label .. "总攻职业顺序无效")
    local job = integer(order.job)
    assert(job and job >= 1 and job <= 5 and not jobs[job], label .. "总攻职业顺序无效")
    jobs[job] = true
    local list, seen = {}, {}
    for _, rawUid in ipairs(array(order.cardList)) do
      local uid = integer(rawUid)
      if uid and selected[uid] or not cleanup then
        assert(uid and selected[uid] == job and not seen[uid], label .. "总攻引用的卡牌或职业无效")
        seen[uid] = true
        list[#list + 1] = uid
      end
    end
    orders[#orders + 1] = {job = job, cardList = list}
  end
  table.sort(orders, function(left, right) return left.job < right.job end)
  local snapshot = {cardUid2Pos = cardPositions, buildUid2Pos = buildPositions,
    leaderCardId = hasLeader and leader or 0, burstOrderSetting = orders}
  return snapshot, cards, buildings, count
end


local function checkedEncode(codec, name, body, allowEmpty, label)
  local bytes = codec.encode(name, body)
  assert(type(bytes) == "string" and (allowEmpty or #bytes > 0), label .. "协议编码失败：" .. name)
  local roundtrip = codec.decode(name, bytes)
  assert(type(roundtrip) == "table" and equivalent(body, roundtrip), label .. "协议往返不一致：" .. name)
  return bytes, roundtrip
end

return {copy = copy, integer = integer, same = same, equivalent = equivalent, checksum = checksum,
  pack = pack, unpack_hex = unpackHex, formation = formation, checked_encode = checkedEncode}
