"""Put a German, French, Spanish or Italian description into the plain English that describe.py reads.

A fixed glossary of the words such descriptions use for parts, colours, markings and habits, and the
few rules of word order that matter. It isn't a translator. A word it doesn't know becomes `x`, which
means nothing to the reader, so an unknown word can lose a statement but never make one.

`translate(text, language)` returns the English and a function that turns a span of it back into a
span of the original, so every observation still points at the words it was read from.
"""
from __future__ import annotations

import re
from bisect import bisect_right

DROP = ""  # an article or a shade: nothing to say, and nothing in the way


def table(text):
    """"word word = english" per line."""
    out = {}
    for line in text.strip().splitlines():
        if "=" not in line:
            continue
        words, _, english = line.partition("=")
        for word in words.split():
            out[word.strip().replace("_", " ")] = english.strip()
    return out


# ---------------------------------------------------------------- German

DE_COLOURS = {"schwarz": "black", "weiß": "white", "weiss": "white", "rot": "red", "gelb": "yellow", "blau": "blue", "grün": "green", "braun": "brown", "grau": "gray", "orange": "orange", "orang": "orange",
              "silber": "silver", "silbern": "silver", "silbrig": "silvery", "rosa": "pink", "violett": "purple", "lila": "purple", "purpur": "purple", "purpurn": "purple", "gold": "gold", "golden": "golden", "oliv": "olive", "beige": "tan",
              "creme": "cream", "türkis": "turquoise", "ocker": "brown", "kupfer": "orange", "bronze": "bronze", "sand": "tan", "rost": "brown", "scharlach": "scarlet", "karmin": "crimson", "kastanien": "brown",
              "schwärzlich": "blackish", "weißlich": "whitish", "rötlich": "reddish", "gelblich": "yellowish", "bläulich": "bluish", "grünlich": "greenish", "bräunlich": "brownish", "gräulich": "grayish", "gelbgold": "golden",
              "graulich": "grayish", "orangefarben": "orange", "purpurrot": "purple", "dunkel": "dark", "dunkl": "dark", "olivgrün": "olive", "lavendel": "lavender"}
DE_TINT = {"black": "blackish", "white": "whitish", "red": "reddish", "yellow": "yellowish", "blue": "bluish", "green": "greenish", "brown": "brownish", "gray": "grayish", "orange": "orangish", "purple": "purplish", "pink": "pinkish",
           "gold": "yellowish", "golden": "yellowish", "silver": "silvery", "olive": "olivaceous", "cream": "creamy", "tan": "brownish", "bronze": "brownish", "turquoise": "bluish"}
DE_SHADES = {"hell", "leuchtend", "blass", "knall", "tief", "zart", "matt", "kräftig", "intensiv", "grell", "zitronen", "himmel", "dotter", "schnee", "tinten", "pech", "blut", "neon", "metallisch", "satt", "strahlend", "schmutzig", "ziegel",
             "wein", "kobalt", "königs", "eis", "stahl", "smaragd", "gras", "schokoladen", "nuss", "reh", "asch", "perl", "perlmutt", "rein", "mittel", "bleich"}
