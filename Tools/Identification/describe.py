"""Read observations out of a scientific description, keeping what belongs to what.

"Caudal fin yellow", "blue-edged orange stripe on cheek" and "juveniles with five black bars"
become a yellow tail, an orange stripe on the cheek and, for the juvenile only, five black
bars. `Tools/FishBaseIntake/traits.py` reads the same text into flat lists for the catalogue;
this keeps the relationship.

The rule throughout is to say less rather than guess:

- a statement is used only where a colour or pattern and its place are written together;
- "maybe", "sometimes", "some specimens", another species, breeding or night colours, preserved
  specimens, and colours that change as the animal grows assert nothing, and are counted;
- "no", "without" and "lacks" are respected, with the rules of traits.py;
- juveniles, males, females and phases are kept apart;
- a direction is recorded only when the text gives one. "Band" alone has none.

Every observation carries the characters it was read from, so it can be checked against the
source without copying the source here.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "FishBaseIntake"))
import traits  # noqa: E402

# The app's colours (MarineColor). "dark" is kept as a word of its own: black or brown.
COLOURS = {
    "black": "black blackish", "white": "white whitish cream creamy", "gray": "gray grey grayish greyish", "silver": "silver silvery",
    "brown": "brown brownish tan bronze chocolate", "red": "red reddish scarlet crimson maroon", "orange": "orange orangish",
    "yellow": "yellow yellowish gold golden", "green": "green greenish", "olive": "olive olivaceous", "blue": "blue bluish navy turquoise cyan",
    "pink": "pink pinkish rosy salmon", "purple": "purple purplish violet lavender mauve lilac magenta", "dark": "dark dusky",
}
COLOUR = {w: c for c, words in COLOURS.items() for w in words.split()}
# "Yellowish brown" is a brown; "reddish to brown" is both.
TINTS = {w for w in COLOUR if w.endswith("ish")} | {"dark", "dusky", "silvery", "olivaceous", "creamy", "rosy"}
SHADES = {"pale", "light", "bright", "deep", "vivid", "brilliant", "intense", "pure", "dull", "faint", "faintly", "slightly", "medium", "uniform", "uniformly",
          "iridescent", "metallic", "translucent", "semi", "very", "rich", "darker", "lighter", "paler", "brighter", "solid", "shiny", "neon", "electric"}
PATTERNS = {
    "stripes": "stripe stripes band bands bar bars line lines streak streaks crossbar crossbars crossband crossbands pinstripe pinstripes",
    "spots": "spot spots dot dots speck specks speckle speckles speckling fleck flecks spotting", "eyespot": "ocellus ocelli eyespot eyespots",
    "patches": "patch patches blotch blotches blotching mottling", "saddles": "saddle saddles",
    "net": "reticulation reticulations reticulum network", "ring": "ring rings",
}
PATTERN = {w: p for p, words in PATTERNS.items() for w in words.split()}
# Adjectives that are a pattern on their own: "body mottled", "spotted".
PATTERN_ADJECTIVES = {"spotted": "spots", "speckled": "spots", "striped": "stripes", "banded": "stripes", "barred": "stripes", "blotched": "patches",
                      "mottled": "patches", "reticulated": "net", "marbled": "patches"}
SINGULAR = {"stripe", "band", "bar", "line", "streak", "spot", "ocellus", "eyespot", "patch", "blotch", "saddle", "ring", "dot", "crossbar", "crossband"}
DIRECTIONS = {"vertical": "vertical", "vertically": "vertical", "transverse": "vertical", "transversal": "vertical", "horizontal": "horizontal", "longitudinal": "horizontal", "longitudinally": "horizontal",
              "lengthwise": "horizontal", "oblique": "diagonal", "diagonal": "diagonal", "obliquely": "diagonal", "midlateral": "horizontal"}
LOOKS = {"narrow", "broad", "wide", "thin", "thick", "large", "small", "tiny", "big", "minute", "round", "rounded", "oval", "oblong", "elongate", "elongated", "short", "long", "fine",
         "distinct", "indistinct", "diffuse", "diffused", "prominent", "conspicuous", "distinctive", "irregular", "regular", "wavy", "zigzag", "close", "set", "closely", "spaced", "scattered", "numerous", "several", "many",
         "few", "curved", "straight", "continuous", "broken", "median", "single", "double", "characteristic", "contrasting", "squarish", "rectangular", "triangular", "crescentic", "obscure", "slender",
         "more", "less", "or", "well", "defined", "evenly", "equal", "sized", "roundish", "circular", "semicircular", "strong", "bold", "larger", "smaller", "wider", "narrower", "main", "additional", "other", "similar", "parallel", "colored", "coloured", "like", "shaped", "ocellated", "ocellate",
         "alternating", "submarginal", "subterminal", "marginal", "lateral", "variable", "size", "eye", "pupil", "distinctly", "hourglass", "basal", "faded", "incomplete", "complete"} - {"eye"}
NUMBERS = {w: i + 1 for i, w in enumerate("one two three four five six seven eight nine ten eleven twelve".split())} | {"a": 1, "an": 1, "single": 1, "pair": 2, "thirteen": 13, "fourteen": 14, "fifteen": 15}

# Longest first. None swallows a colour that isn't on the outside of the animal.
PLACES = [
    ("tailBase", "caudal peduncle|peduncle|base of caudal fin|base of the caudal fin|base of tail|base of the tail|caudal fin base|caudal base|tail base|caudal fin origin"),
    ("tail", "caudal fin|caudal fins|caudal|tail fin|tail|caudal lobes|caudal fin lobes|caudal lobe|lobes of caudal fin|lobe of caudal fin|upper caudal lobe|lower caudal lobe"),
    ("dorsalFin", "spinous dorsal fin|soft dorsal fin|first dorsal fin|second dorsal fin|dorsal fin|dorsal fins|spinous dorsal|soft dorsal|first dorsal|second dorsal|spinous portion of dorsal fin|soft portion of dorsal fin|spinous part of dorsal fin|soft part of dorsal fin|dorsal fin membrane|dorsal fin membranes"),
    ("analFin", "anal fin|anal fins|soft anal fin"), ("pectoralFin", "pectoral fin|pectoral fins|pectorals|pectoral|pectoral disc"),
    ("pelvicFin", "pelvic fin|pelvic fins|pelvics|ventral fin|ventral fins"),
    ("fins", "fins|all fins|other fins|unpaired fins|vertical fins|fin"), ("medianFins", "median fins"),
    ("head", "head|nape|top of head|dorsal part of head|side of head|sides of head|upper part of head|head region|carapace front"),
    ("face", "face"), ("snout", "snout|snout tip|tip of snout|rostrum"), ("forehead", "forehead|interorbital|interorbital space|interorbital area|interorbital region"),
    ("cheek", "cheek|cheeks|preopercle|suborbital area"), ("claws", "claws|claw|chelae|chela|chelipeds|cheliped|pincers|pincer"), ("legs", "legs|leg|walking legs|walking leg|ambulatory legs|pereiopods|pereopods"),
    ("antennae", "antennae|antenna|antennal flagella|antennal flagellum|rhinophores|rhinophore"), ("arms", "arms|arm|tentacles|tentacle"),
    ("mantleEdge", "mantle margin|mantle edge|margin of mantle|margin of the mantle|edge of mantle|edge of the mantle|mantle skirt|parapodial margin|parapodial margins"),
    ("gill", "gill plume|gill plumes|branchial plume|gill tuft|gill tufts|gill branches|opercle|operculum|gill cover|gill opening|gill slit|opercular flap|opercular margin|upper end of gill opening|edge of operculum|opercular membrane|posterior edge of operculum"),
    ("eye", "eye|eyes|iris|orbit"), ("mouth", "lips|lip|mouth|jaws|jaw|upper lip|lower lip"), ("chin", "chin|throat"),
    ("back", "back|dorsum|dorsal surface|dorsal side|upper body|upper half of body|upper part of body|upper sides|upper side|upper half|upper surface|dorsal part of body|dorsal half of body|dorsal half|dorsal profile|midline of back|upper two thirds of body|dorsal midline|above lateral line|upper back|dorsal portion"),
    ("belly", "belly|abdomen|venter|ventral surface|ventral side|underside|undersides|lower body|lower half of body|lower part of body|lower sides|lower side|lower half|ventral part of body|ventral half|ventral half of body|breast|thorax|lower surface|below lateral line|ventral portion"),
    ("side", "side|sides|flank|flanks|side of body|sides of body|midside|middle of side|middle of sides|lateral line|midlateral line|mid side"),
    ("rear", "posterior half of body|posterior part of body|rear half of body|posterior half|posterior portion of body|rear of body|posterior body"),
    ("front", "anterior half of body|anterior part of body|front half of body|anterior half|anterior portion of body|anterior body"),
    ("face", "mask|facial mask"), ("body", "skin|body|trunk|body side|carapace|shell|disc|disk|mantle"),
    (None, "teeth|tooth|gill rakers|gill raker|peritoneum|mouth cavity|inside of mouth|inner mouth|buccal cavity|pharynx|tongue|barbel|barbels|spine|spines|dorsal spines|rays|ray|filament|filaments|pupil|gill membrane|gill membranes|cirrus|cirri"
           "|egg|eggs|larva|larvae|scale|scales|each scale|scale centers|scale margins|scale rows|esca|lure|illicium|photophore|photophores|luminous organ|papillae|stalk|stalks|palps|testes|ovary|flesh|meat|intestine|vertebrae|skin flaps|skin flap|scutes|scute|lateral line scales|lateral line pores|pores|ridge|ridges"
           "|hydroids|coral|corals|sponge|sponges|sand|mud|algae|water|reef|reefs|substrate"),
]
PLACE = {tuple(phrase.split()): place for place, phrases in PLACES for phrase in phrases.split("|")}
LONGEST = max(map(len, PLACE))
MEDIAN = ("dorsalFin", "analFin", "tail")
FIN_PLACES = {"dorsalFin", "analFin", "pectoralFin", "pelvicFin", "fins", "tail", "medianFins"}
FIN_WORD = {"dorsal": "dorsalFin", "anal": "analFin", "caudal": "tail", "pectoral": "pectoralFin", "pelvic": "pelvicFin", "ventral": "pelvicFin", "dorsals": "dorsalFin"}
EDGES = {"margin", "margins", "edge", "edges", "border", "borders", "edging", "tip", "tips", "fringe", "rim"}
EDGED = {"edged", "margined", "tipped", "bordered", "rimmed", "fringed"}
LINKS = {"is", "are", "being", "was", "mostly", "entirely", "mainly", "usually", "generally", "largely", "always", "often", "overall", "all", "completely", "almost", "nearly", "also", "color", "colored", "coloured", "coloration", "with", "a", "more", "somewhat", "typically", "predominantly", "primarily", "basically", "strongly", "rather", "distinctly", "totally"}
BESIDE = {"below", "beneath", "under", "behind", "above", "near", "between", "before", "anterior", "posterior", "opposite", "beyond", "past"}
UPPER, LOWER = {"above", "dorsally"}, {"below", "ventrally", "beneath", "underneath"}
OPENERS = {"body", "color", "colors", "coloration", "overall", "general", "generally", "ground", "background", "basic", "life", "fresh", "adult", "adults", "in", "of", "the", "with", "characterized", "distinguished", "by", "having", "following", "characters", "this", "species", "is", "are", "usually", "mostly", "mainly", "uniform", "uniformly",
           "typically", "further", "additionally", "its", "a", "an", "and", "to", "males", "male", "females", "female", "juveniles", "juvenile", "young", "live", "when", "alive", "has", "have", "entirely", "predominantly", "often", "large", "main", "primarily", "dominant", "typical", "individuals", "specimens", "sharks", "octopuses", "crabs", "rays", "turtles", "being", "primary", "final", "were", "both", "sexes", "phases", "larger", "fully", "grown", "mature", "description", "diagnosis", "it", "they", "fish", "fishes", "shark", "octopus", "crab", "shrimp", "lobster", "eel", "moray", "ray", "turtle", "seahorse", "wrasse", "goby", "initial", "terminal", "phase", "tp", "ip", "small"} | SHADES
AFTER_BODY = {"with", "body", "color", "coloration", "colour", "overall", "above", "in", "and", "to", "on", "except", "dorsally", "having", "or", "ground", "background", "general", "becoming", "without", "covered"}

SKIP = [
    ("preserved specimens", re.compile(r"\b(?:alcohol|preserv\w*|formalin|ethanol|dead specimens?|when dead|after death|dried)\b")),
    ("breeding, night or mood colours", re.compile(r"\b(?:courtship|courting|spawning|breeding|nuptial|at night|nocturnal col\w*|night col\w*|when (?:disturbed|excited|stressed|frightened|resting|sleeping|displaying)|displaying|ripe|nesting)\b")),
    ("some individuals only", re.compile(r"\b(?:(?:some|few|many|certain|rare|other|larger?|smaller?) (?:individuals?|specimens?)|individuals? (?:from|with)|specimens? (?:from|with)|some (?:fish|have|with|are)|populations?|variants?|variet(?:y|ies)|morphs?|color forms?|varies|variable|variations?|depending|except in|subspecies|form from|either|absent or|rare|rarely|occasional\w*|sometimes|may|might|can|often absent|if present|when present|holotype|paratypes?|hybrids?)\b")),
    ("changes with growth", re.compile(r"\b(?:becom\w+|changing|changes?|turning|turns?|with (?:age|growth|size|increasing)|fad(?:e|es|ing)|disappear\w*|developing|lost|losing|loses?|transition\w*|until|growing)\b")),
    ("another species", re.compile(r"\b(?:whereas|unlike|compared|comparison|similar to|resembl\w+|mimic\w*|confused|instead of|rather than|other species|congeners?|in contrast|vs|versus|differs? from|than (?:in|that)|sibling|closely related|relatives?|model|looks like|(?:in|of) (?:that|those|this other|the other|another) species|very similar)\b")),
]
STAGES = {"juvenile": "juvenile", "juveniles": "juvenile", "young": "juvenile", "subadult": "juvenile", "subadults": "juvenile", "male": "male", "males": "male", "female": "female", "females": "female",
          "adult": "main", "adults": "main"}
REF = re.compile(r"\((?:see\s+)?Refs?\.?\s*#?([^)]*)\)|\bRefs?\.?\s*#?\s*(\d[\d,;&and ]*)", re.I)


def negation_scopes(words):
    """The rules of traits.py, and "the absence of bars", which it doesn't know."""
    return traits.negation_scopes(["without" if word == "absence" else word for word in words])


