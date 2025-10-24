-- urls.lua
local Views = require("views")

local function register_routes(app, models)
    local User = models.User
    local Post = models.Post
    
    -- HTML Routes
    app:route("/", function(request)
        return Views.home(request, Post, User)
    end)
    
    app:route("/users", function(request)
        return Views.users(request, User)
    end)
    
    -- API Routes
    app:route("/api/posts", function(request)
        return Views.api_posts(request, Post, User)
    end)
    
    app:route("/api/users", function(request)
        return Views.api_users(request, User)
    end)
    
    app:route("/api/health", function(request)
        return Views.health_check(request)
    end)
    
    -- Note: For parametric routes like /api/posts/:id, you'd need to enhance
    -- the routing system in microflask.lua. For now, these are commented out.
    -- Future enhancement: pattern matching routes
    
    -- app:route("/api/posts/:id", function(request)
    --     local post_id = request.params.id
    --     return Views.api_post_detail(request, Post, User, post_id)
    -- end)
    
    -- app:route("/api/users/:id", function(request)
    --     local user_id = request.params.id
    --     return Views.api_user_detail(request, User, user_id)
    -- end)
end

return {
    register = register_routes
}
