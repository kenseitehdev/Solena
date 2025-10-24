local luasql = require("lsqlite3complete")
local MicroFlask = {}

-- ==================== ORM / Model System ====================

local Model = {}
Model.__index = Model

function Model:extend(table_name)
    local M = {}
    setmetatable(M, self)
    M.__index = M
    M.table_name = table_name
    M.db = nil
    M.fields = {}
    return M
end

function Model:field(name, field_type, options)
    options = options or {}
    self.fields[name] = {
        type = field_type,
        required = options.required or false,
        unique = options.unique or false,
        default = options.default,
        max_length = options.max_length,
        foreign_key = options.foreign_key
    }
    return self
end

function Model:new(attrs)
    local instance = {}
    setmetatable(instance, self)
    for k, v in pairs(attrs or {}) do
        instance[k] = v
    end
    return instance
end

function Model:save()
    if not self.db then error("[MicroFlask ORM] No database connection") end
    
    local fields = {}
    local values = {}
    local placeholders = {}
    
    for k, v in pairs(self) do
        if k ~= "db" and type(v) ~= "function" then
            table.insert(fields, k)
            table.insert(values, v)
            table.insert(placeholders, "?")
        end
    end
    
    if self.id then
        local set_clause = {}
        for _, field in ipairs(fields) do
            if field ~= "id" then
                table.insert(set_clause, field .. "=?")
            end
        end
        local sql = string.format("UPDATE %s SET %s WHERE id=?", 
                                  self.table_name, 
                                  table.concat(set_clause, ", "))
        local update_values = {}
        for _, field in ipairs(fields) do
            if field ~= "id" then
                table.insert(update_values, self[field])
            end
        end
        table.insert(update_values, self.id)
        self.db:execute(sql, update_values)
    else
        local sql = string.format("INSERT INTO %s (%s) VALUES (%s)",
                                  self.table_name,
                                  table.concat(fields, ", "),
                                  table.concat(placeholders, ", "))
        local result = self.db:execute(sql, values)
        self.id = self.db:last_insert_id()
    end
    return self
end

function Model:delete()
    if not self.id then return false end
    local sql = string.format("DELETE FROM %s WHERE id=?", self.table_name)
    self.db:execute(sql, {self.id})
    return true
end

function Model:find(id)
    if not self.db then error("[MicroFlask ORM] No database connection") end
    local sql = string.format("SELECT * FROM %s WHERE id=? LIMIT 1", self.table_name)
    local rows = self.db:query(sql, {id})
    if rows and #rows > 0 then
        return self:new(rows[1])
    end
    return nil
end

function Model:all()
    if not self.db then error("[MicroFlask ORM] No database connection") end
    local sql = string.format("SELECT * FROM %s", self.table_name)
    local rows = self.db:query(sql)
    local results = {}
    for _, row in ipairs(rows or {}) do
        table.insert(results, self:new(row))
    end
    return results
end

function Model:where(conditions)
    if not self.db then error("[MicroFlask ORM] No database connection") end
    local clauses = {}
    local values = {}
    
    for k, v in pairs(conditions) do
        table.insert(clauses, k .. "=?")
        table.insert(values, v)
    end
    
    local sql = string.format("SELECT * FROM %s WHERE %s", 
                             self.table_name, 
                             table.concat(clauses, " AND "))
    local rows = self.db:query(sql, values)
    local results = {}
    for _, row in ipairs(rows or {}) do
        table.insert(results, self:new(row))
    end
    return results
end

function Model:create(attrs)
    local instance = self:new(attrs)
    return instance:save()
end

function Model:get_or_create(conditions, defaults)
    local existing = self:where(conditions)
    if existing and #existing > 0 then
        return existing[1], false
    end
    
    local attrs = {}
    for k, v in pairs(conditions) do
        attrs[k] = v
    end
    for k, v in pairs(defaults or {}) do
        attrs[k] = v
    end
    
    return self:create(attrs), true
end

-- ==================== Database Connection ====================

local DB = {}
DB.__index = DB