def clauses(text):
    """(start, end, words) of each clause; parentheses are left out, since they mostly hold references,
    counts and what other species look like. Also the references of the clause's sentence."""
    text = str(text or "")
    blank = lambda m: " " * len(m.group(0))
    plain = traits.TAG_RE.sub(blank, text)
    references = [(m.start(), re.findall(r"\d+", m.group(1) or m.group(2) or "")) for m in REF.finditer(plain)]
    plain = REF.sub(blank, plain)
    plain = re.sub(r"(?<=[a-z,])\s*\r?\n\s*(?=[a-z])", blank, plain)  # a line that wraps in the middle of a sentence
    while re.search(r"\([^()]*\)", plain):
        plain = re.sub(r"\([^()]*\)", blank, plain)
    at = 0
    for sentence in re.split(r"((?<!\d)[.](?=\s|$)|(?<=\d)[.](?=\s+[A-Z]|\s*$)|\n+)", plain):
        start, at = at, at + len(sentence)
        if len(sentence) < 3:
            continue
        # The references written at the end of a sentence, or before the next one, support it.
        refs = next((r for p, r in references if p >= start), [])
        inside = start
        for part in re.split(r"([;:])", sentence):
            if part not in (";", ":"):
                for begin, piece in by_form(inside, part):
                    yield begin, begin + len(piece), piece, refs, begin == start
            inside += len(part)


CONTRAST = re.compile(r",?\s+(?:while|whereas|but|and)\s+(?=(?:the\s+|in\s+(?:the\s+)?|larger?\s+|small\s+|mature\s+|young\s+)?(?:adults?|juveniles?|young|males?|females?|initial|terminal|final)\b)", re.I)
STAGE_WORD = re.compile(r"\b(?:adults?|juveniles?|young|sub-?adults?|males?|females?|initial|terminal|final|primary)\b", re.I)


def by_form(start, part):
    """"Juveniles are white, while adults are green" is two statements. "Males and females are" is one."""
    at = 0
    for m in CONTRAST.finditer(part):
        before = part[at:m.start()]
        if STAGE_WORD.search(before) and len(STAGE_WORD.sub("", before).split()) >= 3:
            yield start + at, before
            at = m.end()
    yield start + at, part[at:]


def tokens(part):
    """Lower-case words and commas with their offsets. A hyphen or slash separates words."""
    found = []
    for m in re.finditer(r"[A-Za-z]+|\d+(?:\.\d+)?|,", part):
        word = m.group(0).lower().replace("colour", "color")
        if word not in ("the", "its", "their", "his", "her"):  # "base of the tail" is "base of tail"
            found.append((word, m.start(), m.end()))
    return found


