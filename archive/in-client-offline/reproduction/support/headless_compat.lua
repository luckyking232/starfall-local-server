local M = {}

function M.patch_table_data(TableData)
  -- Extracted client configs are split into BaseXxxPartN.lua. The official
  -- battle server gets premerged tables, so TableData skips part loading when
  -- IsBattleServer=true. For local headless replay we restore on-demand loading.
  function TableData.GetConfig(id, tableName, noPrint)
    local config = TableData.GetTable(tableName)
    if not config then return nil end

    if config[id] == nil and config.step then
      local minId, maxId = config.minId, config.maxId
      if id >= minId and id <= maxId then
        local index = math.floor((id - minId) / config.step)
        config.requiredSplitTable = config.requiredSplitTable or {}
        if config.requiredSplitTable[index] == nil then
          local childTableName = tableName .. "Part" .. index
          local ok = pcall(require, childTableName)
          if ok then
            local child = _G[childTableName]
            if child then
              for k, v in pairs(child) do config[k] = v end
            end
            _G[childTableName] = nil
            package.loaded[childTableName] = nil
            config.requiredSplitTable[index] = 1
          end
        end
      end
    end
    return config[id]
  end
end

return M
