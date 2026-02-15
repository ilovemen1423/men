math.randomseed(os.time() + tonumber(tostring({}):sub(8), 16))

local function clamp(value, minValue, maxValue)
    if value < minValue then
        return minValue
    end
    if value > maxValue then
        return maxValue
    end
    return value
end

local function lerp(a, b, t)
    return a + (b - a) * t
end

local function round(value, precision)
    local m = 10 ^ (precision or 0)
    return math.floor(value * m + 0.5) / m
end

local NameForge = {}
NameForge.__index = NameForge

function NameForge.new()
    local self = setmetatable({}, NameForge)
    self.prefixes = { "Ar", "Bel", "Cor", "Dra", "El", "Fen", "Gal", "Hal", "Ith", "Jar", "Kel", "Lor", "Mor", "Nyr", "Or", "Pra", "Quo", "Ryn", "Syl", "Tor", "Ul", "Vor", "Wyn", "Xal", "Yor", "Zin" }
    self.middles = { "a", "e", "i", "o", "u", "ae", "ia", "oa", "ui", "yr", "el", "or", "an", "en" }
    self.suffixes = { "dor", "vane", "crest", "mere", "thorn", "fall", "spire", "ward", "rune", "shade", "flux", "drift", "bound", "light", "gale" }
    return self
end

