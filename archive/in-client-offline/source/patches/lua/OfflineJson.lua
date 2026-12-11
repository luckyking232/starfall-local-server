local M = {}

local byte = string.byte
local char = string.char
local floor = math.floor
local find = string.find
local sub = string.sub
local concat = table.concat

local QUOTE = byte('"')
local BACKSLASH = byte("\\")
local COMMA = byte(",")
local COLON = byte(":")
local OBJECT_END = byte("}")
local ARRAY_END = byte("]")
local ZERO = byte("0")
local NINE = byte("9")
local MINUS = byte("-")

local function fail(text, position, message)
  error(message .. "，位置 " .. tostring(position) .. "：" .. sub(text, math.max(1, position - 16), position + 16), 0)
end

local function whitespace(text, position)
  return text:match("^[ \t\r\n]*()", position)
end

local function utf8(codepoint)
  if codepoint < 128 then
    return char(codepoint)
  elseif codepoint < 2048 then
    return char(192 + floor(codepoint / 64), 128 + codepoint % 64)
  elseif codepoint < 65536 then
    return char(224 + floor(codepoint / 4096), 128 + floor(codepoint / 64) % 64, 128 + codepoint % 64)
  end
  return char(240 + floor(codepoint / 262144), 128 + floor(codepoint / 4096) % 64,
    128 + floor(codepoint / 64) % 64, 128 + codepoint % 64)
end

local escapes = {
  [byte('"')] = '"',
  [BACKSLASH] = "\\",
  [byte("/")] = "/",
  [byte("b")] = "\b",
  [byte("f")] = "\f",
  [byte("n")] = "\n",
  [byte("r")] = "\r",
  [byte("t")] = "\t",
}