class Clause:
    """One clause, read left to right. `used` marks words that already say something."""

    def __init__(self, words):
        self.words = words
        self.used = [False] * len(words)
        self.negated, self.unclear = negation_scopes(words)
        self.places = {}
        i = 0
        while i < len(words):
            for n in range(min(LONGEST, len(words) - i), 0, -1):
                place = PLACE.get(tuple(words[i:i + n]), 0)
                if place == "back" and n == 1 and i + 1 < len(words) and words[i + 1] == "of":
                    continue  # "the back of its dorsal fin"
                if place != 0:
                    self.places[i] = (place, n)
                    i += n - 1
                    break
            i += 1
        self._fin_lists()

    def _fin_lists(self):
        """"Dorsal, anal and caudal fins" and "dorsal and anal fins" name each of them."""
        w = self.words
        self.lists = {}
        for i, word in enumerate(w):
            if word not in ("fin", "fins") or i == 0:
                continue
            names, j = [], i - 1
            while j >= 0 and (w[j] in FIN_WORD or w[j] in ("and", ",", "or", "soft", "spinous", "first", "second", "fins", "fin")):
                if w[j] in FIN_WORD:
                    names.insert(0, FIN_WORD[w[j]])
                j -= 1
            start = j + 1
            while start < i and w[start] in ("and", ",", "or"):
                start += 1
            if len(set(names)) > 1:
                for k in [k for k in self.places if start <= k <= i]:
                    del self.places[k]
                self.places[start] = ("list", i - start + 1)
                self.lists[start] = tuple(dict.fromkeys(names))

    def place_at(self, i):
        """(places, words) starting at i."""
        if i not in self.places:
            return None
        place, n = self.places[i]
        if place == "list":
            return self.lists[i], n
        return (MEDIAN if place == "medianFins" else (place,)), n

    def place_ending(self, end):
        for i, (_, n) in self.places.items():
            if i + n == end:
                return i
        return None

    def place_after(self, i, reach=5):
        """The place a preposition at i points to: "on the upper cheek"."""
        for j in range(i + 1, min(len(self.words), i + 1 + reach)):
            if j in self.places:
                return self.place_at(j)[0], j
            if self.words[j] in COLOUR or self.words[j] in PATTERN or self.words[j] in (",", "with", "from", "and"):
                return None
        return None

    def colours_back(self, end):
        """The colours written just before `end`: "blue edged orange", "yellow and black". Returns (colours, edge colours, start)."""
        found, edge, i, only_shade = [], [], end - 1, True
        while i >= 0:
            word = self.words[i]
            if word in EDGED and i > 0:  # "blue edged"
                j = i - 1
                while j >= 0 and (self.words[j] in COLOUR or self.words[j] in SHADES):
                    if self.words[j] in COLOUR:
                        edge.append(COLOUR[self.words[j]])
                    j -= 1
                if j == i - 1:
                    break
                i = j
                continue
            if word in COLOUR:
                # "Yellowish brown": the second word is the colour.
                nexts = self.words[i + 1] if i + 1 < end else ""
                if not (word in TINTS and nexts in COLOUR):
                    found.insert(0, COLOUR[word])
                i -= 1
            elif word in SHADES or word in LOOKS and i - 1 >= 0 or word in DIRECTIONS:
                i -= 1
            elif word in ("and", "to", "or", ",") and i > 0 and (self.words[i - 1] in COLOUR) and found:
                i -= 1
            else:
                break
        return list(dict.fromkeys(found)), edge, i + 1


def colours_from(clause, i, limit=12):
    """Colours read forward from i: "bright yellow to orange". Returns (colours, end)."""
    found, w = [], clause.words
    start = i

    def is_colour(k):
        while k < len(w) and w[k] in SHADES:
            k += 1
        return k if k < len(w) and w[k] in COLOUR else None
    while i < len(w) and i - start < limit:
        word = w[i]
        if word in COLOUR:
            if not (word in TINTS and i + 1 < len(w) and w[i + 1] in COLOUR):
                found.append(COLOUR[word])
            i += 1
        elif word in SHADES or not found and word in LINKS:
            i += 1
        elif word in ("and", "to", "or", "through") and found and i + 1 < len(w) and (w[i + 1] in COLOUR or w[i + 1] in SHADES and i + 2 < len(w) and w[i + 2] in COLOUR):
            i += 1
        elif word == "," and found and (k := is_colour(i + 1)) is not None:  # "white, pink and black", not "brown, white belly"
            while k + 1 < len(w) and w[k + 1] in COLOUR:
                k += 1
            if k + 1 < len(w) and w[k + 1] not in (",", "and", "or"):
                break
            i += 1
        else:
            break
    return list(dict.fromkeys(found)), i


def count_before(clause, start, end, noun):
    """The number written with a pattern. "Three rows of spots" counts rows, so it gives none."""
    w = clause.words[max(0, start - 6):end]
    if any(x in ("rows", "row", "series", "sets", "set", "pairs", "groups", "about", "than", "over") for x in w) and noun not in SINGULAR:
        return None
    if "more" in w or "least" in w:
        return None
    numbers = []
    for j in range(end - 1, max(-1, start - 5), -1):
        word = clause.words[j]
        if word in NUMBERS and not (word in ("a", "an") and noun not in SINGULAR):
            numbers.append(NUMBERS[word])
        elif re.fullmatch(r"\d{1,2}", word):
            numbers.append(int(word))
        elif word in ("to", "or", "of") or word in COLOUR or word in SHADES or word in LOOKS or word in DIRECTIONS or word in EDGED:
            continue
        else:
            break
    if not numbers or not 1 <= min(numbers) or max(numbers) > 30:
        return None
    if noun not in SINGULAR and max(numbers) == 1:
        return None
    return [min(numbers), max(numbers)]


def subject_of(words):
    """(place, where its words end) when a sentence is about one part: "The tail has nine black bands"."""
    clause = Clause(words)
    first = min(clause.places, default=None)
    if first is None or first > 5 or {",", "with", "body"} & set(words[:first]):
        return None
    places, n = clause.place_at(first)
    after = words[first + n:first + n + 3]
    if len(places) != 1 and set(places) != set(MEDIAN) and not all(p.endswith("Fin") or p == "tail" for p in places) or not VERBS & set(after):
        return None
    place = places[0] if len(places) == 1 else "fins"
    return None if place in (None, "body", "side", "back", "front", "rear") else (place, first + n)


VERBS = {"is", "are", "has", "have", "bears", "bear", "shows", "show", "may", "usually", "generally", "also", "often"}


