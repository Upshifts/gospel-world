(function () {
"use strict";
var API = "https://fhtijxozsodkajlsndov.supabase.co", KEY = "sb_publishable_w31EyRObAzu-qrtzmCEPdQ_wsYQTOwB"; // publishable: safe in clients

// ---- language -------------------------------------------------------------
var TEXT = {
  en: { report: "Report a copyright problem", keep: "Keep offline", keepAll: "Keep all offline", kept: "Kept offline", offTab: "Offline", offT: "Listen without internet", offS: "Tap the arrow on a song or album to keep it here for when you have no internet.", offKept: "Kept on this phone", until: "Plays without internet until", renews: "It renews by itself when you are online.", keepAsk: "Songs to keep:", about1: "about", wifi: "Use Wi-Fi if your data is limited.", getting: "Saving songs", stopIt: "Stop", stCheck: "Connect to the internet to renew", stPaused: "Not available where you are now, or being checked", stEnded: "Its time has ended. Connect to renew", account: "Account", accS: "Keeping songs offline needs a free account. Listening online never does.", accWhy: "We keep your name, email, and which songs your phones hold. The people who own the songs set limits, and this is how we respect them.", signUp: "Create account", signIn: "Sign in", haveAcc: "I already have an account", noAcc: "I need an account", name: "Name", email: "Email", pw: "Password", pwS: "At least 10 characters", forgot: "Forgot your password? Ask Barak for a new password link.", signOut: "Sign out", signOutS: "Songs kept offline are removed from this phone.", phones: "Your phones", thisPhone: "This phone", lastSeen: "Last used", dropP: "Remove", delAcc: "Delete account", delAccS: "Your account and every song kept offline are deleted. This can't be undone. Type your password to confirm.", wait: "Please wait…",
    er_net: "No connection. Check your internet and try again.", er_server: "Something went wrong. Please try again.", er_signin: "You were signed out on this phone. Sign in again to keep songs offline.", er_creds: "That email or password is not right.", er_exists: "This email already has an account. Sign in instead.", er_password: "Choose a password of at least 10 characters that is hard to guess.", er_email: "Check the email address.", er_name: "Write your name.", er_busy: "Too many tries. Wait a while, then try again.", er_territory: "This song can't be kept offline in your country.", er_not_allowed: "The owner has not allowed this song to be kept offline.", er_phones: "This song is already kept on as many phones as its owner allows.", er_full: "This phone holds the most songs it can. Remove some first.", er_space: "There is not enough room on this phone.", er_artist: "This account shares music on Barak. Ask Barak to close it.", home: "Home", search: "Search", library: "Library", am: "Good morning", pm: "Good afternoon", eve: "Good evening", recent: "Recently played", fresh: "New songs", albums: "Albums", artists: "Artists", songs: "Songs", all: "All songs",
    find: "Songs, artists or albums", start: "Find something to sing to", startSub: "Search by song, artist or album.", none: "Nothing found for", noneSub: "Check the spelling, or try the artist's name.",
    emptyT: "The first songs are on their way", emptyS: "Songs appear here as soon as they are published.", verse: "O sing unto the Lord a new song: sing unto the Lord, all the earth.", ref: "Psalm 96:1 (KJV)",
    failT: "Can't load the music", failS: "Check your internet connection, then try again.", retry: "Try again", loading: "Loading music…", libEmpty: "Songs you play show up here", libSub: "Kept on this phone only.",
    from: "Playing from", next: "Next up", play: "Play", pause: "Pause", nextB: "Next song", prev: "Previous song", shuffle: "Shuffle", repeat: "Repeat", close: "Close player", open: "Open player", back: "Back", seek: "Position in song",
    noPlay: "This song can't be played right now.", noNet: "No connection. Check your internet and try again.", gone: "This page is no longer available.", song1: "song", songN: "songs", forArtists: "For artists and labels", album: "Album", compilation: "Collection", fathers: "Songs of Our Fathers", oldRec: "Recorded before 1926 and free for everyone to share. Recordings preserved by the Library of Congress (National Jukebox) and the Internet Archive.", single: "Single", ep: "EP", artist: "Artist", phone: "On this phone", add: "Add songs from this phone", phoneSub: "Only you can hear these. They are never uploaded.", remove: "Remove from this phone", more: "Options for", edit: "Song details", fTitle: "Title", fWho: "Artist", fAlb: "Album", photo: "Choose a photo", artistPic: "Artist photo", artistPicSub: "Used on every song by this artist that has no photo of its own.", noPic: "That photo couldn't be opened.", tag: "Praise & Worship", today: "Today's verse", findT: "Find the songs on your phone", findS: "Allow access to your music and every song appears here by itself. Nothing is uploaded.", findB: "Allow access", looking: "Looking for songs on this phone…", noneT: "No songs on this phone yet", noneS: "Download or copy music to your phone and it will appear here by itself.", hide: "Hide from this app", hidden: "Show hidden songs", about: "Barak (\u2068בָּרַךְ\u2069) is a Hebrew word that means to bless, and to kneel. It is the word used in Psalm 103:1.", made: "Made by UPSHIFTS", themes: "Themes", delete: "Delete", deletePhone: "Delete from phone", deleted: "Deleted", forever: "The file is deleted from your phone. This can't be undone.", saved: "Saved", same: "Leave as it is", editB: "Edit", hideB: "Hide", removeB: "Remove", all1: "Select all", hint: "Hold a song down to edit or delete it.", done: "Done", save: "Save", cancel: "Cancel", unknown: "Unknown artist", newest: "Newest", az: "A–Z", byArtist: "By artist", seeAll: "See all", adding: "Adding songs", added: "Added", dup: "Already added", offline: "You're offline. Songs on this phone still play.", badFile: "That file isn't a song this phone can play.", noKeep: "Added for now. This phone has no room to keep it.", lang: "Mudar para português", other: "PT" },
  pt: { report: "Denunciar um problema de direitos", keep: "Guardar offline", keepAll: "Guardar tudo offline", kept: "Guardada offline", offTab: "Offline", offT: "Ouvir sem internet", offS: "Toque na seta de uma música ou álbum para a guardar aqui, para quando não tiver internet.", offKept: "Guardadas neste telefone", until: "Toca sem internet até", renews: "Renova-se sozinha quando estiver ligado.", keepAsk: "Músicas a guardar:", about1: "cerca de", wifi: "Use Wi-Fi se os seus dados forem limitados.", getting: "A guardar músicas", stopIt: "Parar", stCheck: "Ligue-se à internet para renovar", stPaused: "Não disponível onde está agora, ou em verificação", stEnded: "O prazo terminou. Ligue-se para renovar", account: "Conta", accS: "Para guardar músicas offline precisa de uma conta gratuita. Para ouvir online, nunca.", accWhy: "Guardamos o seu nome, e-mail e que músicas estão nos seus telefones. Os donos das músicas definem limites, e é assim que os respeitamos.", signUp: "Criar conta", signIn: "Iniciar sessão", haveAcc: "Já tenho conta", noAcc: "Preciso de uma conta", name: "Nome", email: "E-mail", pw: "Palavra-passe", pwS: "Pelo menos 10 caracteres", forgot: "Esqueceu a palavra-passe? Peça ao Barak um novo link.", signOut: "Terminar sessão", signOutS: "As músicas guardadas offline são removidas deste telefone.", phones: "Os seus telefones", thisPhone: "Este telefone", lastSeen: "Usado em", dropP: "Remover", delAcc: "Eliminar conta", delAccS: "A sua conta e todas as músicas guardadas offline são eliminadas. Não é possível desfazer. Escreva a palavra-passe para confirmar.", wait: "Aguarde…",
    er_net: "Sem ligação. Verifique a internet e tente novamente.", er_server: "Algo correu mal. Tente novamente.", er_signin: "A sessão terminou neste telefone. Inicie sessão para guardar músicas offline.", er_creds: "O e-mail ou a palavra-passe não está certo.", er_exists: "Este e-mail já tem conta. Inicie sessão.", er_password: "Escolha uma palavra-passe com pelo menos 10 caracteres, difícil de adivinhar.", er_email: "Verifique o endereço de e-mail.", er_name: "Escreva o seu nome.", er_busy: "Demasiadas tentativas. Aguarde um pouco e tente novamente.", er_territory: "Esta música não pode ser guardada offline no seu país.", er_not_allowed: "O dono não permitiu guardar esta música offline.", er_phones: "Esta música já está guardada em tantos telefones quantos o dono permite.", er_full: "Este telefone já tem o máximo de músicas. Remova algumas primeiro.", er_space: "Não há espaço suficiente neste telefone.", er_artist: "Esta conta partilha música no Barak. Peça ao Barak para a fechar.", home: "Início", search: "Pesquisar", library: "Biblioteca", am: "Bom dia", pm: "Boa tarde", eve: "Boa noite", recent: "Tocadas recentemente", fresh: "Músicas novas", albums: "Álbuns", artists: "Artistas", songs: "Músicas", all: "Todas as músicas",
    find: "Músicas, artistas ou álbuns", start: "Encontre um louvor", startSub: "Pesquise por música, artista ou álbum.", none: "Nada encontrado para", noneSub: "Verifique a ortografia ou tente o nome do artista.",
    emptyT: "As primeiras músicas estão a chegar", emptyS: "As músicas aparecem aqui assim que forem publicadas.", verse: "Cantai ao Senhor um cântico novo, cantai ao Senhor, toda a terra.", ref: "Salmos 96:1 (Almeida)",
    failT: "Não foi possível carregar a música", failS: "Verifique a ligação à internet e tente novamente.", retry: "Tentar novamente", loading: "A carregar músicas…", libEmpty: "As músicas que ouvir aparecem aqui", libSub: "Guardadas apenas neste telefone.",
    from: "A tocar de", next: "A seguir", play: "Tocar", pause: "Pausar", nextB: "Próxima música", prev: "Música anterior", shuffle: "Aleatório", repeat: "Repetir", close: "Fechar leitor", open: "Abrir leitor", back: "Voltar", seek: "Posição na música",
    noPlay: "Esta música não pode ser tocada agora.", noNet: "Sem ligação. Verifique a internet e tente novamente.", gone: "Esta página já não está disponível.", song1: "música", songN: "músicas", forArtists: "Para artistas e editoras", album: "Álbum", compilation: "Coletânea", fathers: "Cânticos dos Nossos Pais", oldRec: "Gravadas antes de 1926 e livres para todos partilharem. Gravações preservadas pela Biblioteca do Congresso (National Jukebox) e pelo Internet Archive.", single: "Single", ep: "EP", artist: "Artista", phone: "Neste telefone", add: "Adicionar músicas deste telefone", phoneSub: "Só você as pode ouvir. Nunca são enviadas.", remove: "Remover deste telefone", more: "Opções para", edit: "Detalhes da música", fTitle: "Título", fWho: "Artista", fAlb: "Álbum", photo: "Escolher uma foto", artistPic: "Foto do artista", artistPicSub: "Usada em todas as músicas deste artista que não têm foto própria.", noPic: "Não foi possível abrir essa foto.", tag: "Louvor e Adoração", today: "Versículo de hoje", findT: "Encontrar as músicas do telefone", findS: "Permita o acesso às suas músicas e todas aparecem aqui sozinhas. Nada é enviado.", findB: "Permitir acesso", looking: "À procura de músicas neste telefone…", noneT: "Ainda não há músicas neste telefone", noneS: "Descarregue ou copie músicas para o telefone e elas aparecem aqui sozinhas.", hide: "Ocultar nesta aplicação", hidden: "Mostrar músicas ocultas", about: "Barak (\u2068בָּרַךְ\u2069) é uma palavra hebraica que significa bendizer e ajoelhar-se. É a palavra usada em Salmos 103:1.", made: "Feito por UPSHIFTS", themes: "Temas", delete: "Eliminar", deletePhone: "Eliminar do telefone", deleted: "Eliminadas", forever: "O ficheiro é eliminado do telefone. Não é possível desfazer.", saved: "Guardado", same: "Deixar como está", editB: "Editar", hideB: "Ocultar", removeB: "Remover", all1: "Selecionar todas", hint: "Mantenha o dedo numa música para a editar ou eliminar.", done: "Concluir", save: "Guardar", cancel: "Cancelar", unknown: "Artista desconhecido", newest: "Recentes", az: "A–Z", byArtist: "Por artista", seeAll: "Ver todas", adding: "A adicionar músicas", added: "Adicionadas", dup: "Já adicionada", offline: "Está sem ligação. As músicas deste telefone continuam a tocar.", badFile: "Este ficheiro não é uma música que o telefone possa tocar.", noKeep: "Adicionada por agora. Não há espaço para a guardar.", lang: "Switch to English", other: "EN" }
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
  edit: "M16.500 3.500 20.500 7.500 8 20H4v-4zM15 7l2 2", bin: "M9 3h6l1 2h4v2H4V5h4zM5.500 8.500h13L17.500 21h-11z", hide: "M12 6c4.500 0 8 3 9.500 6a11 11 0 0 1-3 3.700l3 3-1.400 1.400L4 4l1.400-1.400 3.300 3.300A10 10 0 0 1 12 6m-6.700 1.900 3.200 3.200a3.600 3.600 0 0 0 4.500 4.500l2 2A10 10 0 0 1 12 18c-4.500 0-8-3-9.500-6a11 11 0 0 1 2.800-4.100",
  theme: "M12 3a9 9 0 0 0 0 18c1.300 0 2-.900 2-1.900 0-1.200-1-1.500-1-2.600 0-.900.700-1.500 1.700-1.500H17a4 4 0 0 0 4-4c0-4.500-4-8-9-8M6.800 12.500a1.400 1.400 0 1 1 0-2.800 1.400 1.400 0 0 1 0 2.800m3-4a1.400 1.400 0 1 1 0-2.800 1.400 1.400 0 0 1 0 2.800m4.600 0a1.400 1.400 0 1 1 0-2.800 1.400 1.400 0 0 1 0 2.800m3 4a1.400 1.400 0 1 1 0-2.800 1.400 1.400 0 0 1 0 2.800",
  plus: "M11 5h2v6h6v2h-6v6h-2v-6H5v-2h6z", more: "M10.500 4h3v3h-3zm0 6.500h3v3h-3zm0 6.500h3v3h-3z", photo: "M9 4h6l1.500 2.500H20a1 1 0 0 1 1 1V19a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V7.500a1 1 0 0 1 1-1h3.500zm3 4.500a4.500 4.500 0 1 0 0 9 4.500 4.500 0 0 0 0-9m0 2a2.500 2.500 0 1 1 0 5 2.500 2.500 0 0 1 0-5", close: "M6.400 5 12 10.600 17.600 5 19 6.400 13.400 12l5.600 5.600-1.400 1.400-5.600-5.600L6.400 19 5 17.600l5.600-5.600L5 6.400z",
  keep: "M11 3h2v9l3.500-3.500 1.400 1.400L12 15.900 6.100 9.900l1.400-1.400L11 12zM4 18h16v2H4z", kept: "M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20m-1.600 14.600-4.500-4.500 1.500-1.500 3 3 6.200-6.200 1.500 1.500z", user: "M12 3a4.500 4.500 0 1 0 0 9 4.500 4.500 0 0 0 0-9M3.500 21c0-4.500 3.800-7 8.500-7s8.500 2.500 8.500 7z",
  down: "M5.400 8 12 14.600 18.600 8 20 9.400l-8 8-8-8z", back: "M15.500 4 17 5.400 10.400 12l6.600 6.600-1.500 1.400-8-8z"
};
var NS = "http://www.w3.org/2000/svg";
function icon(n) { var s = document.createElementNS(NS, "svg"), p = document.createElementNS(NS, "path"); s.setAttribute("viewBox", "0 0 24 24"); s.setAttribute("class", "i"); s.setAttribute("aria-hidden", "true"); p.setAttribute("d", PATHS[n]); s.append(p); return s; }
function setIcon(btn, n, label) { btn.replaceChildren(icon(n)); if (label) btn.setAttribute("aria-label", label); }

// ---- pictures: the photo if there is one, else a scripture card ------------
// King James Version, and Almeida 1911 in today's spelling. Both are in the public domain.
var VERSES = [
  ["Ps", "Sl", "150:6", "Psalm", "Salmos", "Let every thing that hath breath praise the Lord.", "Tudo quanto tem fôlego louve ao Senhor.", /praise|louv|breath|folego/],
  ["Ps", "Sl", "100:2", "Psalm", "Salmos", "Serve the Lord with gladness: come before his presence with singing.", "Servi ao Senhor com alegria; e entrai diante dele com canto.", /sing|glad|cant/],
  ["Ps", "Sl", "27:1", "Psalm", "Salmos", "The Lord is my light and my salvation; whom shall I fear?", "O Senhor é a minha luz e a minha salvação; a quem temerei?", /fear|salva|medo|temer/],
  ["Ps", "Sl", "23:1", "Psalm", "Salmos", "The Lord is my shepherd; I shall not want.", "O Senhor é o meu pastor, nada me faltará.", /shepherd|pastor/],
  ["Ps", "Sl", "46:10", "Psalm", "Salmos", "Be still, and know that I am God.", "Aquietai-vos, e sabei que eu sou Deus.", /still|quiet|peace|paz/],
  ["Ps", "Sl", "95:1", "Psalm", "Salmos", "O come, let us sing unto the Lord.", "Vinde, cantemos ao Senhor.", /come|vinde|vem/],
  ["Ps", "Sl", "34:1", "Psalm", "Salmos", "I will bless the Lord at all times.", "Louvarei ao Senhor em todo o tempo.", /bless|bendi/],
  ["Ps", "Sl", "28:7", "Psalm", "Salmos", "The Lord is my strength and my shield.", "O Senhor é a minha força e o meu escudo.", /shield|trust|escudo|confi/],
  ["Ex", "Êx", "15:2", "Exodus", "Êxodo", "The Lord is my strength and song.", "O Senhor é a minha força, e o meu cântico.", /song|cantico/],
  ["Neh", "Ne", "8:10", "Nehemiah", "Neemias", "The joy of the Lord is your strength.", "A alegria do Senhor é a vossa força.", /joy|strength|alegri|forca/],
  ["1 Cor", "1 Co", "1:29", "1 Corinthians", "1 Coríntios", "That no flesh should glory in his presence.", "Para que nenhuma carne se glorie perante ele.", /flesh|presence|carne|presenca/],
  ["Phil", "Fp", "4:4", "Philippians", "Filipenses", "Rejoice in the Lord alway: and again I say, Rejoice.", "Regozijai-vos sempre no Senhor; outra vez digo, regozijai-vos.", /rejoic|happy|regozij|feliz/],
  ["Phil", "Fp", "4:13", "Philippians", "Filipenses", "I can do all things through Christ which strengtheneth me.", "Posso todas as coisas naquele que me fortalece.", /\bcan\b|posso/],
  ["John", "Jo", "8:12", "John", "João", "I am the light of the world.", "Eu sou a luz do mundo.", /light|world|\bluz\b|mundo/],
  ["Heb", "Hb", "13:8", "Hebrews", "Hebreus", "Jesus Christ the same yesterday, and to day, and for ever.", "Jesus Cristo é o mesmo ontem, e hoje, e eternamente.", /jesus|yeshua|christ|cristo|name|nome/],
  ["Rom", "Rm", "8:31", "Romans", "Romanos", "If God be for us, who can be against us?", "Se Deus é por nós, quem será contra nós?", /victor|battle|vitori|batalha/],
  ["Ps", "Sl", "136:1", "Psalm", "Salmos", "O give thanks unto the Lord; for he is good.", "Louvai ao Senhor, porque ele é bom.", /thank|good|mercy|grac|\bbom\b|obrigad/],
  ["Isa", "Is", "60:1", "Isaiah", "Isaías", "Arise, shine; for thy light is come.", "Levanta-te, esclarece, porque já vem a tua luz.", /arise|shine|glory|levanta|gloria/],
  ["Ps", "Sl", "118:24", "Psalm", "Salmos", "This is the day which the Lord hath made.", "Este é o dia que fez o Senhor.", /\bday\b|morning|\bdia\b|manha/],
  ["Rev", "Ap", "4:8", "Revelation", "Apocalipse", "Holy, holy, holy, Lord God Almighty.", "Santo, Santo, Santo é o Senhor Deus, o Todo-poderoso.", /holy|spirit|worship|santo|espirito|ador/],
  ["Ps", "Sl", "33:3", "Psalm", "Salmos", "Sing unto him a new song.", "Cantai-lhe um cântico novo.", /\bnew\b|nov[oa]\b/],
  ["Ps", "Sl", "100:1", "Psalm", "Salmos", "Make a joyful noise unto the Lord, all ye lands.", "Celebrai com júbilo ao Senhor, todas as terras.", /shout|noise|nation|jubilo|terra/],
  ["Ps", "Sl", "105:2", "Psalm", "Salmos", "Talk ye of all his wondrous works.", "Falai de todas as suas maravilhas.", /wonder|miracle|maravilh|milagre/],
  ["Matt", "Mt", "7:7", "Matthew", "Mateus", "Seek, and ye shall find.", "Buscai, e encontrareis.", /seek|find|pray|busc|ora[cr]/],
  ["Col", "Cl", "3:16", "Colossians", "Colossenses", "Let the word of Christ dwell in you richly.", "A palavra de Cristo habite em vós abundantemente.", /\bword\b|heart|palavra|coracao/],
  ["2 Tim", "2 Tm", "2:9", "2 Timothy", "2 Timóteo", "The word of God is not bound.", "A palavra de Deus não está presa.", /chain|free|bound|livre|cadeia/],
  ["Heb", "Hb", "13:15", "Hebrews", "Hebreus", "Let us offer the sacrifice of praise to God continually.", "Ofereçamos sempre por ele a Deus sacrifício de louvor.", /sacrifice|offer|sacrifici|ofer/],
  ["Ps", "Sl", "68:25", "Psalm", "Salmos", "The singers went before, the players on instruments followed after.", "Os cantores iam adiante, os tocadores de instrumentos atrás.", /choir|band|coro/],
  ["Ps", "Sl", "30:5", "Psalm", "Salmos", "Weeping may endure for a night, but joy cometh in the morning.", "O choro pode durar uma noite, mas a alegria vem pela manhã.", /morning|night|weep|tears|manha|noite|choro/],
  ["Ps", "Sl", "119:105", "Psalm", "Salmos", "Thy word is a lamp unto my feet, and a light unto my path.", "A tua palavra é uma lâmpada para os meus pés e uma luz para o meu caminho.", /lamp|path|\bway\b|guide|lampada|caminho/],
  ["Ps", "Sl", "103:1", "Psalm", "Salmos", "Bless the Lord, O my soul.", "Bendize, ó alma minha, ao Senhor.", /soul|bless|barak|alma|bendi/],
  ["Ps", "Sl", "95:6", "Psalm", "Salmos", "Let us kneel before the Lord our maker.", "Ajoelhemos diante do Senhor que nos criou.", /kneel|bow|surrender|ajoelh|prostr/],
  ["Ps", "Sl", "134:2", "Psalm", "Salmos", "Lift up your hands in the sanctuary, and bless the Lord.", "Levantai as vossas mãos no santuário, e bendizei ao Senhor.", /hands|lift|maos/],
  ["Ps", "Sl", "150:4", "Psalm", "Salmos", "Praise him with stringed instruments and organs.", "Louvai-o com instrumento de cordas e com órgãos.", /instrument|guitar|piano|danc/],
  ["Ps", "Sl", "145:4", "Psalm", "Salmos", "One generation shall praise thy works to another.", "Uma geração louvará as tuas obras à outra geração.", /generation|father|mother|geracao/]
];
function ref(v) { return v[lang === "pt" ? 4 : 3] + " " + v[2]; }
function words(v) { return v[lang === "pt" ? 6 : 5].replace(/-/g, "\u2011"); }
function at(short, n) { return VERSES.filter(function (v) { return v[0] === short && v[2] === n; })[0]; }
function line(short, n) { var v = at(short, n); return h("p", { cls: "vs" }, words(v), h("cite", null, ref(v))); }
// A verse that echoes the title when there is one, otherwise always the same verse for the same song.
function verseOf(id, not) {
  var name = fold((byId[id] || {}).title || (find(albums, id) || {}).name), all = VERSES.filter(function (v) { return v !== not; }), score = function (v) { return (name.match(new RegExp(v[7].source, "g")) || []).length; }, best = name ? Math.max.apply(null, all.map(score)) : 0, hits = best ? all.filter(function (v) { return score(v) === best; }) : [], from = hits.length ? hits : all;
  return from[(seed(id) >>> 5) % from.length];
}
function today() {
  var d = new Date(), v = VERSES[Math.floor((d - d.getTimezoneOffset() * 6e4) / 864e5) % VERSES.length], x = words(v), hr = d.getHours();
  return h("section", { cls: "page" }, h("p", { cls: "k" }, t(hr < 12 ? "am" : hr < 18 ? "pm" : "eve"), h("span", null, t("today"))), h("p", { cls: "w" }, h("span", { cls: "cap" }, x[0]), x.slice(1)), h("cite", null, ref(v)));
}
// ---- themes ----------------------------------------------------------------
// Colours live in index.html. Here: the name, its scripture, whether it is light, and the colours of the scripture cards.
var THEMES = {
  barak: { name: ["Barak", "Barak"], bg: "#06041a", verse: ["Ps", "Sl", "103:1", "Psalm", "Salmos", "Bless the Lord, O my soul.", "Bendize, ó alma minha, ao Senhor."], tones: ["#4a149c", "#13288f", "#0b4f9c", "#6a1b8f", "#241a7a", "#0a5f8a", "#7a2468", "#33209c"] },
  morning: { name: ["Morning", "Manhã"], bg: "#f1f4fb", light: true, band: true, verse: ["Ps", "Sl", "30:5", "Psalm", "Salmos", "Joy cometh in the morning.", "A alegria vem pela manhã."], tones: ["#2c3e50", "#9a4048", "#b2443f", "#4a4a66", "#74455a", "#34566e"] },
  pentecost: { name: ["Pentecost", "Pentecostes"], bg: "#1c0a30", verse: ["Acts", "At", "2:3", "Acts", "Atos", "Cloven tongues like as of fire.", "Línguas repartidas, como que de fogo."], tones: ["#9b0f68", "#b3202f", "#b0420c", "#5f1c8e", "#a5145c", "#7c2a6e"] },
  sinai: { name: ["Sinai", "Sinai"], bg: "#15151a", verse: ["Ex", "Êx", "24:17", "Exodus", "Êxodo", "Like devouring fire on the top of the mount.", "Como um fogo consumidor no cume do monte."], tones: ["#6b4526", "#8a4a1e", "#3a4250", "#75522e", "#4c3a42", "#5a3a22"] },
  city: { name: ["New Jerusalem", "Nova Jerusalém"], bg: "#e4eff9", light: true, verse: ["Rev", "Ap", "21:16", "Revelation", "Apocalipse", "The length and the breadth and the height of it are equal.", "O seu comprimento, largura e altura eram iguais."], tones: ["#0f4f8a", "#0b6f9e", "#1b3f73", "#a65300", "#0a7389", "#2d5aa8"] }
};
var theme = read("theme", "barak"); if (!THEMES[theme]) theme = "barak";
function dress() {
  var d = document.documentElement; d.dataset.theme = theme; d.toggleAttribute("data-light", !!THEMES[theme].light);
  document.querySelector("meta[name=theme-color]").content = THEMES[theme].bg;
}
dress();
var scenes = 0;
// Sinai: first light behind the mountain. New Jerusalem: a city as long as it is wide and high, so cubes.
function scene(k) {
  var out = "", id = "s" + (++scenes);
  if (k === "sinai") out = '<svg viewBox="0 0 400 330" preserveAspectRatio="xMidYMax slice"><defs><linearGradient id="' + id + 'a" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#241d2b"/><stop offset=".3" stop-color="#5b2a24"/><stop offset=".52" stop-color="#c4622a"/><stop offset=".66" stop-color="#f7bd6b"/></linearGradient><radialGradient id="' + id + 'b"><stop offset="0" stop-color="#fff6d8"/><stop offset=".22" stop-color="#ffd98a" stop-opacity=".9"/><stop offset="1" stop-color="#ff9a3d" stop-opacity="0"/></radialGradient><linearGradient id="' + id + 'c" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#15151a" stop-opacity="0"/><stop offset="1" stop-color="#15151a"/></linearGradient></defs><rect width="400" height="330" fill="url(#' + id + 'a)"/><g fill="#ffcf9a" opacity=".16"><ellipse cx="90" cy="92" rx="120" ry="9"/><ellipse cx="310" cy="112" rx="130" ry="7"/><ellipse cx="200" cy="132" rx="170" ry="5"/></g><circle cx="262" cy="150" r="120" fill="url(#' + id + 'b)"/><path fill="#a4502b" d="M0 196 48 172l40 14 52-30 46 22 34-14 60 26 52-20 68 26v140H0z"/><path fill="#6a3322" d="M0 226l60-30 34 12 42-26 40 18 52-38 24-26 12-12 14 14 18 8 34 38 38 12 32 20v120H0z"/><path fill="#3a2320" d="M0 240l74-22 60 20 66-26 70 24 60-18 70 22v90H0z"/><path fill="#1d1a1d" d="M0 262l90-14 90 16 110-18 110 18v66H0z"/><rect y="230" width="400" height="100" fill="url(#' + id + 'c)"/></svg>';
  if (k === "city") {
    var cube = function (x, y, z, turn, c) { return '<g transform="translate(' + x + " " + y + ") rotate(" + turn + ") scale(" + z + ')"><path fill="' + c[0] + '" d="M0-10 8.700-5 0 0-8.700-5z"/><path fill="' + c[1] + '" d="M-8.700-5 0 0V10L-8.700 5z"/><path fill="' + c[2] + '" d="M8.700-5 0 0V10L8.700 5z"/></g>'; }, sky = ["#a9ecff", "#35b6ee", "#1677bd"], gold = ["#ffdc92", "#ffab2e", "#e87806"];
    out = '<svg viewBox="0 0 400 440" preserveAspectRatio="xMidYMin slice"><defs><linearGradient id="' + id + 'a" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#8fc4ea"/><stop offset=".55" stop-color="#c5dff3"/><stop offset="1" stop-color="#e4eff9"/></linearGradient></defs><rect width="400" height="440" fill="url(#' + id + 'a)"/>' + cube(332, 122, 5.200, 12, sky) + cube(244, 104, 2.400, -14, gold) + cube(66, 132, 3.800, -10, gold) + cube(148, 114, 1.700, 20, sky) + cube(392, 236, 3.600, -18, gold) + cube(6, 262, 4.200, 14, sky) + cube(372, 330, 2.200, 24, sky) + "</svg>";
  }
  if (!out) return null;
  var el = h("div", { cls: "scene", "aria-hidden": "true" }); el.innerHTML = out; return el; // fixed drawings, no outside text
}
function pickTheme() {
  var grid = h("div", { cls: "themes" }), pt = lang === "pt" ? 1 : 0;
  Object.keys(THEMES).forEach(function (k) {
    var x = THEMES[k], v = x.verse;
    grid.append(h("button", { "aria-pressed": String(k === theme), on: function () {
      theme = k; save("theme", k); dress(); route(); paintFull(); paint();
      grid.querySelectorAll("button").forEach(function (b) { b.setAttribute("aria-pressed", "false"); }); this.setAttribute("aria-pressed", "true");
    } }, h("span", { cls: "tp", "data-theme": k, style: "--t1:" + x.tones[1], "aria-hidden": "true" }, h("i", { cls: "p0" }), h("i", { cls: "p1" }), h("i", { cls: "p2" }), h("i", { cls: "p3" }), h("i", { cls: "p5" }), h("i", { cls: "p4" })), h("b", null, x.name[pt]), h("span", { cls: "vs" }, v[5 + pt], h("cite", null, ref(v)))));
  });
  sheet(t("themes"), function (dlg) { dlg.append(grid, h("div", { cls: "two" }, h("button", { cls: "btn", on: function () { dlg.close(); } }, t("done")))); });
}
function themeBtn() { return h("button", { cls: "lang p", "aria-label": t("themes"), on: pickTheme }, icon("theme")); }
// The clock and battery icons need to be dark on a light screen and light on a dark one.
var lastBars = "";
function bars() {
  var x = THEMES[theme], open = $("full").classList.contains("up"), top = scrollY < 24; $("bar").classList.toggle("on", !top && !open);
  var o = { do: "bars", dark: !!x.light && !open && !(x.band && top && shown === "#/"), bg: x.bg }, j = JSON.stringify(o);
  if (phone && j !== lastBars) { lastBars = j; tell(o); }
}
function seed(id) { var n = 2166136261, i; for (i = 0; i < id.length; i++) n = Math.imul(n ^ id.charCodeAt(i), 16777619); return n >>> 0; }
var covers = {}; // item id -> { url, color }
function art(id, cls) {
  var box = h("span", { cls: "art" + (cls ? " " + cls : ""), "aria-hidden": "true" });
  if (covers[id]) { var im = h("img", { src: covers[id].url, alt: "", loading: "lazy", decoding: "async" }); im.addEventListener("error", function () { im.replaceWith(plain(id, cls)); }); box.append(im); } else box.append(plain(id, cls));
  return box;
}
function plain(id, cls) {
  var n = seed(id), a = cls === "round" && find(artists, id), el = h("span", { cls: "sc", style: "--c:" + THEMES[theme].tones[n % THEMES[theme].tones.length] });
  if (a) { el.append(h("span", { cls: "ini" }, a.name.replace(new RegExp("^(?:" + TITLES + "\\b\\.?\\s+)+(?=\\S)", "i"), "").split(/\s+/).slice(0, 2).map(function (w) { return Array.from(w)[0].toUpperCase(); }).join(""))); return el; }
  var v = verseOf(id), text = words(v);
  el.append(h("span", { cls: "v" + (text.length > 44 ? " lng" : "") }, text), h("span", { cls: "r" }, ref(v)), h("span", { cls: "s" }, h("i", null, v[lang === "pt" ? 1 : 0]), v[2]));
  return el;
}
function tint(id) { if (covers[id]) return "color-mix(in srgb," + covers[id].color + " 55%,var(--deep))"; return "color-mix(in srgb," + THEMES[theme].tones[seed(id) % THEMES[theme].tones.length] + " 80%,var(--deep))"; }

// ---- catalogue -------------------------------------------------------------
var songs = [], byId = {}, albums = [], artists = [], state = "loading", away = false;
addEventListener("online", function () { if (away || state === "failed") load(); });
function load() {
  state = "loading"; route();
  // The server works out the country and returns only songs cleared for it.
  fetch("/catalogue").then(function (r) { if (!r.ok) throw 0; return r.json(); }).then(function (rows) {
    songs = rows; away = false; covers = {}; build(); hold();
    state = "ready"; route(); if (waiting) restore(waiting);
  }).catch(function () {
    // Without internet, the songs kept on this phone are the catalogue.
    var rows = phone ? read("kept", []) : []; if (kept) rows = rows.filter(function (s) { return keptBy[s.id]; });
    if (rows.length) { songs = rows; away = true; covers = {}; build(); state = "ready"; route(); if (waiting) restore(waiting); } else { state = "failed"; route(); }
  });
}
// Groups everything, published songs and the listener's own, by artist and album.
function build() {
  var al = {}, ar = {}, names = {}; byId = {}; albums = []; artists = [];
  songs.concat(local).forEach(function (s) {
    byId[s.id] = s; var c = blobs[s.id], k, who;
    if (s.local) {
      who = s.who && leadName(s.who); k = s.who && artistKey(s.who);
      s.artist = k ? { id: names[k] || "p" + seed(k).toString(36), stage_name: s.who } : null;
      s.album = s.alb ? { id: "a" + seed((s.aa ? artistKey(s.aa) : k) + "|" + fold(s.alb)).toString(36), title: s.alb, release_type: "album" } : null;
      if (c && !c.cover && c.phone) c.art = c.phone;
      if (c && (c.cover || c.phone)) { c.art = c.art || { url: URL.createObjectURL(c.cover), color: c.color }; covers[s.id] = c.art; if (s.album && !covers[s.album.id]) covers[s.album.id] = c.art; if (s.artist && !covers[s.artist.id]) covers[s.artist.id] = c.art; }
    } else if (s.artist) { who = s.artist.stage_name; k = artistKey(who); names[k] = names[k] || s.artist.id; }
    if (s.artist) { if (!ar[s.artist.id]) { ar[s.artist.id] = { id: s.artist.id, name: who, songs: [] }; artists.push(ar[s.artist.id]); } ar[s.artist.id].songs.push(s); }
    if (s.album) { if (!al[s.album.id]) { al[s.album.id] = { id: s.album.id, name: s.album.title, type: s.album.release_type, date: s.album.release_date, by: s.local ? s.aa || who : by(s), songs: [] }; albums.push(al[s.album.id]); } al[s.album.id].songs.push(s); }
  });
  // A photo chosen for the artist wins; otherwise any photo from their songs. Songs and albums without one share it.
  artists.forEach(function (a) { var p = pics[artistKey(a.name)]; if (p) covers[a.id] = p; });
  songs.concat(local).forEach(function (s) { var c = s.artist && covers[s.artist.id]; if (s.album && !covers[s.album.id] && c) covers[s.album.id] = c; c = s.album && covers[s.album.id] || c; if (!covers[s.id] && c) covers[s.id] = c; });
  // Spellings differ between files ("SINACH", "Sinach"), so each artist gets the one used most.
  artists.forEach(function (a) { var n = {}; a.songs.forEach(function (s) { if (!s.local) n[a.name] = Infinity; else { var w = leadName(s.who); n[w] = (n[w] || 0) + 1; } }); Object.keys(n).forEach(function (w) { if (n[w] > n[a.name]) a.name = w; }); });
  albums.forEach(function (a) { if (a.type === "compilation") a.by = ""; a.songs.sort(function (x, y) { return (x.disc_no || 1) - (y.disc_no || 1) || (x.track_no || 0) - (y.track_no || 0); }); });
}
function by(s) { return s.artist ? s.artist.stage_name : s.local ? t("unknown") : ""; }
function coverId(s) { return covers[s.id] || !s.album || s.album.release_type === "compilation" ? s.id : s.album.id; }
function clock(sec) { sec = Math.max(0, Math.floor(sec || 0)); return Math.floor(sec / 60) + ":" + ("0" + sec % 60).slice(-2); }
function count(n) { return n + " " + t(n === 1 ? "song1" : "songN"); }
function typeName(a) { return TEXT[lang][a.type] || t("album"); }

// ---- song details: read from inside the file, or worked out from its name ----
function chars(b) { return String.fromCharCode.apply(null, b); }
function decode(b, enc) { var s; try { s = new TextDecoder(enc).decode(b); } catch (e) { s = ""; } return s; }
function slice(file, a, z) { return file.slice(a, z).arrayBuffer().then(function (x) { return new Uint8Array(x); }); }
function n32(b, i) { return ((b[i] << 24) | (b[i + 1] << 16) | (b[i + 2] << 8) | b[i + 3]) >>> 0; }
function n7(b, i) { return (b[i] << 21) | (b[i + 1] << 14) | (b[i + 2] << 7) | b[i + 3]; }
function id3Text(b, enc) {
  if (enc === 1) return b[0] === 0xfe && b[1] === 0xff ? decode(b.subarray(2), "utf-16be") : decode(b[0] === 0xff && b[1] === 0xfe ? b.subarray(2) : b, "utf-16le");
  if (enc === 2) return decode(b, "utf-16be");
  if (enc === 3) return decode(b, "utf-8");
  try { return new TextDecoder("utf-8", { fatal: true }).decode(b); } catch (e) { return decode(b, "windows-1252"); } // many files mislabel UTF-8
}
function unsync(b) { var o = new Uint8Array(b.length), n = 0, i; for (i = 0; i < b.length; i++) { o[n++] = b[i]; if (b[i] === 0xff && b[i + 1] === 0) i++; } return o.subarray(0, n); }
function readId3(file, head) {
  var ver = head[3], whole = head[5] & 0x80;
  return slice(file, 10, 10 + Math.min(n7(head, 6), 24e6)).then(function (b) {
    var out = {}, i = 0, h2 = ver === 2, names = { TIT2: "title", TT2: "title", TPE1: "who", TP1: "who", TPE2: "aa", TP2: "aa", TALB: "alb", TAL: "alb", TRCK: "no", TRK: "no" };
    if (whole && ver < 4) b = unsync(b);
    if (head[5] & 0x40 && !h2) i = ver === 4 ? n7(b, 0) : n32(b, 0) + 4;
    while (i + (h2 ? 6 : 10) < b.length && b[i]) {
      var id = chars(b.subarray(i, i + (h2 ? 3 : 4))), size = h2 ? (b[i + 3] << 16) | (b[i + 4] << 8) | b[i + 5] : ver === 4 ? n7(b, i + 4) : n32(b, i + 4), fl = h2 ? 0 : b[i + 9];
      i += h2 ? 6 : 10; if (!size || i + size > b.length) break;
      var d = b.subarray(i, i + size); i += size;
      if (ver === 4) { if (fl & 12) continue; if (fl & 1) d = d.subarray(4); if (fl & 2) d = unsync(d); } else if (fl & 0xc0) continue;
      if (names[id]) { if (!out[names[id]]) out[names[id]] = id3Text(d.subarray(1), d[0]).split("\0").filter(Boolean).join(", "); }
      else if (id === "APIC" || id === "PIC") {
        var p = 1, enc = d[0], mime = "image/jpeg", kind;
        if (h2) { if (chars(d.subarray(1, 4)) === "PNG") mime = "image/png"; p = 4; } else { while (d[p]) p++; mime = chars(d.subarray(1, p)) || mime; p++; }
        kind = d[p++];
        if (enc === 1 || enc === 2) { while (p + 1 < d.length && (d[p] || d[p + 1])) p += 2; p += 2; } else { while (p < d.length && d[p]) p++; p++; }
        if (p < d.length && mime !== "-->" && (!out.pic || kind === 3)) out.pic = new Blob([d.slice(p)], { type: mime.indexOf("/") > 0 ? mime : "image/jpeg" });
      }
    }
    return out;
  });
}
function readMp4(file) {
  function top(at) { return at + 16 > file.size ? Promise.resolve(null) : slice(file, at, at + 16).then(function (b) { var n = n32(b, 0), hd = 8; if (n === 1) { n = n32(b, 8) * 4294967296 + n32(b, 12); hd = 16; } if (n === 0) n = file.size - at; if (n < 8) return null; return chars(b.subarray(4, 8)) === "moov" ? slice(file, at + hd, at + Math.min(n, 48e6)) : top(at + n); }); }
  function box(b, name) { for (var i = 0, n; i + 8 <= b.length; i += n) { n = n32(b, i); if (n < 8) return null; if (chars(b.subarray(i + 4, i + 8)) === name) return b.subarray(i + 8, i + n); } return null; }
  return top(0).then(function (b) {
    var out = {}, names = { "\xa9nam": "title", "\xa9ART": "who", aART: "aa", "\xa9alb": "alb" }, i, n;
    b = b && box(b, "udta"); b = b && box(b, "meta"); b = b && box(b.subarray(4), "ilst"); if (!b) return out;
    for (i = 0; i + 8 <= b.length; i += n) {
      n = n32(b, i); if (n < 8) break;
      var id = chars(b.subarray(i + 4, i + 8)), d = box(b.subarray(i + 8, i + n), "data"); if (!d) continue;
      if (names[id]) out[names[id]] = decode(d.subarray(8), "utf-8"); else if (id === "trkn") out.no = String((d[10] << 8) | d[11]); else if (id === "covr") out.pic = new Blob([d.slice(8)], { type: d[3] === 14 ? "image/png" : "image/jpeg" });
    }
    return out;
  });
}
function readFlac(file) {
  var out = {}, names = { TITLE: "title", ARTIST: "who", ALBUMARTIST: "aa", ALBUM: "alb", TRACKNUMBER: "no" };
  function le(b, i) { return b[i] | (b[i + 1] << 8) | (b[i + 2] << 16) | (b[i + 3] << 24); }
  function next(at) {
    return slice(file, at, at + 4).then(function (h) {
      if (h.length < 4) return out; var type = h[0] & 127, n = (h[1] << 16) | (h[2] << 8) | h[3], last = h[0] & 128;
      return (type === 4 || type === 6 ? slice(file, at + 4, at + 4 + n) : Promise.resolve(null)).then(function (b) {
        if (b && type === 4) { for (var i = 4 + le(b, 0), c = le(b, i), k; c-- > 0 && i < b.length;) { i += 4; k = le(b, i); var s = decode(b.subarray(i + 4, i + 4 + k), "utf-8"), e = s.indexOf("="), nm = names[s.slice(0, e).toUpperCase()]; i += k; if (nm && !out[nm]) out[nm] = s.slice(e + 1); } }
        if (b && type === 6) { var m = n32(b, 4), q = 8 + m, dl = n32(b, q); q += 4 + dl + 16; if (!out.pic || n32(b, 0) === 3) out.pic = new Blob([b.slice(q + 4, q + 4 + n32(b, q))], { type: chars(b.subarray(8, 8 + m)) }); }
        return last ? out : next(at + 4 + n);
      });
    });
  }
  return next(4);
}
function readTags(file) {
  return slice(file, 0, 12).then(function (h) {
    if (chars(h.subarray(0, 3)) === "ID3") return readId3(file, h);
    if (chars(h.subarray(4, 8)) === "ftyp") return readMp4(file);
    if (chars(h.subarray(0, 4)) === "fLaC") return readFlac(file);
    return {};
  }).then(function (o) {
    if (o.title || file.size < 128) return o;
    return slice(file, file.size - 128, file.size).then(function (b) { // the old 1990s tag at the end of a file
      if (chars(b.subarray(0, 3)) !== "TAG") return o;
      function f(a, z) { return decode(b.subarray(a, z), "windows-1252").split("\0")[0].trim(); }
      o.title = f(3, 33); o.who = o.who || f(33, 63); o.alb = o.alb || f(63, 93); return o;
    });
  }).catch(function () { return {}; });
}
var TITLES = "(?:min|minister|mins|pastor|pst|ps|apostle|apst|prophet|prophetess|evang|evangelist|bishop|rev|reverend|dr|sis|sister|bro|brother|mama|papa|dunsin|umfundisi|mfundisi|pr)";
// Takes out download-site names and labels such as "(Official Video)".
function tidy(s) {
  s = String(s || "").replace(/[\0-\x1f]+/g, " ").replace(/(?:https?:\/\/)?(?:www\.)?[a-z0-9-]+(?:\.[a-z0-9-]+)*\.(?:com|net|org|info|tv|fm|ng|co\.za|co\.zw|co\.ke|co\.mz)(?:\.[a-z]{2})?\b/gi, " ")
    .replace(/[([{][^)\]}]*\b(?:official|video|audio|lyrics?|visuali[sz]er|download|mp3|m4a|hd|4k|\d+\s?kbps)\b[^)\]}]*[)\]}]/gi, " ").replace(/\b(?:official\s+(?:music\s+)?(?:video|audio)|lyrics?\s+video|mp3\s+download|free\s+download|\d+\s?kbps)\b/gi, " ")
    .replace(/[([{]\s*[)\]}]/g, " ").replace(/\s+/g, " ").replace(/^[\s\-–—|｜_:,.]+|[\s\-–—|｜_:,]+$/g, "");
  if (s.length > 6 && !/[a-zà-ÿ]/.test(s)) s = s.toLowerCase().replace(/(^|[\s(\-"'.])([a-zà-ÿ])/g, function (m, a, c, i) { return a === "'" && i ? m : a + c.toUpperCase(); }).replace(/ (A|An|The|Of|In|On|To|And|For|De|Da|Do|E|Ft|Feat)(?= )/g, function (m) { return m.toLowerCase(); });
  return s;
}
function unknownName(s) { return !s || /^(?:<?unknown>?(?: artist| album)?|various artists?|artist|album|track ?\d*|audio ?track ?\d*|untitled)$/i.test(s); }
function leadName(s) { return s.split(/\s*(?:,|;|\/|\(?\b(?:ft|feat|featuring|with)\b\.?)\s*/i)[0].trim() || s; }
function artistKey(s) { var k = fold(leadName(s)).replace(new RegExp("^(?:" + TITLES + "\\b\\.?\\s*)+(?=\\S)"), "").replace(/[^\p{L}\p{N}]+/gu, ""); return k || fold(s); }
function guess(name) {
  var s = name.replace(/\.[a-z0-9]{2,4}$/i, "").replace(/^[0-9a-f]{8}-(?=\S)/, "").replace(/_+/g, " ").replace(/^\s*\d{1,3}\s*[.)-]\s+/, "").replace(/\s*\(\d{1,2}\)\s*$/, "").trim();
  var parts = s.split(/\s+[-–—]\s+|\s*[|｜]\s*/).map(tidy).filter(function (x) { return x && !/^(?:new sound|live|worship|gospel music|latest)$/i.test(x); }), bar = /[|｜]/.test(s), at = -1, m, known = {};
  local.forEach(function (x) { if (x.who) known[artistKey(x.who)] = leadName(x.who); }); songs.forEach(function (x) { if (x.artist) known[artistKey(x.artist.stage_name)] = x.artist.stage_name; });
  if (!parts.length) return { title: tidy(s) || s || "?" };
  if (parts.length > 1) {
    parts.forEach(function (p, i) { if (at < 0 && (known[artistKey(p)] || new RegExp("^" + TITLES + "\\b\\.?\\s", "i").test(p))) at = i; });
    if (at < 0) at = bar ? parts.length - 1 : 0;
    var who = parts.splice(at, 1)[0]; return { title: parts[0], who: who };
  }
  s = parts[0];
  if ((m = s.match(/^(.{2,}?)\s+by\s+(\S.*)$/i)) && (known[artistKey(m[2])] || new RegExp("^" + TITLES + "\\b", "i").test(m[2]))) return { title: m[1], who: m[2] };
  if ((m = s.match(new RegExp("^(.{3,}?)\\s+(" + TITLES + "(?:\\.|\\b)\\s*\\S+.*)$", "i"))) && /\./.test(m[2].slice(0, 7)) || m && /^(?:minister|pastor|apostle|prophet|prophetess|evangelist|bishop)\s/i.test(m[2])) return { title: tidy(m[1].replace(/\s+new sound$/i, "")), who: m[2] };
  var hit = Object.keys(known).filter(function (k) { return k.length > 4; }).map(function (k) { return known[k]; }).filter(function (n) { var a = fold(s), b = fold(n); return a.length > b.length + 2 && (a.slice(-b.length - 1) === " " + b || a.slice(0, b.length + 1) === b + " "); })[0];
  if (hit) return { title: tidy(fold(s).slice(-hit.length) === fold(hit) ? s.slice(0, -hit.length) : s.slice(hit.length)), who: hit };
  return { title: s };
}
// A small square copy of the photo, so a big library stays light, plus its average colour for the player.
function shrink(pic) {
  if (!pic) return Promise.resolve(null);
  return createImageBitmap(pic).then(function (b) {
    var side = Math.min(b.width, b.height), n = Math.min(side, 640), c = document.createElement("canvas"), x = c.getContext("2d"); c.width = c.height = n;
    x.drawImage(b, (b.width - side) / 2, (b.height - side) / 2, side, side, 0, 0, n, n);
    return new Promise(function (ok) { c.toBlob(ok, "image/jpeg", 0.85); }).then(function (blob) {
      var d = document.createElement("canvas"), y = d.getContext("2d"), q; d.width = d.height = 1; y.imageSmoothingQuality = "high"; y.drawImage(c, 0, 0, 1, 1); q = y.getImageData(0, 0, 1, 1).data;
      return blob && { blob: blob, color: "rgb(" + q[0] + "," + q[1] + "," + q[2] + ")" };
    });
  }).catch(function () { return null; });
}
// Cleans up what the file says, and fills the gaps from its name.
function settle(g, name) {
    var f = guess(name), o = { title: tidy(g.title), who: tidy(g.who), alb: tidy(g.alb), aa: tidy(g.aa), no: parseInt(g.no, 10) || 0 };
    if (unknownName(o.who)) o.who = unknownName(o.aa) ? "" : o.aa;
    if (unknownName(o.title)) o.title = "";
    if (!o.title) { o.title = f.title; o.who = o.who || f.who || ""; }
    else if (!o.who) { var t2 = guess(o.title); o.who = t2.who || f.who || ""; if (t2.who) o.title = t2.title; }
    if (unknownName(o.alb)) o.alb = ""; if (unknownName(o.aa)) o.aa = "";
    return o;
}
function details(file, name) {
  return readTags(file).then(function (g) {
    var o = settle(g, name || file.name || "?");
    return shrink(g.pic).then(function (p) { o.cover = p && p.blob; o.color = p && p.color; return o; });
  }).catch(function () { return { title: tidy((name || file.name || "?").replace(/\.[a-z0-9]{2,4}$/i, "")) || "?", who: "", alb: "", aa: "", no: 0 }; });
}

// ---- the listener's own files: kept in this browser only, never uploaded ----
var local = [], blobs = {}, pics = {}; // pics: photos chosen for an artist
function store(mode, fn) {
  return new Promise(function (ok, no) {
    var o = indexedDB.open("gw-phone", 1);
    o.onupgradeneeded = function () { o.result.createObjectStore("songs", { keyPath: "id" }); };
    o.onerror = function () { no(o.error); };
    o.onsuccess = function () { var x = o.result.transaction("songs", mode), q = fn(x.objectStore("songs")); x.oncomplete = function () { o.result.close(); ok(q.result); }; x.onerror = x.onabort = function () { o.result.close(); no(x.error); }; };
  });
}
function fill(s, f) { s.title = f.title; s.who = f.who || ""; s.alb = f.alb || ""; s.aa = f.aa || ""; s.track_no = f.no || 0; blobs[s.id].cover = f.cover; blobs[s.id].color = f.color; blobs[s.id].art = null; delete covers[s.id]; }
function keepLocal(f) { var s = { id: f.id, duration_ms: f.ms, at: f.at, local: true }; blobs[s.id] = { file: f.file, rec: f }; fill(s, f); local.push(s); return s; }
// ---- the Android app's link to the phone's own music and player ----
// Only the app offers window.PhoneMusic. Without it (a browser), songs are picked by hand and played by the page.
var phone = window.PhoneMusic || null, phoneState = phone ? "looking" : null, edits = {}, found = [], heard = { at: 0, time: 0, len: 0 }, sentQueue = null, waiting = null, gone = 0, phoneDelete = null;
// Room for the clock at the top and the gesture bar at the bottom, as the phone reports it.
function edges(e) { if (e) { document.documentElement.style.setProperty("--st", e[0] + "px"); document.documentElement.style.setProperty("--sb", e[1] + "px"); } }
if (phone) edges(read("edges", null));
function tell(o) { phone.postMessage(JSON.stringify(o)); }
function takeSongs() {
  var had = {}; local.forEach(function (s) { had[s.id] = s; }); gone = 0; local = [];
  found.forEach(function (f) {
    var e = edits[f.id], old = had[f.id]; if (e && e.hidden) { gone++; return; }
    var rec = Object.assign({ id: f.id, ms: f.ms, at: f.at }, settle({ title: f.title, who: f.who, alb: f.alb, aa: f.aa, no: f.no }, f.name), e || {}), s;
    if (old) { s = old; blobs[s.id].rec = rec; fill(s, rec); local.push(s); } else s = keepLocal(rec);
    blobs[s.id].phone = f.art ? { url: "/__art/" + f.id + "?" + f.ver, color: f.art } : null;
  });
  refresh();
}
function onPhone(m) {
  if (m.type === "songs") { found = m.songs; phoneDelete = m.delete || null; phoneState = "ready"; takeSongs(); if (waiting) restore(waiting); else if (!queue.length) tell({ do: "state" }); }
  else if (m.type === "deleted") { unpick(); erased(m.ids); }
  else if (m.type === "edges") { save("edges", [m.top, m.bottom]); edges([m.top, m.bottom]); }
  else if (m.type === "denied") { phoneState = "denied"; found = []; takeSongs(); }
  else if (m.type === "art") { found.forEach(function (f) { if (m.art[f.id]) { f.art = m.art[f.id]; if (blobs[f.id]) blobs[f.id].phone = { url: "/__art/" + f.id + "?" + f.ver, color: f.art }; } }); refresh(); }
  else if (m.type === "state") {
    if (m.ids && !queue.length) { waiting = m; restore(m); return; }
    if (m.ids || !queue.length) return;
    var s = queue[m.index]; if (!s || s.id !== m.id) return;
    if (m.index !== pos) { pos = m.index; paintFull(); remember(s); }
    want = m.playing; busy = m.busy; heard = { at: Date.now(), time: m.time / 1000, len: m.len / 1000 }; paint();
    if (m.error) toast(m.error === "net" ? t("noNet") : t("noPlay"));
  } else if (m.type === "offline") onKept(m);
  else if (m.type === "phones") onPhones(m);
  else if (m.type === "empty") { sentQueue = null; open(clockNow()); }
}
// After the screen was closed while music kept playing, pick the queue up where the phone's player is.
function restore(m) {
  var q = m.ids.map(function (id) { return byId[id]; }); if (!q.length) { waiting = null; return; }
  if (q.indexOf(undefined) >= 0) return; // published songs may still be loading
  waiting = null; queue = q; base = q.slice(); sentQueue = queue; pos = m.index; fromName = t("tag"); repeat = m.repeat; want = m.playing; busy = m.busy; heard = { at: Date.now(), time: m.time / 1000, len: m.len / 1000 }; paintFull(); paint();
}
function remember(s) { save("recent", [s.id].concat(read("recent", []).filter(function (x) { return x !== s.id; })).slice(0, 50)); }
function item(s) { return { id: s.id, title: s.title, who: by(s), alb: s.album ? s.album.title : "" }; }
function clockNow() { return phone ? heard.time + (want && !busy ? (Date.now() - heard.at) / 1000 : 0) : au.currentTime || 0; }
function access() {
  if (phoneState === "denied") return h("section", { cls: "ask" }, h("h2", null, t("findT")), h("p", null, t("findS")), h("button", { cls: "btn", on: function () { tell({ do: "scan", ask: true }); } }, t("findB")));
  if (phoneState === "looking") return h("p", { cls: "sub", role: "status" }, t("looking"));
  return null;
}

function localUrl(id) { var b = blobs[id]; return b && (b.url = b.url || URL.createObjectURL(b.file)); }
function loadLocal() {
  return store("readonly", function (o) { return o.getAll(); }).then(function (a) {
    a = a.filter(function (f) { if (f.kind === "edit") { edits[f.id] = f; return false; } if (f.kind !== "artist") return true; pics[f.key] = { url: URL.createObjectURL(f.cover), color: f.color }; return false; });
    if (phone) return;
    a.sort(function (x, y) { return y.at - x.at; }).forEach(keepLocal); covers = {}; build(); route(); if (!a.length) return;
    // Songs added before the app could read details get theirs now.
    var old = a.filter(function (f) { return f.v !== 2; }), chain = Promise.resolve();
    old.forEach(function (f) { chain = chain.then(function () { return details(f.file, f.file.name || f.title); }).then(function (d) { return change(byId[f.id], d); }); });
    if (old.length) return chain.then(function () { refresh(); });
  }).catch(function () {});
}
function change(s, d) {
  if (s && phone) { var e = edits[s.id] = Object.assign(edits[s.id] || { id: s.id, kind: "edit" }, d); fill(s, Object.assign(blobs[s.id].rec, d)); return store("readwrite", function (o) { return o.put(e); }).catch(function () { toast(t("noKeep")); }); }
  if (!s) return; var f = Object.assign(blobs[s.id].rec, d, { v: 2 }); fill(s, f); return store("readwrite", function (o) { return o.put(f); }).catch(function () { toast(t("noKeep")); });
}
function setArtistPic(name, file) {
  return shrink(file).then(function (p) {
    if (!p) { toast(t("noPic")); return; }
    var k = artistKey(name); pics[k] = { url: URL.createObjectURL(p.blob), color: p.color }; refresh();
    return store("readwrite", function (o) { return o.put({ id: "artist-" + k, kind: "artist", key: k, cover: p.blob, color: p.color }); }).catch(function () { toast(t("noKeep")); });
  });
}
function refresh() { covers = {}; build(); route(); paintFull(); paint(); }
function measure(file) {
  return new Promise(function (ok, no) { var a = document.createElement("audio"), u = URL.createObjectURL(file); function end(f, v) { URL.revokeObjectURL(u); f(v); } a.preload = "metadata"; a.onloadedmetadata = function () { end(ok, isFinite(a.duration) ? Math.round(a.duration * 1000) : 0); }; a.onerror = function () { end(no); }; a.src = u; });
}
function addFiles(files) {
  var full = false, bad = 0, dup = 0, n = 0, now = Date.now(), chain = Promise.resolve(), total = files.length;
  [].slice.call(files).forEach(function (file, i) {
    chain = chain.then(function () {
      if (total > 1) toast(t("adding") + ": " + (i + 1) + " / " + total);
      if (local.some(function (s) { var f = blobs[s.id].file; return f.size === file.size && (f.name || "") === file.name; })) { dup++; return; }
      return measure(file).then(function (ms) {
        return details(file).then(function (d) {
          var rec = Object.assign({ id: "phone-" + now + "-" + i, ms: ms, at: now - i, file: file, v: 2 }, d);
          keepLocal(rec); local.splice(n++, 0, local.pop());
          return store("readwrite", function (o) { return o.put(rec); }).catch(function () { full = true; });
        });
      }, function () { bad++; });
    });
  });
  chain.then(function () {
    if (navigator.storage && navigator.storage.persist) navigator.storage.persist().catch(function () {});
    refresh();
    toast(bad && !n ? t("badFile") : full ? t("noKeep") : n ? t("added") + ": " + count(n) : t("dup"));
  });
}
// Songs leaving the list: the player moves on to the next one that stays.
function leaveQueue(ids) {
  function stays(x) { return ids.indexOf(x.id) < 0; }
  var c = cur(), next = queue.slice(pos + 1).filter(stays)[0]; if (!c) return;
  queue = queue.filter(stays); base = base.filter(stays);
  if (stays(c)) { pos = queue.indexOf(c); if (phone) resend(); paintFull(); return; }
  if (want && next) { pos = queue.indexOf(next); sentQueue = null; open(0); return; }
  ticket++; want = busy = false; queue = []; base = []; pos = -1; sentQueue = null;
  if (phone) tell({ do: "stop" }); else { au.pause(); au.removeAttribute("src"); au.load(); }
  if (location.hash === "#/playing") closeFull(); paintFull(); paint();
}
// Out of the app. On the phone the file stays and the song can be shown again; in a browser the app's own copy goes.
function forget(list) {
  leaveQueue(list.map(function (s) { return s.id; }));
  list.forEach(function (s) {
    if (phone) { change(s, { hidden: true }); return; }
    store("readwrite", function (o) { return o.delete(s.id); }).catch(function () {});
    if (blobs[s.id] && blobs[s.id].url) URL.revokeObjectURL(blobs[s.id].url); delete blobs[s.id];
  });
  if (phone) takeSongs(); else { local = local.filter(function (x) { return list.indexOf(x) < 0; }); refresh(); }
}
// The file itself. Newer Android asks the person before it lets any app delete; on older phones the app asks.
function erase(list) {
  var ids = list.map(function (s) { return s.id; }); if (!ids.length) return;
  if (phoneDelete === "system") { tell({ do: "delete", ids: ids }); return; }
  sheet(t("delete"), function (dlg) {
    dlg.append(h("p", null, list.length === 1 ? "“" + list[0].title + "”" : count(list.length)), h("p", { cls: "sub" }, t("forever")),
      h("div", { cls: "two" }, h("button", { cls: "btn ghost", on: function () { dlg.close(); } }, t("cancel")), h("button", { cls: "btn red", on: function () { dlg.close(); tell({ do: "delete", ids: ids }); } }, t("delete"))));
  });
}
function erased(ids) {
  leaveQueue(ids); found = found.filter(function (f) { return ids.indexOf(f.id) < 0; });
  ids.forEach(function (id) { if (edits[id]) { delete edits[id]; store("readwrite", function (o) { return o.delete(id); }).catch(function () {}); } });
  takeSongs(); toast(t("deleted") + ": " + count(ids.length));
}
function showHidden() { found.forEach(function (f) { var e = edits[f.id]; if (e && e.hidden) { e.hidden = false; store("readwrite", function (o) { return o.put(e); }).catch(function () {}); } }); takeSongs(); }
function addBtn() {
  if (phone) return gone ? h("button", { cls: "sub more", on: showHidden }, t("hidden") + " (" + gone + ")") : null;
  var inp = h("input", { type: "file", accept: "audio/*,.mp3,.m4a", multiple: "", hidden: "" });
  inp.addEventListener("change", function () { if (inp.files.length) addFiles(inp.files); });
  return h("div", { cls: "add" }, h("button", { cls: "song", on: function () { inp.click(); } }, h("span", { cls: "plus" }, icon("plus")), h("span", { cls: "x" }, h("b", null, t("add")), h("span", { cls: "sub" }, t("phoneSub")))), inp);
}
// ---- things that open over the screen: the phone's back button closes them first ----
var overs = [], quiet = 0;
if ("scrollRestoration" in history) history.scrollRestoration = "manual";
function over(close) { overs.push(close); history.pushState({ over: 1 }, ""); }
function overDone(close) { var i = overs.indexOf(close); if (i >= 0) { overs.splice(i, 1); quiet++; history.back(); } }
addEventListener("popstate", function () { if (quiet) { quiet--; return; } if (overs.length) overs.pop()(); });
function sheet(name, fill) {
  var dlg = h("dialog", { cls: "sheet", "aria-label": name }, h("h2", null, name)); fill(dlg);
  function shut() { dlg.close(); }
  dlg.addEventListener("close", function () { dlg.remove(); overDone(shut); }); dlg.addEventListener("cancel", function (e) { e.preventDefault(); shut(); });
  dlg.addEventListener("click", function (e) { if (e.target === dlg) shut(); });
  document.body.append(dlg); dlg.showModal(); over(shut);
}
// One song: everything about it. Several: the artist, album and photo they share; what is left empty stays as it was.
function editSheet(list) {
  var one = list.length === 1 && list[0], photo = null;
  sheet(one ? t("edit") : t("edit") + ": " + count(list.length), function (dlg) {
    function field(k, v) { var i = h("input", { type: "text", autocomplete: "off", maxlength: 200, enterkeyhint: "done", placeholder: one ? null : t("same") }); i.value = v || ""; i.addEventListener("keydown", function (e) { if (e.key === "Enter") { e.preventDefault(); done(); } }); return { el: h("label", null, t(k), i), get: function () { return i.value.trim(); } }; }
    var a = one && field("fTitle", one.title), b = field("fWho", one && one.who), c = field("fAlb", one && one.alb), pic = h("span", null, art(coverId(list[0]))), inp = h("input", { type: "file", accept: "image/*", hidden: "" });
    inp.addEventListener("change", function () { shrink(inp.files[0]).then(function (p) { if (!p) { toast(t("noPic")); return; } photo = p; pic.replaceChildren(h("span", { cls: "art" }, h("img", { alt: "", src: URL.createObjectURL(p.blob) }))); }); });
    function done() {
      list.forEach(function (s) {
        var d = {}; if (one) { d.title = a.get() || s.title; d.who = b.get(); d.alb = c.get(); } else { if (b.get()) d.who = b.get(); if (c.get()) d.alb = c.get(); }
        if (d.alb != null && d.alb !== s.alb) d.aa = ""; if (photo) { d.cover = photo.blob; d.color = photo.color; }
        change(s, d);
      });
      dlg.close(); unpick(); refresh(); toast(t("saved"));
    }
    dlg.append(h("button", { cls: "pick", on: function () { inp.click(); } }, pic, h("span", null, t("photo"))), inp); if (a) dlg.append(a.el); dlg.append(b.el, c.el,
      h("div", { cls: "two" }, h("button", { cls: "btn ghost", on: function () { dlg.close(); } }, t("cancel")), h("button", { cls: "btn", on: done }, t("save"))));
    if (one) dlg.append(h("div", { cls: "outs" }, h("button", { on: function () { dlg.close(); forget([one]); } }, icon("hide"), t(phone ? "hide" : "remove")), phoneDelete ? h("button", { cls: "no", on: function () { dlg.close(); erase([one]); } }, icon("bin"), t("deletePhone")) : null));
  });
}

// ---- songs kept for listening without internet (Android app only) -----------
var kept = null, keptBy = {}, wanted = null, accForm = null, phonesBox = null; // kept: what the phone says it holds; it holds the files and decides what plays
function hold() { if (!kept) return; var old = {}; read("kept", []).forEach(function (s) { old[s.id] = s; }); save("kept", kept.songs.map(function (k) { var s = byId[k.id]; return s && !s.local ? { id: s.id, title: s.title, track_no: s.track_no, disc_no: s.disc_no, duration_ms: s.duration_ms, keepable: s.keepable, published_at: s.published_at, artist: s.artist, album: s.album } : old[k.id]; }).filter(Boolean)); }
function onKept(m) {
  var before = kept && JSON.stringify([kept.songs, kept.user]), first = !kept; kept = m; keptBy = {}; m.songs.forEach(function (k) { keptBy[k.id] = k; });
  if (state === "ready") { hold(); if (away) { songs = songs.filter(function (s) { return keptBy[s.id]; }); covers = {}; build(); } }
  if (leaving && leaving === accForm) { if (!m.user) { leaving = null; accForm.close(); } else if (m.error) { accForm.say(t("er_" + m.error)); m.error = null; } }
  else if (accForm && (m.error || m.user)) { if (m.user) { var ids = wanted; wanted = null; accForm.close(); if (ids) askKeep(ids); } else { accForm.say(t("er_" + m.error)); m.error = null; } }
  if (m.error) toast(t("er_" + m.error) || t("er_server"));
  if (first || before !== JSON.stringify([m.songs, m.user])) { route(); }
  keepMarks();
}
function canKeep(s) { return !!(kept && !s.local && (s.keepable || keptBy[s.id])); }
function isGetting(id) { return kept.getting[id] != null; }
function keepMarks() {
  if (!kept) return;
  document.querySelectorAll("[data-keep]").forEach(function (b) {
    var ids = b.dataset.keep.split(","), left = ids.filter(function (i) { return !keptBy[i]; }), going = ids.filter(isGetting);
    setIcon(b, left.length ? "keep" : "kept", t(!left.length ? "kept" : ids.length > 1 ? "keepAll" : "keep")); b.classList.toggle("on", !left.length); b.classList.toggle("going", !!going.length);
  });
  document.querySelectorAll("main [data-song]").forEach(function (e) { e.classList.toggle("kpt", !!(kept && keptBy[e.dataset.song])); });
  var g = $("going"), n = kept ? Object.keys(kept.getting) : []; if (g) { g.hidden = !n.length; if (n.length) g.firstChild.textContent = t("getting") + ": " + n.length + (kept.getting[n[0]] ? " · " + kept.getting[n[0]] + "%" : ""); }
}
function keepBtn(list) {
  list = list.filter(canKeep); if (!list.length) return null;
  return h("button", { cls: "ic", "data-keep": list.map(function (s) { return s.id; }).join(","), on: function () {
    var left = list.filter(function (s) { return !keptBy[s.id]; }).map(function (s) { return s.id; });
    if (left.some(isGetting)) { tell({ do: "stopkeep" }); return; }
    if (!left.length) dropSheet(list); else if (!kept.user) { wanted = left; joinSheet(); } else askKeep(left);
  } }, icon("keep"));
}
function mb(list) { return t("about1") + " " + Math.max(1, Math.round(list.reduce(function (n, id) { return n + ((byId[id] || {}).duration_ms || 0); }, 0) * 0.0123 / 1000)) + " MB"; }
function askKeep(ids) {
  if (ids.length === 1) { tell({ do: "keep", ids: ids }); return; }
  sheet(t("keepAll"), function (dlg) { dlg.append(h("p", null, t("keepAsk") + " " + ids.length + ", " + mb(ids) + ". " + t("wifi")), two(t("cancel"), t("keepAll"), dlg, function () { dlg.close(); tell({ do: "keep", ids: ids }); })); });
}
function two(no, yes, dlg, go, red) { return h("div", { cls: "two" }, h("button", { cls: "btn ghost", type: "button", on: function () { dlg.close(); } }, no), h("button", { cls: "btn" + (red ? " red" : ""), type: "button", on: go }, yes)); }
function day(ms) { return new Date(ms).toLocaleDateString(lang === "pt" ? "pt-PT" : "en-GB", { day: "numeric", month: "long" }); }
function keptLine(k) { return k.state === "ok" ? t("until") + " " + day(k.until) : t(k.state === "paused" ? "stPaused" : k.state === "ended" ? "stEnded" : "stCheck"); }
function dropSheet(list) {
  var ids = list.map(function (s) { return s.id; });
  sheet(list.length === 1 ? list[0].title : t("kept"), function (dlg) { dlg.append(h("p", null, list.length === 1 ? keptLine(keptBy[ids[0]]) + ". " + t("renews") : count(list.length)), two(t("done"), t("dropP"), dlg, function () { dlg.close(); tell({ do: "unkeep", ids: ids }); }, true)); });
}
function form(dlg, fields, yes, go) {
  var f = h("form", { novalidate: "" }), bad = h("p", { cls: "no", role: "alert" }), ok = h("button", { cls: "btn", type: "submit" }, yes), box = {};
  fields.forEach(function (x) { box[x[0]] = h("input", x[2]); f.append(h("label", null, x[1], box[x[0]])); });
  f.append(bad, h("div", { cls: "two" }, h("button", { cls: "btn ghost", type: "button", on: function () { dlg.close(); } }, t("cancel")), ok));
  f.addEventListener("submit", function (e) { e.preventDefault(); if (ok.disabled) return; var o = {}; for (var k in box) o[k] = box[k].value; bad.textContent = ""; ok.disabled = true; ok.textContent = t("wait"); go(o); });
  accForm = { close: function () { accForm = null; dlg.close(); }, say: function (m) { bad.textContent = m; ok.disabled = false; ok.textContent = yes; } };
  dlg.addEventListener("close", function () { accForm = null; });
  return f;
}
function joinSheet() {
  var fresh = true;
  sheet(t("offT"), function (dlg) {
    var box = h("div");
    dlg.addEventListener("close", function () { if (!kept.user) wanted = null; });
    (function draw() {
      box.replaceChildren(h("p", null, t("accS")), form(dlg, [fresh && ["name", t("name"), { type: "text", autocomplete: "name", maxlength: 80 }], ["email", t("email"), { type: "email", autocomplete: "username", inputmode: "email", maxlength: 254 }], ["password", t("pw") + (fresh ? " · " + t("pwS") : ""), { type: "password", autocomplete: fresh ? "new-password" : "current-password", maxlength: 72 }]].filter(Boolean), t(fresh ? "signUp" : "signIn"), function (o) {
        var e = fresh && !o.name.trim() ? "er_name" : !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(o.email.trim()) ? "er_email" : fresh && o.password.length < 10 ? "er_password" : null; if (e) { accForm.say(t(e)); return; }
        tell({ do: "join", new: fresh, name: o.name || "", email: o.email.trim(), password: o.password });
      }), h("button", { cls: "more", type: "button", on: function () { fresh = !fresh; draw(); } }, t(fresh ? "haveAcc" : "noAcc")), h("p", { cls: "sub" }, t(fresh ? "accWhy" : "forgot")));
    })();
    dlg.append(box);
  });
}
function accountSheet() {
  sheet(t("account"), function (dlg) {
    phonesBox = h("div", null, h("p", { cls: "sub" }, t("wait"))); tell({ do: "phones" });
    dlg.append(h("p", null, h("b", null, kept.user.name), h("br"), kept.user.email), h("h2", null, t("phones")), phonesBox, h("div", { cls: "outs" }, h("button", { on: function () { dlg.close(); sheet(t("signOut"), function (d) { d.append(h("p", null, t("signOutS")), two(t("cancel"), t("signOut"), d, function () { d.close(); tell({ do: "leave" }); }, true)); }); } }, t("signOut")),
      h("button", { cls: "no", on: function () { dlg.close(); sheet(t("delAcc"), function (d) { d.append(h("p", null, t("delAccS")), form(d, [["password", t("pw"), { type: "password", autocomplete: "current-password", maxlength: 72 }]], t("delAcc"), function (o) { leaving = accForm; tell({ do: "leave", password: o.password }); })); }); } }, t("delAcc"))));
    dlg.addEventListener("close", function () { phonesBox = null; });
  });
}
var leaving = null;
function onPhones(m) {
  if (!phonesBox) return;
  phonesBox.replaceChildren.apply(phonesBox, m.phones.map(function (p) { return h("div", { cls: "ln" }, h("span", { style: "flex:1" }, h("b", null, p.name), h("br"), h("span", { cls: "sub" }, p.here ? t("thisPhone") : t("lastSeen") + " " + day(Date.parse(p.seen)))), p.here ? null : h("button", { cls: "all", on: function () { this.disabled = true; tell({ do: "dropphone", id: p.id }); } }, t("dropP"))); }));
}
function offlineTab() {
  var mine = kept.songs.map(function (k) { return byId[k.id]; }).filter(Boolean).sort(function (a, b) { return a.title.localeCompare(b.title, lang); }), size = Math.round(kept.songs.reduce(function (n, k) { return n + k.size; }, 0) / 1e6);
  var acc = h("button", { cls: "song", on: function () { if (kept.user) accountSheet(); else joinSheet(); } }, h("span", { cls: "plus" }, icon("user")), h("span", { cls: "x" }, h("b", { cls: "cut" }, kept.user ? kept.user.name : t("signUp") + " / " + t("signIn")), h("span", { cls: "sub cut" }, kept.user ? kept.user.email : t("offT"))));
  var stuck = kept.songs.filter(function (k) { return k.state !== "ok"; });
  return h("div", null, h("div", { cls: "add" }, acc), mine.length ? [h("div", { cls: "hd" }, h("h2", null, t("offKept")), h("span", { cls: "sub" }, count(mine.length) + " · " + size + " MB")), stuck.length ? h("p", { cls: "sub" }, count(stuck.length) + ": " + keptLine(stuck[0])) : "", h("div", null, mine.map(function (s) { return h("div", { cls: "own" }, songRow(s, mine, t("offKept")), h("button", { cls: "ic", "aria-label": t("more") + " " + s.title, on: function () { dropSheet([s]); } }, icon("more"))); }))] : note(t("offT"), t("offS")));
}

// ---- holding a song down selects it; more can be tapped after that ----
var picked = null, held = false;
function pickOn(s) { held = true; if (phone) tell({ do: "buzz" }); if (!read("held", false)) save("held", true); if (!picked) { picked = []; over(unpickNow); } if (picked.indexOf(s.id) < 0) picked.push(s.id); picks(); }
function pickTap(s) { var i = picked.indexOf(s.id); if (i < 0) picked.push(s.id); else picked.splice(i, 1); if (picked.length) picks(); else unpick(); }
function unpickNow() { picked = null; picks(); }
function unpick() { if (!picked) return; unpickNow(); overDone(unpickNow); }
function pickedSongs() { return (picked || []).map(function (id) { return byId[id]; }).filter(Boolean); }
function marks() { document.querySelectorAll("main .own [data-song]").forEach(function (e) { var on = !!picked && picked.indexOf(e.dataset.song) >= 0; e.classList.toggle("sel", on); if (picked) e.setAttribute("aria-pressed", String(on)); else e.removeAttribute("aria-pressed"); }); }
function picks() {
  var bar = $("picks"); document.body.classList.toggle("picking", !!picked); bar.hidden = !picked; marks(); if (!picked) return;
  function act(ic, name, fn, cls) { return h("button", { cls: cls, on: fn }, icon(ic), name); }
  bar.replaceChildren(h("div", { cls: "ln" }, h("button", { cls: "ic", "aria-label": t("cancel"), on: unpick }, icon("close")), h("b", { role: "status" }, count(picked.length)), h("button", { cls: "all", on: function () { picked = []; document.querySelectorAll("main .own [data-song]").forEach(function (e) { if (picked.indexOf(e.dataset.song) < 0) picked.push(e.dataset.song); }); picks(); } }, t("all1"))),
    h("div", { cls: "acts3" }, act("edit", t("editB"), function () { editSheet(pickedSongs()); }), act("hide", t(phone ? "hideB" : "removeB"), function () { var l = pickedSongs(); unpick(); forget(l); }), phoneDelete ? act("bin", t("delete"), function () { erase(pickedSongs()); }, "no") : null));
}
function holdable(el, s) {
  var timer, x, y; function off() { clearTimeout(timer); }
  el.addEventListener("pointerdown", function (e) { held = false; x = e.clientX; y = e.clientY; off(); timer = setTimeout(function () { pickOn(s); }, 450); });
  el.addEventListener("pointermove", function (e) { if (Math.abs(e.clientX - x) + Math.abs(e.clientY - y) > 12) off(); });
  ["pointerup", "pointercancel", "pointerleave"].forEach(function (k) { el.addEventListener(k, off); });
  el.addEventListener("contextmenu", function (e) { e.preventDefault(); });
  return el;
}

// ---- views -----------------------------------------------------------------
var view = $("view"), term = "", sort = read("sort", "byArtist"), libTab = "songs", shown = null;
function songRow(s, list, from, num) {
  var row = h("button", { cls: "song", "data-song": s.id, on: function () { if (held) { held = false; return; } if (picked) { if (s.local) pickTap(s); return; } if (cur() === s) toggle(); else start(list, list.indexOf(s), from); } },
    num ? h("span", { cls: "n" }, String(num)) : art(coverId(s)),
    h("span", { cls: "x" }, h("b", { cls: "cut" }, s.title), h("span", { cls: "sub cut" }, by(s))),
    h("span", { cls: "eq", "aria-hidden": "true" }, h("i"), h("i"), h("i")), s.duration_ms ? h("span", { cls: "d" }, clock(s.duration_ms / 1000)) : null);
  return s.local ? holdable(row, s) : row;
}
function list(arr, from, num, all) { return h("div", null, arr.map(function (s, i) { var r = songRow(s, all || arr, from, num && i + 1); return s.local ? h("div", { cls: "own" }, r, h("button", { cls: "ic", "aria-label": t("more") + " " + s.title, on: function () { editSheet([s]); } }, icon("more"))) : r; })); }
function card(id, name, sub, go, round) { return h("button", { cls: "card" + (round ? " c" : ""), on: go }, art(id, round && "round"), h("b", { cls: "cut" }, name), h("span", { cls: "sub cut" }, sub)); }
function shelf(title, cards, verse) { return cards.length ? [h("h2", null, title), verse || "", h("div", { cls: "row" }, cards)] : []; }
function brand() { return h("div", { cls: "top brand" }, h("img", { src: "/icon-512.png", alt: "" }), h("div", null, h("b", null, "Barak"), h("span", null, t("tag"))), themeBtn(), langBtn()); }
function goTo(p) { return function () { location.hash = p; }; }
function albumCards(a) { return a.map(function (x) { return card(x.id, x.name, x.by || typeName(x), goTo("#/album/" + x.id)); }); }
function artistCards(a) { return a.map(function (x) { return card(x.id, x.name, t("artist"), goTo("#/artist/" + x.id), true); }); }
function recents() { return read("recent", []).map(function (id) { return byId[id]; }).filter(Boolean); }
function note(title, body, extra) { return h("div", { cls: "empty" }, h("h1", null, title), h("p", null, body), extra); }
function langBtn() { return h("button", { cls: "lang", "aria-label": t("lang"), on: function () { lang = lang === "en" ? "pt" : "en"; save("lang", lang); route(); paintFull(); paint(); } }, t("other")); }
function blocked() {
  if (state === "loading") return h("div", { cls: "empty" }, h("p", { role: "status" }, t("loading")), line("Ps", "46:10"));
  if (state === "failed") return note(t("failT"), t("failS"), h("div", null, h("button", { cls: "btn", on: load }, t("retry")), line("2 Tim", "2:9")));
  if (!songs.length) return note(t("emptyT"), t("emptyS"), h("blockquote", null, t("verse"), h("cite", null, t("ref"))));
}
function own(a) { return a.songs.some(function (s) { return s.local; }); } // artists with songs on this phone come first
// One shelf for each country the artists come from, biggest first.
function countries() {
  var m = {}, out = []; if (!songs.length) return out;
  songs.forEach(function (s) { var c = s.artist && s.artist.country_code; if (!c) return; if (!m[c]) out.push(m[c] = { code: c, songs: [] }); m[c].songs.push(s); });
  out.forEach(function (c) { var n = c.code; try { n = new Intl.DisplayNames([lang], { type: "region" }).of(c.code); } catch (e) {} c.name = (lang === "pt" ? { US: "Dos", GB: "Do", ZW: "Do", GH: "Do", BR: "Do", ZA: "Da", NG: "Da" }[c.code] || "De" : /^(US|GB)$/.test(c.code) ? "From the" : "From") + " " + n; });
  return out.sort(function (a, b) { return b.songs.length - a.songs.length; });
}
function home() {
  var top = [scene(theme) || h("div", { cls: "glow" }), brand(), today()], b = blocked(), ask = phone && access();
  if (ask) { top.push(ask); if (!songs.length) return top; }
  else if (phone && !local.length && !songs.length) return top.concat(note(t("noneT"), t("noneS")), addBtn() || []);
  else if (b && !local.length) return top.concat(b, state === "loading" ? [] : addBtn() || []);
  if (state === "failed" && !phone || away) top.push(h("p", { cls: "sub" }, t("offline")), line("2 Tim", "2:9"));
  var rec = recents().slice(0, 6), heard = {}, fresh = songs.filter(function (s) { var k = s.artist ? s.artist.id : s.id; return heard[k] ? 0 : heard[k] = 1; }).slice(0, 12); // one from each artist, newest first
  if (rec.length) top.push(h("div", { cls: "quick" }, rec.map(function (s) { return h("button", { on: function () { start(rec, rec.indexOf(s), t("recent")); } }, art(coverId(s)), h("span", null, s.title)); })));
  if (local.length) top.push(h("div", { cls: "hd" }, h("h2", null, t("phone")), local.length > 6 ? h("button", { cls: "sub", on: function () { libTab = "songs"; location.hash = "#/library"; } }, t("seeAll")) : null), line("Ps", "100:1"), list(local.slice(0, 6), t("phone"), 0, local));
  top = top.concat(shelf(t("fathers"), albumCards(albums.filter(function (a) { return a.type === "compilation"; })), line("Ps", "145:4")));
  if (fresh.length) top = top.concat(shelf(t("fresh"), fresh.map(function (s) { return card(coverId(s), s.title, by(s), function () { start(fresh, fresh.indexOf(s), t("fresh")); }); }), line("Ps", "33:3")));
  countries().forEach(function (c) { top = top.concat(shelf(c.name, c.songs.slice(0, 12).map(function (s) { return card(coverId(s), s.title, by(s), function () { start(c.songs, c.songs.indexOf(s), c.name); }); }))); });
  top = top.concat(shelf(t("artists"), artistCards(artists.filter(own).concat(artists.filter(function (a) { return !own(a); })).slice(0, 20)), line("Ps", "68:25")), shelf(t("albums"), albumCards(albums.filter(function (a) { return a.type !== "compilation"; }).slice(0, 20)), line("Ps", "150:4")));
  top.push(addBtn() || "");
  if (songs.length) top.push(h("h2", null, t("all")), list(songs.slice(0, 300), t("all")));
  return top;
}
function fold(s) { return String(s || "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase(); }
function results() {
  var q = fold(term.trim()), b = blocked(); if (b && !local.length) return [b];
  if (!q) return [h("h1", { style: "margin-top:18px" }, t("start")), h("p", { cls: "sub" }, t("startSub")), line("Matt", "7:7")].concat(shelf(t("artists"), artistCards(artists.slice(0, 20))));
  function hit(x) { return fold(x).indexOf(q) >= 0; }
  var ss = local.concat(songs).filter(function (s) { return hit(s.title) || hit(by(s)) || (s.album && hit(s.album.title)); }).slice(0, 60), aa = artists.filter(function (a) { return hit(a.name); }), al = albums.filter(function (a) { return hit(a.name) || hit(a.by); });
  if (!ss.length && !aa.length && !al.length) return [h("div", { cls: "empty" }, h("h1", null, t("none") + " “" + term.trim() + "”"), h("p", null, t("noneSub")), line("Matt", "7:7"))];
  return [].concat(ss.length ? [h("h2", { style: "margin-top:14px" }, t("songs")), list(ss, t("search"))] : [], shelf(t("artists"), artistCards(aa.slice(0, 20))), shelf(t("albums"), albumCards(al.slice(0, 20))));
}
function search() {
  var out = h("div", null, results()), inp = h("input", { type: "search", placeholder: t("find"), "aria-label": t("find"), autocomplete: "off", enterkeyhint: "search" });
  inp.value = term; inp.addEventListener("input", function () { term = inp.value; out.replaceChildren.apply(out, results()); paint(); });
  return [h("div", { cls: "field" }, h("label", null, icon("search"), inp)), out];
}
function library() {
  var body, rec, mine, az = function (k) { return function (x, y) { return (k(x) || "\uffff").localeCompare(k(y) || "\uffff", lang, { sensitivity: "base", numeric: true }); }; };
  if (libTab === "offline" && !kept) libTab = "songs";
  if (libTab === "albums" || libTab === "artists") {
    body = libTab === "albums" ? albums : artists;
    body = body.length ? h("div", { cls: "row", style: "flex-wrap:wrap" }, (libTab === "albums" ? albumCards : artistCards)(body.slice().sort(az(function (x) { return x.name; })))) : blocked() || h("div");
  } else if (libTab === "offline") body = offlineTab();
  else {
    mine = local.slice(); if (sort !== "newest") mine.sort(az(function (s) { return s.title; }));
    if (sort === "byArtist") mine.sort(az(function (s) { return s.artist && (find(artists, s.artist.id) || {}).name; }));
    body = h("div", null, phone && access(), addBtn(), mine.length > 1 ? h("div", { cls: "chips sm" }, ["newest", "az", "byArtist"].map(function (k) { return h("button", { "aria-pressed": String(k === sort), on: function () { sort = k; save("sort", k); route(); } }, t(k)); })) : null, mine.length && !read("held", false) ? h("p", { cls: "sub" }, t("hint")) : null);
    if (sort === "byArtist") { var groups = []; mine.forEach(function (s) { var id = s.artist ? s.artist.id : "", g = groups[groups.length - 1]; if (!g || g.id !== id) groups.push(g = { id: id, songs: [] }); g.songs.push(s); });
      groups.forEach(function (g) { var a = find(artists, g.id); body.append(a ? h("button", { cls: "grp", on: goTo("#/artist/" + a.id) }, art(a.id, "round"), h("b", { cls: "cut" }, a.name), h("span", { cls: "sub" }, count(g.songs.length))) : h("div", { cls: "grp" }, h("b", null, t("unknown"))), list(g.songs, t("phone"), 0, mine)); });
    } else body.append(list(mine, t("phone")));
    rec = recents().filter(function (s) { return !s.local; }); if (rec.length) body.append(h("h2", null, t("recent")), list(rec, t("recent"))); else if (!mine.length && !(phone && access())) body.append(phone ? note(t("noneT"), t("noneS")) : note(t("libEmpty"), t("libSub")));
  }
  return [h("div", { cls: "top" }, h("h1", null, t("library")), h("span", { style: "display:flex;gap:8px" }, themeBtn(), langBtn())), line("Col", "3:16"), h("div", { cls: "chips" }, ["songs", "albums", "artists"].concat(kept ? "offline" : []).map(function (k) { return h("button", { "aria-pressed": String(k === libTab), on: function () { libTab = k; route(); } }, t(k === "offline" ? "offTab" : k)); })), kept ? h("p", { cls: "going", id: "going", hidden: "" }, h("span"), h("button", { cls: "more", on: function () { tell({ do: "stopkeep" }); } }, t("stopIt"))) : null, body, h("footer", null, h("p", null, t("about")), h("p", null, h("a", { href: "/studio", style: "color:inherit;font-weight:700;display:inline-block;padding:12px" }, t("forArtists")), h("br"), h("a", { href: "/studio#/report", style: "color:inherit;display:inline-block;padding:12px" }, t("report"))), line("Ps", "103:1"), h("b", null, t("made")))];
}
function collection(x, isArtist) {
  if (!x) return [h("div", { cls: "top" }, backBtn()), blocked() || h("div", { cls: "empty" }, h("p", null, t("gone")))];
  var bg = h("div", { cls: "glow tint", style: "background:linear-gradient(" + tint(x.id) + ",transparent)" }), mine = isArtist ? albums.filter(function (a) { return a.songs.some(function (s) { return s.artist && s.artist.id === x.id; }); }) : [];
  var photo = null, pick;
  if (isArtist) { pick = h("input", { type: "file", accept: "image/*", hidden: "" }); pick.addEventListener("change", function () { if (pick.files[0]) setArtistPic(x.name, pick.files[0]); }); photo = h("div", { cls: "add" }, h("button", { cls: "song", on: function () { pick.click(); } }, h("span", { cls: "plus" }, icon("photo")), h("span", { cls: "x" }, h("b", null, t("artistPic")), h("span", { cls: "sub" }, t("artistPicSub")))), pick); }
  var big = h("button", { cls: "big", id: "pagePlay", on: function () { if (cur() && queueKey === x.id) toggle(); else start(x.songs, shuffle ? Math.floor(Math.random() * x.songs.length) : 0, x.name, x.id); } });
  return [bg, h("div", { cls: "top" }, backBtn()), h("div", { cls: "hero" }, art(x.id, isArtist && "round"), h("div", null, h("h1", null, x.name), h("p", { cls: "sub" }, (isArtist ? [t("artist")] : [typeName(x), x.by, x.date && x.date.slice(0, 4)]).concat(count(x.songs.length)).filter(Boolean).join(" · ")))),
    h("div", { cls: "acts" }, big, h("button", { cls: "ic", "data-shuffle": "", "aria-label": t("shuffle"), on: flipShuffle }, icon("shuffle")), keepBtn(x.songs)), (function (v) { return h("p", { cls: "vs mid" }, words(v), h("cite", null, ref(v))); })(verseOf(x.id, isArtist ? null : verseOf(x.id))), list(x.songs, x.name, !isArtist), x.type === "compilation" ? h("p", { cls: "sub", style: "margin-top:18px" }, t("oldRec")) : ""].concat(shelf(t("albums"), albumCards(mine)), photo || []);
}
function backBtn() { return h("button", { cls: "ic", style: "margin-left:-12px", "aria-label": t("back"), on: function () { if (moved) history.back(); else location.hash = "#/"; } }, icon("back")); }
var moved = false, scrolls = {};
function find(a, id) { return a.filter(function (x) { return x.id === id; })[0]; }
function route() {
  var p = location.hash || "#/", m, tab;
  document.documentElement.lang = lang;
  $("full").classList.toggle("up", p === "#/playing" && !!cur());
  document.body.style.overflow = p === "#/playing" && cur() ? "hidden" : ""; view.inert = $("nav").inert = $("mini").inert = p === "#/playing" && !!cur();
  if (p === "#/playing") { if (cur()) { if (!shown) draw("#/"); bars(); return; } history.replaceState(null, "", "#/"); p = "#/"; }
  draw(p); bars();
}
function draw(p) {
  var m = p.match(/^#\/(album|artist)\/(.+)$/), tab = p === "#/search" ? "search" : p === "#/library" ? "library" : p === "#/" ? "home" : null, same = shown === p, y = same ? scrollY : scrolls[p] || 0;
  if (shown && !same) scrolls[shown] = lastY;
  view.replaceChildren.apply(view, m ? collection(find(m[1] === "album" ? albums : artists, m[2]), m[1] === "artist") : tab === "search" ? search() : tab === "library" ? library() : home());
  $("nav").replaceChildren.apply($("nav"), ["home", "search", "library"].map(function (k) { return h("a", { href: k === "home" ? "#/" : "#/" + k, "aria-current": k === tab ? "page" : null }, icon(k), t(k)); }));
  shown = p; scrollTo(0, y); paint(); keepMarks();
}
var lastY = 0; addEventListener("scroll", function () { if (location.hash !== "#/playing") lastY = scrollY; bars(); }, { passive: true });
addEventListener("hashchange", function () { moved = true; route(); });

// ---- player ----------------------------------------------------------------
var au = $("audio"), queue = [], pos = -1, queueKey = null, fromName = "", shuffle = read("shuffle", false), repeat = read("repeat", 0), want = false, busy = false, ticket = 0, retried = false, dragging = false, linkAt = 0;
function cur() { return queue[pos]; }
function mix(a, keep) { a = a.filter(function (s) { return s !== keep; }); for (var i = a.length - 1; i > 0; i--) { var j = Math.floor(Math.random() * (i + 1)), x = a[i]; a[i] = a[j]; a[j] = x; } return [keep].concat(a); }
var base = [];
function start(arr, i, from, key) { base = arr.slice(); var s = arr[i]; queue = shuffle ? mix(arr, s) : base.slice(); pos = queue.indexOf(s); fromName = from; queueKey = key || (shown.match(/^#\/(?:album|artist)\/(.+)$/) || [])[1] || null; retried = false; open(0); }
function flipShuffle() { shuffle = !shuffle; save("shuffle", shuffle); var s = cur(); if (s) { queue = shuffle ? mix(base, s) : base.slice(); pos = queue.indexOf(s); if (phone) resend(); paintFull(); } paint(); }
function toast(m) { var e = $("toast"); e.textContent = m; e.hidden = false; clearTimeout(toast.t); toast.t = setTimeout(function () { e.hidden = true; }, 4500); }
function resend() { sentQueue = queue; tell({ do: "around", items: queue.map(item), index: pos }); }
// Counting plays for the people who own the songs. Only time really spent listening, and only for songs from Barak.
var play1 = null; // { id, ticket, ms, since }
function hear(on) { if (!play1) return; var now = performance.now(); if (on) { if (play1.since == null) play1.since = now; } else if (play1.since != null) { play1.ms += now - play1.since; play1.since = null; } }
function heardIt() {
  hear(false); var x = play1; play1 = null; if (!x || !x.ticket || x.ms < 5000) return;
  var b = JSON.stringify({ ticket: x.ticket, ms: Math.round(x.ms) });
  try { if (navigator.sendBeacon && navigator.sendBeacon("/heard", b)) return; } catch (e) {}
  fetch("/heard", { method: "POST", body: b, keepalive: true }).catch(function () {});
}
["pause", "waiting", "ended", "error", "emptied"].forEach(function (e) { au.addEventListener(e, function () { hear(false); }); });
au.addEventListener("playing", function () { hear(true); });
addEventListener("pagehide", heardIt);
// Links from /play last five minutes, so a fresh one is fetched whenever an old one stops working.
function open(at) {
  var s = cur(), me = ++ticket; if (!s) return;
  if (phone) {
    want = true; busy = true; heard = { at: Date.now(), time: at || 0, len: (s.duration_ms || 0) / 1000 }; paintFull(); paint(); remember(s);
    if (sentQueue === queue) tell({ do: "jump", index: pos, time: Math.round((at || 0) * 1000) }); else { sentQueue = queue; tell({ do: "queue", items: queue.map(item), index: pos, time: Math.round((at || 0) * 1000), repeat: repeat }); }
    return;
  }
  want = true; busy = true; au.pause(); paintFull(); paint(); meta(s);
  if (!at || !play1 || play1.id !== s.id) { heardIt(); play1 = s.local ? null : { id: s.id, ticket: null, ms: 0, since: null }; }
  function ready(url, until) {
    linkAt = until; au.src = url; if (at) au.addEventListener("loadedmetadata", function () { if (me === ticket) au.currentTime = at; }, { once: true });
    if (want) go(); else { busy = false; paint(); }
    remember(s);
  }
  if (s.local) { var u = localUrl(s.id); if (u) ready(u, Infinity); else stop(t("noPlay")); return; }
  fetch("/play?song_id=" + encodeURIComponent(s.id)).then(function (r) { return r.json().catch(function () { return {}; }).then(function (d) { return { ok: r.ok, d: d }; }); }).then(function (r) {
    if (me !== ticket) return;
    if (!r.ok || !r.d.url) { stop(t("noPlay")); return; }
    if (play1 && !play1.ticket) play1.ticket = r.d.ticket;
    ready(r.d.url, Date.now());
  }).catch(function () { if (me === ticket) stop(t("noNet")); });
}
function stop(msg) { want = false; busy = false; au.pause(); paint(); if (msg) toast(msg); }
function go() { var p = au.play(); if (p) p.catch(function (e) { if (e && e.name === "NotAllowedError") stop(); }); }
function toggle() {
  if (!cur()) return;
  if (phone) { heard = { at: Date.now(), time: clockNow(), len: heard.len }; want = !want; tell({ do: want ? "play" : "pause" }); paint(); return; }
  if (want) { stop(); return; }
  want = true;
  if (!au.src || au.error || Date.now() - linkAt > 285000) { retried = false; open(au.currentTime || 0); } else { go(); paint(); }
}
function step(d, auto) {
  if (!cur()) return;
  if (d < 0 && clockNow() > 3) { seek(0); return; }
  if (auto && repeat === 2) { retried = false; open(0); return; }
  var n = pos + d;
  if (n >= queue.length) { if (!repeat && auto) { heardIt(); pos = 0; ticket++; au.removeAttribute("src"); au.load(); stop(); paintFull(); return; } n = 0; }
  if (n < 0) n = queue.length - 1;
  pos = n; retried = false; open(0);
}
function seek(x) { if (phone) { heard = { at: Date.now(), time: x, len: heard.len }; tell({ do: "seek", time: Math.round(x * 1000) }); tick(); return; } if (Date.now() - linkAt > 285000) { retried = false; var w = want; open(x); want = w; } else au.currentTime = x; tick(); }
function len() { if (phone) return heard.len || (cur() ? (cur().duration_ms || 0) / 1000 : 0); return isFinite(au.duration) && au.duration > 0 ? au.duration : cur() ? (cur().duration_ms || 0) / 1000 : 0; }
["playing", "pause", "waiting"].forEach(function (e) { au.addEventListener(e, function () { if (e === "playing") { busy = false; retried = false; } if (e === "waiting") busy = true; if (e === "pause" && want && !busy && !au.ended) want = false; paint(); }); });
au.addEventListener("ended", function () { step(1, true); });
au.addEventListener("error", function () { if (!au.getAttribute("src")) return; if (!retried && want) { retried = true; open(au.currentTime || 0); } else stop(navigator.onLine ? t("noPlay") : t("noNet")); });
["timeupdate", "loadedmetadata", "durationchange"].forEach(function (e) { au.addEventListener(e, tick); });
function meta(s) {
  if (!("mediaSession" in navigator)) return;
  navigator.mediaSession.metadata = new MediaMetadata({ title: s.title, artist: by(s), album: s.album ? s.album.title : "", artwork: covers[coverId(s)] ? [{ src: covers[coverId(s)].url, sizes: "512x512", type: "image/jpeg" }] : [{ src: "/icon-512.png", sizes: "512x512", type: "image/png" }] });
  var acts = { play: function () { if (!want) toggle(); }, pause: function () { if (want) toggle(); }, nexttrack: function () { step(1); }, previoustrack: function () { step(-1); }, seekto: function (e) { seek(e.seekTime); } };
  Object.keys(acts).forEach(function (k) { try { navigator.mediaSession.setActionHandler(k, acts[k]); } catch (e) {} });
}
function paint() {
  var s = cur(), n = want ? "pause" : "play";
  document.body.classList.toggle("playing", want && !busy);
  document.querySelectorAll("[data-song]").forEach(function (e) { e.classList.toggle("on", !!s && e.dataset.song === s.id); });
  if (picked) marks();
  document.querySelectorAll("[data-pp]").forEach(function (e) { setIcon(e, n, t(n)); e.classList.toggle("busy", busy); });
  document.querySelectorAll("[data-shuffle]").forEach(function (e) { e.setAttribute("aria-pressed", String(shuffle)); });
  document.querySelectorAll("[data-repeat]").forEach(function (e) { e.setAttribute("aria-pressed", String(!!repeat)); e.classList.toggle("one", repeat === 2); });
  var pp = $("pagePlay"); if (pp) { var on = want && queueKey && shown.indexOf(queueKey) > 0; setIcon(pp, on ? "pause" : "play", t(on ? "pause" : "play")); }
  if (!phone && "mediaSession" in navigator) navigator.mediaSession.playbackState = s ? (want ? "playing" : "paused") : "none";
  tick();
}
function tick() {
  var d = len(), c = phone ? clockNow() : busy && !au.src ? 0 : au.currentTime || 0, pc = d ? Math.min(100, c / d * 100) : 0, r = $("range"), b = $("minibar");
  if (b) b.style.width = pc + "%";
  if (r && !dragging) { r.max = d || 1; r.value = c; r.style.setProperty("--p", pc + "%"); r.setAttribute("aria-valuetext", clock(c) + " / " + clock(d)); $("t0").textContent = clock(c); $("t1").textContent = clock(d); }
  if (d && !phone && "mediaSession" in navigator && navigator.mediaSession.setPositionState) try { navigator.mediaSession.setPositionState({ duration: d, position: Math.min(c, d), playbackRate: 1 }); } catch (e) {}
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
    h("div", { cls: "head" }, h("button", { cls: "ic", "aria-label": t("close"), on: closeFull }, icon("down")), h("div", null, h("span", { cls: "sub" }, t("from")), h("br"), h("span", { cls: "cut" }, fromName)), keepBtn([s]) || h("span", { cls: "ic" })),
    art(coverId(s)), h("div", { cls: "ttl" }, h("b", { cls: "cut" }, s.title), s.artist ? h("button", { cls: "cut", on: function () { location.replace("#/artist/" + s.artist.id); } }, by(s)) : h("span", { cls: "sub" }, by(s))),
    r, h("div", { cls: "tm" }, h("span", { id: "t0" }, "0:00"), h("span", { id: "t1" }, "0:00")),
    h("div", { cls: "ctl" }, h("button", { cls: "ic", "data-shuffle": "", "aria-label": t("shuffle"), on: flipShuffle }, icon("shuffle")), h("button", { cls: "ic", "aria-label": t("prev"), on: function () { step(-1); } }, icon("prev")), h("button", { cls: "big", "data-pp": "", on: toggle }), h("button", { cls: "ic", "aria-label": t("nextB"), on: function () { step(1); } }, icon("next")), h("button", { cls: "ic", "data-repeat": "", "aria-label": t("repeat"), on: function () { repeat = (repeat + 1) % 3; save("repeat", repeat); if (phone) tell({ do: "repeat", repeat: repeat }); paint(); } }, icon("repeat"))),
    (function (v) { return h("p", { cls: "vs mid" }, words(v), h("cite", null, ref(v))); })(verseOf(s.id, covers[coverId(s)] ? null : verseOf(coverId(s)))),
    upcoming.length ? h("div", { cls: "up-next" }, h("h2", null, t("next")), upcoming.map(function (x, i) { var at = pos + 1 + i; return h("button", { cls: "song", on: function () { pos = at; retried = false; open(0); full.scrollTop = 0; } }, art(coverId(x)), h("span", { cls: "x" }, h("b", { cls: "cut" }, x.title), h("span", { cls: "sub cut" }, by(x)))); })) : null,
    s.local ? null : h("p", { style: "text-align:center" }, h("a", { href: "/studio#/report/" + s.id, cls: "sub", style: "display:inline-block;padding:14px;color:inherit" }, t("report")))));
  keepMarks();
}
function closeFull() { if (moved) history.back(); else location.hash = "#/"; }
addEventListener("keydown", function (e) { if (e.key === "Escape" && location.hash === "#/playing") closeFull(); });

if ("serviceWorker" in navigator) navigator.serviceWorker.register("/sw.js").catch(function () {});
load();
var opened = loadLocal();
if (phone) {
  phone.onmessage = function (e) { onPhone(JSON.parse(e.data)); };
  setInterval(function () { if (want && !busy && !document.hidden) tick(); }, 500);
  tell({ do: "offline" });
  opened.then(function () { tell({ do: "scan", ask: !read("asked", false) }); save("asked", true); });
}
})();
