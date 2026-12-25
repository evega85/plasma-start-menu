.pragma library
// Pins are a list of { id } (an app) and { name, apps: [ids] } (a folder). Every function returns a new, tidy list.

// QML hands lists to delegates as its own list type, which Array.isArray does not recognise.
function isFolder(e) { return !!e && !!e.apps && typeof e.apps.length === "number"; }
function copy(list) { return JSON.parse(JSON.stringify(list)); }

// No app twice, no empty folders; a folder with one app left becomes that app.
function tidy(list) {
    const seen = {}, out = [];
    const fresh = id => { if (typeof id !== "string" || !id || seen["$" + id]) return false; seen["$" + id] = true; return true; };
    for (const e of Array.isArray(list) ? list : []) {
        if (isFolder(e)) {
            const apps = Array.from(e.apps).filter(fresh);
            if (apps.length > 1) out.push({ name: String(e.name || "Folder"), apps: apps });
            else if (apps.length === 1) out.push({ id: apps[0] });
        } else if (e && fresh(e.id)) {
            out.push({ id: e.id });
        }
    }
    return out;
}
function parse(text) { try { return tidy(JSON.parse(text || "[]")); } catch (err) { return []; } }

// Columns for an open folder: close to square, with the fewest gaps. 2: 2, 4: 2+2, 5: 3+2, 6: 3+3, 7: 4+3
function balancedColumns(n, most) {
    const c = Math.max(1, Math.ceil(Math.sqrt(n))), gaps = k => Math.ceil(n / k) * k - n;
    return Math.max(1, Math.min(most, gaps(c + 1) < gaps(c) ? c + 1 : c));
}

function canGroup(list, from, onto) { return from !== onto && !!list[from] && !!list[onto] && !isFolder(list[from]); }
function group(list, from, onto) {
    if (!canGroup(list, from, onto)) return tidy(list);
    const l = copy(list), app = l[from].id;
    if (isFolder(l[onto])) l[onto].apps.push(app);
    else l[onto] = { name: "New folder", apps: [l[onto].id, app] };
    l.splice(from, 1);
    return tidy(l);
}
// at: the gap to drop into, 0 (before the first) to list.length (after the last)
function move(list, from, at) {
    const l = copy(list);
    if (!l[from]) return tidy(l);
    const e = l.splice(from, 1)[0];
    l.splice(at > from ? at - 1 : at, 0, e);
    return tidy(l);
}
function moveInside(list, folder, from, at) {
    const l = copy(list);
    if (isFolder(l[folder])) l[folder].apps = move(l[folder].apps.map(id => ({ id: id })), from, at).map(e => e.id);
    return tidy(l);
}
function takeOut(list, folder, id) {
    const l = copy(list);
    if (!isFolder(l[folder]) || l[folder].apps.indexOf(id) < 0) return tidy(l);
    l[folder].apps = l[folder].apps.filter(a => a !== id);
    l.splice(folder + 1, 0, { id: id });
    return tidy(l);
}
function rename(list, folder, name) {
    const l = copy(list);
    if (isFolder(l[folder]) && String(name).trim()) l[folder].name = String(name).trim();
    return tidy(l);
}
function ungroup(list, folder) {
    const l = copy(list);
    if (isFolder(l[folder])) l.splice(folder, 1, ...l[folder].apps.map(id => ({ id: id })));
    return tidy(l);
}
function isPinned(list, id) { return list.some(e => isFolder(e) ? e.apps.indexOf(id) >= 0 : e.id === id); }
function pin(list, id) { return tidy(copy(list).concat({ id: id })); }
function unpin(list, id) {
    return tidy(copy(list).map(e => isFolder(e) ? { name: e.name, apps: e.apps.filter(a => a !== id) } : e).filter(e => isFolder(e) || e.id !== id));
}

// {id: {name, icon, row}} -> [{letter, apps: [{id, name, icon}]}], numbers and symbols first under "#"
function byLetter(apps) {
    const groups = {};
    const key = id => String(apps[id].name).trim().toLowerCase();
    const ids = Object.keys(apps).sort((a, b) => key(a).localeCompare(key(b)));
    for (const id of ids) {
        const c = String(apps[id].name).trim().normalize("NFD").charAt(0).toUpperCase();
        const letter = c.toLowerCase() !== c ? c : "#";
        (groups[letter] = groups[letter] || []).push({ id: id, name: apps[id].name, icon: apps[id].icon });
    }
    return Object.keys(groups).sort((a, b) => a === "#" ? -1 : b === "#" ? 1 : a < b ? -1 : 1)
        .map(l => ({ letter: l, apps: groups[l] }));
}