def read_clause(words):
    """Observations of one clause, as dictionaries without provenance."""
    c = Clause(words)
    out = []
    w = c.words
    blocked = lambda a, b: any(i in c.negated or i in c.unclear for i in range(a, b))
    if "islands" in w or any(x in ("internal", "internally", "teeth", "villiform", "canines", "rakers", "vomer", "palatines", "cirri", "peritoneum") for x in w):
        return []

    def subject(i):
        """The part a "with" or a bare list in the same comma part belongs to: "caudal fin with …"."""
        j = i - 1
        while j >= 0 and w[j] != ",":
            if w[j] in ("with", "bearing", "having", "has", "have"):
                k = j - 1
                while k >= 0 and (w[k] in COLOUR or w[k] in SHADES or w[k] in LINKS or w[k] in ("fused", "rounded", "forked", "truncate", "lunate", "transparent", "hyaline", "clear", "each", "to", "and") and w[k] != "with"):
                    k -= 1
                start = c.place_ending(k + 1)
                # "Body below dorsal fin with yellow spots": the spots are not on the fin.
                while start is not None and any(x in BESIDE for x in w[max(0, start - 2):start]):
                    k = next(k for k in range(start - 1, -1, -1) if w[k] in BESIDE)
                    start = c.place_ending(k)
                return (c.place_at(start)[0], start) if start is not None else None
            j -= 1
        return None

    # 1. Patterns: "five narrow black bars", "a white band across the head".
    for i, word in enumerate(w):
        kind = PATTERN.get(word)
        if not kind or word in ("line", "lines") and i > 0 and w[i - 1] in ("lateral", "midlateral", "scale", "pored", "in"):
            continue
        if word in ("line", "band", "ring", "patch", "series") and i + 1 < len(w) and w[i + 1] == "of" and i + 2 < len(w) and w[i + 2] not in COLOUR and w[i + 2] not in PATTERN and w[i + 2] not in LOOKS:
            continue  # "a line of pores", "a patch of scales"
        colours, edge, start = c.colours_back(i)
        own = None
        before = c.place_ending(start)  # "cheek stripe", "black dorsal fin spots"
        if before is not None and w[before] not in ("fin", "body"):
            own = c.place_at(before)[0]
            if not colours:
                colours, edge, start = c.colours_back(before)
            else:
                start = before
        if blocked(start, i + 1):
            continue
        direction = next((DIRECTIONS[x] for x in w[max(0, start):i] if x in DIRECTIONS), None)
        count = count_before(c, start, i, word)
        # Where it is: what follows, up to the next comma, noun or "with".
        places, j, ends = None, i + 1, None
        begins = None
        while j < len(w) and j - i <= 9:
            x = w[j]
            if x in (",", "with", "and", "but", "bearing") or x in PATTERN or x in COLOUR and places is None and j > i + 1:
                break
            if x in DIRECTIONS and direction is None and j - i <= 3:
                direction = DIRECTIONS[x]
            if x in ("on", "across", "over", "along", "through", "at", "near", "in", "around", "under", "below", "above", "behind", "beneath", "covering", "encircling", "crossing", "extending", "to", "from", "of", "between", "passing", "running", "bordering"):
                after = c.place_after(j)
                if not after and x in BESIDE:
                    break
                # "Below the dorsal fin", and "running below the dorsal fin".
                if after and (x in BESIDE or (BESIDE - {"anterior", "posterior"}) & set(w[j + 1:after[1]])) and not set(after[0]) <= {"eye"}:
                    j = after[1] + c.place_at(after[1])[1]  # beside the part, not on it
                    continue
                if after:
                    if x == "from" or x == "extending" and begins is None:
                        begins = after[0]
                    elif x == "to" and (begins or places):
                        ends = after[0]
                    elif places is None:
                        places = after[0]
                    j = after[1] + c.place_at(after[1])[1]
                    continue
            j += 1
        if begins and ends:
            front = {"eye", "snout", "head", "gill", "mouth", "cheek", "pectoralFin"}
            if set(begins) & front and set(ends) & {"tail", "tailBase", "rear"}:
                places, direction = ("side",), direction or "horizontal"
            elif places is None:
                places = begins if begins == ends else None
        elif begins and places is None:
            places = begins
        if places is None:
            found = subject(start)
            places = found[0] if found else own
        if places and None in places:
            continue
        if kind == "spots" and i > 0 and w[i - 1] in ("ocellated", "ocellate", "ocellar") and word in SINGULAR:
            kind = "eyespot"
        if kind == "ring" and not colours:
            continue  # the body rings of a pipefish
        if kind == "ring":
            kind, direction = "stripes", "ring"
            if places and "eye" in places:
                direction = None
        # A stripe along the side runs along the body.
        tail_words = " ".join(w[i + 1:i + 6])
        if kind == "stripes" and direction is None and re.match(r"(?:along|down) (?:the )?(?:middle of |mid )?(?:side|sides|midside|body|back|flank)", tail_words):
            direction = "horizontal"
        if not colours and i + 1 < len(w):  # "stripes yellow"
            following, end = colours_from(c, i + 1, 4)
            if following and (end == len(w) or w[end] in (",", "and")) and w[i + 1] not in ("with", "and"):
                colours = following
                for k in range(i + 1, end):
                    c.used[k] = True
        if not colours and i + 2 < len(w) and w[i + 1] in ("of", "in"):  # "bands of black, white and yellow"
            listed, end = [], i + 2
            while end < len(w) and (w[end] in COLOUR or w[end] in SHADES or w[end] in ("and", ",", "or")):
                if w[end] in COLOUR and not (w[end] in TINTS and end + 1 < len(w) and w[end + 1] in COLOUR):
                    listed.append(COLOUR[w[end]])
                end += 1
            if listed and not blocked(i, end):
                colours = list(dict.fromkeys(listed))
                for k in range(i, end):
                    c.used[k] = True
        # "Bars on head, body and fins" are all over it, not on the head alone.
        if places and set(places) & {"head", "gill"} and re.match(r"(?:the )?(?:[a-z]+ )?(?:head|operculum|opercle) (?:and|,) (?:the )?(?:body|trunk|sides?)\b", " ".join(w[i + 2:i + 9])):
            places = None
        for k in range(max(0, start), i + 1):
            c.used[k] = True
        if kind != "stripes":
            direction = None  # "transverse rows of spots": the rows run across, not the spots
        for place in places or (None,):
            out.append(dict(kind="pattern", pattern=kind, colours=colours, place=None if place == "body" else place, direction=direction, count=count, at=(max(0, start), i + 1)))
        if edge:
            for k in range(max(0, start), i + 1):
                c.used[k] = True

    for i, word in enumerate(w):
        kind = PATTERN_ADJECTIVES.get(word)
        if kind and not blocked(i, i + 1) and not (i + 1 < len(w) and w[i + 1] in PATTERN):
            before = i
            while before > 0 and (w[before - 1] in COLOUR or w[before - 1] in SHADES or w[before - 1] in ("heavily", "finely", "densely", "irregularly", "with")):
                before -= 1
            start = c.place_ending(before)
            if start is None and before:
                # "Yellow iris, blotched with brown", "head spotted and banded": still about that part.
                k = before
                while k > 0 and (w[k - 1] in COLOUR or w[k - 1] in SHADES or w[k - 1] in LINKS or w[k - 1] in PATTERN_ADJECTIVES or w[k - 1] in (",", "and", "or", "to", "pigmented")) and w[k - 1] != "with":
                    k -= 1
                start = c.place_ending(k)
                if start is not None and (w[k] in ("and", "or") or start and w[start - 1] in ("except", "excluding")):
                    start = None  # another thing in a list, or the one part it isn't said of
                elif start and c.place_at(start)[0] != ("body",) and w[start - 1] in BESIDE:
                    continue
            place = c.place_at(start)[0] if start is not None else (None,)
            if None in place and start is not None:
                continue
            after = i + 1
            while after < len(w) and (w[after] in PATTERN_ADJECTIVES or w[after] in ("to", "and", "or")):
                after += 1
            if after in c.places and None not in c.place_at(after)[0]:
                place = c.place_at(after)[0]  # "yellow head and striped to mottled body"
            colours, _, first = c.colours_back(i)
            if colours and first < i and not blocked(first, i):
                pass
            else:
                colours = []
            if start is None and not (before == 0 or i <= 6):
                continue
            c.used[i] = True
            for k in range(first if colours else i, i + 1):
                c.used[k] = True
            for p in place:
                out.append(dict(kind="pattern", pattern=kind, colours=colours, place=None if p == "body" else p, direction=None, count=None, at=(max(0, first if colours else i), i + 1)))

    # 2. Edges: "white margin", "caudal fin with yellow tips", "black-tipped fins", "fins edged with blue".
    def edge_places(i, start):
        for j in (i + 1, i + 2):
            if j < len(w) and w[j] in ("on", "of", "to", "along", "at"):
                after = c.place_after(j)
                if after:
                    return after[0]
        before = c.place_ending(start)
        if before is not None:
            return c.place_at(before)[0]
        found = subject(start)
        return found[0] if found else None

    for i, word in enumerate(w):
        if c.used[i]:
            continue
        if word in EDGES:
            colours, _, start = c.colours_back(i)
            own = None
            if not colours:  # "fin margins yellow", "yellow fin tips"
                before = c.place_ending(i)
                if before is not None:
                    own = c.place_at(before)[0]
                    colours, _, start = c.colours_back(before)
                    if not colours:
                        colours, end = colours_from(c, i + 1, 5)
                        start = i
                        if colours and (end < len(w) and (w[end] in PATTERN or w[end] in EDGES or end in c.places)):
                            colours = []
                elif i + 1 < len(w) and w[i + 1] == "of":
                    after = c.place_after(i + 1)
                    if after:
                        own = after[0]
                        colours, end = colours_from(c, after[1] + c.place_at(after[1])[1], 5)
                        start = i
                        if colours and end < len(w) and (w[end] in PATTERN or w[end] in EDGES or end in c.places):
                            colours = []
            if not colours or blocked(start, i + 1):
                continue
            places = own or edge_places(i, start)
            for k in range(max(0, start), i + 1):
                c.used[k] = True
            for place in places or ():
                if place in FIN_PLACES:
                    out.append(dict(kind="colour", colours=colours, place=place, edge=True, at=(max(0, start), i + 1)))
        elif word in EDGED:
            colours, _, start = c.colours_back(i)
            places = None
            if colours and i + 1 < len(w):  # "black tipped fins"
                after = c.place_after(i, 3)
                places = after[0] if after else None
                if places is None:
                    before = c.place_ending(start)
                    places = c.place_at(before)[0] if before is not None else None
            elif i + 1 < len(w) and w[i + 1] in ("with", "in"):  # "fins edged with blue"
                colours, _ = colours_from(c, i + 2, 4)
                before = c.place_ending(i)
                places, start = (c.place_at(before)[0] if before is not None else None), i
            if colours and not blocked(start, i + 1):
                for k in range(max(0, start), i + 1):
                    c.used[k] = True
                for place in places or ():
                    if place in FIN_PLACES:
                        out.append(dict(kind="colour", colours=colours, place=place, edge=True, at=(max(0, start), i + 1)))

    def free(a, b):
        return not any(c.used[k] for k in range(a, b))

    # 3. A part and its colour: "caudal fin yellow", "yellow tail", "body pale grey".
    for i in sorted(c.places):
        places, n = c.place_at(i)
        if None in places:
            for k in range(i, i + n):
                c.used[k] = True
            continue
        end = i + n
        # "Dorsal profile of head" and "base of pectoral fin black": only a part of the part.
        partial = i >= 2 and w[i - 1] == "of" and w[i - 2] in ("base", "bases", "axil", "tip", "tips", "margin", "edge", "part", "half", "portion", "lobe", "lobes", "profile", "rays", "third", "outer", "inner", "rear", "membranes") or i >= 3 and w[i - 1] == "the" and w[i - 2] == "of" and w[i - 3] in ("base", "axil", "tip", "margin", "edge", "part", "half", "portion")
        after_word = w[end] if end < len(w) else ""
        section = section_before(w, i) if places == ("body",) else None
        if section:
            places = (section,)
        if partial or after_word in ("base", "bases", "axil", "axils", "spine", "spines", "rays", "membrane", "membranes", "profile", "depth", "length", "width", "height", "tip", "margin", "lobes"):
            continue
        # Colour written before: "yellow caudal fin", "pale grey body".
        colours, _, start = c.colours_back(i)
        if colours and start < i and free(start, i) and not blocked(start, i) and after_word not in PATTERN and after_word not in EDGES:
            before = c.place_ending(start)
            linked = before is not None and None not in c.place_at(before)[0]
            if not linked or w[i - 1] in COLOUR:  # not "head brown, body …"
                if not (linked and w[start:i].count(",")):
                    for k in range(start, i):
                        c.used[k] = True
                    for place in places:
                        out.append(dict(kind="colour", colours=colours, place=place, edge=False, at=(start, end)))
                    continue
        # Or after: "caudal fin [mostly] yellow". Lists of parts share it: "belly and caudal fin yellow".
        colours, stop = colours_from(c, end, 8)
        if not colours or not free(end, stop) or blocked(end, stop) or blocked(i, end):
            continue
        following = w[stop] if stop < len(w) else ""
        if following in PATTERN or following in EDGES or following in EDGED or following in PATTERN_ADJECTIVES or stop in c.places and None not in c.place_at(stop)[0] and following not in ("body",) or following in LOOKS and stop + 1 < len(w) and w[stop + 1] in PATTERN:
            continue
        if any(x == "with" for x in w[end:stop - 1]) and w[end] == "with" and following and following not in (",", "and"):
            continue
        shared = [places]
        j = i - 1
        while j > 0 and w[j] in ("and", ",") and not section:
            before = c.place_ending(j)
            if before is None or None in c.place_at(before)[0] or not free(before, j):
                break
            if w[j] == "," and w[i - 1] not in ("and", ","):
                break
            shared.append(c.place_at(before)[0])
            j = before - 1
        for k in range(end, stop):
            c.used[k] = True
        for group in shared:
            for place in group:
                out.append(dict(kind="colour", colours=colours, place=place, edge=False, at=(i, stop)))

    # 4. "Bluish green above, silvery below", "dorsal bluish green".
    for i, word in enumerate(w):
        side = "back" if word in UPPER else "belly" if word in LOWER else None
        if side and i not in c.places and not (i + 1 < len(w) and (w[i + 1] in ("the", "lateral", "eye", "eyes", "it", "each", "base", "pectoral") or i + 1 in c.places)):
            colours, _, start = c.colours_back(i)
            if start >= 2 and w[start - 1] == "with" and w[start - 2] in PATTERN_ADJECTIVES:
                continue  # "spotted with black ventrally": the spots are black, not the belly
            if colours and free(start, i) and not blocked(start, i):
                for k in range(start, i):
                    c.used[k] = True
                out.append(dict(kind="colour", colours=colours, place=side, edge=False, at=(start, i + 1)))
        if word in ("dorsal", "ventral") and i not in c.places and "fins" not in w[:i] and i + 1 < len(w):
            colours, stop = colours_from(c, i + 1, 5)
            if colours and w[i + 1] in COLOUR and free(i + 1, stop) and not blocked(i, stop) and (stop == len(w) or w[stop] in (",", "and", "with")):
                for k in range(i, stop):
                    c.used[k] = True
                out.append(dict(kind="colour", colours=colours, place="back" if word == "dorsal" else "belly", edge=False, at=(i, stop)))

    # 5. The whole animal: "greyish with reddish spots", "overall color bright red".
    i = 0
    while i < len(w) and w[i] in OPENERS and w[i] not in COLOUR:
        i += 1
    if i < len(w) and (w[i] in COLOUR) and free(i, i + 1):
        colours, stop = colours_from(c, i, 8)
        following = w[stop] if stop < len(w) else ""
        if colours and free(i, stop) and not blocked(i, stop) and (stop == len(w) or following in AFTER_BODY or following == "," and stop + 1 < len(w) and w[stop + 1] not in COLOUR):
            # "Black and white bands" was used above; "brown head" is a part.
            if stop not in c.places or w[stop] == "body":
                out.append(dict(kind="colour", colours=colours, place="body", edge=False, at=(i, stop)))
    # "It has a reddish to brown colour", "a bluish background".
    for i, word in enumerate(w):
        if word in ("color", "coloration", "background", "hue") and i and not any(o["kind"] == "colour" and o["place"] == "body" for o in out):
            colours, _, start = c.colours_back(i)
            lead = w[start - 1] if start else ""
            if colours and free(start, i) and not blocked(start, i) and lead in ("", "a", "an", "is", "are", "with", "has", "have", "on", "typically", "usually", "generally", "overall", "uniform", "in", "of", ",") and not any(p + n <= start and "," not in w[p + n:start] for p, (_, n) in c.places.items()):
                out.append(dict(kind="colour", colours=colours, place="body", edge=False, at=(start, i)))
    # "Pale brown in colour", wherever it is said, unless a part was just named.
    for i in range(1, len(w) - 1):
        if w[i] == "in" and w[i + 1] in ("color", "coloration"):
            colours, _, start = c.colours_back(i)
            before = max((p + n for p, (_, n) in c.places.items() if p + n <= start and "," not in w[p + n:start]), default=None)
            if colours and free(start, i) and not blocked(start, i) and before is None and not any(o["kind"] == "colour" and o["place"] == "body" for o in out):
                out.append(dict(kind="colour", colours=colours, place="body", edge=False, at=(start, i)))
    return out


