"""Imports animated units from the sprite pack in assets/ into the game.

    python tools/art/import_units.py            # build everything
    python tools/art/import_units.py --sheet    # also write a review sheet to tools/art/out/units_sheet.png

What it writes (under VaultHunter/assets/sprites/):
  enemies/units/<unit>/{idle,run,attack,hit,death}.png   one strip per animation, all frames the same size
  enemies/units/units.json        manifest entries for those strips (merged into sprites.json by sprites.gd)
  enemies/units/creature_map.json creature-name slug -> unit, read by enemy.gd
  npcs/<slug>.png + its sprites.json entry, for the town NPCs in NPCS below
  vfx/<key>.png + its sprites.json entry, for the effects in FX below (greyscale: the game tints them)

Edit CREATURES / NPCS to change who looks like what, then rerun. A unit written as "name@deg"
is hue-shifted by deg degrees (saturated pixels only), e.g. "f6_treant@-95" turns the ice treant green. Per-creature art in
enemies/creatures/<slug>.png still wins over this map.
"""
import json
import os
import re
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
import duelyst as D  # noqa: E402

GAME = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", "..", "VaultHunter", "assets", "sprites"))
OUT = os.path.join(GAME, "enemies", "units")

# enemy.gd draws a unit at unit_size(radius) * scale, where unit_size(16) = 1. Pick scale so the idle body is
# about TARGET px tall (or wide, for long beasts) at radius 16. The player is about 34 px tall.
TARGET = 48.0
ANIMS = ["idle", "run", "attack", "hit", "death"]