DE_PARTS = table("""
gegabelt gegabelte gegabelten gegabelter tief_gegabelt = forked
eingebuchtet = emarginate
sichelförmig halbmondförmig = lunate
abgerundet abgerundete abgerundeten gerundet gerundete = rounded
abgestutzt gestutzt = truncate
schwanzflosse schwanzflossen caudale schwanzflossenlappen schwanz = caudal fin
schwanzstiel schwanzwurzel schwanzflossenstiel schwanzflossenwurzel schwanzflossenbasis schwanzbasis schwanzansatz schwanzflossenansatz = caudal peduncle
rückenflosse rückenflossen dorsale = dorsal fin
brustflosse brustflossen pectorale pectoralen = pectoral fins
afterflosse afterflossen anale = anal fin
bauchflosse bauchflossen ventrale ventralen beckenflossen = pelvic fins
flosse flossen = fins
kopf kopfes kopfregion kopfbereich = head
nacken nackenregion = nape
kopfseiten = side of head
schnauze schnauzenspitze = snout
maul mund lippen lippe = mouth
auge augen = eye
stirn = forehead
wange wangen = cheek
kehle kinn = chin
kiemendeckel kiemendeckels kiemendeckeln = operculum
körper körpers rumpf rumpfes leib haut körperoberfläche = body
rücken rückenseite rückens oberseite rückenbereich körperoberseite rückenpartie = dorsal surface
bauch bauchseite bauches unterseite bauchbereich körperunterseite bauchregion = belly
flanke flanken seite seiten körperseite körperseiten körpermitte = sides
hinterkörper hinterleib = posterior body
vorderkörper = anterior body
maulhöhle innenseite inneres innen = inside
basis ansatz flossenbasis = base
hälfte teil bereich drittel ende = part
panzer carapax rückenpanzer = carapace
abdomen telson schwanzfächer pleon = belly
hinterleib = posterior body
beine beinen bein laufbeine laufbeinen schreitbeine schreitbeinen gliedmaßen = legs
scheren schere scherenbeine scherenbeinen = claws
antennen antenne fühler fühlern = antennae
rhinophoren = rhinophores
tentakel tentakeln = tentacles
arme armen arm = arms
kiemenbüschel kiemen kiemenkranz = gill plume
mantelrand mantelsaum = mantle margin
mantel = mantle
gehäuse schale schalen = shell
gesicht = face
gesichtsmaske = facial mask
zähne zähnen zahn = teeth
schuppe schuppen = scales
strahlen strahl flossenstrahlen weichstrahlen hartstrahlen flossenstacheln stacheln stachel = rays
barteln bartel bartfäden = barbels
pupille pupillen = pupil
eier ei gelege = eggs
larven = larvae
""")
DE_WORDS = table("""
streifen bändern bänder binden linien = stripes
band binde linie strich balken = stripe
striche = stripes
längsstreifen längsbänder längslinien längsbinden = horizontal stripes
längsband längsbinde längslinie = horizontal stripe
querstreifen querbänder querbändern querbinden querlinien vertikalstreifen = vertical stripes
querband querbinde querlinie = vertical stripe
schrägstreifen schrägbänder schrägbinden = diagonal stripes
augenstreifen augenbinde augenband = eye stripe
fleck flecks = spot
flecken flecke punkte punkten tupfen tüpfel tüpfeln sprenkel pünktchen = spots
punkt = spot
sattelflecken sattelflecke = saddles
sattelfleck = saddle
augenfleck = ocellus
augenflecken augenflecke = ocelli
netzmuster netzzeichnung = reticulation
ring = ring
ringe ringen = rings
gestreift gestreifte gestreiften = striped
quergestreift = banded
gefleckt gefleckte gefleckten gepunktet gepunktete getupft gesprenkelt = spotted
marmoriert marmorierte marmorierung meliert = mottled
gebändert gebänderte = banded
rand ränder rändern saum säume säumen flossenränder flossensäume flossensaum hinterrand außenrand flossenrand = margin
spitze spitzen flossenspitzen = tips
gesäumt gerandet eingefasst umrandet umrahmt = edged
farbe färbung grundfarbe grundfärbung körperfarbe körperfärbung körpergrundfarbe gesamtfärbung = body color
gefärbt gefärbte gefärbten farben = colored
grund untergrund_farbe = ground
vertikal vertikale vertikalen vertikaler vertikales senkrecht senkrechte senkrechten senkrechter senkrechtes quer = vertical
horizontal horizontale horizontalen horizontaler horizontales waagerecht waagerechte waagerechten längs waagrechte waagrechten = horizontal
diagonal diagonale diagonalen diagonaler schräg schräge schrägen schräger = diagonal
breit breite breiten breiter breites = broad
schmal schmale schmalen schmaler schmales dünn dünne dünnen dünner feine feinen feiner = narrow
groß große großen großer großes = large
klein kleine kleinen kleiner kleines winzige winzigen = small
rund runde runden runder rundes = round
lang lange langen langer langes langgezogene = long
deutlich deutliche deutlichen deutlicher = distinct
unregelmäßig unregelmäßige unregelmäßigen = irregular
zahlreiche zahlreichen vielen viele = numerous
mehrere mehreren einige_quer = several
wenige wenigen = few
zwei beide beiden = two
drei = three
vier = four
fünf = five
sechs = six
sieben = seven
acht = eight
neun = nine
zehn = ten
elf = eleven
zwölf = twelve
eine ein einen einem einer eines = a
der die das den dem des sein seine seinen seinem seiner ihr ihre ihren ihrem ihrer sowohl deren dessen = the
ist sind = is
wirkt erscheint erscheinen = is
hat haben besitzt besitzen trägt tragen zeigt zeigen weist weisen verfügt verfügen = has
und sowie = and
oder = or
bis zu ins = to
mit = with
ohne fehlen abwesenheit = without
kein keine keinen keinem keiner = no
nicht = not
fehlt fehlen = absent
auf = on
an am im in = in
über = over
entlang = along
von vom = from
unter = under
unterhalb = below
oberhalb = above
hinter = behind
vor = before
zwischen = between
durch = through
um = around
nahe = near
bei = in
meist meistens normalerweise gewöhnlich überwiegend hauptsächlich = usually
er sie es = it
zieht ziehen verläuft verlaufen reicht reichen erstreckt = extending
aber jedoch = but
manchmal gelegentlich teilweise teils selten häufig_auch mitunter = sometimes
kann können könnte = may
variabel variable variiert variieren unterschiedlich = variable
populationen population farbvarianten farbvariante variante varianten farbmorphe farbform farbformen = populations
exemplare exemplaren individuen = some individuals
balz paarungszeit laichzeit brutzeit laichfärbung brutpflege = courtship
nachts nachtfärbung = at night
ähnelt ähneln ähnlich unterscheidet unterscheiden verwechselt verwechseln gegenüber gegensatz unterschied während wohingegen arten verwandten = whereas
wechselt verfärben verblasst verändert wechseln umfärbung werden wird = becoming
alter zunehmendem = with age
männchen männliche männlichen = males
weibchen weibliche weiblichen = females
subadulte subadulten subadulter halbwüchsige halbwüchsigen jungfische jungfischen jungtiere jungtieren jungfisch jungtier juvenile juvenilen junge jungen = juveniles
adulte adulten erwachsene erwachsenen ausgewachsene ausgewachsenen alttiere = adults
initialphase = initial phase
terminalphase endphase = terminal phase
stirnbuckel stirnhöcker = hump on forehead
buckel höcker = hump
horn hörner hörnern = horns
röhrenförmig röhrenförmige röhrenförmigen röhrenförmiges = tubular
höhlen höhle = caves
spalten felsspalten löchern löcher ritzen = crevices
überhängen überhänge = overhangs
verstecken versteckt verbergen verbirgt versteckte = hiding
schwärme schwärmen schwarm schulen gruppen = schools
paarweise paaren_leben = in pairs
einzeln einzelgänger einzelgängerisch solitär einzelgängerische = solitary
sand sandboden sandböden sandgrund sandflächen sandige sandigen sandigem = sand
geröll korallengeröll = rubble
schlamm schlammigen schlammige schlick = mud
fels felsen felsriffen felsriffe felsigen felsige felsküsten = rocky
seegras seegraswiesen = seagrass
mangroven mangrove = mangroves
wracks = wrecks
seeanemonen seeanemone anemonen symbioseanemonen = anemones
steilwänden steilwände riffhängen außenriffhängen drop-offs = drop offs
lagunen lagune = lagoons
freiwasser freien_wasser = open water
vergraben eingegraben gräbt vergräbt = buried
schwebt schweben = hovering
ernährt ernähren fressen frisst nahrung beute = feeds
aquarium aquarien gefangen fischerei = aquarium
konserviert konservierte alkohol = preserved
""")