function DB.connect(connection_string)
    local db = {}
    setmetatable(db, DB)
    
    local driver, connection_info = string.match(connection_string,"^(%a+):///*(.+)$")
    print("driver "..driver)
    print("connection info")
    print(connection_info)
    if driver == "sqlite" or driver == "sqlite3" then
        local ok, luasql = pcall(require, "luasql.sqlite3")
        if ok then
            db.env = luasql.sqlite3()
            db.conn = db.env:connect(connection_info)
            db.driver = "sqlite"
        else
            error("[MicroFlask DB] SQLite support not available. Install: luarocks install luasql-sqlite3")
        end
    elseif driver == "mysql" then
        local ok, luasql = pcall(require, "luasql.mysql")
        if ok then
            local user, pass, host, port, database = connection_info:match("([^:]+):([^@]+)@([^:]+):?(%d*)/(.+)")
            port = port and tonumber(port) or 3306
            
            db.env = luasql.mysql()
            db.conn = db.env:connect(database, user, pass, host, port)
            db.driver = "mysql"
        else
            error("[MicroFlask DB] MySQL support not available. Install: luarocks install luasql-mysql")
        end
    elseif driver == "postgres" or driver == "postgresql" then
        local ok, luasql = pcall(require, "luasql.postgres")
        if ok then
            local user, pass, host, port, database = connection_info:match("([^:]+):([^@]+)@([^:]+):?(%d*)/(.+)")
            port = port and tonumber(port) or 5432
            
            db.env = luasql.postgres()
            db.conn = db.env:connect(database, user, pass, host, port)
            db.driver = "postgres"
        else
            error("[MicroFlask DB] PostgreSQL support not available. Install: luarocks install luasql-postgres")
        end
    else
        error("[MicroFlask DB] Unsupported database driver: " .. tostring(driver))
    end
    
    return db
end

function DB:query(sql, params)
    if params and #params > 0 then
        local escaped_sql = sql
        for i, v in ipairs(params) do
            local escaped_val
            if type(v) == "string" then
                escaped_val = "'" .. v:gsub("'", "''") .. "'"
            elseif type(v) == "number" then
                escaped_val = tostring(v)
            elseif v == nil then
                escaped_val = "NULL"
            else
                escaped_val = "'" .. tostring(v):gsub("'", "''") .. "'"
            end
            escaped_sql = escaped_sql:gsub("?", escaped_val, 1)
        end
        sql = escaped_sql
    end
    
    local cursor = self.conn:execute(sql)
    local rows = {}
    if cursor and type(cursor) == "userdata" then
        local row = cursor:fetch({}, "a")
        while row do
            table.insert(rows, row)
            row = cursor:fetch({}, "a")
        end
        cursor:close()
    end
    return rows
end

function DB:execute(sql, params)
    if params and #params > 0 then
        local escaped_sql = sql
        for i, v in ipairs(params) do
            local escaped_val
            if type(v) == "string" then
                escaped_val = "'" .. v:gsub("'", "''") .. "'"
            elseif type(v) == "number" then
                escaped_val = tostring(v)
            elseif v == nil then
                escaped_val = "NULL"
            else
                escaped_val = "'" .. tostring(v):gsub("'", "''") .. "'"
            end
            escaped_sql = escaped_sql:gsub("?", escaped_val, 1)
        end
        sql = escaped_sql
    end
    
    return self.conn:execute(sql)
end

function DB:last_insert_id()
    if self.driver == "sqlite" then
        local cursor = self.conn:execute("SELECT last_insert_rowid()")
        local id = cursor:fetch()
        cursor:close()
        return tonumber(id)
    elseif self.driver == "mysql" then
        local cursor = self.conn:execute("SELECT LAST_INSERT_ID()")
        local id = cursor:fetch()
        cursor:close()
        return tonumber(id)
    elseif self.driver == "postgres" then
        return nil
    end
    return nil
end

