-- =============================================================================
-- Headline Hustle  (20-Chapter Story Campaign)
-- A comedic, zero-asset editorial cartoon satire for LÖVE 11.5
-- =============================================================================

local LOCAL_VERSION = "1.2.2"
local UPDATE_BASE_URL = "https://raw.githubusercontent.com/Appypii/headline-hustle/main"

-- Trim whitespace & UTF-8 BOM, then compare major.minor.patch as integers
local function cleanVersion(ver)
    if type(ver) ~= "string" then return nil end
    local s = ver:gsub("^\239\187\191", ""):gsub("^%s+", ""):gsub("%s+$", "")
    local maj, min, pat = s:match("^(%d+)%.(%d+)%.(%d+)$")
    if not maj then return nil end
    return s, tonumber(maj), tonumber(min), tonumber(pat)
end

local function isNewerVersion(remoteVer, localVer)
    local _, r1, r2, r3 = cleanVersion(remoteVer)
    local _, l1, l2, l3 = cleanVersion(localVer)
    if not r1 or not l1 then return false end
    if r1 ~= l1 then return r1 > l1 end
    if r2 ~= l2 then return r2 > l2 end
    return r3 > l3
end

-- Self-patching loader: boot straight into a verified newer patch in save dir
if not _G.__HH_PATCH_BOOTED and love and love.filesystem then
    local vInfo = love.filesystem.getInfo("updated_version.txt")
    local gInfo = love.filesystem.getInfo("updated_game.lua")
    if vInfo and gInfo then
        local updVer = love.filesystem.read("updated_version.txt")
        if isNewerVersion(updVer, LOCAL_VERSION) then
            local chunk = love.filesystem.load("updated_game.lua")
            if chunk then
                _G.__HH_PATCH_BOOTED = true
                local ok = pcall(chunk)
                if ok then return end
                _G.__HH_PATCH_BOOTED = false
            end
        end
    end
end

local W, H = 1280, 720
local VF_W, VF_H = 248, 166 -- Tighter skill-based camera viewfinder!
local HINT_DELAY = 10.0     -- Only show "SNAP HERE!" after 10 full idle seconds!

-- Walkable plaza bounds (below the Giant Jumbotron)
local PLAZA = { x1 = 84, y1 = 334, x2 = 1196, y2 = 670 }

-- Editorial Cartoon Palette
local C = {
    paper      = { 0.965, 0.949, 0.914 },
    paperDark  = { 0.905, 0.878, 0.820 },
    paperAlert = { 0.955, 0.855, 0.825 },
    paperUfo   = { 0.880, 0.915, 0.955 },
    plazaTile  = { 0.935, 0.914, 0.862 },
    plazaAlt   = { 0.896, 0.870, 0.812 },
    ink        = { 0.114, 0.106, 0.094 },
    shadow     = { 0.114, 0.106, 0.094, 0.18 },

    roundie    = { 0.941, 0.424, 0.349 },
    roundieSh  = { 0.790, 0.295, 0.228 },
    blockie    = { 0.329, 0.651, 0.922 },
    blockieSh  = { 0.205, 0.498, 0.758 },
    alien      = { 0.400, 0.880, 0.420 },
    alienSh    = { 0.240, 0.660, 0.260 },
    blush      = { 0.990, 0.560, 0.620, 0.62 },

    bomber     = { 0.980, 0.820, 0.220 },
    bomberSh   = { 0.830, 0.630, 0.080 },
    sheriff    = { 0.760, 0.560, 0.320 },
    sheriffSh  = { 0.580, 0.400, 0.200 },
    presSuit   = { 0.220, 0.280, 0.440 },
    presSuitSh = { 0.140, 0.190, 0.320 },

    newsRed    = { 0.880, 0.180, 0.160 },
    newsYellow = { 0.990, 0.840, 0.140 },
    gold       = { 0.980, 0.760, 0.140 },
    mint       = { 0.200, 0.760, 0.460 },
    violet     = { 0.600, 0.380, 0.880 },
    pink       = { 0.960, 0.420, 0.600 },
    orange     = { 0.960, 0.540, 0.180 },
    teal       = { 0.180, 0.720, 0.780 },
    stone      = { 0.760, 0.745, 0.706 },
    stoneSh    = { 0.610, 0.592, 0.556 },
    bezel      = { 0.200, 0.208, 0.232 },
    screenBg   = { 0.120, 0.145, 0.180 },
    leaf       = { 0.420, 0.700, 0.320 },
    leafSh     = { 0.290, 0.540, 0.200 },
    wood       = { 0.700, 0.480, 0.280 },
    woodSh     = { 0.540, 0.350, 0.190 },
    bankWall   = { 0.960, 0.890, 0.760 },
    bankRoof   = { 0.840, 0.280, 0.340 },
    dirt       = { 0.580, 0.410, 0.260 },
    dirtDark   = { 0.420, 0.280, 0.160 },
    silver     = { 0.820, 0.850, 0.890 },
}

-- =============================================================================
-- 1. MATH & DRAWING HELPERS
-- =============================================================================
local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function lerp(a, b, t) return a + (b - a) * t end
local function rnd(a, b) return love.math.random() * (b - a) + a end
local function rndi(a, b) return love.math.random(a, b) end