# ---------------------------------------------------------------- Romance languages

ROMANCE = {
    "fr": {
        "parts": table("""
fourchue fourchu fourchues échancrée = forked
arrondie arrondi = rounded
tronquée tronqué = truncate
en_forme_de_croissant = lunate
nageoire_caudale nageoires_caudales caudale queue nageoire_de_la_queue = caudal fin
pédoncule_caudal pédoncule base_de_la_queue = caudal peduncle
nageoire_dorsale nageoires_dorsales dorsale = dorsal fin
nageoires_pectorales nageoire_pectorale pectorales pectorale = pectoral fins
nageoire_anale anale = anal fin
nageoires_pelviennes nageoires_ventrales nageoire_pelvienne pelviennes = pelvic fins
nageoires nageoire = fins
tête = head
nuque = nape
museau rostre = snout
bouche gueule lèvres lèvre = mouth
cavité_buccale intérieur = inside
base = base
partie_antérieure_du_corps moitié_antérieure_du_corps avant_du_corps = anterior body
partie_postérieure_du_corps moitié_postérieure_du_corps arrière_du_corps = posterior body
moitié partie bout centre milieu tiers = part
œil yeux oeil iris = eye
front = forehead
joue joues = cheek
gorge menton = chin
opercule opercules = operculum
corps peau = body
dos face_dorsale partie_dorsale zone_dorsale partie_supérieure région_dorsale = dorsal surface
ventre face_ventrale partie_ventrale zone_ventrale partie_inférieure région_ventrale abdomen = belly
flancs flanc côtés = sides
carapace céphalothorax = carapace
telson pléon = belly
pattes patte péréiopodes = legs
pinces pince = claws
ligne_latérale îles_de_la_ligne = x
antennes antenne = antennae
rhinophores rhinophore = rhinophores
tentacules tentacule = tentacles
bras = arms
panache_branchial branchies houppe_branchiale = gill plume
bord_du_manteau = mantle margin
manteau = mantle
coquille = shell
masque = facial mask
dents dent = teeth
écailles écaille = scales
rayons épines épine piquants = rays
barbillons barbillon = barbels
œufs oeufs = eggs
larves = larvae
"""),
        "words": table("""
bandes barres lignes rayures stries raies zébrures = stripes
bande barre ligne rayure raie trait = stripe
taches points tâches ponctuations pois = spots
tache point tâche = spot
ocelle = ocellus
ocelles = ocelli
selles = saddles
selle = saddle
réseau réticulations = reticulation
anneaux = rings
anneau = ring
rayé rayée rayés rayées strié = striped
tacheté tachetée tachetés tachetées moucheté mouchetée ponctué ponctuée = spotted
marbré marbrée marbrures = mottled
liseré liserés bord bords bordure marge marges = margin
extrémité extrémités pointe pointes = tips
bordé bordée bordés bordées ourlé ourlée liserée = edged
bordé_de bordée_de bordés_de bordées_de bordé_d' bordée_d' bordées_d' = edged with
couleur coloration livrée robe teinte = color
couleur_de_fond couleur_de_base coloration_de_fond teinte_de_fond = body color
fond = background
vertical verticale verticales verticaux transversale transversales = vertical
horizontal horizontale horizontales horizontaux longitudinale longitudinales longitudinaux = horizontal
diagonale diagonales oblique obliques = diagonal
large larges épaisse épaisses = broad
fine fines étroite étroites mince minces fin = narrow
grand grande grandes grands gros grosse grosses = large
petit petite petits petites = small
rond ronde ronds rondes = round
long longue longues longs allongé = long
nombreux nombreuses = numerous
plusieurs = several
quelques = few
deux = two
trois = three
quatre = four
cinq = five
six = six
sept = seven
huit = eight
neuf = nine
dix = ten
un une = a
le la les l' son sa ses leur leurs au aux du des ce cette = the
est sont = is
a ont possède possèdent porte portent présente présentent arbore arborent = has
et = and
ou = or
avec = with
sans absence = without
aucun aucune = no
pas = not
absente absent absentes = absent
sur = on
dans en à = in
de d' = of
le_long_des le_long_du le_long_de = along
à_travers = across
sous = under
derrière en_arrière_de = behind
devant = before
entre = between
autour = around
jusqu'à jusqu'au jusqu'aux = to
généralement souvent habituellement = usually
il elle = it
mais = but
parfois peut peuvent rarement = may
variable variables varie varient variations variation variété variétés livrées = variable
certains certaines individus spécimens = some individuals
population populations = populations
reproduction ponte nuptiale parade frai = courtship
nuit nocturne = at night
ressemble ressemblent similaire contrairement différencie distingue confondu confondue confondre alors_que tandis_que comparé autres_espèces espèces = whereas
devient deviennent s'estompe disparaît disparaissent change avec_l'âge devenant = becoming
mâles mâle = males
femelles femelle = females
subadultes subadulte sub-adultes alevin alevins immatures immature jeune juvénile juvéniles jeunes = juveniles
adultes adulte = adults
phase_initiale = initial phase
phase_terminale = terminal phase
bosse = hump
cornes corne = horns
tubulaire = tubular
grottes grotte = caves
crevasses crevasse anfractuosités trous failles = crevices
surplombs surplomb = overhangs
se_cache cachée caché cachés = hiding
bancs banc groupes = schools
en_couple en_couples couples = in pairs
solitaire solitaires = solitary
sable sableux sableuse sablonneux sableuses = sand
débris_coralliens débris = rubble
vase vaseux boue = mud
rocheux rocheuse rocheuses roches = rocky
herbiers herbier = seagrass
mangroves mangrove = mangroves
épaves épave = wrecks
anémones anémone = anemones
tombants tombant = drop offs
lagons lagon lagunes = lagoons
pleine_eau pélagique = open water
enfoui enfouie enfouis enfouit enterré = buried
nourrit nourrissent alimentation proies = feeds
aquarium pêche pêché = aquarium
""")},
    "es": {
        "parts": table("""
bifurcada ahorquillada horquillada bifurcadas = forked
redondeada redondeado = rounded
truncada truncado = truncate
lunada en_forma_de_media_luna = lunate
aleta_caudal aletas_caudales caudal cola = caudal fin
pedúnculo_caudal pedúnculo base_de_la_cola = caudal peduncle
aleta_dorsal aletas_dorsales dorsal = dorsal fin
aletas_pectorales aleta_pectoral pectorales = pectoral fins
aleta_anal anal = anal fin
aletas_pélvicas aletas_pelvianas aletas_ventrales aletas_pelvicas pélvicas = pelvic fins
aletas aleta = fins
cabeza = head
nuca = nape
hocico morro rostro = snout
boca labios labio = mouth
interior = inside
base = base
parte_anterior_del_cuerpo mitad_anterior_del_cuerpo = anterior body
parte_posterior_del_cuerpo mitad_posterior_del_cuerpo = posterior body
línea_dorsal línea_lateral líneas_laterales = x
mitad parte zona centro tercio = part
ojo ojos iris = eye
frente = forehead
mejilla mejillas = cheek
garganta mentón barbilla = chin
opérculo opérculos = operculum
cuerpo piel = body
dorso parte_dorsal zona_dorsal parte_superior lomo espalda = dorsal surface
vientre parte_ventral zona_ventral abdomen parte_inferior = belly
flancos flanco lados costados = sides
caparazón cefalotórax caparacho = carapace
telson pleon = belly
patas pata = legs
pinzas pinza = claws
antenas antena = antennae
rinóforos = rhinophores
tentáculos tentáculo = tentacles
brazos = arms
branquias penacho_branquial = gill plume
borde_del_manto = mantle margin
manto = mantle
concha = shell
máscara antifaz = facial mask
dientes diente = teeth
escamas escama = scales
radios espinas espina púas = rays
barbillones barbas barbilla_sensorial = barbels
huevos = eggs
larvas = larvae
"""),
        "words": table("""
bandas barras líneas rayas franjas = stripes
banda barra línea raya franja = stripe
manchas puntos motas lunares = spots
mancha punto mota = spot
ocelo = ocellus
ocelos = ocelli
rayado rayada = striped
moteado moteada manchado manchada punteado = spotted
jaspeado jaspeada = mottled
margen márgenes borde bordes ribete = margin
puntas extremos = tips
ribeteado ribeteada ribeteadas bordeado bordeada bordeadas = edged
bordeado_de bordeada_de bordeadas_de ribeteado_de ribeteada_de ribeteadas_de = edged with
color coloración librea = color
color_de_fondo color_base coloración_base color_general coloración_general = body color
fondo = background
vertical verticales transversal transversales = vertical
horizontal horizontales longitudinal longitudinales = horizontal
diagonal diagonales oblicua oblicuas = diagonal
ancha anchas ancho anchos gruesa gruesas = broad
fina finas estrecha estrechas delgada delgadas = narrow
grande grandes gran = large
pequeña pequeñas pequeño pequeños = small
redonda redondas redondo redondos = round
largo larga largos largas alargado = long
numerosas numerosos muchas = numerous
varias varios = several
pocas = few
dos = two
tres = three
cuatro = four
cinco = five
seis = six
siete = seven
ocho = eight
nueve = nine
diez = ten
un una = a
el la los las su sus al del lo este esta = the
es son = is
tiene tienen presenta presentan posee poseen muestra lleva = has
y e = and
o u = or
con = with
sin ausencia = without
ningún ninguna = no
no = not
ausente ausentes = absent
sobre = on
en a = in
de = of
a_lo_largo = along
bajo = under
detrás tras = behind
delante = before
entre = between
alrededor = around
hasta hacia = to
desde = from
generalmente normalmente usualmente habitualmente = usually
pero = but
veces puede pueden raramente ocasionalmente = may
variable variables varía varían variaciones variación variedad variedades = variable
algunos algunas ejemplares individuos especímenes = some individuals
poblaciones población = populations
reproducción cortejo desove nupcial freza = courtship
noche nocturna = at night
parece similar diferencia distingue confundir confundido confundirse mientras parecido parecida especies = whereas
vuelve vuelven cambia cambian desaparecen desaparece tornándose edad convierten = becoming
machos macho = males
hembras hembra = females
subadultos subadulto alevines alevín inmaduros inmaduro joven juveniles juvenil jóvenes = juveniles
adultos adulto = adults
fase_inicial = initial phase
fase_terminal = terminal phase
joroba protuberancia = hump
cuernos cuerno = horns
tubular = tubular
cuevas cueva = caves
grietas agujeros hendiduras = crevices
salientes = overhangs
esconde ocultarse oculto escondido = hiding
cardúmenes cardumen bancos escuelas agregaciones = schools
en_parejas parejas = in pairs
solitario solitaria solitarios solitariamente = solitary
arena arenosos arenoso arenosas = sand
escombros cascotes = rubble
fango barro fangosos fangoso = mud
rocosos rocoso rocosas rocas = rocky
praderas pastos_marinos pasto_marino = seagrass
manglares manglar = mangroves
pecios = wrecks
anémonas anémona = anemones
paredes taludes = drop offs
lagunas laguna lagoon = lagoons
mar_abierto aguas_abiertas pelágico = open water
entierra enterrado enterrarse = buried
alimenta alimentan alimentación presas = feeds
acuario pesca = aquarium
""")},
    "it": {
        "parts": table("""
biforcuta forcuta bilobata = forked
arrotondata arrotondato = rounded
troncata tronca = truncate
a_mezzaluna = lunate
pinna_caudale coda caudale = caudal fin
peduncolo_caudale peduncolo = caudal peduncle
pinna_dorsale pinne_dorsali dorsale = dorsal fin
pinne_pettorali pinna_pettorale pettorali = pectoral fins
pinna_anale anale = anal fin
pinne_ventrali pinne_pelviche pinna_ventrale ventrali = pelvic fins
pinne pinna = fins
testa capo = head
nuca = nape
muso rostro = snout
bocca labbra labbro = mouth
interno = inside
base = base
parte_anteriore_del_corpo metà_anteriore_del_corpo = anterior body
parte_posteriore_del_corpo metà_posteriore_del_corpo = posterior body
linea_laterale linea_dorsale = x
metà parte zona centro terzo = part
occhio occhi iride = eye
fronte = forehead
guancia guance = cheek
gola mento = chin
opercolo opercoli = operculum
corpo pelle = body
dorso parte_dorsale zona_dorsale parte_superiore = dorsal surface
ventre parte_ventrale zona_ventrale addome parte_inferiore = belly
fianchi fianco lati = sides
carapace cefalotorace = carapace
telson pleon = belly
zampe zampa = legs
chele chela = claws
antenne antenna = antennae
rinofori = rhinophores
tentacoli tentacolo = tentacles
braccia = arms
ciuffo_branchiale branchie = gill plume
bordo_del_mantello = mantle margin
mantello = mantle
conchiglia = shell
maschera mascherina = facial mask
denti dente = teeth
scaglie squame scaglia = scales
raggi spine spina aculei = rays
barbigli barbiglio = barbels
uova = eggs
larve = larvae
"""),
        "words": table("""
bande barre linee strisce fasce righe striature = stripes
banda barra linea striscia fascia riga = stripe
macchie punti puntini chiazze macchioline = spots
macchia punto chiazza macchiolina = spot
ocello = ocellus
ocelli = ocelli
striato striata zebrato = striped
maculato punteggiato macchiettato punteggiata = spotted
marmorizzato marezzato marezzature = mottled
margine margini bordo bordi orlo = margin
punte estremità apici = tips
bordato bordata bordate bordati orlata orlate orlato = edged
bordato_di bordata_di bordate_di bordati_di orlata_di orlate_di orlato_di = edged with
colore colorazione livrea = color
colore_di_fondo colorazione_di_fondo livrea_di_fondo colore_base = body color
fondo sfondo = background
verticale verticali trasversale trasversali = vertical
orizzontale orizzontali longitudinale longitudinali = horizontal
diagonale diagonali obliqua oblique = diagonal
larga larghe ampia ampie = broad
sottile sottili stretta strette = narrow
grande grandi grossa grosse = large
piccola piccole piccolo piccoli = small
rotonda rotonde tonda tonde = round
lungo lunga lunghi lunghe = long
numerose numerosi molte = numerous
diverse varie parecchie = several
poche = few
due = two
tre = three
quattro = four
cinque = five
sei = six
sette = seven
otto = eight
nove = nine
dieci = ten
un una uno un' = a
il lo la i gli le l' suo sua al alla del della dei delle dello dell' degli all' alle ai = the
è sono = is
ha hanno presenta presentano possiede mostra porta = has
e ed = and
o od = or
con = with
senza assenza = without
nessuna = no
non = not
assente assenti = absent
su sul sulla sui sulle sull' sugli = on
in a nel nella nelle nei nell' = in
di = of
lungo_i lungo_il = along
sotto = under
dietro = behind
davanti = before
tra fra = between
intorno = around
fino = to
da dal dalla dall' = from
solitamente generalmente spesso di_solito = usually
ma = but
volte può possono talvolta raramente = may
variabile variabili varia variano variazioni = variable
alcuni esemplari individui = some individuals
popolazioni popolazione = populations
riproduzione riproduttivo corteggiamento nuziale = courtship
notte notturna = at night
simile assomiglia distingue confusa confuso confondere mentre differenzia specie = whereas
diventa diventano scompare scompaiono cambia crescita età = becoming
maschi maschio = males
femmine femmina = females
subadulti subadulto immaturo immaturi immatura giovane giovanili giovani giovanile = juveniles
adulti adulto = adults
fase_iniziale = initial phase
fase_terminale = terminal phase
gobba protuberanza = hump
corna = horns
tubolare = tubular
grotte grotta = caves
fessure anfratti buchi crepacci = crevices
strapiombi = overhangs
nasconde nascosto nascosta = hiding
banchi banco gruppi = schools
in_coppia coppie = in pairs
solitario solitaria solitari = solitary
sabbia sabbiosi sabbioso sabbiose = sand
detriti = rubble
fango fangosi fangoso = mud
rocciosi rocciose rocciosa rocce roccia = rocky
praterie posidonia fanerogame = seagrass
mangrovie = mangroves
relitti = wrecks
anemoni anemone = anemones
pareti = drop offs
lagune laguna = lagoons
mare_aperto acque_aperte pelagico = open water
infossato insabbiato = buried
nutre nutrono ciba alimentazione prede = feeds
acquario pesca = aquarium
""")},
}
# Colours by stem; the ending says gender and number.
ROMANCE_COLOURS = {
    "fr": table("""
noir noire noirs noires = black
blanc blanche blancs blanches = white
rouge rouges = red
jaune jaunes = yellow
bleu bleue bleus bleues = blue
vert verte verts vertes = green
brun brune bruns brunes marron marrons = brown
gris grise grises = gray
orange orangé orangée orangés orangées oranges = orange
argenté argentée argentés argentées argent = silver
doré dorée dorés dorées or = golden
rose roses rosé rosée = pink
violet violette violettes violets mauve pourpre lilas = purple
olive olivâtre = olive
beige beiges ocre = tan
crème = cream
turquoise = turquoise
noirâtre noirâtres = blackish
blanchâtre blanchâtres = whitish
rougeâtre rougeâtres = reddish
jaunâtre jaunâtres = yellowish
bleuâtre bleuté bleutée bleuâtres = bluish
verdâtre verdâtres = greenish
brunâtre brunâtres = brownish
grisâtre grisâtres = grayish
sombre sombres foncé_seul = dark
"""),
    "es": table("""
negro negra negros negras = black
blanco blanca blancos blancas = white
rojo roja rojos rojas = red
amarillo amarilla amarillos amarillas = yellow
azul azules = blue
verde verdes = green
marrón marrones pardo parda café castaño = brown
gris grises = gray
naranja naranjas anaranjado anaranjada anaranjados anaranjadas = orange
plateado plateada plateados plateadas = silver
dorado dorada dorados doradas = golden
rosa rosado rosada rosas = pink
violeta morado morada púrpura lila = purple
oliva = olive
beige ocre = tan
crema = cream
turquesa = turquoise
negruzco negruzca negruzcos negruzcas = blackish
blanquecino blanquecina blanquecinos blanquecinas blancuzco = whitish
rojizo rojiza rojizos rojizas = reddish
amarillento amarillenta amarillentas = yellowish
azulado azulada azulados azuladas = bluish
verdoso verdosa verdosos verdosas = greenish
parduzco pardusco = brownish
grisáceo grisácea grisáceas = grayish
"""),
    "it": table("""
nero nera neri nere = black
bianco bianca bianchi bianche = white
rosso rossa rossi rosse = red
giallo gialla gialli gialle = yellow
blu azzurro azzurra azzurri azzurre celeste = blue
verde verdi = green
marrone marroni bruno bruna brune bruni = brown
grigio grigia grigi grigie = gray
arancio arancione arancioni arancia = orange
argento argentato argentata argentea argenteo argentei = silver
dorato dorata dorate oro = golden
rosa = pink
viola violaceo violacea = purple
oliva olivastro = olive
beige ocra = tan
crema = cream
turchese = turquoise
nerastro nerastra nerastre = blackish
biancastro biancastra biancastre = whitish
rossastro rossastra rossiccio = reddish
giallastro giallastra giallastre = yellowish
azzurrastro bluastro bluastra = bluish
verdastro verdastra = greenish
brunastro brunastra = brownish
grigiastro grigiastra = grayish
"""),
}
# "Bleu clair", "azul oscuro": the shade of a colour just named, not a colour of its own.
SHADES = {"fr": {"clair", "claire", "clairs", "claires", "foncé", "foncée", "foncés", "foncées", "pâle", "pâles", "vif", "vive", "vifs", "vives", "très", "intense", "électrique", "ciel", "nuit_"},
          "es": {"claro", "clara", "claros", "claras", "oscuro_", "pálido", "pálida", "intenso", "intensa", "brillante", "brillantes", "vivo", "muy", "eléctrico", "celeste"},
          "it": {"chiaro", "chiara", "chiare", "scuro_", "pallido", "pallida", "vivo", "intenso", "acceso", "brillante", "molto", "elettrico"}}