# "Ventral part of head and body whitish" is a white belly, not a white fish.
SECTION = re.compile(r"\b(ventral|lower|under|dorsal|upper|anterior|front|fore|posterior|rear|hind) (?:(?:surface|sides?|half|halves|parts?|portions?|fourth|third|quarter|two thirds) )?(?:(?:of|on) )?(?:(?:head|snout|trunk) and )?$")
SECTIONS = {"ventral": "belly", "lower": "belly", "under": "belly", "dorsal": "back", "upper": "back", "posterior": "rear", "rear": "rear", "hind": "rear"}


def section_before(words, i):
    """The part of the body that the words before `body` narrow it to, or None."""
    m = SECTION.search(" ".join(words[:i]) + " ")
    return SECTIONS.get(m.group(1), "front") if m else None


DISC = r"(?:dis[ck]s?|pectoral fin dis[ck])"
ANGULAR = r"(?:diamond(?: shaped)?|rhomb\w*|rhomboid\w*|kite shaped|lozenge(?: shaped)?|quadrangular)"
CIRCULAR = r"(?:(?:sub)?circular|round|rounded|oval|ovoid|oblong)"
FEATURES = [
    ("streamer", r"(?!.*\b(?:slightly|moderately|somewhat|short)\b[^,]{0,12}\b(?:filament\w*|prolonged|produced|elongated?)\b)(?:dorsal|caudal|tail|anal|soft|spine|spines|ray|rays|lobes?|fin)\b[^,]{0,40}\b(?:filamentous|filaments?|prolonged|produced|thread ?like|very elongated?)\b|(?<!slightly )(?<!moderately )(?<!somewhat )\b(?:filamentous|prolonged|thread ?like|trailing|greatly elongated?|very long)\b[^,]{0,24}\b(?:dorsal|caudal|tail|anal|spines?|rays?|lobes?|filaments?)\b"),
    ("humpHead", r"\b(?:hump|bump|bulbous|bulge)\b[^,]{0,24}\b(?:head|forehead|nape|snout)\b|\b(?:head|forehead|nape)\b[^,]{0,16}\b(?:hump|bump|bulbous|humped)\b"),
    ("horns", r"\b(?:horns?|horn ?like)\b(?! (?:of|from|x africa|covered))"),
    ("longSnout", r"\b(?:snouts?|rostrum)\b[^,\d]{0,16}\b(?:very long|long|elongated?|produced|prolonged|beak ?like)\b|\b(?:long|elongated?|produced|prolonged|beak ?like|extended)\s+(?:and \w+ )?(?:snouts?|rostrum|nose)\b"),
    ("tubeMouth", r"\b(?:tubular|tube ?like|tubiform)\s+(?:snouts?|mouths?)\b|\b(?:snout|mouth)\s+(?:tubular|tube ?like)\b"),
    ("thickLips", r"\blips?\b[^,]{0,12}\b(?:thick|fleshy|large|swollen)\b|\b(?:thick|fleshy|swollen|enlarged)\s+(?:and \w+ )?lips\b"),
    ("bigEyes", r"\beyes?\s+(?:very\s+)?(?:large|huge|enormous)\b|\b(?:large|huge|very large|enormous|big)\s+eyes?\b"),
    ("headTufts", r"\b(?:supraorbital|orbital|nape|nuchal|ocular)\s+(?:tentacles?|cirri|cirrus)\b|\b(?:tentacles?|cirri|cirrus)\s+(?:above|over|on)\s+(?:the\s+)?(?:eyes?|nape|head)\b"),
    ("fanFins", r"\bpectoral(?: fins?)?\b[^,\d]{0,18}\b(?:very large|greatly enlarged|wing ?like|fan ?like|huge)\b|\b(?:very large|greatly enlarged|wing ?like|fan ?like|huge)\s+pectoral\b"),
    ("whipTail", r"\btail\b[^,]{0,16}\bwhip ?like\b|\bwhip ?like\s+tail\b"),
    ("longTail", r"\btail\s+(?:very\s+|extremely\s+)long\b|\b(?:very|extremely)\s+long\s+tail\b|\bcaudal fin\s+(?:very|extremely)\s+long\b"),
    ("projectingJaw", r"\b(?:projecting|protruding)\s+lower\s+jaw\b|\blower\s+jaw\s+(?:strongly\s+)?(?:projecting|protruding)\b"),
    ("barbels", r"\b(?:pairs? of|two|one|long|chin|maxillary|with)\s+(?:\w+\s+)?barbels?\b"),
    ("bluntHead", r"\b(?:blunt|steep)\s+(?:head|snout|forehead)\b|\bhead\s+(?:very\s+)?blunt\b"),
    # Rays: the outline of the disc, the tail and the head.
    ("diamondDisc", rf"\b{ANGULAR}\b[^,]{{0,30}}\b{DISC}\b|\b{DISC}\b[^,\d]{{0,30}}\b{ANGULAR}\b"),
    ("roundDisc", rf"\b{CIRCULAR}\b(?! (?:corners?|edges?|margins?|tips?|snout|apices|angles?))[^,]{{0,16}}\b{DISC}\b|\b{DISC}\b (?:(?:is|nearly|almost|roughly|about|thick|thickened|fleshy|flattened|and) )*{CIRCULAR}\b(?! (?:corners?|edges?|margins?|tips?|outer))"),
    ("wideDisc", rf"\b{DISC}\b[^,]{{0,20}}\b(?:much wider|much broader|extremely wide|very wide|very broad|twice as (?:wide|broad)|(?:one and a half|1\.5|two|2) times (?:as |wider|broader))|\b(?:disc|disk|body|rays?|species) [^,]{0,20}\b(?:much|far|about twice|nearly twice|over twice|almost twice|twice) (?:wider|broader|as wide|as broad) (?:than|as) (?:it is )?long\b"),
    ("shortTail", r"\b(?:very |relatively |rather |extremely )?short (?:(?:slender|thin|thick|stout|and|filamentous) )*tail\b(?! (?:fin|lobe|stem|spine))|\btail (?:(?:is|very|relatively|rather|extremely) )*short\b"),
    ("tailFlap", r"\b(?:ventral|dorsal|cutaneous|skin|tail|caudal|membranous|deep|broad|flag ?like|black|high|low)\s+(?:fin ?)?folds?\b|\btail\b[^,]{0,30}\b(?:fin ?folds?|flag)\b"),
    ("thorny", r"\b(?<!small )(?<!few )(?<!tiny )(?:thorns?|thorny|bucklers?|spear shaped tubercles|large tubercles|enlarged (?:thorn ?like )?denticles)\b"),
    ("projectingHead", r"\bhead\b[^,]{0,16}\b(?:protrud\w+|projecting|projects|distinct from) (?:\w+ ){0,3}disc\b|\b(?:protruding|projecting) (?:snout|head)\b"),
    # Sharks: the two back fins beside each other.
    ("equalDorsals", r"\bdorsal fins?\b[^,]{0,30}\b(?:(?:of |about |nearly |almost |roughly |approximately |the |a )*(?:equal|similar|same)(?:ly)?(?: in)? sized?(?! as anal)|equal in size|(?:nearly|almost|about|as) (?:as )?large as (?:the )?first)\b|\b(?:equal|similar|equally|similarly) (?:sized )?dorsal fins\b"),
    ("smallSecondDorsal", r"\bsecond dorsal(?: fin)?\b[^,]{0,14}\b(?:much smaller|very small|tiny|minute|far smaller)\b|\b(?:tiny|minute|very small) second dorsal\b"),
    # Animals that aren't fish.
    ("transparent", r"(?<!fin )(?<!fins )\b(?:transparent|translucent|see ?through|glassy)\b(?! (?:fins?|margins?|edges?|membranes?|window|areas?|patch|larva\w*|eggs?|tips?|when young|secondary|cornea|papillae|skin))"),
    ("decorated", r"\b(?:decorates?|decorating|decorated) (?:itself|themselves|shells?|carapaces?|body|bodies|with)\b|\b(?:covers?|camouflages?) (?:itself|themselves|shells?|carapaces?|body|bodies|backs?) (?:\w+ )?with\b"),
    ("paddleLegs", r"\b(?:paddle ?(?:like|shaped)?|paddles|oar ?like|swimming legs?|swimmerets? shaped)\b(?! (?:tail|fins?|snout))|\blast (?:pair of )?(?:walking )?legs? (?:are |is )?(?:flattened|flat)\b"),
    ("longLegs", r"\b(?:very |extremely |rather )?long (?:(?:slender|thin|spindly|spiny|walking|and) )*legs\b|\blegs (?:(?:are|is|very|extremely|and|slender|thin) )*long\b"),
    ("longClaws", r"\b(?:very |extremely )?(?:long|elongated?) (?:(?:slender|thin|narrow|spiny|and) )*(?:claws|chelae|chelipeds|pincers)\b|\b(?:claws|chelae|chelipeds|pincers) (?:(?:are|very|extremely|and|narrow|slender) )*(?:long|elongated?)\b"),
    ("stalkedEyes", r"\b(?:long|stalked|tall) (?:eye ?stalks?|eyes)\b|\beyes? (?:(?:are|on|very|at|the|end|of) )*(?:long |tall )?stalks?\b"),
    ("bumpySkin", r"\b(?:warts?|warty|papillae|papillate|tubercles|tuberculate|teats|wrinkled|knobbly|bumpy|rugose)\b"),
    ("frill", r"\bfins?\b[^,]{0,40}\b(?:entire|whole|full|almost (?:the )?(?:entire|whole)|nearly (?:the )?(?:entire|whole)) (?:length of (?:the )?)?mantle\b|\bfins?\b[^,]{0,24}\b(?:surround\w*|encircl\w*|run\w* along|extend\w* (?:along|around))\b[^,]{0,20}\bmantle\b"),
    ("tailSpine", r"\b(?:lancet|scalpel)\s?like\s+spine\b|\bspines?\s+on\s+(?:each side of\s+)?(?:the\s+)?caudal\s+peduncle\b|\bpeduncular\s+(?:spines?|plates?|bucklers?)\b"),
]
# The outline of the tail fin: "caudal fin deeply forked", "a rounded tail". Not its lobes, corners or spots,
# and not a range ("rounded to truncate").
HOW = r"(?:(?:very|deeply|slightly|moderately|strongly|weakly|broadly|distinctly|clearly|gently|shallowly|somewhat|evenly|is|are|of adults|shape) )*"
OUTLINE = r"(?:caudal(?: fin)?|tail(?: fin)?)"
NOT_FIN = r"(?! (?:fin|to|or|lobes?|corners?|tips?|rays?|spots?|spines?|base|peduncle|blotch|bars?|ends?|scales?|mark|ocellus|patch|area|margin of|in juveniles?|filaments?))"
TAILS = {name: rf"\b{OUTLINE} {HOW}(?:{words})\b{NOT_FIN}|\b(?:{words}) {OUTLINE}\b{NOT_FIN}"
         for name, words in {"forkedTail": "forked|bifurcated", "crescentTail": "lunate|emarginate|crescent shaped|crescentic", "roundedTail": "rounded|round", "pointedTail": "pointed", "squareTail": "truncate|truncated|squared"}.items()}
