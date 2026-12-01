var categories = [
    {label: "All categories", tags: []},
    {label: "Accessories", tags: ["Utility"]},
    {label: "Development", tags: ["Development"]},
    {label: "Education", tags: ["Education", "Science"]},
    {label: "Games", tags: ["Game"]},
    {label: "Graphics", tags: ["Graphics"]},
    {label: "Internet", tags: ["Network"]},
    {label: "Multimedia", tags: ["AudioVideo", "Audio", "Video"]},
    {label: "Office", tags: ["Office"]},
    {label: "System", tags: ["Settings", "System"]}
];

function matchesCategory(entry, category) {
    return !category.tags.length || category.tags.some(function(tag) {
        return entry.categories.indexOf(tag) !== -1;
    });
}

function orderById(catalog, ids) {
    return ids.map(function(id) {
        return catalog.find(function(entry) { return entry.id === id; });
    }).filter(Boolean);
}

function filter(entries, query, category) {
    var terms = query.toLowerCase().trim().split(/\s+/).filter(Boolean);
    return entries.filter(function(entry) {
        if (!matchesCategory(entry, category)) return false;
        if (!terms.length) return true;
        var text = [entry.name, entry.genericName, entry.id].concat(entry.keywords).join(" ").toLowerCase();
        return terms.every(function(term) { return text.indexOf(term) !== -1; });
    });
}

function recordRecent(ids, id) {
    return [id].concat(ids.filter(function(previous) { return previous !== id; })).slice(0, 12);
}

function reorderPin(ids, id, offset) {
    var from = ids.indexOf(id);
    if (from < 0 || !Number.isInteger(offset)) return ids;
    var to = Math.max(0, Math.min(ids.length - 1, from + offset));
    if (from === to) return ids;
    var next = ids.slice();
    next.splice(from, 1);
    next.splice(to, 0, id);
    return next;
}