# "Une bande foncée" is a dark band; "bleu foncé" is a blue.
DARKS = {"fr": {"sombre", "sombres", "foncé", "foncée", "foncés", "foncées"}, "es": {"oscuro", "oscura", "oscuros", "oscuras"}, "it": {"scuro", "scura", "scuri", "scure"}}

WORD = re.compile(r"[^\W\d_]+(?:['’](?=[^\W\d_]))?(?:-[^\W\d_]+)*|\d+(?:[.,]\d+)?|\n|[^\w\s]", re.UNICODE)


def german_colour(word):
    """"dunkelbraunen" is a brown, "schwarzbraun" a blackish brown, "gelb-schwarz" both."""
    for ending in ("", "e", "en", "er", "es", "em"):
        stem = word[:len(word) - len(ending)] if ending else word
        if ending and not word.endswith(ending):
            continue
        for tail in ("", "farben", "farbig", "gefärbt"):
            base = stem[:len(stem) - len(tail)] if tail else stem
            if tail and not stem.endswith(tail):
                continue
            base = base.rstrip("-")
            if base in DE_COLOURS:
                return DE_COLOURS[base]
            for cut in range(3, len(base) - 2):
                first, last = base[:cut], base[cut:]
                if last in DE_COLOURS:
                    if first in DE_SHADES or first in ("dunkel",):
                        return DE_COLOURS[last]
                    if first in DE_COLOURS:
                        tint = DE_COLOURS[first]
                        return f"{DE_TINT.get(tint, tint)} {DE_COLOURS[last]}"
    return None