# These two pairs shade into each other; any other two are two shapes, and nothing says which.
ALIKE_TAILS = [{"forkedTail", "crescentTail"}, {"crescentTail", "squareTail"}]
FEATURES = [(name, re.compile(pattern)) for name, pattern in [*FEATURES, *TAILS.items()]]


# What a word means depends on the animal: a ray's "short tail" isn't a fish's, and a fish's "tubercles"
# are not a sea cucumber's. A reading outside these animals is dropped.
SHELLFISH = {"crustacean", "mollusk", "octopus", "squid", "sea cucumber", "jellyfish", "sea star", "sea anemone", "sea urchin", "worm", "sea squirt", "horseshoe crab"}
FEATURES_OF = {**{name: {"ray"} for name in ("diamondDisc", "roundDisc", "wideDisc", "shortTail", "tailFlap", "projectingHead")}, "thorny": {"ray", "shark"},
               "equalDorsals": {"shark"}, "smallSecondDorsal": {"shark"}, "transparent": SHELLFISH, "bumpySkin": {"octopus", "sea cucumber", "sea star", "sea anemone", "nudibranch"},
               **{name: {"crustacean", "horseshoe crab"} for name in ("decorated", "paddleLegs", "longLegs", "longClaws", "stalkedEyes")}, "frill": {"squid", "mollusk"}}