function NameForge:generate()
    local prefix = self.prefixes[math.random(#self.prefixes)]
    local middle = self.middles[math.random(#self.middles)]
    local suffix = self.suffixes[math.random(#self.suffixes)]
    if math.random() < 0.2 then
        middle = middle .. self.middles[math.random(#self.middles)]
    end
    return prefix .. middle .. suffix
end

local StatBlock = {}
StatBlock.__index = StatBlock

function StatBlock.new()
    local self = setmetatable({}, StatBlock)
    self.power = math.random(8, 18)
    self.speed = math.random(8, 18)
    self.focus = math.random(8, 18)
    self.resilience = math.random(8, 18)
    self.luck = math.random(8, 18)
    return self
end

function StatBlock:score()
    local weighted = self.power * 1.3 + self.speed * 1.1 + self.focus * 1.25 + self.resilience * 1.2 + self.luck * 0.9
    return round(weighted, 2)
end

function StatBlock:improve(points)
    local order = { "power", "speed", "focus", "resilience", "luck" }
    for _ = 1, points do
        local key = order[math.random(#order)]
        self[key] = clamp(self[key] + 1, 1, 40)
    end
end

local AbilityPool = {}
AbilityPool.__index = AbilityPool

function AbilityPool.new()
    local self = setmetatable({}, AbilityPool)
    self.catalog = {
        { id = "PHASE_SLICE", tier = 1, impact = 12, cooldown = 3, scaling = "power" },
        { id = "AETHER_STEP", tier = 1, impact = 8, cooldown = 2, scaling = "speed" },
        { id = "SINGULAR_PULSE", tier = 2, impact = 18, cooldown = 5, scaling = "focus" },
        { id = "BARRIER_WEAVE", tier = 2, impact = 0, cooldown = 6, scaling = "resilience" },
        { id = "GRAVITY_LOCK", tier = 3, impact = 22, cooldown = 7, scaling = "focus" },
        { id = "NOVA_THREAD", tier = 3, impact = 26, cooldown = 8, scaling = "power" },
        { id = "LUCKBREAK", tier = 4, impact = 30, cooldown = 10, scaling = "luck" },
        { id = "ECHO_SURGE", tier = 4, impact = 28, cooldown = 9, scaling = "speed" }
    }
    return self
end

function AbilityPool:rollSet(level)
    local picks = {}
    local target = clamp(math.floor(level / 4) + 2, 2, 6)
    while #picks < target do
        local candidate = self.catalog[math.random(#self.catalog)]
        if candidate.tier <= math.floor((level + 3) / 3) then
            local exists = false
            for _, ability in ipairs(picks) do
                if ability.id == candidate.id then
                    exists = true
                    break
                end
            end
            if not exists then
                table.insert(picks, {
                    id = candidate.id,
                    tier = candidate.tier,
                    impact = candidate.impact,
                    cooldown = candidate.cooldown,
                    scaling = candidate.scaling,
                    charge = 0
                })
            end
        end
    end
    return picks
end

local Unit = {}
Unit.__index = Unit

function Unit.new(name, level, stats, abilities)
    local self = setmetatable({}, Unit)
    self.name = name
    self.level = level
    self.stats = stats
    self.abilities = abilities
    self.integrity = 100 + level * 8 + stats.resilience * 2
    self.energy = 60 + level * 4 + stats.focus * 2
    self.maxIntegrity = self.integrity
    self.maxEnergy = self.energy
    self.timeline = {}
    self.metrics = { totalDamage = 0, turns = 0, criticals = 0, blocks = 0 }
    return self
end

function Unit:isActive()
    return self.integrity > 0
end

function Unit:recover()
    self.integrity = clamp(self.integrity + math.random(2, 6) + self.stats.resilience * 0.2, 0, self.maxIntegrity)
    self.energy = clamp(self.energy + math.random(4, 10) + self.stats.focus * 0.3, 0, self.maxEnergy)
end

function Unit:cooldownsTick()
    for _, ability in ipairs(self.abilities) do
        if ability.charge > 0 then
            ability.charge = ability.charge - 1
        end
    end
end

function Unit:chooseAbility()
    local ready = {}
    for _, ability in ipairs(self.abilities) do
        if ability.charge <= 0 then
            table.insert(ready, ability)
        end
    end
    if #ready == 0 then
        return nil
    end
    table.sort(ready, function(a, b)
        local va = a.impact + self.stats[a.scaling] * 0.6 - a.cooldown * 0.5
        local vb = b.impact + self.stats[b.scaling] * 0.6 - b.cooldown * 0.5
        return va > vb
    end)
    if math.random() < 0.3 and #ready > 1 then
        return ready[math.random(2, #ready)]
    end
    return ready[1]
end

function Unit:applyDamage(amount)
    local mitigation = self.stats.resilience * 0.25 + math.random(0, 4)
    local reduced = clamp(amount - mitigation, 0, 9999)
    if math.random() < self.stats.luck * 0.01 then
        reduced = reduced * 0.5
        self.metrics.blocks = self.metrics.blocks + 1
    end
    self.integrity = clamp(self.integrity - reduced, 0, self.maxIntegrity)
    return round(reduced, 2)
end

function Unit:performTurn(target, turnIndex)
    self.metrics.turns = self.metrics.turns + 1
    self:cooldownsTick()
    local ability = self:chooseAbility()
    if not ability then
        self:recover()
        local event = string.format("T%02d | %s stabilizes and restores resources.", turnIndex, self.name)
        table.insert(self.timeline, event)
        return event
    end

    local base = ability.impact + self.stats[ability.scaling] * (0.9 + self.level * 0.02)
    local variance = lerp(-0.12, 0.18, math.random())
    local damage = base * (1 + variance)
    local isCritical = math.random() < (0.06 + self.stats.luck * 0.004)
    if isCritical then
        damage = damage * (1.45 + self.stats.focus * 0.005)
        self.metrics.criticals = self.metrics.criticals + 1
    end

    local dealt = target:applyDamage(damage)
    self.metrics.totalDamage = self.metrics.totalDamage + dealt
    self.energy = clamp(self.energy - (6 + ability.tier * 2), 0, self.maxEnergy)
    ability.charge = ability.cooldown

    local flavor = isCritical and "critical cascade" or "precision strike"
    local event = string.format("T%02d | %s uses %s (%s) for %.2f impact on %s.", turnIndex, self.name, ability.id, flavor, dealt, target.name)
    table.insert(self.timeline, event)
    return event
end

local function generateUnit(level)
    local forge = NameForge.new()
    local stats = StatBlock.new()
    stats:improve(math.floor(level * 1.7))
    local pool = AbilityPool.new()
    local abilities = pool:rollSet(level)
    local name = forge:generate()
    return Unit.new(name, level, stats, abilities)
end

local function duel(levelA, levelB, rounds)
    local left = generateUnit(levelA)
    local right = generateUnit(levelB)
    local log = {}

    for turn = 1, rounds do
        if not left:isActive() or not right:isActive() then
            break
        end

        local first, second = left, right
        local speedRollA = left.stats.speed + math.random(0, 6)
        local speedRollB = right.stats.speed + math.random(0, 6)
        if speedRollB > speedRollA then
            first, second = right, left
        end

        table.insert(log, first:performTurn(second, turn))
        if second:isActive() then
            table.insert(log, second:performTurn(first, turn))
        end

        if turn % 4 == 0 then
            left:recover()
            right:recover()
            table.insert(log, string.format("T%02d | Ambient cycle restores both participants.", turn))
        end
    end

    local winner
    if left.integrity == right.integrity then
        winner = (left.metrics.totalDamage >= right.metrics.totalDamage) and left or right
    else
        winner = (left.integrity > right.integrity) and left or right
    end

    return {
        left = left,
        right = right,
        winner = winner,
        log = log
    }
end

local function report(result)
    local function summarize(unit)
        return string.format(
            "%s | LV %d | Integrity %.2f/%.2f | Energy %.2f/%.2f | Damage %.2f | Turns %d | Crit %d | Blocks %d | Score %.2f",
            unit.name,
            unit.level,
            unit.integrity,
            unit.maxIntegrity,
            unit.energy,
            unit.maxEnergy,
            unit.metrics.totalDamage,
            unit.metrics.turns,
            unit.metrics.criticals,
            unit.metrics.blocks,
            unit.stats:score()
        )
    end

    print("=== Simulation Feed ===")
    for _, line in ipairs(result.log) do
        print(line)
    end
    print("=== Final Snapshot ===")
    print(summarize(result.left))
    print(summarize(result.right))
    print(string.format("Winner: %s", result.winner.name))
end

local seedLevelA = math.random(6, 20)
local seedLevelB = math.random(6, 20)
local totalRounds = math.random(10, 18)
local result = duel(seedLevelA, seedLevelB, totalRounds)
report(result)
