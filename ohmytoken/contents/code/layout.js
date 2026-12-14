.pragma library

// ── Section layout registry ──
// Each tab is a list of sections (default order). The user's layout config
// (plasmoid.configuration.sectionLayout, JSON) stores per tab an ordered list
// of {id, visible}. Unknown ids are dropped, sections missing from the config
// (e.g. added in a newer version) are appended at the end in default order.

var TABS = [
    { id: "summary",     label: "Summary" },
    { id: "claude",      label: "Claude" },
    { id: "antigravity", label: "Antigravity" },
    { id: "pi",          label: "Pi" },
    { id: "opencode",    label: "OpenCode" },
    { id: "gemini",      label: "Gemini API" }
]

var SECTIONS = {
    summary: [
        { id: "header",    label: "Header" },
        { id: "limits",    label: "Claude session / weekly limits" },
        { id: "stats",     label: "Token stats" },
        { id: "tacho",     label: "Tachometer" },
        { id: "providers", label: "Per-provider breakdown" },
        { id: "history",   label: "Token history charts" },
        { id: "daily",     label: "Daily history" },
        { id: "footer",    label: "Footer" }
    ],
    claude: [
        { id: "header",    label: "Header" },
        { id: "prompts",   label: "Prompt stats" },
        { id: "usage",     label: "Usage / session limits" },
        { id: "dashboard", label: "Dashboard (rings + tachometer)" },
        { id: "history",   label: "Token history charts" },
        { id: "active",    label: "Active sessions" },
        { id: "daily",     label: "Daily history" },
        { id: "models",    label: "Models" },
        { id: "recent",    label: "Recent sessions" },
        { id: "cost",      label: "Estimated cost" },
        { id: "footer",    label: "Footer" }
    ],
    antigravity: [
        { id: "header",    label: "Header" },
        { id: "stats",     label: "Token stats" },
        { id: "credits",   label: "Available credits" },
        { id: "dashboard", label: "Dashboard (rings + tachometer)" },
        { id: "history",   label: "Token history charts" },
        { id: "daily",     label: "Daily history" },
        { id: "quotas",    label: "Model quotas" },
        { id: "recent",    label: "Recent sessions" },
        { id: "footer",    label: "Footer" }
    ],
    pi: [
        { id: "header",    label: "Header" },
        { id: "dashboard", label: "Dashboard (rings + tachometer)" },
        { id: "stats",     label: "Costs + prompts" },
        { id: "history",   label: "Token history charts" },
        { id: "daily",     label: "Daily history" },
        { id: "models",    label: "Models" },
        { id: "recent",    label: "Recent sessions" },
        { id: "footer",    label: "Footer" }
    ],
    opencode: [
        { id: "header",    label: "Header" },
        { id: "stats",     label: "Token stats" },
        { id: "dashboard", label: "Tachometer" },
        { id: "history",   label: "Token history charts" },
        { id: "daily",     label: "Daily history" },
        { id: "models",    label: "Models" },
        { id: "recent",    label: "Recent sessions" },
        { id: "footer",    label: "Footer" }
    ],
    gemini: [
        { id: "header",    label: "Header + status" },
        { id: "rings",     label: "Quota rings" },
        { id: "stats",     label: "Stats cards" },
        { id: "models",    label: "Available models" },
        { id: "footer",    label: "Footer" }
    ]
}

function parseConfig(str) {
    try {
        var o = JSON.parse(str || "{}")
        return (o && typeof o === "object") ? o : {}
    } catch (e) {
        return {}
    }
}

// Ordered list [{id, label, visible}] for a tab, merging config with defaults.
function sectionList(cfg, tab) {
    var defs = SECTIONS[tab] || []
    var byId = {}
    for (var i = 0; i < defs.length; i++) byId[defs[i].id] = defs[i]
    var saved = (cfg && cfg[tab]) || []
    var out = [], seen = {}
    for (var j = 0; j < saved.length; j++) {
        var s = saved[j]
        if (!s || !byId[s.id] || seen[s.id]) continue
        seen[s.id] = true
        out.push({ id: s.id, label: byId[s.id].label, visible: s.visible !== false })
    }
    // Sections missing from the config go to the end, in default order
    for (var k = 0; k < defs.length; k++) {
        if (seen[defs[k].id]) continue
        out.push({ id: defs[k].id, label: defs[k].label, visible: true })
    }
    return out
}

// Compact lookup for a tab: { order: {id: position}, hidden: {id: true} }
function resolve(cfgStr, tab) {
    var list = sectionList(parseConfig(cfgStr), tab)
    var r = { order: {}, hidden: {} }
    for (var i = 0; i < list.length; i++) {
        r.order[list[i].id] = i
        if (!list[i].visible) r.hidden[list[i].id] = true
    }
    return r
}

// GridLayout row for a section; `sub` orders alternative/fallback items that
// belong to the same section (they keep their relative order).
function row(lay, id, sub) {
    var pos = lay.order[id]
    if (pos === undefined) pos = 900
    return pos * 10 + (sub || 0)
}

function shown(lay, id) {
    return !lay.hidden[id]
}