def german(word):
    low = word.lower().replace("’", "'")
    if low in DE_PARTS: return DE_PARTS[low]
    if low in DE_WORDS: return DE_WORDS[low]
    colour = german_colour(low)
    if colour: return colour
    if "-" in low:
        parts = [german_colour(p) for p in low.split("-") if p]
        if parts and all(parts): return " and ".join(parts)
        return "x"
    bare = re.sub(r"(?:e|en|er|es|em)$", "", low)
    if bare in DE_SHADES or low in DE_SHADES: return DROP
    if low.isdigit() or re.fullmatch(r"\d+(?:[.,]\d+)?", low): return low.replace(",", ".")
    return "x"


ABBREVIATION = re.compile(r"\b(?:z\. ?B|u\. ?a|d\. ?h|ca|bzw|bis zu|etc|cf|sp|spp|p\. ?ex|env|usw|sog|max|min|Ø|St|vgl|ggf|evtl|cm|m|kg|km|mm)\.(?=\s*[a-zäöü0-9(])")
MEASURED = re.compile(r"\d")


def pieces(text, language):
    """[(english, start, end)] of a text, before the order of words is put right."""
    parts = {} if language == "de" else ROMANCE[language]["parts"]
    words = {} if language == "de" else ROMANCE[language]["words"]
    colours = {} if language == "de" else ROMANCE_COLOURS[language]
    source = [(m.group(0), m.start(), m.end()) for m in WORD.finditer(ABBREVIATION.sub(lambda m: " " * len(m.group(0)), text))]
    out, i = [], 0
    while i < len(source):
        raw, start, end = source[i]
        if raw in ".;:,\n()":
            out.append((raw, start, end)); i += 1; continue
        if not raw[0].isalnum() :
            out.append((DROP, start, end)); i += 1; continue
        if language == "de":
            out.append((german(raw), start, end)); i += 1; continue
        matched = None
        for n in (5, 4, 3, 2, 1):
            chunk = source[i:i + n]
            if len(chunk) < n or any(c[0] in ".;:,\n()" for c in chunk): continue
            phrase = " ".join(c[0].lower().replace("’", "'") for c in chunk).replace("' ", "'")
            english = parts.get(phrase, words.get(phrase, colours.get(phrase)))
            if english is not None:
                matched = english, n; break
        if matched:
            english, n = matched
            # "La zone dorsale", "colorazione dorsale": the upper side, not the fin.
            if n == 1 and english in ("dorsal fin", "anal fin", "pelvic fins") and out and out[-1][0] in ("x", "color", "body color", "part", "margin"):
                english = "dorsal surface" if english == "dorsal fin" else "x"
            out.append((english, start, source[i + n - 1][2])); i += n; continue
        low = raw.lower().replace("’", "'")
        if "'" in low and not low.endswith("'"):  # "l'œil", "d'argent"
            head, _, rest = low.partition("'")
            known = parts.get(rest, words.get(rest, colours.get(rest)))
            before = words.get(head + "'", DROP)
            out.append((" ".join(w for w in (before, known or "x") if w), start, end)); i += 1; continue
        previous = out[-1][0] if out else ""
        if low in DARKS[language]:
            out.append((DROP if previous.split(" ")[-1] in ENGLISH_COLOURS else "dark", start, end)); i += 1; continue
        if low in SHADES[language]:
            out.append((DROP, start, end)); i += 1; continue
        if "-" in low:
            found = [colours.get(p, "shade" if p in SHADES[language] | DARKS[language] else None) for p in low.split("-")]
            if all(found):
                found = [f for f in found if f != "shade"]
                out.append((" and ".join(found) if found else DROP, start, end)); i += 1; continue
        if re.fullmatch(r"\d+(?:[.,]\d+)?", low):
            out.append((low.replace(",", "."), start, end)); i += 1; continue
        out.append(("x", start, end)); i += 1
    return [p for p in out if p[0] != DROP]


