-- views.lua
local Response = require("microflask").Response

local Views = {}

-- Helper to render base HTML wrapper
local function render_html(body, title)
    title = title or "Blog"
    return string.format([[
        <!DOCTYPE html>
        <html lang="en">
        <head>
            <meta charset="UTF-8">
            <meta name="viewport" content="width=device-width, initial-scale=1.0">
            <title>%s</title>
            <style>
                * { box-sizing: border-box; }
                body { 
                    font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
                    max-width: 900px; 
                    margin: 0 auto;
                    padding: 20px;
                    background: #f5f5f5;
                    color: #333;
                    line-height: 1.6;
                }
                header {
                    background: white;
                    padding: 20px;
                    border-radius: 8px;
                    box-shadow: 0 2px 4px rgba(0,0,0,0.1);
                    margin-bottom: 20px;
                }
                nav { margin-top: 15px; }
                nav a { 
                    color: #0066cc; 
                    text-decoration: none;
                    margin-right: 15px;
                    padding: 5px 10px;
                    border-radius: 4px;
                    transition: background 0.2s;
                }
                nav a:hover { 
                    background: #f0f0f0;
                }
                .content {
                    background: white;
                    padding: 30px;
                    border-radius: 8px;
                    box-shadow: 0 2px 4px rgba(0,0,0,0.1);
                }
                .post { 
                    border-left: 4px solid #0066cc;
                    padding: 20px;
                    margin: 20px 0;
                    background: #f9f9f9;
                    border-radius: 4px;
                }
                .post h3 { 
                    margin-top: 0;
                    color: #0066cc;
                }
                .post-meta {
                    color: #666;
                    font-size: 0.9em;
                    margin-top: 10px;
                }
                .user-card {
                    background: #f9f9f9;
                    border: 1px solid #ddd;
                    padding: 20px;
                    margin: 15px 0;
                    border-radius: 6px;
                }
                .user-card h3 {
                    margin-top: 0;
                    color: #333;
                }
                .user-posts {
                    margin-top: 15px;
                    padding-left: 20px;
                }
                .user-posts li {
                    margin: 8px 0;
                    color: #666;
                }
                h1 { 
                    color: #222;
                    margin-top: 0;
                }
                h2 { 
                    color: #444;
                    border-bottom: 2px solid #0066cc;
                    padding-bottom: 10px;
                }
                .badge {
                    background: #0066cc;
                    color: white;
                    padding: 3px 8px;
                    border-radius: 12px;
                    font-size: 0.85em;
                    margin-left: 10px;
                }
            </style>
        </head>
        <body>
            <header>
                <h1>📝 MicroFlask Blog</h1>
                <nav>
                    <a href="/">Home</a>
                    <a href="/users">Users</a>
                    <a href="/api/posts">API Posts</a>
                    <a href="/api/users">API Users</a>
                    <a href="/api/health">Health Check</a>
                </nav>
            </header>
            <div class="content">
                %s
            </div>
        </body>
        </html>
    ]], title, body)
end

-- Home page view
function Views.home(request, Post, User)
    local posts = Post:all()
    local html = {"<h2>Recent Posts</h2>"}
    
    if #posts == 0 then
        table.insert(html, "<p>No posts yet. Start writing!</p>")
    else
        for _, post in ipairs(posts) do
            local author = post:author()
            table.insert(html, string.format([[
                <div class="post">
                    <h3>%s</h3>
                    <p>%s</p>
                    <div class="post-meta">
                        By <strong>%s</strong>
                        %s
                    </div>
                </div>
            ]], 
                post.title, 
                post.body, 
                author and author.name or "Unknown",
                post.created_at and ("• " .. post.created_at) or ""
            ))
        end
    end
    
    return Response.new(render_html(table.concat(html, "\n"), "Home"))
end

-- Users list view
function Views.users(request, User)
    local users = User:all()
    local html = {"<h2>👥 All Users</h2>"}
    
    if #users == 0 then
        table.insert(html, "<p>No users found.</p>")
    else
        for _, user in ipairs(users) do
            local posts = user:posts()
            local post_count = #posts
            
            table.insert(html, string.format([[
                <div class="user-card">
                    <h3>%s <span class="badge">%d posts</span></h3>
                    <p>📧 %s</p>
            ]], user.name, post_count, user.email))
            
            if post_count > 0 then
                table.insert(html, '<div class="user-posts"><strong>Posts:</strong><ul>')
                for _, post in ipairs(posts) do
                    table.insert(html, string.format("<li>%s</li>", post.title))
                end
                table.insert(html, "</ul></div>")
            end
            
            table.insert(html, "</div>")
        end
    end
    
    return Response.new(render_html(table.concat(html, "\n"), "Users"))
end

-- API: Get all posts
function Views.api_posts(request, Post, User)
    local posts = Post:all()
    local post_data = {}
    
    for _, post in ipairs(posts) do
        local author = post:author()
        table.insert(post_data, {
            id = post.id,
            title = post.title,
            body = post.body,
            created_at = post.created_at,
            author = author and {
                id = author.id,
                name = author.name,
                email = author.email
            } or nil
        })
    end
    
    return Response.json({
        success = true,
        count = #post_data,
        data = post_data
    })
end

-- API: Get all users
function Views.api_users(request, User)
    local users = User:all()
    local user_data = {}
    
    for _, user in ipairs(users) do
        local posts = user:posts()
        local post_titles = {}
        for _, post in ipairs(posts) do
            table.insert(post_titles, post.title)
        end
        
        table.insert(user_data, {
            id = user.id,
            name = user.name,
            email = user.email,
            created_at = user.created_at,
            posts = post_titles,
            post_count = #posts
        })
    end
    
    return Response.json({
        success = true,
        count = #user_data,
        data = user_data
    })
end

-- API: Health check
function Views.health_check(request)
    return Response.json({
        status = "healthy",
        timestamp = os.time(),
        date = os.date("%Y-%m-%d %H:%M:%S"),
        database = "connected",
        version = "1.0.0"
    })
end

-- API: Get single post by ID (example of parametric route handling)
function Views.api_post_detail(request, Post, User, post_id)
    local post = Post:find(tonumber(post_id))
    
    if not post then
        return Response.json({
            success = false,
            error = "Post not found"
        }, 404)
    end
    
    local author = post:author()
    
    return Response.json({
        success = true,
        data = {
            id = post.id,
            title = post.title,
            body = post.body,
            created_at = post.created_at,
            author = author and {
                id = author.id,
                name = author.name,
                email = author.email
            } or nil
        }
    })
end

-- API: Get single user by ID
function Views.api_user_detail(request, User, user_id)
    local user = User:find(tonumber(user_id))
    
    if not user then
        return Response.json({
            success = false,
            error = "User not found"
        }, 404)
    end
    
    local posts = user:posts()
    local post_data = {}
    for _, post in ipairs(posts) do
        table.insert(post_data, {
            id = post.id,
            title = post.title,
            body = post.body,
            created_at = post.created_at
        })
    end
    
    return Response.json({
        success = true,
        data = {
            id = user.id,
            name = user.name,
            email = user.email,
            created_at = user.created_at,
            posts = post_data,
            post_count = #posts
        }
    })
end

return Views