# Creature name -> unit. Names cover creatures.json, guardians, rare bosses, wildlife and cave dwellers.
CREATURES = {
    # Overworld wildlife and the Coppervein Deeps
    "Vale Hare": "neutral_critterc", "Thicket Stag": "neutral_prongbok", "Tusked Boar": "f2_special",
    "Grey Wolf": "f6_spiritwolf", "Bog Lantern-Wisp": "f1_sunwisp", "Vale Footpad": "neutral_mercmelee1",
    "Tunnel Gnawer": "neutral_beastcavern", "Deep Crawler": "neutral_monsterblacksandburrower", "Rock Grub": "f5_gro",
    "Glow Bat": "f1_sunstonemaiden", "Vein Golem": "neutral_golemstone",
    # 1 Rootcellar Warrens
    "Burrow Gnawer": "neutral_beastcavern", "Mossback Toad": "neutral_beastswamp", "Sporecap Shambler": "neutral_golemnature",
    "Thornhide Matron": "f5_catalystquillbeast", "The Rootmother": "f6_treant@-95",
    "Glitterhoard Gnawer": "neutral_grincher", "Lord Tinsel of the Midden": "neutral_grincher",
    # 2 Drowned Chapel
    "Bellwater Drowner": "neutral_mercfrostbonenaga", "Candle Wisp": "neutral_monstercrystalwisp", "Barnacle Crawler": "f6_crystalbeetle",
    "Choir Revenant": "neutral_ghoulie", "Abbess Silt": "f3_aymarahealer",
    "Bell-Hearted Founder": "neutral_bastion", "Master Grue the Twice-Cast": "neutral_bastion",
    # 3 Cinderpit Mine
    "Cinder Imp": "f3_incinera", "Slag Mite": "f5_magma", "Coal-Eyed Miner": "neutral_mercmelee4", "Foreman Brand": "neutral_contentiousbrute",
    "The Furnace Wyrmling": "neutral_monsterflamewing", "Cinderjaw": "neutral_veteranflamewing",
    "Ember Paymaster": "neutral_mrgoldmclover", "Paymaster Scrimp": "neutral_mrgoldmclover",
    # 4 Grumbald's Larder
    "Crumb Beetle": "f3_miniscarab", "Jam Ooze": "f4_ooz", "Risen Dough Golem": "neutral_golemrunesand", "Kitchen Mouser": "neutral_letigresscub",
    "Grumbald the Giant Cook": "neutral_bloodletter", "Grumbald": "neutral_bloodletter",
    "Rindbore Weevil Queen": "f3_scarabtera", "Old Mother Rindgnaw": "f3_scarabtera",
    # 5 Glasswing Orchard
    "Glasswing Wasp": "f6_icehornet", "Amber Grub": "neutral_monstercoiledcrawler", "Orchard Scarecrow": "neutral_shuffler",
    "Hive Lancer": "f3_windslicer", "Queen Vitrea": "f6_huldra",
    "Cider-Drunk Glasswing": "f2_orizuru", "Sir Swillwing the Unsteady": "f2_orizuru",
    # 6 Orvald's Barrow
    "Barrow Thrall": "neutral_golem_crossbones", "Grave Hound": "neutral_beastdarkharbinger", "Tomb Archer": "neutral_mercranged1",
    "Barrow Knight": "f4_desolater", "Mound-King Orvald": "neutral_inquisitorkron",
    "Barrow Embalmer": "f3_curseddervish", "Mother Ochre": "f3_curseddervish",
    # 7 Whispering Library
    "Inkling": "f4_gloomchaser", "Animated Tome": "neutral_spelljammer", "Shelf Mimic": "neutral_tombstone", "The Overdue": "f4_nightsorrow",
    "The Index": "neutral_cryptographer", "Runaway Manuscript": "neutral_spellsammermk2", "The Unfinished Folio": "neutral_spellsammermk2",
    # 8 Steamveil Baths
    "Bathhouse Leech": "f4_gor", "Lather Ooze": "neutral_fog", "Marble Attendant": "f3_zodiac", "Scaldshell Snapper": "f5_ankylos",
    "The Boiling Dowager": "neutral_ladylocke", "Dowager Calidine": "neutral_ladylocke",
    "Great Drain Eel": "neutral_serpenti", "Gullet the Drain-King": "neutral_serpenti",
    # 9 Clockwork Foundry
    "Rivet Swarm": "neutral_z0r", "Cogwork Sentry": "neutral_mechaz0rchassis", "Boiler Golem": "f5_tank", "Steam Warden": "f1_ironcliffeguardian",
    "The Grand Regulator": "neutral_mechaz0rsuper", "Rejected Masterwork": "neutral_deceptib0t", "Odd-Job the Reject": "neutral_deceptib0t",
    # 10 Mycelium Cathedral
    "Sporeling": "neutral_gro", "Cap Brute": "neutral_paddo", "Mindspore Puppet": "neutral_monsterputridmindflayer",
    "Mycel Priest": "neutral_mercmindwarper", "The Bloom That Thinks": "f5_mythronquest",
    "Chorus Husk": "f4_abomination", "Many-Mouthed Abelard": "f4_abomination",
    # 11 Ashen Battlefield
    "Ash Legionnaire": "neutral_mercmelee3", "Banner Wraith": "f4_phantasm", "Siege Crawler": "neutral_razorcraggolem",
    "Warlord's Herald": "f2_demononi", "Marshal Cindervane": "boss_chaosknight",
    "Ash Sapper": "neutral_mercgrenadier", "Sergeant Sootfuse the Never-Blown": "neutral_mercgrenadier",
    # 12 Sweltering Glasshouse
    "Needlebeak Hummer": "f5_pteryx", "Pitcher Lurker": "f5_mandrake", "Orchid Mantis": "neutral_monstershreddingmantis",
    "Grafted Gardener": "neutral_chloroara", "The Stranglewood": "neutral_hollowgrovekeeper",
    "Carrion Titan Bloom": "neutral_soboro", "Duchess Reek": "neutral_soboro",
    # 13 Frostbound Citadel
    "Snowmaw Wolf": "f6_ravager", "Rimeguard": "f6_vanarsentinel", "Ice Wraith": "f6_ghostseraphim", "Glacial Templar": "f6_sinergyunit",
    "The Winter Regent": "f6_altgeneraltier2", "Frostbitten Physician": "f6_ilenamk2", "Physician-General Vorlaine": "f6_ilenamk2",
    # 14 Serpent Bazaar
    "Basket Serpent": "neutral_shirodogdragon", "Coil Merchant": "f3_palacetrinketeer", "Venom Dancer": "f2_onnabugeisha",
    "Scale Broker": "f3_allomancer", "Matriarch Velisse": "boss_serpenti",
    "Pawnbroker Serpent": "neutral_komodokin", "Uncle Grishant of the Back Room": "neutral_komodokin",
    # 15 Storm Spire
    "Thunder Hawk": "neutral_monsterdragonhawk", "Static Elemental": "neutral_ion", "Spire Acolyte": "f3_zephyr",
    "Tempest Knight": "f1_elyxstormblade", "Storm-Caller Ivo Rask": "neutral_thescientist", "Ivo Rask": "neutral_thescientist",
    "Lightning-Caught Delver": "f3_windshriek", "Pell Kitewright": "f3_windshriek",
    # 16 Becalmed Armada
    "Fog-Gull": "neutral_silverbeak", "Thirsting Deckhand": "neutral_mercpirate", "Wakened Figurehead": "neutral_moonlitsorcerer",
    "Fog Quartermaster": "neutral_captainhankheart", "The Becalmed Admiral": "boss_kane", "Admiral Oswin Greywake": "boss_kane",
    "Mutineer Captain": "neutral_mercdaggerkiri", "Red Jory Kestrel": "neutral_mercdaggerkiri",
    # 17 Abyssal Reef
    "Lantern Angler": "neutral_dagonafish", "Reef Stalker": "f4_remora", "Brine Siren": "f4_siren", "Tide Warden": "f6_waterelemental",
    "The Undertow": "f5_unstableleviathan", "Lighthouse Crab": "neutral_giantcrab", "Old Beacon-Back": "neutral_giantcrab",
    # 18 Dreaming Menagerie
    "Grinning Marionette": "neutral_prismaticillusionist", "Laughing Hound": "neutral_pennyarcade02", "Stilt Walker": "neutral_unseven",
    "The Ringmaster's Shadow": "neutral_sinistersilhouette", "The Ringmaster Who Isn't": "neutral_pandora",
    "Star-Act Beast": "neutral_pennyarcade03", "Grand Pounce": "neutral_pennyarcade03",
    # 19 Molten Throne
    "Magma Hound": "neutral_beastsaberspinetiger", "Salamander Priest": "f3_pyromancer", "Obsidian Knight": "neutral_blisteringscorn",
    "Lava Titan Shard": "neutral_moltengolem", "King Basalt": "boss_solfist",
    "Basalt Ferryman": "neutral_feralu", "Ossk the Silent Toll": "neutral_feralu",
    # 20 Wandering Hermitage
    "Scute Tick": "f5_minibeast", "Hushed Brother": "f2_seenoevil", "Bonedrop Vulture": "neutral_wartalon",
    "The Abbot Unspeaking": "f2_ogremonk02", "The Waking Peak": "neutral_boulderbreach",
    "Avalanche Ram": "f6_arcticrhyno", "Old Thunderhoof": "f6_arcticrhyno",
    # 21 Starfall Observatory
    "Astral Moth": "neutral_dreamgazer", "Void Lens": "neutral_monsteroculus", "Constellation Knight": "neutral_astralcrusader",
    "Astronomer Remnant": "neutral_owlshadescholar", "The Falling Star": "boss_skyfalltyrant",
    "Runaway Planet": "neutral_grablackhole", "Old Perihelion": "neutral_grablackhole",
    # 22 Clockless Labyrinth
    "Echo Duplicate": "neutral_shadow3", "Hourglass Golem": "f3_endlessobelysk", "Rewind Wraith": "f4_engulfingshadow",
    "The Minute Hand": "neutral_swordofakrane", "The Unwound": "boss_paragon",
    "Watchwork Wolf": "neutral_ghostlynx", "Stopped Jack": "neutral_ghostlynx",
    # 23 Lattice Heart
    "Unmade Thing": "neutral_chaoselemental", "Lattice Sentinel": "f1_ironcliffemonument", "Gate Echo": "f4_daemongate",
    "Wright-Construct": "neutral_silvermech", "The First Keystone": "neutral_thegreatprotector",
    "Loom Spinner": "f4_arachne", "The Old Shuttle": "f4_arachne",
    # 24 Necropolis of the Tall Kings
    "Natron Beetle": "f3_starfirescarab", "Salt Embalmer": "f3_anubis", "Noon Shadow": "f4_shadowdancer",
    "The Grand Embalmer": "f3_keeperofages", "The Tallest King": "f3_grandmasternoshrak",
    "Walking Canopic": "f3_obelyskgoldenflame", "The Heartjar": "f3_obelyskgoldenflame",
    # 25 Shattered Skyway
    "Tatterkite": "f2_paperdropper", "Cloud Reaver": "neutral_skywing", "Gale Serpent": "neutral_luxignis",
    "The Tollkeeper": "neutral_highhand", "The Cloud Shepherd": "f6_voiceofthewind",
    "Kitebone Corsair": "f2_sparrowhawk", "Hangnet Vask": "f2_sparrowhawk",
    # 26 Bonepetal Garden
    "Knucklevine Crawler": "f4_crawler", "Deadhand Gardener": "f4_husk", "Spinestalk Lily": "neutral_monsterredsynja",
    "The Topiarist": "neutral_capriciouswarrior", "The Ossuary Rose": "neutral_golemdragonbone",
    "Bellgrave Sexton": "neutral_bonereaper", "Goodman Spade": "neutral_bonereaper",
    # 27 Sunken Colossus
    "Rivet Leech": "neutral_mechaz0rhelm", "Bilge Tender": "neutral_geargrinder", "Bulkhead Brute": "neutral_ironclad",
    "The Drowned Foreman": "f6_draugarlord", "The Undrowned Heart": "boss_protector",
    "Anchorlink Eel": "neutral_khymera", "Linkgulper": "neutral_khymera",
    # 28 Godstone Quarry
    "Spallmite": "f5_earthwalker", "Blockhauler": "neutral_boulderhurler", "Ammonite Roller": "f5_grimrock",
    "The Plumbline Overseer": "f3_zodiac02", "The Half-Hewn God": "boss_gol",
    "Petrified Herald": "neutral_diamondgolem", "The Unfinished Herald": "neutral_diamondgolem",
    # 29 Dawnspire Sanctum
    "Gilt Seraphling": "f1_support", "Kindled Chorister": "f1_scintilla", "Sunwing Paladin": "f1_kingsguard",
    "The Gilded Hierophant": "f1_solpontiff", "The Unsetting Sun": "f1_solarius",
    "Quenchborn Recreant": "f1_general_skinroguelegacy", "Sir Umber": "f1_general_skinroguelegacy",
    # 30 Wyrmgrave Peaks
    "Scree Drakeling": "f5_silitharyoung", "Ribnest Wyvern": "f6_whitewyvern", "Marrowfrost Wurm": "f6_snowwyvern",
    "Stormcrest Matriarch": "f5_dreadnaught", "Ossarch the Eldest": "f5_drogon",
    "Thawwake War-Drake": "f5_kolossus", "The Saddled Dead": "f5_kolossus",
    # 31 Mirror Court
    "Shard Courtier": "f6_icedryad", "Quicksilver Hound": "f6_bloodsurge", "Mirrorborn Double": "neutral_mirrormancer",
    "The Glass Chamberlain": "f6_perfectreflection", "The Reflected Queen": "boss_crystal",
    "Reflected Dancing-Master": "f6_frostiva", "Maestro Volte": "f6_frostiva",
    # 32 Oathhold Minster
    "Pewter Squire": "f1_silverguardsquire", "Empty Hauberk": "neutral_golemsteel", "Buttress Drake": "f1_sunbreakguardian",
    "Gonfalon Knight": "f1_windbladecommander", "The Captain of Empty Saddles": "f1_radiantdragoon",
    "Ashmanger War-Drake": "f1_auroralioness", "Foundling": "f1_auroralioness",
    # 33 Hungering Maw
    "Gutworm": "f4_horrorburster", "Bile Strider": "f4_pitstrider", "Clotwarden": "f4_juggernaut",
    "Tapeworm Regent": "f4_furosa", "The Ever-Hungry": "f4_horror",
    "Swallowed Bellwarden": "f4_daemondeep", "Old Clapper": "f4_daemondeep",
    # 34 Drowned Moon
    "Moon-Moth": "neutral_eclipse", "Tide-Hound": "f6_snowchasermk2", "Regolith Hermit": "f5_kujata",
    "Ebb Shepherd": "f4_moonrider", "The Waning Queen": "f4_mistressofcommands",
    "Penumbra Moth": "neutral_wingsofparadise", "The Lampsnuffer": "neutral_wingsofparadise",
    # 35 Wrights' Vivarium
    "Vat-Spawn": "neutral_pandoraminioncelerity", "Grafthound": "neutral_pandoraminionrush", "Glassback Brute": "neutral_golemice",
    "Vivarium Curator": "neutral_artificer", "Specimen Prime": "boss_grym",
    "Cullpit Amalgam": "f4_demonofeternity", "The Discard Chorus": "f4_demonofeternity",
    # 36 Inkwrack Sea
    "Errant Glyph": "neutral_sol", "Quillback Eel": "f6_circulus", "Sketchbeast": "neutral_rok",
    "Redacting Scribe": "neutral_spiritscribe", "The Erasing Hand": "boss_spelleater",
    "Outline Kraken": "neutral_hydrax", "Old Unfinished": "neutral_hydrax",
    # 37 The Worldforge
    "Spark Tender": "neutral_spellspark", "Slagwalker": "f5_lavalasher", "Quench Serpent": "f2_firewyrm",
    "Anvil Striker": "neutral_mechaz0rsword", "The Worldsmith": "boss_kron",
    "Wright Assayer": "neutral_abjudicator", "The Touchstone Judge": "neutral_abjudicator",
    # 38 The Endless Stair
    "Stair Leech": "neutral_jaxi", "Lost Tenant": "neutral_shadowcaster", "Void Climber": "f4_nightfiend",
    "Void Riser": "f4_daemonvoid", "The Keeper of the Last Step": "boss_wraith",
    "Stairline Fisher": "f4_reaperninemoons", "The Patient Lure": "f4_reaperninemoons",
    # 39 The Unbidden
    "Welcomer": "neutral_syvrel", "Wrightmask Hound": "neutral_jaxtruesight", "Patchwork Guardian": "neutral_metaltooth",
    "Larder Steward": "neutral_mercowlbearmage", "The Unbidden Wright": "boss_dissonance",
    "Name-Reciter": "neutral_loreweaver", "The Registrar of All Names": "neutral_loreweaver",
    # 40 Wrightshome
    "Sweeper Mite": "f1_fiz", "Doorstep Hound": "neutral_keeperofthevale", "Hearthbrick Brute": "neutral_golembloodshard",
    "Cradlekeeper": "f6_auroraguardian", "The Watchvane": "neutral_trinitywing",
    "Starhive Queen": "neutral_sunsetparagon", "Old Honeylight": "neutral_sunsetparagon",
    # The Undergate
    "The Undergate Warden": "boss_shadowlord", "The First Wright": "f4_grandmastervariax", "The Last Delver": "neutral_voidhunter",
}

