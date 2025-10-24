# MicroFlask - Production-Ready Lua Web Framework

A lightweight, production-ready web framework for Lua inspired by Flask, featuring ORM, migrations, templating, and multi-database support.

## Features

- 🚀 **Production Ready**: Built for high concurrency with non-blocking I/O
- 🗄️ **Multi-Database Support**: SQLite, MySQL, PostgreSQL, and JSON
- 🔄 **ORM System**: Active Record pattern with relationships
- 📝 **Template Engine**: Jinja2-style templating with `{{ }}` and `{% %}`
- 🔧 **Migrations**: Automatic schema generation and updates
- 🛡️ **Middleware**: CORS, CSRF, logging, and custom middleware
- 🎯 **RESTful APIs**: Built-in JSON response handling
- 📦 **MVC Architecture**: Separated models, views, and URLs

## Installation

### Prerequisites

```bash
# Install LuaRocks if not already installed
# Ubuntu/Debian
sudo apt-get install luarocks

# macOS
brew install luarocks
```

### Required Dependencies

```bash
# Core dependencies
luarocks install luasocket

# Database drivers (install as needed)
luarocks install luasql-sqlite3    # For SQLite
luarocks install luasql-mysql      # For MySQL
luarocks install luasql-postgres   # For PostgreSQL
```

## Quick Start

### 1. Project Structure

```
your-project/
├── microflask.lua      # Framework core
├── app.lua            # Application entry point
├── models.lua         # Database models
├── views.lua          # View handlers
├── urls.lua           # URL routing
├── templates/         # Template files
│   └── posts.html
└── blog.db            # SQLite database (auto-created)
```

### 2. Run the Application

```bash
lua app.lua
```

Visit `http://localhost:5050` in your browser.

## Configuration

Edit `app.lua` to configure your application:

```lua
local config = {
    -- Database options
    database = "sqlite:///blog.db",                                    -- SQLite
    -- database = "mysql://user:password@localhost:3306/blog_db",     -- MySQL
    -- database = "postgresql://user:password@localhost:5432/blog_db", -- PostgreSQL
    
    port = 5050,
    workers = 1,
    
    enable_cors = true,
    enable_csrf = false,
    enable_logging = true,
}
```

## Defining Models

Models use an Active Record pattern with field definitions:

```lua
-- In models.lua
function Models.setup(app)
    local User = app:model("User", "users")
    User:field("name", "string", {required = true, max_length = 100})
    User:field("email", "string", {required = true, unique = true})
    User:field("created_at", "datetime")
    
    local Post = app:model("Post", "posts")
    Post:field("title", "string", {required = true})
    Post:field("body", "text")
    Post:field("user_id", "integer", {required = true})
    
    -- Define relationships
    function User:posts()
        return Post:where({user_id = self.id})
    end
    
    function Post:author()
        return User:find(self.user_id)
    end
    
    return {User = User, Post = Post}
end
```

### Field Types

- `string` - VARCHAR(255) / TEXT
- `integer` - INT / INTEGER
- `float` - FLOAT / REAL
- `boolean` - BOOLEAN / INTEGER
- `text` - TEXT (for long content)
- `datetime` - TIMESTAMP / TEXT

### Field Options

- `required` - NOT NULL constraint
- `unique` - UNIQUE constraint
- `max_length` - Maximum string length
- `default` - Default value

## Database Operations

### Create

```lua
local user = User:create({
    name = "Alice",
    email = "alice@example.com",
    created_at = os.date("%Y-%m-%d %H:%M:%S")
})
```

### Read

```lua
-- Find by ID
local user = User:find(1)

-- Get all records
local users = User:all()

-- Find with conditions
local posts = Post:where({user_id = 1})
```

### Update

```lua
local user = User:find(1)
user.name = "Alice Updated"
user:save()
```

### Delete

```lua
local user = User:find(1)
user:delete()
```

### Get or Create

Safely create records without duplicates:

```lua
local user, created = User:get_or_create(
    {email = "bob@example.com"},  -- Search conditions
    {name = "Bob"}                -- Additional fields if creating
)
```

## Migrations

MicroFlask automatically handles database schema:

```lua
-- Run migrations (automatically called in app.lua)
app:make_migrations()
```

The migration system:
- ✅ Creates tables if they don't exist
- ✅ Adds missing columns to existing tables
- ✅ Preserves existing data
- ✅ Supports all field types and constraints

## Routing

Define routes in `urls.lua`:

```lua
local function register_routes(app, models)
    app:route("/", function(request)
        return Views.home(request, models.Post, models.User)
    end)
    
    app:route("/api/posts", function(request)
        return Views.api_posts(request, models.Post, models.User)
    end)
end
```

## Views

Views handle the request/response logic:

```lua
-- In views.lua
function Views.home(request, Post, User)
    local posts = Post:all()
    -- Return HTML
    return Response.new(render_html(html_content))
end

function Views.api_posts(request, Post, User)
    local posts = Post:all()
    -- Return JSON
    return Response.json({
        success = true,
        data = posts
    })
end
```

## Templates

Templates use Jinja2-style syntax and live in the `templates/` directory:

```html
<!-- templates/posts.html -->
<h1>{{ title }}</h1>

{% if posts %}
  {% for post in posts %}
    <div class="post">
      <h2>{{ post.title }}</h2>
      <p>{{ post.body }}</p>
      <small>By {{ post.author }}</small>
    </div>
  {% endfor %}
{% endif %}
```

Use in views:

```lua
function Views.home(request)
    local html = app:render_template("posts.html", {
        title = "My Blog",
        posts = Post:all()
    })
    return Response.new(html)
end
```

### Template Syntax

- **Variables**: `{{ variable }}`, `{{ object.property }}`
- **Loops**: `{% for item in items %}...{% endfor %}`
- **Conditionals**: `{% if condition %}...{% endif %}`

## Middleware

### Built-in Middleware

```lua
-- CORS
app:use(Middleware.cors({
    origin = "*",
    methods = "GET, POST, PUT, DELETE, OPTIONS",
    headers = "Content-Type, Authorization"
}))

-- CSRF Protection
app:use(Middleware.csrf())

-- Request Logger
app:use(Middleware.logger())
```

### Custom Middleware

```lua
local function auth_middleware()
    return function(request, response)
        if not request.headers["Authorization"] then
            response.status = 401
            response.body = "Unauthorized"
            return response  -- Stop processing
        end
        return nil  -- Continue to next middleware/route
    end
end

app:use(auth_middleware())
```

## Response Types

### HTML Response

```lua
return Response.new("<h1>Hello World</h1>")
```

### JSON Response

```lua
return Response.json({
    success = true,
    message = "Operation successful",
    data = {id = 1, name = "Test"}
})
```

### Redirect

```lua
return Response.redirect("/home", 302)
```

### Custom Status Code

```lua
return Response.new("Not Found", 404)
return Response.json({error = "Bad Request"},