local function stringValue(text, position)
  local cursor = position + 1
  local marker = find(text, '[\\"]', cursor)
  if not marker then
    fail(text, position, "JSON 字符串没有结束")
  end
  if byte(text, marker) == QUOTE then
    local part = sub(text, cursor, marker - 1)
    if find(part, "[%z\1-\31]") then
      fail(text, cursor, "JSON 字符串包含未转义控制字符")
    end
    return part, marker + 1
  end
  local parts = {}
  while marker do
    local part = sub(text, cursor, marker - 1)
    if find(part, "[%z\1-\31]") then
      fail(text, cursor, "JSON 字符串包含未转义控制字符")
    end
    parts[#parts + 1] = part
    local escape = byte(text, marker + 1)
    if escape == byte("u") then
      local digits = sub(text, marker + 2, marker + 5)
      if #digits ~= 4 or not digits:match("^%x%x%x%x$") then
        fail(text, marker, "JSON Unicode 转义无效")
      end
      local codepoint = tonumber(digits, 16)
      cursor = marker + 6
      if codepoint >= 55296 and codepoint <= 56319 then
        if sub(text, cursor, cursor + 1) ~= "\\u" then
          fail(text, marker, "JSON 缺少低位代理字符")
        end
        local lowDigits = sub(text, cursor + 2, cursor + 5)
        if #lowDigits ~= 4 or not lowDigits:match("^%x%x%x%x$") then
          fail(text, cursor, "JSON 低位代理字符无效")
        end
        local low = tonumber(lowDigits, 16)
        if low < 56320 or low > 57343 then
          fail(text, cursor, "JSON 低位代理字符无效")
        end
        codepoint = 65536 + (codepoint - 55296) * 1024 + low - 56320
        cursor = cursor + 6
      elseif codepoint >= 56320 and codepoint <= 57343 then
        fail(text, marker, "JSON 低位代理字符不能单独出现")
      end
      parts[#parts + 1] = utf8(codepoint)
    else
      local value = escapes[escape]
      if value == nil then
        fail(text, marker, "JSON 转义无效")
      end
      parts[#parts + 1] = value
      cursor = marker + 2
    end
    marker = find(text, '[\\"]', cursor)
    if marker and byte(text, marker) == QUOTE then
      local part = sub(text, cursor, marker - 1)
      if find(part, "[%z\1-\31]") then
        fail(text, cursor, "JSON 字符串包含未转义控制字符")
      end
      parts[#parts + 1] = part
      return concat(parts), marker + 1
    end
  end
  fail(text, position, "JSON 字符串没有结束")
end

local function numberValue(text, position)
  local cursor = position
  if byte(text, cursor) == MINUS then
    cursor = cursor + 1
  end
  local first = byte(text, cursor)
  if first == ZERO then
    cursor = cursor + 1
    local nextByte = byte(text, cursor)
    if nextByte and nextByte >= ZERO and nextByte <= NINE then
      fail(text, position, "JSON 数字有前导零")
    end
  elseif first and first >= byte("1") and first <= NINE then
    cursor = cursor + 1
    while true do
      local digit = byte(text, cursor)
      if not digit or digit < ZERO or digit > NINE then
        break
      end
      cursor = cursor + 1
    end
  else
    fail(text, position, "JSON 数字无效")
  end
  if byte(text, cursor) == byte(".") then
    cursor = cursor + 1
    local digit = byte(text, cursor)
    if not digit or digit < ZERO or digit > NINE then
      fail(text, position, "JSON 小数部分无效")
    end
    repeat
      cursor = cursor + 1
      digit = byte(text, cursor)
    until not digit or digit < ZERO or digit > NINE
  end
  local exponent = byte(text, cursor)
  if exponent == byte("e") or exponent == byte("E") then
    cursor = cursor + 1
    local sign = byte(text, cursor)
    if sign == byte("+") or sign == MINUS then
      cursor = cursor + 1
    end
    local digit = byte(text, cursor)
    if not digit or digit < ZERO or digit > NINE then
      fail(text, position, "JSON 指数部分无效")
    end
    repeat
      cursor = cursor + 1
      digit = byte(text, cursor)
    until not digit or digit < ZERO or digit > NINE
  end
  local value = tonumber(sub(text, position, cursor - 1))
  if value == nil then
    fail(text, position, "JSON 数字无法转换")
  end
  return value, cursor
end

local value

local function arrayValue(text, position)
  local result = {}
  local index = 1
  local cursor = whitespace(text, position + 1)
  if byte(text, cursor) == ARRAY_END then
    return result, cursor + 1
  end
  while true do
    result[index], cursor = value(text, cursor)
    index = index + 1
    cursor = whitespace(text, cursor)
    local separator = byte(text, cursor)
    if separator == ARRAY_END then
      return result, cursor + 1
    elseif separator ~= COMMA then
      fail(text, cursor, "JSON 数组缺少逗号或结束符")
    end
    cursor = whitespace(text, cursor + 1)
  end
end

local function objectValue(text, position)
  local result = {}
  local cursor = whitespace(text, position + 1)
  if byte(text, cursor) == OBJECT_END then
    return result, cursor + 1
  end
  while true do
    if byte(text, cursor) ~= QUOTE then
      fail(text, cursor, "JSON 对象键不是字符串")
    end
    local key
    key, cursor = stringValue(text, cursor)
    cursor = whitespace(text, cursor)
    if byte(text, cursor) ~= COLON then
      fail(text, cursor, "JSON 对象键缺少冒号")
    end
    cursor = whitespace(text, cursor + 1)
    result[key], cursor = value(text, cursor)
    cursor = whitespace(text, cursor)
    local separator = byte(text, cursor)
    if separator == OBJECT_END then
      return result, cursor + 1
    elseif separator ~= COMMA then
      fail(text, cursor, "JSON 对象缺少逗号或结束符")
    end
    cursor = whitespace(text, cursor + 1)
  end
end

value = function(text, position)
  position = whitespace(text, position)
  local current = byte(text, position)
  if current == QUOTE then
    return stringValue(text, position)
  elseif current == byte("{") then
    return objectValue(text, position)
  elseif current == byte("[") then
    return arrayValue(text, position)
  elseif sub(text, position, position + 3) == "true" then
    return true, position + 4
  elseif sub(text, position, position + 4) == "false" then
    return false, position + 5
  elseif sub(text, position, position + 3) == "null" then
    return nil, position + 4
  end
  return numberValue(text, position)
end

function M.decode(text)
  if type(text) ~= "string" then
    error("JSON 输入必须是字符串")
  end
  local result, position = value(text, 1)
  position = whitespace(text, position)
  if position <= #text then
    fail(text, position, "JSON 末尾有多余内容")
  end
  return result
end

return M