# Town NPC slug -> unit. Drawn at NPC_HEIGHT px tall, idle "breathing" loop.
NPCS = {
    "bryn_tallow": "neutral_goldenhammer", "orrin_vey": "neutral_timekeeper", "marla_coin": "neutral_mercgambitgirl",
    "tamsin_reed": "neutral_partyelf", "nan_hobble": "f2_sister", "warden_hesk_morrow": "neutral_quartermastergauj",
    "npc": "neutral_tribalcaster",
}
NPC_HEIGHT = 36.0
NPC_FEET = 9  # px below the NPC's position, where its shadow is


# vfx key -> (fx file, first frame, last frame (exclusive) or None, draw scale, fps)
# vfx/hit is drawn at radius / 14, vfx/explosion at about 1.4; the scale here brings the pack's art to the old sizes.
FX = {
    "hit": ("fx_impact2", 0, None, 0.7, 20.0),
    "explosion": ("fx_whiteexplosion", 2, None, 1.5, 24.0),   # skips the white flash and the dark frame
}


def to_grey(img):
    """Luminance, stretched so the brightest pixel is white, for sprites the game multiplies by a colour."""
    import numpy as np
    a = np.asarray(img.convert("RGBA")).astype(float)
    lum = a[..., 0] * 0.3 + a[..., 1] * 0.59 + a[..., 2] * 0.11
    vis = a[..., 3] > 0
    peak = lum[vis].max() if vis.any() else 255.0
    lum = np.clip(lum * 255.0 / max(1.0, peak), 0, 255)
    out = np.stack([lum, lum, lum, a[..., 3]], -1).astype("uint8")
    return Image.fromarray(out, "RGBA")


