-- models.lua
local Models = {}

function Models.setup(app)
    -- Define User model
    local User = app:model("User", "users")
    User:field("name", "string", {required = true, max_length = 100})
    User:field("email", "string", {required = true, unique = true, max_length = 255})
    User:field("created_at", "datetime")
    
    -- Define Post model
    local Post = app:model("Post", "posts")
    Post:field("title", "string", {required = true, max_length = 255})
    Post:field("body", "text")
    Post:field("user_id", "integer", {required = true})
    Post:field("created_at", "datetime")
    
    -- User methods
    function User:posts()
        return Post:where({user_id = self.id})
    end
    
    function User:post_count()
        return #self:posts()
    end
    
    -- Post methods
    function Post:author()
        return User:find(self.user_id)
    end
    
    -- Store models for export
    Models.User = User
    Models.Post = Post
    
    return Models
end

function Models.seed(User, Post)
    -- Check if data already exists
    if #User:all() > 0 then 
        print("[App] Database already seeded, skipping...")
        return 
    end
    
    print("[App] Seeding database...")
    
    -- Use get_or_create to avoid duplicates
    local alice, created = User:get_or_create(
        {email = "alice@example.com"},
        {name = "Alice", created_at = os.date("%Y-%m-%d %H:%M:%S")}
    )
    if created then
        print("[Seed] Created user: Alice")
    end
    
    local bob, created = User:get_or_create(
        {email = "bob@example.com"},
        {name = "Bob", created_at = os.date("%Y-%m-%d %H:%M:%S")}
    )
    if created then
        print("[Seed] Created user: Bob")
    end
    
    local charlie, created = User:get_or_create(
        {email = "charlie@example.com"},
        {name = "Charlie", created_at = os.date("%Y-%m-%d %H:%M:%S")}
    )
    if created then
        print("[Seed] Created user: Charlie")
    end
    
    -- Create posts
    local posts_to_create = {
        {
            title = "Hello World",
            body = "This is Alice's first post!",
            user_id = alice.id,
            created_at = os.date("%Y-%m-%d %H:%M:%S")
        },
        {
            title = "Lua is awesome",
            body = "I love programming in Lua! It's fast, simple, and powerful.",
            user_id = alice.id,
            created_at = os.date("%Y-%m-%d %H:%M:%S")
        },
        {
            title = "Getting Started",
            body = "Bob's first post here. Excited to join this community!",
            user_id = bob.id,
            created_at = os.date("%Y-%m-%d %H:%M:%S")
        },
        {
            title = "Web Development with Lua",
            body = "Building web applications with Lua is surprisingly elegant.",
            user_id = bob.id,
            created_at = os.date("%Y-%m-%d %H:%M:%S")
        },
        {
            title = "MicroFlask Tutorial",
            body = "Here's how to get started with MicroFlask framework...",
            user_id = charlie.id,
            created_at = os.date("%Y-%m-%d %H:%M:%S")
        }
    }
    
    for _, post_data in ipairs(posts_to_create) do
        local existing = Post:where({title = post_data.title})
        if #existing == 0 then
            Post:create(post_data)
            print(string.format("[Seed] Created post: %s", post_data.title))
        end
    end
    
    print("[App] Seeding complete!")
end

return Models
