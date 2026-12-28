-- Banc d'essai hors jeu de l'HISTOIRE de Knox Visitor (reprise de Retro Ray Gun 0.3.0) : objets à lire, textes
-- dans toutes les langues du mod (EN, FR, ES et ses copies ES_MX / ES_CL / AR, PTBR, RU, CN), affichage, marque du site
-- sur la carte (KnoxVisitor.Site.revealOnMap), butin et option, objets de la caisse du site, chaînes ASCII dans le
-- code, phrases de l'histoire encore à décider (LORE_SENTENCES).
--
-- Taille des papiers (langues, 04/12/2026) : la vraie limite n'est pas le nombre d'octets mais la hauteur du texte sur
-- la feuille. Le jeu (42.22.2) écrit le texte d'un papier avec un élément AtomUIText : retour à la ligne seulement à
-- une espace, dès que la ligne atteint autoWidth (AtomUIText.updateInternalValues), hauteur de ligne = lineHeight de
-- la police (.fnt) x scaleY. Avec les polices du jeu, le banc refait ce calcul (mêmes avances et crénages) et vérifie
-- que le texte s'arrête avant le premier élément placé dessous (tampon, croquis, bande) ou avant la marge du bas.
-- Sans les polices du jeu : 900 caractères (et non octets : le russe prend 2 octets par lettre) au plus par papier.
-- Les papiers ne sont pas traduits en chinois : les polices SDF des papiers n'ont aucun caractère chinois (CN lit
-- l'anglais, voir la partie 2).
--
-- Usage (Lua 5.3 ou plus récent) :
--   lua dev/test_lore.lua mod/Contents/mods/KnoxVisitor/42/media [dossier media du jeu]
--   lua dev/test_lore.lua mod/Contents/mods/KnoxVisitor/42/media --mutations
--       chaque version cassée du mod (copie dans un dossier temporaire) doit faire échouer le banc
--   Le dossier du jeu (par défaut celui de Steam sur Mac) sert à vérifier que les icônes, modèles 3D, textures et
--   listes de butin cités existent vraiment dans le jeu ; sans lui, ces vérifications sont sautées.
--
-- Parties :
--   1. scripts des objets (scripts/KnoxVisitor/KV_Lore.txt) : champs connus du jeu, valeurs ;
--   2. traductions (toutes les langues) : JSON valide, pas de clé en double, mêmes clés que EN, clés citées
--      présentes, Mod.json, copies ES_MX / ES_CL / AR, phrases protégées et mots interdits de chaque langue, textes de
--      4 à 10 lignes qui tiennent sur la feuille, caractères présents dans les polices des papiers, tampons sur la
--      feuille, repère {texte}, conseils de chargement (largeur à l'écran), option de partie ;
--   3. avec les fichiers du jeu : icônes, modèles, textures, listes de butin vraiment tirées par une pièce ;
--   4. dans un monde simulé (Kahlua : ni next ni math.random) : donnée printMedia, affichage dans chaque langue (clé
--      absente : l'anglais, comme le jeu), marque du site
--      (fonction présente, absente, en panne), objets sans OnCreate, butin et options (les deux options de butin
--      du mod ne se gênent pas), caisse du site, côté joueur du multijoueur ;
--   5. pas de caractère non ASCII dans les chaînes du code Lua.
local MEDIA, GAME_ARG, RUN_MUTATIONS = "", nil, false
for _, a in ipairs(arg) do
    if a == "--mutations" then RUN_MUTATIONS = true
    elseif MEDIA == "" then MEDIA = a
    else GAME_ARG = a end
end
MEDIA = MEDIA:gsub("/+$", "")
local GAME = GAME_ARG or ((os.getenv("HOME") or "") ..
    "/Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app/Contents/Java/media")
if MEDIA == "" then
    io.stderr:write("usage : lua dev/test_lore.lua <dossier media du mod> [dossier media du jeu]\n"); os.exit(2)
end
local ROOT = MEDIA .. "/lua"

-- Mutations : chaque mutation copie le dossier media dans un dossier temporaire, y casse un fichier, relance ce banc
-- sur la copie (sans --mutations) et attend un échec.
local LORE_MUTATIONS = {
    { "OnCreate ne pose plus le texte", "lua/shared/KnoxVisitor/KV_Lore.lua", "    md.printMedia = Lore.mediaKeys(id)\n", "" },
    { "0.5.1 : masque à gaz revenu dans l'infobulle des zombies", "lua/shared/Translate/EN/Sandbox.json", "soldiers in the game's Army uniform (helmet or boonie hat;", "soldiers in gas masks (helmet or boonie hat;" },
    { "le rapport ne marque plus la carte", "lua/client/KnoxVisitor/KV_LoreClient.lua", "            Lore.revealSite(self.character)\n", "" },
    { "getText pas remis", "lua/client/KnoxVisitor/KV_LoreClient.lua", "        getText = realGetText\n", "" },
    { "l'option du butin ignorée", "lua/server/KnoxVisitor/KV_LoreLoot.lua", "table.insert(list.items, e[1] * multiplier)", "table.insert(list.items, e[1])" },
    { "le badge dans le butin", "lua/server/KnoxVisitor/KV_LoreLoot.lua", '    ["KnoxVisitor.JulietReport"] = {', '    ["KnoxVisitor.NameBadge"] = { { 1, "TestingLab" } },\n    ["KnoxVisitor.JulietReport"] = {' },
    { "le carnet encore dans les laboratoires (0.1.2)", "lua/server/KnoxVisitor/KV_LoreLoot.lua", '    ["KnoxVisitor.JulietReport"] = {', '    ["KnoxVisitor.VisitorJournal"] = { { 0.1, "TestingLab" } },\n    ["KnoxVisitor.JulietReport"] = {' },
    { "le journal hors de la caisse du site", "lua/shared/KnoxVisitor/KV_Lore.lua", '{ "KnoxVisitor.VisitorJournal", "KnoxVisitor.NameBadge",', '{ "KnoxVisitor.NameBadge",' },   -- 0.5.0 : le cahier suit dans la liste
    { "revealOnMap en panne fait planter la lecture", "lua/shared/KnoxVisitor/KV_Lore.lua", "local ok, err = pcall(site.revealOnMap, player)", "local ok, err = true, site.revealOnMap(player)" },
    { "texte du rapport : la phrase LORE retirée", "lua/shared/Translate/FR/Print_Text.json", "Ce rapport n'a pas à dire pourquoi.", "" },
    { "le rapport explique pourquoi l'armée était là", "lua/shared/Translate/EN/Print_Text.json", "This report has no need to say why.", "The post was there because of the saucer." },
    { "chaîne accentuée dans le code", "lua/shared/KnoxVisitor/KV_Lore.lua", 'print("[KnoxVisitor] lore: Site.revealOnMap error: "', 'print("[KnoxVisitor] histoire : erreur \195\169 "' },
    -- langues (04/12/2026) ; m[3] == false : le fichier m[2] est créé avec le contenu m[4]
    { "RU : la phrase LORE du rapport retirée", "lua/shared/Translate/RU/Print_Text.json", "Пост уже стоял там до падения. Этот рапорт не обязан объяснять почему.", "" },
    { "ES : la note donne une raison (« porque »)", "lua/shared/Translate/ES/Print_Text.json", "Nadie sabe por qué. No pregunten.", "Estaban allí porque lo sabían. No pregunten." },
    { "RU : le cahier dit « сбит » (l'avion abattu)", "lua/shared/Translate/RU/Print_Text.json", "Что-то упало на пост.", "Что-то сбитое упало на пост." },
    { "PTBR : clé absente", "lua/shared/Translate/PTBR/Sandbox.json", '    "Sandbox_KnoxVisitor_LoreLoot": "Papéis da História no Saque",\n', "" },
    { "ES_MX n'est plus une copie de ES", "lua/shared/Translate/ES_MX/UI.json", "sé educado.", "sea educado." },
    { "RU : badge trop haut pour la feuille (moins de 900 caractères)", "lua/shared/Translate/RU/Print_Text.json",
      "(написано от руки, очень старательно, красивыми буквами в стиле 1955 года)",
      string.rep("(написано от руки, очень старательно, красивыми буквами в стиле 1955 года) ", 3) },
    { "RU : tampon de la note sur une ligne, plus large que la feuille", "lua/shared/Translate/RU/Print_Media.json", "ДЛЯ СЛУЖЕБНОГО^ПОЛЬЗОВАНИЯ", "ДЛЯ СЛУЖЕБНОГО ПОЛЬЗОВАНИЯ" },
    { "ES : caractère absent de la police du papier", "lua/shared/Translate/ES/Print_Text.json", "HOLA, ME LLAMO:", "HOLA, ME LLAMO \226\152\134:" },
    { "PTBR : conseil de chargement plus large que l'écran", "lua/shared/Translate/PTBR/UI.json", "seja educado.", "seja educado e " .. string.rep("muito, ", 14) .. "muito gentil." },
    { "papiers en chinois (police sans caractères chinois)", "lua/shared/Translate/CN/Print_Text.json", false,
      '{\n    "Print_Text_KV_PawnTicket_info": "\229\189\147\231\165\168"\n}\n' },
    { "FR : Mod.json sans description", "lua/shared/Translate/FR/Mod.json", '"description"', '"nom"' },
}
if RUN_MUTATIONS then
    local function readAll(p) local f = io.open(p, "rb"); if not f then return nil end local s = f:read("a"); f:close(); return s end
    local tmp = io.popen("mktemp -d"):read("l")
    local alive = 0
    for i, m in ipairs(LORE_MUTATIONS) do
        os.execute('rm -rf "' .. tmp .. '/media" && cp -R "' .. MEDIA .. '" "' .. tmp .. '/media"')
        local path = tmp .. "/media/" .. m[2]
        local src = readAll(path) or ""
        local a, b
        if m[3] == false then a, b, src = 1, 0, "" else a, b = src:find(m[3], 1, true) end
        if not a then
            print("  MUTATION " .. i .. " introuvable : " .. m[1]); alive = alive + 1
        else
            local f = io.open(path, "wb"); f:write(src:sub(1, a - 1) .. m[4] .. src:sub(b + 1)); f:close()
            local okRun = os.execute('lua "' .. arg[0] .. '" "' .. tmp .. '/media" > /dev/null 2>&1')
            if okRun then alive = alive + 1; print("  SURVIT " .. i .. " : " .. m[1])
            else print("  tuée " .. i .. " : " .. m[1]) end
        end
    end
    os.execute('rm -rf "' .. tmp .. '"')
    if alive > 0 then print("mutations : " .. alive .. " survivante(s)"); os.exit(1) end
    print("mutations : " .. #LORE_MUTATIONS .. " tuées sur " .. #LORE_MUTATIONS)
    os.exit(0)
end

local failures, passed = 0, 0
local function check(cond, msg)
    if not cond then
        failures = failures + 1
        print("   ÉCHEC : " .. msg)
    else
        passed = passed + 1
    end
    return cond
end
local function say(fmt, ...) print("   | " .. string.format(fmt, ...)) end
local function readFile(p)
    local f = io.open(p, "rb")
    if not f then return nil end
    local s = f:read("a"); f:close()
    return s
end
local function exists(p) local f = io.open(p, "rb"); if f then f:close(); return true end return false end

-- Les objets de l'histoire et leurs imprimés (doivent correspondre à KV_Lore.lua et KV_Lore.txt).
local ITEM_NAMES = { "TVListing1954", "PawnTicket", "ArmyMemo", "JulietReport", "VisitorJournal", "NameBadge", "RadioLog" }
local function mediaId(name) return "KV_" .. name end

-- LORE: phrases de l'histoire encore à décider avec le joueur (30/11/2026). Pourquoi l'armée était déjà là quand la
-- soucoupe est tombée reste un MYSTÈRE : les papiers ne l'expliquent jamais, ils laissent seulement voir que la soucoupe
-- et l'épidémie sont arrivées le même soir (le 4 juillet 1993). Une phrase par papier, facile à changer : le banc
-- vérifie qu'elle est là (FR et EN), et qu'aucun papier ne donne de raison (LORE_FORBIDDEN).
local LORE_SENTENCES = {
    -- LORE: le rapport dit que le poste était là avant, sans dire pourquoi.
    { "Print_Text_KV_JulietReport_info", FR = "Le poste était déjà en place avant la chute. Ce rapport n'a pas à dire pourquoi.",
      EN = "The post was already in place before the fall. This report has no need to say why.",
      ES = "El puesto ya estaba allí antes de la caída. Este informe no tiene que decir por qué.",
      PTBR = "O posto já estava no lugar antes da queda. Este relatório não precisa dizer por quê.",
      RU = "Пост уже стоял там до падения. Этот рапорт не обязан объяснять почему." },
    -- LORE: la note fait remarquer que la soucoupe et les premiers morts relevés sont du même soir.
    { "Print_Text_KV_ArmyMemo_info", FR = "6. L'appareil est tombé le 4 au soir. Les premiers morts se sont relevés le même soir. N'en tirez aucune conclusion.",
      EN = "6. The craft came down on the evening of the 4th. The first dead got up the same evening. Draw no conclusions.",
      ES = "6. El aparato cayó la noche del 4. Los primeros muertos se levantaron esa misma noche. No saquen conclusiones.",
      PTBR = "6. O aparelho caiu na noite do dia 4. Os primeiros mortos se levantaram na mesma noite. Não tirem conclusões.",
      RU = "6. Аппарат упал вечером 4-го. Первые мёртвые поднялись в тот же вечер. Никаких выводов не делать." },
    -- LORE: les visiteurs tombent « au milieu d'un camp de voisins en vert », sans savoir pourquoi ils sont là.
    { "Print_Text_KV_VisitorJournal_info", FR = "au milieu d'un camp de voisins en vert", EN = "in the middle of a camp of neighbors in green",
      ES = "en medio de un campamento de vecinos de verde", PTBR = "no meio de um acampamento de vizinhos de verde",
      RU = "посреди лагеря соседей в зелёном" },
}
-- Mots qui donneraient une raison à la présence de l'armée (à ne jamais écrire dans les papiers). ES et PTBR :
-- « por qué » / « por quê » (pourquoi) sont permis, « porque » (parce que) ne l'est pas.
local LORE_FORBIDDEN = { FR = { "parce que", "à cause de", "pour surveiller", "pour garder", "pour attendre", "pour une autre affaire" },
                         EN = { "because", "to watch", "to guard", "waiting for", "on another matter" },
                         ES = { "porque", "a causa de", "debido a", "para vigilar", "para custodiar", "a la espera de", "por otro asunto" },
                         PTBR = { "porque", "por causa de", "devido a", "para vigiar", "para guardar", "à espera de", "esperando por",
                                  "por outro assunto" },
                         RU = { "потому что", "из-за", "так как", "чтобы следить", "чтобы охранять", "в ожидании", "по другому делу" } }
-- Repères de l'histoire dans chaque langue (L3 § 1 et § 8) : le cahier de l'opérateur radio va du 4 au 6 juillet,
-- entend la balise sur 243,0 MHz (point décimal hors FR, comme le jeu et l'écran radio), garde l'heure de la chute du
-- rapport et ne dit jamais que l'avion a été abattu ni qu'on a tiré (règle 5 : « tombé », « perdu ») ; la note est du
-- 6 juillet 1993, le rapport du 5 et la soucoupe s'y casse en deux.
local LORE_MARKS = {
    EN = { log = { "July 4", "July 6" }, freq = "243.0", fall = "10:52 p.m.", logForbidden = { "shot down", "shoot", "fired" },
           memo = "July 6, 1993", report = "July 5, 1993", broke = "broke in two" },
    FR = { log = { "4 juillet", "6 juillet" }, freq = "243,0", fall = "22 h 52", logForbidden = { "abattu", "tir ", "tiré" },
           memo = "6 juillet 1993", report = "5 juillet 1993", broke = "cassé en deux" },
    ES = { log = { "4 de julio", "6 de julio" }, freq = "243.0", fall = "22:52", logForbidden = { "derribad", "dispar", "abatid" },
           memo = "6 de julio de 1993", report = "5 de julio de 1993", broke = "partió en dos" },
    PTBR = { log = { "4 de julho", "6 de julho" }, freq = "243.0", fall = "22h52", logForbidden = { "abatid", "derrubad", "dispar", "atir" },
             memo = "6 de julho de 1993", report = "5 de julho de 1993", broke = "partiu em dois" },
    RU = { log = { "4 июля", "6 июля" }, freq = "243.0", fall = "22:52", logForbidden = { "сбит", "сбил", "выстрел", "стрел", "огонь" },
           memo = "6 июля 1993", report = "5 июля 1993", broke = "раскололся надвое" },
}
-- Langues du mod. RULES : langue dont une copie suit les règles (ES_MX, ES_CL et AR sont des copies de ES : sans copie, ces
-- joueurs verraient l'anglais, leur language.json n'ayant pas de « base » : Translator.forLanguageStack, jeu 42.22.2).
-- PAPERLESS : pas de Print_Media ni de Print_Text. Le jeu écrit les papiers (PZAPI/ui/organisms/PrintMedia.lua) avec
-- les polices SDF de media/fonts/ (SdfOldRegular, SdfCaveat, SdfOldBold sur la feuille ; SdfRegular pour la vue
-- « texte » et le titre de la fenêtre), qu'aucune langue ne remplace (media/fonts/CN/fonts.txt n'en parle pas) et qui
-- n'ont aucun caractère chinois : un caractère absent n'est pas dessiné (feuille) ou devient « ? » (SdfRegular),
-- AtomUIText.updateInternalValues. Les papiers chinois du jeu ont le même défaut. Le joueur chinois lit l'anglais.
local LANGS = { "EN", "FR", "ES", "ES_MX", "ES_CL", "AR", "PTBR", "RU", "CN" }
local RULES = { ES_MX = "ES", ES_CL = "ES", AR = "ES" }
local PAPERLESS = { CN = true }
local function rulesOf(lang) return RULES[lang] or lang end

-- ================================================================== 1. scripts des objets
print("== 1. scripts des objets (KV_Lore.txt)")
local function parseScript(src)
    src = src:gsub("/%*.-%*/", "")
    local module = src:match("module%s+([%w_]+)")
    local items = {}
    for name, body in src:gmatch("item%s+([%w_]+)%s*(%b{})") do
        local fields = {}
        for line in body:sub(2, -2):gmatch("[^\n]+") do
            local k, v = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*,%s*$")
            if k then
                check(fields[k] == nil, "champ " .. k .. " deux fois dans " .. name)
                fields[k] = v
            elseif line:match("%S") then
                check(false, "ligne illisible dans l'objet " .. name .. " : " .. line)
            end
        end
        items[name] = fields
    end
    return module, items
end
local scriptPath = MEDIA .. "/scripts/KnoxVisitor/KV_Lore.txt"
local scriptSrc = readFile(scriptPath)
assert(scriptSrc, "introuvable : " .. scriptPath)
local MODULE, ITEMS = parseScript(scriptSrc)
check(MODULE == "KnoxVisitor", "module KnoxVisitor attendu")
-- Champs des objets de littérature acceptés par le jeu (Item.DoParam ; pz-scripts-data blocks/item.yaml).
local KNOWN = { DisplayCategory = true, ItemType = true, Weight = true, Icon = true, ReadType = true, StaticModel = true,
                WorldStaticModel = true, Tags = true, Tooltip = true, OnCreate = true }
local ON_CREATE = {}                       -- nom complet -> fonction OnCreate (pour les objets créés par le banc)
local nItems = 0
for name, f in pairs(ITEMS) do
    nItems = nItems + 1
    for k in pairs(f) do check(KNOWN[k], name .. " : champ inconnu " .. k) end
    for _, k in ipairs({ "DisplayCategory", "ItemType", "Weight", "Icon", "ReadType", "StaticModel", "WorldStaticModel",
                         "Tooltip", "OnCreate" }) do
        check(f[k] ~= nil, name .. " : champ " .. k .. " manquant")
    end
    check(f.ItemType == "base:literature", name .. " : ItemType = base:literature attendu")
    check(tonumber(f.Weight) and tonumber(f.Weight) > 0 and tonumber(f.Weight) <= 0.5, name .. " : poids d'un papier")
    check(f.ReadType == "newspaper" or f.ReadType == "book" or f.ReadType == "photo", name .. " : ReadType")
    check(f.OnCreate == "KnoxVisitor.Lore.onCreate", name .. " : OnCreate = KnoxVisitor.Lore.onCreate attendu")
    check(f.Tooltip == "Tooltip_KV_" .. name, name .. " : Tooltip = Tooltip_KV_" .. name)
    check(f.DisplayCategory == "Literature" or f.DisplayCategory == "Memento", name .. " : DisplayCategory")
    -- le jeu joue le son d'un livre si le type contient « Book » (ISReadABook:isBook) : ce sont des papiers
    check(not name:find("Book", 1, true), name .. " : « Book » dans le nom changerait le son de lecture")
    if f.OnCreate then ON_CREATE[MODULE .. "." .. name] = f.OnCreate end
end
check(nItems == #ITEM_NAMES, #ITEM_NAMES .. " objets attendus, " .. nItems .. " trouvés")
for _, n in ipairs(ITEM_NAMES) do check(ITEMS[n] ~= nil, "objet " .. n .. " absent du script") end
local iconList = {}
for _, n in ipairs(ITEM_NAMES) do table.insert(iconList, n .. "=" .. tostring(ITEMS[n] and ITEMS[n].Icon)) end
say("%d objets, champs connus du jeu ; icônes : %s", nItems, table.concat(iconList, ", "))

-- ================================================================== 2. traductions
print("== 2. traductions (" .. "EN, FR, ES, ES_MX, ES_CL, AR, PTBR, RU, CN" .. ")")
-- Lecteur JSON strict d'un objet { "clé": "texte", ... } : refuse le JSON invalide et les clés en double.
local function parseJSON(src, where)
    local i, n = 1, #src
    local function ws() while i <= n and src:sub(i, i):match("%s") do i = i + 1 end end
    local function err(m) error(where .. " : JSON invalide (" .. m .. ") vers l'octet " .. i, 0) end
    local function str()
        if src:sub(i, i) ~= '"' then err("chaîne attendue") end
        i = i + 1
        local out = {}
        while true do
            local c = src:sub(i, i)
            if c == "" then err("chaîne non fermée") end
            if c == '"' then i = i + 1; break end
            if c == "\\" then
                local e = src:sub(i + 1, i + 1)
                local map = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }
                if map[e] then table.insert(out, map[e]); i = i + 2
                elseif e == "u" then
                    local h = src:sub(i + 2, i + 5)
                    if not h:match("^%x%x%x%x$") then err("\\u") end
                    table.insert(out, utf8.char(tonumber(h, 16))); i = i + 6
                else err("échappement \\" .. e) end
            else
                if c:byte() < 32 then err("caractère de contrôle") end
                table.insert(out, c); i = i + 1
            end
        end
        return table.concat(out)
    end
    local obj, dup = {}, {}
    ws(); if src:sub(i, i) ~= "{" then err("{ attendu") end
    i = i + 1; ws()
    if src:sub(i, i) == "}" then i = i + 1
    else
        while true do
            ws(); local k = str(); ws()
            if src:sub(i, i) ~= ":" then err(": attendu") end
            i = i + 1; ws()
            local v = str()
            if obj[k] ~= nil then table.insert(dup, k) end
            obj[k] = v
            ws()
            local c = src:sub(i, i)
            if c == "," then i = i + 1
            elseif c == "}" then i = i + 1; break
            else err(", ou } attendu") end
        end
    end
    ws(); if i <= n then err("texte après }") end
    return obj, dup
end
local TR = {}                                  -- TR[langue][fichier] = table
local FILES = { "ItemName.json", "Tooltip.json", "IG_UI.json", "Sandbox.json", "Print_Media.json", "Print_Text.json",
                "UI.json" }
local PAPER_FILES = { ["Print_Media.json"] = true, ["Print_Text.json"] = true }
local function expected(lang, file) return not (PAPERLESS[lang] and PAPER_FILES[file]) end
local TDIR = ROOT .. "/shared/Translate/"
-- dossiers de langue : exactement LANGS (une langue ajoutée doit l'être aussi ici), jamais de language.json (il
-- remplacerait la langue du jeu : Languages.loadTranslateDirectory)
do
    local want, found = {}, {}
    for _, l in ipairs(LANGS) do want[l] = true end
    local p = io.popen('ls "' .. TDIR .. '"')
    for d in p:lines() do
        found[d] = true
        check(want[d], "dossier de langue inattendu : Translate/" .. d .. " (l'ajouter à LANGS dans ce banc)")
    end
    p:close()
    for _, l in ipairs(LANGS) do
        check(found[l], "dossier de langue manquant : Translate/" .. l)
        check(not exists(TDIR .. l .. "/language.json"), l .. "/language.json : il remplacerait la langue du jeu")
    end
end
for _, lang in ipairs(LANGS) do
    TR[lang] = {}
    for _, file in ipairs(FILES) do
        local src = readFile(TDIR .. lang .. "/" .. file)
        if not expected(lang, file) then
            check(src == nil, lang .. "/" .. file .. " : pas de papiers dans cette langue (les polices des papiers n'en ont "
                .. "aucun caractère : feuille vide, « ? » dans la vue texte ; le joueur lit l'anglais)")
        elseif check(src ~= nil, "fichier manquant : " .. lang .. "/" .. file) then
            local ok, obj, dup = pcall(parseJSON, src, lang .. "/" .. file)
            if check(ok, tostring(obj)) then
                check(#dup == 0, lang .. "/" .. file .. " : clé en double " .. table.concat(dup, ", "))
                TR[lang][file] = obj
            end
        end
    end
end
-- Mod.json : la description de la liste des mods dans la langue du joueur (Translator.readModTranslation) ; le nom
-- du mod reste en anglais (pas de clé « name ») ; EN n'en a pas besoin (mod.info est en anglais)
for _, lang in ipairs(LANGS) do
    local src = readFile(TDIR .. lang .. "/Mod.json")
    if lang == "EN" then
        check(src == nil, "EN/Mod.json : inutile, la description anglaise est celle de mod.info")
    elseif check(src ~= nil, lang .. "/Mod.json manquant : description de la liste des mods") then
        local ok, obj = pcall(parseJSON, src, lang .. "/Mod.json")
        if check(ok, tostring(obj)) then
            local n = 0
            for k in pairs(obj) do
                n = n + 1
                check(k == "description", lang .. "/Mod.json : clé « " .. k .. " » (seulement description)")
            end
            check(n == 1 and (obj.description or ""):match("%S"), lang .. "/Mod.json : une description non vide")
        end
    end
end
-- copies : ES_MX, ES_CL et AR = ES, fichier pour fichier
for copy, base in pairs(RULES) do
    local list = { "Mod.json" }
    for _, f in ipairs(FILES) do list[#list + 1] = f end
    for _, f in ipairs(list) do
        check(readFile(TDIR .. copy .. "/" .. f) == readFile(TDIR .. base .. "/" .. f), copy .. "/" .. f .. " : copie exacte de " .. base .. " attendue")
    end
end
-- mêmes clés que EN, textes non vides
local nKeys = 0
for _, file in ipairs(FILES) do
    local en = TR.EN[file] or {}
    for _ in pairs(en) do nKeys = nKeys + 1 end
    for _, lang in ipairs(LANGS) do
        local t = TR[lang][file]
        if lang ~= "EN" and expected(lang, file) then
            t = t or {}
            for k in pairs(en) do check(t[k] ~= nil, lang .. "/" .. file .. " : clé manquante " .. k) end
            for k in pairs(t) do check(en[k] ~= nil, lang .. "/" .. file .. " : clé en trop " .. k) end
        end
        for k, v in pairs(t or {}) do check(v:match("%S"), lang .. "/" .. file .. " : texte vide pour " .. k) end
    end
end
local function need(file, key)
    for _, lang in ipairs(LANGS) do
        if expected(lang, file) then
            check(TR[lang][file] and TR[lang][file][key], lang .. "/" .. file .. " : clé " .. tostring(key) .. " manquante")
        end
    end
end
for name, f in pairs(ITEMS) do
    need("ItemName.json", MODULE .. "." .. name)
    need("Tooltip.json", f.Tooltip)
end
for _, name in ipairs(ITEM_NAMES) do
    local id = mediaId(name)
    need("Print_Media.json", "Print_Media_" .. id .. "_title")
    need("Print_Media.json", "Print_Media_" .. id .. "_info")
    need("Print_Text.json", "Print_Text_" .. id .. "_info")
end
need("ItemName.json", "KnoxVisitor.VisitorRay")
need("Tooltip.json", "Tooltip_KV_VisitorRay")
need("Sandbox.json", "Sandbox_KnoxVisitor_LoreLoot")
need("Sandbox.json", "Sandbox_KnoxVisitor_LoreLoot_tooltip")
-- l'histoire : 4 juillet 1993, le poste de l'armée déjà là, la soucoupe cassée en deux ; plus de « secteur 7 »
for _, lang in ipairs(LANGS) do
    for _, file in ipairs(FILES) do
        for k, v in pairs(TR[lang][file] or {}) do
            local low = v:lower()
            for _, w in ipairs({ "secteur 7", "sector 7", "сектор 7", "7区" }) do
                check(not low:find(w, 1, true), lang .. "/" .. file .. " " .. k .. " : « " .. w .. " » est devenu la Zone Juliet")
            end
        end
    end
end
for _, lang in ipairs(LANGS) do
    if not PAPERLESS[lang] then
        local R = rulesOf(lang)
        local pt = TR[lang]["Print_Text.json"] or {}
        for _, ls in ipairs(LORE_SENTENCES) do
            -- LORE: si le joueur change une de ces phrases, la changer ici et dans le JSON de chaque langue
            check(ls[R] and (pt[ls[1]] or ""):find(ls[R], 1, true), lang .. " " .. ls[1] .. " : phrase de l'histoire absente : " .. tostring(ls[R]))
        end
        for _, name in ipairs({ "ArmyMemo", "JulietReport", "VisitorJournal", "RadioLog" }) do
            local text = (pt["Print_Text_KV_" .. name .. "_info"] or ""):lower()
            for _, w in ipairs(LORE_FORBIDDEN[R] or {}) do
                check(not text:find(w, 1, true), lang .. " " .. name .. " : « " .. w .. " » expliquerait pourquoi l'armée était là")
            end
        end
        check(LORE_FORBIDDEN[R] and LORE_MARKS[R], lang .. " : mots interdits et repères de l'histoire à écrire dans ce banc")
        -- 0.5.0 : le cahier de l'opérateur radio (L3 § 8, étape 5) : du 4 au 6 juillet, la balise sur 243,0, « tombé »
        -- et jamais « abattu » ni « tir » (L3 § 1, règle 5), l'heure de la chute (22 h 52) comme le rapport
        local M = LORE_MARKS[R] or { log = {}, logForbidden = {} }
        local log = pt.Print_Text_KV_RadioLog_info or ""
        local low = log:lower()
        check(log:find(M.log[1] or "?", 1, true) and log:find(M.log[2] or "?", 1, true), lang .. " : le cahier va du 4 au 6 juillet")
        check(log:find(M.freq or "?", 1, true), lang .. " : le cahier entend la balise sur " .. tostring(M.freq) .. " MHz")
        check(log:find(M.fall or "?", 1, true), lang .. " : la chute à " .. tostring(M.fall) .. ", comme le rapport")
        for _, w in ipairs(M.logForbidden) do
            check(not low:find(w, 1, true), lang .. " : le cahier ne dit jamais « " .. w .. " »")
        end
        local memo, report = pt.Print_Text_KV_ArmyMemo_info or "", pt.Print_Text_KV_JulietReport_info or ""
        check(memo:find(M.memo or "?", 1, true), lang .. " : la note est du 6 juillet 1993")
        check(report:find(M.report or "?", 1, true) and report:find(M.broke or "?", 1, true), lang .. " : le rapport (5 juillet) : soucoupe cassée en deux")
        -- les repères gardés tels quels dans toutes les langues
        check(log:find("WHIPPOORWILL 2", 1, true) and report:find("K-7", 1, true) and memo:find("58-K", 1, true)
              and memo:find("XM-58", 1, true) and memo:find("57-E", 1, true), lang .. " : WHIPPOORWILL 2, K-7, 58-K, XM-58, 57-E gardés")
    end
end
-- 0.5.1 (relecture de stabilisation, I1 et I2) : les textes montrés au joueur suivent le code. Depuis la 0.4.1, les
-- soldats portent la tenue du jeu ArmyCamoGreen : plus de masque à gaz, de gilet pare-balles ni d'opérateurs radio ;
-- le dortoir brûlé du poste a disparu en 0.4.0. Et la page Workshop annonce la version de mod.info.
do
    local FORBIDDEN = { "gas mask", "bulletproof", "radio operators", "dormitor", "masque à gaz", "gilet pare-balles",
                        "opérateurs radio", "dortoir", "máscara antigás", "antibalas", "operadores de radio", "máscara de gás",
                        "colete balístico", "operadores de rádio", "dormitório", "противогаз", "бронежилет", "радисты",
                        "радистов", "казарм", "防毒面具", "防弹", "宿舍" }
    local function scan(name, text)
        local low = text:lower()
        for _, w in ipairs(FORBIDDEN) do
            check(not low:find(w, 1, true), name .. " : « " .. w .. " » ne correspond plus au site (0.4.1)")
        end
    end
    for _, lang in ipairs(LANGS) do
        for _, f in ipairs({ "Sandbox.json", "Tooltip.json", "IG_UI.json" }) do
            local s = readFile(TDIR .. lang .. "/" .. f)
            if s then scan(lang .. "/" .. f, s) end
        end
    end
    local ws = readFile(MEDIA .. "/../../../../../workshop.txt")
    local info = readFile(MEDIA .. "/../mod.info")
    if ws and info then
        scan("workshop.txt", ws)
        local mv = info:match("\nmodversion=([%d%.]+)")
        local wv = ws:match("Version ([%d%.]+%d)")
        check(mv ~= nil and wv == mv, "workshop.txt annonce la version " .. tostring(wv) .. ", mod.info dit " .. tostring(mv))
    end -- sinon : banc lancé sur une copie du seul dossier media (mutations) : rien à comparer
end

-- Polices du jeu (fichiers .fnt AngelCode) : avance de chaque caractère, crénages, hauteur de ligne. Le jeu lit
-- media/fonts/EN/fonts.txt puis media/fonts/<langue>/fonts.txt (TextManager.Init) ; une police « sdf » est dans
-- media/fonts/, les autres dans media/fonts/<dossier>/1x/ (taille de police automatique à 1080 lignes : « 1x »,
-- Core.getOptionFontSizeReal). nil sans les fichiers du jeu.
local FONT_FILES, FONT_TABLES = {}, {}
local function loadFnt(path)
    if FONT_FILES[path] ~= nil then return FONT_FILES[path] or nil end
    local src = readFile(path)
    if not src then FONT_FILES[path] = false; return nil end
    local f = { adv = {}, kern = {}, max = -1, lineHeight = tonumber(src:match("lineHeight=(%d+)")) }
    for sid, adv in src:gmatch("char id=(%d+)[^\n]-xadvance=(%-?%d+)") do
        local id = tonumber(sid)
        f.adv[id] = tonumber(adv)
        if id > f.max then f.max = id end
    end
    for a, b, n in src:gmatch("kerning first=(%d+)%s+second=(%d+)%s+amount=(%-?%d+)") do
        f.kern[tonumber(a) * 65536 + tonumber(b)] = tonumber(n)
    end
    FONT_FILES[path] = f
    return f
end
local function gameFont(lang, name)
    local t = FONT_TABLES[lang]
    if not t then
        t = {}
        for _, d in ipairs({ "EN", lang }) do
            local src = readFile(GAME .. "/fonts/" .. d .. "/fonts.txt")
            for fname, body in (src or ""):gmatch("font%s+([%w_]+)%s*(%b{})") do
                local fnt = body:match("fnt%s*=%s*([^,%s}]+)")
                if fnt then t[fname] = { dir = d, fnt = fnt, sdf = body:find("type%s*=%s*sdf") ~= nil } end
            end
        end
        FONT_TABLES[lang] = t
    end
    local e = t[name]
    if not e then return nil end
    if e.sdf then return loadFnt(GAME .. "/fonts/" .. e.fnt) end
    return loadFnt(GAME .. "/fonts/" .. e.dir .. "/1x/" .. e.fnt) or loadFnt(GAME .. "/fonts/" .. e.fnt)
end
-- Un caractère que la police n'a pas : au-delà de sa table, « ? » ; dans la table sans glyphe, rien
-- (AtomUIText.updateInternalValues, AngelCodeFont : table de taille id maximal + 1).
local function glyph(font, c)
    if c > font.max then return 63, true end
    return c, font.adv[c] == nil
end
-- Largeur d'une ligne sans retour à la ligne (tampons, conseils de chargement), en pixels de la police.
local function lineWidth(s, font)
    local x, prev = 0, nil
    for _, c in utf8.codes(s) do
        local g = glyph(font, c)
        if font.adv[g] then
            if prev then x = x + (font.kern[prev * 65536 + g] or 0) end
            x = x + font.adv[g]
            prev = g
        end
    end
    return x
end
-- Nombre de lignes à l'écran d'un texte d'AtomUIText avec autoWidth (AtomUIText.updateInternalValues, 1re boucle) :
-- une ligne passe à la suivante à la dernière espace vue, dès que la largeur atteint autoWidth ; sans espace, pas de
-- coupure. Rend aussi les caractères que la police n'a pas.
local function wrapLines(text, font, autoWidth)
    local lastSpace, x, xAtSpace, prev, lines, missing = -1, 0, 0, nil, 1, {}
    local i = 0
    for _, c in utf8.codes(text) do
        i = i + 1
        if c == 10 then
            x, lastSpace, lines = 0, -1, lines + 1
        else
            if c == 32 then lastSpace, xAtSpace = i, x end
            if x >= autoWidth and lastSpace ~= -1 then
                lastSpace, lines, x = -1, lines + 1, x - xAtSpace
            end
            local g, absent = glyph(font, c)
            if absent then missing[utf8.char(c)] = true end
            if font.adv[g] then
                if prev then x = x + (font.kern[prev * 65536 + g] or 0) end
                prev = g
                x = x + font.adv[g]
            end
        end
    end
    return lines, missing
end
local function keysOf(t)
    local out = {}
    for k in pairs(t) do out[#out + 1] = k end
    table.sort(out)
    return table.concat(out)
end
local function absentFrom(s, font)
    local miss = {}
    for _, c in utf8.codes(s) do
        local _, absent = glyph(font, c)
        if absent and c ~= 10 then miss[utf8.char(c)] = true end
    end
    return keysOf(miss)
end
local FONTS_OK = gameFont("EN", "SdfOldRegular") ~= nil and gameFont("EN", "NewMedium") ~= nil

-- conseils de l'écran de chargement : le jeu prend les clés qui commencent par UI_quick_tip (et UI_quick_tip_joke)
-- (GameLoadingState : loadQuickTipList, chaînes « UI_quick_tip » et « UI_quick_tip_joke » de la classe). Il en écrit
-- un sur une seule ligne, centrée, sans retour à la ligne, en bas de l'écran (GameLoadingState.doQuickTips :
-- TextManager.DrawStringCentre(UIFont.NewMedium, largeur / 2, hauteur - 40, ...)). Limite : 1280 pixels avec la
-- police NewMedium de la langue en « 1x » (celle de 1920 x 1080 en taille automatique) : le conseil tient en entier
-- même sur un écran de 1280 de large, et reste plus court que le plus long conseil anglais du jeu (1374 pixels).
-- Sans les polices du jeu : moins de 160 caractères (80 en chinois, deux fois plus larges).
local TIP_MAX_PX = 1280
local tipWidest = {}
for _, lang in ipairs(LANGS) do
    local n = 0
    local font = gameFont(lang, "NewMedium")
    for k, v in pairs(TR[lang]["UI.json"] or {}) do
        if k:match("^UI_quick_tip") then
            if k:match("^UI_quick_tip.*KV") then n = n + 1 end
            check(not v:find("%", 1, true), lang .. " " .. k .. " : conseil sans %")
            if font then
                local w = lineWidth(v, font)
                if w > (tipWidest[lang] or 0) then tipWidest[lang] = w end
                check(w <= TIP_MAX_PX, string.format("%s %s : %.0f pixels de large (%d au plus : une seule ligne à l'écran)", lang, k, w, TIP_MAX_PX))
            else
                check(utf8.len(v) < (lang == "CN" and 80 or 160), lang .. " " .. k .. " : conseil court")
            end
        else
            -- intégration 0.1.0 : les options du joueur de la Lame du Visiteur (lot « lame », UI_KV_Blade*) sont aussi
            -- dans UI.json ; toute autre clé est inattendue
            check(k:match("^UI_KV_Blade"), lang .. "/UI.json : clé inattendue " .. k)
        end
    end
    check(n >= 2 and n <= 3, lang .. " : 2 ou 3 conseils d'écran de chargement attendus, " .. n)
end
-- textes des imprimés : 4 à 10 lignes, pas de < > ^ (mise en page du jeu), pas de %, repère {texte} à sa place ; la
-- mise en page est celle de EN, sauf le texte et la place des tampons ; le texte tient sur la feuille et ses caractères
-- sont dans les polices des papiers
local LAYOUT_TEXTURES = {}
local STAMP = "(<type:text, )x:%-?%d+, y:%-?%d+(, [^>]*font:SdfOldBold>)[^<]*"
local function elements(layout)
    local out = {}
    for params, text in layout:gmatch("<([^>]*)>([^<]*)") do
        local p = {}
        for kv in params:gmatch("[^,]+") do
            local k, v = kv:match("^%s*([%w_]+)%s*:%s*(.-)%s*$")
            if k then p[k] = v end
        end
        out[#out + 1] = { p = p, text = text }
    end
    return out
end
local fill = {}                                  -- fill[langue] = { part de la place prise, papier }
for _, lang in ipairs(LANGS) do
    if not PAPERLESS[lang] then
    for _, name in ipairs(ITEM_NAMES) do
        local id = mediaId(name)
        local text = (TR[lang]["Print_Text.json"] or {})["Print_Text_" .. id .. "_info"] or ""
        local title = (TR[lang]["Print_Media.json"] or {})["Print_Media_" .. id .. "_title"] or ""
        local layout = (TR[lang]["Print_Media.json"] or {})["Print_Media_" .. id .. "_info"] or ""
        local lines = 0
        for line in (text .. "\\n"):gmatch("(.-)\\n") do if line:match("%S") then lines = lines + 1 end end
        check(lines >= 4 and lines <= 10, string.format("%s %s : %d lignes (4 à 10 attendues)", lang, id, lines))
        check(not text:find("[<>%^]"), lang .. " " .. id .. " : < > ^ interdits dans le texte (mise en page du jeu)")
        check(not text:find("%", 1, true) and not layout:find("%", 1, true), lang .. " " .. id .. " : pas de % (le traducteur du jeu s'en sert)")
        check(not text:find("\n", 1, true), lang .. " " .. id .. " : retours à la ligne écrits \\\\n comme le jeu")
        check(not text:find("{", 1, true), lang .. " " .. id .. " : pas de repère { } dans le texte")
        local _, nTexte = layout:gsub("{texte}", "")
        check(nTexte == 1, lang .. " " .. id .. " : la mise en page doit avoir un seul repère {texte}")
        check(layout:match("^<type:parent, width:%d+, height:%d+>"), lang .. " " .. id .. " : la mise en page commence par type:parent")
        local enLayout = (TR.EN["Print_Media.json"] or {})["Print_Media_" .. id .. "_info"] or ""
        check(layout:gsub(STAMP, "%1x:#, y:#%2") == enLayout:gsub(STAMP, "%1x:#, y:#%2"),
              lang .. " " .. id .. " : mise en page différente de EN (seuls le texte et la place des tampons changent)")
        for elem in layout:gmatch("<([^>]*)>") do
            check(elem:match("^type:"), lang .. " " .. id .. " : élément sans type : " .. elem)
            for kv in elem:gmatch("[^,]+") do
                check(kv:find(":", 1, true), lang .. " " .. id .. " : paramètre sans « : » dans la mise en page : " .. kv)
            end
            local tex = elem:match("texture:([^,]+)")
            if tex and tex:find("/", 1, true) then LAYOUT_TEXTURES[tex] = true end
            local font = elem:match("font:([%w_]+)")
            if font then
                check(({ SdfOldRegular = 1, SdfOldBold = 1, SdfCaveat = 1, SdfRegular = 1, SdfBold = 1, SdfRobertoSans = 1 })[font],
                      lang .. " " .. id .. " : police inconnue " .. font)
            end
        end
        if not FONTS_OK then
            check(utf8.len(text) and utf8.len(text) <= 900, string.format("%s %s : %d caractères (900 au plus sans les polices du jeu)",
                  lang, id, utf8.len(text) or -1))
        else
            local elems = elements(layout)
            local W, H = tonumber(elems[1].p.width), tonumber(elems[1].p.height)
            local te
            for _, e in ipairs(elems) do if e.text == "{texte}" then te = e end end
            local font = te and gameFont("EN", te.p.font or "SdfRegular")
            if check(font and W and H, lang .. " " .. id .. " : élément {texte} et sa police") then
                local body = text:gsub("\\n", "\n")
                local nLines, missing = wrapLines(body, font, tonumber(te.p.autoWidth) or 1e9)
                local top = tonumber(te.p.y)
                local bottom = top + nLines * font.lineHeight * tonumber(te.p.scaleY)
                local limit, below = H - top, "la marge du bas"
                for _, e in ipairs(elems) do
                    local y = tonumber(e.p.y or "")
                    if e ~= te and (e.p.type == "text" or e.p.type == "texture") and y and y > top and y < limit
                       and (e.p.height == nil or tonumber(e.p.height) < H - 20) then
                        limit, below = y, (e.p.type == "text" and "le tampon" or "un dessin")
                    end
                end
                check(bottom <= limit, string.format("%s %s : %d lignes à l'écran, le texte descend à %.0f px, plus bas que %s (%.0f px)",
                      lang, id, nLines, bottom, below, limit))
                local part = (bottom - top) / (limit - top)
                if part > ((fill[lang] or {})[1] or 0) then fill[lang] = { part, name } end
                check(next(missing) == nil, lang .. " " .. id .. " : caractères absents de la police " .. tostring(te.p.font)
                      .. " de la feuille : " .. keysOf(missing))
                -- vue « texte » (bouton carnet) : le texte en SdfRegular, le titre en SdfOldBold ; barre de la fenêtre :
                -- le titre en SdfRegular (PZAPI/ui/organisms/PrintMedia.lua, PZAPI/ui/atoms/Text.lua)
                local reg, bold = gameFont("EN", "SdfRegular"), gameFont("EN", "SdfOldBold")
                check(absentFrom(body, reg) == "", lang .. " " .. id .. " : caractères absents de SdfRegular (vue texte) : " .. absentFrom(body, reg))
                check(absentFrom(title, reg) == "" and absentFrom(title, bold) == "", lang .. " " .. id .. " : titre : caractères absents de SdfRegular ou SdfOldBold")
                -- tampons (texte en SdfOldBold sans autoWidth, « ^ » = ligne suivante) : sur la feuille, en entier
                for _, e in ipairs(elems) do
                    if e ~= te and e.p.type == "text" and e.text ~= "" then
                        local f = gameFont("EN", e.p.font or "SdfRegular")
                        local w, n = 0, 0
                        for l in (e.text .. "^"):gmatch("(.-)%^") do
                            n = n + 1
                            w = math.max(w, lineWidth(l, f))
                            check(absentFrom(l, f) == "", lang .. " " .. id .. " : tampon « " .. l .. " » : caractères absents de " .. tostring(e.p.font))
                        end
                        local x, y = tonumber(e.p.x), tonumber(e.p.y)
                        local sx, sy = tonumber(e.p.scaleX or 1), tonumber(e.p.scaleY or 1)
                        check(x >= 10 and x + w * sx <= W - 10 and y + n * f.lineHeight * sy <= H - 4,
                              string.format("%s %s : tampon « %s » hors de la feuille (x %.0f à %.0f, feuille %.0f x %.0f)", lang, id, e.text, x, x + w * sx, W, H))
                    end
                end
            end
        end
    end
    end
end
if FONTS_OK then
    local parts = {}
    for _, lang in ipairs(LANGS) do
        if fill[lang] then parts[#parts + 1] = string.format("%s %.0f %% (%s)", lang, fill[lang][1] * 100, fill[lang][2]) end
    end
    say("papiers : feuille la plus remplie par langue (hauteur du texte / place libre) : %s", table.concat(parts, ", "))
    parts = {}
    for _, lang in ipairs(LANGS) do parts[#parts + 1] = lang .. " " .. math.floor(tipWidest[lang] or 0) end
    say("conseils de chargement, le plus large en pixels (%d au plus) : %s", TIP_MAX_PX, table.concat(parts, ", "))
else
    say("polices du jeu introuvables : taille des papiers comptée en caractères (900 au plus)")
end
say("%d clés EN ; %d langues (%s), mêmes clés que EN, JSON valides sans doublon ; CN sans papiers ; textes de 4 à 10 lignes",
    nKeys, #LANGS, table.concat(LANGS, ", "))
-- option de partie
local sandboxSrc = readFile(MEDIA .. "/sandbox-options.txt") or ""
local opt = sandboxSrc:match("option KnoxVisitor%.LoreLoot%s*(%b{})")
if check(opt, "option KnoxVisitor.LoreLoot absente de sandbox-options.txt") then
    check(opt:find("type = double", 1, true) and opt:find("min = 0.0", 1, true) and opt:find("default = 1.0", 1, true)
          and opt:find("translation = KnoxVisitor_LoreLoot", 1, true) and opt:find("page = KnoxVisitor", 1, true),
          "option LoreLoot : type double, min 0, défaut 1, page et traduction")
end

-- ================================================================== 3. avec les fichiers du jeu
print("== 3. icônes, modèles, textures et listes de butin du jeu")
local LOOT_FILE = ROOT .. "/server/KnoxVisitor/KV_LoreLoot.lua"
local lootSrc = readFile(LOOT_FILE) or ""
local LOOT_LISTS = {}
for _, list in lootSrc:gmatch('{%s*([%d%.]+)%s*,%s*"([%w_]+)"%s*}') do LOOT_LISTS[list] = true end
local gameOk = exists(GAME .. "/scripts/generated/items/literature.txt")
if not gameOk then
    say("fichiers du jeu introuvables (%s) : partie sautée", GAME)
else
    -- icônes : celle d'un objet du jeu (Icon = X), ou une image 32 x 32 du mod (media/textures/Item_X.png)
    local icons = {}
    local p = io.popen('cat "' .. GAME .. '"/scripts/generated/items/*.txt 2>/dev/null')
    local allItems = p:read("a"); p:close()
    for v in allItems:gmatch("Icon%s*=%s*([%w_]+)") do icons[v] = true end
    for v in allItems:gmatch("IconsForTexture%s*=%s*([%w_;]+)") do for x in v:gmatch("[^;]+") do icons[x] = true end end
    local models = {}
    p = io.popen('grep -rhoE "^\\s*model [A-Za-z0-9_]+" "' .. GAME .. '/scripts" 2>/dev/null')
    for line in p:lines() do models[line:match("model%s+([%w_]+)")] = true end
    p:close()
    for name, f in pairs(ITEMS) do
        local png = readFile(MEDIA .. "/textures/Item_" .. tostring(f.Icon) .. ".png")
        local w, h
        if png and #png > 24 and png:sub(2, 4) == "PNG" then
            w = ((png:byte(17) * 256 + png:byte(18)) * 256 + png:byte(19)) * 256 + png:byte(20)
            h = ((png:byte(21) * 256 + png:byte(22)) * 256 + png:byte(23)) * 256 + png:byte(24)
        end
        check(icons[f.Icon] or (w == 32 and h == 32), name .. " : l'icône " .. tostring(f.Icon)
            .. " n'est ni celle d'un objet du jeu ni une image 32 x 32 du mod (media/textures/Item_" .. tostring(f.Icon) .. ".png)")
        check(models[f.StaticModel], name .. " : modèle " .. tostring(f.StaticModel) .. " absent des scripts du jeu")
        check(models[f.WorldStaticModel], name .. " : modèle " .. tostring(f.WorldStaticModel) .. " absent des scripts du jeu")
    end
    local nTex = 0
    for tex in pairs(LAYOUT_TEXTURES) do
        nTex = nTex + 1
        check(exists(GAME .. "/" .. tex:gsub("^media/", "")), "texture de mise en page absente du jeu : " .. tex)
    end
    -- listes de butin : définies dans ProceduralDistributions.lua ET tirées par un meuble d'une pièce (Distributions.lua)
    local proc = readFile(GAME .. "/lua/server/Items/ProceduralDistributions.lua") or ""
    local dist = readFile(GAME .. "/lua/server/Items/Distributions.lua") or ""
    local n = 0
    for list in pairs(LOOT_LISTS) do
        n = n + 1
        check(proc:find("\n%s*" .. list .. "%s*=%s*{"), "liste " .. list .. " absente de ProceduralDistributions.lua")
        check(dist:find('name="' .. list .. '"', 1, true), "liste " .. list .. " tirée par aucune pièce (Distributions.lua)")
    end
    -- deux listes connues pour ne (presque) jamais sortir en 42.22.2 (CHANGELOG 0.2.7)
    check(not LOOT_LISTS.LaboratoryLockers and not LOOT_LISTS.BookstoreMisc, "LaboratoryLockers / BookstoreMisc : listes qui ne sortent pas")
    say("icônes, modèles et %d textures du jeu trouvés ; %d listes de butin, toutes tirées par une pièce de Distributions.lua", nTex, n)
    -- Une liste citée par une pièce peut quand même ne jamais sortir : d'autres listes passent avant sur le meuble
    -- (BookstoreCinema, LibraryCinema : 0 % sur les étagères). loot_chance.py (skill pz-mod-docs) refait le choix
    -- de la liste du jeu (ItemPickerJava) : chaque liste doit donner une chance > 0 sur au moins un meuble.
    local LOOT_CHANCE = (os.getenv("HOME") or "") .. "/.claude/skills/pz-mod-docs/scripts/loot_chance.py"
    if not exists(LOOT_CHANCE) then
        say("loot_chance.py introuvable (%s) : chance par meuble non vérifiée", LOOT_CHANCE)
    else
        local nLive, nPairs = 0, 0
        for ft, body in lootSrc:gmatch('%["(KnoxVisitor%.[%w_]+)"%]%s*=%s*(%b{})') do
            local cmd = string.format('python3 -I -B "%s" --item %s --mod-loot "%s" --scripts "%s" 2>&1',
                LOOT_CHANCE, ft, LOOT_FILE, MEDIA .. "/scripts")
            local pp = io.popen(cmd)
            local out = pp:read("a"); pp:close()
            local live, section = {}, nil
            for line in out:gmatch("[^\n]+") do
                local l = line:match("^## liste ([%w_]+)")
                if l then
                    section = l; live[l] = live[l] or false
                elseif section then
                    local probs = line:match("P%(objet%) = (.+)$")
                    if probs then
                        for num in probs:gmatch("([%d%.]+) %%") do
                            if tonumber(num) and tonumber(num) > 0 then live[section] = true end
                        end
                    end
                end
            end
            for _, list in body:gmatch('{%s*([%d%.]+)%s*,%s*"([%w_]+)"%s*}') do
                nPairs = nPairs + 1
                if check(live[list] == true, ft .. " : la liste " .. list .. " ne sort jamais (loot_chance.py : 0 % sur tous ses meubles)") then
                    nLive = nLive + 1
                end
            end
        end
        say("loot_chance.py : %d couples objet / liste sur %d sortent vraiment sur au moins un meuble", nLive, nPairs)
    end
end

-- ================================================================== 4. monde simulé
print("== 4. monde simulé : printMedia, affichage, marque du site, butin, options, caisse du site")
local function lua51Env()
    local env = {}
    for _, k in ipairs({ "type", "tonumber", "tostring", "pairs", "ipairs", "select", "error", "assert", "pcall",
                         "xpcall", "setmetatable", "getmetatable", "rawget", "rawset", "rawequal", "print" }) do
        env[k] = _G[k]
    end
    env.unpack = table.unpack
    env.string, env.table, env.math = {}, {}, {}
    for k, v in pairs(string) do env.string[k] = v end
    for k, v in pairs(table) do env.table[k] = v end
    for k, v in pairs(math) do env.math[k] = v end
    env.math.random, env.math.randomseed = nil, nil            -- absents de Kahlua (comme next)
    env._G = env
    return env
end
local ALL_FILES = { "ItemName.json", "Tooltip.json", "IG_UI.json", "Sandbox.json", "Print_Media.json", "Print_Text.json", "UI.json" }
-- opts.mode : "solo" (défaut) ou "client" (un joueur du multijoueur) ; opts.lang ; opts.loreLoot, opts.lootMult
local function newWorld(opts)
    opts = opts or {}
    local lang = opts.lang or "FR"
    local env = lua51Env()
    local W = { env = env, handlers = {}, parses = 0, logs = {}, reveals = {} }
    env.Events = setmetatable({}, { __index = function(t, k)
        local e = { Add = function(f) W.handlers[k] = W.handlers[k] or {}; table.insert(W.handlers[k], f) end,
                    Remove = function() end }
        rawset(t, k, e); return e end })
    function W.fire(name, ...) for _, f in ipairs(W.handlers[name] or {}) do f(...) end end
    env.isClient = function() return opts.mode == "client" end
    env.isServer = function() return false end
    env.getDebug = function() return false end
    env.print = function(s) table.insert(W.logs, tostring(s)) end
    env.ZombRand = function() return 0 end
    env.instanceof = function() return false end
    env.ScriptManager = { instance = { getItem = function() return nil end } }
    env.SandboxVars = { KnoxVisitor = { LoreLoot = opts.loreLoot or 1.0 } }
    -- comme le jeu (Translator.forLanguageStack) : la langue du joueur, puis l'anglais clé par clé, puis la clé
    env.getText = function(k)
        for _, l in ipairs({ lang, "EN" }) do
            for _, file in ipairs(ALL_FILES) do
                local v = ((TR[l] or {})[file] or {})[k]
                if v then return v end
            end
        end
        return k
    end
    env.ItemPickerJava = { Parse = function() W.parses = W.parses + 1 end }
    -- listes de butin du jeu (avec un objet du jeu dedans)
    env.ProceduralDistributions = { list = {} }
    for list in pairs(LOOT_LISTS) do env.ProceduralDistributions.list[list] = { rolls = 4, items = { "Base.Vanilla", 5 } } end
    -- objets (opts.noOnCreate : objet créé sans OnCreate)
    local uid = 0
    function W.newItem(ft, noOnCreate)
        uid = uid + 1
        local it = { ft = ft, md = nil, id = uid }
        function it:getFullType() return self.ft end
        function it:getType() return (self.ft:gsub("^[^.]*%.", "")) end
        function it:getModData() self.md = self.md or {}; return self.md end
        function it:hasModData()
            if not self.md then return false end
            for _ in pairs(self.md) do return true end
            return false
        end
        local fnName = ON_CREATE[ft]
        if fnName and not noOnCreate then
            local fn = env
            for part in fnName:gmatch("[^.]+") do fn = fn and rawget(fn, part) end
            assert(type(fn) == "function", "OnCreate introuvable : " .. fnName)
            fn(it)
        end
        return it
    end
    W.player = { name = "lecteur" }
    -- la lecture, comme le jeu (ISReadABook.lua) : start (début) et displayPrintMedia (fin, l. 252-264)
    env.ISReadABook = { shown = {}, starts = 0 }
    function env.ISReadABook.start(self) env.ISReadABook.starts = env.ISReadABook.starts + 1 end
    function env.ISReadABook.displayPrintMedia(self)
        if opts.readerFails then error("panne volontaire du lecteur") end
        local val = self.item:getModData().printMedia
        table.insert(env.ISReadABook.shown, { id = val.id, title = env.getText(val.title), data = env.getText(val.info),
            text = string.gsub(env.getText(val.text), "\\n", "\n") })
    end
    -- chargement dans l'ordre du jeu : shared, client (pas sur un serveur), server
    local loaded = {}
    env.require = function(name)
        if loaded[name] then return end
        loaded[name] = true
        for _, sub in ipairs({ "shared", "client", "server" }) do
            local p = ROOT .. "/" .. sub .. "/" .. name .. ".lua"
            if exists(p) then local chunk = assert(loadfile(p, "t", env)); chunk(); return end
        end
        -- module du jeu (Items/ProceduralDistributions, TimedActions/ISReadABook) : déjà là
    end
    for _, f in ipairs({ "KnoxVisitor/KV_Core", "KnoxVisitor/KV_Effect", "KnoxVisitor/KV_Lore", "KnoxVisitor/KV_LoreClient",
                         "KnoxVisitor/KV_LoreLoot" }) do
        env.require(f)
    end
    W.fire("OnPreDistributionMerge")
    W.fire("OnInitGlobalModData", false)
    return W
end
local function show(W, item, player)
    W.env.ISReadABook.shown = {}
    W.env.ISReadABook.displayPrintMedia({ item = item, character = player or W.player, playerNum = 0 })
    return W.env.ISReadABook.shown[1]
end

-- 4a. tables et fonctions de l'histoire
local okW, W = pcall(newWorld, { lang = "FR" })
if not check(okW, "chargement du mod dans le monde simulé : " .. tostring(W)) then
    print("ÉCHEC : " .. failures .. " vérification(s)"); os.exit(1)
end
local env = W.env
local KVT = env.KnoxVisitor
local Lore = KVT and KVT.Lore
check(Lore and Lore.onCreate and Lore.ensureMedia and Lore.revealSite and Lore.wrapReader and Lore.LOOT, "fonctions de l'histoire chargées")
check(env.ISReadABook.KV_loreWrapped == true, "lecteur du jeu enveloppé (client)")
local nMedia = 0
for t, id in pairs(Lore.MEDIA) do
    nMedia = nMedia + 1
    check(ITEMS[t] ~= nil, "Lore.MEDIA : " .. t .. " absent du script")
    check(id == mediaId(t), "Lore.MEDIA : identifiant " .. id .. " (KV_" .. t .. " attendu)")
end
check(nMedia == #ITEM_NAMES, "Lore.MEDIA : " .. #ITEM_NAMES .. " imprimés attendus, " .. nMedia)
check(Lore.REPORT_ID == "KV_JulietReport", "Lore.REPORT_ID = KV_JulietReport")
-- objets de la caisse du site : table partagée lue par le code du site
local site = KVT.SITE_LORE_ITEMS
-- (0.5.0 : une entrée peut être { type = ..., where = ... } : le cahier de l'opérateur radio va dans la caisse J-07)
local function siteType(e) return type(e) == "table" and (e.type or e[1]) or e end
local inSite, siteWhere = {}, {}
if check(type(site) == "table" and #site >= 1 and #site <= 3, "KnoxVisitor.SITE_LORE_ITEMS : 1 à 3 objets") then
    for _, e in ipairs(site) do
        local ft = siteType(e)
        local t = type(ft) == "string" and ft:match("^KnoxVisitor%.([%w_]+)$")
        check(t and ITEMS[t] and ON_CREATE[ft], "SITE_LORE_ITEMS : " .. tostring(ft) .. " = objet de l'histoire du mod")
        check(t ~= "JulietReport", "SITE_LORE_ITEMS : pas le rapport (il sert à trouver le site)")
        if type(ft) == "string" then inSite[ft] = true; siteWhere[ft] = type(e) == "table" and e.where or "k7" end
    end
end
check(siteWhere["KnoxVisitor.RadioLog"] == "J07" and Lore.LOOT["KnoxVisitor.RadioLog"] == nil,
      "cahier de l'opérateur radio : seulement dans la caisse J-07 de la salle radio du poste (taille L), pas dans le butin")
check(inSite["KnoxVisitor.VisitorJournal"] and Lore.LOOT["KnoxVisitor.VisitorJournal"] == nil,
      "carnet du visiteur : seulement dans la caisse K-7 du site, plus dans le butin (0.1.3, plus de laboratoires)")
check(inSite["KnoxVisitor.NameBadge"] and Lore.LOOT["KnoxVisitor.NameBadge"] == nil,
      "badge de Junior : dans la caisse du site, pas dans le butin")
for _, name in ipairs(ITEM_NAMES) do
    local ft = "KnoxVisitor." .. name
    check(Lore.LOOT[ft] or inSite[ft], name .. " : trouvable (butin ou caisse du site)")
end
local siteNames = {}
for _, e in ipairs(site or {}) do siteNames[#siteNames + 1] = tostring(siteType(e)) .. " (" .. tostring(siteWhere[siteType(e)]) .. ")" end
say("%d imprimés ; caisses du site : %s", nMedia, table.concat(siteNames, ", "))

-- 4b. donnée printMedia posée par OnCreate (comme le jeu pour ses prospectus)
for _, name in ipairs(ITEM_NAMES) do
    local it = W.newItem("KnoxVisitor." .. name)
    local pm = it:getModData().printMedia
    local id = mediaId(name)
    check(pm and pm.id == id and pm.title == "Print_Media_" .. id .. "_title" and pm.info == "Print_Media_" .. id .. "_info"
          and pm.text == "Print_Text_" .. id .. "_info", name .. " : printMedia {id, title, info, text}")
    check(it:getModData().literatureTitle == "Print_Media_" .. id .. "_title", name .. " : literatureTitle = titre")
end
local other = W.newItem("Base.Flier")
Lore.onCreate(other)
check(not other:hasModData(), "onCreate sur un objet du jeu : rien")
Lore.onCreate(nil)

-- 4c. affichage FR : titre, texte, feuille remplie, getText remis
local realGetText = env.getText
for _, name in ipairs(ITEM_NAMES) do
    local id = mediaId(name)
    local s = show(W, W.newItem("KnoxVisitor." .. name))
    local wantText = TR.FR["Print_Text.json"]["Print_Text_" .. id .. "_info"]:gsub("\\n", "\n")
    check(s and s.title == TR.FR["Print_Media.json"]["Print_Media_" .. id .. "_title"], name .. " : titre FR de la fenêtre")
    check(s and s.text == wantText, name .. " : texte FR (retours à la ligne)")
    local firstLine = wantText:match("^[^\n]+")
    check(s and not s.data:find("{texte}", 1, true) and s.data:find(firstLine .. "^", 1, true), name .. " : texte écrit sur la feuille (^ pour les lignes)")
    check(env.getText == realGetText, name .. " : getText remis tel quel après l'affichage")
end
-- un imprimé du jeu ne passe pas par notre remplissage
local flier = W.newItem("Base.Flier")
flier:getModData().printMedia = { id = "KnoxKnews_July1", title = "T", info = "I", text = "X" }
local sf = show(W, flier)
check(sf and sf.text == "X" and sf.data == "I", "imprimé du jeu : textes du jeu intacts")
say("6 imprimés affichés en français ; imprimés du jeu intacts ; getText toujours remis")

-- 4d. la marque du site : fonction absente, présente, sans revealOnMap, en panne
local report = W.newItem("KnoxVisitor.JulietReport")
env.KnoxVisitor.Site = nil
local okA = pcall(show, W, report)
check(okA, "rapport lu sans KnoxVisitor.Site : pas d'erreur")
local calls = {}
env.KnoxVisitor.Site = { revealOnMap = function(p) table.insert(calls, p) end }
local s7 = show(W, report)
check(#calls == 1 and calls[1] == W.player, "rapport lu : KnoxVisitor.Site.revealOnMap(lecteur) appelée une fois, " .. #calls)
check(s7 and s7.title == TR.FR["Print_Media.json"]["Print_Media_KV_JulietReport_title"], "rapport : la fenêtre s'ouvre aussi")
local p2 = { name = "autre" }
show(W, report, p2)
check(#calls == 2 and calls[2] == p2, "deuxième lecteur : la marque est faite pour lui (chacun pour soi)")
for _, name in ipairs(ITEM_NAMES) do
    if name ~= "JulietReport" then show(W, W.newItem("KnoxVisitor." .. name)) end
end
show(W, flier)
check(#calls == 2, "les autres imprimés (et ceux du jeu) ne marquent rien sur la carte")
env.KnoxVisitor.Site = {}
check(pcall(show, W, report), "KnoxVisitor.Site sans revealOnMap : pas d'erreur")
env.KnoxVisitor.Site = { revealOnMap = "pas une fonction" }
check(pcall(show, W, report), "revealOnMap qui n'est pas une fonction : pas d'erreur")
env.KnoxVisitor.Site = { revealOnMap = function() error("panne volontaire du site") end }
local okB = pcall(show, W, report)
check(okB and env.getText == realGetText, "revealOnMap en panne : lecture sans plantage, getText remis")
local logged = false
for _, l in ipairs(W.logs) do if l:find("revealOnMap error", 1, true) then logged = true end end
check(logged, "revealOnMap en panne : noté dans le journal")
check(Lore.revealSite(W.player) == false, "revealSite rend faux si la fonction plante")
env.KnoxVisitor.Site = { revealOnMap = function() end }
check(Lore.revealSite(W.player) == true, "revealSite rend vrai si la fonction est appelée")
env.KnoxVisitor.Site = nil
check(Lore.revealSite(W.player) == false, "revealSite rend faux sans le site")
-- le lecteur du jeu plante : getText remis, l'erreur remonte comme avant
local WF = newWorld({ readerFails = true })
local realF = WF.env.getText
local okF = pcall(show, WF, WF.newItem("KnoxVisitor.JulietReport"))
check(not okF and WF.env.getText == realF, "erreur dans le lecteur du jeu : getText remis quand même, erreur transmise")
say("revealOnMap : appelée une fois par lecture du rapport, pour le lecteur ; absente, vide ou en panne : rien ne plante")

-- 4e. objet sans OnCreate : la donnée est posée au début de la lecture
local bare = W.newItem("KnoxVisitor.VisitorJournal", true)
check(not bare:hasModData(), "objet créé sans OnCreate : pas de donnée")
local starts = env.ISReadABook.starts
env.ISReadABook.start({ item = bare, character = W.player })
check(env.ISReadABook.starts == starts + 1, "ISReadABook.start du jeu toujours appelé")
check(bare:getModData().printMedia and bare:getModData().printMedia.id == "KV_VisitorJournal", "donnée printMedia posée au début de la lecture")
local sb = show(W, bare)
check(sb and sb.title == TR.FR["Print_Media.json"]["Print_Media_KV_VisitorJournal_title"], "objet sans OnCreate : la fenêtre s'ouvre")
env.ISReadABook.start({ item = W.newItem("Base.Book"), character = W.player })
check(env.ISReadABook.starts == starts + 2, "un livre du jeu : start du jeu, rien d'autre")
check(pcall(env.ISReadABook.start, { item = nil, character = W.player }), "start sans objet : pas d'erreur de notre part")

-- 4f. dans chaque autre langue du mod : titre, texte et feuille de la langue ; en chinois (pas de papiers traduits),
-- les papiers du joueur sont ceux de l'anglais, par le repli du jeu, et la feuille porte le texte anglais
local shownLangs = {}
for _, lang in ipairs(LANGS) do
    if lang ~= "FR" then
        local WL = newWorld({ lang = lang })
        local src = PAPERLESS[lang] and "EN" or lang
        local okL = true
        for _, name in ipairs(ITEM_NAMES) do
            local id = mediaId(name)
            local s = show(WL, WL.newItem("KnoxVisitor." .. name))
            local want = ((TR[src]["Print_Text.json"] or {})["Print_Text_" .. id .. "_info"] or "?"):gsub("\\n", "\n")
            local firstLine = want:match("^[^\n]+") or "?"
            okL = check(s and s.title == (TR[src]["Print_Media.json"] or {})["Print_Media_" .. id .. "_title"] and s.text == want
                  and s.data:find(firstLine .. "^", 1, true) and not s.data:find("{texte}", 1, true),
                  lang .. " " .. name .. " : titre, texte et feuille " .. (src == lang and "de la langue" or "en anglais (repli)")) and okL
        end
        if okL then shownLangs[#shownLangs + 1] = lang .. (src ~= lang and " (anglais)" or "") end
    end
end
say("affichés aussi en : %s", table.concat(shownLangs, ", "))

-- 4g. butin et option LoreLoot
local function lootCount(world, fullType)
    local n, w = 0, 0
    for _, t in pairs(world.env.ProceduralDistributions.list) do
        for i = 1, #t.items - 1 do
            if t.items[i] == fullType then n = n + 1; w = w + t.items[i + 1] end
        end
    end
    return n, w
end
local expected = {}
for ft, entries in pairs(Lore.LOOT) do
    local n, w = 0, 0
    for _, e in ipairs(entries) do
        n = n + 1; w = w + e[1]
        -- rare : au plus 2 par liste (le pistolet : 1 dans les laboratoires et l'armurerie de l'armée)
        check(e[1] > 0 and e[1] <= 2, ft .. " : poids " .. tostring(e[1]) .. " dans " .. tostring(e[2]) .. " (0 à 2 attendu)")
    end
    expected[ft] = { n = n, w = w }
    local gn, gw = lootCount(W, ft)
    check(gn == n and math.abs(gw - w) < 1e-9, ft .. " : " .. n .. " entrées de butin attendues (poids " .. w .. "), " .. gn)
end
check(W.env.ProceduralDistributions.list.ControlRoomCounter.items[1] == "Base.Vanilla", "objets du jeu gardés dans les listes")
check(W.parses == 0, "options par défaut : pas de relecture des listes")
-- LoreLoot = 0 : plus d'objets de l'histoire ; le pistolet suit sa propre option
W.env.SandboxVars.KnoxVisitor.LoreLoot = 0
W.fire("OnInitGlobalModData", false)
local anyLeft = 0
for ft in pairs(expected) do anyLeft = anyLeft + lootCount(W, ft) end
check(anyLeft == 0, "LoreLoot = 0 : aucun objet de l'histoire dans le butin")
check(W.parses >= 1, "solo : ItemPickerJava.Parse après un changement d'option")
-- LoreLoot = 2 : poids doublés, sans doublon même si l'événement revient
W.env.SandboxVars.KnoxVisitor.LoreLoot = 2
W.fire("OnInitGlobalModData", false)
local parses = W.parses
W.fire("OnInitGlobalModData", false)
for ft, e in pairs(expected) do
    local n, w = lootCount(W, ft)
    check(n == e.n and math.abs(w - 2 * e.w) < 1e-9, ft .. " : LoreLoot = 2 -> poids doublés, sans doublon")
end
check(W.parses == parses, "options inchangées : pas de nouvelle relecture des listes")
-- 0.7.2 : l'option changée sur un serveur en marche compte sans redémarrage
W.env.SandboxVars.KnoxVisitor.LoreLoot = 3
W.fire("EveryTenMinutes")
for ft, e in pairs(expected) do
    local n, w = lootCount(W, ft)
    check(n == e.n and math.abs(w - 3 * e.w) < 1e-9, ft .. " : LoreLoot = 3 en cours de partie -> pris en 10 minutes")
end
W.fire("EveryTenMinutes")
check(W.parses == parses + 1, "option changée en cours de partie : une seule relecture")
-- partie créée avec LoreLoot = 0 dès le chargement
local W0 = newWorld({ loreLoot = 0 })
local left0 = 0
for ft in pairs(expected) do left0 = left0 + lootCount(W0, ft) end
check(left0 == 0, "partie avec LoreLoot = 0 : rien de l'histoire")
-- valeur négative (fichier de réglages modifié à la main) : traitée comme 0
local Wn = newWorld({ loreLoot = -3 })
local leftN = 0
for ft in pairs(expected) do leftN = leftN + lootCount(Wn, ft) end
check(leftN == 0, "LoreLoot négatif : traité comme 0")
local nLists = 0
for _ in pairs(LOOT_LISTS) do nLists = nLists + 1 end
say("5 objets dans %d listes ; LoreLoot 0 = rien, 2 = poids doublés", nLists)

-- 4h. chez un joueur du multijoueur : l'affichage et la marque se font chez lui ; jamais de relecture des listes
local WC = newWorld({ mode = "client", loreLoot = 0.5 })
check(WC.parses == 0, "client : ItemPickerJava.Parse jamais appelé")
local cc = {}
WC.env.KnoxVisitor.Site = { revealOnMap = function(p) table.insert(cc, p) end }
show(WC, WC.newItem("KnoxVisitor.JulietReport"))
check(#cc == 1 and cc[1] == WC.player, "client : la marque du site est faite chez le lecteur")
say("joueur du multijoueur : affichage et marque chez lui, pas de relecture des listes")

-- ================================================================== 5. textes écrits dans le code Lua
-- Un caractère non ASCII dans une chaîne du code Lua s'affiche « ? » en jeu ; les textes accentués passent par les
-- traductions (JSON). Les commentaires (après --) peuvent en avoir.
print("== 5. pas de caractère non ASCII dans les chaînes du code Lua")
do
    local p = io.popen('find "' .. ROOT .. '" -name "*.lua" -not -path "*/Translate/*"')
    local nFiles, bad = 0, {}
    for f in p:lines() do
        nFiles = nFiles + 1
        local n, inBlock = 0, false
        for line in io.lines(f) do
            n = n + 1
            local code = line
            if inBlock then
                local e = code:find("]]", 1, true)
                if e then code = code:sub(e + 2); inBlock = false else code = "" end
            end
            local b = code:find("--[[", 1, true)
            if b then
                local rest = code:sub(b + 4)
                code = code:sub(1, b - 1)
                if not rest:find("]]", 1, true) then inBlock = true end
            end
            code = code:gsub("%-%-.*$", "")
            if code:find("[\128-\255]") then table.insert(bad, (f:gsub("^.*/lua/", "")) .. ":" .. n) end
        end
    end
    p:close()
    check(#bad == 0, "caractères non ASCII dans le code (affichés « ? » en jeu) : " .. table.concat(bad, ", "))
    say("%d fichiers Lua relus", nFiles)
end

print(failures == 0 and ("OK : " .. passed .. " vérifications") or ("ÉCHEC : " .. failures .. " vérification(s) sur " .. (passed + failures)))
os.exit(failures == 0 and 0 or 1)