def build_fx(key, spec):
    name, lo, hi, scale, fps = spec
    a = D.load_frames("fx", name)
    frames = next(iter(a.values()))["frames"][lo:hi]
    box = alpha_box(frames, 0)
    frames = [to_grey(clean_alpha(f.crop(box))) for f in frames]
    strip(frames).save(os.path.join(GAME, "vfx", key + ".png"), optimize=True)
    fw, fh = frames[0].size
    return {"fw": fw, "fh": fh, "frames": len(frames), "ox": fw // 2, "oy": fh // 2, "fps": fps, "scale": scale,
            "tint": True, "note": "plays once, tinted by element (pack fx %s)" % name}


def slug(s):
    return re.sub(r"_+", "_", re.sub(r"[^a-z0-9]", "_", s.lower())).strip("_")


def alpha_box(frames, thresh=8):
    box = None
    for f in frames:
        b = f.getchannel("A").point(lambda v: 255 if v > thresh else 0).getbbox()
        if b:
            box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
    return box


def clean_alpha(img):
    """Hard-edge the alpha so nearest-neighbour scaling stays crisp."""
    r, g, b, a = img.split()
    a = a.point(lambda v: 255 if v >= 96 else 0)
    return Image.merge("RGBA", (r, g, b, a))


def strip(frames):
    w, h = frames[0].size
    s = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        s.paste(f, (i * w, 0))
    return s