function DB:table_exists(table_name)
    local sql
    if self.driver == "sqlite" then
        sql = string.format("SELECT name FROM sqlite_master WHERE type='table' AND name='%s'", table_name)
    elseif self.driver == "mysql" then
        sql = string.format("SHOW TABLES LIKE '%s'", table_name)
    elseif self.driver == "postgres" then
        sql = string.format("SELECT tablename FROM pg_tables WHERE tablename='%s'", table_name)
    end
    
    local result = self:query(sql)
    return result and #result > 0
end

function DB:column_exists(table_name, column_name)
    local sql
    if self.driver == "sqlite" then
        sql = string.format("PRAGMA table_info(%s)", table_name)
        local result = self:query(sql)
        for _, row in ipairs(result or {}) do
            if row.name == column_name then
                return true
            end
        end
        return false
    elseif self.driver == "mysql" then
        sql = string.format("SHOW COLUMNS FROM %s LIKE '%s'", table_name, column_name)
    elseif self.driver == "postgres" then
        sql = string.format(
            "SELECT column_name FROM information_schema.columns WHERE table_name='%s' AND column_name='%s'",
            table_name, column_name
        )
    end
    
    local result = self:query(sql)
    return result and #result > 0
end

function DB:close()
    if self.conn then self.conn:close() end
    if self.env then self.env:close() end
end

-- ==================== Migration System ====================

local Migration = {}

function Migration.make_migrations(app)
    print("[MicroFlask] Generating migrations...")
    
    for model_name, model in pairs(app.models) do
        local table_name = model.table_name
        
        if not app.db:table_exists(table_name) then
            print(string.format("[Migration] Creating table: %s", table_name))
            Migration.create_table(app.db, model)
        else
            for field_name, field_def in pairs(model.fields) do
                if not app.db:column_exists(table_name, field_name) then
                    print(string.format("[Migration] Adding column: %s.%s", table_name, field_name))
                    Migration.add_column(app.db, table_name, field_name, field_def)
                end
            end
        end
    end
    
    print("[MicroFlask] Migrations complete")
end

function Migration.create_table(db, model)
    local columns = {"id INTEGER PRIMARY KEY"}
    
    if db.driver == "mysql" then
        columns = {"id INT AUTO_INCREMENT PRIMARY KEY"}
    elseif db.driver == "postgres" then
        columns = {"id SERIAL PRIMARY KEY"}
    end
    
    for field_name, field_def in pairs(model.fields) do
        if field_name ~= "id" then
            local col_sql = Migration.get_column_sql(db, field_name, field_def)
            table.insert(columns, col_sql)
        end
    end
    
    local sql = string.format("CREATE TABLE %s (%s)", model.table_name, table.concat(columns, ", "))
    db:execute(sql)
end

function Migration.add_column(db, table_name, field_name, field_def)
    local col_sql = Migration.get_column_sql(db, field_name, field_def)
    local sql = string.format("ALTER TABLE %s ADD COLUMN %s", table_name, col_sql)
    db:execute(sql)
end

function Migration.get_column_sql(db, field_name, field_def)
    local type_map = {
        sqlite = {
            string = "TEXT",
            integer = "INTEGER",
            float = "REAL",
            boolean = "INTEGER",
            text = "TEXT",
            datetime = "TEXT"
        },
        mysql = {
            string = "VARCHAR(255)",
            integer = "INT",
            float = "FLOAT",
            boolean = "TINYINT(1)",
            text = "TEXT",
            datetime = "DATETIME"
        },
        postgres = {
            string = "VARCHAR(255)",
            integer = "INTEGER",
            float = "REAL",
            boolean = "BOOLEAN",
            text = "TEXT",
            datetime = "TIMESTAMP"
        }
    }
    
    local db_type = type_map[db.driver] or type_map.sqlite
    local col_type = db_type[field_def.type] or "TEXT"
    
    if field_def.max_length and db.driver ~= "sqlite" then
        col_type = string.format("VARCHAR(%d)", field_def.max_length)
    end
    
    local constraints = {}
    if field_def.required then
        table.insert(constraints, "NOT NULL")
    end
    if field_def.unique then
        table.insert(constraints, "UNIQUE")
    end
    
    return string.format("%s %s %s", field_name, col_type, table.concat(constraints, " "))