ENGLISH_COLOURS = {w for v in [*ROMANCE_COLOURS.values()] for e in v.values() for w in e.split()} | set(DE_TINT) | set(DE_TINT.values())
PATTERN_NOUNS = {"stripes", "stripe", "spots", "spot", "ocellus", "ocelli", "saddles", "saddle", "margin", "rings", "ring", "tips"}
ADJECTIVES = ENGLISH_COLOURS | {"vertical", "horizontal", "diagonal", "broad", "narrow", "large", "small", "round", "long", "dark"}
FINS = {"dorsal fin": "dorsal", "anal fin": "anal", "caudal fin": "caudal", "pectoral fins": "pectoral", "pelvic fins": "pelvic"}


def ordered(items):
    """"Stripes vertical white" to "vertical white stripes", and "fins dorsal, anal and caudal" to
    the list English writes before the noun."""
    out, i = [], 0
    while i < len(items):
        word = items[i][0]
        if word in PATTERN_NOUNS:
            j = i + 1
            while j < len(items) and (all(w in ADJECTIVES for w in items[j][0].split())
                                      or items[j][0] in ("and", "or", "to") and j + 1 < len(items) and all(w in ADJECTIVES for w in items[j + 1][0].split())
                                      or items[j][0] == "of" and j + 1 < len(items) and all(w in ENGLISH_COLOURS for w in items[j + 1][0].split())
                                      or items[j][0] == "of" and j + 2 < len(items) and items[j + 1][0] == "color" and all(w in ENGLISH_COLOURS for w in items[j + 2][0].split())
                                      or items[j][0] == "color" and items[j - 1][0] == "of"):
                j += 1
            moved = [x for x in items[i + 1:j] if x[0] not in ("of", "color")]
            # Directions first: the reader wants "vertical black stripes" and not "black vertical".
            moved.sort(key=lambda x: x[0] not in ("vertical", "horizontal", "diagonal"))
            out += moved + [items[i]]
            i = j
        elif word == "fins":
            j, names = i + 1, []
            while j < len(items) and (items[j][0] in FINS or items[j][0] in (",", "and") and j + 1 < len(items) and items[j + 1][0] in FINS):
                if items[j][0] in FINS: names.append(items[j])
                j += 1
            if names:
                for n, item in enumerate(names):
                    if n: out.append(("and" if n == len(names) - 1 else ",", item[1], item[1]))
                    out.append((FINS[item[0]], item[1], item[2]))
                out.append(("fins", items[i][1], items[i][2]))
                i = j
            else:
                out.append(items[i]); i += 1
        else:
            out.append(items[i]); i += 1
    return out


