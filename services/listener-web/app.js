(function () {
"use strict";
var API = "https://fhtijxozsodkajlsndov.supabase.co", KEY = "sb_publishable_w31EyRObAzu-qrtzmCEPdQ_wsYQTOwB"; // publishable: safe in clients

// ---- language -------------------------------------------------------------
var TEXT = {
  en: { home: "Home", search: "Search", library: "Library", am: "Good morning", pm: "Good afternoon", eve: "Good evening", recent: "Recently played", fresh: "New songs", albums: "Albums", artists: "Artists", songs: "Songs", all: "All songs",
    find: "Songs, artists or albums", start: "Find something to sing to", startSub: "Search by song, artist or album.", none: "Nothing found for", noneSub: "Check the spelling, or try the artist's name.",
    emptyT: "The first songs are on their way", emptyS: "Songs appear here as soon as they are published.", verse: "O sing unto the Lord a new song: sing unto the Lord, all the earth.", ref: "Psalm 96:1 (KJV)",
    failT: "Can't load the music", failS: "Check your internet connection, then try again.", retry: "Try again", loading: "Loading music…", libEmpty: "Songs you play show up here", libSub: "Kept on this phone only.",
    from: "Playing from", next: "Next up", play: "Play", pause: "Pause", nextB: "Next song", prev: "Previous song", shuffle: "Shuffle", repeat: "Repeat", close: "Close player", open: "Open player", back: "Back", seek: "Position in song",
    noPlay: "This song can't be played right now.", noNet: "No connection. Check your internet and try again.", gone: "This page is no longer available.", song1: "song", songN: "songs", album: "Album", single: "Single", ep: "EP", artist: "Artist", phone: "On this phone", add: "Add songs from this phone", phoneSub: "Only you can hear these. They are never uploaded.", remove: "Remove", badFile: "That file isn't a song this phone can play.", noKeep: "Added for now. This phone has no room to keep it.", lang: "Mudar para português", other: "PT" },
  pt: { home: "Início", search: "Pesquisar", library: "Biblioteca", am: "Bom dia", pm: "Boa tarde", eve: "Boa noite", recent: "Tocadas recentemente", fresh: "Músicas novas", albums: "Álbuns", artists: "Artistas", songs: "Músicas", all: "Todas as músicas",
    find: "Músicas, artistas ou álbuns", start: "Encontre um louvor", startSub: "Pesquise por música, artista ou álbum.", none: "Nada encontrado para", noneSub: "Verifique a ortografia ou tente o nome do artista.",
    emptyT: "As primeiras músicas estão a chegar", emptyS: "As músicas aparecem aqui assim que forem publicadas.", verse: "Cantai ao Senhor um cântico novo, cantai ao Senhor, todos os moradores da terra.", ref: "Salmos 96:1 (Almeida)",
    failT: "Não foi possível carregar a música", failS: "Verifique a ligação à internet e tente novamente.", retry: "Tentar novamente", loading: "A carregar músicas…", libEmpty: "As músicas que ouvir aparecem aqui", libSub: "Guardadas apenas neste telefone.",
    from: "A tocar de", next: "A seguir", play: "Tocar", pause: "Pausar", nextB: "Próxima música", prev: "Música anterior", shuffle: "Aleatório", repeat: "Repetir", close: "Fechar leitor", open: "Abrir leitor", back: "Voltar", seek: "Posição na música",
    noPlay: "Esta música não pode ser tocada agora.", noNet: "Sem ligação. Verifique a internet e tente novamente.", gone: "Esta página já não está disponível.", song1: "música", songN: "músicas", album: "Álbum", single: "Single", ep: "EP", artist: "Artista", phone: "Neste telefone", add: "Adicionar músicas deste telefone", phoneSub: "Só você as pode ouvir. Nunca são enviadas.", remove: "Remover", badFile: "Este ficheiro não é uma música que o telefone possa tocar.", noKeep: "Adicionada por agora. Não há espaço para a guardar.", lang: "Switch to English", other: "EN" }
};
function read(k, d) { try { var v = JSON.parse(localStorage.getItem("gw." + k)); return v == null ? d : v; } catch (e) { return d; } }
function save(k, v) { try { localStorage.setItem("gw." + k, JSON.stringify(v)); } catch (e) {} }
var lang = read("lang", null); if (!TEXT[lang]) lang = /^pt/i.test(navigator.language || "") ? "pt" : "en";
function t(k) { return TEXT[lang][k]; }

// ---- small DOM helpers (text always goes in as text, never as HTML) --------
function $(id) { return document.getElementById(id); }
function h(tag, a) {
  var el = document.createElement(tag), i, k;
  for (k in a || {}) { if (a[k] == null || a[k] === false) continue; if (k === "on") el.addEventListener("click", a[k]); else if (k === "cls") el.className = a[k]; else el.setAttribute(k, a[k]); }
  for (i = 2; i < arguments.length; i++) [].concat(arguments[i]).forEach(function (c) { if (c != null && c !== false) el.append(c); });
  return el;
}
var PATHS = {
  home: "M12 3 3 10.5V21h6.5v-6h5v6H21V10.5z", search: "M10.5 3a7.5 7.5 0 1 0 4.6 13.4l4.8 4.7 1.4-1.4-4.8-4.7A7.5 7.5 0 0 0 10.5 3m0 2a5.5 5.5 0 1 1 0 11 5.5 5.5 0 0 1 0-11", library: "M4 4h2v16H4zm5 0h2v16H9zm4.6.6 1.9-.6 5 15.4-1.9.6z",
  play: "M7 4.5v15l12.5-7.5z", pause: "M6.5 4.5h4v15h-4zm7 0h4v15h-4z", next: "M5 4.5v15l10.5-7.5zM16.5 4.5h2.5v15h-2.5z", prev: "M19 4.5v15L8.500 12zM5 4.500h2.500v15H5z",
  shuffle: "M16 4l4.500 3.500L16 11V8.500h-1.700l-6.600 8.500H3v-2h3.700l6.600-8.500H16zM3 6.500h4.700l2 2.600-1.300 1.600-2.700-2.200H3zm10.300 6.800 1.700 2.200H16V13l4.500 3.500L16 20v-2.500h-2.700L12 15z", repeat: "M7 6h10v-2.500l4.500 3.500-4.500 3.500V8H6v4H4V8a2 2 0 0 1 2-2zm10 12H7v2.500L2.500 17 7 13.500V16h11v-4h2v4a2 2 0 0 1-2 2z",
  plus: "M11 5h2v6h6v2h-6v6h-2v-6H5v-2h6z", close: "M6.400 5 12 10.600 17.600 5 19 6.400 13.400 12l5.600 5.600-1.400 1.400-5.600-5.600L6.400 19 5 17.600l5.600-5.600L5 6.400z",
  down: "M5.400 8 12 14.600 18.600 8 20 9.400l-8 8-8-8z", back: "M15.500 4 17 5.400 10.400 12l6.600 6.600-1.500 1.400-8-8z"
};
var NS = "http://www.w3.org/2000/svg";
function icon(n) { var s = document.createElementNS(NS, "svg"), p = document.createElementNS(NS, "path"); s.setAttribute("viewBox", "0 0 24 24"); s.setAttribute("class", "i"); s.setAttribute("aria-hidden", "true"); p.setAttribute("d", PATHS[n]); s.append(p); return s; }
function setIcon(btn, n, label) { btn.replaceChildren(icon(n)); if (label) btn.setAttribute("aria-label", label); }

// ---- cover art: a stained-glass window drawn from the item's id ------------
var PANES = [["#5b34d6", "#9d7bff", "#35d3e6", "#ffc45e"], ["#0c6f94", "#35d3e6", "#9d7bff", "#ff8a6b"], ["#8c2f7f", "#e46fb4", "#ffc45e", "#7a5cf0"], ["#176d5f", "#4fd3a5", "#ffe08a", "#2f86d8"], ["#a34420", "#ff9a5a", "#ffd977", "#8f4fd0"], ["#2b3fa8", "#6f8dff", "#7fe3f0", "#f08bc0"]];
function seed(id) { var n = 2166136261, i; for (i = 0; i < id.length; i++) n = Math.imul(n ^ id.charCodeAt(i), 16777619); return n >>> 0; }
function rng(n) { return function () { n = (n + 0x6d2b79f5) | 0; var x = Math.imul(n ^ (n >>> 15), 1 | n); x = (x + Math.imul(x ^ (x >>> 7), 61 | x)) ^ x; return ((x ^ (x >>> 14)) >>> 0) / 4294967296; }; }
function art(id, cls) {
  var n = seed(id || "gw"), r = rng(n), pal = PANES[n % PANES.length], cx = 25 + r() * 50, cy = 30 + r() * 45, rays = 9 + Math.floor(r() * 5), off = r() * 6.28, rings = [0, 15 + r() * 6, 36 + r() * 8, 130], out = "", i, j;
  function pt(rad, a) { return (cx + Math.cos(a) * rad).toFixed(1) + " " + (cy + Math.sin(a) * rad).toFixed(1); }
  for (j = 2; j > 0; j--) for (i = 0; i < rays; i++) {
    var a1 = off + i / rays * 6.2832, a2 = off + (i + 1) / rays * 6.2832;
    out += '<path fill="' + pal[Math.floor(r() * (j === 1 ? 4 : 3))] + '" fill-opacity="' + (0.55 + r() * 0.45).toFixed(2) + '" d="M' + pt(rings[j], a1) + "L" + pt(rings[j + 1], a1) + "L" + pt(rings[j + 1], a2) + "L" + pt(rings[j], a2) + 'z"/>';
  }
  var s = h("span", { cls: "art" + (cls ? " " + cls : ""), "aria-hidden": "true" });
  // Built only from numbers and the fixed palette above.
  s.innerHTML = '<svg viewBox="0 0 100 100" preserveAspectRatio="xMidYMid slice"><rect width="100" height="100" fill="#14121f"/><g stroke="#14121f" stroke-width="1.700">' + out + '<circle cx="' + cx.toFixed(1) + '" cy="' + cy.toFixed(1) + '" r="' + rings[1].toFixed(1) + '" fill="#fff4d6"/></g></svg>';
  return s;
}
function tint(id) { return "color-mix(in srgb," + PANES[seed(id) % PANES.length][0] + " 62%,#14121f)"; }

// ---- catalogue -------------------------------------------------------------
var songs = [], byId = {}, albums = [], artists = [], state = "loading";
function load() {
  state = "loading"; route();
  var q = "select=id,title,track_no,disc_no,duration_ms,published_at,artist:artists!songs_primary_artist_id_fkey(id,stage_name),album:albums(id,title,release_type,release_date)&status=eq.published&order=published_at.desc.nullslast&limit=1000";
  fetch(API + "/rest/v1/songs?" + q, { headers: { apikey: KEY } }).then(function (r) { if (!r.ok) throw 0; return r.json(); }).then(function (rows) {
    var al = {}, ar = {}; songs = rows; byId = {}; local.forEach(function (s) { byId[s.id] = s; }); albums = []; artists = [];
    rows.forEach(function (s) {
      byId[s.id] = s;
      if (s.artist) { if (!ar[s.artist.id]) { ar[s.artist.id] = { id: s.artist.id, name: s.artist.stage_name, songs: [] }; artists.push(ar[s.artist.id]); } ar[s.artist.id].songs.push(s); }
      if (s.album) { if (!al[s.album.id]) { al[s.album.id] = { id: s.album.id, name: s.album.title, type: s.album.release_type, date: s.album.release_date, by: s.artist && s.artist.stage_name, songs: [] }; albums.push(al[s.album.id]); } al[s.album.id].songs.push(s); }
    });
    albums.forEach(function (a) { a.songs.sort(function (x, y) { return (x.disc_no || 1) - (y.disc_no || 1) || (x.track_no || 0) - (y.track_no || 0); }); });
    state = "ready"; route();
  }).catch(function () { state = "failed"; route(); });
}
function by(s) { return s.local ? t("phone") : s.artist ? s.artist.stage_name : ""; }
function coverId(s) { return s.album ? s.album.id : s.id; }
function clock(sec) { sec = Math.max(0, Math.floor(sec || 0)); return Math.floor(sec / 60) + ":" + ("0" + sec % 60).slice(-2); }
function count(n) { return n + " " + t(n === 1 ? "song1" : "songN"); }
function typeName(a) { return TEXT[lang][a.type] || t("album"); }

// ---- the listener's own files: kept in this browser only, never uploaded ----
var local = [], blobs = {};
function store(mode, fn) {
  return new Promise(function (ok, no) {
    var o = indexedDB.open("gw-phone", 1);
    o.onupgradeneeded = function () { o.result.createObjectStore("songs", { keyPath: "id" }); };
    o.onerror = function () { no(o.error); };
    o.onsuccess = function () { var x = o.result.transaction("songs", mode), q = fn(x.objectStore("songs")); x.oncomplete = function () { o.result.close(); ok(q.result); }; x.onerror = x.onabort = function () { o.result.close(); no(x.error); }; };
  });
}
function keepLocal(f) { var s = { id: f.id, title: f.title, duration_ms: f.ms, local: true }; blobs[s.id] = { file: f.file }; byId[s.id] = s; local.push(s); return s; }
function localUrl(id) { var b = blobs[id]; return b && (b.url = b.url || URL.createObjectURL(b.file)); }
function loadLocal() { return store("readonly", function (o) { return o.getAll(); }).then(function (a) { a.sort(function (x, y) { return y.at - x.at; }).forEach(keepLocal); if (a.length) route(); }).catch(function () {}); }
function nameOf(f) { return f.name.replace(/\.[a-z0-9]{2,4}$/i, "").replace(/^[0-9a-f]{8}-/i, "").replace(/_+/g, " ").replace(/\s+/g, " ").trim() || "?"; }
function measure(file) {
  return new Promise(function (ok, no) { var a = document.createElement("audio"), u = URL.createObjectURL(file); function end(f, v) { URL.revokeObjectURL(u); f(v); } a.preload = "metadata"; a.onloadedmetadata = function () { end(ok, isFinite(a.duration) ? Math.round(a.duration * 1000) : 0); }; a.onerror = function () { end(no); }; a.src = u; });
}
function addFiles(files) {
  var full = false, bad = false, n = 0, now = Date.now(), chain = Promise.resolve();
  [].slice.call(files).forEach(function (file, i) {
    chain = chain.then(function () { return measure(file); }).then(function (ms) {
      var rec = { id: "phone-" + Date.now() + "-" + i, title: nameOf(file), ms: ms, at: now - i, file: file };
      keepLocal(rec); local.splice(n++, 0, local.pop());
      return store("readwrite", function (o) { return o.put(rec); }).catch(function () { full = true; });
    }, function () { bad = true; });
  });
  chain.then(function () { if (navigator.storage && navigator.storage.persist) navigator.storage.persist().catch(function () {}); route(); if (bad) toast(t("badFile")); else if (full) toast(t("noKeep")); });
}
function removeLocal(s) {
  store("readwrite", function (o) { return o.delete(s.id); }).catch(function () {});
  if (cur() === s) { ticket++; stop(); au.removeAttribute("src"); au.load(); queue = []; base = []; pos = -1; } else { var c = cur(); queue = queue.filter(function (x) { return x !== s; }); base = base.filter(function (x) { return x !== s; }); pos = queue.indexOf(c); }
  if (blobs[s.id] && blobs[s.id].url) URL.revokeObjectURL(blobs[s.id].url);
  delete blobs[s.id]; delete byId[s.id]; local = local.filter(function (x) { return x !== s; }); paintFull(); route();
}
function addBtn() {
  var inp = h("input", { type: "file", accept: "audio/*,.mp3,.m4a", multiple: "", hidden: "" });
  inp.addEventListener("change", function () { if (inp.files.length) addFiles(inp.files); });
  return h("div", { cls: "add" }, h("button", { cls: "song", on: function () { inp.click(); } }, h("span", { cls: "plus" }, icon("plus")), h("span", { cls: "x" }, h("b", null, t("add")), h("span", { cls: "sub" }, t("phoneSub")))), inp);
}
function localList() { return h("div", null, local.map(function (s) { return h("div", { cls: "own" }, songRow(s, local, t("phone")), h("button", { cls: "ic", "aria-label": t("remove") + ": " + s.title, on: function () { removeLocal(s); } }, icon("close"))); })); }

// ---- views -----------------------------------------------------------------
var view = $("view"), term = "", libTab = "songs", shown = null;
function songRow(s, list, from, num) {
  return h("button", { cls: "song", "data-song": s.id, on: function () { if (cur() === s) toggle(); else start(list, list.indexOf(s), from); } },
    num ? h("span", { cls: "n" }, String(num)) : art(coverId(s)),
    h("span", { cls: "x" }, h("b", { cls: "cut" }, s.title), h("span", { cls: "sub cut" }, by(s))),
    h("span", { cls: "eq", "aria-hidden": "true" }, h("i"), h("i"), h("i")), s.duration_ms ? h("span", { cls: "d" }, clock(s.duration_ms / 1000)) : null);
}
function list(arr, from, num) { return h("div", null, arr.map(function (s, i) { return songRow(s, arr, from, num && i + 1); })); }
function card(id, name, sub, go, round) { return h("button", { cls: "card" + (round ? " c" : ""), on: go }, art(id, round && "round"), h("b", { cls: "cut" }, name), h("span", { cls: "sub cut" }, sub)); }
function shelf(title, cards) { return cards.length ? [h("h2", null, title), h("div", { cls: "row" }, cards)] : []; }
function goTo(p) { return function () { location.hash = p; }; }
function albumCards(a) { return a.map(function (x) { return card(x.id, x.name, x.by || typeName(x), goTo("#/album/" + x.id)); }); }
function artistCards(a) { return a.map(function (x) { return card(x.id, x.name, t("artist"), goTo("#/artist/" + x.id), true); }); }
function recents() { return read("recent", []).map(function (id) { return byId[id]; }).filter(Boolean); }
function note(title, body, extra) { return h("div", { cls: "empty" }, art("window-" + title.length), h("h1", null, title), h("p", null, body), extra); }
function langBtn() { return h("button", { cls: "lang", "aria-label": t("lang"), on: function () { lang = lang === "en" ? "pt" : "en"; save("lang", lang); route(); paintFull(); paint(); } }, t("other")); }
function blocked() {
  if (state === "loading") return h("div", { cls: "empty" }, h("p", { role: "status" }, t("loading")));
  if (state === "failed") return note(t("failT"), t("failS"), h("button", { cls: "btn", on: load }, t("retry")));
  if (!songs.length) return note(t("emptyT"), t("emptyS"), h("blockquote", null, t("verse"), h("cite", null, t("ref"))));
}
function home() {
  var hr = new Date().getHours(), top = [h("div", { cls: "glow" }), h("div", { cls: "top" }, h("h1", null, t(hr < 12 ? "am" : hr < 18 ? "pm" : "eve")), langBtn())], b = blocked();
  if (local.length) top.push(h("h2", { style: "margin-top:6px" }, t("phone")), localList(), addBtn());
  if (b) return top.concat(local.length && state === "ready" ? [] : b, local.length ? [] : addBtn());
  var rec = recents().slice(0, 6), fresh = songs.slice(0, 12);
  if (rec.length) top.push(h("div", { cls: "quick" }, rec.map(function (s) { return h("button", { on: function () { start(rec, rec.indexOf(s), t("recent")); } }, art(coverId(s)), h("span", null, s.title)); })));
  return top.concat(shelf(t("fresh"), fresh.map(function (s) { return card(coverId(s), s.title, by(s), function () { start(fresh, fresh.indexOf(s), t("fresh")); }); })), shelf(t("albums"), albumCards(albums.slice(0, 20))), shelf(t("artists"), artistCards(artists.slice(0, 20))), h("h2", null, t("all")), list(songs.slice(0, 50), t("all")));
}
function fold(s) { return String(s || "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase(); }
function results() {
  var q = fold(term.trim()), b = blocked(); if (b && !local.length) return [b];
  if (!q) return [h("h1", { style: "margin-top:18px" }, t("start")), h("p", { cls: "sub" }, t("startSub"))].concat(shelf(t("artists"), artistCards(artists.slice(0, 20))));
  function hit(x) { return fold(x).indexOf(q) >= 0; }
  var ss = local.concat(songs).filter(function (s) { return hit(s.title) || hit(by(s)) || (s.album && hit(s.album.title)); }).slice(0, 60), aa = artists.filter(function (a) { return hit(a.name); }), al = albums.filter(function (a) { return hit(a.name) || hit(a.by); });
  if (!ss.length && !aa.length && !al.length) return [h("div", { cls: "empty" }, h("h1", null, t("none") + " “" + term.trim() + "”"), h("p", null, t("noneSub")))];
  return [].concat(ss.length ? [h("h2", { style: "margin-top:14px" }, t("songs")), list(ss, t("search"))] : [], shelf(t("artists"), artistCards(aa.slice(0, 20))), shelf(t("albums"), albumCards(al.slice(0, 20))));
}
function search() {
  var out = h("div", null, results()), inp = h("input", { type: "search", placeholder: t("find"), "aria-label": t("find"), autocomplete: "off", enterkeyhint: "search" });
  inp.value = term; inp.addEventListener("input", function () { term = inp.value; out.replaceChildren.apply(out, results()); paint(); });
  return [h("div", { cls: "field" }, h("label", null, icon("search"), inp)), out];
}
function library() {
  var body = libTab === "songs" ? null : blocked(), rec;
  if (!body) {
    if (libTab === "albums") body = h("div", { cls: "row", style: "flex-wrap:wrap" }, albumCards(albums));
    else if (libTab === "artists") body = h("div", { cls: "row", style: "flex-wrap:wrap" }, artistCards(artists));
    else { rec = recents().filter(function (s) { return !s.local; }); body = h("div", null, addBtn(), localList(), rec.length ? h("div", null, h("p", { cls: "sub" }, t("recent")), list(rec, t("recent"))) : local.length ? null : note(t("libEmpty"), t("libSub"))); }
  }
  return [h("div", { cls: "top" }, h("h1", null, t("library")), langBtn()), h("div", { cls: "chips" }, ["songs", "albums", "artists"].map(function (k) { return h("button", { "aria-pressed": String(k === libTab), on: function () { libTab = k; route(); } }, t(k)); })), body];
}
function collection(x, isArtist) {
  if (!x) return [h("div", { cls: "top" }, backBtn()), blocked() || h("div", { cls: "empty" }, h("p", null, t("gone")))];
  var bg = h("div", { cls: "glow", style: "height:380px;background:linear-gradient(" + tint(x.id) + ",transparent)" }), mine = isArtist ? albums.filter(function (a) { return a.songs[0].artist && a.songs[0].artist.id === x.id; }) : [];
  var big = h("button", { cls: "big", id: "pagePlay", on: function () { if (cur() && queueKey === x.id) toggle(); else start(x.songs, shuffle ? Math.floor(Math.random() * x.songs.length) : 0, x.name, x.id); } });
  return [bg, h("div", { cls: "top" }, backBtn()), h("div", { cls: "hero" }, art(x.id, isArtist && "round"), h("div", null, h("h1", null, x.name), h("p", { cls: "sub" }, (isArtist ? [t("artist")] : [typeName(x), x.by, x.date && x.date.slice(0, 4)]).concat(count(x.songs.length)).filter(Boolean).join(" · ")))),
    h("div", { cls: "acts" }, big, h("button", { cls: "ic", "data-shuffle": "", "aria-label": t("shuffle"), on: flipShuffle }, icon("shuffle"))), list(x.songs, x.name, !isArtist)].concat(shelf(t("albums"), albumCards(mine)));
}
function backBtn() { return h("button", { cls: "ic", style: "margin-left:-12px", "aria-label": t("back"), on: function () { if (moved) history.back(); else location.hash = "#/"; } }, icon("back")); }
var moved = false, scrolls = {};
function find(a, id) { return a.filter(function (x) { return x.id === id; })[0]; }
function route() {
  var p = location.hash || "#/", m, tab;
  document.documentElement.lang = lang;
  $("full").classList.toggle("up", p === "#/playing" && !!cur());
  document.body.style.overflow = p === "#/playing" && cur() ? "hidden" : ""; view.inert = $("nav").inert = $("mini").inert = p === "#/playing" && !!cur();
  if (p === "#/playing") { if (cur()) { if (!shown) draw("#/"); return; } history.replaceState(null, "", "#/"); p = "#/"; }
  draw(p);
}
function draw(p) {
  var m = p.match(/^#\/(album|artist)\/(.+)$/), tab = p === "#/search" ? "search" : p === "#/library" ? "library" : p === "#/" ? "home" : null, same = shown === p, y = same ? scrollY : scrolls[p] || 0;
  if (shown && !same) scrolls[shown] = lastY;
  view.replaceChildren.apply(view, m ? collection(find(m[1] === "album" ? albums : artists, m[2]), m[1] === "artist") : tab === "search" ? search() : tab === "library" ? library() : home());
  $("nav").replaceChildren.apply($("nav"), ["home", "search", "library"].map(function (k) { return h("a", { href: k === "home" ? "#/" : "#/" + k, "aria-current": k === tab ? "page" : null }, icon(k), t(k)); }));
  shown = p; scrollTo(0, y); paint();
}
var lastY = 0; addEventListener("scroll", function () { if (location.hash !== "#/playing") lastY = scrollY; }, { passive: true });
addEventListener("hashchange", function () { moved = true; route(); });

// ---- player ----------------------------------------------------------------
var au = $("audio"), queue = [], pos = -1, queueKey = null, fromName = "", shuffle = read("shuffle", false), repeat = read("repeat", 0), want = false, busy = false, ticket = 0, retried = false, dragging = false, linkAt = 0;
function cur() { return queue[pos]; }
function mix(a, keep) { a = a.filter(function (s) { return s !== keep; }); for (var i = a.length - 1; i > 0; i--) { var j = Math.floor(Math.random() * (i + 1)), x = a[i]; a[i] = a[j]; a[j] = x; } return [keep].concat(a); }
var base = [];
function start(arr, i, from, key) { base = arr.slice(); var s = arr[i]; queue = shuffle ? mix(arr, s) : base.slice(); pos = queue.indexOf(s); fromName = from; queueKey = key || (shown.match(/^#\/(?:album|artist)\/(.+)$/) || [])[1] || null; retried = false; open(0); }
function flipShuffle() { shuffle = !shuffle; save("shuffle", shuffle); var s = cur(); if (s) { queue = shuffle ? mix(base, s) : base.slice(); pos = queue.indexOf(s); paintFull(); } paint(); }
function toast(m) { var e = $("toast"); e.textContent = m; e.hidden = false; clearTimeout(toast.t); toast.t = setTimeout(function () { e.hidden = true; }, 4500); }
// Links from /play last five minutes, so a fresh one is fetched whenever an old one stops working.
function open(at) {
  var s = cur(), me = ++ticket; if (!s) return;
  want = true; busy = true; au.pause(); paintFull(); paint(); meta(s);
  function ready(url, until) {
    linkAt = until; au.src = url; if (at) au.addEventListener("loadedmetadata", function () { if (me === ticket) au.currentTime = at; }, { once: true });
    if (want) go(); else { busy = false; paint(); }
    save("recent", [s.id].concat(read("recent", []).filter(function (x) { return x !== s.id; })).slice(0, 50));
  }
  if (s.local) { var u = localUrl(s.id); if (u) ready(u, Infinity); else stop(t("noPlay")); return; }
  fetch("/play?song_id=" + encodeURIComponent(s.id)).then(function (r) { return r.json().catch(function () { return {}; }).then(function (d) { return { ok: r.ok, d: d }; }); }).then(function (r) {
    if (me !== ticket) return;
    if (!r.ok || !r.d.url) { stop(t("noPlay")); return; }
    ready(r.d.url, Date.now());
  }).catch(function () { if (me === ticket) stop(t("noNet")); });
}
function stop(msg) { want = false; busy = false; au.pause(); paint(); if (msg) toast(msg); }
function go() { var p = au.play(); if (p) p.catch(function (e) { if (e && e.name === "NotAllowedError") stop(); }); }
function toggle() {
  if (!cur()) return;
  if (want) { stop(); return; }
  want = true;
  if (!au.src || au.error || Date.now() - linkAt > 285000) { retried = false; open(au.currentTime || 0); } else { go(); paint(); }
}
function step(d, auto) {
  if (!cur()) return;
  if (d < 0 && au.currentTime > 3) { seek(0); return; }
  if (auto && repeat === 2) { retried = false; open(0); return; }
  var n = pos + d;
  if (n >= queue.length) { if (!repeat && auto) { pos = 0; ticket++; au.removeAttribute("src"); au.load(); stop(); paintFull(); return; } n = 0; }
  if (n < 0) n = queue.length - 1;
  pos = n; retried = false; open(0);
}
function seek(x) { if (Date.now() - linkAt > 285000) { retried = false; var w = want; open(x); want = w; } else au.currentTime = x; tick(); }
function len() { return isFinite(au.duration) && au.duration > 0 ? au.duration : cur() ? (cur().duration_ms || 0) / 1000 : 0; }
["playing", "pause", "waiting"].forEach(function (e) { au.addEventListener(e, function () { if (e === "playing") { busy = false; retried = false; } if (e === "waiting") busy = true; if (e === "pause" && want && !busy && !au.ended) want = false; paint(); }); });
au.addEventListener("ended", function () { step(1, true); });
au.addEventListener("error", function () { if (!au.getAttribute("src")) return; if (!retried && want) { retried = true; open(au.currentTime || 0); } else stop(navigator.onLine ? t("noPlay") : t("noNet")); });
["timeupdate", "loadedmetadata", "durationchange"].forEach(function (e) { au.addEventListener(e, tick); });
function meta(s) {
  if (!("mediaSession" in navigator)) return;
  navigator.mediaSession.metadata = new MediaMetadata({ title: s.title, artist: by(s), album: s.album ? s.album.title : "", artwork: [{ src: "/icon.svg", sizes: "512x512", type: "image/svg+xml" }] });
  var acts = { play: function () { if (!want) toggle(); }, pause: function () { if (want) toggle(); }, nexttrack: function () { step(1); }, previoustrack: function () { step(-1); }, seekto: function (e) { seek(e.seekTime); } };
  Object.keys(acts).forEach(function (k) { try { navigator.mediaSession.setActionHandler(k, acts[k]); } catch (e) {} });
}
function paint() {
  var s = cur(), n = want ? "pause" : "play";
  document.body.classList.toggle("playing", want && !busy);
  document.querySelectorAll("[data-song]").forEach(function (e) { e.classList.toggle("on", !!s && e.dataset.song === s.id); });
  document.querySelectorAll("[data-pp]").forEach(function (e) { setIcon(e, n, t(n)); e.classList.toggle("busy", busy); });
  document.querySelectorAll("[data-shuffle]").forEach(function (e) { e.setAttribute("aria-pressed", String(shuffle)); });
  document.querySelectorAll("[data-repeat]").forEach(function (e) { e.setAttribute("aria-pressed", String(!!repeat)); e.classList.toggle("one", repeat === 2); });
  var pp = $("pagePlay"); if (pp) { var on = want && queueKey && shown.indexOf(queueKey) > 0; setIcon(pp, on ? "pause" : "play", t(on ? "pause" : "play")); }
  if ("mediaSession" in navigator) navigator.mediaSession.playbackState = s ? (want ? "playing" : "paused") : "none";
  tick();
}
function tick() {
  var d = len(), c = busy && !au.src ? 0 : au.currentTime || 0, pc = d ? Math.min(100, c / d * 100) : 0, r = $("range"), b = $("minibar");
  if (b) b.style.width = pc + "%";
  if (r && !dragging) { r.max = d || 1; r.value = c; r.style.setProperty("--p", pc + "%"); r.setAttribute("aria-valuetext", clock(c) + " / " + clock(d)); $("t0").textContent = clock(c); $("t1").textContent = clock(d); }
  if (d && "mediaSession" in navigator && navigator.mediaSession.setPositionState) try { navigator.mediaSession.setPositionState({ duration: d, position: Math.min(c, d), playbackRate: 1 }); } catch (e) {}
}
function paintFull() {
  var s = cur(), mini = $("mini"), full = $("full"); mini.hidden = !s; if (!s) { full.replaceChildren(); return; }
  var c = tint(coverId(s)), upcoming = queue.slice(pos + 1, pos + 21); mini.style.setProperty("--tint", c); full.style.setProperty("--tint", c);
  mini.replaceChildren(h("button", { cls: "open", "aria-label": t("open") + ": " + s.title, on: goTo("#/playing") }, art(coverId(s)), h("span", { cls: "x" }, h("b", { cls: "cut" }, s.title), h("span", { cls: "sub cut" }, by(s)))),
    h("button", { cls: "ic", "data-pp": "", on: toggle }), h("button", { cls: "ic", "aria-label": t("nextB"), on: function () { step(1); } }, icon("next")), h("div", { cls: "bar" }, h("i", { id: "minibar" })));
  var r = h("input", { type: "range", id: "range", min: 0, max: 1, step: "any", value: 0, "aria-label": t("seek") });
  r.addEventListener("input", function () { dragging = true; r.style.setProperty("--p", r.value / r.max * 100 + "%"); $("t0").textContent = clock(+r.value); });
  r.addEventListener("change", function () { dragging = false; seek(+r.value); });
  dragging = false; full.setAttribute("aria-label", s.title);
  full.replaceChildren(h("div", { cls: "pl" },
    h("div", { cls: "head" }, h("button", { cls: "ic", "aria-label": t("close"), on: closeFull }, icon("down")), h("div", null, h("span", { cls: "sub" }, t("from")), h("br"), h("span", { cls: "cut" }, fromName)), h("span", { cls: "ic" })),
    art(coverId(s)), h("div", { cls: "ttl" }, h("b", { cls: "cut" }, s.title), s.artist ? h("button", { cls: "cut", on: function () { location.replace("#/artist/" + s.artist.id); } }, by(s)) : h("span", { cls: "sub" }, by(s))),
    r, h("div", { cls: "tm" }, h("span", { id: "t0" }, "0:00"), h("span", { id: "t1" }, "0:00")),
    h("div", { cls: "ctl" }, h("button", { cls: "ic", "data-shuffle": "", "aria-label": t("shuffle"), on: flipShuffle }, icon("shuffle")), h("button", { cls: "ic", "aria-label": t("prev"), on: function () { step(-1); } }, icon("prev")), h("button", { cls: "big", "data-pp": "", on: toggle }), h("button", { cls: "ic", "aria-label": t("nextB"), on: function () { step(1); } }, icon("next")), h("button", { cls: "ic", "data-repeat": "", "aria-label": t("repeat"), on: function () { repeat = (repeat + 1) % 3; save("repeat", repeat); paint(); } }, icon("repeat"))),
    upcoming.length ? h("div", { cls: "up-next" }, h("h2", null, t("next")), upcoming.map(function (x, i) { var at = pos + 1 + i; return h("button", { cls: "song", on: function () { pos = at; retried = false; open(0); full.scrollTop = 0; } }, art(coverId(x)), h("span", { cls: "x" }, h("b", { cls: "cut" }, x.title), h("span", { cls: "sub cut" }, by(x)))); })) : null));
}
function closeFull() { if (moved) history.back(); else location.hash = "#/"; }
addEventListener("keydown", function (e) { if (e.key === "Escape" && location.hash === "#/playing") closeFull(); });

if ("serviceWorker" in navigator) navigator.serviceWorker.register("/sw.js").catch(function () {});
load(); loadLocal();
})();