FEATURES_OF["decorated"] = {"crustacean", "sea urchin"}


def one_tail(found):
    return len(found) < 2 or any(set(found) <= pair for pair in ALIKE_TAILS)


LIVES = [
    ("behaviour", "hiding", r"\b(?:crevices?|under ledges|beneath ledges|ledges|overhangs?|in (?:small |large )?(?:holes|caves)|caves|caverns?|hides?(?= (?:in|under|among|amongst|beneath|within|by|during|inside|between|behind|itself|when|at))|hiding|takes? (?:shelter|refuge)|shelters?(?= (?:in|under|among|amongst|beneath|within|by|during|inside|between|behind))|sheltering|secretive|retreats? (?:in|to|under|into))\b"),
    ("behaviour", "burrowing", r"\b(?:burrows?|burrowing|bur(?:y|ies|ied) (?:itself|themselves|in)|buried)\b"),
    ("behaviour", "resting", r"\brests?\s+(?:on|upon|in|under|motionless)\b|\bresting\s+(?:on|in|under)\b|\blies?\s+(?:motionless|on the|on sand)\b"),
    ("behaviour", "perching", r"\bperch(?:es|ed|ing)?\b"), ("behaviour", "hovering", r"\bhover(?:s|ing)?\b"),
    ("behaviour", "schooling", r"\b(?:schools?|schooling|shoals?|large groups|aggregations?|gregarious)\b"), ("behaviour", "pairs", r"\b(?:in|as|monogamous|swims? in|form|forms|forming) (?:\w+ )?pairs\b|\bin a pair\b"),
    ("behaviour", "solitary", r"\b(?:solitary|singly)\b"), ("behaviour", "cleaning", r"\bcleaner\b|\bcleaning stations?\b|\bcleans (?:other|larger)\b"),
    ("behaviour", "camouflage", r"\b(?:camouflaged?|well camouflaged|cryptic|resembl\w+ (?:a )?(?:rock|leaf|leaves|algae|seaweed))\b"),
    ("behaviour", "vertical", r"\b(?:head down|head up|(?:vertical|upright) (?:position|posture)|(?:swims?|hangs?|drifts?|floats?|stands?|hovers?) (?:\w+ )?vertically)\b"), ("behaviour", "mouthbrooding", r"\bmouth ?brood\w*\b|\boral brood\w*\b|\bincubat\w+ (?:the )?eggs in (?:the|his|its|their) mouth"),
    ("behaviour", "digging", r"\b(?:sifts?|sifting|digs?|digging|rooting|rummag\w+)\b"), ("behaviour", "grazing", r"\b(?:grazes?|grazing|scrap(?:es|ing))\b"),
    ("behaviour", "mound", r"\bmounds?\b"), ("behaviour", "crawling", r"\b(?:walks?|crawls?)\b"),
    ("habitat", "sand", r"\bsand(?:y)?\b"), ("habitat", "rubble", r"\brubble\b"), ("habitat", "mud", r"\b(?:mud|muddy|silt|silty)\b"), ("habitat", "rock", r"\b(?:rocky|rocks|boulders?)\b"),
    ("habitat", "seagrass", r"\b(?:sea ?grass(?:es)?|eelgrass|zostera|weed beds?|weedy)\b"), ("habitat", "mangrove", r"\bmangroves?\b"), ("habitat", "wreck", r"\b(?:ship)?wrecks?\b"),
    ("habitat", "anemone", r"\banemones?\b"), ("habitat", "wall", r"\b(?:drop ?offs?|steep (?:outer )?(?:reef )?slopes|walls?)\b"), ("habitat", "lagoon", r"\blagoons?\b"),
    ("habitat", "open water", r"\b(?:open water|midwater|mid water|water column|pelagic|open sea|open ocean|well above the bottom)\b"), ("habitat", "surface", r"\b(?:near|at|close to|on) the surface\b|\bsurface waters?\b"),
]
LIVES = [(kind, value, re.compile(pattern)) for kind, value, pattern in LIVES]
DIET = re.compile(r"\b(?:feeds?|feeding|eats?|preys?|diet|consumes?|larvae|eggs|spawn\w*|marketed|caught|aquarium|fishery|trawl\w*|minimum depth|maximum depth)\b")
# Words before a place or habit that say the animal isn't there or doesn't do it. `traits.py` knows "not" and
# "without"; these it doesn't.
AVOIDS = re.compile(r"\b(?:absent (?:from|in|on)|avoids?|avoiding|(?:seldom|rarely|never|hardly ever)(?: (?:found|seen|occurs?|enters?|observed|encountered|caught))?(?: (?:in|on|over|at|near|within|among|from))?) (?:(?:the|a|any|or|and|dense|shallow|deep|inshore|coastal) )*$")
# What it eats, visits or hides from, or what people make of it.
OTHERS_DO = {"schooling": re.compile(r"\bother (?:\w+ )?$"), "cleaning": re.compile(r"\b(?:visits?|visiting|access to|attends?|attending) (?:\w+ ){0,3}$")}
NOT_THE_PLACE = {"sand": re.compile(r"^ ?paper\b")}
STAGE_AT_SEA = re.compile(r"\b(?:post ?)?larva\w*\b|\bpelagic (?:larva\w*|stage|juveniles?|eggs?|predators?|polyphagic)\b")
EGGS = re.compile(r"\beggs?\b")
MIMIC = re.compile(r"\bmimic\w*|\bassociated with\b.*\bspecies\b")


def is_about_it(value, words, hit):
    """Whether the words around a habit or a place say it of this animal, and don't deny it."""
    before, after = " ".join(words[:hit[0]]) + " ", " " + " ".join(words[hit[1]:])
    if AVOIDS.search(before) or value in OTHERS_DO and OTHERS_DO[value].search(before) or value in NOT_THE_PLACE and NOT_THE_PLACE[value].search(after):
        return False
    return not (value == "open water" and STAGE_AT_SEA.search(" ".join(words)))


def matches(pattern, words):
    """The first match that isn't negated."""
    text = " ".join(words)
    negated, unclear = negation_scopes(words)
    for m in pattern.finditer(text):
        first = text[:m.start()].count(" ")
        span = range(first, first + m.group(0).count(" ") + 1)
        if not any(i in negated or i in unclear for i in span):
            return first, span[-1] + 1
    return None