def hue_shift(img, deg):
    import numpy as np
    rgb = img.convert("RGB").convert("HSV")
    h, sat, v = (np.asarray(c, dtype=np.int16) for c in rgb.split())
    mask = sat > 40
    h = np.where(mask, (h + int(round(deg * 256 / 360))) % 256, h).astype(np.uint8)
    out = Image.merge("HSV", [Image.fromarray(h), Image.fromarray(sat.astype(np.uint8)), Image.fromarray(v.astype(np.uint8))]).convert("RGB")
    out.putalpha(img.getchannel("A"))
    return out


def folder(spec):
    """'f6_treant@-95' -> ('f6_treant', -95, 'f6_treant_h265')"""
    unit, _, deg = spec.partition("@")
    if not deg:
        return unit, 0, unit
    d = int(deg)
    return unit, d, "%s_h%d" % (unit, d % 360)


def pick_anims(a):
    idle = a.get("idle") or a.get("breathing") or next(iter(a.values()))
    out = {
        "idle": idle,
        "run": a.get("run") or idle,
        "attack": a.get("attack") or a.get("cast") or idle,
        "hit": a.get("hit") or idle,
        "death": a.get("death"),
    }
    return {k: v for k, v in out.items() if v}


def fps_for(name, n, speed):
    if name == "idle":
        return speed
    if name == "run":
        return 12.0
    if name == "attack":   # fit the swing into about 0.7 s, the length of a wind-up
        return round(min(30.0, max(10.0, n / 0.7)), 1)
    if name == "death":
        return round(min(24.0, max(10.0, n / 0.9)), 1)
    return 12.0