def translate(text, language):
    items = pieces(text, language)
    if language != "de":
        items = ordered(items)
    english, starts, at = [], [], 0
    for word, start, end in items:
        glue = "" if word in ".,;:\n)" or not english else " "
        at += len(glue)
        english.append(glue + word)
        starts.append((at, start, end))
        at += len(word)
    positions = [s[0] for s in starts]

    def original(span):
        first, last = bisect_right(positions, span[0]) - 1, bisect_right(positions, max(span[0], span[1] - 1)) - 1
        inside = starts[max(first, 0):last + 1]
        return [min(s[1] for s in inside), max(s[2] for s in inside)]
    english = "".join(english)
    # "The back and sides, the belly is white": the comma ends the list, so it must end the clause.
    english = re.sub(rf"((?:{PART_NAMES}) and (?:the )?(?:{PART_NAMES})) ?,(?= (?:the |x )*(?:{PART_NAMES}) (?:is|has|white|black|\\w+ish)\\b)", lambda m: m.group(1) + ";" * (len(m.group(0)) - len(m.group(1))), english)
    return english, original


PART_NAMES = "|".join(sorted({"dorsal", "anal", "caudal", "pectoral", "pelvic"} | {v for v in DE_PARTS.values()}, key=len, reverse=True))
# What the glossary's plain word order can get wrong: a colour that belongs to the edge, the base,
# the inside or a part of what is named, or to the marking beside it.
NOT_THE_WHOLE = re.compile(rf"\b(?:margin|tips|base|inside|part|behind|under|over|between|before|near|around|below|above|along)\b(?: (?:x|of|the|in|and|or|its|dorsal|anal|caudal|pectoral|pelvic|fins?|,))*$")


