-- app.lua
local MicroFlask = require("solena")
local Models = require("models")
local urls = require("urls")
local Middleware = MicroFlask.Middleware

-- Configuration
local config = {
    -- Database configuration (change as needed)
    -- SQLite: "sqlite:///blog.db"
    -- MySQL: "mysql://user:password@localhost:3306/blog_db"
    -- PostgreSQL: "postgresql://user:password@localhost:5432/blog_db"
    database = "sqlite:///blog.db",
    
    -- Server configuration
    port = 5050,
    workers = 1,  -- For future multi-threading support
    
    -- Middleware configuration
    enable_cors = true,
    enable_csrf = false,  -- Set to true for production with forms
    enable_logging = true,
}
print("app being created")
-- Initialize app
print(config.database)
print(MicroFlask)
local app = MicroFlask.new("BlogApp", config)

-- Connect to database
print("[App] Connecting to database...")
print("Type of config.database:", type(config.database))
print("Value of config.database:", config.database)
app:connect_db(config.database)

-- Setup models
print("[App] Setting up models...")
local models = Models.setup(app)
local User = models.User
local Post = models.Post

-- Run migrations
print("[App] Running migrations...")
app:make_migrations()

-- Seed database with initial data
Models.seed(User, Post)

-- Setup middleware
if config.enable_logging then
    app:use(Middleware.logger())
end

if config.enable_cors then
    app:use(Middleware.cors({
        origin = "*",
        methods = "GET, POST, PUT, DELETE, OPTIONS",
        headers = "Content-Type, Authorization, X-CSRF-Token"
    }))
end

if config.enable_csrf then
    app:use(Middleware.csrf())
end

-- Register routes
print("[App] Registering routes...")
urls.register(app, models)

-- Print startup information
print("\n" .. string.rep("=", 60))
print("  MicroFlask Blog Application")
print(string.rep("=", 60))
print(string.format("  Database: %s", config.database))
print(string.format("  Port: %d", config.port))
print("")
print("  HTML Endpoints:")
print(string.format("    - Home:  http://localhost:%d/", config.port))
print(string.format("    - Users: http://localhost:%d/users", config.port))
print("")
print("  API Endpoints:")
print(string.format("    - GET  /api/posts  - List all posts", config.port))
print(string.format("    - GET  /api/users  - List all users", config.port))
print(string.format("    - GET  /api/health - Health check", config.port))
print("")
print("  Middleware:")
print(string.format("    - CORS:   %s", config.enable_cors and "enabled" or "disabled"))
print(string.format("    - CSRF:   %s", config.enable_csrf and "enabled" or "disabled"))
print(string.format("    - Logger: %s", config.enable_logging and "enabled" or "disabled"))
print(string.rep("=", 60) .. "\n")

-- Start server
app:run(config.port, config.workers)