def build_unit(spec):
    unit, deg, name_out = folder(spec)
    a = pick_anims(D.load_frames("units", unit))
    if deg:
        for v in a.values():
            v["frames"] = [hue_shift(f, deg) for f in v["frames"]]
    allf = [f for v in a.values() for f in v["frames"]]
    box = alpha_box(allf)
    pad = 1
    box = (max(0, box[0] - pad), max(0, box[1] - pad), min(allf[0].width, box[2] + pad), min(allf[0].height, box[3] + pad))
    ib = alpha_box(a["idle"]["frames"], 48)
    body_h = ib[3] - ib[1]
    body_w = ib[2] - ib[0]
    eff = max(body_h, body_w * 0.8)
    scale = round(TARGET / eff, 3)
    feet = ib[3] - box[1]
    cx = (ib[0] + ib[2]) / 2.0 - box[0]
    # entity position is the middle of its collision circle. Feet sit about 11 px below it at radius 16
    # (enemy.gd keeps them on the creature's shadow for other radii).
    oy = round(feet - 11.2 / scale)
    os.makedirs(os.path.join(OUT, name_out), exist_ok=True)
    meta = {}
    for name, v in a.items():
        frames = [clean_alpha(f.crop(box)) for f in v["frames"]]
        strip(frames).save(os.path.join(OUT, name_out, name + ".png"), optimize=True)
        fw, fh = frames[0].size
        meta["enemies/units/%s/%s" % (name_out, name)] = {
            "fw": fw, "fh": fh, "frames": len(frames), "ox": round(cx), "oy": oy,
            "fps": fps_for(name, len(frames), v["speed"]), "scale": scale, "tint": False,
            "loop": name in ("idle", "run"), "note": "unit %s, %s" % (unit, name),
        }
    return meta