def doubtful(row, english):
    before, words = english[:row["span"][0]], english[row["span"][0]:row["span"][1]]
    clause = re.split(r"[.;:]", before)[-1]
    if re.search(r"\binside\b", clause + words + re.split(r"[.;:,]", english[row["span"][1]:])[0]):
        return True
    if row["kind"] == "colour" and not row["edge"]:
        return bool(NOT_THE_WHOLE.search(clause.rstrip()) and not re.match(r"(?:margin|tips)", words)) or "margin" in words
    if row["kind"] == "feature":
        # "Broader than long", "covered with horns", "humps over the eyes".
        near = english[max(0, row["span"][0] - 12):row["span"][0]]
        return row["value"] == "longSnout" and bool(re.search(r"\b(?:broad|wide|high)\b", near)) or row["value"] == "humpHead" and bool(re.match(r"\W*(?:over|above) the eye", english[row["span"][1]:])) \
            or row["value"] == "horns" and "shell" in clause
    if row["kind"] == "pattern":  # a lone "line" is as often the lateral line, or one that is only imagined
        return words.strip() in ("stripe", "spot") or row["pattern"] == "stripes" and not (row["colours"] or row["direction"] or row["place"]) and "stripes" not in words
    return False


# The parts of an article about looks, and about how the animal lives.
LOOKS = re.compile(r"merkmal|beschreib|aussehen|erschein|färbung|körper|größe|descri|morpho|morfol|livr|apparence|aparien|aspect|aspett|caract|caratter|colorac|coloraz|anatom", re.I)
LIFE = re.compile(r"lebens|vorkommen|verbreit|verhalten|ökolog|habitat|hábitat|répartition|distribu|distribuz|comport|écolog|ecolog|biolog|vita|mode de vie", re.I)
NAMES = re.compile(r"\b(?:genannt|heißt|bekannt|Namen?|appelé|nommé|noms?|llamad\w|conocid\w|nombres?|chiamat\w|nom[ei]|not[oa] come|Synonym\w*)\b", re.I)
CAPTION = re.compile(r"^\s*(?:mini|miniatur|thumb|vignette|miniatura|gauche|left|right|links|rechts|droite|izquierda|derecha|upright)\b|\w+\|")
END = re.compile(r"^(?:literatur|einzelnachweise|weblinks|références|voir aussi|liens externes|notes|bibliographie|referencias|enlaces externos|véase|bibliografía|note|altri progetti|collegamenti esterni|galerie|galería|galleria|quellen)\b", re.I)


def article_lines(text):
    """[(section, is it about looks, start, line)] of an article, as describe.article_fields."""
    out, looks, life, section, at = [], True, True, "opening", 0
    for line in text.split("\n"):
        start, at = at, at + len(line) + 1
        words = line.strip()
        if not words:
            continue
        if len(words) <= 60 and len(words.split()) <= 7 and not words.endswith((".", ":", ",", ";", "!", "?")):
            if END.match(words):
                break
            section, looks, life = words, bool(LOOKS.search(words)), bool(LIFE.search(words))
            continue
        if CAPTION.match(words):  # a caption's own words, then the text that follows it on the same line
            continue
        if looks or life:
            out.append((section, looks, start, line))
    return out


YOUNG = re.compile(r"\b(?:sub-?\s?adul|juv[eé]n|jeune|jung(?:tier|fisch|en?\b)|giovan|alevin|immatur|inmadur|j[oó]ven|halbwüchsig)", re.I)
GROWN = re.compile(r"(?<!sub)(?<!sub-)(?:\badult|erwachsen|ausgewachsen|\bmâle|\bfemelle|\bmacho|\bhembra|\bmasch|\bfemmin|männchen|weibchen)", re.I)


def still_young(line, at):
    """The sentence named a young animal before this, and no grown one since: "in the young the bars
    are orange; the fins have black spots"."""
    sentence = line[max(line.rfind(mark, 0, at) for mark in (". ", "\n")) + 1:at]
    young = [m.end() for m in YOUNG.finditer(sentence)]
    return bool(young) and not GROWN.search(sentence, young[-1])


def read_article(text, language, names=(), crustacean=False):
    """describe.read_article for one of these languages. Spans are of the original text."""
    import describe
    first = re.match(r".*?[a-zà-ÿß)]\.(?=\s|$)", text, re.S)
    text = " " * first.end() + text[first.end():] if first else text
    text = re.sub(r"[^.\n]*" + NAMES.pattern + r"[^.\n]*", lambda m: " " * len(m.group(0)), text)
    for name in sorted({n for n in names if n}, key=len, reverse=True):
        text = re.sub(r"\b" + re.escape(name) + r"(?:e?[ns])?\b", lambda m: " " * len(m.group(0)), text, flags=re.I)
    out, skipped = [], {}
    for section, looks, start, line in article_lines(text):
        english, original = translate(line, language)
        if crustacean:  # its abdomen is what a diver calls the tail
            english = re.sub(r"\bbelly\b", "tail ", english)
        rows, left = describe.read(({"morphdat": english} if looks else {}) | {"life": english})
        for row in rows:
            if row["kind"] == "shape":  # shape words here are the ones a glossary gets wrong
                continue
            if doubtful(row, english) or row["stage"] == "main" and row["kind"] in ("colour", "pattern", "feature") and still_young(line, original(row["span"])[0]):
                skipped["uncertain in translation"] = skipped.get("uncertain in translation", 0) + 1
                continue
            row["read"] = english[row["span"][0]:row["span"][1]]
            row["span"] = [at + start for at in original(row["span"])]
            row["field"] = section
            out.append(row)
        for reason, count in left.items():
            skipped[reason] = skipped.get(reason, 0) + count
    return out, skipped
