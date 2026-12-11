local host, work = ...
local function write(name, bytes)
  local stream = assert(io.open(work .. "/" .. name, "wb"))
  assert(stream:write(bytes))
  assert(stream:close())
end

local function quote(value)
  return '"' .. value:gsub('[%z\1-\31\\"]', function(char)
    if char == '\\' or char == '"' then return '\\' .. char end
    return ('\\u%04x'):format(char:byte())
  end) .. '"'
end

local function json(value)
  local kind = type(value)
  if kind == 'string' then return quote(value) end
  if kind == 'boolean' then return tostring(value) end
  if kind == 'number' then
    if math.type(value) == 'integer' then return ('%d'):format(value) end
    assert(value == value and value > -math.huge and value < math.huge)
    return ('%.17g'):format(value)
  end
  assert(kind == 'table', kind)
  local length, count, dense, parts = #value, 0, true, {}
  for key in pairs(value) do
    count = count + 1
    if math.type(key) ~= 'integer' or key < 1 or key > length then dense = false end
  end
  if dense and count == length then
    for index = 1, length do parts[index] = json(value[index]) end
    return '[' .. table.concat(parts, ',') .. ']'
  end
  for key, field in pairs(value) do parts[#parts + 1] = quote(tostring(key)) .. ':' .. json(field) end
  table.sort(parts)
  return '{' .. table.concat(parts, ',') .. '}'
end

local proto = assert(loadfile(host .. '/Proto.lua', 'b', {setmetatable = setmetatable}))()
local Parser = dofile('outputs/game-source-134405/Protoc.lua')
local codec, protoc = dofile('tests/lua/music_host_pb.lua')(Parser)
assert(protoc:load(proto.Schema))
write('original.Proto.Schema.proto', proto.Schema)
write('original.FileDescriptorProto.json', json(Parser.new():parse(proto.Schema, 'arena-original.proto')) .. '\n')