def build_npc(slug_, unit):
    a = D.load_frames("units", unit)
    an = a.get("breathing") or a.get("idle")
    box = alpha_box(an["frames"])
    box = (box[0] - 1, box[1] - 1, box[2] + 1, box[3] + 1)
    frames = [clean_alpha(f.crop(box)) for f in an["frames"]]
    ib = alpha_box(an["frames"], 48)
    scale = round(NPC_HEIGHT / (ib[3] - ib[1]), 3)
    strip(frames).save(os.path.join(GAME, "npcs", slug_ + ".png"), optimize=True)
    fw, fh = frames[0].size
    return {"fw": fw, "fh": fh, "frames": len(frames), "ox": round((ib[0] + ib[2]) / 2 - box[0]), "oy": ib[3] - box[1] - round(NPC_FEET / scale),
            "fps": an["speed"], "scale": scale, "tint": False, "note": "town NPC idle (unit %s)" % unit}


def main():
    os.makedirs(OUT, exist_ok=True)
    units = sorted(set(CREATURES.values()))
    known = set(D.names("units"))
    missing = [folder(u)[0] for u in units + list(NPCS.values()) if folder(u)[0] not in known]
    if missing:
        sys.exit("unknown units: %s" % missing)
    meta = {}
    for i, u in enumerate(units):
        meta.update(build_unit(u))
        print("[%d/%d] %s" % (i + 1, len(units), u))
    keep = {folder(u)[2] for u in units}
    for d in os.listdir(OUT):
        if os.path.isdir(os.path.join(OUT, d)) and d not in keep:
            import shutil
            shutil.rmtree(os.path.join(OUT, d))
            print("removed unused", d)
    with open(os.path.join(OUT, "units.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, indent="\t", sort_keys=True)
    with open(os.path.join(OUT, "creature_map.json"), "w", encoding="utf-8") as f:
        json.dump({slug(k): folder(v)[2] for k, v in sorted(CREATURES.items())}, f, indent="\t", sort_keys=True)
    mpath = os.path.join(GAME, "sprites.json")
    man = json.load(open(mpath, encoding="utf-8"))
    for s, u in NPCS.items():
        man["npcs/" + s] = build_npc(s, u)
    for k, spec in FX.items():
        man["vfx/" + k] = build_fx(k, spec)
    with open(mpath, "w", encoding="utf-8") as f:
        json.dump(man, f, indent="\t", sort_keys=True)
    print("units: %d, creature names: %d, npcs: %d, fx: %d" % (len(units), len(CREATURES), len(NPCS), len(FX)))


if __name__ == "__main__":
    main()