local function dist(ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    return math.sqrt(dx * dx + dy * dy)
end

local function norm(x, y)
    local l = math.sqrt(x * x + y * y)
    if l < 0.0001 then return 1, 0, 0 end
    return x / l, y / l, l
end

local function setColor(col, a)
    if a ~= nil then
        love.graphics.setColor(col[1], col[2], col[3], a)
    else
        love.graphics.setColor(col[1], col[2], col[3], col[4] or 1)
    end
end

local function drawPanel(x, y, w, h, r, fill, lw, shadowOff)
    if shadowOff and shadowOff > 0 then
        setColor(C.ink, 0.16)
        love.graphics.rectangle("fill", x + shadowOff * 0.6, y + shadowOff, w, h, r, r)
    end
    setColor(fill)
    love.graphics.rectangle("fill", x, y, w, h, r, r)
    love.graphics.setLineWidth(lw or 2.5)
    setColor(C.ink)
    love.graphics.rectangle("line", x, y, w, h, r, r)
end

-- Refined translucent frosted/pill surface inspired by Apple Design materials
local function drawGlassPill(x, y, w, h, r, fill, alpha, shadowOff, borderCol)
    if shadowOff and shadowOff > 0 then
        setColor(C.ink, 0.12)
        love.graphics.rectangle("fill", x, y + shadowOff, w, h, r, r)
    end
    setColor(fill, alpha or 0.92)
    love.graphics.rectangle("fill", x, y, w, h, r, r)
    -- Subtle top specular highlight hairline
    setColor({ 1, 1, 1 }, 0.36)
    love.graphics.setLineWidth(1.5)
    love.graphics.line(x + r, y + 1.5, x + w - r, y + 1.5)
    love.graphics.setLineWidth(2)
    setColor(borderCol or C.ink, borderCol and 0.92 or 0.22)
    love.graphics.rectangle("line", x, y, w, h, r, r)
end

-- Crisp editorial typography renderer with clean drop shadows (zero pixelated halos!)
local function drawOutlinedText(txt, font, x, y, w, align, col, outlineCol, off)
    love.graphics.setFont(font)
    local o = off or 0
    if o > 0 and outlineCol then
        -- Soft crisp editorial drop shadow for display & colored pills
        setColor(outlineCol, math.min(outlineCol[4] or 1, 0.42))
        love.graphics.printf(txt, x, y + math.max(1, math.floor(o)), w, align)
    end
    setColor(col or { 1, 1, 1 })
    love.graphics.printf(txt, x, y, w, align)
end

local utf8 = require("utf8")

-- Clean optical tracking helper for uppercase kickers & display titles (UTF-8 safe!)
local function drawTracked(txt, font, x, y, w, align, col, track, shadowCol, shadowY)
    love.graphics.setFont(font)
    local s = tostring(txt)
    local total = 0
    local chars = {}
    for _, cp in utf8.codes(s) do
        local ch = utf8.char(cp)
        chars[#chars + 1] = ch
        total = total + font:getWidth(ch)
    end
    if #chars > 1 then total = total + track * (#chars - 1) end
    local sx = x
    if align == "center" then sx = x + (w - total) * 0.5
    elseif align == "right" then sx = x + (w - total) end
    local function pass(px, py, c)
        setColor(c)
        local cx = px
        for i = 1, #chars do
            love.graphics.print(chars[i], cx, py)
            cx = cx + font:getWidth(chars[i]) + track
        end
    end
    if shadowCol then pass(sx, y + (shadowY or 2), shadowCol) end
    pass(sx, y, col or C.ink)
end

-- Load crisp Windows TrueType fonts via raw bytes -> FileData (bypasses PhysFS path limit)
local function loadSystemFont(paths, size, lineHeight)
    for _, p in ipairs(paths) do
        local ok, fh = pcall(io.open, p, "rb")
        if ok and fh then
            local bytes = fh:read("*a")
            fh:close()
            if bytes and #bytes > 0 then
                local fname = p:match("([^\\/]+)$") or "sysfont.ttf"
                local ok2, fd = pcall(love.filesystem.newFileData, bytes, fname)
                if ok2 and fd then
                    local ok3, fnt = pcall(love.graphics.newFont, fd, size)
                    if ok3 and fnt then
                        if lineHeight then fnt:setLineHeight(lineHeight) end
                        return fnt
                    end
                end
            end
        end
    end
    local fb = love.graphics.newFont(size)
    if lineHeight then fb:setLineHeight(lineHeight) end
    return fb
end

-- =============================================================================
-- 2. GAME DATA: 20-STAGE STORY CAMPAIGN & TRENDS
-- =============================================================================
local DATA = {
    -- Endless Plaza Sandbox mode (all events mixed, no timer, persistent high hype)
    endlessStage = {
        id = 0, name = "ENDLESS PLAZA SANDBOX", sub = "All Events  •  No Timer",
        intro = "Every trend, bandit, UFO, stray pet, and rival news van converges in one live plaza. Chase your all-time high Hype score!",
        lesson = "Sandbox Mode: Experiment with every headline and see what kind of culture your lens creates.",
        timer = 9999, startHype = 55, drain = 2.4, goal = 500, bombers = 2, folx = 26,
        mode = "hype", music = "dance", accent = C.gold,
        hasBank = true, hasUFO = true, hasPets = true, hasNewsVan = true, isEndless = true,
    },

    -- 8 Secret Press Achievements & Badges (saved in achievements.txt)
    achievements = {
        { id = "first_scoop",         title = "First Scoop",         desc = "Publish your very first Breaking News broadcast.",                col = C.mint,    icon = "cam" },
        { id = "candy_scoop",         title = "Candy-Bank Scoop",    desc = "Catch a Candy-Bank Bandit red-handed with a $ sack.",             col = C.orange,  icon = "bag" },
        { id = "fact_checker",        title = "Fact-Checker",        desc = "Calm the President's Nuclear Burrito panic down to 0%.",          col = C.teal,    icon = "check" },
        { id = "close_encounter",     title = "Close Encounter",     desc = "Photograph the UFO or a tin-foil hat moonwalker.",                col = C.alien,   icon = "ufo" },
        { id = "pulitzer_paws",       title = "Pulitzer Paws",       desc = "Capture 3 or more cats & puppies in a single frame.",             col = C.pink,    icon = "paw" },
        { id = "untouchable_lens",    title = "Untouchable Lens",    desc = "Complete any chapter with zero photobombs and zero boring shots.", col = C.blockie, icon = "star" },
        { id = "kindness_ambassador", title = "Kindness Ambassador", desc = "Finish the 20-chapter story with a high Kindness rating.",        col = C.gold,    icon = "heart" },
        { id = "press_legend",        title = "Press Legend",        desc = "Reach 500+ Hype in Endless Plaza Sandbox mode.",                  col = C.violet,  icon = "crown" },
    },

    stages = {
        { id = 1,  name = "SMALL-TOWN BUZZ",          sub = "Morning Plaza",           intro = "Welcome to Channel 4. Frame hats, snacks, and friendly high-fives cleanly inside the viewfinder.",                 lesson = "Echo Chamber Lesson: What you spotlight first quietly sets the mood for everyone watching.",                     timer = 72, startHype = 38, drain = 2.6, goal = 100, bombers = 0, folx = 22, mode = "hype",  music = "lounge", accent = C.mint },
        { id = 2,  name = "FASHION & CONGA FEVER",    sub = "One Dance Starts a Wave", intro = "Oversized hats and spontaneous conga lines sweep the square. Watch for the Photobomber's alert badge.",          lesson = "Echo Chamber Lesson: Joy spreads just as fast as outrage when you choose to amplify it.",                        timer = 72, startHype = 36, drain = 2.8, goal = 105, bombers = 1, folx = 24, mode = "hype",  music = "dance",  accent = C.violet },
        { id = 3,  name = "CANDY-BANK ROBBERY",       sub = "Heist Live on Air",       intro = "Masked bandits are emptying the Candy Bank vault. Catch the getaway, banana slips, bush hides, and arrest.",      lesson = "Echo Chamber Lesson: Framing a caper with humor informs the town without turning it into fear.",                 timer = 74, startHype = 35, drain = 3.0, goal = 115, bombers = 1, folx = 22, mode = "hype",  music = "heist",  accent = C.orange, hasBank = true },
        { id = 4,  name = "RUMOR MILL CHAOS",         sub = "Clout Over Reality",      intro = "Everyone is fake-fainting for attention. Keep the feed fresh by alternating scandals with genuine kindness.",      lesson = "Echo Chamber Lesson: Cheap gossip breeds fake anxiety; spotlighting kindness breaks the loop.",                  timer = 70, startHype = 35, drain = 3.1, goal = 115, bombers = 2, folx = 26, mode = "hype",  music = "lounge", accent = C.newsRed },
        { id = 5,  name = "THE NUCLEAR SITUATION",    sub = "Emergency Broadcast",     intro = "The President accidentally broadcast a doomsday alert. Calm Panic to 0% with hugs, music, or the burrito twist.", lesson = "Fact-Check Lesson: Panic travels faster than truth — pause to verify before hitting broadcast.",                 timer = 78, startHype = 100, drain = 1.2, goal = 0, bombers = 2, folx = 24, mode = "panic", music = "crisis", accent = C.newsRed, hasPodium = true },
        { id = 6,  name = "PEACE FESTIVAL ENCORE",    sub = "A Shadow Overhead",       intro = "Crisis averted and the town celebrates — until a curious flying saucer shadow glides across the pavement.",       lesson = "Perspective Lesson: After a scare, shared celebration heals faster than hunting for the next alarm.",            timer = 68, startHype = 40, drain = 3.1, goal = 115, bombers = 1, folx = 28, mode = "hype",  music = "dance",  accent = C.gold, isFestival = true, saucerShadow = true },
        { id = 7,  name = "UFO & TIN-FOIL PANIC",     sub = "Disco From Beyond",       intro = "A harmless saucer beams disco lights onto the square. Snap alien selfies and calm moonwalking skeptics.",         lesson = "Fact-Check Lesson: Fear paints strangers as threats until curiosity reveals they are just neighbors.",           timer = 76, startHype = 100, drain = 1.3, goal = 0, bombers = 2, folx = 24, mode = "panic", music = "ufo",    accent = C.alien, hasUFO = true },
        { id = 8,  name = "CAT & PUPPY TAKEOVER",     sub = "Maximum Fluff",           intro = "Dozens of strays wander onto the plaza, stealing hats and napping on Blockies. Frame multi-pet moments.",          lesson = "Empathy Lesson: Small, gentle moments can lower a whole crowd's temperature in seconds.",                        timer = 72, startHype = 38, drain = 3.3, goal = 120, bombers = 2, folx = 22, mode = "hype",  music = "lounge", accent = C.pink, hasPets = true },
        { id = 9,  name = "INFLUENCER MELTDOWN",      sub = "Golden Selfie-Stick",     intro = "A celebrity influencer arrives with bodyguards and a crowd stampede. Catch their clumsy slip live on air.",        lesson = "Authenticity Lesson: Chasing perfection makes everyone anxious; honest bloopers bring us closer.",               timer = 70, startHype = 38, drain = 3.5, goal = 125, bombers = 2, folx = 24, mode = "hype",  music = "dance",  accent = C.gold, hasVIP = true },
        { id = 10, name = "ICE-CREAM TRUCK MELTDOWN", sub = "Scoops in Crisis",        intro = "The beloved Ice-Cream Truck broke down mid-jingle. Document frantic juggling and the mechanic's big fix.",        lesson = "Community Lesson: When things break down, spotlighting helpers inspires others to pitch in.",                    timer = 70, startHype = 38, drain = 3.6, goal = 125, bombers = 2, folx = 24, mode = "hype",  music = "dance",  accent = C.pink, hasTruck = true },
        { id = 11, name = "UNDERGROUND MOLE HEIST",   sub = "The Bandits Return",      intro = "The Candy-Bank crew tunnels up through dirt mounds. Stay sharp and snap them the moment they peek out.",          lesson = "Accountability Lesson: Sleight of hand falls apart the moment patient reporters stay focused.",                  timer = 72, startHype = 36, drain = 3.8, goal = 130, bombers = 2, folx = 22, mode = "hype",  music = "heist",  accent = C.dirt, hasMoles = true },
        { id = 12, name = "RIVAL NEWS VAN SABOTAGE",  sub = "Double Ambush",           intro = "A tabloid van parks nearby and deploys twice the photobombers. Out-time them to win the ratings war.",              lesson = "Fact-Check Lesson: The loudest megaphone rarely holds the truth — stay calm and out-check the noise.",           timer = 72, startHype = 38, drain = 4.0, goal = 135, bombers = 4, folx = 24, mode = "hype",  music = "heist",  accent = C.newsRed, hasNewsVan = true },
        { id = 13, name = "MAYOR DEBATE CIRCUS",      sub = "Roundie vs. Blockie",     intro = "Rival mayors trade wild promises across twin podiums. Capture their theatrics and the fair-play handshake.",       lesson = "Civility Lesson: Conflict gets quick clicks, yet common ground is what actually serves a town.",                 timer = 72, startHype = 38, drain = 4.0, goal = 135, bombers = 2, folx = 24, mode = "hype",  music = "lounge", accent = C.blockie, hasDebate = true },
        { id = 14, name = "HERO COSTUME CRAZE",       sub = "Cardboard Justice",       intro = "Inspired by your headlines, citizens don cardboard capes. Catch heroic poses and inevitable cape trips.",         lesson = "Empathy Lesson: People mirror the heroes they see on screen — reward heart over bravado.",                       timer = 70, startHype = 38, drain = 4.2, goal = 140, bombers = 3, folx = 26, mode = "hype",  music = "dance",  accent = C.violet, hasHeroes = true },
        { id = 15, name = "THE DOUBLE CRISIS",        sub = "Meteor & Glitch",         intro = "The Jumbotron glitches as a cardboard meteor approaches. Frame the Alien-President pinata reveal to save town.",  lesson = "Fact-Check Lesson: When headlines glitch and fear peaks, check the source before repeating the storm.",          timer = 80, startHype = 100, drain = 1.6, goal = 0, bombers = 3, folx = 24, mode = "panic", music = "crisis", accent = C.newsRed, hasDoubleCrisis = true },
        { id = 16, name = "GRAND VIRAL FINALE",       sub = "All-Star Broadcast",      intro = "Every character returns for one final live broadcast. Reach 150 Hype to launch Season 2: The Encore!",             lesson = "The Big Picture: Every lens is a megaphone — use yours to lift truth, humor, and kindness.",                     timer = 82, startHype = 42, drain = 4.8, goal = 150, bombers = 3, folx = 28, mode = "hype",  music = "dance",  accent = C.gold, isFinale = true },
        { id = 17, name = "THE DEEPFAKE MAYOR",       sub = "Robot Impostor",          intro = "A cardboard robot impostor is spreading fake announcements. Snap its loose power cord or the real Mayor helping out!", lesson = "Fact-Check Lesson: Always verify suspicious voices — check the source and unplug the hoax.",                    timer = 76, startHype = 40, drain = 3.8, goal = 140, bombers = 3, folx = 24, mode = "hype",  music = "heist",  accent = C.blockie, hasDeepfake = true },
        { id = 18, name = "THE PLAZA BLACKOUT",       sub = "Lights Out",              intro = "A starry-night outage kills the Jumbotron and spikes panic! Snap shared lanterns and the bike generator to restore power.", lesson = "Community Lesson: When the big screen goes dark, neighbors sharing small lights brighten the whole square.", timer = 82, startHype = 100, drain = 1.4, goal = 0, bombers = 2, folx = 24, mode = "panic", music = "crisis", accent = C.newsYellow, hasBlackout = true },
        { id = 19, name = "THE BAKE-OFF WAR",         sub = "Donuts vs. Brownies",     intro = "Roundies (donuts) and Blockies (brownies) launch a pastry rivalry. Snap cross-tribe treat trades to unite the plaza!", lesson = "Empathy Lesson: Turning neighbors into rivals gets clicks; sharing the table builds a community.",               timer = 74, startHype = 40, drain = 4.0, goal = 145, bombers = 3, folx = 26, mode = "hype",  music = "lounge", accent = C.pink, hasBakeoff = true },
        { id = 20, name = "TIME CAPSULE FESTIVAL",    sub = "Season 2 Finale",         intro = "Sheriff, reformed Bandits, Stray Puppy, and Disco UFO reunite at Golden Sunset! Reach 160 Hype for the 20-Chapter Scrapbook.", lesson = "Season 2 Finale: Remember the best moments you framed — kindness and truth always age the best.",              timer = 86, startHype = 46, drain = 4.6, goal = 160, bombers = 3, folx = 28, mode = "hype",  music = "dance",  accent = C.gold, isFestival = true, isFinale = true, hasUFO = true, hasPets = true },
    },

    trends = {
        hat = {
            id = "hat", label = "HAT FEVER", tag = "FASHION", color = C.violet, hype = 28, panicDelta = -10,
            headlines = {
                "NEW TREND: Scientists confirm silly hats make a simple person 400% better!",
                "FASHION ALERT: Local trendsetter proves giant headgear solves all life problems!",
                "STYLE WATCH: Hatless citizens suddenly feel terribly underdressed in public!",
                "BREAKING STYLE: Oversized top hats sell out across every shop in town!",
                "EXPERT PANEL: Tiny tilted berets officially boost confidence by twelve points!",
                "PLAZA REPORT: Citizens demand bigger hats after seeing one cool neighbor strut!",
            },
            sub = "Oversized headwear sweeps across half the square.",
        },
        conga = {
            id = "conga", label = "CONGA CRAZE", tag = "DANCE", color = C.orange, hype = 30, panicDelta = -12,
            headlines = {
                "PLAZA FEVER: Unstoppable conga line blocks traffic as rhythm infects everyone!",
                "DANCE ALERT: Local office productivity collapses as workers join the conga!",
                "LIVE UPDATE: Roundies and Blockies lock elbows for a record-breaking groove!",
                "RHYTHM REPORT: City council suspends budget meeting to do the cha-cha!",
                "BREAKING BEAT: One groovy citizen accidentally starts a twelve-person parade!",
                "SOUND CHECK: Doctors prescribe five minutes of bouncy hip-swaying daily!",
            },
            sub = "Roundies and Blockies lock into a moving dance line.",
        },
        drama = {
            id = "drama", label = "RUMOR DRAMA", tag = "SCANDAL", color = C.newsRed, hype = 28, panicDelta = 8,
            headlines = {
                "SHOCKING GOSSIP: Dramatic ice-cream meltdown sparks town-wide fainting epidemic!",
                "SCANDAL ALERT: Neighbors dramatically gasp into thin air just to get on TV!",
                "BREAKING DRAMA: Dropped strawberry cone triggers twenty-minute soap opera!",
                "RUMOR WATCH: Citizens practice shocked eyebrows in storefront mirrors all morning!",
                "LIVE GOSSIP: Local rumor doubles in size every time it crosses the fountain!",
                "CLOUT REPORT: Theatrical pointing reaches highest levels in town history!",
            },
            sub = "Theatrical gossip ripples through every corner.",
        },
        wholesome = {
            id = "wholesome", label = "WHOLESOME HUG", tag = "COMMUNITY", color = C.mint, hype = 36, panicDelta = -28,
            headlines = {
                "HEARTWARMING: Cross-tribe high-five officially cancels town panic and restores peace!",
                "GOOD NEWS: Roundie and Blockie share an ice cream cone under the fountain!",
                "PLAZA UNITY: Spontaneous hug breaks out and melts every grumpy frown!",
                "LIVE UPDATE: Viewers report sudden smiling after witnessing pure kindness!",
                "COMMUNITY WATCH: Sharing snacks proves far more contagious than bad rumors!",
                "CHANNEL 4 SPECIAL: Two best friends remind the whole town to breathe!",
            },
            sub = "Genuine warmth calms the entire plaza.",
        },
        music = {
            id = "music", label = "CALMING JAMS", tag = "CULTURE", color = C.teal, hype = 32, panicDelta = -26,
            headlines = {
                "CHILL ALERT: Street musician plays one sweet tune and lowers blood pressure!",
                "LIVE CONCERT: Panicked shoppers pause to tap their shoes in harmony!",
                "ACOUSTIC SCOOP: Gentle plaza melody replaces shouting with happy humming!",
                "CULTURE BEAT: Butterflies and citizens gather around the sunny corner jam!",
                "EVENING CALM: Experts praise toe-tapping as the fastest panic cure in town!",
                "SOUND WAVE: Soothing chords drift across the fountain to quiet the crowd!",
            },
            sub = "A gentle acoustic groove steadies the town.",
        },
        bandit = {
            id = "bandit", label = "CANDY HEIST", tag = "CRIME", color = C.orange, hype = 34,
            headlines = {
                "CRIME ALERT: Striped robber found robbing the Candy Bank in broad daylight!",
                "LIVE HEIST: Masked burglar tiptoes across plaza with giant gumdrop sack!",
                "VAULT REPORT: Five hundred sour gummies vanish while everyone watches the TV!",
                "SECURITY CHECK: Candy Bank admits vault password was literally 'sprinkles'!",
                "PLAZA CHASE: Bumbling bandit pauses halfway through getaway to check reflections!",
                "BREAKING CAPER: Channel 4 catches the most polite candy thief in town!",
            },
            sub = "Viewers lock in on the lighthearted caper.",
        },
        trip = {
            id = "trip", label = "BANANA TRIP-UP", tag = "SLAPSTICK", color = C.gold, hype = 38,
            headlines = {
                "LIVE CHASE: Bandit slips on rogue banana peel while hauling giant candy sack!",
                "SLAPSTICK NEWS: Candy thief tumbles sideways as gumdrops rain on pavement!",
                "COMEDY GOLD: Local heist derailed by one strategically dropped fruit peel!",
                "BLOOPERS LIVE: Smooth criminal immediately regrets running in oversized boots!",
                "EYEWITNESS REPORT: Crowd laughs so hard they forget to call the Sheriff!",
                "INSTANT REPLAY: Banana peel wins Employee of the Month at Candy Bank!",
            },
            sub = "Peak physical comedy dominates the feed.",
        },
        hide = {
            id = "hide", label = "BUSH DISGUISE", tag = "STEALTH", color = C.leaf, hype = 36,
            headlines = {
                "SHERIFF REPORT: Daring lollipop heist foiled after burglar hides behind tiny bush!",
                "STEALTH FAIL: Striped robber claims nobody can spot his blinking eyes in shrub!",
                "DISGUISE WATCH: Town potted plant mysteriously sprouts legs and starts humming!",
                "LIVE COMEDY: Sheriff stares directly at bush disguise while checking his map!",
                "BREAKING NEWS: Local shrub denies any involvement with missing chocolate bars!",
                "PLAZA UPDATE: Camouflage experts grade bandit's hiding spot a solid F-minus!",
            },
            sub = "Bold commitment to terrible camouflage.",
        },
        bust = {
            id = "bust", label = "SHERIFF BUST", tag = "JUSTICE", color = C.blockie, hype = 46,
            headlines = {
                "JUSTICE SERVED: Sheriff corners candy bandit live on air and saves vault!",
                "HERO REPORT: Cowboy hat tips proudly as five hundred gumdrops return home!",
                "BREAKING ARREST: Bandit agrees to give back lollipops in exchange for applause!",
                "LAW & ORDER: Fastest whistle in the county halts the great candy caper!",
                "VICTORY LAP: Townspeople cheer the Sheriff while dusting off dropped jellybeans!",
                "CASE CLOSED: Candy Bank announces free taste-testing after daring rescue!",
            },
            sub = "The square erupts into relieved applause.",
        },
        burrito = {
            id = "burrito", label = "BURRITO TWIST", tag = "PLOT TWIST", color = C.pink, hype = 48, panicDelta = -46,
            headlines = {
                "FALSE ALARM: President admits doomsday siren was just a smoking microwave burrito!",
                "EMERGENCY OVER: Nuclear button turns out to be the extra-cheese snack timer!",
                "PLOT TWIST: Press briefing pauses so leader can blow on piping-hot lunch!",
                "GLOBAL RELIEF: Town cancels bunker plans after smelling delicious melted cheddar!",
                "BREAKING SNACK: Scientists confirm world peace pairs nicely with mild salsa!",
                "LIVE APOLOGY: President promises to label the breakroom microwave more clearly!",
            },
            sub = "The most delicious false alarm in history.",
        },
        alien = {
            id = "alien", label = "ALIEN SELFIE", tag = "SCI-FI", color = C.alien, hype = 40, panicDelta = -32,
            headlines = {
                "FIRST CONTACT: Friendly alien lands in plaza just to show off disco moves!",
                "SPACE UPDATE: Glowing saucer turns out to be an intergalactic party bus!",
                "EXCLUSIVE PHOTO: Extraterrestrial visitor flashes peace sign right at Channel 4!",
                "GALACTIC NEWS: Alien admits they flew three galaxies for town ice cream!",
                "SCIENCE FLASH: UFO tractor beam rated surprisingly pleasant by local birds!",
                "PEACE REPORT: Visitors politely ask where the nearest snack stand is located!",
            },
            sub = "Turns out intergalactic guests have rhythm.",
        },
        tinfoil = {
            id = "tinfoil", label = "TIN-FOIL STYLE", tag = "TRENDING", color = C.silver, hype = 30, panicDelta = -16,
            headlines = {
                "SHINY TREND: Skeptics fold kitchen foil into cones and spark fashion wave!",
                "STYLE REPORT: Zero-gravity moonwalking spreads faster than the saucer rumors!",
                "BREAKING FOIL: Grocery stores sell out of baking wrap in under four minutes!",
                "PLAZA FASHION: Sparkling antenna hats declared surprisingly flattering on Blockies!",
                "SCI-FI WATCH: Tin-foil wearers accidentally win first prize in costume contest!",
                "COSMIC CHIC: Alien visitors applaud the locals for embracing shiny headwear!",
            },
            sub = "Skeptics accidentally invent a fashion movement.",
        },
        pets = {
            id = "pets", label = "PUPPY & CAT PILE", tag = "FEEL-GOOD", color = C.pink, hype = 36, panicDelta = -24,
            headlines = {
                "FLUFF ALERT: Stray kitten claims a Blockie's head and refuses to leave!",
                "BREAKING PAWS: Adorable puppy parade completely halts all arguing in plaza!",
                "CUTENESS REPORT: Viewers demand twenty-four-hour coverage of sleepy napping cats!",
                "ADOPTION FRENZY: Every stray in the square finds a home before lunchtime!",
                "LIVE UPDATE: Puppy steals mayor's hat and sprints straight toward the fountain!",
                "FEEL-GOOD NEWS: Local veterinarians prescribe two belly rubs and a smile!",
            },
            sub = "Nobody can stay grumpy near puppies.",
        },
        vipslip = {
            id = "vipslip", label = "VIP SELFIE SLIP", tag = "EXCLUSIVE", color = C.gold, hype = 42,
            headlines = {
                "CAUGHT ON TAPE: Mega-influencer trips mid-pose while admiring golden selfie-stick!",
                "HUMBLE MOMENT: Celebrity learns gravity still applies even with two bodyguards!",
                "LIVE BLOOPER: VIP lands softly in flower bed and tries to call it yoga!",
                "CANDID SCOOP: Unfiltered stumble earns three times more likes than staged pose!",
                "TRENDING FALL: Followers cheer as celebrity laughs off the clumsy sidewalk slip!",
                "REALITY CHECK: Golden sunglasses survive dramatic tumble without a single scratch!",
            },
            sub = "A candid moment beats a staged pose.",
        },
        vip = {
            id = "vip", label = "VIP STAMPEDE", tag = "CELEBRITY", color = C.orange, hype = 32,
            headlines = {
                "CELEB ALERT: Famous influencer parades through plaza waving golden selfie-stick!",
                "CLOUT WATCH: Two serious bodyguards shield VIP from stray pigeons and fans!",
                "FLASH FRENZY: Crowds rush the fountain just to catch a blurry autograph!",
                "VIP UPDATE: Influencer announces limited-edition hats priced at ten ice creams!",
                "LIVE STREAM: Town buzzes as celebrity searches for the best afternoon lighting!",
                "STAR SIGHTING: Even the local birds strike dramatic poses for the camera!",
            },
            sub = "Watch closely for the inevitable stumble.",
        },
        truckfix = {
            id = "truckfix", label = "TRUCK REPAIRED", tag = "GOOD NEWS", color = C.mint, hype = 44,
            headlines = {
                "HERO MECHANIC: Local wrench expert saves melting ice-cream truck in record time!",
                "DESSERT SAVED: Famous jingle rings out again as crowds cheer for sprinkles!",
                "SWEET VICTORY: Free double-scoop cones handed out after dramatic hood repair!",
                "BREAKING SCOOP: Mechanic politely declines parade, asks only for vanilla!",
                "PLAZA JOY: Ice-cream meltdown officially downgraded to delicious afternoon treat!",
                "TOWN CELEBRATES: Kids and adults applaud as engine purrs back to life!",
            },
            sub = "Cool heads and a wrench restore dessert.",
        },
        juggle = {
            id = "juggle", label = "CONE JUGGLING", tag = "TALENT", color = C.pink, hype = 34,
            headlines = {
                "TALENT SHOW: Brave vendor juggles three towering cones without losing a cherry!",
                "GRAVITY DEFIED: Frantic scoops fly high above the cheering fountain crowd!",
                "CIRCUS SCOOP: Spectators hold their breath during daring behind-the-back catch!",
                "SWEET SKILLS: Local chef insists cone tossing is standard training at school!",
                "LIVE STUNT: Strawberry scoop narrowly dodges a low-flying plaza butterfly!",
                "APPLAUSE METER: Crowd erupts after perfect triple landing on waffle cones!",
            },
            sub = "Frantic scoops defy physics overhead.",
        },
        mole = {
            id = "mole", label = "MOLE-BANDIT POP", tag = "CAUGHT", color = C.dirt, hype = 42,
            headlines = {
                "UNDERGROUND SCOOP: Candy bandit pops straight out of freshly dug dirt mound!",
                "WHACK-A-CROOK: Channel 4 tracks sneaky tunnel heist across the whole plaza!",
                "DIRT ALERT: Robber surfaces beside fountain asking if anyone saw the bank!",
                "TUNNEL TROUBLE: Burglar accidentally digs directly under the Sheriff's favorite bench!",
                "LIVE EXPOSURE: Muddy striped outfit ruins every attempt at stealthy escape!",
                "MOLE WATCH: Plaza gardeners furious about surprise holes in their neat lawn!",
            },
            sub = "Nice try taking the scenic route underground.",
        },
        tabloid = {
            id = "tabloid", label = "RIVAL NEWS VAN", tag = "RIVALRY", color = C.newsRed, hype = 34,
            headlines = {
                "RATINGS WAR: Rival tabloid van out-scooped live on Channel 4's home turf!",
                "LOUD NEWS: Competitor blasts wild rumors while we capture the real story!",
                "SCOOP VICTORY: Timing and honesty beat giant megaphone speakers every time!",
                "MEDIA CLASH: Tabloid intern accidentally films own bumper instead of plaza!",
                "CHANNEL 4 WINS: Viewers switch straight back after spotting our crisp lens!",
                "RIVAL RETREAT: Loud red van honks twice and parks behind the bushes!",
            },
            sub = "Timing beats volume every single time.",
        },
        debate = {
            id = "debate", label = "MAYOR FACE-OFF", tag = "ELECTION", color = C.blockie, hype = 34,
            headlines = {
                "ELECTION CIRCUS: Roundie and Blockie trade dramatic promises across twin podiums!",
                "DEBATE UPDATE: Both candidates vow unlimited sprinkles and bigger park benches!",
                "POLITICS LIVE: Crowds laugh as rivals try to out-wave each other simultaneously!",
                "TOWN VOTE: Local stray puppy steals spotlight during heated policy speech!",
                "PODIUM DRAMA: Candidates argue passionately over best flavor of ice cream!",
                "FACT CHECK: Neither mayor actually has a plan for rogue banana peels!",
            },
            sub = "Hold out for the bipartisan handshake.",
        },
        handshake = {
            id = "handshake", label = "FAIR HANDSHAKE", tag = "UNITY", color = C.mint, hype = 46,
            headlines = {
                "UNITY MOMENT: Rival mayors shock reporters with genuine fair-play handshake!",
                "HISTORIC TRUCE: Roundies and Blockies cheer loudly for peaceful debate ending!",
                "CIVILITY WINS: Both candidates agree to share the victory cake together!",
                "BREAKING PEACE: Heated election instantly turns into warm neighborhood picnic!",
                "LIVE APPLAUSE: Voters give standing ovation to respectful sportsmanship!",
                "TOWN PRIDE: Fountain sparkles as smiling leaders pose side by side!",
            },
            sub = "One handshake calms the whole debate.",
        },
        hero = {
            id = "hero", label = "CARDBOARD HERO", tag = "LOCAL", color = C.violet, hype = 36,
            headlines = {
                "LOCAL HERO: Caped citizen bravely 'rescues' sleepy cat from very low bench!",
                "COMIC ALERT: Cardboard justice sweeps the plaza with heroic theme music!",
                "BREAKING CAPE: Cat seems mildly confused while crowds snap enthusiastic photos!",
                "COSTUME CRAZE: Duct-tape armor officially declared trending by fashion desk!",
                "BRAVE EFFORT: Self-appointed guardian politely helps butterflies cross the square!",
                "PLAZA LEGEND: Enthusiastic hero vows to stop all future dropped ice creams!",
            },
            sub = "Enthusiasm scores ten out of ten.",
        },
        capetrip = {
            id = "capetrip", label = "CAPE PRATFALL", tag = "COMEDY", color = C.gold, hype = 42,
            headlines = {
                "NO CAPES: Cardboard hero nails epic landing straight onto own cape!",
                "ORIGIN BLOOPER: Dramatic rescue ends in harmless tumble beside park bench!",
                "COMEDY JUSTICE: Citizens clap warmly as hero pops right back up grinning!",
                "LIVE STUNT: Cardboard shield doubles effectively as a convenient floor cushion!",
                "HEROIC SLIP: Local tailor immediately recommends switching to shorter capes!",
                "CROWD FAVORITE: Even the confused cat gives the landing nine out of ten!",
            },
            sub = "Every origin story has a blooper reel.",
        },
        pinata = {
            id = "pinata", label = "METEOR PINATA", tag = "REVEAL", color = C.pink, hype = 52, panicDelta = -52,
            headlines = {
                "DOUBLE RELIEF: Approaching cardboard meteor revealed to be a giant party pinata!",
                "ULTIMATE TWIST: President and Alien team up to rain candy across town!",
                "EARTH SAVED: Glitchy Jumbotron clears up as confetti blankets the entire plaza!",
                "HISTORIC REVEAL: Doomsday alarm instantly replaced by joyful chocolate shower!",
                "GALACTIC PARTY: UFO plays disco anthem while citizens cheer beneath fountain!",
                "BEST ENDING: Town declares today Official Cosmic Pinata & Burrito Day!",
            },
            sub = "A double crisis turns into a block party.",
        },
        sign = {
            id = "sign", label = "DOOMSDAY SIGN", tag = "ALARM", color = C.newsYellow, hype = -10, panicDelta = 8,
            headlines = {
                "ALARMIST ALERT: Panicked citizen waves cardboard sign claiming doom maybe soon!",
                "FONT CHOICE: Nervous sign writer uses three exclamation marks and zero facts!",
                "PANIC WARNING: Amplifying scary cardboard signs only rattles the anxious crowd!",
                "MEDIA TIP: Look past loud warnings and photograph calm neighbors instead!",
                "NERVOUS NEWS: Sign reads 'END IS NEAR (MAYBE?)' — viewers grow more worried!",
                "CALM REMINDER: Peace comes from hugs, music, and friendly alien waves!",
            },
            sub = "During a crisis, aim at hugs or music.",
        },
        panic = {
            id = "panic", label = "STOKING PANIC", tag = "PENALTY", color = C.newsRed, hype = -12, panicDelta = 10,
            headlines = {
                "PANIC SPIKE: Broadcasting screaming crowds makes the entire town run faster!",
                "LIVE BACKFIRE: Scary headlines push the Panic Meter higher than before!",
                "PRODUCER NOTE: Please aim your camera at wholesome hugs to calm everyone!",
                "ANXIETY REPORT: Flashing red screens remind viewers not to spread wild fear!",
                "RATING WARNING: Screaming footage turns a small scare into full chaos!",
                "TRY AGAIN: Seek out soothing music, snacks, or the burrito twist!",
            },
            sub = "Hugs, music, and snacks lower panic.",
        },
        photobomb = {
            id = "photobomb", label = "PHOTOBOMBED", tag = "BLOCKED", color = C.bomber, hype = -18, panicDelta = 8,
            headlines = {
                "RUINED SHOT: Local clout-chaser completely photobombed the scene at the last second!",
                "TRENDING NOW: Viewers abandon real news — we follow photobombers exclusively now!",
                "CAMERA HIJACKED: Sunglasses menace jumps into frame to steal the spotlight!",
                "SHUTTER DISASTER: Smug headband guy blocks the entire story with peace sign!",
                "INTERN BLUNDER: Live broadcast airs awkward close-up of shiny dark shades!",
                "PRODUCER GROANS: Wait for the red warning badge to pass before clicking!",
            },
            sub = "Pause briefly after his warning badge.",
        },
        stale = {
            id = "stale", label = "STALE CONTENT", tag = "RERUN", color = { 0.50, 0.48, 0.45 }, hype = -15, panicDelta = 6,
            headlines = {
                "RERUN ALERT: Audience yawns loudly after seeing the exact same trend twice!",
                "FRESHNESS DROP: Viewers reach for the remote to escape predictable coverage!",
                "REPOST PENALTY: Even hilarious moments get boring when aired back to back!",
                "COMMENT SECTION: Entire town writes 'WE JUST SAW THIS FIVE SECONDS AGO'!",
                "EDITORIAL TIP: Switch to a fresh plaza story to win back excitement!",
                "RATINGS DIP: Repetitive camera work sends Hype tumbling down the chart!",
            },
            sub = "Switch to a different trend next.",
        },
        boring = {
            id = "boring", label = "BORING SHOT", tag = "DEAD AIR", color = { 0.54, 0.52, 0.48 }, hype = -12, panicDelta = 5,
            headlines = {
                "BREAKING: Local camera operator films just empty pavement for ten seconds!",
                "LIVE UPDATE: Literally nothing is happening on the town square right now!",
                "SLOW NEWS DAY: Grass continues growing at normal speed, viewers fall asleep!",
                "EXCLUSIVE: Two citizens walk past each other without doing anything interesting!",
                "DEAD AIR: Channel 4 accidentally broadcasts a very nice cobblestone tile!",
                "SNOOZE WATCH: Audience checks the fridge until a real trend hits air!",
            },
            sub = "Frame a speech bubble or featured character.",
        },
        cordplug = {
            id = "cordplug", label = "UNPLUGGED FAKE", tag = "FACT-CHECK", color = C.mint, hype = 44, panicDelta = -20,
            headlines = {
                "EXPOSED LIVE: Cardboard Deepfake Mayor caught with loose sparking power cord!",
                "FACT-CHECK WIN: Duct-tape impostor shuts down mid-speech as town laughs aloud!",
                "HOAX UNPLUGGED: Suspiciously boxy politician runs on two AA batteries and tape!",
                "SOURCE CHECK: Viewers cheer as camera crew spots fake Mayor trailing an extension cord!",
                "TRUTH ALERT: Glitchy robot announcement traced directly to cardboard recycling bin!",
                "BUSTED ON AIR: Real citizens always beat recycled talking-box rumors!",
            },
            sub = "Loose power cord exposes the robot hoax.",
        },
        realmayor = {
            id = "realmayor", label = "REAL LEADERSHIP", tag = "TRUTH", color = C.blockie, hype = 40, panicDelta = -18,
            headlines = {
                "REAL DEAL: Genuine Mayor skips spotlights to help carry groceries across square!",
                "TRUTH WINS: Calm kindness easily defeats flashy robot impostor announcements!",
                "LIVE INTEGRITY: Real Mayor checks in on worried neighbors instead of chasing cameras!",
                "QUIET EXAMPLE: Honest service speaks louder than any loud cardboard loudspeaker!",
                "GOOD NEWS: Town cheers real leader who listens first and shouts never!",
                "FACT-CHECKED: Authentic smiles cannot be faked by cardboard gears or buzzers!",
            },
            sub = "The real Mayor quietly helps neighbors.",
        },
        bikegen = {
            id = "bikegen", label = "BIKE GENERATOR", tag = "TEAMWORK", color = C.newsYellow, hype = 46, panicDelta = -38,
            headlines = {
                "POWER RESTORED: Neighbors pedal tandem bike generator to reboot the Jumbotron!",
                "BRIGHT IDEA: Teamwork turns a pitch-black outage into an unforgettable night!",
                "GRID SAVED: Spinning bicycle pedals send warm golden light back across the square!",
                "COMMUNITY SPARK: Whole plaza cheers as Channel 4 flickers happily back online!",
                "PEDAL POWER: Who needs power plants when Roundies and Blockies team up together!",
                "LIGHTS BACK ON: Shared effort beats blackout panic in record-setting time!",
            },
            sub = "Pedaling together lights the whole plaza.",
        },
        lantern = {
            id = "lantern", label = "LANTERN GLOW", tag = "UNITY", color = C.orange, hype = 36, panicDelta = -28,
            headlines = {
                "GLOWING HOPE: Roundies and Blockies share warm paper lanterns in the blackout!",
                "STARRY CALM: Fireflies and lanterns gently erase panic across the town square!",
                "WARM LIGHT: Neighbors gather under tiny paper glows to tell cheerful stories!",
                "BLACKOUT BEAUTY: Power outage reveals brightest stars anyone has seen in years!",
                "GENTLE SHINE: One small lantern passed to a friend steadies the entire crowd!",
                "NIGHT PEACE: Turning off the screen reminds everyone to look at each other!",
            },
            sub = "Small lights steady a nervous crowd.",
        },
        bakefight = {
            id = "bakefight", label = "BAKERY BRAWL", tag = "RIVALRY", color = C.orange, hype = 30, panicDelta = 6,
            headlines = {
                "FOOD FIGHT: Glazed donuts and fudge brownies collide in plaza Bake-Off War!",
                "CRUMB REPORT: Frosted rivalry threatens to divide the afternoon picnic tables!",
                "PASTRY DRAMA: Bakers fiercely debate sprinkles versus walnuts live on television!",
                "SWEET FEUD: Flying frosting sparks dramatic gasps from hungry bystanders!",
                "OVEN ALERT: Friendly contest heats up once rival aprons enter the spotlight!",
                "BAKE-OFF BUZZ: Camera crew dodges airborne powdered sugar near the fountain!",
            },
            sub = "Sprinkles fly across rival pastry tables.",
        },
        treattrade = {
            id = "treattrade", label = "TREAT TRUCE", tag = "HARMONY", color = C.pink, hype = 46, panicDelta = -22,
            headlines = {
                "SWEET PEACE: Roundies and Blockies trade donuts for brownies and call a truce!",
                "DELICIOUS UNITY: Best bite in town combines glazed frosting with warm fudge!",
                "PICNIC TRIUMPH: Former bake-off rivals share one giant table beneath the trees!",
                "HEARTWARMING: Powdered sugar truce melts away hours of silly pastry arguing!",
                "TASTE TEST: Judges officially declare friendship the winning flavor of the day!",
                "ALL TOGETHER: Plates pass across the fountain until every single crumb is shared!",
            },
            sub = "Donuts meet brownies at one shared table.",
        },
        umbrella = {
            id = "umbrella", label = "UMBRELLA STYLE", tag = "RAINY DAY", color = C.blockie, hype = 30, panicDelta = -18,
            headlines = {
                "COZY FORECAST: Colorful umbrellas bloom across the town square in the drizzle!",
                "RAINY REPORT: Puddle-jumping neighbors turn a wet afternoon into a parade!",
                "STYLE WATCH: Polka-dot parasols officially defeat gloomy skies on Channel 4!",
                "LIVE DRIZZLE: Citizens share dry space under bright umbrellas near the fountain!",
                "WEATHER SPECIAL: Raindrops spark spontaneous smiles across every crosswalk!",
                "FEEL-GOOD RAIN: Cozy afternoon shower slows the plaza down to a gentle stroll!",
            },
            sub = "Colorful umbrellas brighten the rainy plaza.",
        },
        festival = {
            id = "festival", label = "ALL-STAR FINALE", tag = "LEGENDARY", color = C.gold, hype = 38,
            headlines = {
                "HALL OF FAME: Every hero from all sixteen chapters celebrates in harmony!",
                "LEGENDARY FINALE: Sheriff, bandits, aliens, and pets dance beside the fountain!",
                "BEST BROADCAST: Entire town cheers live as confetti rains on Channel 4!",
                "GRAND ENCORE: Sixteen wild stories unite into one unforgettable celebration!",
                "PEAK TELEVISION: Viewers smile from ear to ear at the joyful finale!",
                "SIGNING OFF: Thank you for framing the chaos and shaping a kinder town!",
            },
            sub = "Every hero shares the spotlight.",
        },
    },
}

-- =============================================================================
-- 3. ADAPTIVE PROCEDURAL AUDIO ENGINE (6 Tracks!)
-- =============================================================================
local Audio = {
    muted = false, volume = 0.85, pools = {}, baseVol = {}, index = {},
    tracks = {}, trackVol = {}, currentTrack = "lounge", trackBaseVol = 0.28,
}

local function synth(duration, fn)
    local sr = 44100
    local n = math.max(1, math.floor(duration * sr))
    local sd = love.sound.newSoundData(n, sr, 16, 1)
    local seed = 7919
    local function noise()
        seed = (seed * 1103515245 + 12345) % 2147483648
        return (seed / 1073741824) - 1
    end
    for i = 0, n - 1 do
        sd:setSample(i, clamp(fn(i / sr, i / n, duration, noise), -0.95, 0.95))
    end
    return sd
end

local function reg(name, sd, poolSize, vol)
    local pool = {}
    for i = 1, (poolSize or 2) do
        local ok, src = pcall(love.audio.newSource, sd, "static")
        if ok and src then src:setVolume(vol or 0.4); pool[#pool + 1] = src end
    end
    Audio.pools[name], Audio.baseVol[name], Audio.index[name] = pool, vol or 0.4, 1
end

local function regTrack(name, sd)
    local ok, src = pcall(love.audio.newSource, sd, "static")
    if ok and src then
        src:setLooping(true); src:setVolume(0); src:play()
        Audio.tracks[name] = src; Audio.trackVol[name] = 0
    end
end

function Audio.init()
    pcall(function()
        reg("shutter", synth(0.18, function(t, p, dur, noise)
            local c1 = (t < 0.025) and (noise() * math.exp(-t * 180) * 0.95) or 0
            local c2 = (t >= 0.055 and t < 0.095) and (noise() * math.exp(-(t - 0.055) * 160) * 0.78) or 0
            return c1 + c2 + math.sin(2 * math.pi * lerp(1900, 420, p) * t) * math.exp(-t * 40) * 0.25
        end), 3, 0.52)

        reg("news", synth(0.64, function(t)
            local notes, starts = { 523.25, 659.25, 783.99, 659.25, 1046.50 }, { 0, 0.08, 0.16, 0.24, 0.32 }
            local out = 0
            for i = 1, #notes do
                local lt = t - starts[i]
                if lt >= 0 then
                    local env = math.exp(-lt * (i == 5 and 4.5 or 11)) * math.min(1, lt * 350)
                    out = out + (math.sin(2 * math.pi * notes[i] * lt) * 0.6 + math.sin(2 * math.pi * notes[i] * 2 * lt) * 0.2) * env
                end
            end
            return out * 0.45
        end), 2, 0.48)

        reg("gasp", synth(0.38, function(t, p, dur, noise)
            return (math.sin(2 * math.pi * lerp(360, 680, p) * t) * 0.18 + noise() * 0.35) * math.sin(math.pow(p, 0.5) * math.pi)
        end), 2, 0.30)

        -- Quirky procedural "mum-mum-mum" vocal syllable for the News Anchor!
        reg("mum", synth(0.115, function(t, p)
            -- Nasal 'm' -> rounded 'uh' swell -> closed 'm' lip envelope
            local env = math.sin(math.pow(p, 0.72) * math.pi)
            local f0 = 195 + math.sin(p * math.pi) * 34
            local f1 = 470 + math.sin(p * math.pi) * 180
            local v = math.sin(2 * math.pi * f0 * t) * 0.55
                + math.sin(2 * math.pi * f1 * t) * 0.28 * env
                + math.sin(2 * math.pi * (f0 * 2) * t) * 0.18
            return v * env * 0.78
        end), 4, 0.46)

        -- Gentle ambient plaza footstep / murmur blip
        reg("step", synth(0.05, function(t, p)
            return math.sin(2 * math.pi * lerp(260, 130, p) * t) * math.pow(1 - p, 2.4) * 0.26
        end), 3, 0.08)

        reg("cheer", synth(0.54, function(t, p, dur, noise)
            local chord = (math.sin(2 * math.pi * 523.25 * t) + math.sin(2 * math.pi * 659.25 * t) + math.sin(2 * math.pi * 783.99 * t)) * 0.14
            return (chord + noise() * 0.22 * (0.65 + 0.35 * math.sin(t * 42))) * math.sin(math.pow(p, 0.4) * math.pi)
        end), 2, 0.30)

        reg("oof", synth(0.42, function(t, p)
            local f = (t < 0.19) and lerp(330, 280, t / 0.19) or lerp(250, 170, (t - 0.19) / 0.23)
            return math.sin(2 * math.pi * f * (1 + math.sin(t * 24) * 0.025) * t) * math.pow(1 - p, 1.3) * 0.42
        end), 2, 0.38)

        reg("click", synth(0.055, function(t, p)
            return math.sin(2 * math.pi * lerp(720, 500, p) * t) * math.pow(1 - p, 2.4) * 0.42
        end), 3, 0.28)

        reg("actclear", synth(0.75, function(t)
            local notes, starts = { 523.25, 659.25, 783.99, 987.77, 1046.5 }, { 0, 0.08, 0.16, 0.24, 0.32 }
            local out = 0
            for i = 1, #notes do
                local lt = t - starts[i]
                if lt >= 0 then out = out + math.sin(2 * math.pi * notes[i] * lt) * 0.35 * math.exp(-lt * 4.4) * math.min(1, lt * 260) end
            end
            return out * 0.56
        end), 1, 0.44)

        reg("fail", synth(0.75, function(t, p)
            local f = lerp(190, 92, p)
            return ((((t * f) % 1) * 2 - 1) * 0.34 + math.sin(2 * math.pi * f * 0.5 * t) * 0.3) * math.pow(1 - p, 1.1)
        end), 1, 0.40)

        -- 1. Sunny Plaza Lounge
        regTrack("lounge", synth(4.0, function(t)
            local ch = { { 174.61, 220, 261.63, 329.63 }, { 196, 246.94, 293.66, 329.63 }, { 164.81, 196, 246.94, 329.63 }, { 220, 261.63, 329.63, 392 } }
            local c = ch[math.floor(t) % 4 + 1]
            local bt, ht = t % 0.25, t % 0.5
            local n = c[math.floor((t % 1) / 0.25) + 1]
            return math.sin(2 * math.pi * n * bt) * math.exp(-bt * 12) * 0.24 + math.sin(2 * math.pi * c[1] * 0.5 * ht) * math.exp(-ht * 8) * 0.22
        end))

        -- 2. Viral Dance / Funk Beat
        regTrack("dance", synth(2.0, function(t, p, dur, noise)
            local bn = { 130.81, 130.81, 155.56, 164.81, 174.61, 174.61, 196, 146.83 }
            local bt, kt, hht = t % 0.25, t % 0.5, (t + 0.125) % 0.25
            local funk = math.sin(2 * math.pi * bn[math.floor(t / 0.25) % 8 + 1] * bt) * math.exp(-bt * 11) * 0.34
            local kick = math.sin(2 * math.pi * lerp(145, 42, math.min(1, kt * 10)) * kt) * math.exp(-kt * 22) * 0.42
            return (funk + kick + noise() * math.exp(-hht * 85) * 0.14) * 0.72
        end))

        -- 3. Heist / Suspense
        regTrack("heist", synth(4.0, function(t, p, dur, noise)
            local w = { 110, 123.47, 130.81, 146.83, 130.81, 116.54, 110, 103.83 }
            local bt, tt = t % 0.5, t % 0.25
            local bass = math.sin(2 * math.pi * w[math.floor(t / 0.5) % 8 + 1] * bt) * math.exp(-bt * 9.5) * 0.42
            return (bass + noise() * math.exp(-tt * 140) * 0.18) * 0.75
        end))

        -- 4. Red Alert / Crisis Drone
        regTrack("crisis", synth(2.0, function(t)
            local pulse = 0.55 + 0.45 * math.sin(2 * math.pi * 1.5 * t)
            local drone = math.sin(2 * math.pi * 73.42 * t) * 0.36 + math.sin(2 * math.pi * 110 * t) * 0.20
            local af = ((t % 1) < 0.45) and 440 or 392
            local alarm = math.sin(2 * math.pi * af * t) * 0.11 * math.sin(math.min(1, ((t % 0.5) / 0.45)) * math.pi)
            return (drone * pulse * 0.6 + alarm) * 0.72
        end))

        -- 5. UFO Disco Sci-Fi Wobble
        regTrack("ufo", synth(2.0, function(t, p, dur, noise)
            local notes = { 261.63, 311.13, 392, 466.16, 523.25, 466.16, 392, 311.13 }
            local bt = t % 0.25
            local f = notes[math.floor(t / 0.25) % 8 + 1] * (1 + math.sin(t * 24) * 0.03)
            local theremin = math.sin(2 * math.pi * f * t) * math.exp(-bt * 8) * 0.24
            local kick = math.sin(2 * math.pi * lerp(130, 48, math.min(1, (t % 0.5) * 10)) * (t % 0.5)) * math.exp(-(t % 0.5) * 20) * 0.32
            return (theremin + kick + noise() * math.exp(-((t + 0.125) % 0.25) * 90) * 0.08) * 0.75
        end))

        -- 6. Warm Triumphant Orchestral Resolution
        regTrack("peace", synth(4.0, function(t)
            local ch = { { 261.63, 329.63, 392, 523.25 }, { 261.63, 349.23, 440, 523.25 }, { 246.94, 293.66, 392, 493.88 }, { 261.63, 329.63, 392, 523.25 } }
            local c = ch[math.floor(t) % 4 + 1]
            local s = 0
            for _, f in ipairs(c) do s = s + math.sin(2 * math.pi * f * t) + 0.2 * math.sin(2 * math.pi * f * 2 * t) end
            return s * 0.11 * (0.7 + 0.3 * math.sin((t % 1) * math.pi))
        end))
    end)
end

function Audio.setTrack(name) Audio.currentTrack = name end

function Audio.update(dt)
    local target = Audio.muted and 0 or (Audio.trackBaseVol * Audio.volume)
    for name, src in pairs(Audio.tracks) do
        local goal = (name == Audio.currentTrack) and target or 0
        local nxt = lerp(Audio.trackVol[name] or 0, goal, math.min(1, dt * 3.5))
        Audio.trackVol[name] = nxt
        src:setVolume(nxt)
    end
end

function Audio.play(name, pitch, vol)
    if Audio.muted or Audio.volume <= 0.001 then return end
    local pool = Audio.pools[name]
    if not pool or #pool == 0 then return end
    local idx = Audio.index[name] or 1
    local src = pool[idx]
    Audio.index[name] = (idx % #pool) + 1
    src:stop(); src:setPitch(pitch or 1)
    src:setVolume(clamp((vol or Audio.baseVol[name] or 0.4) * Audio.volume, 0.02, 0.95))
    pcall(src.play, src)
end

function Audio.toggleMute() Audio.muted = not Audio.muted end

-- =============================================================================
-- 4. SINGLE MUTABLE STATE TABLE
-- =============================================================================
local S = {
    state = "title", -- title, stageintro, playing, breaking, stageclear, demonetized, scrapbook, paused
    fonts = {}, t = 0, mx = W / 2, my = H / 2, vx = W / 2, vy = 490,

    stageIdx = 1, hype = 38, hypeDisplay = 38, panic = 0, panicDisplay = 0,
    crisisCalmed = false, timer = 72,
    activeTrend = nil, lastTrend = nil, trendTimer = 0,

    jumbotronCanvas = nil, jumbotronHeadline = "WAITING FOR SCOOP...", jumbotronColor = C.newsRed,
    flash = 0, shake = 0, shakeX = 0, shakeY = 0, directorTimer = 0,
    idleTime = 0, tipActive = false, beatCycle = 0,

    breaking = nil,
    scrapbook = {},       -- full list
    chapterPhotos = {},   -- [1..16] best captured snapshot per chapter!
    scrapPage = 1,        -- 1 = Chapters 1..8, 2 = Chapters 9..16
    hoverPolaroid = nil,
    photosTaken = 0,

    peeps = {}, specials = {}, pets = {}, mounds = {}, bombers = {}, bananaPeels = {},
    particles = {}, floaters = {}, confetti = {}, paperSpecks = {}, shrubs = {}, birds = {},
    rainDrops = {}, puddles = {}, fireflies = {},
    ufo = nil, meteor = nil,
    murmurTimer = 0.5,
    lastCursorVisible = nil,
    streak = 0,
    weatherIdx = 1,
    weatherTimer = 0,

    -- Silent auto-updater state
    updateState = "uptodate", -- "checking", "uptodate", "ready"
    updateVersion = nil,
    updateChannel = nil,
    updateRect = { x = 22, y = H - 54, w = 220, h = 34 },

    -- Chapter Select, Endless Sandbox & Achievements state
    isEndless = false,
    chaptersFrom = "title",
    badgesFrom = "title",
    chStats = { bombs = 0, boring = 0 },
    lastPetCount = 0,
    achievements = {}, -- [id] = true
    toasts = {},       -- active slide-in achievement toasts
    badgesRect = { x = W - 196, y = H - 54, w = 174, h = 34 },

    -- Menu / Settings / Persistence
    menuIdx = 1,
    settingsFrom = "title",
    draggingVol = false,
    settings = {
        volume = 0.85,
        muted = false,
        snapTips = true,
        previewBadge = true,
        screenShake = true,
        fullscreen = false,
        highestUnlocked = 1,
        endlessHigh = 0,
        bestStreak = 0,
        lastSeenVersion = "",
    },
    changelogScroll = 0,
    changelogMaxScroll = 0,
    changelogFrom = "title",
}

local CHANGELOG = {
    {
        ver = "v1.2.2", latest = true,
        items = {
            { tag = "NEW", text = "In-game & web Version History audit log + one-time \"What's New\" popup on update." },
        },
    },
    {
        ver = "v1.2.1",
        items = {
            { tag = "NEW", text = "Season 2: The Encore (Chapters 17–20), 5x4 Chapter Select, 3-page Scrapbook, Space/Enter shortcuts, mobile haptics." },
            { tag = "FIX", text = "\"1 SNAP\" singular grammar." },
            { tag = "POLISH", text = "Scrolling Jumbotron headline ticker." },
        },
    },
    {
        ver = "v1.2.0",
        items = {
            { tag = "NEW", text = "Instant Web Edition (PC/tablet/mobile), 4 dynamic weather moods, 6 procedural music tracks, PNG Scrapbook export, silent GitHub auto-updater." },
        },
    },
    {
        ver = "v1.0.0",
        items = {
            { tag = "NEW", text = "Core camera loop, 16-chapter story campaign, Endless Plaza Sandbox, 8 Press Achievements." },
        },
    },
}

local WEATHER_CYCLE = { "sunny", "sunset", "rain", "night" }
local STAGE_WEATHER = {
    [4] = "sunset", [9] = "sunset", [13] = "sunset", [17] = "sunset", [20] = "sunset",
    [8] = "rain",   [10] = "rain",
    [6] = "night",  [7] = "night",  [15] = "night", [16] = "night", [18] = "night",
}

local function curWeather()
    if S.isEndless then
        return WEATHER_CYCLE[((S.weatherIdx - 1) % #WEATHER_CYCLE) + 1]
    end
    return STAGE_WEATHER[S.stageIdx] or "sunny"
end

local function getViewportTransform()
    local winW, winH = W, H
    if love.graphics and love.graphics.getDimensions then
        winW, winH = love.graphics.getDimensions()
    end
    if winW <= 0 or winH <= 0 then return 1, 0, 0, W, H end
    local scale = math.min(winW / W, winH / H)
    local offX = (winW - W * scale) * 0.5
    local offY = (winH - H * scale) * 0.5
    return scale, offX, offY, winW, winH
end

local function screenToVirtual(sx, sy)
    local scale, offX, offY = getViewportTransform()
    if scale <= 0 then return sx, sy end
    return (sx - offX) / scale, (sy - offY) / scale
end

local function syncVirtualMouse()
    if love.mouse and love.mouse.getPosition then
        local ok, sx, sy = pcall(love.mouse.getPosition)
        if ok and sx and sy then
            S.mx, S.my = screenToVirtual(sx, sy)
        end
    end
end

local function curStage()
    return S.isEndless and DATA.endlessStage or DATA.stages[S.stageIdx]
end

local PRESS_KIND = {
    wholesome = true, music = true, burrito = true, alien = true,
    pets = true, truckfix = true, handshake = true, pinata = true,
    festival = true, bust = true, vipslip = true, hero = true, umbrella = true,
    cordplug = true, realmayor = true, bikegen = true, lantern = true, treattrade = true,
}
local PRESS_CHAOS = {
    drama = true, panic = true, sign = true, photobomb = true,
    stale = true, boring = true, tabloid = true, vip = true, debate = true, bakefight = true,
}

local function editorialNote(trendId, stageIdx)
    if trendId == "burrito" or trendId == "pinata" or trendId == "cordplug" then
        return "FACT-CHECK: Verifying the facts defused the hoax in a single broadcast."
    elseif trendId == "bikegen" or trendId == "lantern" or trendId == "treattrade" or trendId == "realmayor" then
        return "EMPATHY: Sharing light, truth, and snacks unites everyone fastest."
    elseif trendId == "alien" then
        return "PERSPECTIVE: Curiosity turned a scary headline into a new neighbor."
    elseif trendId == "tabloid" then
        return "FACT-CHECK: Calm reporting outlasts loud rumors and sensational noise."
    elseif trendId == "handshake" then
        return "EMPATHY: Common ground doesn't shout, yet it unites the whole town."
    elseif trendId == "wholesome" or trendId == "music" or trendId == "pets" or trendId == "truckfix" then
        return "ECHO CHAMBER: Amplifying kindness inspires copycat good deeds."
    elseif trendId == "vipslip" then
        return "AUTHENTICITY: Real, humble moments beat manufactured perfection."
    elseif trendId == "drama" or trendId == "panic" or trendId == "sign" then
        return "ECHO CHAMBER: Fear and gossip spread fast — notice what the lens rewards."
    elseif trendId == "photobomb" then
        return "MEDIA LITERACY: Clout-chasers steal the frame when we feed them airtime."
    elseif trendId == "stale" or trendId == "boring" then
        return "EDITORIAL TIP: Real stories connect people better than hollow filler."
    elseif stageIdx == 5 or stageIdx == 12 or stageIdx == 15 then
        return "FACT-CHECK: In a crisis, pause and verify before spreading the alarm."
    elseif stageIdx <= 4 then
        return "ECHO CHAMBER: Every frame teaches the crowd what gets rewarded next."
    end
    return "HEADLINE LESSON: What we choose to amplify becomes the town's culture."
end

local function computePressRating()
    local kind, chaos = 0, 0
    for _, item in ipairs(S.scrapbook) do
        local tid = item.trendId
        if tid and PRESS_KIND[tid] then kind = kind + 1
        elseif tid and PRESS_CHAOS[tid] then chaos = chaos + 1 end
    end
    local total = kind + chaos
    if total == 0 then
        return { kind = 0, chaos = 0, pct = 50, label = "Neutral Observer", col = C.blockie }
    end
    local pct = math.floor((kind / total) * 100 + 0.5)
    if pct >= 75 then
        return { kind = kind, chaos = chaos, pct = pct, label = "Beacon of Kindness", col = C.mint }
    elseif pct >= 55 then
        return { kind = kind, chaos = chaos, pct = pct, label = "Truth-First Journalist", col = C.teal }
    elseif pct >= 40 then
        return { kind = kind, chaos = chaos, pct = pct, label = "Balanced Reporter", col = C.gold }
    else
        return { kind = kind, chaos = chaos, pct = pct, label = "Chaos Magnet", col = C.newsRed }
    end
end

local function syncCursor()
    local shouldShow = (S.state ~= "playing")
    if S.lastCursorVisible ~= shouldShow then
        love.mouse.setVisible(shouldShow)
        S.lastCursorVisible = shouldShow
    end
end

local function startBackgroundUpdateCheck()
    if S.updateChannel or not love.thread then return end
    if love.system and love.system.getOS() ~= "Windows" then return end
    local ch = love.thread.getChannel("hh_updater")
    ch:clear()
    S.updateChannel = ch
    S.updateState = "checking"
    local workerCode = [[
        local baseUrl, localVer = ...
        local ch = require("love.thread").getChannel("hh_updater")
        local function cleanVer(ver)
            if type(ver) ~= "string" then return nil end
            local s = ver:gsub("^\239\187\191", ""):gsub("^%s+", ""):gsub("%s+$", "")
            local maj, min, pat = s:match("^(%d+)%.(%d+)%.(%d+)$")
            if not maj then return nil end
            return s, tonumber(maj), tonumber(min), tonumber(pat)
        end
        local function isNewer(rv, lv)
            local _, r1, r2, r3 = cleanVer(rv)
            local _, l1, l2, l3 = cleanVer(lv)
            if not r1 or not l1 then return false end
            if r1 ~= l1 then return r1 > l1 end
            if r2 ~= l2 then return r2 > l2 end
            return r3 > l3
        end
        local function fetch(url)
            if not url:match("^https?://[%w%.%-_/:%?&=%%]+$") then return nil end
            local h = io.popen('curl.exe -sL --max-time 5 "' .. url .. '" 2>nul', "r")
            if not h then return nil end
            local body = h:read("*a")
            h:close()
            return body
        end
        local base = baseUrl:gsub("/+$", "")
        local cb = "?t=" .. tostring(os.time())
        local rawVer = fetch(base .. "/version.txt" .. cb)
        local cVer = cleanVer(rawVer)
        if not cVer then
            ch:push({ status = "offline" })
            return
        end
        if isNewer(cVer, localVer) then
            ch:push({ status = "updating", version = cVer })
            local code = fetch(base .. "/game.lua" .. cb)
            if code and #code > 1000 and code:find("love%.load") and code:find("love%.draw") then
                local fn = loadstring(code)
                if fn then
                    ch:push({ status = "ready", version = cVer, code = code })
                    return
                end
            end
            ch:push({ status = "offline" })
            return
        end
        ch:push({ status = "uptodate" })
    ]]
    local ok, th = pcall(love.thread.newThread, workerCode)
    if ok and th then
        th:start(UPDATE_BASE_URL, LOCAL_VERSION)
    else
        S.updateState = "uptodate"
    end
end

local function saveSettings()
    S.settings.volume = clamp(S.settings.volume, 0, 1)
    Audio.volume = S.settings.volume
    Audio.muted = S.settings.muted
    local lines = {
        "volume=" .. string.format("%.3f", S.settings.volume),
        "muted=" .. tostring(S.settings.muted),
        "snapTips=" .. tostring(S.settings.snapTips),
        "previewBadge=" .. tostring(S.settings.previewBadge),
        "screenShake=" .. tostring(S.settings.screenShake),
        "fullscreen=" .. tostring(S.settings.fullscreen),
        "highestUnlocked=" .. tostring(S.settings.highestUnlocked),
        "endlessHigh=" .. tostring(math.floor(S.settings.endlessHigh or 0)),
        "bestStreak=" .. tostring(math.floor(S.settings.bestStreak or 0)),
        "lastSeenVersion=" .. tostring(S.settings.lastSeenVersion or ""),
    }
    pcall(love.filesystem.write, "settings.txt", table.concat(lines, "\n"))
end

local function saveAchievements()
    local lines = {}
    for _, a in ipairs(DATA.achievements) do
        if S.achievements[a.id] then lines[#lines + 1] = a.id .. "=true" end
    end
    pcall(love.filesystem.write, "achievements.txt", table.concat(lines, "\n"))
end

local function loadAchievements()
    S.achievements = {}
    local ok, data = pcall(love.filesystem.read, "achievements.txt")
    if ok and type(data) == "string" then
        for line in data:gmatch("[^\r\n]+") do
            local k, v = line:match("^([%w_]+)=(.+)$")
            if k and v == "true" then S.achievements[k] = true end
        end
    end
end

local function countUnlockedAchievements()
    local n = 0
    for _, a in ipairs(DATA.achievements) do
        if S.achievements[a.id] then n = n + 1 end
    end
    return n
end

local function unlockAchievement(id)
    if S.achievements[id] then return false end
    local meta = nil
    for _, a in ipairs(DATA.achievements) do
        if a.id == id then meta = a; break end
    end
    if not meta then return false end
    S.achievements[id] = true
    saveAchievements()
    S.toasts[#S.toasts + 1] = {
        id = id, title = meta.title, desc = meta.desc, col = meta.col, icon = meta.icon,
        age = 0, duration = 4.2,
    }
    if Audio and Audio.play then Audio.play("actclear", 1.24, 0.55) end
    return true
end

local function loadSettings()
    local ok, data = pcall(love.filesystem.read, "settings.txt")
    if ok and type(data) == "string" then
        for line in data:gmatch("[^\r\n]+") do
            local k, v = line:match("^([%w_]+)=(.+)$")
            if k == "volume" then
                local n = tonumber(v)
                if n then S.settings.volume = clamp(n, 0, 1) end
            elseif k == "muted" then S.settings.muted = (v == "true")
            elseif k == "snapTips" then S.settings.snapTips = (v == "true")
            elseif k == "previewBadge" then S.settings.previewBadge = (v == "true")
            elseif k == "screenShake" then S.settings.screenShake = (v == "true")
            elseif k == "fullscreen" then S.settings.fullscreen = (v == "true")
            elseif k == "highestUnlocked" then
                local n = tonumber(v)
                if n then S.settings.highestUnlocked = clamp(math.floor(n), 1, #DATA.stages) end
            elseif k == "endlessHigh" then
                local n = tonumber(v)
                if n then S.settings.endlessHigh = math.max(0, math.floor(n)) end
            elseif k == "bestStreak" then
                local n = tonumber(v)
                if n then S.settings.bestStreak = math.max(0, math.floor(n)) end
            elseif k == "lastSeenVersion" then
                S.settings.lastSeenVersion = v
            end
        end
    end
    Audio.volume = S.settings.volume
    Audio.muted = S.settings.muted
end

-- =============================================================================
-- 5. FACTORIES & STAGE LOADER
-- =============================================================================
local function initBackdropDecor()
    S.paperSpecks = {}
    for i = 1, 110 do
        S.paperSpecks[#S.paperSpecks + 1] = { x = rnd(0, W), y = rnd(0, H), r = rnd(1, 2.3), a = rnd(0.05, 0.12) }
    end
    S.shrubs = { { x = 148, y = 294, r = 28 }, { x = 224, y = 294, r = 21 }, { x = 1056, y = 294, r = 21 }, { x = 1132, y = 294, r = 28 } }
    S.birds = {}
    local bCols = { C.newsYellow, C.pink, C.teal, C.blockie, C.roundie }
    for i = 1, 7 do
        S.birds[#S.birds + 1] = {
            x = rnd(120, W - 120), y = rnd(335, 620),
            vx = rnd(22, 46) * (i % 2 == 0 and 1 or -1),
            vy = rnd(-10, 10),
            phase = rnd(0, 6.28),
            kind = (i <= 4) and "butterfly" or "bird",
            col = bCols[(i % #bCols) + 1],
        }
    end
    S.confetti = {}
    local cols = { C.newsRed, C.newsYellow, C.mint, C.blockie, C.pink, C.violet }
    for i = 1, 55 do
        S.confetti[#S.confetti + 1] = { x = rnd(0, W), y = rnd(0, H), vx = rnd(-25, 25), vy = rnd(35, 85), rot = rnd(0, 6.28), rspd = rnd(-4, 4), w = rnd(7, 13), h = rnd(4, 8), col = cols[rndi(1, #cols)] }
    end
    S.rainDrops = {}
    for i = 1, 78 do
        S.rainDrops[#S.rainDrops + 1] = { x = rnd(0, W), y = rnd(0, H), spd = rnd(440, 620), len = rnd(14, 24) }
    end
    S.puddles = {
        { x = 280, y = 472, r = 24, ph = 0.0 },
        { x = 490, y = 602, r = 28, ph = 1.4 },
        { x = 820, y = 456, r = 22, ph = 2.7 },
        { x = 945, y = 590, r = 26, ph = 4.1 },
    }
    S.fireflies = {}
    for i = 1, 24 do
        S.fireflies[#S.fireflies + 1] = {
            x = rnd(90, W - 90), y = rnd(190, 645),
            vx = rnd(-16, 16), vy = rnd(-10, 10),
            ph = rnd(0, 6.28), r = rnd(2.2, 3.8),
        }
    end
end

local function makePeep(tribe, x, y)
    local cols = { C.violet, C.newsRed, C.gold, C.mint, C.pink }
    return {
        tribe = tribe, x = x, y = y, tx = x, ty = y, r = 22,
        speed = rnd(54, 78), facing = love.math.random() < 0.5 and 1 or -1,
        bobPhase = rnd(0, 6.28), blinkTimer = rnd(1.5, 4.5), blinkDur = 0,
        mood = "idle", moodTimer = 0, hatStyle = rndi(1, 3), hatColor = cols[rndi(1, #cols)],
        outfit = rndi(1, 6), outfitColor = cols[rndi(1, #cols)], umbrellaColor = cols[rndi(1, #cols)],
        partner = nil, congaPrev = nil, waitTimer = rnd(0.4, 1.8),
        expression = "happy", squashX = 1, squashY = 1, propPhase = rnd(0, 6.28),
    }
end

local function makeBomber(stageIdx)
    local side = love.math.random() < 0.5 and 1 or -1
    local spdBoost = 1 + (stageIdx - 1) * 0.035
    return {
        x = side == 1 and rnd(110, 260) or rnd(W - 260, W - 110),
        y = rnd(PLAZA.y1 + 40, PLAZA.y2 - 40),
        r = 23, facing = 1, bobPhase = rnd(0, 6.28),
        state = "prowl", timer = rnd(1.4, 2.8),
        targetX = W / 2, targetY = 500,
        prowlSpd = 92 * spdBoost, dashSpd = 245 * spdBoost,
    }
end

local function pickNewTarget(p)
    local st = curStage()
    local xMax = (st.hasBank or st.hasNewsVan) and (PLAZA.x2 - 200) or (PLAZA.x2 - 36)
    p.tx = rnd(PLAZA.x1 + 36, xMax)
    p.ty = rnd(PLAZA.y1 + 28, PLAZA.y2 - 24)
end

local function seedDiverseMoments()
    local st = curStage()
    local pool = {}
    for _, p in ipairs(S.peeps) do
        if p.mood == "idle" or (st.mode == "panic" and p.mood == "panic") then pool[#pool + 1] = p end
    end
    local function pop() if #pool == 0 then return nil end return table.remove(pool, rndi(1, #pool)) end

    if st.mode == "panic" and not S.crisisCalmed then
        local calm, mus, signC, foilC = 0, 0, 0, 0
        for _, p in ipairs(S.peeps) do
            if p.mood == "wholesome" then calm = calm + 1
            elseif p.mood == "music" then mus = mus + 1
            elseif p.mood == "sign" then signC = signC + 1
            elseif p.mood == "tinfoil" then foilC = foilC + 1 end
        end
        if calm < 3 then
            local r1, b1
            for i = #pool, 1, -1 do
                if not r1 and pool[i].tribe == "roundie" then r1 = table.remove(pool, i)
                elseif not b1 and pool[i].tribe == "blockie" then b1 = table.remove(pool, i) end
            end
            if r1 and b1 then
                r1.mood, b1.mood = "wholesome", "wholesome"
                r1.moodTimer, b1.moodTimer = rnd(14, 20), rnd(14, 20)
                r1.partner, b1.partner = b1, r1
                r1.expression, b1.expression = "love", "love"
                local mx, my = rnd(310, 960), rnd(400, 610)
                r1.tx, r1.ty = mx - 34, my; b1.tx, b1.ty = mx + 34, my
            end
        end
        if mus < 1 then local m = pop(); if m then m.mood = "music"; m.moodTimer = 18; m.expression = "happy" end end
        if st.hasUFO and foilC < 3 then
            for k = 1, 2 do local f = pop(); if f then f.mood = "tinfoil"; f.moodTimer = 16; f.expression = "gasp" end end
        end
        if signC < 2 then local sg = pop(); if sg then sg.mood = "sign"; sg.moodTimer = 14; sg.expression = "gasp" end end
        return
    end

    if st.isFestival or st.isFinale then
        for i, p in ipairs(S.peeps) do
            if p.mood == "idle" then
                if i % 3 == 0 then p.mood = "conga"; p.moodTimer = 22; p.expression = "happy"
                elseif i % 3 == 1 then p.mood = "wholesome"; p.moodTimer = 22; p.expression = "love"
                else p.mood = "hat"; p.moodTimer = 22; p.expression = "smug" end
            end
        end
        return
    end

    local counts = { hat = 0, conga = 0, drama = 0, wholesome = 0, music = 0, hero = 0, capetrip = 0, juggle = 0 }
    for _, p in ipairs(S.peeps) do if counts[p.mood] ~= nil then counts[p.mood] = counts[p.mood] + 1 end end
    local xMax = (st.hasBank or st.hasNewsVan) and 920 or 1060

    if st.hasHeroes and counts.hero < 2 then
        local h = pop(); if h then h.mood = "hero"; h.moodTimer = 16; h.expression = "smug" end
        local t = pop(); if t then t.mood = "capetrip"; t.moodTimer = 14; t.expression = "gasp" end
    end
    if st.hasTruck and counts.juggle < 2 then
        local j = pop(); if j then j.mood = "juggle"; j.moodTimer = 18; j.expression = "happy" end
    end
    if st.hasBlackout then
        for k = 1, 2 do local ln = pop(); if ln then ln.mood = "lantern"; ln.moodTimer = 18; ln.expression = "love" end end
    end
    if st.hasBakeoff then
        local b1 = pop(); if b1 then b1.mood = "bakefight"; b1.moodTimer = 16; b1.expression = "mad" end
        local b2 = pop(); if b2 then b2.mood = "treattrade"; b2.moodTimer = 16; b2.expression = "love" end
    end
    if st.isEndless then
        local foilN, musN = 0, 0
        for _, p in ipairs(S.peeps) do
            if p.mood == "tinfoil" then foilN = foilN + 1
            elseif p.mood == "music" then musN = musN + 1 end
        end
        if foilN < 2 then local f = pop(); if f then f.mood = "tinfoil"; f.moodTimer = 16; f.expression = "gasp" end end
        if musN < 1 then local m = pop(); if m then m.mood = "music"; m.moodTimer = 18; m.expression = "happy" end end
    end
    if counts.hat < 2 then local a = pop(); if a then a.mood = "hat"; a.moodTimer = rnd(14, 20); a.expression = "smug" end end
    if counts.conga < 2 then
        local l = pop()
        if l then
            l.mood = "conga"; l.moodTimer = 18; l.congaPrev = nil
            local f = pop(); if f then f.mood = "conga"; f.moodTimer = 18; f.congaPrev = l end
        end
    end
    if counts.drama < 2 then
        local c1, c2 = pop(), pop()
        if c1 and c2 then
            c1.mood, c2.mood = "drama", "drama"
            c1.moodTimer, c2.moodTimer = 16, 16
            c1.partner, c2.partner = c2, c1
            c1.expression, c2.expression = "mad", "gasp"
            local mx, my = rnd(210, xMax), rnd(400, 610)
            c1.tx, c1.ty = mx - 38, my; c2.tx, c2.ty = mx + 38, my
        end
    end
    if counts.wholesome < 2 then
        local r1, b1
        for i = #pool, 1, -1 do
            if not r1 and pool[i].tribe == "roundie" then r1 = table.remove(pool, i)
            elseif not b1 and pool[i].tribe == "blockie" then b1 = table.remove(pool, i) end
        end
        if r1 and b1 then
            r1.mood, b1.mood = "wholesome", "wholesome"
            r1.moodTimer, b1.moodTimer = 18, 18
            r1.partner, b1.partner = b1, r1
            r1.expression, b1.expression = "love", "love"
            local mx, my = rnd(210, xMax), rnd(400, 610)
            r1.tx, r1.ty = mx - 36, my; b1.tx, b1.ty = mx + 36, my
        end
    end
end

local function spawnStageSpecials(st)
    S.specials, S.pets, S.mounds, S.bananaPeels = {}, {}, {}, {}
    S.ufo, S.meteor = nil, nil

    if st.hasBank then
        S.bananaPeels = { { x = 520, y = 510 }, { x = 760, y = 585 }, { x = 350, y = 445 } }
        local b1 = { role = "bandit", x = 940, y = 470, tx = 520, ty = 505, facing = -1, bobPhase = 0, sub = "sneak", timer = 4.0, r = 24 }
        local b2 = { role = "bandit", x = 760, y = 585, tx = 350, ty = 445, facing = -1, bobPhase = 1.6, sub = "trip", timer = 4.2, r = 24 }
        local sh = { role = "sheriff", x = 230, y = 515, tx = 760, ty = 585, facing = 1, bobPhase = 0.5, sub = "chase", timer = 4.0, r = 25, targetBandit = b1 }
        S.specials = { b1, b2, sh }
    end
    if st.hasPodium or st.hasDoubleCrisis then
        S.specials[#S.specials + 1] = { role = "president", x = 230, y = 398, tx = 230, ty = 398, facing = 1, bobPhase = 0, sub = "panic", timer = 4.5, r = 26 }
    end
    if st.saucerShadow then
        S.ufo = { x = -120, y = 260, shadowOnly = true }
    end
    if st.hasUFO or st.hasDoubleCrisis then
        S.ufo = { x = 640, y = 335, shadowOnly = false }
        S.specials[#S.specials + 1] = { role = "alien", x = 640, y = 490, tx = 640, ty = 490, facing = 1, bobPhase = 0, sub = "wave", timer = 4.0, r = 24 }
    end
    if st.hasDoubleCrisis then
        S.meteor = { x = 1040, y = 210, isPinata = false }
    end
    if st.hasPets then
        for i = 1, 9 do
            S.pets[#S.pets + 1] = {
                kind = (i % 2 == 0) and "cat" or "puppy",
                x = rnd(180, 1080), y = rnd(390, 620),
                tx = rnd(180, 1080), ty = rnd(390, 620),
                bob = rnd(0, 6.28), facing = 1, timer = rnd(1.5, 3.5),
            }
        end
    end
    if st.isEndless then
        S.specials[#S.specials + 1] = { role = "president", x = 230, y = 398, tx = 230, ty = 398, facing = 1, bobPhase = 0, sub = "burrito", timer = 4.5, r = 26 }
    end
    if st.hasVIP then
        S.specials[#S.specials + 1] = { role = "vip", x = 640, y = 500, tx = 400, ty = 510, facing = 1, bobPhase = 0, sub = "pose", timer = 3.5, r = 25 }
        S.specials[#S.specials + 1] = { role = "guard", x = 580, y = 510, tx = 400, ty = 510, facing = 1, bobPhase = 0.8, sub = "guard", timer = 9, r = 24 }
        S.specials[#S.specials + 1] = { role = "guard", x = 700, y = 510, tx = 400, ty = 510, facing = -1, bobPhase = 1.6, sub = "guard", timer = 9, r = 24 }
    end
    if st.hasTruck then
        S.specials[#S.specials + 1] = { role = "mechanic", x = 640, y = 520, tx = 640, ty = 520, facing = 1, bobPhase = 0, sub = "fix", timer = 4.2, r = 24 }
    end
    if st.hasMoles then
        local spots = { { 260, 440 }, { 520, 410 }, { 780, 460 }, { 400, 600 }, { 920, 585 } }
        for i, sp in ipairs(spots) do
            S.mounds[#S.mounds + 1] = { x = sp[1], y = sp[2], up = (i == 2 or i == 4), timer = rnd(1.8, 3.8) }
        end
    end
    if st.hasDebate then
        S.specials[#S.specials + 1] = { role = "mayorR", x = 440, y = 470, tx = 440, ty = 470, facing = 1, bobPhase = 0, sub = "argue", timer = 4.0, r = 25 }
        S.specials[#S.specials + 1] = { role = "mayorB", x = 840, y = 470, tx = 840, ty = 470, facing = -1, bobPhase = 1.2, sub = "argue", timer = 4.0, r = 25 }
    end
    if st.hasDeepfake then
        S.specials[#S.specials + 1] = { role = "robotmayor", x = 410, y = 492, tx = 470, ty = 505, facing = 1, bobPhase = 0, sub = "glitch", timer = 3.5, r = 25 }
        S.specials[#S.specials + 1] = { role = "realmayor", x = 860, y = 495, tx = 760, ty = 515, facing = -1, bobPhase = 1.1, sub = "help", timer = 4.0, r = 25 }
    end
    if st.hasBlackout then
        S.specials[#S.specials + 1] = { role = "bikegen", x = 640, y = 578, tx = 640, ty = 578, facing = 1, bobPhase = 0, sub = "pedal", timer = 99, r = 28 }
    end
    if st.hasBakeoff then
        S.specials[#S.specials + 1] = { role = "donuts", x = 390, y = 510, tx = 390, ty = 510, facing = 1, bobPhase = 0.2, sub = "table", timer = 99, r = 28 }
        S.specials[#S.specials + 1] = { role = "brownies", x = 890, y = 510, tx = 890, ty = 510, facing = -1, bobPhase = 1.4, sub = "table", timer = 99, r = 28 }
    end
    if st.isFestival or st.isFinale then
        S.specials = {
            { role = "sheriff",   x = 240, y = 470, tx = 240, ty = 470, facing = 1,  bobPhase = 0.2, sub = "party",   timer = 99, r = 25 },
            { role = "bandit",    x = 325, y = 475, tx = 325, ty = 475, facing = -1, bobPhase = 1.1, sub = "party",   timer = 99, r = 24 },
            { role = "alien",     x = 640, y = 520, tx = 640, ty = 520, facing = 1,  bobPhase = 0.5, sub = "wave",    timer = 99, r = 24 },
            { role = "president", x = 960, y = 475, tx = 960, ty = 475, facing = -1, bobPhase = 2.0, sub = "burrito", timer = 99, r = 26 },
        }
        if st.isFinale then
            S.pets = {
                { kind = "cat", x = 460, y = 560, tx = 560, ty = 560, bob = 0, facing = 1, timer = 2 },
                { kind = "puppy", x = 760, y = 570, tx = 700, ty = 570, bob = 1, facing = -1, timer = 2 },
            }
        end
    end
end

local function loadStage(idx, resetAll, showIntro)
    S.isEndless = false
    S.stageIdx = idx
    local st = DATA.stages[idx]
    S.hype = st.startHype; S.hypeDisplay = st.startHype
    S.panic = (st.mode == "panic") and 100 or 0; S.panicDisplay = S.panic
    S.crisisCalmed = false
    S.timer = st.timer
    S.chStats = { bombs = 0, boring = 0 }
    S.streak = 0
    S.activeTrend = nil; S.lastTrend = nil; S.trendTimer = 0
    S.directorTimer = 1.8
    -- 10-second hint delay: DO NOT show "SNAP HERE!" at stage start!
    S.idleTime = 0
    S.tipActive = false
    S.breaking = nil; S.flash = 0; S.particles = {}; S.floaters = {}

    if resetAll then
        for _, item in ipairs(S.scrapbook) do if item.canvas then pcall(item.canvas.release, item.canvas) end end
        S.scrapbook = {}; S.chapterPhotos = {}; S.scrapPage = 1
        S.photosTaken = 0; S.jumbotronCanvas = nil
        S.jumbotronHeadline = "WAITING FOR SCOOP..."; S.jumbotronColor = C.newsRed
    end

    S.jumbotronHeadline = st.hasDoubleCrisis and "GLITCH! METEOR APPROACHING?!" or (st.hasUFO and "UFO OVER THE PLAZA!" or (st.hasBank and "CANDY-BANK VAULT OPEN!" or S.jumbotronHeadline))
    S.jumbotronColor = st.accent

    S.peeps = {}
    local xMax = (st.hasBank or st.hasNewsVan) and (PLAZA.x2 - 200) or (PLAZA.x2 - 40)
    for i = 1, st.folx do
        local p = makePeep((i % 2 == 0) and "roundie" or "blockie", rnd(PLAZA.x1 + 40, xMax), rnd(PLAZA.y1 + 40, PLAZA.y2 - 30))
        if st.mode == "panic" then p.mood = "panic"; p.expression = "panic"; p.speed = rnd(115, 148) end
        pickNewTarget(p); S.peeps[#S.peeps + 1] = p
    end

    S.bombers = {}
    for i = 1, st.bombers do S.bombers[#S.bombers + 1] = makeBomber(idx) end

    spawnStageSpecials(st)
    seedDiverseMoments()
    Audio.setTrack(st.music)
    S.state = showIntro and "stageintro" or "playing"
end

local function loadEndlessSandbox(showIntro)
    S.isEndless = true
    local st = DATA.endlessStage
    S.stageIdx = 1
    S.hype = st.startHype; S.hypeDisplay = st.startHype
    S.panic = 0; S.panicDisplay = 0
    S.crisisCalmed = false
    S.timer = 9999
    S.chStats = { bombs = 0, boring = 0 }
    S.streak = 0; S.weatherIdx = 1; S.weatherTimer = 0
    S.activeTrend = nil; S.lastTrend = nil; S.trendTimer = 0
    S.directorTimer = 1.6
    S.idleTime = 0; S.tipActive = false
    S.breaking = nil; S.flash = 0; S.particles = {}; S.floaters = {}
    S.jumbotronHeadline = "ENDLESS PLAZA — ALL EVENTS LIVE!"
    S.jumbotronColor = C.gold
    S.peeps = {}
    for i = 1, st.folx do
        local p = makePeep((i % 2 == 0) and "roundie" or "blockie", rnd(PLAZA.x1 + 40, PLAZA.x2 - 200), rnd(PLAZA.y1 + 40, PLAZA.y2 - 30))
        pickNewTarget(p); S.peeps[#S.peeps + 1] = p
    end
    S.bombers = {}
    for i = 1, st.bombers do S.bombers[#S.bombers + 1] = makeBomber(8) end
    spawnStageSpecials(st)
    seedDiverseMoments()
    Audio.setTrack(st.music)
    S.state = showIntro and "stageintro" or "playing"
    syncCursor()
end

local function startNewRun()
    Audio.play("click", 1.1)
    loadStage(1, true, true)
end

local function addShake(a)
    if S.settings.screenShake then
        S.shake = math.min(18, math.max(S.shake, a))
    end
end

local function spawnParticles(x, y, count, col, sMin, sMax, rMin, rMax)
    for i = 1, count do
        local a, sp = rnd(0, math.pi * 2), rnd(sMin or 40, sMax or 160)
        S.particles[#S.particles + 1] = { x = x, y = y, vx = math.cos(a) * sp, vy = math.sin(a) * sp - 45, r = rnd(rMin or 3, rMax or 7), col = col, life = rnd(0.4, 0.85), maxLife = 0.85 }
    end
end

-- =============================================================================
-- 6. TREND CONTAGION
-- =============================================================================
local function applyTrendContagion(trendId)
    local st = curStage()
    if st.mode == "panic" then
        if S.crisisCalmed then return end
        local calmed = 0
        for _, p in ipairs(S.peeps) do
            if p.mood == "panic" and calmed < 5 then
                p.mood = "wholesome"; p.expression = "love"; p.speed = 65; calmed = calmed + 1
            end
        end
        spawnParticles(W / 2, 480, 18, C.mint, 60, 220, 4, 8)
        return
    end

    S.activeTrend = trendId; S.trendTimer = 13.0
    if trendId == "hat" or trendId == "conga" or trendId == "festival" then Audio.setTrack("dance")
    else Audio.setTrack(st.music) end

    if trendId == "hat" then
        for i, p in ipairs(S.peeps) do
            if i <= math.floor(#S.peeps * 0.5) then p.mood = "hat"; p.moodTimer = 16; p.expression = "smug" end
        end
    elseif trendId == "conga" then
        local prev
        for i = 1, math.min(#S.peeps, 9) do
            local p = S.peeps[i]; p.mood = "conga"; p.moodTimer = 16; p.congaPrev = prev; prev = p
        end
    elseif trendId == "drama" then
        for i = 1, math.floor(#S.peeps * 0.55) do
            local p = S.peeps[i]; p.mood = "drama"; p.moodTimer = 14; p.expression = (i % 2 == 0) and "gasp" or "mad"
        end
    elseif trendId == "wholesome" or trendId == "pets" or trendId == "handshake" then
        for i = 1, math.min(#S.peeps, 8) do
            S.peeps[i].mood = "wholesome"; S.peeps[i].moodTimer = 15; S.peeps[i].expression = "love"
        end
        spawnParticles(W / 2, 480, 22, C.pink, 60, 240, 5, 9)
    end
end

-- =============================================================================
-- 7. VECTOR ICON & CHARACTER RENDERERS
-- =============================================================================
local function drawHeart(x, y, r, col)
    love.graphics.push(); love.graphics.translate(x, y)
    setColor(col)
    love.graphics.circle("fill", -r * 0.48, -r * 0.25, r * 0.56)
    love.graphics.circle("fill", r * 0.48, -r * 0.25, r * 0.56)
    love.graphics.polygon("fill", -r, -r * 0.05, r, -r * 0.05, 0, r * 0.95)
    love.graphics.setLineWidth(2); setColor(C.ink)
    love.graphics.circle("line", -r * 0.48, -r * 0.25, r * 0.56)
    love.graphics.circle("line", r * 0.48, -r * 0.25, r * 0.56)
    love.graphics.line(-r * 0.94, r * 0.04, 0, r * 0.95, r * 0.94, r * 0.04)
    love.graphics.pop()
end

local function drawIceCream(x, y, dir, dropped)
    love.graphics.push(); love.graphics.translate(x, y)
    if dropped then love.graphics.rotate(1.4 * dir) end
    love.graphics.setLineWidth(2.2); setColor({ 0.88, 0.66, 0.38 })
    love.graphics.polygon("fill", -5.5, 0, 5.5, 0, 0, 13); setColor(C.ink)
    love.graphics.polygon("line", -5.5, 0, 5.5, 0, 0, 13); setColor(C.pink)
    love.graphics.circle("fill", 0, -5, 6.5); setColor(C.ink)
    love.graphics.circle("line", 0, -5, 6.5); love.graphics.pop()
end

local function drawBurrito(x, y, sc)
    love.graphics.push(); love.graphics.translate(x, y); love.graphics.rotate(-0.4); love.graphics.scale(sc or 1, sc or 1)
    setColor({ 0.96, 0.84, 0.56 }); love.graphics.rectangle("fill", -11, -5, 22, 10, 5, 5)
    setColor({ 0.78, 0.82, 0.86 }); love.graphics.rectangle("fill", 0, -5.5, 11, 11, 4, 4)
    setColor(C.ink); love.graphics.setLineWidth(2.2); love.graphics.rectangle("line", -11, -5, 22, 10, 5, 5)
    love.graphics.pop()
end

local function drawHat(x, y, style, col, sc)
    love.graphics.push(); love.graphics.translate(x, y); love.graphics.scale(sc or 1, sc or 1); love.graphics.setLineWidth(2.6)
    if style == 1 then
        setColor(col); love.graphics.rectangle("fill", -15, -28, 30, 24, 4, 4)
        setColor(C.newsYellow); love.graphics.rectangle("fill", -15, -10, 30, 6)
        setColor(col); love.graphics.ellipse("fill", 0, -3, 24, 6)
        setColor(C.ink); love.graphics.rectangle("line", -15, -28, 30, 24, 4, 4); love.graphics.ellipse("line", 0, -3, 24, 6)
    elseif style == 2 then
        setColor(col); love.graphics.polygon("fill", -18, 0, 0, -34, 18, 0); setColor(C.ink); love.graphics.polygon("line", -18, 0, 0, -34, 18, 0)
        setColor(C.newsYellow); love.graphics.circle("fill", 0, -35, 6); setColor(C.ink); love.graphics.circle("line", 0, -35, 6)
    elseif style == 4 then -- shiny tin-foil cone!
        setColor(C.silver); love.graphics.polygon("fill", -18, 0, 0, -36, 18, 0)
        setColor({ 1, 1, 1 }, 0.7); love.graphics.polygon("fill", -8, -4, 0, -30, 2, -4)
        setColor(C.ink); love.graphics.polygon("line", -18, 0, 0, -36, 18, 0)
        love.graphics.line(0, -36, 0, -44); setColor(C.alien); love.graphics.circle("fill", 0, -45, 4)
    else
        setColor(col); love.graphics.ellipse("fill", -2, -8, 22, 11); setColor(C.ink); love.graphics.ellipse("line", -2, -8, 22, 11)
        love.graphics.line(0, -18, 3, -24)
    end
    love.graphics.pop()
end

local function drawSpeechBubble(x, y, icon, col)
    y = y + math.sin(S.t * 4.5 + x * 0.05) * 2.5
    love.graphics.setLineWidth(2.4); setColor({ 1, 0.99, 0.95 })
    love.graphics.circle("fill", x, y, 16)
    love.graphics.polygon("fill", x - 5, y + 12, x + 5, y + 12, x, y + 20)
    setColor(col or C.ink); love.graphics.circle("line", x, y, 16)
    setColor(C.ink); love.graphics.setLineWidth(2); love.graphics.line(x - 4, y + 15, x, y + 20, x + 4, y + 15)

    if icon == "heart" then drawHeart(x, y + 1, 6.2, C.pink)
    elseif icon == "icecream" then drawIceCream(x, y + 1, 1, false)
    elseif icon == "money" then
        setColor({ 0.85, 0.72, 0.42 }); love.graphics.circle("fill", x, y + 2, 8); setColor(C.ink); love.graphics.circle("line", x, y + 2, 8)
        love.graphics.setFont(S.fonts.tiny); love.graphics.printf("$", x - 8, y - 5, 16, "center")
    elseif icon == "megaphone" then
        setColor(C.newsRed); love.graphics.polygon("fill", x - 7, y - 2, x + 6, y - 7, x + 6, y + 7, x - 7, y + 2)
        setColor(C.ink); love.graphics.polygon("line", x - 7, y - 2, x + 6, y - 7, x + 6, y + 7, x - 7, y + 2)
    elseif icon == "music" then
        setColor(C.teal); love.graphics.circle("fill", x - 3, y + 4, 4); setColor(C.ink); love.graphics.circle("line", x - 3, y + 4, 4)
        love.graphics.line(x + 1, y + 4, x + 1, y - 8, x + 8, y - 5)
    elseif icon == "panic" then drawOutlinedText("!", S.fonts.med, x - 12, y - 12, 24, "center", C.newsRed, C.ink, 1.5)
    elseif icon == "burrito" then drawBurrito(x, y + 1, 0.82)
    elseif icon == "star" then
        setColor(C.gold); love.graphics.circle("fill", x, y, 7); setColor(C.ink); love.graphics.circle("line", x, y, 7)
    elseif icon == "peace" then
        setColor(C.mint); love.graphics.circle("line", x, y, 8); love.graphics.line(x, y - 8, x, y + 8)
        love.graphics.line(x, y, x - 6, y + 5); love.graphics.line(x, y, x + 6, y + 5)
    elseif icon == "hat" then drawHat(x, y + 8, 2, C.violet, 0.42)
    elseif icon == "foil" then drawHat(x, y + 8, 4, C.silver, 0.42)
    end
end

local function drawPeep(p)
    local isPanicking = (p.mood == "panic")
    local hop = math.abs(math.sin(p.bobPhase)) * ((p.mood == "conga" or isPanicking) and 11 or 4.8)
    local tilt = (p.mood == "conga") and (math.sin(p.bobPhase) * 0.20) or ((p.mood == "drama" or isPanicking) and (math.sin(S.t * 14 + p.propPhase) * 0.15) or 0)
    if p.mood == "capetrip" then tilt = 0.65 + math.sin(S.t * 8) * 0.18 end

    setColor(C.shadow); love.graphics.ellipse("fill", p.x, p.y + 22, 23 - hop * 0.22, 8)
    love.graphics.push(); love.graphics.translate(p.x, p.y - hop); love.graphics.rotate(tilt); love.graphics.scale(p.squashX, p.squashY)

    -- Cardboard cape for Super-Hero Craze!
    if p.mood == "hero" or p.mood == "capetrip" then
        setColor(C.newsRed)
        love.graphics.polygon("fill", -14, -8, -28 * p.facing - 6, 24, 14, 18)
        setColor(C.ink); love.graphics.setLineWidth(2.6)
        love.graphics.polygon("line", -14, -8, -28 * p.facing - 6, 24, 14, 18)
    end

    -- Swinging legs & shoes
    local stride = math.sin(p.bobPhase) * 8
    love.graphics.setLineWidth(3); setColor(C.ink)
    love.graphics.line(-8, 13, -8 - stride, 22); love.graphics.line(8, 13, 8 + stride, 22)
    love.graphics.ellipse("fill", -8 - stride + p.facing * 2, 23, 5.5, 3.2)
    love.graphics.ellipse("fill", 8 + stride + p.facing * 2, 23, 5.5, 3.2)

    if p.outfit == 3 then
        setColor(p.outfitColor); love.graphics.rectangle("fill", -18 * p.facing - 8, -8, 16, 22, 6, 6)
        setColor(C.ink); love.graphics.setLineWidth(2.5); love.graphics.rectangle("line", -18 * p.facing - 8, -8, 16, 22, 6, 6)
    end

    love.graphics.setLineWidth(3)
    if p.tribe == "roundie" then
        setColor(C.roundie); love.graphics.circle("fill", 0, 0, p.r)
        setColor(C.roundieSh); love.graphics.arc("fill", "pie", 0, 0, p.r, 0.2, 2.3)
        setColor(C.roundie); love.graphics.circle("fill", -3, -3, p.r - 4)
        setColor(C.ink); love.graphics.circle("line", 0, 0, p.r)
    else
        setColor(C.blockie); love.graphics.rectangle("fill", -20, -20, 40, 40, 8, 8)
        setColor(C.blockieSh); love.graphics.rectangle("fill", -20, 5, 40, 15, 6, 6)
        setColor(C.ink); love.graphics.rectangle("line", -20, -20, 40, 40, 8, 8)
    end

    -- Outfits
    if p.outfit == 1 then
        setColor(p.outfitColor); love.graphics.polygon("fill", -2, 8, 2, 8, 4, 17, 0, 21, -4, 17)
        setColor(C.ink); love.graphics.setLineWidth(1.8); love.graphics.polygon("line", -2, 8, 2, 8, 4, 17, 0, 21, -4, 17)
    elseif p.outfit == 2 then
        setColor(p.outfitColor); love.graphics.polygon("fill", -9, 9, 0, 13, -9, 17); love.graphics.polygon("fill", 9, 9, 0, 13, 9, 17)
        setColor(C.ink); love.graphics.setLineWidth(1.8); love.graphics.polygon("line", -9, 9, 0, 13, -9, 17); love.graphics.polygon("line", 9, 9, 0, 13, 9, 17)
    elseif p.outfit == 5 then
        love.graphics.setLineWidth(2.8); setColor(C.ink); love.graphics.arc("line", "open", 0, -4, 22, math.pi + 0.15, math.pi * 2 - 0.15)
        setColor(p.outfitColor); love.graphics.ellipse("fill", -22, -2, 5, 9); love.graphics.ellipse("fill", 22, -2, 5, 9)
        setColor(C.ink); love.graphics.setLineWidth(2); love.graphics.ellipse("line", -22, -2, 5, 9); love.graphics.ellipse("line", 22, -2, 5, 9)
    elseif p.outfit == 6 and p.mood ~= "hat" and p.mood ~= "tinfoil" then
        setColor(C.gold); love.graphics.polygon("fill", -9, -18, -10, -29, -3, -23, 0, -31, 3, -23, 10, -29, 9, -18)
        setColor(C.ink); love.graphics.setLineWidth(2); love.graphics.polygon("line", -9, -18, -10, -29, -3, -23, 0, -31, 3, -23, 10, -29, 9, -18)
    end

    -- Swinging mitten hands
    local armY = (isPanicking or p.mood == "conga" or p.mood == "juggle") and (-12 + math.sin(p.bobPhase * 1.6) * 5) or (3 + math.sin(p.bobPhase) * 4)
    love.graphics.setLineWidth(2.5); setColor(C.ink)
    love.graphics.line(-19, 1, -26, armY); love.graphics.line(19, 1, 26, armY)
    setColor(p.tribe == "roundie" and C.roundie or C.blockie)
    love.graphics.circle("fill", -26, armY, 4.3); love.graphics.circle("fill", 26, armY, 4.3)
    setColor(C.ink); love.graphics.circle("line", -26, armY, 4.3); love.graphics.circle("line", 26, armY, 4.3)

    -- Blush + eyes + brows + mouth
    local dir = p.facing
    setColor(C.blush); love.graphics.ellipse("fill", -11 + dir * 2, 1, 4.4, 2.7); love.graphics.ellipse("fill", 11 + dir * 2, 1, 4.4, 2.7)
    local ex1, ex2, ey = -7 + dir * 2, 7 + dir * 2, -5
    setColor(C.ink)
    if p.blinkDur > 0 then
        love.graphics.setLineWidth(2.4); love.graphics.line(ex1 - 4, ey, ex1 + 4, ey); love.graphics.line(ex2 - 4, ey, ex2 + 4, ey)
    elseif p.expression == "love" then
        love.graphics.setLineWidth(2.2); love.graphics.arc("line", "open", ex1, ey + 1, 4, math.pi + 0.1, math.pi * 2 - 0.1); love.graphics.arc("line", "open", ex2, ey + 1, 4, math.pi + 0.1, math.pi * 2 - 0.1)
    else
        local er = (p.expression == "gasp" or isPanicking) and 4.3 or 3.0
        love.graphics.circle("fill", ex1, ey, er); love.graphics.circle("fill", ex2, ey, er)
        setColor({ 1, 1, 1 }); love.graphics.circle("fill", ex1 - 1, ey - 1, 1.2); love.graphics.circle("fill", ex2 - 1, ey - 1, 1.2)
    end
    setColor(C.ink); love.graphics.setLineWidth(2.4)
    if p.expression == "gasp" or isPanicking then love.graphics.circle("fill", dir * 2, 5, 5)
    elseif p.expression == "mad" or p.expression == "sad" then love.graphics.arc("line", "open", dir * 2, 9, 5.5, math.pi + 0.25, math.pi * 2 - 0.25)
    else love.graphics.arc("line", "open", dir * 2, 2, 6.5, 0.15, math.pi - 0.15) end

    if p.mood == "hat" then drawHat(0, -18, p.hatStyle, p.hatColor, 1.05)
    elseif p.mood == "tinfoil" then drawHat(0, -18, 4, C.silver, 1.08)
    elseif p.mood == "wholesome" then drawIceCream(24 * dir, 1, dir, false)
    elseif p.mood == "juggle" then
        drawIceCream(-22, -22 + math.sin(S.t * 10) * 10, -1, false)
        drawIceCream(22, -22 - math.sin(S.t * 10) * 10, 1, false)
    end

    -- Colorful cartoon umbrella during Cozy Rain Shower!
    if curWeather() == "rain" and p.mood ~= "sign" then
        local ux, uy = 6 * dir, -28
        setColor(C.ink); love.graphics.setLineWidth(2.6)
        love.graphics.line(18 * dir, 0, ux, uy)
        local uCol = p.umbrellaColor or C.blockie
        setColor(uCol); love.graphics.arc("fill", "pie", ux, uy + 2, 24, math.pi, math.pi * 2)
        setColor({ 1, 1, 1 }, 0.32); love.graphics.arc("fill", "pie", ux - 6, uy + 2, 16, math.pi + 0.15, math.pi + 1.0)
        setColor(C.ink); love.graphics.setLineWidth(2.4); love.graphics.arc("line", "open", ux, uy + 2, 24, math.pi, math.pi * 2)
        love.graphics.line(ux - 24, uy + 2, ux + 24, uy + 2)
        love.graphics.circle("fill", ux, uy - 22, 2.5)
    end
    love.graphics.pop()

    local by = p.y - hop - 48
    if p.mood == "hat" then drawSpeechBubble(p.x, by - 14, "hat", C.violet)
    elseif p.mood == "tinfoil" then drawSpeechBubble(p.x, by - 14, "foil", C.silver)
    elseif p.mood == "conga" then drawSpeechBubble(p.x, by, "music", C.orange)
    elseif p.mood == "drama" then drawSpeechBubble(p.x, by, "megaphone", C.newsRed)
    elseif p.mood == "wholesome" then drawSpeechBubble(p.x, by, "heart", C.pink)
    elseif p.mood == "music" then drawSpeechBubble(p.x, by, "peace", C.teal)
    elseif p.mood == "hero" or p.mood == "capetrip" then drawSpeechBubble(p.x, by, "star", C.violet)
    elseif p.mood == "juggle" then drawSpeechBubble(p.x, by, "icecream", C.pink)
    elseif p.mood == "lantern" then drawSpeechBubble(p.x, by, "heart", C.newsYellow)
    elseif p.mood == "bakefight" then drawSpeechBubble(p.x, by, "megaphone", C.orange)
    elseif p.mood == "treattrade" then drawSpeechBubble(p.x, by, "icecream", C.pink)
    elseif p.mood == "panic" then drawSpeechBubble(p.x, by, "panic", C.newsRed)
    elseif p.mood == "sign" then
        drawPanel(p.x - 50, p.y - hop - 64, 100, 32, 6, { 0.99, 0.94, 0.72 }, 2.4, 2)
        drawOutlinedText("END NEAR?", S.fonts.tiny, p.x - 50, p.y - hop - 60, 100, "center", C.newsRed, C.paper, 0)
        drawOutlinedText("(MAYBE?)", S.fonts.tiny, p.x - 50, p.y - hop - 46, 100, "center", C.ink, C.paper, 0)
    end
end

local function drawPet(pet)
    local hop = math.abs(math.sin(pet.bob)) * 5
    setColor(C.shadow); love.graphics.ellipse("fill", pet.x, pet.y + 12, 14, 5)
    love.graphics.push(); love.graphics.translate(pet.x, pet.y - hop); love.graphics.setLineWidth(2.5)
    if pet.kind == "cat" then
        setColor({ 0.98, 0.74, 0.42 })
        love.graphics.polygon("fill", -10, -4, -12, -16, -2, -9)
        love.graphics.polygon("fill", 10, -4, 12, -16, 2, -9)
        love.graphics.circle("fill", 0, 0, 12)
        setColor(C.ink)
        love.graphics.polygon("line", -10, -4, -12, -16, -2, -9)
        love.graphics.polygon("line", 10, -4, 12, -16, 2, -9)
        love.graphics.circle("line", 0, 0, 12)
    else
        setColor({ 0.78, 0.56, 0.34 })
        love.graphics.ellipse("fill", -11, 2, 5, 9); love.graphics.ellipse("fill", 11, 2, 5, 9)
        love.graphics.circle("fill", 0, 0, 13)
        setColor(C.ink)
        love.graphics.ellipse("line", -11, 2, 5, 9); love.graphics.ellipse("line", 11, 2, 5, 9)
        love.graphics.circle("line", 0, 0, 13)
    end
    setColor(C.ink); love.graphics.circle("fill", -4, -2, 2); love.graphics.circle("fill", 4, -2, 2); love.graphics.circle("fill", 0, 3, 2)
    love.graphics.pop()
end

local function drawSpecial(sp)
    local hop = math.abs(math.sin(sp.bobPhase)) * ((sp.sub == "party") and 11 or 6)
    setColor(C.shadow); love.graphics.ellipse("fill", sp.x, sp.y + 23, 25, 9)
    love.graphics.push(); love.graphics.translate(sp.x, sp.y - hop)
    if sp.sub == "trip" or sp.sub == "slip" then love.graphics.rotate(0.65 + math.sin(S.t * 8) * 0.25) end
    love.graphics.setLineWidth(3); setColor(C.ink)
    local st = math.sin(sp.bobPhase) * 8
    love.graphics.line(-9, 13, -9 - st, 22); love.graphics.line(9, 13, 9 + st, 22)

    if sp.role == "bandit" then
        setColor({ 0.96, 0.96, 0.96 }); love.graphics.rectangle("fill", -21, -21, 42, 42, 10, 10)
        setColor(C.ink); for sy = -14, 14, 10 do love.graphics.rectangle("fill", -20, sy, 40, 4) end
        love.graphics.rectangle("line", -21, -21, 42, 42, 10, 10)
        love.graphics.rectangle("fill", -17, -11, 34, 10, 5, 5)
        setColor({ 1, 1, 1 }); love.graphics.circle("fill", -7, -6, 3.2); love.graphics.circle("fill", 7, -6, 3.2)
        if sp.sub == "hide" then
            setColor(C.leaf); love.graphics.circle("fill", 0, 6, 22); setColor(C.ink); love.graphics.circle("line", 0, 6, 22)
            setColor(C.ink); love.graphics.rectangle("fill", -12, -3, 24, 7, 3, 3)
            setColor({ 1, 1, 1 }); love.graphics.circle("fill", -5, 0, 2.2); love.graphics.circle("fill", 5, 0, 2.2)
        elseif sp.sub ~= "party" then
            setColor({ 0.88, 0.74, 0.44 }); love.graphics.circle("fill", -24 * sp.facing, 2, 14); setColor(C.ink); love.graphics.circle("line", -24 * sp.facing, 2, 14)
            love.graphics.setFont(S.fonts.small); love.graphics.printf("$", -24 * sp.facing - 12, -6, 24, "center")
        end
    elseif sp.role == "sheriff" then
        setColor(C.sheriff); love.graphics.rectangle("fill", -21, -21, 42, 42, 10, 10)
        setColor(C.sheriffSh); love.graphics.rectangle("fill", -21, 6, 42, 15, 8, 8)
        setColor(C.ink); love.graphics.rectangle("line", -21, -21, 42, 42, 10, 10)
        setColor(C.gold); love.graphics.circle("fill", -9, 10, 6); setColor(C.ink); love.graphics.circle("line", -9, 10, 6)
        love.graphics.circle("fill", -7 + sp.facing * 2, -6, 3); love.graphics.circle("fill", 7 + sp.facing * 2, -6, 3)
        love.graphics.setLineWidth(4); love.graphics.line(-10, 4, 10, 4); love.graphics.setLineWidth(3)
        setColor({ 0.56, 0.34, 0.16 }); love.graphics.ellipse("fill", 0, -20, 29, 7); love.graphics.rectangle("fill", -15, -38, 30, 18, 6, 6)
        setColor(C.ink); love.graphics.ellipse("line", 0, -20, 29, 7); love.graphics.rectangle("line", -15, -38, 30, 18, 6, 6)
    elseif sp.role == "president" then
        setColor(C.presSuit); love.graphics.rectangle("fill", -22, -22, 44, 44, 10, 10)
        setColor(C.ink); love.graphics.rectangle("line", -22, -22, 44, 44, 10, 10)
        setColor(C.newsRed); love.graphics.polygon("fill", -3, 6, 3, 6, 5, 22, 0, 26, -5, 22)
        setColor(C.gold); love.graphics.ellipse("fill", 0, -22, 22, 9); setColor(C.ink); love.graphics.ellipse("line", 0, -22, 22, 9)
        love.graphics.circle("fill", -7, -6, 3.2); love.graphics.circle("fill", 7, -6, 3.2)
        if sp.sub == "burrito" then drawBurrito(26, -1, 1.05) end
    elseif sp.role == "alien" then
        setColor(C.alien); love.graphics.circle("fill", 0, 0, 22); setColor(C.alienSh); love.graphics.arc("fill", "pie", 0, 0, 22, 0.2, 2.3)
        setColor(C.ink); love.graphics.circle("line", 0, 0, 22)
        love.graphics.line(-8, -20, -14, -34); love.graphics.line(8, -20, 14, -34)
        setColor(C.gold); love.graphics.circle("fill", -14, -35, 5); love.graphics.circle("fill", 14, -35, 5)
        setColor(C.ink); love.graphics.ellipse("fill", -7, -4, 5, 7); love.graphics.ellipse("fill", 7, -4, 5, 7)
    elseif sp.role == "vip" then
        setColor(C.gold); love.graphics.rectangle("fill", -21, -21, 42, 42, 10, 10); setColor(C.ink); love.graphics.rectangle("line", -21, -21, 42, 42, 10, 10)
        love.graphics.rectangle("fill", -15, -10, 30, 8, 2, 2)
        love.graphics.line(18, 0, 38, -26); setColor(C.pink); love.graphics.circle("fill", 38, -28, 6); setColor(C.ink); love.graphics.circle("line", 38, -28, 6)
    elseif sp.role == "guard" then
        setColor({ 0.20, 0.20, 0.24 }); love.graphics.rectangle("fill", -20, -20, 40, 40, 8, 8); setColor(C.ink); love.graphics.rectangle("line", -20, -20, 40, 40, 8, 8)
        love.graphics.rectangle("fill", -14, -9, 28, 7, 2, 2)
    elseif sp.role == "mechanic" then
        setColor(C.teal); love.graphics.rectangle("fill", -21, -21, 42, 42, 10, 10); setColor(C.ink); love.graphics.rectangle("line", -21, -21, 42, 42, 10, 10)
        setColor(C.silver); love.graphics.rectangle("fill", 18, -14, 7, 28, 2, 2); setColor(C.ink); love.graphics.rectangle("line", 18, -14, 7, 28, 2, 2)
        love.graphics.circle("fill", -6, -6, 3); love.graphics.circle("fill", 6, -6, 3)
    elseif sp.role == "mayorR" or sp.role == "mayorB" then
        setColor(sp.role == "mayorR" and C.roundie or C.blockie)
        if sp.role == "mayorR" then love.graphics.circle("fill", 0, 0, 23); setColor(C.ink); love.graphics.circle("line", 0, 0, 23)
        else love.graphics.rectangle("fill", -22, -22, 44, 44, 9, 9); setColor(C.ink); love.graphics.rectangle("line", -22, -22, 44, 44, 9, 9) end
        drawHat(0, -19, 1, C.ink, 0.85)
        setColor(C.ink); love.graphics.circle("fill", -7, -5, 3); love.graphics.circle("fill", 7, -5, 3)
    elseif sp.role == "robotmayor" then
        -- Loose sparking power cord trailing behind cardboard impostor!
        love.graphics.setLineWidth(3.2); setColor(C.ink)
        love.graphics.line(-22, 12, -38, 18 + math.sin(S.t * 9) * 3, -50, 12)
        if math.floor(S.t * 8) % 2 == 0 then
            setColor(C.newsYellow); love.graphics.circle("fill", -52, 11, 6)
            setColor(C.orange); love.graphics.circle("fill", -52, 11, 3)
        end
        setColor({ 0.62, 0.65, 0.70 }); love.graphics.rectangle("fill", -23, -24, 46, 46, 5, 5)
        setColor(C.ink); love.graphics.rectangle("line", -23, -24, 46, 46, 5, 5)
        setColor(C.newsYellow); love.graphics.rectangle("fill", -14, -12, 28, 10, 2, 2)
        setColor(C.ink); love.graphics.rectangle("line", -14, -12, 28, 10, 2, 2)
        love.graphics.line(-10, -24, -10, -34); setColor(C.newsRed); love.graphics.circle("fill", -10, -36, 4)
        love.graphics.setLineWidth(2); setColor(C.ink); love.graphics.line(-9, 8, 9, 8)
    elseif sp.role == "realmayor" then
        setColor(C.blockie); love.graphics.rectangle("fill", -22, -22, 44, 44, 9, 9)
        setColor(C.ink); love.graphics.rectangle("line", -22, -22, 44, 44, 9, 9)
        drawHat(0, -19, 1, C.ink, 0.85)
        setColor(C.gold); love.graphics.circle("fill", -10, 10, 5.5)
        setColor(C.ink); love.graphics.circle("fill", -7, -5, 3); love.graphics.circle("fill", 7, -5, 3)
        love.graphics.arc("line", "open", 0, 2, 7, 0.15, math.pi - 0.15)
    elseif sp.role == "bikegen" then
        setColor(C.newsYellow, 0.25 + 0.1 * math.sin(S.t * 8)); love.graphics.circle("fill", 0, 0, 40)
        setColor(C.ink); love.graphics.setLineWidth(3.5)
        love.graphics.circle("line", -22, 10, 14); love.graphics.circle("line", 22, 10, 14)
        love.graphics.line(-22, 10, 0, -4, 22, 10, -4, 10, -22, 10)
        setColor(C.newsYellow); love.graphics.rectangle("fill", -16, -24, 32, 20, 6, 6)
        setColor(C.ink); love.graphics.setLineWidth(2.6); love.graphics.rectangle("line", -16, -24, 32, 20, 6, 6)
        drawOutlinedText("GEN", S.fonts.tiny, -16, -20, 32, "center", C.ink)
    elseif sp.role == "donuts" or sp.role == "brownies" then
        setColor(C.wood); love.graphics.rectangle("fill", -30, -8, 60, 26, 5, 5)
        setColor(C.ink); love.graphics.setLineWidth(2.8); love.graphics.rectangle("line", -30, -8, 60, 26, 5, 5)
        if sp.role == "donuts" then
            setColor(C.pink); love.graphics.circle("fill", -10, -14, 11); love.graphics.circle("fill", 12, -14, 11)
            setColor(C.paper); love.graphics.circle("fill", -10, -14, 3.5); love.graphics.circle("fill", 12, -14, 3.5)
            setColor(C.ink); love.graphics.setLineWidth(2.2); love.graphics.circle("line", -10, -14, 11); love.graphics.circle("line", 12, -14, 11)
        else
            setColor({ 0.42, 0.26, 0.15 }); love.graphics.rectangle("fill", -22, -23, 20, 16, 3, 3); love.graphics.rectangle("fill", 2, -23, 20, 16, 3, 3)
            setColor(C.ink); love.graphics.setLineWidth(2.2); love.graphics.rectangle("line", -22, -23, 20, 16, 3, 3); love.graphics.rectangle("line", 2, -23, 20, 16, 3, 3)
        end
    end
    love.graphics.pop()

    local by = sp.y - hop - 56
    if sp.role == "bandit" then drawSpeechBubble(sp.x, by, sp.sub == "trip" and "panic" or (sp.sub == "hide" and "hat" or (sp.sub == "party" and "heart" or "money")), C.orange)
    elseif sp.role == "sheriff" then drawSpeechBubble(sp.x, by, sp.sub == "party" and "music" or "megaphone", C.blockie)
    elseif sp.role == "president" then drawSpeechBubble(sp.x, by, sp.sub == "burrito" and "burrito" or "panic", sp.sub == "burrito" and C.pink or C.newsRed)
    elseif sp.role == "alien" then drawSpeechBubble(sp.x, by, "peace", C.alien)
    elseif sp.role == "vip" then drawSpeechBubble(sp.x, by, sp.sub == "slip" and "panic" or "star", C.gold)
    elseif sp.role == "mechanic" then drawSpeechBubble(sp.x, by, sp.sub == "fixed" and "heart" or "icecream", C.mint)
    elseif sp.role == "mayorR" or sp.role == "mayorB" then drawSpeechBubble(sp.x, by, sp.sub == "shake" and "heart" or "megaphone", C.blockie)
    elseif sp.role == "robotmayor" then drawSpeechBubble(sp.x, by, "panic", C.newsRed)
    elseif sp.role == "realmayor" then drawSpeechBubble(sp.x, by, "heart", C.blockie)
    elseif sp.role == "bikegen" then drawSpeechBubble(sp.x, by, "star", C.newsYellow)
    elseif sp.role == "donuts" or sp.role == "brownies" then drawSpeechBubble(sp.x, by, "icecream", sp.role == "donuts" and C.pink or C.wood)
    end
end

local function drawPhotobomber(b)
    local hop = math.abs(math.sin(b.bobPhase)) * 7
    setColor(C.shadow); love.graphics.ellipse("fill", b.x, b.y + 21, 24, 9)
    love.graphics.push(); love.graphics.translate(b.x, b.y - hop); love.graphics.setLineWidth(3.2)
    setColor(C.ink)
    local st = math.sin(b.bobPhase) * 8
    love.graphics.line(-9, 12, -9 - st, 22); love.graphics.line(9, 12, 9 + st, 22)
    setColor(C.bomber); love.graphics.circle("fill", 0, 0, b.r); setColor(C.ink); love.graphics.circle("line", 0, 0, b.r)
    setColor(C.newsRed); love.graphics.rectangle("fill", -22, -16, 44, 7, 3, 3); setColor(C.ink); love.graphics.rectangle("line", -22, -16, 44, 7, 3, 3)
    love.graphics.rectangle("fill", -16, -8, 14, 9, 2, 2); love.graphics.rectangle("fill", 2, -8, 14, 9, 2, 2); love.graphics.line(-18, -5, 18, -5)
    love.graphics.arc("line", "open", 0, 4, 10, 0.1, math.pi - 0.1); love.graphics.pop()

    if b.state == "telegraph" then
        local pulse = 1 + math.sin(S.t * 22) * 0.22
        love.graphics.push(); love.graphics.translate(b.x, b.y - hop - 46); love.graphics.scale(pulse, pulse)
        drawPanel(-18, -18, 36, 36, 10, C.newsRed, 3)
        drawOutlinedText("!", S.fonts.large, -18, -16, 36, "center", C.newsYellow, C.ink, 2); love.graphics.pop()
    end
end

local function drawPlazaEnvironment(includeJumbotron)
    local st = curStage()
    local weather = curWeather()
    local bg
    if weather == "night" then bg = { 0.17, 0.20, 0.34 }
    elseif weather == "sunset" then bg = { 0.976, 0.835, 0.655 } -- #f9d5a7 Golden Sunset
    elseif weather == "rain" then bg = { 0.82, 0.87, 0.91 }
    else bg = (st.hasUFO and C.paperUfo) or ((st.mode == "panic" and not S.crisisCalmed) and C.paperAlert or C.paper) end
    setColor(bg); love.graphics.rectangle("fill", 0, 0, W, H)

    -- Twinkling stars & golden sunset glow
    if weather == "night" then
        for i = 1, 34 do
            local sx = ((i * 197 + 43) % (W - 40)) + 20
            local sy = ((i * 89 + 17) % 210) + 12
            local tw = 0.45 + 0.55 * math.sin(S.t * (1.8 + (i % 5) * 0.4) + i)
            setColor({ 1, 0.96, 0.78 }, tw)
            love.graphics.circle("fill", sx, sy, (i % 3 == 0) and 2.4 or 1.5)
        end
    elseif weather == "sunset" then
        setColor({ 1, 0.78, 0.40 }, 0.22); love.graphics.circle("fill", 180, 130, 145)
        setColor({ 1, 0.90, 0.62 }, 0.28); love.graphics.circle("fill", 180, 130, 86)
    end

    for _, sp in ipairs(S.paperSpecks) do setColor(weather == "night" and { 1, 1, 1 } or C.ink, sp.a); love.graphics.circle("fill", sp.x, sp.y, sp.r) end

    if st.isFestival or st.isFinale or S.crisisCalmed then
        local bCols = { C.newsRed, C.newsYellow, C.mint, C.blockie, C.pink }
        love.graphics.setLineWidth(3); setColor(C.ink); love.graphics.line(90, 312, 1190, 312)
        for i = 1, 18 do
            local fx = 100 + (i - 1) * 60
            setColor(bCols[(i % #bCols) + 1]); love.graphics.polygon("fill", fx, 312, fx + 44, 312, fx + 22, 344 + math.sin(S.t * 4 + i) * 3)
            setColor(C.ink); love.graphics.polygon("line", fx, 312, fx + 44, 312, fx + 22, 344 + math.sin(S.t * 4 + i) * 3)
        end
    end

    local tileCol = (weather == "night") and { 0.44, 0.47, 0.60 } or ((weather == "sunset") and { 0.97, 0.87, 0.73 } or ((weather == "rain") and { 0.80, 0.84, 0.87 } or C.plazaTile))
    local tileAlt = (weather == "night") and { 0.39, 0.42, 0.55 } or ((weather == "sunset") and { 0.93, 0.80, 0.64 } or ((weather == "rain") and { 0.74, 0.79, 0.83 } or C.plazaAlt))
    drawPanel(PLAZA.x1 - 22, PLAZA.y1 - 22, (PLAZA.x2 - PLAZA.x1) + 44, (PLAZA.y2 - PLAZA.y1) + 44, 24, tileCol, 3.5)
    for gy = PLAZA.y1 - 10, PLAZA.y2 - 20, 66 do
        for gx = PLAZA.x1 - 10, PLAZA.x2 - 20, 108 do
            if (math.floor(gx / 108) + math.floor(gy / 66)) % 2 == 0 then
                setColor(tileAlt, 0.7); love.graphics.rectangle("fill", gx + 4, gy + 4, 100, 58, 8, 8)
            end
        end
    end
    setColor(weather == "night" and { 0.30, 0.33, 0.46 } or C.paperDark); love.graphics.setLineWidth(5); love.graphics.ellipse("line", W / 2, 502, 210, 82)

    -- Cozy Rain puddle ripples on the plaza stones
    if weather == "rain" then
        for _, pd in ipairs(S.puddles) do
            setColor({ 0.48, 0.72, 0.88 }, 0.38)
            love.graphics.ellipse("fill", pd.x, pd.y, pd.r, pd.r * 0.42)
            local rip = ((S.t * 22 + pd.ph * 12) % pd.r)
            setColor({ 1, 1, 1 }, 0.55 * (1 - rip / pd.r))
            love.graphics.setLineWidth(1.6)
            love.graphics.ellipse("line", pd.x, pd.y, rip, rip * 0.42)
        end
    end

    -- Park Benches flanking the plaza (with long sunset shadows!)
    for _, bx in ipairs({ 136, (st.hasBank or st.hasNewsVan) and 904 or 1064 }) do
        local shOff = (weather == "sunset") and 22 or 0
        setColor(C.shadow); love.graphics.ellipse("fill", bx + 40 + shOff, 520, 44 + (weather == "sunset" and 20 or 0), 10)
        drawPanel(bx, 476, 80, 15, 5, C.wood, 2.6)
        drawPanel(bx - 4, 493, 88, 13, 5, C.woodSh, 2.6)
        setColor(C.ink); love.graphics.setLineWidth(3.5)
        love.graphics.line(bx + 8, 506, bx + 8, 518); love.graphics.line(bx + 72, 506, bx + 72, 518)
    end

    -- Classic Street Lampposts (big warm glowing halos at Night!)
    for _, lx in ipairs({ 332, 948 }) do
        setColor(C.shadow); love.graphics.ellipse("fill", lx, 344, 14, 5)
        setColor(C.ink); love.graphics.setLineWidth(4.5); love.graphics.line(lx, 342, lx, 250)
        local haloR = (weather == "night") and 62 or 24
        local haloA = (weather == "night") and 0.28 or 0.24
        setColor(C.newsYellow, haloA + 0.06 * math.sin(S.t * 3 + lx))
        love.graphics.circle("fill", lx, 244, haloR)
        if weather == "night" then
            setColor({ 1, 0.90, 0.46 }, 0.14); love.graphics.circle("fill", lx, 244, 112)
        end
        drawPanel(lx - 10, 232, 20, 22, 6, C.newsYellow, 2.4)
        setColor(C.ink); love.graphics.rectangle("fill", lx - 13, 228, 26, 6, 2, 2)
    end

    -- Bubbling Central Plaza Fountain (skip during Ice-Cream Truck chapter so they don't overlap!)
    if not st.hasTruck then
        local fx, fy = W / 2, 504
        setColor(C.shadow); love.graphics.ellipse("fill", fx, fy + 16, 74, 28)
        setColor(C.stone); love.graphics.ellipse("fill", fx, fy + 6, 70, 26)
        setColor(C.ink); love.graphics.setLineWidth(3); love.graphics.ellipse("line", fx, fy + 6, 70, 26)
        -- Sparkling water basin
        setColor({ 0.34, 0.78, 0.94 }); love.graphics.ellipse("fill", fx, fy, 56, 19)
        setColor({ 1, 1, 1 }, 0.55)
        local rip = (S.t * 28) % 34
        love.graphics.setLineWidth(2); love.graphics.ellipse("line", fx, fy, 12 + rip, 4 + rip * 0.34)
        -- Stone center tier & animated water arcs
        setColor(C.stoneSh); love.graphics.rectangle("fill", fx - 9, fy - 24, 18, 26, 4, 4)
        setColor(C.ink); love.graphics.setLineWidth(2.4); love.graphics.rectangle("line", fx - 9, fy - 24, 18, 26, 4, 4)
        setColor({ 0.72, 0.94, 1.0 }); love.graphics.setLineWidth(3)
        for side = -1, 1, 2 do
            local sp = math.sin(S.t * 9 + side) * 3
            love.graphics.line(fx, fy - 26, fx + side * 18, fy - 36 + sp, fx + side * 32, fy - 6)
        end
        setColor({ 1, 1, 1 }); love.graphics.circle("fill", fx, fy - 30 - math.abs(math.sin(S.t * 7)) * 6, 4.5)
    end

    -- Swaying Editorial Trees framing the left and right edges!
    for _, tx in ipairs({ 66, 1214 }) do
        local sway = math.sin(S.t * 1.9 + tx * 0.02) * 5
        setColor(C.shadow); love.graphics.ellipse("fill", tx, 398, 42, 12)
        setColor(C.woodSh); love.graphics.rectangle("fill", tx - 10, 326, 20, 74, 4, 4)
        setColor(C.ink); love.graphics.setLineWidth(3); love.graphics.rectangle("line", tx - 10, 326, 20, 74, 4, 4)
        setColor(C.leaf); love.graphics.circle("fill", tx + sway, 294, 40)
        setColor(C.leafSh); love.graphics.arc("fill", "pie", tx + sway, 294, 40, 0.25, 2.35)
        setColor(C.leaf); love.graphics.circle("fill", tx - 16 + sway, 306, 26); love.graphics.circle("fill", tx + 18 + sway, 306, 26)
        setColor(C.ink); love.graphics.setLineWidth(3); love.graphics.circle("line", tx + sway, 294, 40)
    end

    -- Flitting background birds & butterflies
    for _, bd in ipairs(S.birds) do
        local flap = math.sin(S.t * (bd.kind == "butterfly" and 16 or 10) + bd.phase) * 5
        love.graphics.push()
        love.graphics.translate(bd.x, bd.y + math.sin(S.t * 3 + bd.phase) * 4)
        if bd.kind == "butterfly" then
            setColor(bd.col)
            love.graphics.ellipse("fill", -5, -flap * 0.4, 5.5, 4)
            love.graphics.ellipse("fill", 5, -flap * 0.4, 5.5, 4)
            setColor(C.ink); love.graphics.setLineWidth(1.5)
            love.graphics.ellipse("line", -5, -flap * 0.4, 5.5, 4)
            love.graphics.ellipse("line", 5, -flap * 0.4, 5.5, 4)
        else
            setColor(C.ink); love.graphics.setLineWidth(2.2)
            love.graphics.line(-8, -flap, 0, 0, 8, -flap)
        end
        love.graphics.pop()
    end

    -- UFO Disco Beam / Shadow!
    if S.ufo then
        if S.ufo.shadowOnly then
            setColor(C.ink, 0.16); love.graphics.ellipse("fill", S.ufo.x, 510, 110, 42)
        else
            local bc = { 0.30, 0.96, 0.56 }
            setColor(bc, 0.18 + 0.08 * math.sin(S.t * 7))
            love.graphics.polygon("fill", S.ufo.x - 42, S.ufo.y, S.ufo.x + 42, S.ufo.y, S.ufo.x + 120, 550, S.ufo.x - 120, 550)
            setColor(C.silver); love.graphics.ellipse("fill", S.ufo.x, S.ufo.y, 76, 22)
            setColor(C.teal); love.graphics.arc("fill", "pie", S.ufo.x, S.ufo.y - 6, 36, math.pi, math.pi * 2)
            setColor(C.ink); love.graphics.setLineWidth(3); love.graphics.ellipse("line", S.ufo.x, S.ufo.y, 76, 22)
            for li = -2, 2 do setColor(li % 2 == 0 and C.newsYellow or C.pink); love.graphics.circle("fill", S.ufo.x + li * 24, S.ufo.y + 4, 5) end
        end
    end

    -- Stage 3 Candy Bank & banana peels
    if st.hasBank then
        for _, bp in ipairs(S.bananaPeels) do
            setColor(C.newsYellow); love.graphics.arc("fill", "pie", bp.x, bp.y, 13, 0.2, math.pi - 0.2)
            setColor(C.ink); love.graphics.setLineWidth(2.4); love.graphics.arc("line", "pie", bp.x, bp.y, 13, 0.2, math.pi - 0.2)
        end
        drawPanel(1034, 344, 178, 224, 12, C.bankWall, 4, 7)
        drawPanel(1024, 322, 198, 48, 10, C.bankRoof, 4, 4)
        drawOutlinedText("CANDY BANK", S.fonts.small, 1030, 337, 186, "center", C.newsYellow, C.ink, 1.8)
        drawPanel(1070, 458, 106, 108, 16, C.stone, 3.5)
    end

    -- Stage 5 / 15 Presidential Podium
    if st.hasPodium or st.hasDoubleCrisis then
        drawPanel(168, 392, 124, 90, 10, C.wood, 3.5, 5)
        drawPanel(180, 412, 100, 44, 8, C.presSuit, 2.5)
        drawOutlinedText("PRESS", S.fonts.small, 180, 424, 100, "center", C.newsYellow, C.ink, 1.5)
    end

    -- Stage 10 Broken-down Ice Cream Truck
    if st.hasTruck then
        drawPanel(520, 410, 240, 110, 14, { 0.99, 0.94, 0.96 }, 4, 6)
        drawPanel(520, 466, 240, 54, 10, C.pink, 3)
        drawOutlinedText("ICE CREAM", S.fonts.med, 520, 422, 240, "center", C.newsRed, C.paper, 0)
        setColor(C.ink); love.graphics.circle("fill", 566, 520, 22); love.graphics.circle("fill", 714, 520, 22)
        if not S.crisisCalmed then
            for si = 0, 2 do
                setColor({ 0.85, 0.85, 0.85 }, 0.7)
                love.graphics.circle("fill", 735 + si * 8, 400 - ((S.t * 28 + si * 18) % 45), 11 + si * 3)
            end
        end
    end

    -- Stage 11 Underground Mole-Heist Dirt Mounds
    if st.hasMoles then
        for _, m in ipairs(S.mounds) do
            setColor(C.dirt); love.graphics.ellipse("fill", m.x, m.y + 10, 42, 18)
            setColor(C.ink); love.graphics.setLineWidth(3); love.graphics.ellipse("line", m.x, m.y + 10, 42, 18)
            if m.up then
                drawSpecial({ role = "bandit", x = m.x, y = m.y - 14, facing = 1, bobPhase = S.t * 8, sub = "sneak" })
            end
        end
    end

    -- Stage 12 Rival Tabloid News Van
    if st.hasNewsVan then
        drawPanel(1010, 390, 200, 136, 14, C.newsRed, 4, 6)
        drawOutlinedText("TABLOID", S.fonts.med, 1010, 412, 200, "center", C.newsYellow, C.ink, 2)
        drawOutlinedText("NEWS VAN", S.fonts.small, 1010, 444, 200, "center", { 1, 1, 1 }, C.ink, 1.5)
        setColor(C.ink); love.graphics.circle("fill", 1054, 528, 22); love.graphics.circle("fill", 1166, 528, 22)
    end

    -- Stage 13 Rival Debate Podiums
    if st.hasDebate then
        drawPanel(396, 480, 88, 66, 8, C.roundieSh, 3, 4)
        drawPanel(796, 480, 88, 66, 8, C.blockieSh, 3, 4)
    end

    -- Stage 15 Cardboard Meteor / Pinata!
    if S.meteor then
        local mc = S.meteor.isPinata and C.pink or { 0.62, 0.50, 0.42 }
        drawPanel(S.meteor.x - 58, S.meteor.y - 52, 116, 104, 48, mc, 4, 6)
        drawOutlinedText(S.meteor.isPinata and "PINATA!" or "METEOR?", S.fonts.small, S.meteor.x - 58, S.meteor.y - 10, 116, "center", C.newsYellow, C.ink, 1.6)
    end

    for _, sh in ipairs(S.shrubs) do
        setColor(C.shadow); love.graphics.ellipse("fill", sh.x, sh.y + 18, sh.r * 0.9, 8)
        drawPanel(sh.x - 16, sh.y + 2, 32, 18, 4, { 0.80, 0.44, 0.28 }, 3)
        setColor(C.leaf); love.graphics.circle("fill", sh.x, sh.y - 10, sh.r); setColor(C.ink); love.graphics.circle("line", sh.x, sh.y - 10, sh.r)
    end

    if includeJumbotron then
        local jx, jy, jw, jh = 414, 88, 452, 206
        drawPanel(jx + 34, jy + jh - 14, 48, 56, 6, C.stone, 3.5, 5)
        drawPanel(jx + jw - 82, jy + jh - 14, 48, 56, 6, C.stoneSh, 3.5, 5)
        drawPanel(jx, jy, jw, jh, 20, C.bezel, 4, 7)

        local scx, scy, scw, sch = jx + 42, jy + 18, jw - 84, jh - 62
        drawPanel(scx, scy, scw, sch, 10, C.screenBg, 3)

        if st.hasBlackout and not S.crisisCalmed then
            setColor({ 0.05, 0.06, 0.10 }); love.graphics.rectangle("fill", scx + 4, scy + 4, scw - 8, sch - 8, 8, 8)
            for si = 1, 14 do
                setColor({ 1, 1, 1 }, 0.08 + (si % 3) * 0.04)
                love.graphics.rectangle("fill", scx + 8 + ((si * 47 + math.floor(S.t * 30)) % (scw - 28)), scy + 10 + ((si * 29) % (sch - 20)), 14, 3)
            end
            drawOutlinedText("BLACKOUT — NO SIGNAL", S.fonts.small, scx, scy + sch / 2 - 10, scw, "center", C.newsYellow, C.ink, 1.5)
        elseif S.jumbotronCanvas then
            setColor({ 1, 1, 1 }); love.graphics.draw(S.jumbotronCanvas, scx + 4, scy + 4, 0, (scw - 8) / 240, (sch - 8) / 160)
        else
            drawOutlinedText("POINT CAMERA & CLICK!", S.fonts.med, scx, scy + 46, scw, "center", C.newsYellow, C.ink, 2)
        end

        -- Cyber-glitch static bars during Stage 15!
        if st.hasDoubleCrisis and not S.crisisCalmed then
            for gi = 1, 6 do
                setColor(gi % 2 == 0 and C.teal or C.pink, 0.28)
                love.graphics.rectangle("fill", scx + 4, scy + rnd(6, sch - 14), scw - 8, rnd(4, 12))
            end
        end

        drawPanel(scx + 10, scy + 8, 66, 22, 6, (st.hasBlackout and not S.crisisCalmed) and C.stone or C.newsRed, 2)
        if not (st.hasBlackout and not S.crisisCalmed) and math.floor(S.t * 2.5) % 2 == 0 then setColor(C.newsYellow); love.graphics.circle("fill", scx + 22, scy + 19, 4.5) end
        love.graphics.setFont(S.fonts.tiny); setColor({ 1, 1, 1 }); love.graphics.print((st.hasBlackout and not S.crisisCalmed) and "OFF" or "LIVE", scx + 31, scy + 12)
        drawPanel(scx, scy + sch + 4, scw, 30, 6, S.jumbotronColor, 2.5)

        -- Smooth horizontal marquee scrolling inside ticker box (no "..." cutoff!)
        love.graphics.setFont(S.fonts.small)
        local tText = (st.hasBlackout and not S.crisisCalmed) and "POWER OUTAGE — PEDAL BIKE GENERATOR!" or (S.jumbotronHeadline or "")
        local tWidth = S.fonts.small:getWidth(tText)
        local boxW = scw - 16
        if tWidth <= boxW then
            drawOutlinedText(tText, S.fonts.small, scx + 8, scy + sch + 10, boxW, "center", { 1, 1, 1 }, C.ink, 1.5)
        else
            local sx0, sy0, sw0, sh0 = love.graphics.getScissor()
            local vsc, ox, oy = getViewportTransform()
            love.graphics.intersectScissor(
                math.floor(ox + (scx + 6) * vsc),
                math.floor(oy + (scy + sch + 4) * vsc),
                math.ceil((scw - 12) * vsc),
                math.ceil(30 * vsc)
            )
            local gap = 72
            local totalW = tWidth + gap
            local scrollX = (S.t * 58) % totalW
            local tx = scx + 10 - scrollX
            drawOutlinedText(tText, S.fonts.small, tx, scy + sch + 10, tWidth + 8, "left", { 1, 1, 1 }, C.ink, 1.5)
            drawOutlinedText(tText, S.fonts.small, tx + totalW, scy + sch + 10, tWidth + 8, "left", { 1, 1, 1 }, C.ink, 1.5)
            if sx0 then love.graphics.setScissor(sx0, sy0, sw0, sh0) else love.graphics.setScissor() end
        end
    end
end

local function drawCrowdEntities()
    local list = {}
    for _, p in ipairs(S.peeps) do list[#list + 1] = { y = p.y, kind = "peep", ref = p } end
    for _, pet in ipairs(S.pets) do list[#list + 1] = { y = pet.y, kind = "pet", ref = pet } end
    for _, sp in ipairs(S.specials) do list[#list + 1] = { y = sp.y, kind = "special", ref = sp } end
    for _, b in ipairs(S.bombers) do list[#list + 1] = { y = b.y, kind = "bomber", ref = b } end
    table.sort(list, function(a, b) return a.y < b.y end)
    for _, item in ipairs(list) do
        if item.kind == "peep" then drawPeep(item.ref)
        elseif item.kind == "pet" then drawPet(item.ref)
        elseif item.kind == "special" then drawSpecial(item.ref)
        else drawPhotobomber(item.ref) end
    end
end

-- =============================================================================
-- 8. PHOTO EVALUATION (SHARPER — real boring/stale/photobomb penalties!)
-- =============================================================================
local function evaluateViewfinder(vx, vy)
    local x1, y1 = vx - VF_W / 2, vy - VF_H / 2
    local x2, y2 = vx + VF_W / 2, vy + VF_H / 2
    local st = curStage()
    S.lastPetCount = 0
    for _, pet in ipairs(S.pets) do
        if pet.x >= x1 and pet.x <= x2 and pet.y >= y1 and pet.y <= y2 then
            S.lastPetCount = S.lastPetCount + 1
        end
    end

    for _, b in ipairs(S.bombers) do
        if b.state ~= "prowl" and b.x >= x1 - 4 and b.x <= x2 + 4 and b.y >= y1 - 4 and b.y <= y2 + 4 then
            return "photobomb"
        end
    end

    -- Stage 11: Mole mounds popping up!
    if st.hasMoles then
        for _, m in ipairs(S.mounds) do
            if m.up and m.x >= x1 and m.x <= x2 and m.y >= y1 and m.y <= y2 then return "mole" end
        end
    end

    -- Stage 12: Rival Tabloid News Van
    if st.hasNewsVan and 1110 >= x1 and 1110 <= x2 and 458 >= y1 and 458 <= y2 then
        return "tabloid"
    end

    -- Special story characters
    local sawBandit, sawSheriff, sawTrip, sawHide, sawBurrito, sawAlien, sawVIP, sawSlip, sawMech, sawMR, sawMB = false, false, false, false, false, false, false, false, false, false, false
    for _, sp in ipairs(S.specials) do
        if sp.x >= x1 and sp.x <= x2 and sp.y >= y1 and sp.y <= y2 then
            if sp.role == "president" and sp.sub == "burrito" then sawBurrito = true
            elseif sp.role == "alien" then sawAlien = true
            elseif sp.role == "bandit" and sp.sub == "hide" then sawHide = true
            elseif sp.role == "bandit" and sp.sub == "trip" then sawTrip = true
            elseif sp.role == "bandit" then sawBandit = true
            elseif sp.role == "sheriff" then sawSheriff = true
            elseif sp.role == "vip" and sp.sub == "slip" then sawSlip = true
            elseif sp.role == "vip" then sawVIP = true
            elseif sp.role == "mechanic" then sawMech = true
            elseif sp.role == "mayorR" then sawMR = true
            elseif sp.role == "mayorB" then sawMB = true
            elseif sp.role == "robotmayor" then return "cordplug"
            elseif sp.role == "realmayor" then return "realmayor"
            elseif sp.role == "bikegen" then return "bikegen"
            elseif sp.role == "donuts" or sp.role == "brownies" then return "bakefight"
            end
        end
    end

    if st.hasDoubleCrisis and sawAlien then return "pinata" end
    if sawBurrito and (st.hasPodium or st.hasDoubleCrisis) then return "burrito" end
    if sawAlien then return "alien" end
    if sawBandit and sawSheriff and st.hasBank then return "bust" end
    if sawHide and st.hasBank then return "hide" end
    if sawTrip and st.hasBank then return "trip" end
    if sawBandit and st.hasBank then return "bandit" end
    if sawSlip then return "vipslip" end
    if sawVIP then return "vip" end
    if sawMech then return "truckfix" end
    if sawMR and sawMB then return "handshake" end
    if sawMR or sawMB then return "debate" end

    -- Pets in Stage 8!
    if st.hasPets or st.isFinale then
        local petCount = 0
        for _, pet in ipairs(S.pets) do
            if pet.x >= x1 and pet.x <= x2 and pet.y >= y1 and pet.y <= y2 then petCount = petCount + 1 end
        end
        if petCount >= 1 then return "pets" end
    end

    if st.isFestival or st.isFinale then return "festival" end

    local scores = { hat = 0, conga = 0, drama = 0, wholesome = 0, music = 0, tinfoil = 0, hero = 0, capetrip = 0, juggle = 0, sign = 0, panic = 0, lantern = 0, bakefight = 0, treattrade = 0 }
    for _, p in ipairs(S.peeps) do
        if p.x >= x1 and p.x <= x2 and p.y >= y1 and p.y <= y2 and scores[p.mood] ~= nil then
            scores[p.mood] = scores[p.mood] + 1
        end
    end

    if st.mode == "panic" then
        if scores.wholesome > 0 then return "wholesome" end
        if scores.music > 0 then return "music" end
        if scores.lantern > 0 then return "lantern" end
        if scores.tinfoil > 0 then return "tinfoil" end
        if scores.sign > 0 then return "sign" end
        if scores.panic > 0 then return "panic" end
    end

    local bestId, bestVal = "boring", 0
    for _, id in ipairs({ "hat", "conga", "drama", "wholesome", "music", "lantern", "tinfoil", "hero", "capetrip", "juggle", "treattrade", "bakefight" }) do
        if scores[id] > bestVal then bestVal = scores[id]; bestId = id end
    end
    if bestId == "boring" and curWeather() == "rain" then
        for _, p in ipairs(S.peeps) do
            if p.x >= x1 and p.x <= x2 and p.y >= y1 and p.y <= y2 then return "umbrella" end
        end
    end
    return bestId
end

local function captureSnapshotCanvas(vx, vy)
    local ok, canvas = pcall(love.graphics.newCanvas, 240, 160)
    if not ok or not canvas then return nil end
    love.graphics.push("all")
    love.graphics.setCanvas(canvas)
    love.graphics.clear(C.paper[1], C.paper[2], C.paper[3], 1)
    love.graphics.scale(240 / VF_W, 160 / VF_H)
    love.graphics.translate(-(vx - VF_W / 2), -(vy - VF_H / 2))
    drawPlazaEnvironment(false)
    drawCrowdEntities()
    love.graphics.pop()
    love.graphics.setCanvas()
    return canvas
end

local function takePhoto()
    local st = curStage()
    local kind = evaluateViewfinder(S.vx, S.vy)
    local orig = kind

    if kind ~= "boring" and kind ~= "photobomb" and kind ~= "festival" and kind == S.lastTrend then
        kind = "stale"
    end
    -- Reset 10-second hint delay immediately!
    S.idleTime = 0; S.tipActive = false

    local tr = DATA.trends[kind]
    local headline = tr.headlines[rndi(1, #tr.headlines)]
    local canvas = captureSnapshotCanvas(S.vx, S.vy)

    S.jumbotronCanvas = canvas; S.jumbotronHeadline = headline; S.jumbotronColor = tr.color
    S.photosTaken = S.photosTaken + 1

    -- Track chapter mistakes for Untouchable Lens badge
    if kind == "photobomb" then S.chStats.bombs = S.chStats.bombs + 1 end
    if kind == "boring" then S.chStats.boring = S.chStats.boring + 1 end

    -- Press Achievement checks triggered by this scoop
    unlockAchievement("first_scoop")
    if kind == "bandit" or kind == "trip" or kind == "hide" or kind == "bust" or kind == "mole" then
        unlockAchievement("candy_scoop")
    end
    if kind == "alien" or kind == "tinfoil" or kind == "pinata" then
        unlockAchievement("close_encounter")
    end
    if S.lastPetCount >= 3 then
        unlockAchievement("pulitzer_paws")
    end

    local delta = (st.mode == "panic") and (tr.panicDelta or 0) or tr.hype
    local isGood = (st.mode == "panic") and (delta < 0) or (delta > 0)
    local isCleanViral = isGood and kind ~= "boring" and kind ~= "stale" and kind ~= "photobomb"
    local streakMult = 1.0
    local streakLost = false
    if isCleanViral then
        S.streak = S.streak + 1
        if S.streak > (S.settings.bestStreak or 0) then
            S.settings.bestStreak = S.streak
            saveSettings()
        end
        if S.streak >= 6 then streakMult = 2.0
        elseif S.streak >= 3 then streakMult = 1.5 end
        if st.mode ~= "panic" and delta > 0 then
            delta = math.floor(delta * streakMult + 0.5)
        end
    else
        if S.streak >= 3 then streakLost = true end
        S.streak = 0
    end
    local appliedDelta = delta

    if st.mode == "panic" then
        local prevPanic = S.panic
        S.panic = clamp(S.panic + delta, 0, 100)
        appliedDelta = math.floor((S.panic - prevPanic) + (delta < 0 and -0.5 or 0.5))
        if S.panic <= 0 and not S.crisisCalmed then
            S.crisisCalmed = true
            if st.hasPodium then unlockAchievement("fact_checker") end
            if S.meteor then S.meteor.isPinata = true end
            Audio.setTrack("peace")
            Audio.play("actclear", 1.05)
            for _, p in ipairs(S.peeps) do p.mood = "wholesome"; p.expression = "love" end
            spawnParticles(W / 2, 420, 34, C.gold, 80, 260, 5, 10)
        end
    else
        local maxHype = st.isEndless and math.max(9999, S.hype + 120) or math.max(st.goal + 40, 200)
        local prevHype = S.hype
        S.hype = clamp(S.hype + delta, 0, maxHype)
        appliedDelta = math.floor((S.hype - prevHype) + (delta >= 0 and 0.5 or -0.5))
        if st.isEndless then
            if S.hype > (S.settings.endlessHigh or 0) then
                S.settings.endlessHigh = math.floor(S.hype + 0.5)
                saveSettings()
            end
            if S.hype >= 500 then unlockAchievement("press_legend") end
        end
    end

    S.flash = 1.0; addShake(isGood and 9 or 7); Audio.play("shutter")
    if isGood then
        Audio.play("news")
        Audio.play((kind == "drama" or kind == "bandit") and "gasp" or "cheer", rnd(0.95, 1.08), 0.28)
        S.lastTrend = orig
        applyTrendContagion(orig)
    else
        Audio.play("oof")
    end

    local entry = { canvas = canvas, headline = headline, label = tr.label, tag = tr.tag, trendId = kind, color = tr.color, stage = S.stageIdx, delta = appliedDelta, tilt = rnd(-0.07, 0.07) }
    S.scrapbook[#S.scrapbook + 1] = entry
    -- Save best snapshot for this chapter in the 16-Chapter Hall of Fame!
    local prev = S.chapterPhotos[S.stageIdx]
    if not prev or isGood then S.chapterPhotos[S.stageIdx] = entry end

    -- Smooth floating popup pill (clamped strictly inside viewport & below top HUD!)
    local fTxt
    if st.mode == "panic" then
        fTxt = (appliedDelta < 0) and (appliedDelta .. " PANIC") or ("+" .. appliedDelta .. " PANIC")
    elseif appliedDelta >= 0 then
        fTxt = "+" .. appliedDelta .. " HYPE"
    else
        fTxt = tr.label .. "  " .. appliedDelta
    end
    local fCol = isGood and C.mint or C.newsRed
    if streakLost then
        S.floaters[#S.floaters + 1] = {
            x = clamp(S.vx, 120, W - 120),
            y = clamp(S.vy - VF_H * 0.5 - 42, 98, H - 90),
            text = "STREAK LOST", col = C.orange, life = 1.45, maxLife = 1.45,
        }
    end
    S.floaters[#S.floaters + 1] = {
        x = clamp(S.vx, 120, W - 120),
        y = clamp(S.vy - VF_H * 0.5 - 12, 118, H - 64),
        text = fTxt, col = fCol, life = 1.35, maxLife = 1.35,
    }

    local totalChars = 0
    for _ in utf8.codes(headline) do totalChars = totalChars + 1 end
    local speakDur = clamp(totalChars * 0.030, 1.85, 2.55)
    local isUrgent = (not isGood) or (kind == "bandit") or (kind == "panic") or (kind == "sign") or (st.mode == "panic")

    S.breaking = {
        canvas = canvas, headline = headline, label = tr.label, tag = tr.tag,
        trendId = kind, note = editorialNote(kind, S.stageIdx), streak = S.streak,
        color = tr.color, sub = tr.sub, delta = appliedDelta, isPanic = (st.mode == "panic"),
        totalChars = totalChars, shownChars = 1, elapsed = 0, duration = speakDur,
        speaking = true, mumTimer = 0.04, mouthOpen = 0, urgent = isUrgent,
        mood = isGood and (st.mode == "panic" and "relief" or "happy") or "shock",
    }
    S.state = "breaking"
    syncCursor()
end

-- =============================================================================
-- 9. UPDATE LOOP
-- =============================================================================
function love.update(dt)
    dt = math.min(dt, 0.05)
    S.t = S.t + dt
    syncCursor()
    Audio.update(dt)

    -- Poll silent background auto-updater channel (non-blocking)
    if S.updateChannel then
        local msg = S.updateChannel:pop()
        while msg do
            if msg.status == "updating" then
                S.updateState = "updating"
                S.updateVersion = msg.version
            elseif msg.status == "ready" and msg.code and msg.version then
                local okG = love.filesystem.write("updated_game.lua", msg.code)
                local okV = love.filesystem.write("updated_version.txt", msg.version)
                if okG and okV then
                    S.updateState = "ready"
                    S.updateVersion = msg.version
                else
                    S.updateState = "offline"
                end
                S.updateChannel = nil
                break
            elseif msg.status == "offline" then
                S.updateState = "offline"
                S.updateChannel = nil
                break
            else
                S.updateState = "uptodate"
                S.updateChannel = nil
                break
            end
            msg = S.updateChannel:pop()
        end
    end

    local tx = clamp(S.mx, VF_W / 2 + 10, W - VF_W / 2 - 10)
    local ty = clamp(S.my, VF_H / 2 + 80, H - VF_H / 2 - 12)
    S.vx = lerp(S.vx, tx, math.min(1, 24 * dt))
    S.vy = lerp(S.vy, ty, math.min(1, 24 * dt))

    if S.flash > 0 then S.flash = math.max(0, S.flash - dt * 3.8) end
    if S.shake > 0 then
        S.shake = math.max(0, S.shake - dt * 32)
        S.shakeX, S.shakeY = rnd(-S.shake, S.shake), rnd(-S.shake, S.shake)
    else S.shakeX, S.shakeY = 0, 0 end

    for i = #S.particles, 1, -1 do
        local pt = S.particles[i]
        pt.life = pt.life - dt; pt.x = pt.x + pt.vx * dt; pt.y = pt.y + pt.vy * dt; pt.vy = pt.vy + 240 * dt
        if pt.life <= 0 then table.remove(S.particles, i) end
    end
    for i = #S.floaters, 1, -1 do
        local fl = S.floaters[i]
        fl.life = fl.life - dt
        fl.y = math.max(92, fl.y - 34 * dt)
        if fl.life <= 0 then table.remove(S.floaters, i) end
    end

    -- Update Achievement toast notifications
    for i = #S.toasts, 1, -1 do
        local ts = S.toasts[i]
        ts.age = ts.age + dt
        if ts.age >= ts.duration then table.remove(S.toasts, i) end
    end

    local st = curStage()
    -- Rotate weather moods every 28s in Endless Plaza Sandbox
    if st.isEndless and S.state == "playing" then
        S.weatherTimer = S.weatherTimer + dt
        if S.weatherTimer >= 28 then
            S.weatherTimer = 0
            S.weatherIdx = (S.weatherIdx % #WEATHER_CYCLE) + 1
        end
    end
    local weather = curWeather()
    if weather == "rain" then
        for _, rd in ipairs(S.rainDrops) do
            rd.x = rd.x - rd.spd * 0.24 * dt
            rd.y = rd.y + rd.spd * dt
            if rd.y > H + 20 or rd.x < -30 then
                rd.x = rnd(0, W + 220)
                rd.y = rnd(-60, -10)
            end
        end
    elseif weather == "night" then
        for _, ff in ipairs(S.fireflies) do
            ff.x = ff.x + ff.vx * dt + math.sin(S.t * 1.4 + ff.ph) * 14 * dt
            ff.y = clamp(ff.y + ff.vy * dt + math.cos(S.t * 1.6 + ff.ph) * 10 * dt, 180, 650)
            if ff.x < 70 or ff.x > W - 70 then ff.vx = -ff.vx end
            if ff.y <= 185 or ff.y >= 645 then ff.vy = -ff.vy end
        end
    end
    if st.isFestival or st.isFinale or S.crisisCalmed then
        for _, cf in ipairs(S.confetti) do
            cf.x = (cf.x + cf.vx * dt + math.sin(S.t * 2 + cf.rot) * 20 * dt) % W
            cf.y = (cf.y + cf.vy * dt) % H; cf.rot = cf.rot + cf.rspd * dt
        end
    end

    if S.ufo then
        if S.ufo.shadowOnly then S.ufo.x = ((S.ufo.x + 150 * dt) % (W + 300)) - 150
        else S.ufo.x = W / 2 + math.sin(S.t * 0.7) * 260 end
    end

    -- Ambient background birds & butterflies flutter continuously
    for _, bd in ipairs(S.birds) do
        bd.x = bd.x + bd.vx * dt
        bd.y = clamp(bd.y + bd.vy * dt + math.sin(S.t * 2 + bd.phase) * 14 * dt, 330, 650)
        if bd.x < 70 then bd.x = 70; bd.vx = math.abs(bd.vx) end
        if bd.x > W - 70 then bd.x = W - 70; bd.vx = -math.abs(bd.vx) end
    end

    -- Typewriter teleprompter + procedural "mum-mum-mum" reporter chatter!
    if S.state == "breaking" and S.breaking then
        local b = S.breaking
        b.elapsed = b.elapsed + dt
        if b.speaking then
            local prog = clamp(b.elapsed / b.duration, 0, 1)
            b.shownChars = math.max(1, math.floor(prog * b.totalChars))
            b.mouthOpen = 0.5 + 0.5 * math.sin(b.elapsed * 26)
            b.mumTimer = b.mumTimer - dt
            if b.mumTimer <= 0 then
                b.mumTimer = b.urgent and rnd(0.11, 0.145) or rnd(0.125, 0.165)
                local basePitch = b.urgent and rnd(0.82, 1.02) or rnd(1.00, 1.24)
                -- Extra energetic pitch inflection during active Viral / Front Page streaks!
                if (b.streak or 0) >= 6 then basePitch = basePitch * 1.18
                elseif (b.streak or 0) >= 3 then basePitch = basePitch * 1.10 end
                -- Slight upward/downward inflection near end of sentence!
                if prog > 0.85 then
                    local lastCh = b.headline:sub(-1)
                    if lastCh == "?" then basePitch = basePitch * 1.18
                    elseif lastCh == "!" then basePitch = basePitch * 1.10
                    else basePitch = basePitch * 0.90 end
                end
                Audio.play("mum", basePitch, 0.44)
            end
            if prog >= 1 then
                b.speaking = false
                b.shownChars = b.totalChars
                b.mouthOpen = 0
            end
        else
            b.mouthOpen = lerp(b.mouthOpen, 0, math.min(1, dt * 12))
        end
    end

    if S.state == "paused" or S.state == "breaking" or S.breaking ~= nil or S.state == "stageintro" or S.state == "stageclear" or S.state == "demonetized" or S.state == "scrapbook" then
        S.hypeDisplay = lerp(S.hypeDisplay, S.hype, math.min(1, 8 * dt))
        S.panicDisplay = lerp(S.panicDisplay, S.panic, math.min(1, 8 * dt))
        return
    end

    if S.state == "playing" then
        S.murmurTimer = S.murmurTimer - dt
        if S.murmurTimer <= 0 then
            S.murmurTimer = rnd(0.35, 0.70)
            Audio.play("step", rnd(0.85, 1.35), 0.06)
        end
        if not st.isEndless then
            S.timer = math.max(0, S.timer - dt)
        end
        -- 10-second delayed hint!
        S.idleTime = S.idleTime + dt
        if S.idleTime >= HINT_DELAY then S.tipActive = true end

        if st.mode == "panic" then
            if not S.crisisCalmed then S.panic = clamp(S.panic + st.drain * dt, 0, 100) end
            S.panicDisplay = lerp(S.panicDisplay, S.panic, math.min(1, 10 * dt))
            if S.timer <= 0 and not S.crisisCalmed then S.state = "demonetized"; Audio.play("fail"); return end
        else
            S.hype = math.max(0, S.hype - st.drain * dt)
            S.hypeDisplay = lerp(S.hypeDisplay, S.hype, math.min(1, 10 * dt))
            if S.hype <= 0 or (not st.isEndless and S.timer <= 0) then S.state = "demonetized"; Audio.play("fail"); return end
        end

        S.directorTimer = S.directorTimer - dt
        if S.directorTimer <= 0 then S.directorTimer = 1.9; seedDiverseMoments() end
    end

    -- Townsfolk
    for i, p in ipairs(S.peeps) do
        p.squashX = lerp(p.squashX, 1, math.min(1, 10 * dt))
        p.squashY = lerp(p.squashY, 1, math.min(1, 10 * dt))
        if p.blinkDur > 0 then p.blinkDur = p.blinkDur - dt
        else p.blinkTimer = p.blinkTimer - dt; if p.blinkTimer <= 0 then p.blinkDur = 0.12; p.blinkTimer = rnd(2.2, 5.2) end end
        if p.mood ~= "idle" and p.mood ~= "panic" and p.moodTimer > 0 then
            p.moodTimer = p.moodTimer - dt
            if p.moodTimer <= 0 then p.mood = "idle"; p.expression = "happy"; p.partner = nil; p.congaPrev = nil; pickNewTarget(p) end
        end
        local tx2, ty2, spd = p.tx, p.ty, p.speed
        if p.mood == "conga" then
            if p.congaPrev then tx2, ty2, spd = p.congaPrev.x - 42 * p.congaPrev.facing, p.congaPrev.y, 112
            else tx2, ty2, spd = (st.hasBank and 480 or W / 2) + math.cos(S.t * 0.9) * 280, 505 + math.sin(S.t * 1.8) * 90, 122 end
        elseif (p.mood == "drama" or p.mood == "wholesome") and p.partner then
            p.facing = (p.partner.x >= p.x) and 1 or -1
        end
        local dx, dy, d = norm(tx2 - p.x, ty2 - p.y)
        if d > 8 then
            p.x, p.y = p.x + dx * spd * dt, p.y + dy * spd * dt
            if p.mood ~= "drama" and p.mood ~= "wholesome" then p.facing = (dx >= 0) and 1 or -1 end
            p.bobPhase = p.bobPhase + dt * ((p.mood == "conga" or p.mood == "panic") and 12 or 8)
        else
            p.bobPhase = p.bobPhase + dt * 3.5; p.waitTimer = p.waitTimer - dt
            if p.waitTimer <= 0 and p.mood ~= "conga" then p.waitTimer = (p.mood == "panic") and 0.15 or rnd(0.8, 2.2); pickNewTarget(p) end
        end
        local xMax = (st.hasBank or st.hasNewsVan) and (PLAZA.x2 - 190) or (PLAZA.x2 - 30)
        p.x, p.y = clamp(p.x, PLAZA.x1 + 28, xMax), clamp(p.y, PLAZA.y1 + 24, PLAZA.y2 - 22)
    end

    -- Pets
    for _, pet in ipairs(S.pets) do
        pet.bob = pet.bob + dt * 9; pet.timer = pet.timer - dt
        local dx, dy, d = norm(pet.tx - pet.x, pet.ty - pet.y)
        if d > 10 then pet.x, pet.y = pet.x + dx * 65 * dt, pet.y + dy * 65 * dt; pet.facing = (dx >= 0) and 1 or -1 end
        if pet.timer <= 0 then pet.timer = rnd(1.5, 3.5); pet.tx, pet.ty = rnd(180, 1080), rnd(390, 620) end
    end

    -- Mole mounds (Stage 11)
    for _, m in ipairs(S.mounds) do
        m.timer = m.timer - dt
        if m.timer <= 0 then m.up = not m.up; m.timer = m.up and rnd(2.2, 3.6) or rnd(1.8, 3.2) end
    end

    -- Specials
    for _, sp in ipairs(S.specials) do
        sp.timer = sp.timer - dt
        if sp.role == "bandit" and sp.sub ~= "party" then
            if sp.timer <= 0 then
                sp.sub = (sp.sub == "sneak") and "trip" or ((sp.sub == "trip") and "hide" or "sneak")
                sp.timer = 4.2; sp.tx, sp.ty = rnd(230, 930), rnd(405, 615)
            end
            local spd = (sp.sub == "sneak") and 88 or 16
            local dx, dy, d = norm(sp.tx - sp.x, sp.ty - sp.y)
            if d > 12 then sp.x, sp.y = sp.x + dx * spd * dt, sp.y + dy * spd * dt; sp.facing = (dx >= 0) and 1 or -1 end
        elseif sp.role == "sheriff" and sp.sub ~= "party" then
            local t = sp.targetBandit or S.specials[1]
            if t then local dx, dy, d = norm(t.x - sp.x, t.y - sp.y); if d > 44 then sp.x, sp.y = sp.x + dx * 76 * dt, sp.y + dy * 76 * dt end end
        elseif sp.role == "president" and not S.crisisCalmed and sp.timer <= 0 then
            sp.sub = (sp.sub == "panic") and "burrito" or "panic"; sp.timer = 5.0
        elseif sp.role == "alien" and S.ufo then
            sp.x = S.ufo.x; sp.y = 490 + math.sin(S.t * 2.5) * 14
        elseif sp.role == "vip" then
            if sp.timer <= 0 then sp.sub = (sp.sub == "pose") and "slip" or "pose"; sp.timer = 3.2; sp.tx, sp.ty = rnd(240, 980), rnd(410, 600) end
            local dx, dy, d = norm(sp.tx - sp.x, sp.ty - sp.y)
            if d > 12 then sp.x, sp.y = sp.x + dx * 78 * dt, sp.y + dy * 78 * dt end
        elseif sp.role == "guard" then
            local vip = nil
            for _, o in ipairs(S.specials) do if o.role == "vip" then vip = o end end
            if vip then
                local dx, dy, d = norm((vip.x + (sp.facing * 56)) - sp.x, vip.y - sp.y)
                if d > 10 then sp.x, sp.y = sp.x + dx * 90 * dt, sp.y + dy * 90 * dt end
            end
        elseif (sp.role == "mayorR" or sp.role == "mayorB") and sp.timer <= 0 then
            sp.sub = (sp.sub == "argue") and "shake" or "argue"; sp.timer = 4.0
        elseif sp.role == "robotmayor" or sp.role == "realmayor" then
            if sp.timer <= 0 then sp.timer = rnd(2.8, 4.2); sp.tx, sp.ty = rnd(250, 990), rnd(435, 595) end
            local dx, dy, d = norm(sp.tx - sp.x, sp.ty - sp.y)
            if d > 12 then sp.x, sp.y = sp.x + dx * 48 * dt, sp.y + dy * 48 * dt; sp.facing = (dx >= 0) and 1 or -1 end
        end
        sp.bobPhase = sp.bobPhase + dt * 8
    end

    -- Faster, sneakier Photobombers (0.65s "!" warning!)
    if S.state == "playing" then
        for _, b in ipairs(S.bombers) do
            b.timer = b.timer - dt
            if b.state == "prowl" then
                local dx, dy, d = norm(b.targetX - b.x, b.targetY - b.y)
                if d > 14 then b.x, b.y = b.x + dx * b.prowlSpd * dt, b.y + dy * b.prowlSpd * dt; b.facing = (dx >= 0) and 1 or -1; b.bobPhase = b.bobPhase + dt * 9 end
                if b.timer <= 0 then
                    if dist(b.x, b.y, S.vx, S.vy) < 420 and S.vy > PLAZA.y1 - 40 then b.state = "telegraph"; b.timer = 0.65
                    else b.timer = rnd(1.0, 2.0); b.targetX, b.targetY = rnd(PLAZA.x1 + 50, PLAZA.x2 - 50), rnd(PLAZA.y1 + 40, PLAZA.y2 - 35) end
                end
            elseif b.state == "telegraph" then
                if b.timer <= 0 then b.state = "dash"; b.timer = 1.05; b.targetX, b.targetY = clamp(S.vx + rnd(-18, 18), PLAZA.x1 + 30, PLAZA.x2 - 30), clamp(S.vy + rnd(-12, 12), PLAZA.y1 + 24, PLAZA.y2 - 24) end
            elseif b.state == "dash" then
                local dx, dy, d = norm(b.targetX - b.x, b.targetY - b.y)
                b.x, b.y = b.x + dx * b.dashSpd * dt, b.y + dy * b.dashSpd * dt; b.bobPhase = b.bobPhase + dt * 18
                if b.timer <= 0 or d < 16 then b.state = "cooldown"; b.timer = rnd(1.9, 3.0); b.targetX, b.targetY = rnd(PLAZA.x1 + 50, PLAZA.x2 - 50), rnd(PLAZA.y1 + 40, PLAZA.y2 - 35) end
            else
                local dx, dy = norm(b.targetX - b.x, b.targetY - b.y)
                b.x, b.y = b.x + dx * 120 * dt, b.y + dy * 120 * dt
                if b.timer <= 0 then b.state = "prowl"; b.timer = rnd(1.1, 2.2) end
            end
            b.x, b.y = clamp(b.x, PLAZA.x1 + 24, PLAZA.x2 - 24), clamp(b.y, PLAZA.y1 + 20, PLAZA.y2 - 20)
        end
    end
end

-- =============================================================================
-- 10. UI, 10s-DELAYED SNAP HINT, BREAKING NEWS & 20-CHAPTER SCRAPBOOK
-- =============================================================================
local function drawPulseContinue(y, col)
    local a = 0.62 + math.sin(S.t * 4.2) * 0.34
    local base = col or C.newsYellow
    drawTracked("CLICK ANYWHERE TO CONTINUE", S.fonts.pill14, 0, y, W, "center", { base[1], base[2], base[3], a }, 1.6, { C.ink[1], C.ink[2], C.ink[3], a * 0.5 }, 1.5)
end

local function findBestStorySpot()
    local st = curStage()
    local bx, by, best = W / 2, 500, -1
    local function consider(x, y, sc) if sc > best then bx, by, best = x, y, sc end end
    if st.hasMoles then for _, m in ipairs(S.mounds) do if m.up then consider(m.x, m.y - 10, 110) end end end
    for _, sp in ipairs(S.specials) do
        if sp.role == "president" and sp.sub == "burrito" then consider(sp.x, sp.y, 120)
        elseif sp.role == "alien" then consider(sp.x, sp.y, 115)
        elseif sp.role == "bandit" and sp.sub ~= "party" then consider(sp.x, sp.y, 100)
        elseif sp.role == "vip" then consider(sp.x, sp.y, 98)
        elseif sp.role == "mechanic" then consider(sp.x, sp.y, 96)
        elseif sp.role == "mayorR" then consider(sp.x, sp.y, 94) end
    end
    for _, p in ipairs(S.peeps) do
        if (st.mode == "panic" and (p.mood == "wholesome" or p.mood == "music")) or (st.mode == "hype" and (p.mood == "hat" or p.mood == "conga" or p.mood == "drama" or p.mood == "wholesome" or p.mood == "hero")) then
            consider(p.x, p.y, (p.mood == S.lastTrend) and 35 or 85)
        end
    end
    return bx, by, best
end

local function drawSnapTip()
    if not S.settings.snapTips or not S.tipActive then return end
    local tx, ty, sc = findBestStorySpot()
    if sc <= 0 then return end
    local rad = 46 * (1 + math.sin(S.t * 5.2) * 0.11)
    love.graphics.setLineWidth(3.5); setColor(C.newsYellow, 0.95)
    for i = 0, 11 do
        local a1 = (i / 12) * math.pi * 2 + S.t * 0.9
        love.graphics.arc("line", "open", tx, ty, rad, a1, a1 + 0.28)
    end
    local bx, by = clamp(tx - 60, 16, W - 136), clamp(ty - rad - 36, 86, H - 46)
    drawGlassPill(bx, by, 120, 26, 13, C.newsYellow, 0.96, 3, C.ink)
    drawTracked("SNAP HERE", S.fonts.tiny13, bx, by + 5, 120, "center", C.ink, 0.8)
end

local function drawFloaters()
    for _, fl in ipairs(S.floaters) do
        local p = 1 - clamp(fl.life / fl.maxLife, 0, 1)
        local alpha = (p < 0.72) and 1 or (1 - (p - 0.72) / 0.28)
        local scale = (p < 0.12) and lerp(0.84, 1.05, p / 0.12) or lerp(1.05, 1.0, math.min(1, (p - 0.12) / 0.18))
        local pw = math.max(136, S.fonts.pill14:getWidth(fl.text) + 34)
        local ph = 32
        local cx = clamp(fl.x, pw * 0.5 + 14, W - pw * 0.5 - 14)
        local cy = clamp(fl.y, 102, H - 30)
        love.graphics.push()
        love.graphics.translate(cx, cy)
        love.graphics.scale(scale, scale)
        setColor(C.ink, 0.16 * alpha)
        love.graphics.rectangle("fill", -pw / 2, -ph / 2 + 3, pw, ph, ph / 2, ph / 2)
        setColor(fl.col, 0.96 * alpha)
        love.graphics.rectangle("fill", -pw / 2, -ph / 2, pw, ph, ph / 2, ph / 2)
        setColor({ 1, 1, 1 }, 0.35 * alpha)
        love.graphics.setLineWidth(1.5)
        love.graphics.line(-pw / 2 + 16, -ph / 2 + 1.5, pw / 2 - 16, -ph / 2 + 1.5)
        love.graphics.setFont(S.fonts.pill14)
        setColor({ 1, 1, 1 }, alpha)
        love.graphics.printf(fl.text, -pw / 2, -9, pw, "center")
        love.graphics.pop()
    end
end

local function drawHUD()
    local st = curStage()
    -- Frosted translucent top HUD bar with soft bottom rule
    setColor(C.paper, 0.88)
    love.graphics.rectangle("fill", 0, 0, W, 74)
    setColor(C.ink, 0.12)
    love.graphics.setLineWidth(1.5)
    love.graphics.line(0, 74, W, 74)

    -- Chapter / Sandbox pill
    drawGlassPill(16, 15, 290, 44, 22, st.accent, 0.96, 3)
    local chLabel = st.isEndless and "ENDLESS PLAZA SANDBOX" or string.format("CH %d/20  %s", st.id, st.name)
    drawOutlinedText(chLabel, S.fonts.tiny13, 24, 29, 274, "center", st.isEndless and C.ink or { 1, 1, 1 }, st.isEndless and nil or C.ink, st.isEndless and 0 or 1)

    -- Center Hype / Panic frosted meter pill
    local hx, hy, hw, hh = 318, 15, 480, 44
    drawGlassPill(hx, hy, hw, hh, 22, { 0.14, 0.13, 0.12 }, 0.92, 3)
    if st.mode == "panic" then
        setColor(C.newsYellow, 0.45); love.graphics.rectangle("fill", hx + 4, hy + 4, (hw - 8) * clamp(S.panicDisplay / 100, 0, 1), hh - 8, 18, 18)
        setColor(S.crisisCalmed and C.mint or C.newsRed); love.graphics.rectangle("fill", hx + 4, hy + 4, (hw - 8) * clamp(S.panic / 100, 0, 1), hh - 8, 18, 18)
        local pTxt = S.crisisCalmed and "PEACE RESTORED  0% PANIC" or string.format("PANIC  %3d%%  TO  0%%", math.floor(S.panic + 0.5))
        drawOutlinedText(pTxt, S.fonts.num20, hx, hy + 10, hw, "center", { 1, 1, 1 }, C.ink, 1.5)
    elseif st.isEndless then
        local hf = clamp(S.hype / 500, 0, 1)
        setColor(C.newsYellow, 0.45); love.graphics.rectangle("fill", hx + 4, hy + 4, (hw - 8) * clamp(S.hypeDisplay / 500, 0, 1), hh - 8, 18, 18)
        setColor((S.hype < 25) and C.newsRed or ((S.hype >= 500) and C.violet or C.mint)); love.graphics.rectangle("fill", hx + 4, hy + 4, (hw - 8) * hf, hh - 8, 18, 18)
        drawOutlinedText(string.format("HYPE  %d   •   BEST  %d", math.floor(S.hype + 0.5), math.floor(S.settings.endlessHigh or 0)), S.fonts.num20, hx, hy + 10, hw, "center", { 1, 1, 1 }, C.ink, 1.5)
    else
        local hf = clamp(S.hype / st.goal, 0, 1)
        setColor(C.newsYellow, 0.45); love.graphics.rectangle("fill", hx + 4, hy + 4, (hw - 8) * clamp(S.hypeDisplay / st.goal, 0, 1), hh - 8, 18, 18)
        setColor((S.hype < 22) and C.newsRed or ((hf > 0.72) and C.mint or C.newsYellow)); love.graphics.rectangle("fill", hx + 4, hy + 4, (hw - 8) * hf, hh - 8, 18, 18)
        drawOutlinedText(string.format("HYPE  %3d / %d", math.floor(S.hype + 0.5), st.goal), S.fonts.num20, hx, hy + 10, hw, "center", { 1, 1, 1 }, C.ink, 1.5)
    end

    -- Tabular-aligned Timer pill (or infinity label in Endless)
    local lowT = (not st.isEndless) and (S.timer <= 12)
    drawGlassPill(814, 15, 114, 44, 22, st.isEndless and C.gold or (lowT and C.newsRed or { 0.99, 0.98, 0.95 }), 0.95, 3)
    if st.isEndless then
        drawTracked("NO TIMER", S.fonts.tiny13, 814, 29, 114, "center", C.ink, 0.6)
    else
        drawOutlinedText(string.format("%02ds", math.ceil(S.timer)), S.fonts.num28, 814, 21, 114, "center", lowT and { 1, 1, 1 } or C.ink, lowT and C.ink or nil, lowT and 1.5 or 0)
    end

    -- Snaps counter pill (singular/plural grammar!)
    drawGlassPill(942, 15, 134, 44, 22, C.blockie, 0.95, 3)
    drawOutlinedText((S.photosTaken == 1) and "1 SNAP" or string.format("%d SNAPS", S.photosTaken), S.fonts.pill14, 942, 27, 134, "center", { 1, 1, 1 }, C.ink, 1.2)

    -- Mute & Pause pills
    drawGlassPill(1090, 15, 92, 44, 22, Audio.muted and C.stone or C.mint, 0.95, 3)
    drawOutlinedText(Audio.muted and "MUTED" or "AUDIO", S.fonts.pill14, 1090, 27, 92, "center", { 1, 1, 1 }, C.ink, 1.2)

    drawGlassPill(1196, 15, 68, 44, 22, C.gold, 0.95, 3)
    drawOutlinedText("ESC", S.fonts.pill14, 1196, 27, 68, "center", C.ink)

    -- Glowing frosted "2x / 3x" Viral Streak pill floating right beneath top HUD!
    if (S.streak or 0) >= 3 and S.state == "playing" then
        local is3x = (S.streak >= 6)
        local sCol = is3x and C.violet or C.orange
        local sTxt = is3x
            and string.format("3x FRONT PAGE STREAK  •  %d IN A ROW  •  x2.0 HYPE", S.streak)
            or  string.format("2x VIRAL STREAK  •  %d IN A ROW  •  x1.5 HYPE", S.streak)
        local sw = S.fonts.tiny13:getWidth(sTxt) + 46
        local sx, sy = W / 2 - sw / 2, 82
        local glow = 0.25 + 0.14 * math.sin(S.t * 6)
        setColor(sCol, glow); love.graphics.rectangle("fill", sx - 4, sy - 3, sw + 8, 36, 18, 18)
        drawGlassPill(sx, sy, sw, 30, 15, sCol, 0.96, 3, C.ink)
        drawOutlinedText(sTxt, S.fonts.tiny13, sx, sy + 7, sw, "center", { 1, 1, 1 }, C.ink, 1)
    end
end

local function drawViewfinder()
    local x, y = S.vx - VF_W / 2, S.vy - VF_H / 2
    local kind = evaluateViewfinder(S.vx, S.vy)
    local st = curStage()
    local disp = (kind ~= "boring" and kind ~= "photobomb" and kind ~= "festival" and kind == S.lastTrend) and "stale" or kind
    local tr = DATA.trends[disp]
    local isGreat = (st.mode == "panic" and (tr.panicDelta or 0) < 0) or (st.mode == "hype" and (tr.hype or 0) > 0)

    setColor(isGreat and { 0.14, 0.82, 0.34 } or tr.color, (disp == "boring") and 0.03 or 0.11)
    love.graphics.rectangle("fill", x, y, VF_W, VF_H, 12, 12)
    local cl = 28
    love.graphics.setLineWidth(isGreat and 5.5 or 4.5); setColor(isGreat and { 0.14, 0.82, 0.34 } or C.ink)
    love.graphics.line(x, y + cl, x, y, x + cl, y); love.graphics.line(x + VF_W - cl, y, x + VF_W, y, x + VF_W, y + cl)
    love.graphics.line(x, y + VF_H - cl, x, y + VF_H, x + cl, y + VF_H); love.graphics.line(x + VF_W - cl, y + VF_H, x + VF_W, y + VF_H, x + VF_W, y + VF_H - cl)
    love.graphics.setLineWidth(1.5); setColor(C.ink, 0.42)
    love.graphics.line(S.vx - 8, S.vy, S.vx + 8, S.vy); love.graphics.line(S.vx, S.vy - 8, S.vx, S.vy + 8)

    -- Sleek REC pill inside corner
    drawGlassPill(x + 10, y + 10, 62, 22, 11, C.ink, 0.88, 0)
    love.graphics.setFont(S.fonts.tiny13); setColor({ 1, 1, 1 }); love.graphics.print("REC", x + 19, y + 13)
    if math.floor(S.t * 3.5) % 2 == 0 then setColor(C.newsRed); love.graphics.circle("fill", x + 56, y + 21, 4.5) end

    -- Crisp live top badge (respects Viewfinder Preview Badge setting!)
    if isGreat and S.settings.previewBadge then
        local topTxt = "GREAT SHOT: " .. tr.label
        local tw = math.max(196, S.fonts.tiny13:getWidth(topTxt) + 28)
        local topX, topY = clamp(S.vx - tw / 2, 12, W - tw - 12), math.max(82, y - 34)
        drawGlassPill(topX, topY, tw, 26, 13, { 0.12, 0.72, 0.34 }, 0.96, 2)
        drawOutlinedText(topTxt, S.fonts.tiny13, topX, topY + 5, tw, "center", { 1, 1, 1 }, C.ink, 1)
    end
    local btw = math.max(158, S.fonts.tiny13:getWidth(tr.label) + 28)
    local botX, botY = clamp(S.vx - btw / 2, 12, W - btw - 12), clamp(y + VF_H + 8, 82, H - 36)
    drawGlassPill(botX, botY, btw, 26, 13, tr.color, 0.95, 2)
    drawOutlinedText(tr.label, S.fonts.tiny13, botX, botY + 5, btw, "center", { 1, 1, 1 }, C.ink, 1)
end

local function utf8Slice(s, n)
    local out = {}
    local c = 0
    for _, cp in utf8.codes(s) do
        c = c + 1
        if c > n then break end
        out[c] = utf8.char(cp)
    end
    return table.concat(out)
end

-- Expressive cartoon News Desk Anchor (blazer, tie, headset mic, animated mouth!)
local function drawNewsAnchor(cx, cy, b)
    love.graphics.push()
    love.graphics.translate(cx, cy)
    local bob = b.speaking and (math.sin(b.elapsed * 14) * 2.5) or math.sin(S.t * 2.2) * 1.2

    -- Subtle studio backdrop circle
    setColor({ 0.16, 0.18, 0.24 }, 0.90)
    love.graphics.circle("fill", 0, -10, 72)
    setColor(C.newsYellow, 0.45); love.graphics.setLineWidth(3)
    love.graphics.circle("line", 0, -10, 72)

    love.graphics.push()
    love.graphics.translate(0, bob)
    -- Sharp navy blazer shoulders
    setColor(C.presSuit); love.graphics.polygon("fill", -46, 38, -32, 0, 32, 0, 46, 38)
    setColor(C.ink); love.graphics.setLineWidth(2.8); love.graphics.polygon("line", -46, 38, -32, 0, 32, 0, 46, 38)
    -- White shirt V & sharp red tie
    setColor({ 1, 1, 1 }); love.graphics.polygon("fill", -13, 0, 13, 0, 0, 30)
    setColor(C.newsRed); love.graphics.polygon("fill", -4, 4, 4, 4, 6, 30, 0, 36, -6, 30)

    -- Head
    setColor({ 0.98, 0.85, 0.72 }); love.graphics.circle("fill", 0, -24, 28)
    setColor(C.ink); love.graphics.setLineWidth(2.8); love.graphics.circle("line", 0, -24, 28)
    -- Glossy side-parted anchor hair
    setColor({ 0.24, 0.16, 0.12 })
    love.graphics.arc("fill", "pie", 0, -28, 29, math.pi + 0.1, math.pi * 2 - 0.1)
    love.graphics.ellipse("fill", -8, -48, 16, 8)
    -- Rosy cheeks
    setColor(C.blush); love.graphics.ellipse("fill", -14, -18, 5, 3); love.graphics.ellipse("fill", 14, -18, 5, 3)

    -- Expressive blinking eyes & eyebrows
    local blinking = (math.floor(S.t * 0.7) % 5 == 0 and (S.t % 1) < 0.11)
    setColor(C.ink)
    if blinking then
        love.graphics.setLineWidth(2.4); love.graphics.line(-14, -26, -6, -26); love.graphics.line(6, -26, 14, -26)
    else
        love.graphics.circle("fill", -10, -26, 3.2); love.graphics.circle("fill", 10, -26, 3.2)
    end
    love.graphics.setLineWidth(2.4)
    if b.urgent then
        love.graphics.line(-16, -35, -5, -31); love.graphics.line(16, -35, 5, -31)
    else
        love.graphics.line(-15, -34, -5, -35); love.graphics.line(5, -35, 15, -34)
    end

    -- Animated mouth synced to "mum-mum-mum" syllables!
    if b.speaking and b.mouthOpen > 0.22 then
        setColor({ 0.32, 0.08, 0.08 })
        love.graphics.ellipse("fill", 0, -10, 7.5, 2.5 + b.mouthOpen * 6.5)
        setColor(C.ink); love.graphics.setLineWidth(2)
        love.graphics.ellipse("line", 0, -10, 7.5, 2.5 + b.mouthOpen * 6.5)
    else
        love.graphics.setLineWidth(2.5)
        love.graphics.arc("line", "open", 0, -12, 7, 0.15, math.pi - 0.15)
    end

    -- Headset mic + tiny glowing ON AIR dot!
    love.graphics.setLineWidth(2.6); setColor({ 0.18, 0.18, 0.22 })
    love.graphics.line(-28, -24, -14, -9)
    setColor(b.speaking and C.newsRed or C.mint)
    love.graphics.circle("fill", -12, -8, 3.6)
    love.graphics.pop()

    -- Mini TV News Desk with "CH 4" badge + coffee mug!
    drawPanel(-68, 28, 136, 44, 10, C.newsRed, 2.8, 4)
    drawGlassPill(-42, 38, 84, 24, 12, C.newsYellow, 0.98, 0, C.ink)
    drawTracked("CH 4", S.fonts.tiny13, -42, 42, 84, "center", C.ink, 1.0)
    -- Coffee mug on desk edge
    setColor({ 1, 1, 1 }); love.graphics.rectangle("fill", 42, 16, 14, 14, 3, 3)
    setColor(C.ink); love.graphics.setLineWidth(2); love.graphics.rectangle("line", 42, 16, 14, 14, 3, 3)
    love.graphics.pop()
end

local function drawBreakingNewsBanner()
    local b = S.breaking; if not b then return end
    setColor(C.ink, 0.62); love.graphics.rectangle("fill", 0, 0, W, H)
    local by = 114
    setColor(C.ink, 0.28); love.graphics.rectangle("fill", 0, by + 10, W, 486)
    drawPanel(-8, by, W + 16, 486, 0, C.newsRed, 4)

    -- Bold high-contrast display header ribbon
    setColor(C.newsYellow); love.graphics.rectangle("fill", 0, by + 10, W, 72)
    setColor(C.newsYellow); love.graphics.rectangle("fill", 0, by + 438, W, 38)
    setColor(C.ink); love.graphics.setLineWidth(3)
    love.graphics.line(0, by + 10, W, by + 10); love.graphics.line(0, by + 82, W, by + 82)
    love.graphics.line(0, by + 438, W, by + 438); love.graphics.line(0, by + 476, W, by + 476)
    drawTracked("BREAKING NEWS", S.fonts.display64, 0, by + 8, W, "center", C.newsRed, 2.5, { C.ink[1], C.ink[2], C.ink[3], 0.30 }, 3)

    -- Left: Tilted Polaroid Snapshot
    love.graphics.push(); love.graphics.translate(210, by + 258); love.graphics.rotate(-0.04)
    drawPanel(-138, -118, 276, 236, 12, { 0.99, 0.98, 0.96 }, 3, 10)
    if b.canvas then
        setColor({ 1, 1, 1 }); love.graphics.draw(b.canvas, -120, -100, 0, 240 / 240, 162 / 160)
        setColor(C.ink, 0.85); love.graphics.setLineWidth(2.4); love.graphics.rectangle("line", -120, -100, 240, 162, 4, 4)
    end
    drawTracked(string.format("%s  —  CH %d", b.tag, S.stageIdx), S.fonts.tiny13, -128, 76, 256, "center", C.ink, 0.7)
    love.graphics.pop()

    -- Center-Left: Live News Desk Anchor!
    drawNewsAnchor(450, by + 264, b)

    -- Right: Pills + Wrapping Long Broadcast Headline (typewriter reveal!)
    local rx, rw = 556, 676
    drawGlassPill(rx, by + 114, 212, 36, 18, b.color, 0.96, 3)
    drawTracked(b.label, S.fonts.tiny13, rx, by + 123, 212, "center", { 1, 1, 1 }, 0.7, { C.ink[1], C.ink[2], C.ink[3], 0.3 }, 1)

    local dCol = b.isPanic and ((b.delta < 0) and C.mint or C.newsRed) or ((b.delta >= 0) and C.mint or C.newsRed)
    local dTxt = b.isPanic and (b.delta < 0 and (b.delta .. " PANIC") or ("+" .. b.delta .. " PANIC")) or (b.delta >= 0 and ("+" .. b.delta .. " HYPE") or (b.delta .. " HYPE"))
    drawGlassPill(rx + 226, by + 114, 152, 36, 18, dCol, 0.96, 3)
    drawOutlinedText(dTxt, S.fonts.num20, rx + 226, by + 121, 152, "center", { 1, 1, 1 }, C.ink, 1)

    -- Subtle frosted teleprompter panel for super crisp long-headline legibility
    drawGlassPill(rx - 10, by + 162, rw + 10, 174, 16, { 0.14, 0.10, 0.10 }, 0.28, 0)
    local shownTxt = b.speaking and utf8Slice(b.headline, b.shownChars) or b.headline
    drawOutlinedText(shownTxt, S.fonts.title28, rx + 8, by + 178, rw - 24, "left", { 1, 1, 1 }, C.ink, 2)
    drawOutlinedText(b.sub, S.fonts.med20, rx, by + 350, rw, "left", C.newsYellow, C.ink, 2)

    -- Quiet editorial commentary pill tying the moment to the media literacy arc
    if b.note then
        drawGlassPill(rx - 10, by + 388, rw + 10, 36, 12, { 0.14, 0.10, 0.10 }, 0.42, 0, { 1, 0.92, 0.56, 0.35 })
        love.graphics.setFont(S.fonts.pill14)
        setColor({ 0.99, 0.96, 0.88 })
        love.graphics.printf(b.note, rx + 8, by + 397, rw - 26, "left")
    end

    local tickTxt = b.speaking and "LIVE REPORTER AT DESK   /   HEADLINE HUSTLE CHANNEL 4   /   ON AIR" or ("HEADLINE HUSTLE   /   " .. b.tag .. "   /   CHANNEL 4")
    drawTracked(tickTxt, S.fonts.tiny13, 0, by + 449, W, "center", C.ink, 0.9)

    -- Skip lock indicator: "ON AIR..." while speaking, then smooth "CLICK ANYWHERE TO CONTINUE"!
    if b.speaking then
        local prog = clamp(b.elapsed / b.duration, 0, 1)
        drawGlassPill(W / 2 - 120, 622, 240, 34, 17, { 0.16, 0.14, 0.14 }, 0.92, 2, C.newsYellow)
        if math.floor(S.t * 5) % 2 == 0 then
            setColor(C.newsRed); love.graphics.circle("fill", W / 2 - 90, 639, 5)
        end
        drawTracked("ON AIR...", S.fonts.tiny13, W / 2 - 74, 630, 150, "center", C.newsYellow, 1.4)
        -- Tiny sleek speech progress bar
        setColor(C.newsYellow, 0.75)
        love.graphics.rectangle("fill", W / 2 - 102, 650, 204 * prog, 3, 1.5, 1.5)
    else
        drawPulseContinue(632, C.newsYellow)
    end
end

local function drawBadgeIcon(icon, cx, cy, col, locked)
    love.graphics.push()
    love.graphics.translate(cx, cy)
    local base = locked and { 0.62, 0.60, 0.56 } or col
    setColor(base); love.graphics.circle("fill", 0, 0, 24)
    love.graphics.setLineWidth(2.5); setColor(C.ink, locked and 0.45 or 1); love.graphics.circle("line", 0, 0, 24)
    if locked then
        setColor({ 1, 1, 1 }, 0.9)
        love.graphics.arc("line", "open", 0, -2, 6, math.pi, 0)
        love.graphics.rectangle("fill", -8, -1, 16, 12, 3, 3)
    elseif icon == "cam" then
        setColor({ 1, 1, 1 }); love.graphics.rectangle("fill", -11, -7, 22, 15, 4, 4)
        setColor(C.ink); love.graphics.circle("fill", 0, 0.5, 5)
        setColor(C.newsRed); love.graphics.circle("fill", 7, -4, 2.2)
    elseif icon == "bag" then
        setColor(C.newsYellow); love.graphics.circle("fill", 0, 3, 9)
        love.graphics.polygon("fill", -5, -8, 5, -8, 2, -2, -2, -2)
        drawOutlinedText("$", S.fonts.tiny13, -8, -4, 16, "center", C.ink)
    elseif icon == "check" then
        love.graphics.setLineWidth(4); setColor({ 1, 1, 1 })
        love.graphics.line(-9, 1, -2, 8, 10, -7)
    elseif icon == "ufo" then
        setColor({ 1, 1, 1 }); love.graphics.ellipse("fill", 0, 2, 13, 5)
        love.graphics.arc("fill", "pie", 0, 1, 7, math.pi, 0)
        setColor(C.newsYellow); love.graphics.circle("fill", -6, 3, 1.8); love.graphics.circle("fill", 0, 4, 1.8); love.graphics.circle("fill", 6, 3, 1.8)
    elseif icon == "paw" then
        setColor({ 1, 1, 1 })
        love.graphics.circle("fill", 0, 5, 6.5)
        love.graphics.circle("fill", -8, -2, 3.2); love.graphics.circle("fill", -2.8, -7, 3.2)
        love.graphics.circle("fill", 2.8, -7, 3.2); love.graphics.circle("fill", 8, -2, 3.2)
    elseif icon == "star" then
        setColor(C.newsYellow)
        local pts = {}
        for k = 0, 9 do
            local ang = -math.pi / 2 + k * math.pi / 5
            local rr = (k % 2 == 0) and 12 or 5.5
            pts[#pts + 1] = math.cos(ang) * rr; pts[#pts + 1] = math.sin(ang) * rr
        end
        love.graphics.polygon("fill", pts)
    elseif icon == "heart" then
        drawHeart(0, 1, 10, C.newsRed)
    elseif icon == "crown" then
        setColor(C.newsYellow)
        love.graphics.polygon("fill", -11, 7, -11, -6, -4, 0, 0, -9, 4, 0, 11, -6, 11, 7)
        love.graphics.setLineWidth(1.5); setColor(C.ink)
        love.graphics.polygon("line", -11, 7, -11, -6, -4, 0, 0, -9, 4, 0, 11, -6, 11, 7)
    end
    love.graphics.pop()
end

local function drawToasts()
    for i, ts in ipairs(S.toasts) do
        local slide = 1
        if ts.age < 0.32 then
            local p = ts.age / 0.32
            slide = 1 - (1 - p) * (1 - p) * (1 - p)
        elseif ts.age > ts.duration - 0.40 then
            local p = clamp((ts.duration - ts.age) / 0.40, 0, 1)
            slide = p * p
        end
        local tw, th = 356, 70
        local tx = W - tw - 18 + (1 - slide) * (tw + 36)
        local ty = 86 + (i - 1) * 80
        drawGlassPill(tx, ty, tw, th, 18, { 0.99, 0.98, 0.95 }, 0.97, 6, C.ink)
        drawBadgeIcon(ts.icon, tx + 38, ty + th / 2, ts.col, false)
        drawTracked("ACHIEVEMENT UNLOCKED", S.fonts.tiny13, tx + 72, ty + 11, tw - 84, "left", C.newsRed, 0.8)
        drawOutlinedText(ts.title, S.fonts.med20, tx + 72, ty + 29, tw - 84, "left", C.ink)
    end
end

local function getMenuRects()
    local bx, bw, bh = W / 2 - 170, 340, 52
    local y0 = 294
    return {
        { id = "play",     label = "Play",     x = bx, y = y0,       w = bw, h = bh, col = C.mint },
        { id = "chapters", label = "Chapters", x = bx, y = y0 + 62,  w = bw, h = bh, col = C.orange },
        { id = "settings", label = "Settings", x = bx, y = y0 + 124, w = bw, h = bh, col = C.blockie },
        { id = "help",     label = "Help",     x = bx, y = y0 + 186, w = bw, h = bh, col = C.gold },
    }
end

local function drawMenuLogoEmblem(cx, cy, t)
    love.graphics.push()
    love.graphics.translate(cx, cy)
    local bob = math.sin(t * 2.4) * 2.2
    love.graphics.translate(0, bob)

    -- Soft sparkle accents flanking the emblem
    local function spark(sx, sy, r, col)
        setColor(col)
        love.graphics.polygon("fill", sx, sy - r, sx + r * 0.28, sy - r * 0.28, sx + r, sy, sx + r * 0.28, sy + r * 0.28,
            sx, sy + r, sx - r * 0.28, sy + r * 0.28, sx - r, sy, sx - r * 0.28, sy - r * 0.28)
    end
    spark(-64, -8, 8 + math.sin(t * 4.2) * 1.5, C.newsYellow)
    spark(64, -14, 7 + math.cos(t * 4.0) * 1.5, C.newsRed)

    -- Left/back tilted mini Jumbotron TV frame with rabbit-ear antennas!
    love.graphics.push()
    love.graphics.translate(-22, -4)
    love.graphics.rotate(-0.14)
    love.graphics.setLineWidth(2.6); setColor(C.ink)
    love.graphics.line(-10, -20, -20, -34)
    love.graphics.line(6, -20, 14, -33)
    setColor(C.newsRed); love.graphics.circle("fill", -20, -34, 3)
    setColor(C.newsYellow); love.graphics.circle("fill", 14, -33, 3)
    drawPanel(-26, -20, 52, 36, 7, C.bezel, 2.5, 4)
    setColor(C.screenBg); love.graphics.rectangle("fill", -20, -14, 40, 24, 4, 4)
    setColor(C.newsYellow, 0.92); love.graphics.rectangle("fill", -17, -11, 34, 18, 3, 3)
    setColor(C.newsRed); love.graphics.rectangle("fill", -17, -11, 18, 8, 2, 2)
    setColor({ 1, 1, 1 }); love.graphics.rectangle("fill", -14, -8, 4, 2)
    setColor(C.ink, 0.72); love.graphics.rectangle("fill", -14, 0, 26, 3, 1.5, 1.5)
    love.graphics.pop()

    -- Front/right bold Cartoon Camera overlapping the Jumbotron!
    love.graphics.push()
    love.graphics.translate(16, 4)
    love.graphics.rotate(0.06)
    -- Shadow
    setColor(C.ink, 0.22); love.graphics.rectangle("fill", -29, -15, 62, 42, 10, 10)
    -- Viewfinder hump & mint shutter button
    drawPanel(-13, -27, 26, 14, 5, C.newsRed, 2.5)
    drawPanel(-24, -22, 11, 7, 3, C.mint, 2.2)
    -- Warm cream camera body + racing stripe
    drawPanel(-31, -18, 62, 42, 10, C.paper, 2.8)
    setColor(C.paperDark); love.graphics.rectangle("fill", -29, 10, 58, 12, 4, 4)
    setColor(C.newsRed); love.graphics.rectangle("fill", -29, -12, 58, 7)
    setColor(C.ink); love.graphics.rectangle("fill", -29, -5, 58, 2.5)
    -- Blinking REC dot
    if math.floor(t * 2.8) % 2 == 0 then
        setColor(C.newsRed, 0.35); love.graphics.circle("fill", 21, -9, 6.5)
    end
    setColor(C.newsRed); love.graphics.circle("fill", 21, -9, 4)
    setColor(C.ink); love.graphics.setLineWidth(1.5); love.graphics.circle("line", 21, -9, 4)
    -- Flash chip
    setColor({ 1, 0.96, 0.72 }); love.graphics.rectangle("fill", -25, -1, 10, 7, 2, 2)
    setColor(C.ink); love.graphics.setLineWidth(1.6); love.graphics.rectangle("line", -25, -1, 10, 7, 2, 2)
    -- Big expressive camera lens
    setColor(C.silver); love.graphics.circle("fill", 0, 5, 16)
    setColor(C.ink); love.graphics.setLineWidth(2.6); love.graphics.circle("line", 0, 5, 16)
    setColor(C.bezel); love.graphics.circle("fill", 0, 5, 11.5)
    setColor(C.blockie); love.graphics.circle("fill", 0, 5, 8.5)
    setColor(C.ink, 0.85); love.graphics.circle("fill", 0, 5, 4)
    setColor({ 1, 1, 1 }, 0.95); love.graphics.circle("fill", -3.2, 1.8, 2.8)
    love.graphics.pop()

    love.graphics.pop()
end

local function drawTitleScreen()
    -- Subtle frosted veil so wandering Roundies & Blockies remain alive underneath!
    setColor(C.paper, 0.34); love.graphics.rectangle("fill", 0, 0, W, H)

    -- Bold editorial masthead card (room at top edge for Camera + Jumbotron logo emblem!)
    local cx, cy, cw, ch = W / 2 - 360, 78, 720, 198
    drawGlassPill(cx, cy, cw, ch, 30, { 0.99, 0.98, 0.95 }, 0.92, 10, C.ink)
    drawMenuLogoEmblem(W / 2, cy - 10, S.t)
    drawGlassPill(W / 2 - 134, cy + 32, 268, 26, 13, C.newsRed, 0.96, 2)
    drawTracked("20-CHAPTER STORY CAMPAIGN", S.fonts.tiny13, W / 2 - 134, cy + 37, 268, "center", { 1, 1, 1 }, 1.1)
    local bob = math.sin(S.t * 2.2) * 2.2
    drawTracked("HEADLINE HUSTLE", S.fonts.display64, cx, cy + 68 + bob, cw, "center", C.ink, 1.4, { C.ink[1], C.ink[2], C.ink[3], 0.14 }, 3)
    drawOutlinedText("Snap the chaos. Shape the town.", S.fonts.med20, cx + 40, cy + 148, cw - 80, "center", C.newsRed)

    -- 4 large clickable frosted pill buttons (hover + keyboard highlight!)
    for i, it in ipairs(getMenuRects()) do
        if S.mx >= it.x and S.mx <= it.x + it.w and S.my >= it.y and S.my <= it.y + it.h then S.menuIdx = i end
        local active = (S.menuIdx == i)
        local sc = active and 1.03 or 1.0
        love.graphics.push()
        love.graphics.translate(it.x + it.w / 2, it.y + it.h / 2)
        love.graphics.scale(sc, sc)
        drawGlassPill(-it.w / 2, -it.h / 2, it.w, it.h, it.h / 2, active and it.col or { 0.99, 0.98, 0.95 }, 0.95, active and 5 or 3, C.ink)
        local tc = (active and it.id ~= "help") and { 1, 1, 1 } or C.ink
        drawOutlinedText(it.label, S.fonts.title28, -it.w / 2, -18, it.w, "center", tc)
        love.graphics.pop()
    end

    if S.settings.highestUnlocked > 1 then
        local lx, ly, lw, lh = W / 2 - 150, 558, 300, 38
        drawGlassPill(lx, ly, lw, lh, 19, C.newsYellow, 0.96, 3, C.ink)
        drawTracked("CONTINUE CHAPTER " .. S.settings.highestUnlocked, S.fonts.tiny13, lx, ly + 11, lw, "center", C.ink, 0.8)
    end

    drawTracked("UP / DOWN + ENTER   OR   CLICK A BUTTON", S.fonts.tiny13, 0, 650, W, "center", C.ink, 1.0, { 1, 1, 1, 0.7 }, 1)

    -- Clear frosted auto-updater status pill (bottom-left)
    local isUpdating = (S.updateState == "checking" or S.updateState == "updating")
    local isReady = (S.updateState == "ready" and S.updateVersion ~= nil)
    local isOffline = (S.updateState == "offline")
    local bTxt
    if isReady then
        bTxt = "v" .. S.updateVersion .. " ready  •  Restart to update"
    elseif isUpdating then
        bTxt = "v" .. LOCAL_VERSION .. "  •  Updating..."
    elseif isOffline then
        bTxt = "v" .. LOCAL_VERSION .. "  •  Offline"
    else
        bTxt = "v" .. LOCAL_VERSION .. "  •  Up to date"
    end
    local tw = S.fonts.tiny13:getWidth(bTxt)
    local bx, by, bw, bh = 22, H - 54, tw + 46, 34
    S.updateRect = { x = bx, y = by, w = bw, h = bh }
    local hovering = (S.mx >= bx and S.mx <= bx + bw and S.my >= by and S.my <= by + bh)
    local bg = isReady and (hovering and C.newsYellow or C.mint) or (hovering and C.newsYellow or { 0.99, 0.98, 0.95 })
    local border = (isReady or hovering) and C.ink or (isUpdating and C.blockie or { C.ink[1], C.ink[2], C.ink[3], 0.25 })
    local txtCol = isReady and (hovering and C.ink or { 1, 1, 1 }) or C.ink
    drawGlassPill(bx, by, bw, bh, 17, bg, (isReady or hovering) and 0.98 or 0.90, (isReady or hovering) and 4 or 2, border)
    if isUpdating then
        local pulse = 0.5 + 0.5 * math.sin(S.t * 6.5)
        local dCol = { lerp(C.blockie[1], C.gold[1], pulse), lerp(C.blockie[2], C.gold[2], pulse), lerp(C.blockie[3], C.gold[3], pulse) }
        setColor(dCol, 0.28); love.graphics.circle("fill", bx + 17, by + bh / 2, 7.5 + pulse * 1.5)
        setColor(dCol); love.graphics.circle("fill", bx + 17, by + bh / 2, 4.5)
    elseif isReady then
        setColor(hovering and C.newsRed or C.newsYellow); love.graphics.circle("fill", bx + 17, by + bh / 2, 4.8)
    elseif isOffline then
        setColor(C.stone); love.graphics.circle("fill", bx + 17, by + bh / 2, 4.5)
    else
        setColor(C.mint); love.graphics.circle("fill", bx + 17, by + bh / 2, 4.5)
    end
    love.graphics.setFont(S.fonts.tiny13); setColor(txtCol)
    love.graphics.print(bTxt, bx + 29, by + 9)

    -- Compact frosted Press Badges button (bottom-right)
    local uCount = countUnlockedAchievements()
    local bt = string.format("Press Badges  %d/%d", uCount, #DATA.achievements)
    local btw = S.fonts.tiny13:getWidth(bt) + 46
    local pbx, pby, pbh = W - btw - 22, H - 54, 34
    S.badgesRect = { x = pbx, y = pby, w = btw, h = pbh }
    local bHov = (S.mx >= pbx and S.mx <= pbx + btw and S.my >= pby and S.my <= pby + pbh)
    drawGlassPill(pbx, pby, btw, pbh, 17, bHov and C.newsYellow or { 0.99, 0.98, 0.95 }, 0.92, bHov and 4 or 2, C.ink)
    setColor(uCount > 0 and C.gold or C.stone); love.graphics.circle("fill", pbx + 17, pby + pbh / 2, 4.5)
    love.graphics.setFont(S.fonts.tiny13); setColor(C.ink)
    love.graphics.print(bt, pbx + 29, pby + 9)
end

local function drawChaptersOverlay()
    setColor(C.ink, 0.62); love.graphics.rectangle("fill", 0, 0, W, H)
    local px, py, pw, ph = W / 2 - 510, 42, 1020, 636
    drawPanel(px, py, pw, ph, 28, { 0.99, 0.98, 0.95 }, 3, 12)
    drawTracked("CHAPTER SELECT", S.fonts.tiny13, px, py + 20, pw, "center", C.newsRed, 1.8)
    drawOutlinedText("Replay Any Unlocked Chapter or Go Endless", S.fonts.title28, px, py + 38, pw, "center", C.ink)

    local cw, ch, gx, gy = 186, 84, 12, 14
    local x0 = px + (pw - (5 * cw + 4 * gx)) / 2
    local y0 = py + 92
    for i = 1, #DATA.stages do
        local st = DATA.stages[i]
        local col, row = (i - 1) % 5, math.floor((i - 1) / 5)
        local rx, ry = x0 + col * (cw + gx), y0 + row * (ch + gy)
        local unlocked = (i <= (S.settings.highestUnlocked or 1))
        local hov = unlocked and (S.mx >= rx and S.mx <= rx + cw and S.my >= ry and S.my <= ry + ch)
        drawGlassPill(rx, ry, cw, ch, 16, unlocked and (hov and st.accent or C.paper) or { 0.87, 0.85, 0.81 }, unlocked and 0.98 or 0.72, hov and 4 or 2, unlocked and C.ink or { C.ink[1], C.ink[2], C.ink[3], 0.25 })
        drawGlassPill(rx + 12, ry + 11, 56, 22, 11, unlocked and (hov and C.newsYellow or st.accent) or C.stone, 0.95, 0)
        drawTracked("CH " .. i, S.fonts.tiny13, rx + 12, ry + 14, 56, "center", unlocked and (hov and C.ink or { 1, 1, 1 }) or { 1, 1, 1 }, 0.6)
        if not unlocked then
            drawTracked("LOCKED", S.fonts.tiny13, rx + cw - 76, ry + 14, 64, "right", { 0.45, 0.42, 0.39 }, 0.7)
        elseif st.mode == "panic" then
            drawTracked("CRISIS", S.fonts.tiny13, rx + cw - 76, ry + 14, 64, "right", hov and C.newsYellow or C.newsRed, 0.6)
        end
        love.graphics.setFont(S.fonts.tiny13); setColor(hov and { 1, 1, 1 } or (unlocked and C.ink or { 0.45, 0.42, 0.39 }))
        local nameW = S.fonts.tiny13:getWidth(st.name)
        local maxW = cw - 24
        if nameW > maxW then
            local sc = maxW / nameW
            love.graphics.push(); love.graphics.translate(rx + 12, ry + 41); love.graphics.scale(sc, sc)
            love.graphics.print(st.name, 0, 0); love.graphics.pop()
        else
            love.graphics.print(st.name, rx + 12, ry + 40)
        end
        love.graphics.setFont(S.fonts.tiny13); setColor(hov and { 1, 1, 1, 0.88 } or { 0.42, 0.39, 0.35 })
        love.graphics.print(st.sub, rx + 12, ry + 61)
    end

    -- Prominent Endless Plaza Sandbox button!
    local ex, ey, ew, eh = px + 60, py + 496, pw - 120, 62
    local eHov = (S.mx >= ex and S.mx <= ex + ew and S.my >= ey and S.my <= ey + eh)
    drawGlassPill(ex, ey, ew, eh, 31, eHov and C.mint or C.newsYellow, 0.98, eHov and 5 or 3, C.ink)
    drawOutlinedText("ENDLESS PLAZA SANDBOX", S.fonts.title28, ex + 26, ey + 14, 480, "left", eHov and { 1, 1, 1 } or C.ink, eHov and C.ink or nil, eHov and 1.5 or 0)
    local bestTxt = string.format("NO TIMER  •  BEST %d HYPE  •  STREAK %d", math.floor(S.settings.endlessHigh or 0), math.floor(S.settings.bestStreak or 0))
    drawTracked(bestTxt, S.fonts.tiny13, ex + ew - 390, ey + 23, 360, "right", eHov and { 1, 1, 1 } or C.ink, 0.7)

    local bx, by, bw, bh = W / 2 - 130, py + 572, 260, 44
    drawGlassPill(bx, by, bw, bh, 22, C.blockie, 0.96, 3, C.ink)
    drawOutlinedText((S.chaptersFrom == "paused") and "Back to Pause" or "Back to Menu", S.fonts.pill14, bx, by + 12, bw, "center", { 1, 1, 1 }, C.ink, 1)
end

local function drawBadgesOverlay()
    setColor(C.ink, 0.62); love.graphics.rectangle("fill", 0, 0, W, H)
    local px, py, pw, ph = W / 2 - 480, 74, 960, 572
    drawPanel(px, py, pw, ph, 28, { 0.99, 0.98, 0.95 }, 3, 12)
    drawTracked("SECRET PRESS BADGES", S.fonts.tiny13, px, py + 24, pw, "center", C.newsRed, 1.8)
    drawOutlinedText(string.format("Press Achievements  (%d / %d Unlocked)", countUnlockedAchievements(), #DATA.achievements), S.fonts.title28, px, py + 44, pw, "center", C.ink)

    local cw, ch, gx, gy = 430, 92, 28, 16
    local x0 = px + (pw - (2 * cw + gx)) / 2
    local y0 = py + 102
    for i, a in ipairs(DATA.achievements) do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local rx, ry = x0 + col * (cw + gx), y0 + row * (ch + gy)
        local unlocked = (S.achievements[a.id] == true)
        drawGlassPill(rx, ry, cw, ch, 18, unlocked and C.paper or { 0.90, 0.88, 0.84 }, unlocked and 0.98 or 0.78, 2, unlocked and C.ink or { C.ink[1], C.ink[2], C.ink[3], 0.25 })
        drawBadgeIcon(a.icon, rx + 46, ry + ch / 2, a.col, not unlocked)
        drawOutlinedText(unlocked and a.title or "Locked Badge", S.fonts.med20, rx + 88, ry + 14, cw - 104, "left", unlocked and C.ink or { 0.42, 0.40, 0.37 })
        love.graphics.setFont(S.fonts.pill14); setColor(unlocked and { 0.24, 0.22, 0.19 } or { 0.46, 0.43, 0.40 })
        love.graphics.printf(a.desc, rx + 88, ry + 42, cw - 104, "left")
    end

    local bx, by, bw, bh = W / 2 - 130, py + ph - 66, 260, 44
    drawGlassPill(bx, by, bw, bh, 22, C.blockie, 0.96, 3, C.ink)
    drawOutlinedText("Back to Menu", S.fonts.pill14, bx, by + 12, bw, "center", { 1, 1, 1 }, C.ink, 1)
end

local SETTINGS_CARD = { x = W / 2 - 330, y = 84, w = 660, h = 552 }
local VOL_SLIDER = { x = SETTINGS_CARD.x + 260, y = SETTINGS_CARD.y + 114, w = 320, h = 16 }

local function setFullscreenMode(enabled, skipSave)
    enabled = not not enabled
    S.settings.fullscreen = enabled
    if love.window and love.window.setFullscreen then
        love.window.setFullscreen(enabled, "desktop")
    end
    syncVirtualMouse()
    if not skipSave then saveSettings() end
end

local function toggleFullscreen()
    setFullscreenMode(not S.settings.fullscreen)
    Audio.play("click", S.settings.fullscreen and 1.12 or 0.96)
end

local function getSettingsRows()
    local y = SETTINGS_CARD.y
    return {
        { id = "muted",        label = "Mute All Audio (M)",       val = S.settings.muted,        y = y + 162 },
        { id = "snapTips",     label = "Show \"SNAP HERE!\" Tips", val = S.settings.snapTips,     y = y + 220 },
        { id = "previewBadge", label = "Viewfinder Preview Badge", val = S.settings.previewBadge, y = y + 278 },
        { id = "screenShake",  label = "Screen Shake & Flash",     val = S.settings.screenShake,  y = y + 336 },
        { id = "fullscreen",   label = "Fullscreen (F11)",         val = S.settings.fullscreen,   y = y + 394 },
    }
end

local function drawSettingsOverlay()
    setColor(C.ink, 0.60); love.graphics.rectangle("fill", 0, 0, W, H)
    local c = SETTINGS_CARD
    drawPanel(c.x, c.y, c.w, c.h, 28, { 0.99, 0.98, 0.95 }, 3, 12)
    drawTracked("SETTINGS", S.fonts.tiny13, c.x, c.y + 26, c.w, "center", C.newsRed, 1.8)
    drawOutlinedText("Broadcast Preferences", S.fonts.title28, c.x, c.y + 46, c.w, "center", C.ink)

    love.graphics.setFont(S.fonts.med20); setColor(C.ink)
    love.graphics.print("Master Volume", c.x + 48, c.y + 110)
    local sl = VOL_SLIDER
    setColor(C.paperDark); love.graphics.rectangle("fill", sl.x, sl.y, sl.w, sl.h, 8, 8)
    setColor(C.mint); love.graphics.rectangle("fill", sl.x, sl.y, sl.w * S.settings.volume, sl.h, 8, 8)
    setColor(C.ink); love.graphics.setLineWidth(2); love.graphics.rectangle("line", sl.x, sl.y, sl.w, sl.h, 8, 8)
    local kx = sl.x + sl.w * S.settings.volume
    setColor({ 1, 1, 1 }); love.graphics.circle("fill", kx, sl.y + sl.h / 2, 13)
    setColor(C.ink); love.graphics.setLineWidth(2.5); love.graphics.circle("line", kx, sl.y + sl.h / 2, 13)
    drawOutlinedText(string.format("%d%%", math.floor(S.settings.volume * 100 + 0.5)), S.fonts.num20, sl.x + sl.w + 14, sl.y - 4, 52, "right", C.ink)

    for _, r in ipairs(getSettingsRows()) do
        love.graphics.setFont(S.fonts.med20); setColor(C.ink)
        love.graphics.print(r.label, c.x + 48, r.y + 9)
        local tx, ty, tw, th = c.x + c.w - 148, r.y + 4, 100, 38
        drawGlassPill(tx, ty, tw, th, 19, r.val and C.mint or C.stone, 0.96, 2, C.ink)
        drawOutlinedText(r.val and "ON" or "OFF", S.fonts.pill14, tx, ty + 10, tw, "center", { 1, 1, 1 }, C.ink, 1)
    end

    local bx, by, bw, bh = W / 2 - 130, c.y + c.h - 72, 260, 48
    drawGlassPill(bx, by, bw, bh, 24, C.blockie, 0.96, 3, C.ink)
    drawOutlinedText((S.settingsFrom == "paused") and "Back to Pause" or "Back to Menu", S.fonts.pill14, bx, by + 14, bw, "center", { 1, 1, 1 }, C.ink, 1)
end

local function drawHelpOverlay()
    setColor(C.ink, 0.62); love.graphics.rectangle("fill", 0, 0, W, H)
    local px, py, pw, ph = W / 2 - 470, 50, 940, 622
    drawPanel(px, py, pw, ph, 28, { 0.99, 0.98, 0.95 }, 3, 12)
    drawTracked("FIELD GUIDE", S.fonts.tiny13, px, py + 22, pw, "center", C.newsRed, 1.8)
    drawOutlinedText("How to Play Headline Hustle", S.fonts.title28, px, py + 42, pw, "center", C.ink)

    local function drawRowCard(rx, ry, rw, rh, title, body, drawIconFn)
        drawGlassPill(rx, ry, rw, rh, 18, C.paper, 0.96, 2)
        love.graphics.push()
        love.graphics.translate(rx + 56, ry + rh / 2)
        drawIconFn()
        love.graphics.pop()
        drawOutlinedText(title, S.fonts.med20, rx + 110, ry + 13, rw - 128, "left", C.ink)
        love.graphics.setFont(S.fonts.body16); setColor({ 0.25, 0.23, 0.20 })
        love.graphics.printf(body, rx + 110, ry + 41, rw - 128, "left")
    end

    local colX, rowW, rowH = px + 34, pw - 68, 84
    drawRowCard(colX, py + 94, rowW, rowH, "1. Click a Pic & Broadcast Live",
        "Move the camera frame with your mouse and Left-Click when the corners glow green to air your snapshot on the Giant Jumbotron.",
        function()
            setColor({ 0.14, 0.80, 0.34 }, 0.16); love.graphics.rectangle("fill", -30, -22, 60, 44, 6, 6)
            love.graphics.setLineWidth(4); setColor({ 0.14, 0.80, 0.34 })
            love.graphics.line(-30, -8, -30, -22, -16, -22); love.graphics.line(16, -22, 30, -22, 30, -8)
            love.graphics.line(-30, 8, -30, 22, -16, 22); love.graphics.line(16, 22, 30, 22, 30, 8)
            setColor(C.newsRed); love.graphics.circle("fill", -18, -11, 4)
        end)

    drawRowCard(colX, py + 186, rowW, rowH, "2. Shape the Town",
        "Whatever hits the Jumbotron spreads across the plaza — hats spark Hat Fever, dancing triggers Conga Lines, and hugs calm drama.",
        function()
            setColor(C.roundie); love.graphics.circle("fill", -12, 2, 16); setColor(C.ink); love.graphics.setLineWidth(2.4); love.graphics.circle("line", -12, 2, 16)
            setColor(C.blockie); love.graphics.rectangle("fill", 2, -14, 30, 30, 6, 6); setColor(C.ink); love.graphics.rectangle("line", 2, -14, 30, 30, 6, 6)
            drawHeart(2, -18, 6, C.pink)
        end)

    drawRowCard(colX, py + 278, rowW, rowH, "3. Watch Out for Photobombers  (-18 HYPE)",
        "Sunglasses troublemakers flash a red \"!\" badge before jumping into your frame. Wait a moment for them to jog past before clicking.",
        function()
            setColor(C.bomber); love.graphics.circle("fill", 0, 6, 18); setColor(C.ink); love.graphics.setLineWidth(2.4); love.graphics.circle("line", 0, 6, 18)
            setColor(C.newsRed); love.graphics.rectangle("fill", -16, -6, 32, 5, 2, 2)
            setColor(C.ink); love.graphics.rectangle("fill", -12, 1, 10, 6, 2, 2); love.graphics.rectangle("fill", 2, 1, 10, 6, 2, 2)
            drawGlassPill(-11, -30, 22, 20, 6, C.newsRed, 0.98, 0, C.ink)
            drawOutlinedText("!", S.fonts.tiny13, -11, -28, 22, "center", C.newsYellow)
        end)

    drawRowCard(colX, py + 370, rowW, rowH, "4. Avoid Boring (-12) & Stale (-15) Shots",
        "Photographing empty walking loses viewers (-12 HYPE). Repeating the exact same trend twice in a row triggers Stale Content (-15 HYPE).",
        function()
            drawGlassPill(-34, -13, 68, 26, 13, C.stone, 0.95, 1, C.ink)
            drawOutlinedText("-15", S.fonts.tiny13, -34, -8, 68, "center", { 1, 1, 1 })
        end)

    drawRowCard(colX, py + 462, rowW, rowH, "5. Crisis Stages  (Panic 100% to 0%)",
        "During emergency chapters, drop the Panic Meter to 0% by snapping wholesome hugs, calming music, alien waves, or the burrito twist.",
        function()
            setColor({ 0.16, 0.15, 0.14 }); love.graphics.rectangle("fill", -32, -10, 64, 20, 10, 10)
            setColor(C.mint); love.graphics.rectangle("fill", -29, -7, 36, 14, 7, 7)
            setColor(C.ink); love.graphics.setLineWidth(2); love.graphics.rectangle("line", -32, -10, 64, 20, 10, 10)
        end)

    local bx, by, bw, bh = W / 2 - 130, py + 562, 260, 44
    drawGlassPill(bx, by, bw, bh, 22, C.blockie, 0.96, 3, C.ink)
    drawOutlinedText("Back to Menu", S.fonts.pill14, bx, by + 13, bw, "center", { 1, 1, 1 }, C.ink, 1)
end

local function drawStageIntro()
    local st = curStage()
    setColor(C.ink, 0.62); love.graphics.rectangle("fill", 0, 0, W, H)
    local px, py, pw, ph = W / 2 - 380, 126, 760, 466
    drawPanel(px, py, pw, ph, 28, { 0.99, 0.98, 0.95 }, 3, 12)
    drawPanel(px + 28, py + 26, pw - 56, 86, 18, st.accent, 2.5)
    drawTracked(st.isEndless and "SANDBOX MODE" or ("CHAPTER " .. st.id .. " OF 20"), S.fonts.tiny13, px, py + 38, pw, "center", st.isEndless and C.ink or C.newsYellow, 1.8)
    drawOutlinedText(st.name, S.fonts.title28, px + 36, py + 60, pw - 72, "center", st.isEndless and C.ink or { 1, 1, 1 }, st.isEndless and nil or C.ink, st.isEndless and 0 or 2)

    drawOutlinedText(st.sub, S.fonts.med20, px + 40, py + 130, pw - 80, "center", C.newsRed)
    love.graphics.setFont(S.fonts.body16); setColor(C.ink)
    love.graphics.printf(st.intro, px + 56, py + 170, pw - 112, "center")

    -- Clean editorial Media Literacy callout card
    if st.lesson then
        local lx, ly, lw, lh = px + 48, py + 238, pw - 96, 84
        drawGlassPill(lx, ly, lw, lh, 16, { 0.94, 0.91, 0.84 }, 0.96, 0, { C.ink[1], C.ink[2], C.ink[3], 0.22 })
        local tagCol = (st.id == 5 or st.id == 12 or st.id == 15 or st.id == 17 or st.id == 18) and C.newsRed or ((st.id == 16 or st.id == 20 or st.isEndless) and C.gold or C.teal)
        drawGlassPill(lx + 16, ly + 12, 134, 24, 12, tagCol, 0.96, 0)
        drawTracked(st.isEndless and "SANDBOX TIP" or "MEDIA LESSON", S.fonts.tiny13, lx + 16, ly + 16, 134, "center", (tagCol == C.gold) and C.ink or { 1, 1, 1 }, 0.8)
        love.graphics.setFont(S.fonts.pill14); setColor(C.ink, 0.92)
        love.graphics.printf(st.lesson, lx + 18, ly + 42, lw - 36, "left")
    end

    local gTxt = st.isEndless
        and string.format("NO TIMER   /   BEST: %d HYPE   /   BEST STREAK: %d", math.floor(S.settings.endlessHigh or 0), math.floor(S.settings.bestStreak or 0))
        or ((st.mode == "panic") and string.format("CALM PANIC: 100%% TO 0%%   /   %d SECONDS", st.timer) or string.format("TARGET: %d HYPE   /   %d SECONDS", st.goal, st.timer))
    drawGlassPill(px + 140, py + 344, pw - 280, 44, 22, C.newsYellow, 0.95, 3, C.ink)
    drawTracked(gTxt, S.fonts.pill14, px + 140, py + 357, pw - 280, "center", C.ink, 0.6)
    drawPulseContinue(py + 412, C.newsRed)
end

local function drawStageClearOverlay()
    setColor(C.ink, 0.60); love.graphics.rectangle("fill", 0, 0, W, H)
    local px, py, pw, ph = W / 2 - 330, 170, 660, 356
    drawPanel(px, py, pw, ph, 28, { 0.99, 0.98, 0.95 }, 3, 12)
    drawPanel(px + 28, py + 28, pw - 56, 74, 18, C.mint, 2.5)
    drawOutlinedText("CHAPTER " .. S.stageIdx .. " COMPLETE", S.fonts.display44, px, py + 37, pw, "center", { 1, 1, 1 }, C.ink, 2.5)
    local nxt = DATA.stages[S.stageIdx + 1]
    drawOutlinedText("Ratings skyrocketed live on Channel 4.", S.fonts.med20, px + 36, py + 136, pw - 72, "center", C.newsRed)
    local nxtLine = nxt and ("Up next: Chapter " .. nxt.id .. " — " .. nxt.name) or "Opening the 20-Chapter Hall of Fame Scrapbook."
    drawOutlinedText(nxtLine, S.fonts.body16, px + 40, py + 186, pw - 80, "center", C.ink)
    drawPulseContinue(py + 282, C.newsRed)
end

local function drawDemonetizedOverlay()
    setColor(C.ink, 0.66); love.graphics.rectangle("fill", 0, 0, W, H)
    local px, py, pw, ph = W / 2 - 330, 166, 660, 366
    drawPanel(px, py, pw, ph, 28, { 0.99, 0.98, 0.95 }, 3, 12)
    drawPanel(px + 28, py + 28, pw - 56, 78, 18, C.newsRed, 2.5)
    drawOutlinedText("CHANNEL DEMONETIZED", S.fonts.title28, px, py + 48, pw, "center", C.newsYellow, C.ink, 2)
    drawOutlinedText(S.isEndless and string.format("Best Endless Hype: %d. Keep the camera rolling!", math.floor(S.settings.endlessHigh or 0)) or ("Keep your framing sharp and retry Chapter " .. S.stageIdx .. "."), S.fonts.body16, px + 44, py + 142, pw - 88, "center", C.ink)
    drawGlassPill(px + 180, py + 214, 300, 56, 28, C.newsYellow, 0.98, 4, C.ink)
    drawOutlinedText(S.isEndless and "RETRY ENDLESS" or ("RETRY CHAPTER " .. S.stageIdx), S.fonts.med20, px + 180, py + 229, 300, "center", C.ink)
    drawPulseContinue(py + 306, C.newsRed)
end

local function drawPauseOverlay()
    setColor(C.ink, 0.58); love.graphics.rectangle("fill", 0, 0, W, H)
    local px, py, pw, ph = W / 2 - 220, 128, 440, 464
    drawPanel(px, py, pw, ph, 28, { 0.99, 0.98, 0.95 }, 3, 12)
    drawOutlinedText("BROADCAST PAUSED", S.fonts.title28, px, py + 30, pw, "center", C.newsRed)
    drawGlassPill(px + 60, py + 94,  pw - 120, 50, 25, C.mint, 0.96, 3);      drawOutlinedText("RESUME  (ESC)", S.fonts.pill14, px + 60, py + 110, pw - 120, "center", { 1, 1, 1 }, C.ink, 1)
    drawGlassPill(px + 60, py + 156, pw - 120, 50, 25, C.orange, 0.96, 3);    drawOutlinedText("CHAPTERS", S.fonts.pill14, px + 60, py + 172, pw - 120, "center", { 1, 1, 1 }, C.ink, 1)
    drawGlassPill(px + 60, py + 218, pw - 120, 50, 25, C.blockie, 0.96, 3);   drawOutlinedText("SETTINGS", S.fonts.pill14, px + 60, py + 234, pw - 120, "center", { 1, 1, 1 }, C.ink, 1)
    drawGlassPill(px + 60, py + 280, pw - 120, 50, 25, C.gold, 0.96, 3);      drawOutlinedText("RESTART  (R)", S.fonts.pill14, px + 60, py + 296, pw - 120, "center", C.ink)
    drawGlassPill(px + 60, py + 342, pw - 120, 50, 25, C.paperDark, 0.96, 3); drawOutlinedText("MAIN MENU", S.fonts.pill14, px + 60, py + 358, pw - 120, "center", C.ink)
    drawTracked(Audio.muted and "AUDIO MUTED (M)" or "PRESS M TO MUTE AUDIO", S.fonts.tiny13, px, py + 416, pw, "center", { 0.4, 0.38, 0.35 }, 0.8)
end

local function tagPalette(tag)
    if tag == "NEW" then return { 0.875, 0.961, 0.914 }, { 0.086, 0.396, 0.243 }
    elseif tag == "FIX" then return { 0.988, 0.890, 0.886 }, { 0.612, 0.106, 0.090 }
    else return { 0.882, 0.941, 0.988 }, { 0.098, 0.325, 0.518 } end
end

local function markVersionSeen()
    if S.settings.lastSeenVersion ~= LOCAL_VERSION then
        S.settings.lastSeenVersion = LOCAL_VERSION
        saveSettings()
    end
end

local function drawChangelogOverlay()
    setColor(C.ink, 0.60); love.graphics.rectangle("fill", 0, 0, W, H)
    local px, py, pw, ph = W / 2 - 360, 72, 720, 576
    drawPanel(px, py, pw, ph, 28, { 0.99, 0.98, 0.95 }, 3, 12)

    -- Header bar
    setColor(C.paper); love.graphics.rectangle("fill", px + 2, py + 2, pw - 4, 86, 26, 26)
    setColor(C.ink, 0.14); love.graphics.setLineWidth(1.5); love.graphics.line(px + 2, py + 88, px + pw - 2, py + 88)
    drawTracked("EDITORIAL AUDIT LOG", S.fonts.tiny13, px + 28, py + 22, pw - 110, "left", C.newsRed, 1.4)
    drawOutlinedText("Version History", S.fonts.title28, px + 28, py + 42, pw - 110, "left", C.ink)

    -- X close button
    local cx, cy, cr = px + pw - 42, py + 44, 19
    local xHov = (dist(S.mx, S.my, cx, cy) <= cr)
    setColor(xHov and C.newsRed or { 0.99, 0.98, 0.95 }); love.graphics.circle("fill", cx, cy, cr)
    setColor(C.ink); love.graphics.setLineWidth(2.4); love.graphics.circle("line", cx, cy, cr)
    setColor(xHov and { 1, 1, 1 } or C.ink); love.graphics.setLineWidth(2.6)
    love.graphics.line(cx - 6, cy - 6, cx + 6, cy + 6); love.graphics.line(cx + 6, cy - 6, cx - 6, cy + 6)

    -- Scrollable audit log viewport
    local vx, vy, vw, vh = px + 24, py + 104, pw - 56, ph - 126
    local totalH = 0
    local entryHeights = {}
    for idx, entry in ipairs(CHANGELOG) do
        local h = 44
        for _, it in ipairs(entry.items) do
            local _, lines = S.fonts.pill14:getWrap(it.text, vw - 116)
            h = h + math.max(24, #lines * 19 + 8)
        end
        entryHeights[idx] = h + 8
        totalH = totalH + entryHeights[idx] + 12
    end
    S.changelogMaxScroll = math.max(0, totalH - vh)
    S.changelogScroll = clamp(S.changelogScroll or 0, 0, S.changelogMaxScroll)

    local sx0, sy0, sw0, sh0 = love.graphics.getScissor()
    local vsc, ox, oy = getViewportTransform()
    love.graphics.intersectScissor(
        math.floor(ox + vx * vsc), math.floor(oy + vy * vsc),
        math.ceil(vw * vsc), math.ceil(vh * vsc)
    )

    local y = vy - S.changelogScroll
    for idx, entry in ipairs(CHANGELOG) do
        local eh = entryHeights[idx]
        drawPanel(vx, y, vw, eh, 16, entry.latest and { 1.0, 0.976, 0.875 } or C.paper, entry.latest and 2.5 or 1.8, 0)
        love.graphics.setFont(S.fonts.med20); setColor(C.ink)
        love.graphics.print(entry.ver, vx + 16, y + 10)
        if entry.latest then
            local bx = vx + 16 + S.fonts.med20:getWidth(entry.ver) + 12
            drawGlassPill(bx, y + 13, 66, 20, 10, C.newsRed, 0.98, 0)
            drawTracked("LATEST", S.fonts.tiny13, bx, y + 15, 66, "center", { 1, 1, 1 }, 0.7)
        end
        local iy = y + 42
        for _, it in ipairs(entry.items) do
            local bgC, fgC = tagPalette(it.tag)
            local tw = (it.tag == "POLISH") and 66 or 52
            drawGlassPill(vx + 16, iy, tw, 20, 6, bgC, 1, 0, C.ink)
            drawOutlinedText("[" .. it.tag .. "]", S.fonts.tiny13, vx + 16, iy + 2, tw, "center", fgC)
            love.graphics.setFont(S.fonts.pill14); setColor(C.ink)
            local _, lines = S.fonts.pill14:getWrap(it.text, vw - 116)
            love.graphics.printf(it.text, vx + 94, iy + 1, vw - 116, "left")
            iy = iy + math.max(24, #lines * 19 + 8)
        end
        y = y + eh + 12
    end

    if sx0 then love.graphics.setScissor(sx0, sy0, sw0, sh0) else love.graphics.setScissor() end

    -- Subtle scrollbar if scrollable
    if S.changelogMaxScroll > 0 then
        local trackX = px + pw - 20
        setColor(C.ink, 0.10); love.graphics.rectangle("fill", trackX, vy, 8, vh, 4, 4)
        local thumbH = math.max(40, vh * (vh / (vh + S.changelogMaxScroll)))
        local thumbY = vy + (vh - thumbH) * (S.changelogScroll / S.changelogMaxScroll)
        setColor(C.ink, 0.36); love.graphics.rectangle("fill", trackX, thumbY, 8, thumbH, 4, 4)
    end
end

local function drawWhatsNewOverlay()
    setColor(C.ink, 0.60); love.graphics.rectangle("fill", 0, 0, W, H)
    local px, py, pw, ph = W / 2 - 270, 210, 540, 286
    drawPanel(px, py, pw, ph, 26, { 0.99, 0.98, 0.95 }, 3, 12)
    setColor(C.paper); love.graphics.rectangle("fill", px + 2, py + 2, pw - 4, 82, 24, 24)
    setColor(C.ink, 0.14); love.graphics.setLineWidth(1.5); love.graphics.line(px + 2, py + 84, px + pw - 2, py + 84)
    drawTracked("UPDATED EDITION", S.fonts.tiny13, px + 26, py + 20, pw - 100, "left", C.newsRed, 1.4)
    drawOutlinedText("What's New in v" .. LOCAL_VERSION, S.fonts.title28, px + 26, py + 40, pw - 100, "left", C.ink)

    -- X button
    local cx, cy, cr = px + pw - 40, py + 42, 18
    local xHov = (dist(S.mx, S.my, cx, cy) <= cr)
    setColor(xHov and C.newsRed or { 0.99, 0.98, 0.95 }); love.graphics.circle("fill", cx, cy, cr)
    setColor(C.ink); love.graphics.setLineWidth(2.4); love.graphics.circle("line", cx, cy, cr)
    setColor(xHov and { 1, 1, 1 } or C.ink); love.graphics.setLineWidth(2.4)
    love.graphics.line(cx - 5.5, cy - 5.5, cx + 5.5, cy + 5.5); love.graphics.line(cx + 5.5, cy - 5.5, cx - 5.5, cy + 5.5)

    -- Highlight card
    drawPanel(px + 24, py + 104, pw - 48, 86, 16, { 1.0, 0.976, 0.875 }, 2, 0)
    local bgC, fgC = tagPalette("NEW")
    drawGlassPill(px + 42, py + 124, 52, 20, 6, bgC, 1, 0, C.ink)
    drawOutlinedText("[NEW]", S.fonts.tiny13, px + 42, py + 126, 52, "center", fgC)
    love.graphics.setFont(S.fonts.body16); setColor(C.ink)
    love.graphics.printf("In-game & web Version History audit log + one-time \"What's New\" popup on update.", px + 108, py + 120, pw - 150, "left")

    -- Action pills
    local hHov = (S.mx >= px + 114 and S.mx <= px + 344 and S.my >= py + 216 and S.my <= py + 260)
    drawGlassPill(px + 114, py + 216, 230, 44, 22, hHov and C.newsYellow or C.paper, 0.98, 2.5, C.ink)
    drawOutlinedText("View Version History", S.fonts.pill14, px + 114, py + 229, 230, "center", C.ink)

    local gHov = (S.mx >= px + 360 and S.mx <= px + pw - 24 and S.my >= py + 216 and S.my <= py + 260)
    drawGlassPill(px + 360, py + 216, pw - 384, 44, 22, gHov and { 0.14, 0.59, 0.36 } or C.mint, 0.98, 2.5, C.ink)
    drawOutlinedText("Got It", S.fonts.pill14, px + 360, py + 229, pw - 384, "center", { 1, 1, 1 }, C.ink, 1)
end

local function drawScrapbookOverlay(forExport)
    setColor({ 0.88, 0.84, 0.76 }); love.graphics.rectangle("fill", 0, 0, W, H)
    love.graphics.setLineWidth(10); setColor(C.wood); love.graphics.rectangle("line", 10, 10, W - 20, H - 20, 18, 18)
    love.graphics.setLineWidth(2.5); setColor(C.ink); love.graphics.rectangle("line", 10, 10, W - 20, H - 20, 18, 18)

    drawGlassPill(W / 2 - 440, 22, 880, 72, 22, C.newsYellow, 0.97, 5, C.ink)
    drawOutlinedText("HEADLINE HUSTLE — HALL OF FAME", S.fonts.title28, W / 2 - 440, 30, 880, "center", C.newsRed, C.ink, 1.5)
    local pRange = (S.scrapPage == 1) and "CHAPTERS 1 TO 8" or ((S.scrapPage == 2) and "CHAPTERS 9 TO 16" or "CHAPTERS 17 TO 20")
    local snapWord = (S.photosTaken == 1) and "1 TOTAL SNAP" or string.format("%d TOTAL SNAPS", S.photosTaken)
    drawTracked(string.format("%s   /   %s   /   BEST STREAK: %d", pRange, snapWord, math.floor(S.settings.bestStreak or 0)), S.fonts.tiny13, W / 2 - 420, 68, 840, "center", C.ink, 1.0)

    local cw, ch, gapX, gapY = 238, 198, 34, 20
    local x0 = (W - (4 * cw + 3 * gapX)) / 2
    local y0 = 112
    S.hoverPolaroid = nil
    local base = (S.scrapPage - 1) * 8 + 1
    for slot = 1, 8 do
        local chIdx = base + slot - 1
        if chIdx <= #DATA.stages then
            local col, row = (slot - 1) % 4, math.floor((slot - 1) / 4)
            local cx, cy = x0 + col * (cw + gapX) + cw / 2, y0 + row * (ch + gapY) + ch / 2
            if S.mx >= cx - cw / 2 and S.mx <= cx + cw / 2 and S.my >= cy - ch / 2 and S.my <= cy + ch / 2 then
                S.hoverPolaroid = { chIdx = chIdx, cx = cx, cy = cy }
            end
        end
    end

    local function drawSlot(chIdx, cx, cy, scale)
        local item = S.chapterPhotos[chIdx]
        love.graphics.push(); love.graphics.translate(cx, cy); love.graphics.scale(scale, scale)
        drawPanel(-cw / 2, -ch / 2, cw, ch, 12, { 0.99, 0.98, 0.96 }, 2.5, 6)
        local col = item and item.color or DATA.stages[chIdx].accent
        drawGlassPill(-cw / 2 + 10, -ch / 2 - 11, cw - 20, 24, 12, col, 0.98, 2, C.ink)
        drawOutlinedText("CH " .. chIdx .. "  " .. DATA.stages[chIdx].sub, S.fonts.tiny13, -cw / 2 + 10, -ch / 2 - 6, cw - 20, "center", { 1, 1, 1 }, C.ink, 1)
        if item and item.canvas then
            setColor({ 1, 1, 1 }); love.graphics.draw(item.canvas, -cw / 2 + 12, -ch / 2 + 20, 0, (cw - 24) / 240, 102 / 160)
        else
            setColor(C.paperDark); love.graphics.rectangle("fill", -cw / 2 + 12, -ch / 2 + 20, cw - 24, 102, 6, 6)
        end
        setColor(C.ink, 0.85); love.graphics.setLineWidth(2); love.graphics.rectangle("line", -cw / 2 + 12, -ch / 2 + 20, cw - 24, 102, 4, 4)
        love.graphics.setFont(S.fonts.tiny13); setColor(C.ink)
        love.graphics.printf(item and item.headline or "NO PHOTO CAPTURED", -cw / 2 + 10, -ch / 2 + 128, cw - 20, "center")
        love.graphics.pop()
    end

    for slot = 1, 8 do
        local chIdx = base + slot - 1
        if chIdx <= #DATA.stages and not (S.hoverPolaroid and S.hoverPolaroid.chIdx == chIdx) then
            local col, row = (slot - 1) % 4, math.floor((slot - 1) / 4)
            drawSlot(chIdx, x0 + col * (cw + gapX) + cw / 2, y0 + row * (ch + gapY) + ch / 2, 1.0)
        end
    end
    if S.hoverPolaroid and not forExport then drawSlot(S.hoverPolaroid.chIdx, S.hoverPolaroid.cx, S.hoverPolaroid.cy - 8, 1.22) end

    -- Editorial takeaway quote + subtle "Kindness vs. Chaos" Press Rating tally
    local tx, ty, tw, th = 113, 532, 1054, 84
    drawPanel(tx, ty, tw, th, 18, { 0.99, 0.98, 0.95 }, 2.5, 5)
    love.graphics.setFont(S.fonts.body16); setColor(C.ink)
    love.graphics.printf("Every lens is a megaphone—what you focus on becomes the culture. Choose truth, humor, and kindness over cheap outrage.", tx + 24, ty + 18, 690, "left")

    setColor(C.ink, 0.16); love.graphics.setLineWidth(1.5)
    love.graphics.line(tx + 734, ty + 12, tx + 734, ty + th - 12)

    local pr = computePressRating()
    drawTracked("PRESS RATING", S.fonts.tiny13, tx + 754, ty + 11, 276, "left", { 0.42, 0.39, 0.35 }, 0.9)
    drawOutlinedText(pr.label, S.fonts.pill14, tx + 754, ty + 28, 276, "left", pr.col, C.ink, 0.8)
    -- Two-tone Kindness vs. Chaos bar
    local bxBar, byBar, bwBar, bhBar = tx + 754, ty + 50, 276, 8
    setColor(C.newsRed, 0.78); love.graphics.rectangle("fill", bxBar, byBar, bwBar, bhBar, 4, 4)
    setColor(C.mint, 0.95); love.graphics.rectangle("fill", bxBar, byBar, bwBar * (pr.pct / 100), bhBar, 4, 4)
    setColor(C.ink, 0.35); love.graphics.setLineWidth(1); love.graphics.rectangle("line", bxBar, byBar, bwBar, bhBar, 4, 4)
    love.graphics.setFont(S.fonts.tiny13); setColor(C.ink, 0.78)
    love.graphics.printf(string.format("Kindness %d   /   Chaos %d   (%d%%)", pr.kind, pr.chaos, pr.pct), tx + 754, ty + 62, 276, "left")

    if not forExport then
        drawGlassPill(120, 632, 180, 48, 24, C.blockie, 0.96, 3); drawOutlinedText("PREV PAGE", S.fonts.pill14, 120, 648, 180, "center", { 1, 1, 1 }, C.ink, 1)
        drawGlassPill(318, 632, 180, 48, 24, C.blockie, 0.96, 3); drawOutlinedText("NEXT PAGE", S.fonts.pill14, 318, 648, 180, "center", { 1, 1, 1 }, C.ink, 1)
        drawGlassPill(516, 632, 248, 48, 24, C.newsYellow, 0.98, 3, C.ink); drawOutlinedText("Save Scrapbook PNG", S.fonts.pill14, 516, 648, 248, "center", C.ink)
        drawGlassPill(920, 632, 240, 48, 24, C.mint, 0.96, 3); drawOutlinedText("PLAY AGAIN  (R)", S.fonts.pill14, 920, 648, 240, "center", { 1, 1, 1 }, C.ink, 1)
    end
end

local function exportScrapbookPNG(skipOpen)
    local ok, canvas = pcall(love.graphics.newCanvas, W, H)
    if not ok or not canvas then return nil end
    love.graphics.push("all")
    love.graphics.setScissor()
    love.graphics.origin()
    love.graphics.setCanvas(canvas)
    drawScrapbookOverlay(true)
    love.graphics.pop()
    love.graphics.setCanvas()
    local fname = string.format("HeadlineHustle_Scrapbook_%d.png", os.time())
    local fd = canvas:newImageData():encode("png")
    local wrote = love.filesystem.write(fname, fd:getString())
    pcall(canvas.release, canvas)
    if wrote then
        Audio.play("actclear", 1.18, 0.45)
        S.toasts[#S.toasts + 1] = {
            id = "export_png", title = "Saved Scrapbook PNG!", desc = fname,
            col = C.mint, icon = "cam", age = 0, duration = 3.8,
        }
        if not skipOpen and love.system and love.system.openURL then
            pcall(love.system.openURL, "file://" .. love.filesystem.getSaveDirectory())
        end
        return fname
    end
    return nil
end

-- =============================================================================
-- 11. LÖVE CALLBACKS
-- =============================================================================
function love.load()
    love.math.setRandomSeed(os.time())
    love.graphics.setLineJoin("bevel")
    local bold   = { "C:\\Windows\\Fonts\\segoeuib.ttf", "C:\\Windows\\Fonts\\arialbd.ttf" }
    local semi   = { "C:\\Windows\\Fonts\\seguisb.ttf",  "C:\\Windows\\Fonts\\segoeuib.ttf", "C:\\Windows\\Fonts\\arial.ttf" }
    local reg    = { "C:\\Windows\\Fonts\\segoeui.ttf",  "C:\\Windows\\Fonts\\arial.ttf" }
    local disp   = { "C:\\Windows\\Fonts\\impact.ttf",   "C:\\Windows\\Fonts\\bahnschrift.ttf", "C:\\Windows\\Fonts\\segoeuib.ttf" }
    local num    = { "C:\\Windows\\Fonts\\bahnschrift.ttf", "C:\\Windows\\Fonts\\segoeuib.ttf" }

    -- Clean editorial typographic scale: 13, 14, 16, 20, 28, 44, 64
    S.fonts.display64 = loadSystemFont(disp, 64, 1.02)
    S.fonts.display44 = loadSystemFont(bold, 44, 1.06)
    S.fonts.title28   = loadSystemFont(bold, 28, 1.12)
    S.fonts.med20     = loadSystemFont(semi, 20, 1.24)
    S.fonts.body16    = loadSystemFont(reg,  16, 1.38)
    S.fonts.pill14    = loadSystemFont(semi, 14, 1.15)
    S.fonts.tiny13    = loadSystemFont(bold, 13, 1.15)
    S.fonts.num28     = loadSystemFont(num,  28, 1.0)
    S.fonts.num20     = loadSystemFont(num,  20, 1.0)

    -- Aliases so procedural world/speech-bubble calls keep working seamlessly
    S.fonts.title  = S.fonts.display64
    S.fonts.banner = S.fonts.display44
    S.fonts.large  = S.fonts.title28
    S.fonts.med    = S.fonts.med20
    S.fonts.small  = S.fonts.pill14
    S.fonts.tiny   = S.fonts.tiny13

    loadSettings()
    if S.settings.fullscreen then
        setFullscreenMode(true, true)
    end
    loadAchievements()
    Audio.init(); initBackdropDecor(); loadStage(1, true, false)
    S.state = (S.settings.lastSeenVersion ~= LOCAL_VERSION) and "whatsnew" or "title"
    syncCursor()
    startBackgroundUpdateCheck()
end

function love.resize()
    syncVirtualMouse()
end

function love.quit()
    love.mouse.setVisible(true)
end

function love.draw()
    local scale, offX, offY, winW, winH = getViewportTransform()
    love.graphics.clear(0.085, 0.080, 0.072, 1)
    love.graphics.push()
    love.graphics.translate(offX, offY)
    love.graphics.scale(scale, scale)
    love.graphics.setScissor(math.floor(offX), math.floor(offY), math.ceil(W * scale), math.ceil(H * scale))

    love.graphics.push(); love.graphics.translate(S.shakeX, S.shakeY)
    drawPlazaEnvironment(true); drawCrowdEntities()
    local weather = curWeather()
    if weather == "rain" then
        setColor({ 0.76, 0.88, 0.98 }, 0.42)
        love.graphics.setLineWidth(1.8)
        for _, rd in ipairs(S.rainDrops) do
            love.graphics.line(rd.x, rd.y, rd.x - rd.len * 0.24, rd.y + rd.len)
        end
    elseif weather == "night" then
        for _, ff in ipairs(S.fireflies) do
            local gl = 0.45 + 0.55 * math.sin(S.t * 3.8 + ff.ph)
            setColor({ 1, 0.90, 0.36 }, 0.24 * gl); love.graphics.circle("fill", ff.x, ff.y, ff.r * 3.4)
            setColor({ 1, 0.97, 0.66 }, 0.88 * gl); love.graphics.circle("fill", ff.x, ff.y, ff.r)
        end
    end
    local st = curStage()
    if st.isFestival or st.isFinale or S.crisisCalmed then
        for _, cf in ipairs(S.confetti) do
            love.graphics.push(); love.graphics.translate(cf.x, cf.y); love.graphics.rotate(cf.rot)
            setColor(cf.col); love.graphics.rectangle("fill", -cf.w / 2, -cf.h / 2, cf.w, cf.h, 2, 2); love.graphics.pop()
        end
    end
    for _, pt in ipairs(S.particles) do
        local a = clamp(pt.life / pt.maxLife, 0, 1)
        setColor(pt.col, a); love.graphics.circle("fill", pt.x, pt.y, pt.r)
        love.graphics.setLineWidth(2); setColor(C.ink, a * 0.8); love.graphics.circle("line", pt.x, pt.y, pt.r)
    end
    love.graphics.pop()
    love.graphics.setLineWidth(6); setColor(C.ink); love.graphics.rectangle("line", 0, 0, W, H)

    if S.state == "title" then drawTitleScreen()
    elseif S.state == "whatsnew" then drawTitleScreen(); drawWhatsNewOverlay()
    elseif S.state == "changelog" then drawTitleScreen(); drawChangelogOverlay()
    elseif S.state == "chapters" then drawChaptersOverlay()
    elseif S.state == "badges" then drawBadgesOverlay()
    elseif S.state == "settings" then drawSettingsOverlay()
    elseif S.state == "help" then drawHelpOverlay()
    elseif S.state == "stageintro" then drawHUD(); drawStageIntro()
    elseif S.state == "playing" then drawHUD(); drawSnapTip(); drawViewfinder(); drawFloaters()
    elseif S.state == "breaking" then drawHUD(); drawBreakingNewsBanner(); drawFloaters()
    elseif S.state == "stageclear" then drawHUD(); drawStageClearOverlay()
    elseif S.state == "demonetized" then drawHUD(); drawDemonetizedOverlay()
    elseif S.state == "paused" then drawHUD(); drawPauseOverlay()
    elseif S.state == "scrapbook" then drawScrapbookOverlay()
    end

    if #S.toasts > 0 then drawToasts() end

    if S.flash > 0 then
        local maxA = S.settings.screenShake and 0.88 or 0.30
        setColor({ 1, 1, 1 }, S.flash * maxA)
        love.graphics.rectangle("fill", 0, 0, W, H)
    end

    love.graphics.setScissor()
    love.graphics.pop()
end

local function advanceFlow()
    if S.state == "title" then startNewRun()
    elseif S.state == "stageintro" then Audio.play("click", 1.12); S.idleTime = 0; S.tipActive = false; S.state = "playing"
    elseif S.state == "breaking" then
        -- Lock skip until the News Reporter finishes speaking their last "mum" syllable!
        if S.breaking and S.breaking.speaking then return end
        S.breaking = nil
        local st = curStage()
        if st.isEndless then
            S.idleTime = 0; S.tipActive = false
            S.state = "playing"; Audio.play("click", 1.12)
        else
            local cleared = (st.mode == "panic") and (S.panic <= 0) or (S.hype >= st.goal)
            if cleared then
                if S.chStats.bombs == 0 and S.chStats.boring == 0 then
                    unlockAchievement("untouchable_lens")
                end
                if S.stageIdx < #DATA.stages then
                    if S.stageIdx + 1 > S.settings.highestUnlocked then
                        S.settings.highestUnlocked = S.stageIdx + 1
                        saveSettings()
                    end
                    S.state = "stageclear"; Audio.play("actclear")
                else
                    if computePressRating().pct >= 70 then
                        unlockAchievement("kindness_ambassador")
                    end
                    S.state = "scrapbook"; S.scrapPage = 1; Audio.setTrack("peace"); Audio.play("actclear", 1.12)
                end
            else
                S.idleTime = 0; S.tipActive = false
                S.state = "playing"; Audio.play("click", 1.12)
            end
        end
    elseif S.state == "stageclear" then Audio.play("click", 1.15); loadStage(S.stageIdx + 1, false, true)
    elseif S.state == "demonetized" then
        Audio.play("click", 1.1)
        if S.isEndless then loadEndlessSandbox(false) else loadStage(S.stageIdx, false, true) end
    end
    syncCursor()
end

local function updateVolumeFromX(x)
    S.settings.volume = clamp((x - VOL_SLIDER.x) / VOL_SLIDER.w, 0, 1)
    if S.settings.volume > 0.01 and S.settings.muted then S.settings.muted = false end
    saveSettings()
end

function love.mousemoved(x, y)
    x, y = screenToVirtual(x, y)
    S.mx, S.my = x, y
    if S.state == "settings" and S.draggingVol then
        updateVolumeFromX(x)
    end
end

function love.mousereleased(x, y, btn)
    x, y = screenToVirtual(x, y)
    S.mx, S.my = x, y
    if btn == 1 then S.draggingVol = false end
end

function love.wheelmoved(_, wy)
    if S.state == "changelog" then
        S.changelogScroll = clamp((S.changelogScroll or 0) - wy * 44, 0, S.changelogMaxScroll or 0)
    end
end

function love.mousepressed(x, y, btn)
    if btn ~= 1 then return end
    x, y = screenToVirtual(x, y)
    S.mx, S.my = x, y
    if S.state == "whatsnew" then
        local px, py, pw, ph = W / 2 - 270, 210, 540, 286
        local cx, cy, cr = px + pw - 40, py + 42, 18
        if x >= px + 114 and x <= px + 344 and y >= py + 216 and y <= py + 260 then
            markVersionSeen(); S.changelogScroll = 0; S.changelogFrom = "title"; S.state = "changelog"; Audio.play("click", 1.08); return
        end
        if (x >= px + 360 and x <= px + pw - 24 and y >= py + 216 and y <= py + 260) or dist(x, y, cx, cy) <= cr or x < px or x > px + pw or y < py or y > py + ph then
            markVersionSeen(); S.state = "title"; Audio.play("click", 1.0); return
        end
        return
    elseif S.state == "changelog" then
        local px, py, pw, ph = W / 2 - 360, 72, 720, 576
        local cx, cy, cr = px + pw - 42, py + 44, 19
        if dist(x, y, cx, cy) <= cr or x < px or x > px + pw or y < py or y > py + ph then
            S.state = S.changelogFrom or "title"; Audio.play("click", 0.95); return
        end
        return
    elseif S.state == "title" then
        if S.updateRect then
            local ur = S.updateRect
            if x >= ur.x and x <= ur.x + ur.w and y >= ur.y and y <= ur.y + ur.h then
                if S.updateState == "ready" then
                    Audio.play("click", 1.12)
                    love.event.quit("restart")
                else
                    Audio.play("click", 1.06)
                    S.changelogScroll = 0
                    S.changelogFrom = "title"
                    S.state = "changelog"
                end
                return
            end
        end
        if S.badgesRect then
            local br = S.badgesRect
            if x >= br.x and x <= br.x + br.w and y >= br.y and y <= br.y + br.h then
                Audio.play("click", 1.08); S.badgesFrom = "title"; S.state = "badges"; return
            end
        end
        for i, it in ipairs(getMenuRects()) do
            if x >= it.x and x <= it.x + it.w and y >= it.y and y <= it.y + it.h then
                S.menuIdx = i
                Audio.play("click", 1.08)
                if it.id == "play" then startNewRun()
                elseif it.id == "chapters" then S.chaptersFrom = "title"; S.state = "chapters"
                elseif it.id == "settings" then S.settingsFrom = "title"; S.state = "settings"
                elseif it.id == "help" then S.state = "help" end
                return
            end
        end
        if S.settings.highestUnlocked > 1 and x >= W / 2 - 150 and x <= W / 2 + 150 and y >= 558 and y <= 596 then
            Audio.play("click", 1.12)
            loadStage(S.settings.highestUnlocked, true, true)
        end
    elseif S.state == "chapters" then
        local px, py, pw = W / 2 - 510, 42, 1020
        local cw, ch, gx, gy = 186, 84, 12, 14
        local x0 = px + (pw - (5 * cw + 4 * gx)) / 2
        local y0 = py + 92
        for i = 1, #DATA.stages do
            local col, row = (i - 1) % 5, math.floor((i - 1) / 5)
            local rx, ry = x0 + col * (cw + gx), y0 + row * (ch + gy)
            if x >= rx and x <= rx + cw and y >= ry and y <= ry + ch then
                if i <= (S.settings.highestUnlocked or 1) then
                    Audio.play("click", 1.12); loadStage(i, true, true)
                else
                    Audio.play("oof", 0.9, 0.3)
                end
                return
            end
        end
        local ex, ey, ew, eh = px + 60, py + 496, pw - 120, 62
        if x >= ex and x <= ex + ew and y >= ey and y <= ey + eh then
            Audio.play("click", 1.18); loadEndlessSandbox(true); return
        end
        local bx, by, bw, bh = W / 2 - 130, py + 572, 260, 44
        if x >= bx and x <= bx + bw and y >= by and y <= by + bh then
            Audio.play("click", 1.0); S.state = S.chaptersFrom or "title"; return
        end
    elseif S.state == "badges" then
        local py, ph = 74, 572
        local bx, by, bw, bh = W / 2 - 130, py + ph - 66, 260, 44
        if x >= bx and x <= bx + bw and y >= by and y <= by + bh then
            Audio.play("click", 1.0); S.state = S.badgesFrom or "title"; return
        end
    elseif S.state == "settings" then
        local c, sl = SETTINGS_CARD, VOL_SLIDER
        if x >= sl.x - 14 and x <= sl.x + sl.w + 14 and y >= sl.y - 16 and y <= sl.y + sl.h + 16 then
            S.draggingVol = true
            updateVolumeFromX(x)
            return
        end
        for _, r in ipairs(getSettingsRows()) do
            local tx, ty, tw, th = c.x + c.w - 148, r.y + 4, 100, 38
            if x >= tx and x <= tx + tw and y >= ty and y <= ty + th then
                if r.id == "fullscreen" then
                    toggleFullscreen()
                else
                    S.settings[r.id] = not S.settings[r.id]
                    saveSettings()
                    Audio.play("click", S.settings[r.id] and 1.12 or 0.92)
                end
                return
            end
        end
        local bx, by, bw, bh = W / 2 - 130, c.y + c.h - 72, 260, 48
        if x >= bx and x <= bx + bw and y >= by and y <= by + bh then
            Audio.play("click", 1.0)
            S.state = S.settingsFrom or "title"
        end
    elseif S.state == "help" then
        local py = 50
        local bx, by, bw, bh = W / 2 - 130, py + 562, 260, 44
        if x >= bx and x <= bx + bw and y >= by and y <= by + bh then
            Audio.play("click", 1.0)
            S.state = "title"
        end
    elseif S.state == "playing" then
        if y <= 74 then
            if x >= 1090 and x <= 1182 then S.settings.muted = not S.settings.muted; saveSettings(); return end
            if x >= 1196 and x <= 1264 then S.state = "paused"; Audio.play("click", 0.9); return end
            return
        end
        takePhoto()
    elseif S.state == "scrapbook" then
        if y >= 630 and y <= 682 then
            if x >= 120 and x <= 300 then S.scrapPage = ((S.scrapPage - 2) % 3) + 1; Audio.play("click", 1.0)
            elseif x >= 318 and x <= 498 then S.scrapPage = (S.scrapPage % 3) + 1; Audio.play("click", 1.08)
            elseif x >= 516 and x <= 764 then exportScrapbookPNG()
            elseif x >= 920 and x <= 1160 then startNewRun() end
        end
    elseif S.state == "paused" then
        local px, py, pw = W / 2 - 220, 128, 440
        if x >= px + 60 and x <= px + pw - 60 then
            if y >= py + 94 and y <= py + 144 then S.state = "playing"; Audio.play("click", 1.05)
            elseif y >= py + 156 and y <= py + 206 then S.chaptersFrom = "paused"; S.state = "chapters"; Audio.play("click", 1.05)
            elseif y >= py + 218 and y <= py + 268 then S.settingsFrom = "paused"; S.state = "settings"; Audio.play("click", 1.0)
            elseif y >= py + 280 and y <= py + 330 then
                if S.isEndless then loadEndlessSandbox(false) else startNewRun() end
            elseif y >= py + 342 and y <= py + 392 then S.state = "title"; Audio.play("click", 0.9) end
        end
    else
        advanceFlow()
    end
    syncCursor()
end

function love.keypressed(key)
    local altHeld = love.keyboard and (love.keyboard.isDown("lalt") or love.keyboard.isDown("ralt"))
    if key == "f11" or ((key == "return" or key == "kpenter") and altHeld) then
        toggleFullscreen()
        return
    end
    if key == "m" then
        S.settings.muted = not S.settings.muted
        saveSettings()
        return
    end
    if S.state == "whatsnew" then
        if key == "escape" or key == "space" or key == "return" or key == "kpenter" then
            markVersionSeen(); S.state = "title"; Audio.play("click", 1.0)
        end
        return
    elseif S.state == "changelog" then
        if key == "escape" then S.state = S.changelogFrom or "title"; Audio.play("click", 0.95)
        elseif key == "down" then S.changelogScroll = clamp((S.changelogScroll or 0) + 44, 0, S.changelogMaxScroll or 0)
        elseif key == "up" then S.changelogScroll = clamp((S.changelogScroll or 0) - 44, 0, S.changelogMaxScroll or 0) end
        return
    elseif S.state == "title" then
        if key == "up" or key == "w" then
            S.menuIdx = ((S.menuIdx - 2) % 4) + 1; Audio.play("click", 1.0)
        elseif key == "down" or key == "s" then
            S.menuIdx = (S.menuIdx % 4) + 1; Audio.play("click", 1.05)
        elseif key == "return" or key == "kpenter" or key == "space" then
            Audio.play("click", 1.1)
            if S.menuIdx == 1 then startNewRun()
            elseif S.menuIdx == 2 then S.chaptersFrom = "title"; S.state = "chapters"
            elseif S.menuIdx == 3 then S.settingsFrom = "title"; S.state = "settings"
            else S.state = "help" end
        end
        return
    elseif S.state == "chapters" then
        if key == "escape" then S.state = S.chaptersFrom or "title"; Audio.play("click", 0.95) end
        return
    elseif S.state == "badges" then
        if key == "escape" or key == "return" or key == "space" then S.state = S.badgesFrom or "title"; Audio.play("click", 0.95) end
        return
    elseif S.state == "settings" then
        if key == "escape" then S.state = S.settingsFrom or "title"; Audio.play("click", 0.95) end
        return
    elseif S.state == "help" then
        if key == "escape" or key == "return" or key == "space" then S.state = "title"; Audio.play("click", 0.95) end
        return
    end
    if key == "r" then
        if S.isEndless then loadEndlessSandbox(false) else startNewRun() end
        return
    end
    if S.state == "playing" then
        if key == "escape" then S.state = "paused"; Audio.play("click", 0.9)
        elseif key == "space" or key == "return" or key == "kpenter" then takePhoto() end
    elseif S.state == "scrapbook" then
        if key == "left" then S.scrapPage = ((S.scrapPage - 2) % 3) + 1
        elseif key == "right" then S.scrapPage = (S.scrapPage % 3) + 1
        elseif key == "space" or key == "return" then startNewRun() end
    elseif S.state == "paused" then
        if key == "escape" then S.state = "playing"; Audio.play("click", 1.05) end
    else
        if key == "space" or key == "return" or key == "kpenter" then advanceFlow() end
    end
    syncCursor()
end