end

-- ==================== Response Object ====================

local Response = {}
Response.__index = Response

function Response.new(body, status, headers)
    local self = setmetatable({}, Response)
    self.body = body or ""
    self.status = status or 200
    self.headers = headers or {}
    self.headers["Content-Type"] = self.headers["Content-Type"] or "text/html; charset=utf-8"
    return self
end

function Response.json(data, status)
    local json_str
    if type(data) == "table" then
        local function encode(val)
            local t = type(val)
            if t == "string" then
                return '"' .. val:gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", "\\r"):gsub("\t", "\\t") .. '"'
            elseif t == "number" or t == "boolean" then
                return tostring(val)
            elseif t == "table" then
                local is_array = #val > 0
                local parts = {}
                if is_array then
                    for i, v in ipairs(val) do
                        table.insert(parts, encode(v))
                    end
                    return "[" .. table.concat(parts, ",") .. "]"
                else
                    for k, v in pairs(val) do
                        table.insert(parts, encode(tostring(k)) .. ":" .. encode(v))
                    end
                    return "{" .. table.concat(parts, ",") .. "}"
                end
            elseif val == nil then
                return "null"
            end
            return '""'
        end
        json_str = encode(data)
    else
        json_str = tostring(data)
    end
    
    return Response.new(json_str, status or 200, {["Content-Type"] = "application/json"})
end

function Response.redirect(url, status)
    return Response.new("", status or 302, {["Location"] = url})
end

function Response:set_header(key, value)
    self.headers[key] = value
    return self
end