def depth_ratio(text):
    """Body length over greatest depth, where the description measures it in standard length."""
    blank = lambda m: " " * len(m.group(0))  # so that the span is the text's own
    plain = REF.sub(blank, traits.TAG_RE.sub(blank, str(text or "")))
    found = re.search(r"\b(?:greatest |maximum )?(?:body depth|depth of (?:the )?body|greatest depth(?: of body)?|depth)\b[^.;\d]{0,28}?(\d{1,2}(?:\.\d+)?)\s*(?:-|--|–|to)?\s*(\d{1,2}(?:\.\d+)?)?\s*(?:times )?(?:in|into)\s+(?:SL|standard length)\b", plain, re.I)
    if not found:
        return None
    low = float(found.group(1)); high = float(found.group(2) or low)
    if not 0.8 <= low <= high <= 80 or high > low * 2.2:
        return None
    return low, high, found.start(), found.end()


HEADING = re.compile(r"^[A-Z][^.!?]{2,60}$")
LOOKS_SECTIONS = re.compile(r"descri|characteristic|appearance|identif|morpholog|anatom|colou?r|size|physical", re.I)
LIFE_SECTIONS = re.compile(r"habitat|distribution|behav|biolog|ecolog|range|life|feeding|diet", re.I)


def article_fields(text):
    """The parts of an article about looks and about where it lives, with where each starts.
    Taxonomy, aquarium care, fishing and the names of things it is confused with are left out."""
    out, section, at = [], "opening", 0
    for line in text.split("\n"):
        start, at = at, at + len(line) + 1
        words = line.strip()
        if not words:
            continue
        if HEADING.match(words) and len(words.split()) <= 7:
            section = words
            if words.lower() in ("references", "gallery", "external links", "see also", "notes", "further reading"):
                break
            continue
        looks = section == "opening" or bool(LOOKS_SECTIONS.search(section))
        if looks or LIFE_SECTIONS.search(section):
            out.append((section, looks, start, line))
    return out


NAMING = re.compile(r"\b(?:known (?:\w+ )?as|called|common(?:ly)? names?|named|name is|referred to)\b", re.I)


def without_names(text, names):
    """The text with the species' own names blanked: "the orange-spotted spinefoot has" says nothing
    about spots, and the app reads names itself. So is the first sentence, which only names it."""
    first = re.match(r".*?[a-z)]\.(?=\s|$)", text, re.S)
    if first:
        text = " " * first.end() + text[first.end():]
    text = re.sub(r"[^.\n]*" + NAMING.pattern + r"[^.\n]*", lambda m: " " * len(m.group(0)), text, flags=re.I)
    for name in sorted({n for n in names if n}, key=len, reverse=True):
        text = re.sub(r"\b" + re.escape(name) + r"(?:e?s)?\b", lambda m: " " * len(m.group(0)), text, flags=re.I)
    return text


def read_article(text, names=()):
    """As `read`, for a whole article."""
    text = without_names(text, names)
    out, skipped = [], {}
    for section, looks, start, line in article_fields(text):
        rows, left = read(({"morphdat": line} if looks else {}) | {"life": line})
        for row in rows:
            if row["kind"] == "shape":
                continue
            row["span"] = [row["span"][0] + start, row["span"][1] + start]
            row["field"] = section
            out.append(row)
        for reason, count in left.items():
            skipped[reason] = skipped.get(reason, 0) + count
    return out, skipped


def read(fields):
    """{field name: text} to (observations, counts of what was left out).

    An observation has kind, its values, `stage` ("main", "juvenile", "male", "female",
    "initialPhase", "terminalPhase"), `field`, `span` in that field and `references`."""
    out, skipped = [], {}

    def leave(reason):
        skipped[reason] = skipped.get(reason, 0) + 1

    for field, text in fields.items():
        if not text:
            continue
        looks = field.startswith("morphdat")
        carried, dead = None, False
        for start, end, part, refs, is_first in clauses(text):
            words = tokens(part)
            if not words:
                continue
            plain = [t[0] for t in words]
            joined = " ".join(plain)
            if is_first:
                carried, dead = None, False
            stages = [STAGES[x] for x in plain if x in STAGES]
            if re.search(r"\b(?:(?:initial|primary) (?:color )?phases?|ip)\b", joined): stages = [s for s in stages if s not in ("male", "female")] + ["initialPhase"]
            if re.search(r"\b(?:(?:terminal|final) (?:color )?(?:phases?|males?)|tp|supermales?)\b", joined): stages = [s for s in stages if s != "male"] + ["terminalPhase"]
            named = set(stages)
            if is_first and plain[0] in STAGES or is_first and re.match(r"(?:initial|terminal) phase|(?:large|small|adult|mature) (?:males?|females?|juveniles?)", joined):
                carried = named
            if not named and carried and not is_first:
                named = carried
            if named == {"main"}: named = set()
            # "Females and juveniles are brown": both are.
            both = re.match(r"(?:both |in |small |young |adult |larger? )*(\w+) and (?:\w+ )?(\w+)\b", joined)
            if len(named) == 2 and both and {STAGES.get(both.group(1)), STAGES.get(both.group(2))} == named:
                forms = sorted(named)
                if set(forms) == {"male", "female"} or "main" in forms and "juvenile" not in forms: forms = ["main"]
            elif len(named) > 1:
                leave("compares forms")
                continue
            else:
                forms = [next(iter(named), "main")]
            def note(item, a, b):
                for stage in forms:
                    out.append({**item, "stage": stage, "field": field, "span": [start + words[a][1], start + words[min(b, len(words)) - 1][2]], "references": refs})
            if looks:
                interesting = any(x in COLOUR or x in PATTERN or x in PATTERN_ADJECTIVES for x in plain)
                if re.search(r"\b(?:in life|fresh|alive|live|living)\b", joined): dead = False
                if SKIP[0][1].search(joined): dead = True
                # "Grey with white spots, gradually becoming green": what comes before the change stands.
                change = SKIP[3][1].search(joined)
                if change and joined[:change.start()].count(" ") >= 4 and {",", "and"} & set(joined[:change.start()].split()):
                    keep = max(i for i, x in enumerate(plain[:joined[:change.start()].count(" ")]) if x in (",", "and"))
                    words, plain = words[:keep], plain[:keep]
                    joined = " ".join(plain)
                    if not words: continue
                distinct = re.search(r"\bdistinguished\b.*?\bby\b", joined)
                if distinct and not re.search(r"\b(?:whereas|instead of|vs|versus|rather than)\b", joined):
                    skip_text = joined[distinct.end():]
                else:
                    skip_text = joined
                reason = "preserved specimens" if dead else next((name for name, pattern in SKIP[1:] if pattern.search(skip_text)), None)
                if not reason and re.search(r"\b[A-Z]\.\s?[a-z]{3,}", part) and not distinct:
                    reason = "another species"
                if reason:
                    if interesting: leave(reason)
                    continue
                offset = joined[:distinct.end()].count(" ") + 1 if distinct else 0
                if distinct and any(x in PATTERN or x in COLOUR for x in plain[:offset]): offset = 0
                subject = subject_of(plain[offset:])
                for item in read_clause(plain[offset:]):
                    a, b = item.pop("at")
                    if item["kind"] == "pattern":
                        if item.get("place") is None and subject and subject[1] <= a and not any(subject[1] <= i < b for i in Clause(plain[offset:]).places):
                            item["place"] = subject[0]
                        if "each" in plain or "every" in plain:
                            item["count"] = None  # "a spot on each scale" isn't one spot
                    note(item, a + offset, b + offset)
                hits = {name: hit for name, pattern in FEATURES if (hit := matches(pattern, plain))}
                tails = [name for name in hits if name in TAILS]
                if "transparent" in hits and EGGS.search(joined): del hits["transparent"]  # the jelly round them
                for name, hit in hits.items():
                    if name not in tails or one_tail(tails): note(dict(kind="feature", value=name), *hit)
            else:
                if DIET.search(joined) or MIMIC.search(joined) or SKIP[2][1].search(joined) or SKIP[4][1].search(joined):
                    continue
                for kind, value, pattern in LIVES:
                    hit = matches(pattern, plain)
                    if hit and is_about_it(value, plain, hit): note(dict(kind=kind, value=value), *hit)
    ratio = depth_ratio(fields.get("morphdat.AddChars"))
    if ratio:
        low, high, a, b = ratio
        shape = "compressed" if high <= 2.3 else "serpentine" if low >= 16 else "elongated" if low >= 6.5 else None
        if shape:
            out.append(dict(kind="shape", value=shape, stage="main", field="morphdat.AddChars", span=[a, b], references=[], measured=[low, high]))
    return out, skipped