function Response:to_http()
    local status_text = {
        [200] = "OK", [201] = "Created", [204] = "No Content",
        [301] = "Moved Permanently", [302] = "Found", [304] = "Not Modified",
        [400] = "Bad Request", [401] = "Unauthorized", [403] = "Forbidden",
        [404] = "Not Found", [405] = "Method Not Allowed",
        [500] = "Internal Server Error", [502] = "Bad Gateway", [503] = "Service Unavailable"
    }
    
    local lines = {
        string.format("HTTP/1.1 %d %s\r\n", self.status, status_text[self.status] or "Unknown")
    }
    
    if not self.headers["Content-Length"] then
        self.headers["Content-Length"] = tostring(#self.body)
    end
    
    for key, value in pairs(self.headers) do
        table.insert(lines, string.format("%s: %s\r\n", key, value))
    end
    
    table.insert(lines, "\r\n")
    table.insert(lines, self.body)
    
    return table.concat(lines)
end

-- ==================== Template Engine ====================

local Template = {}

function Template.render(template_path, context, base_dir)
    base_dir = base_dir or "templates"
    local full_path = base_dir .. "/" .. template_path
    
    local file = io.open(full_path, "r")
    if not file then
        error("[MicroFlask] Template not found: " .. full_path)
    end
    
    local content = file:read("*all")
    file:close()
    
    if context then
        content = content:gsub("{{%s*([%w_.]+)%s*}}", function(key)
            local value = context
            for part in key:gmatch("[^.]+") do
                if type(value) == "table" then
                    value = value[part]
                else
                    return ""
                end
            end
            return tostring(value or "")
        end)
        
        content = content:gsub("{%%%s*for%s+(%w+)%s+in%s+([%w_.]+)%s*%%}(.-)({%%%s*endfor%s*%%})", function(item_name, list_name, body)
            local list = context
            for part in list_name:gmatch("[^.]+") do
                if type(list) == "table" then
                    list = list[part]
                else
                    return ""
                end
            end
            
            if type(list) ~= "table" then return "" end
            
            local result = {}
            for _, item in ipairs(list) do
                local item_content = body:gsub("{{%s*" .. item_name .. "%.([%w_]+)%s*}}", function(prop)
                    return tostring(item[prop] or "")
                end)
                item_content = item_content:gsub("{{%s*" .. item_name .. "%s*}}", function()
                    return tostring(item or "")
                end)
                table.insert(result, item_content)
            end
            return table.concat(result)
        end)
        
        content = content:gsub("{%%%s*if%s+([%w_.]+)%s*%%}(.-)({%%%s*endif%s*%%})", function(var_name, body)
            local value = context
            for part in var_name:gmatch("[^.]+") do
                if type(value) == "table" then
                    value = value[part]
                else
                    return ""
                end
            end
            
            if value and value ~= false and value ~= 0 and value ~= "" then
                return body
            end
            return ""
        end)
    end
    
    return content
end

-- ==================== Middleware ====================

local Middleware = {}

function Middleware.cors(options)
    options = options or {}
    local origin = options.origin or "*"
    local methods = options.methods or "GET, POST, PUT, DELETE, OPTIONS"
    local headers = options.headers or "Content-Type, Authorization"
    
    return function(request, response)
        response:set_header("Access-Control-Allow-Origin", origin)
        response:set_header("Access-Control-Allow-Methods", methods)
        response:set_header("Access-Control-Allow-Headers", headers)
        
        if request.method == "OPTIONS" then
            response.status = 204
            response.body = ""
            return response
        end
        
        return nil
    end
end

function Middleware.csrf()
    local tokens = {}
    
    return function(request, response)
        if request.method == "GET" then
            local token = tostring(os.time()) .. tostring(math.random(1000000))
            tokens[token] = true
            response:set_header("X-CSRF-Token", token)
            return nil
        elseif request.method == "POST" or request.method == "PUT" or request.method == "DELETE" then
            local token = request.headers["X-CSRF-Token"] or request.headers["x-csrf-token"]
            if not token or not tokens[token] then
                response.status = 403
                response.body = "CSRF token validation failed"
                return response
            end
            tokens[token] = nil
            return nil
        end
        return nil
    end
end

function Middleware.logger()
    return function(request, response)
        print(string.format("[%s] %s %s", os.date("%H:%M:%S"), request.method, request.path))
        return nil
    end
end

-- ==================== MicroFlask App ====================

function MicroFlask.new(name_val, config)
    print("new called")
    local self = {}
    print("self created")
    self.name = name_val
    print("self name" .. name_val)
    self.routes = {}
    self.db = nil
    self.models = {}
    self.middlewares = {}
    self.template_dir = "templates"
    config = config or {}
    
    -- FIX: This function MUST be attached to self
    function self:connect_db(connection_string)
        print("[MicroFlask] Connecting to:", connection_string)
        self.db = DB.connect(connection_string)
        print("[MicroFlask] Database connected successfully")
    end
    
    function self:model(name, table_name)
        local M = Model:extend(table_name or name)
        M.db = self.db
        self.models[name] = M
        return M
    end
    
    function self:use(middleware)
        table.insert(self.middlewares, middleware)
    end
    
    function self:render_template(template_path, context)
        return Template.render(template_path, context, self.template_dir)
    end
    
    function self:make_migrations()
        Migration.make_migrations(self)
    end
    
    function self:route(path_val, handler_val)
        local path_str
        if type(path_val) == "string" then
            path_str = path_val
        elseif type(path_val) == "table" and path_val.tag == "VAL_STR" then
            path_str = path_val.as.s.data
        else
            error("[MicroFlask] route path must be a string")
        end
        
        if type(handler_val) ~= "function" and 
           (type(handler_val) ~= "table" or 
            (handler_val.tag ~= "VAL_FUNC" and handler_val.tag ~= "VAL_CFUNC")) then
            error("[MicroFlask] route handler must be a function")
        end
        
        self.routes[path_str] = handler_val
    end
    
    local function call_handler(handler, request)
        if type(handler) == "function" then
            return handler(request)
        elseif handler.tag == "VAL_FUNC" then
            return handler.func(request)
        elseif handler.tag == "VAL_CFUNC" then
            return handler(nil, 0, {request})
        else
            error("[MicroFlask] invalid handler")
        end
    end
    
    local function parse_request(request_line, headers)
        local method, path = request_line:match("^(%S+)%s+(%S+)")
        return {
            method = method,
            path = path,
            headers = headers or {}
        }
    end
    
    function self:run(port, workers)
        port = port or 8080
        workers = workers or 1
        
        local name_str
        if type(self.name) == "string" then
            name_str = self.name
        elseif type(self.name) == "table" and self.name.tag == "VAL_STR" then
            name_str = self.name.as.s.data
        else
            name_str = tostring(self.name)
        end
        
        local socket_ok, socket = pcall(require, "socket")
        if not socket_ok then
            print("[MicroFlask] Error: LuaSocket not available")
            print("[MicroFlask] Install with: luarocks install luasocket")
            return
        end
        
        local server = socket.tcp()
        local ok, err = server:bind("*", port)
        if not ok then
            print("[MicroFlask] Failed to bind to port " .. port .. ": " .. tostring(err))
            return
        end
        
        server:listen(128)
        server:settimeout(0.01)
        
        print(string.format("[MicroFlask] %s running on http://localhost:%d", name_str, port))
        print(string.format("[MicroFlask] Workers: %d", workers))
        print("[MicroFlask] Press Ctrl+C to stop")
        
        local active_clients = {}
        
        while true do
            local client = server:accept()
            
            if client then
                client:settimeout(0.01)
                table.insert(active_clients, {
                    socket = client,
                    buffer = "",
                    headers_complete = false,
                    headers = {},
                    start_time = os.time()
                })
            end
            
            local i = 1
            while i <= #active_clients do
                local client_info = active_clients[i]
                local client = client_info.socket
                
                if os.time() - client_info.start_time > 30 then
                    client:close()
                    table.remove(active_clients, i)
                else
                    local line, err = client:receive()
                    
                    if line then
                        if not client_info.headers_complete then
                            if line == "" then
                                client_info.headers_complete = true
                                
                                local method, path = client_info.buffer:match("^(%S+)%s+(%S+)")
                                
                                if path then
                                    local request = parse_request(client_info.buffer, client_info.headers)
                                    local response = Response.new()
                                    
                                    local middleware_response = nil
                                    for _, middleware in ipairs(self.middlewares) do
                                        local result = middleware(request, response)
                                        if result then
                                            middleware_response = result
                                            break
                                        end
                                    end
                                    
                                    if middleware_response then
                                        client:send(middleware_response:to_http())
                                    else
                                        local handler = self.routes[path]
                                        
                                        if handler then
                                            local success, result = pcall(call_handler, handler, request)
                                            
                                            if success then
                                                if type(result) == "table" and result.to_http then
                                                    client:send(result:to_http())
                                                else
                                                    response.body = tostring(result or "")
                                                    client:send(response:to_http())
                                                end
                                            else
                                                response.status = 500
                                                response.body = "<html><body><h1>500 Internal Server Error</h1></body></html>"
                                                client:send(response:to_http())
                                                print("[MicroFlask] Error: " .. tostring(result))
                                            end
                                        else
                                            response.status = 404
                                            response.body = "<html><body><h1>404 Not Found</h1></body></html>"
                                            client:send(response:to_http())
                                        end
                                    end
                                end
                                
                                client:close()
                                table.remove(active_clients, i)
                                i = i - 1
                            else
                                if client_info.buffer == "" then
                                    client_info.buffer = line
                                else
                                    local key, value = line:match("^([^:]+):%s*(.+)$")
                                    if key then
                                        client_info.headers[key] = value
                                    end
                                end
                            end
                        end
                        i = i + 1
                    elseif err == "timeout" then
                        i = i + 1
                    else
                        client:close()
                        table.remove(active_clients, i)
                    end
                end
            end
        end
    end
    
    return self
end

MicroFlask.Response = Response
MicroFlask.Middleware = Middleware
MicroFlask.Model = Model

return MicroFlask
