#!/usr/bin/env python3
"""Builds the bundled content of FactumKit/Sources/FactumContent from brief/data and Content/source.

Writes
  FactumContent/Resources/{comparisons,feats,content-version,photos,local-lines,recap-copy,line-languages}.json
  Localization/en/{comparisons,feats}.json        English source strings (US English)
  Content/lines/en/comparisons.json               template for translators
  Content/lines/{en-GB,en-CA,en-AU}/              English variants
  Content/lines/<lang>/local-lines.json           lines already written in the brief
  Content/{needs-legal-review.json,CONTENT-GAPS.md,PHOTO-LIST.md}
  Shared/Photos/                                  the photos that ship

Usage: python3 scripts/build_content.py
The outputs are committed. Run it again after changing anything it reads.
"""

from __future__ import annotations

import csv
import json
import re
import shutil
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_strings  # noqa: E402
import content_lines  # noqa: E402
from content_lines import COUNTED, FORMS, ROOT  # noqa: E402

CONTENT_VERSION = 1
SOURCE = ROOT / "Content" / "source"
RESOURCES = ROOT / "FactumKit" / "Sources" / "FactumContent" / "Resources"
EN = ROOT / "Localization" / "en"
PHOTOS_IN = ROOT / "brief" / "photos"
PHOTOS_OUT = ROOT / "Shared" / "Photos"
GEOMETRY = ROOT / "FactumKit" / "Sources" / "FactumDesign" / "Resources"

# Checked-fact rows held back because using them means naming a living athlete.
NEEDS_LEGAL_REVIEW = [*range(61, 72), 75, 76, 85, 88, 89, 90, 92, 95, 97, 98, 100, 101, 102, 103, 106, 107,
                      *range(110, 118), 330, 333, 356, 366, 370, 385]
# Kept out of the feats on purpose: a march for rights should not be a trophy on a share card.
HELD_FOR_TONE = {40: "Salt March", 41: "Montgomery bus boycott", 42: "Selma to Montgomery", 347: "Salt March"}

# Which comparisons and feats each photo stands for; an id that is both is listed once. A photo
# column in feats.txt and the overlays in photos.json win over this table. A specific landmark gets
# its own photo or a plainly generic one, never a different recognisable landmark.
PHOTO_ITEMS = {
    "giraffe": "giraffe_height giraffe_neck_length",
    "elephant": "zoo_elephant_day zoo_elephant_week",
    "whale": "blue_whale_swim blue_whale_length",
    "penguins": "emperor_penguin_trek penguin_dive_climb jp_penguin_walk penguin_forage",
    "polar-bear": "polar_bear_day",
    "cheetah": "cheetah_day",
    "kangaroo": "red_kangaroo_leap",
    "sloth": "sloth_day",
    "cat": "cat_day",
    "honeybee": "honeybee_heather_trip",
    "butterfly": "monarch_butterfly_day",
    "geese": "highest_bird_flight bar_headed_goose",
    "wildebeest": "wildebeest_day",
    "tortoise": "tortoise_migration tortoise_ten_minutes",
    "wombat": "wombat_night",
    "lynx": "iberian_lynx_day",
    "reindeer": "poronkusema",
    "sheep": "big_merino_height",
    "horse": "avesta_dala_horse grand_national revere_ride",
    "moon": (
        "moonwalk_apollo11 moon_golf_shot apollo11_whole_walk apollo12_moonwalks apollo14_moonwalks "
        "apollo15_rover apollo16_rover apollo17_rover phobos_length"
    ),
    "red-desert": (
        "curiosity_total curiosity_climb spirit_rover_total spirit_rover perseverance_total "
        "opportunity_total ingenuity_total olympus_mons_height"
    ),
    "starry-sky": "neutron_star_width earth_orbit_one_second earth_spin_one_second noctilucent_clouds",
    "lightning": "light_microsecond sound_one_second",
    "cirrus": "cirrus_clouds tropopause_equator",
    "parachute": "highest_parachute_jump",
    "balloon": "weather_balloon_peak",
    "plane-wing": "a380_height papa_westray_flight jumbo_jet_length",
    "eiffel-tower": (
        "eiffel_tower_height eiffel_top_floor eiffel_base_lap eiffel_first_floor eiffel_second_floor"
    ),
    "arc-de-triomphe": "arc_de_triomphe_height champs_elysees_length",
    "pisa": "pisa_height",
    "burj-khalifa": "burj_khalifa burj_khalifa_height",
    "taipei-101": "taipei_101 taipei_101_height",
    "brooklyn-bridge": "brooklyn_bridge_length",
    "tower-bridge": "tower_bridge_length",
    "sydney-bridge": "sydney_harbour_bridge_length sydney_bridge_summit",
    "pyramid": "great_pyramid_height great_pyramid_lap",
    "sphinx": "sphinx_length",
    "brandenburg-gate": "brandenburg_gate brandenburg_gate_height",
    "statue-of-liberty": "statue_of_liberty",
    "mount-fuji": "fuji_yoshida jp_kawaguchiko_ride basho_journey",
    "everest": "hillary_last_day everest_height_as_distance",
    "grand-canyon": "grand_canyon_climb",
    "niagara": "niagara_horseshoe horseshoe_falls",
    "torii-gates": "fushimi_inari_loop mount_inari",
    "waterfall": "angel_falls montmorency_falls montmorency_falls_height",
    "mountain-peak": (
        "grossglockner halti yushan lycabettus victoria_peak vaalserberg vaalserberg_height "
        "acrocorinth_rock himmelbjerget himmelbjerget_height floyen floyen_climb mount_tai_bends "
        "palamidi_hill table_mountain two_oceans sugarloaf sugarloaf_height"
    ),
    "mountain-trail": (
        "croagh_patrick_trail croagh_patrick_climb llanberis_path adams_peak_path kailash_kora "
        "cave_of_hira shackleton_crossing porters_to_namche seongsan_ilchulbong_height "
        "white_sands_trackway samaria_gorge jp_tenpozan"
    ),
    "fjord": "preikestolen preikestolen_height loch_ness_length jp_dobuchi_strait",
    "redwoods": "hyperion hyperion_tree",
    "castle-wall": (
        "york_city_walls acrocorinth_walls dubrovnik_walls lucca_walls_lap xian_city_wall "
        "seoul_city_wall seoul_city_wall_lap seoul_naksan_section great_zimbabwe_wall "
        "berlin_wall_trail"
    ),
    "temple-columns": "olympia_stadion athens_sparta euchidas_run acropolis_rock",
    "old-alley": "via_dolorosa royal_mile_length",
    "church-silhouette": (
        "cologne_cathedral ulm_minster stephansdom_tower giotto_campanile bruges_belfry "
        "st_peters_dome"
    ),
    "desert-dunes": "sai_seven_laps hajj_walk taharqa_race dune_du_pilat_height",
    "manhattan": "manhattan_lap empire_run_up",
    "boulevard": (
        "unter_den_linden unter_den_linden_length la_rambla_length reforma reforma_length "
        "avenida_paulista avenida_paulista_length sapucai_parade_length stroget_length jp_route_174 "
        "lombard_street_crooked_block thessaloniki_waterfront versailles_march jp_shibuya_scramble"
    ),
    "arcade": "jp_tenjinbashisuji montreal_reso montreal_reso_length hall_of_mirrors_length",
    "spiral-stairs": (
        "rundetaarn rundetaarn_spiral_ramp angel_independencia_height jp_keiyo_transfer "
        "monument_london qutub_minar galata_tower koutoubia_minaret nelsons_column charminar"
    ),
    "stone-steps": "selaron_steps_length niesen_stairs jp_stair_road_339 lions_mound borobudur_path",
    "footbridge": "arouca_516 arouca_516_bridge jp_horai_bridge",
    "long-bridge": (
        "afsluitdijk afsluitdijk_length vasco_da_gama_bridge erasmus_bridge erasmus_bridge_length "
        "nescio_bridge vizcaya_bridge_length atlantic_ocean_road charles_bridge charles_bridge_length "
        "dom_luis_bridge dom_luis_bridge_length oresund_bridge oresund_bridge_length"
    ),
    "pier": "busselton_jetty busselton_jetty_length southend_pier_length little_mermaid_stack",
    "beach": "copacabana copacabana_length rimini_beach_length transpraia_beach_train aztec_fish_relay",
    "lighthouse": "cape_hatteras tower_of_hercules",
    "windmill": "de_noord_windmill",
    "ferris-wheel": "riesenrad wiener_riesenrad_height",
    "fountain": "jet_deau jet_deau_geneva banpo_rainbow_fountain",
    "canal": "corinth_canal panama_lift falkirk_wheel_lift roe_river",
    "venice-gondola": "grand_canal_length venetian_gondola_length",
    "open-water": (
        "channel_swim channel_width hellespont_swim bosphorus_narrowest dardanelles_narrowest "
        "alcatraz_swim christiansborg_swim santa_clara_island_swim jp_kinko_bay_swim "
        "full_triathlon_swim pier_to_pub_swim sun_moon_lake sun_moon_lake_swim vansbrosimningen"
    ),
    "pool": "pool_length",
    "dead-sea": "dead_sea_climb zuidplaspolder_to_sea_level",
    "running-track": (
        "running_track_lap wheel_track_lap milkha_400 bannister_mile tewanima_10000 backyard_loop "
        "helsinki_tower helsinki_stadium_tower"
    ),
    "football-pitch": (
        "football_pitch_lap wheel_pitch_lap midfielder_match midfielder_benchmark referee_match "
        "rugby_womens_match"
    ),
    "tennis-court": "tennis_match",
    "wheelchair-court": "wheel_basketball_court wheel_basketball_game wheelchair_rugby_match",
    "wheelchair-race": "wheel_marathon",
    "cyclist": "ecopista_do_dao_ride jp_shimanami_ride penny_farthing_hour",
    "mountain-road": "alpe_dhuez_ride alpe_dhuez_climb stelvio_ride ventoux_ride",
    "ski": "vasaloppet vasaloppet_first_soup birkebeiner_race vikersund_hill_record",
    "ice-skates": "rideau_skateway rideau_canal_skateway ice_resurfacer_trip",
    "race-circuit": "montreal_circuit_lap monaco_lap nordschleife_lap",
    "surf-wave": "nazare_record_wave",
    "rowing": "boat_race",
    "baseball": "jp_koshien_centre home_run baseball_bat_length",
    "sumo": "jp_sumo_ring",
    "metro": (
        "seoul_line_2_loop charlevoix_metro_depth jp_roppongi_depth jp_doai_station jp_nippori_gap "
        "jp_shibayama_railway wuppertal_schwebebahn jp_kanmon_tunnel angel_escalator "
        "mid_levels_escalator mid_levels_escalator_climb jp_puchicalator"
    ),
    "fast-train": "jp_shinkansen_second gotthard_tunnel miniatur_wunderland_track",
    "cable-car": (
        "maokong_gondola namsan_cable_car cablebus_line2_length montmartre_funicular_climb "
        "duquesne_incline_climb santa_justa santa_justa_height elevador_lacerda "
        "elevador_lacerda_height"
    ),
    "tram": "hong_kong_tram hong_kong_tram_line",
    "red-bus": "routemaster_line",
    "ferry-ship": "titanic_height",
    "biplane": "wright_first_flight wright_fourth_flight",
    "vintage-car": "london_brighton",
    "pizza": "naples_longest_pizza neapolitan_pizzas",
    "baguette": "baguette_stack longest_baguette mexico_giant_torta",
    "bananas": "shortest_legal_bananas",
    "noodles": "jp_nagashi_somen jp_cup_noodles spaghetti_end_to_end",
    "night-market": "raohe_night_market",
    "gimbap": "goheung_gimbap",
    "disc": "cd_spiral_track",
    "cells": "dna_in_one_cell",
    "toilet-roll": "jp_toilet_roll",
    "phone": "phone_throw_record",
    "hospital": "nurse_shift nurse_shift_us",
    "office": "office_day",
    "refuse-truck": "refuse_collector_day",
    "restaurant": "server_shift",
    "country-road": (
        "camino_last_100 darwin_sandwalk dickens_day dickens_gads_hill ino_survey kaihogyo_day "
        "norwegian_mil salt_march_day1 selma_montgomery vegetius_march wife_carrying "
        "wife_carrying_track central_park_loop tokaido_courier imperial_palace_lap"
    ),
    "cricket": "big_bash_bowler",
    "drill-rig": "deepest_borehole",
    "aqueduct": "segovia_aqueduct_height",
    "observation-tower": (
        "tokyo_skytree skytree_height n_seoul_tower n_seoul_tower_height berlin_tv_tower "
        "berlin_tv_tower_height cn_tower_deck atomium_height torre_latino torre_latino_height "
        "turning_torso turning_torso_height lotte_world_tower lotte_world_tower_height"
    ),
    "mailbox": "mail_round mail_carrier_day",
    "cloud-gate": "cloud_gate_height",
    "hollywood-sign": "hollywood_sign_height",
    "alt-orange-runner": (
        "marathon bikila_rome cliff_young_race half_marathon marathon_legend hakone_ekiden "
        "hakone_outbound"
    ),
    "alt-sun-runner": (
        "comrades_up heartbreak_hill kyriakides_boston sao_silvestre sao_silvestre_race hakone_leg5"
    ),
    "snail": "garden_snail_day snail_race_course racing_snail_hour",
    "space-earth": "iss_altitude iss_one_second",
    "deep-diver": "sunlight_zone_depth great_blue_hole",
    "yamanote-train": "jp_yamanote_loop",
    "basketball-court": "nba_court_length",
    "bowling-lane": "bowling_lane_length",
    "ostrich": "ostrich_stride",
}

# Same distance as "a marathon", which a week of exactly that distance should be called.
NAMED_MARATHONS = {"bikila_rome", "kyriakides_boston"}

LOCAL_LINE_FOLDERS = {"fr-FR": "fr", "es-ES": "es", "it-IT": "it", "zh-Hant-TW": "zh-Hant"}

HEADLINES = {
    "len": "You covered the length of {name}.",
    "lap": "You covered a lap of {name}.",
    "h": "You climbed the height of {name}.",
    "c": "You covered {name}.",
    "sw": "You swam {name}.",
    "r": "You rode {name}.",
}

KINDS = {
    "places": "Places", "history": "History", "myth": "Myths", "race": "Races", "sport": "Sport",
    "creatures": "Animals", "space": "Space", "job": "Jobs", "nature": "Nature",
}

STORE_REGIONS = {
    "US": "United States", "GB": "United Kingdom", "CA": "Canada", "AU": "Australia", "IN": "India",
    "ZA": "South Africa", "NO": "Norway", "DK": "Denmark", "FI": "Finland", "BE": "Belgium", "JP": "Japan",
    "KR": "South Korea", "DE": "Germany", "AT": "Austria", "CH": "Switzerland", "FR": "France", "IT": "Italy",
    "ES": "Spain", "MX": "Mexico", "BR": "Brazil", "PT": "Portugal", "NL": "Netherlands", "SE": "Sweden",
    "TW": "Taiwan", "HK": "Hong Kong", "DZ": "Algeria", "BH": "Bahrain", "EG": "Egypt", "IQ": "Iraq",
    "SA": "Saudi Arabia", "AE": "United Arab Emirates", "CN": "China mainland", "SG": "Singapore",
    "BA": "Bosnia and Herzegovina", "HR": "Croatia", "ME": "Montenegro", "RS": "Serbia", "CZ": "Czechia",
    "CY": "Cyprus", "GR": "Greece", "IL": "Israel", "HU": "Hungary", "ID": "Indonesia", "MY": "Malaysia",
    "PL": "Poland", "RO": "Romania", "RU": "Russia", "UA": "Ukraine", "SK": "Slovakia", "TH": "Thailand",
    "TR": "Türkiye", "VN": "Vietnam", "SI": "Slovenia", "PK": "Pakistan",
}


def read_csv(path: Path) -> list[dict[str, str]]:
    with path.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def read_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def write_json(path: Path, value, *, compact: bool = False) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    if compact and isinstance(value, list):
        # One row per line, so that changes are readable in a diff.
        body = ",\n".join(json.dumps(item, ensure_ascii=False, separators=(",", ":")) for item in value)
        path.write_text(f"[\n{body}\n]\n", encoding="utf-8")
    else:
        path.write_text(json.dumps(value, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")


def read_lines(path: Path) -> list[list[str]]:
    return [
        line.split("|") for line in path.read_text(encoding="utf-8").splitlines()
        if line.strip() and not line.startswith("#")
    ]


def number(value: float) -> str:
    text = f"{value:,.2f}".rstrip("0").rstrip(".")
    return text


def measure(unit: str, amount: str, imperial: bool) -> str:
    value = float(amount)
    if not imperial:
        return f"{number(value)} {'m' if unit == 'm' else 'km'}"
    if unit == "m":
        feet = value * 3.280839895
        rounded = round(feet, -1) if feet >= 2000 else round(feet)
        return f"{rounded:,.0f} feet"
    miles = value * 0.6213711922
    text = number(round(miles, 1) if miles < 30 else round(miles))
    return "1 mile" if text == "1" else f"{text} miles"


def render(template: str, imperial: bool) -> str:
    return re.sub(r"\{(m|km):([0-9.]+)\}", lambda m: measure(m[1], m[2], imperial), template)


def first_person(line: str) -> str:
    """The share card version of a line. Every "you" in the source lines is the subject or "your"."""
    for pattern, replacement in (
        (r"\bYou're\b", "I'm"), (r"\byou're\b", "I'm"), (r"\bYou've\b", "I've"), (r"\byou've\b", "I've"),
        (r"\bYou'd\b", "I'd"), (r"\byou'd\b", "I'd"), (r"\bof yours\b", "of mine"),
        (r"\bYour\b", "My"), (r"\byour\b", "my"), (r"\bYou\b", "I"), (r"\byou\b", "I"),
    ):
        line = re.sub(pattern, replacement, line)
    return line


def replace_all(text: str, pairs: list[list[str]]) -> str:
    for old, new in pairs:
        text = text.replace(old, new)
    return text


# MARK: comparisons


def comparisons(rows, overrides, detail_templates, photo_of):
    """(bundled rows, {id: {field: text}} in US English, British and Canadian versions)."""
    bundled, us, british, canadian = [], {}, {}, {}
    for order, row in enumerate(rows):
        row_id = row["id"]
        template = detail_templates.pop(row_id, None)
        if row["detail"] and template:
            sys.exit(f"details.txt: {row_id} already has a detail in the CSV")
        metric_detail = row["detail"] or render(template or "", False)
        if not metric_detail:
            sys.exit(f"details.txt: {row_id} needs a detail line")
        us_detail = overrides["details"].get(row_id) or (
            replace_all(row["detail"], overrides["lines"]) if row["detail"] else render(template, True))
        source_lines = {form: row[f"line_{form}"] for form in FORMS if row[f"line_{form}"]}
        item = {
            "id": row_id, "place": row["place"], "subject": row["subject"], "deck": row["deck"],
            "core": row["core"] == "yes", "metric": row["metric"],
            "value": round(float(row["value_m"]) * 1000), "minimum": round(float(row["min_m"]) * 1000),
            "maximum": round(float(row["max_m"]) * 1000), "truth": row["truth"], "use": row["use"],
            "lines": source_lines, "detail": metric_detail, "window": row["window"],
            "regions": row["region"].split(), "vivid": int(row["vivid"]), "shareOK": row["share_ok"] == "yes",
            "wheelchairOK": row["wheelchair_ok"] == "yes", "kind": row["kind"], "source": row["source"],
            "note": row["note"], "fileOrder": order,
        }
        if row["as_of"]:
            item["asOf"] = row["as_of"]
        if row_id in photo_of:
            item["photoID"] = photo_of[row_id]
        bundled.append(item)
        us[row_id] = {**{f: replace_all(t, overrides["lines"]) for f, t in source_lines.items()}, "detail": us_detail}
        british[row_id] = {**source_lines, "detail": metric_detail}
        canadian[row_id] = {f: replace_all(t, overrides["canadian"]) for f, t in british[row_id].items()}
    if detail_templates:
        sys.exit(f"details.txt: unknown ids {sorted(detail_templates)}")
    return bundled, us, british, canadian


def voices(text: str) -> dict[str, str]:
    return {"you": text, "me": first_person(text)}


def nested(fields: dict[str, str]) -> dict:
    return {f: (t if f == "detail" else voices(t)) for f, t in fields.items()}


FORM_MEANING = {
    "exact": "reached once", "almost": "almost reached once (90 percent or more)",
    "multiple": "reached several times", "almost_multiple": "almost several times",
    "more": "clearly more than once", "more_multiple": "more than several times", "about": "about the same",
}


def comparison_strings(rows, us) -> dict:
    strings = {}
    for row in rows:
        row_id = row["id"]
        name = f"{row['place']}, {row['subject'].lower()}" if row["place"] else row["subject"]
        for form in FORMS:
            line = us[row_id].get(form)
            if not line:
                continue
            for voice, text in voices(line).items():
                who = "Said to the person ('You')." if voice == "you" else "Share card, first person ('I')."
                entry = {"comment": f"Comparison sentence: {name}; {FORM_MEANING[form]}. {who} One whole sentence."}
                if form in COUNTED:
                    text = text.replace("{n} times", "%2$@").replace("{n}", "%2$@")
                    entry["comment"] += " %2$@ is the count in words or digits; keep it under 100 characters."
                    entry["plural"] = {"arg": 1, "selectorOnly": True, "one": text, "other": text}
                entry["en"] = text
                strings[f"cmp.{row_id}.{form}.{voice}"] = entry
        strings[f"cmp.{row_id}.detail"] = {
            "en": us[row_id]["detail"],
            "comment": f"Small detail line under the comparison: {name}. {row['truth']} fact. Keep it under 130 characters.",
        }
    return strings


def variant_file(us, variant) -> dict:
    out = {}
    for row_id, fields in variant.items():
        changed = {f: t for f, t in fields.items() if t != us[row_id].get(f)}
        if changed:
            out[row_id] = nested(changed)
    return out


def local_lines(us):
    bundled, folders = [], {}
    for row in read_csv(ROOT / "brief" / "data" / "local-lines.csv"):
        row_id, language = row["comparison_id"], row["language"]
        if row_id not in us:
            sys.exit(f"local-lines.csv: unknown comparison {row_id}")
        entry = {"comparisonID": row_id, "language": language}
        for field in ("exact", "almost", "multiple", "detail"):
            if row.get("detail" if field == "detail" else f"line_{field}"):
                entry[field] = row["detail" if field == "detail" else f"line_{field}"]
        bundled.append(entry)
        if language == "zh-Hant-HK":  # Hong Kong wording; the app ships one Traditional Chinese.
            continue
        folder = LOCAL_LINE_FOLDERS.get(language, language)
        target = folders.setdefault(folder, {}).setdefault(row_id, {})
        for field in ("exact", "almost", "multiple", "detail"):
            if field not in entry:
                continue
            text = entry[field]
            # The count phraser adds these itself (see FactumCore/Engine/CountPhrasing.swift).
            if folder == "de":
                text = text.replace("{n}-mal", "{n}mal")
            if folder == "zh-Hant":
                text = re.sub(r" ?\{n\} ?", "{n}", text)
            target[field] = text if field == "detail" else {"you": text}
    return bundled, folders


def recap_copy():
    def camel(name: str) -> str:
        first, *rest = name.split("_")
        return first + "".join(word.capitalize() for word in rest)

    return [{camel(k): v for k, v in row.items()} for row in read_csv(ROOT / "brief" / "data" / "recap-copy.csv")]


# MARK: feats


def windows_for(metric: str, metres: float) -> list[str]:
    """Which recaps and views a feat can be matched in. The gaps keep the brief's test table true:
    16 flights a day is the Colosseum, 1 km a day is the Apollo 11 walk, 108 flights a month is
    the Eiffel Tower."""
    if metric == "climb":
        if metres < 48.5:
            return ["year"]
        if metres < 330:
            return ["day", "week"]
        return ["day", "week", "month", "year"] if metres == 330 else ["week", "month", "year"]
    if metric == "cycle":
        return ["day", "week", "year"]
    if metric == "swim":
        return ["day", "week", "month"] if metres <= 10_000 else ["month", "year"]
    if metres < 500:
        return ["run", "day"]
    if metres < 1006:
        return ["run"]
    if metres <= 15_000:
        return ["day", "run"]
    if metres <= 30_000:
        return ["day", "week", "run"]
    if metres <= 60_000:
        return ["week", "run"]
    if metres <= 250_000:
        return ["week", "month", "run"]
    return ["month", "year"]


def feats(comparison_rows, photos_by_id, photo_of):
    facts = read_csv(ROOT / "brief" / "data" / "checked-facts.csv")
    added = read_json(SOURCE / "sources-added.json")
    by_id = {row["id"]: row for row in comparison_rows}
    metrics = {"d": "distance", "c": "climb", "s": "swim", "r": "cycle"}
    truths = {"R": "Recorded", "D": "Disputed", "L": "Legend"}
    bundled, us, british, seen = [], {}, {}, set()
    for columns in read_lines(SOURCE / "feats.txt"):
        if len(columns) != 11:
            sys.exit(f"feats.txt: {columns[0]} has {len(columns)} columns, not 11")
        feat_id, metric, value, truth, kind, regions, source, name, headline, story, photo = columns
        if feat_id in seen or kind not in KINDS:
            sys.exit(f"feats.txt: duplicate id or unknown kind in {feat_id}")
        seen.add(feat_id)
        metric, truth = metrics[metric], truths[truth]
        if source.startswith("cmp:"):
            row = by_id[source[4:]]
            url, truth = row["source"], row["truth"]
            value = row["value_m"] if value == "=" else value
        elif source.startswith("add:"):
            urls = added[source[4:]]
            if len(set(urls)) < 2:
                sys.exit(f"sources-added.json: {source[4:]} needs two sources")
            url = urls[0]
        else:
            index = int(source)
            row = facts[index]
            if row["check"] not in ("confirmed", "corrected"):
                sys.exit(f"feats.txt: {feat_id} uses row {index}, which is {row['check']}")
            if index in NEEDS_LEGAL_REVIEW or index in HELD_FOR_TONE:
                sys.exit(f"feats.txt: {feat_id} uses held back row {index}")
            if truth == "Recorded" and row["type"] != "documented":
                sys.exit(f"feats.txt: {feat_id} is marked Recorded but row {index} is {row['type']}")
            url = row["source"].split(" ; ")[0].strip()
        if not url.startswith("http"):
            sys.exit(f"feats.txt: {feat_id} has no source URL")
        metres = float(value)
        sentence = HEADLINES.get(headline or ("h" if metric == "climb" else "c"), headline).replace("{name}", name)
        photo = photo or photo_of.get(feat_id, "")
        item = {
            "id": feat_id, "metric": metric, "value": metres, "unit": "metres",
            "windows": ["run"] if feat_id in NAMED_MARATHONS else windows_for(metric, metres), "kind": kind, "truth": truth, "source": url,
            "regions": regions.split(), "focalPoint": photos_by_id[photo]["focalPoint"] if photo else {"x": 0.5, "y": 0.5},
        }
        if photo:
            item["photoID"] = photo
        bundled.append(item)
        us[feat_id] = {"name": name, "headline": sentence, "story": render(story, True)}
        british[feat_id] = {"name": name, "headline": sentence, "story": render(story, False)}
    return bundled, us, british


def feat_strings(us) -> dict:
    strings = {}
    for feat_id, text in us.items():
        about = text["name"]
        strings[f"feat.{feat_id}.name"] = {
            "en": text["name"],
            "comment": "Name of a feat, used inside sentences such as 'Next: %@' and 'You just ran %@.'. "
                       "Add an article only if your sentences need it. Keep it short.",
        }
        strings[f"feat.{feat_id}.headline"] = {
            "en": text["headline"], "comment": f"Headline for the feat '{about}'. One short whole sentence.",
        }
        strings[f"feat.{feat_id}.story"] = {
            "en": text["story"],
            "comment": f"One or two sentences under the headline for '{about}'. Use only these facts.",
        }
    for kind, label in KINDS.items():
        strings[f"feat.kind.{kind}"] = {"en": label, "comment": "Filter chip naming a kind of feat. One or two words."}
    return strings


# MARK: documents


def lines_readme() -> None:
    (content_lines.LINES).mkdir(parents=True, exist_ok=True)
    (content_lines.LINES / "README.md").write_text("""# Comparison lines

One folder per language, `Content/lines/<lang>/`, with any number of `.json` files. `en/comparisons.json`
is the template: copy its shape, translate the values. Do not edit `en`, `en-GB`, `en-CA`, `en-AU` or any
`local-lines.json`; `scripts/build_content.py` writes them.

```json
{
  "colosseum_lap": {
    "exact":    {"you": "...", "me": "..."},
    "multiple": {"you": "... {n} ...", "me": "... {n} ..."},
    "almost_multiple": {"you": {"plural": {"one": "...", "few": "... {n} ...", "many": "...", "other": "..."}}, "me": "..."},
    "detail": "..."
  }
}
```

- `you` is what the person reads about themselves. `me` is the share card, said in the first person.
- Every verdict is its own whole sentence. Never build one from pieces.
- `{n}` is the count, in `multiple`, `almost_multiple` and `more_multiple` only. **In languages other than
  English, `{n}` is only the number.** Write the counter or the word for "times" after it: `{n}mal`,
  `{n}바퀴`, `{n}圈`, `{n} vezes`. The app chooses number words and spacing
  (`FactumCore/Engine/CountPhrasing.swift`): no hyphen before German "mal", no spaces around `{n}` in Chinese.
- A string is enough when the wording is the same for every number. Otherwise give a `plural` object with
  the categories of your language.
- A file read later wins over `local-lines.json`, the lines the brief already provides.
- Lines needed: every comparison with `core` = yes, plus those whose region speaks the language
  (`scripts/content_lines.py`, `REGION_LANGUAGES`). Rows outside that set are optional. A row with no
  translation is never shown in that language.
- A language whose required rows are not all done, or whose other strings are not all done, is left out of
  the build, so people get English.

Then run `python3 scripts/build_strings.py`, which validates everything and updates
`FactumContent/Resources/line-languages.json`.
""", encoding="utf-8")


def content_gaps(feat_items) -> None:
    counts = {code: [item["id"] for item in feat_items if code in item["regions"]] for code in STORE_REGIONS}
    covered = {c: ids for c, ids in counts.items() if len(ids) >= 3}
    gaps = {c: ids for c, ids in counts.items() if len(ids) < 3}
    kinds = {}
    for item in feat_items:
        kinds[item["kind"]] = kinds.get(item["kind"], 0) + 1
    lines = [
        "# Content gaps", "",
        "Written by `scripts/build_content.py`.", "",
        f"{len(feat_items)} feats: " + ", ".join(f"{KINDS[k].lower()} {n}" for k, n in sorted(kinds.items())) + ".", "",
        "## Store regions with fewer than three home feats", "",
        "These people still get every feat; none of them is extra local. Each addition needs two sources.", "",
        "| Region | Home feats |", "|---|---|",
        *[f"| {STORE_REGIONS[c]} | {', '.join(ids) or 'none'} |" for c, ids in gaps.items()], "",
        "## Covered", "",
        "| Region | Home feats |", "|---|---|",
        *[f"| {STORE_REGIONS[c]} | {len(ids)} |" for c, ids in covered.items()], "",
        "## Added research", "",
        "Feats whose source is not a row of `brief/data` have two sources in `source/sources-added.json`.",
        "They were found by web search and have not been checked with the same rigour as `checked-facts.csv`.",
        "A person should open both links before release.", "",
        "## Held back", "",
        "- Living athletes: see `needs-legal-review.json`. Some races are included without any names.",
        "- Salt March, Montgomery and Selma are not feats: civil rights marches should not become trophies.",
        "  Their comparison rows keep `share_ok` = no, so they never reach a share card.",
        "- No Uluru feat or comparison of height: climbing it is closed and must not look like a goal.", "",
        "## Numbers to revisit before release", "",
        "- Rows with an `as_of` date (Mars rovers, Dead Sea) and the Comrades course, which changes each year.",
        "- Apollo 17 rover distance: `checked-facts.csv` says 35.9 km and `comparisons.csv` says 35.7 km.",
        "  The comparison uses 35.7; no feat uses it.", "",
    ]
    (ROOT / "Content" / "CONTENT-GAPS.md").write_text("\n".join(lines), encoding="utf-8")


def photo_list(photos) -> None:
    notes = [f"- `{p['id']}`: {p['releaseNote']}" for p in photos if p.get("releaseNote")]
    lines = [
        "# Photo list", "",
        "Written by `scripts/build_content.py`. Every comparison and feat has a photo; the build fails if",
        "one has none. Real photographs only: no drawings and no generated pictures of real places.", "",
        "Sources are in `brief/photos/SOURCES*.md`.", "",
        "## Before release", "", *notes, "",
    ]
    (ROOT / "Content" / "PHOTO-LIST.md").write_text("\n".join(lines), encoding="utf-8")


def main() -> int:
    overrides = read_json(SOURCE / "us-english.json")
    rows = content_lines.comparison_rows()

    manifest = read_json(SOURCE / "photos.json")
    photos = manifest["photos"]
    by_photo = {photo["id"]: photo for photo in photos}
    photo_of = {}
    for photo in photos:
        for overlay in photo["overlays"]:
            if name := overlay.pop("geometryFrom", None):
                geometry = read_json(GEOMETRY / f"{name}.geometry.json")
                overlay["ring"] = geometry["ring"]
                overlay["occluder"] = geometry["occluder"]
            for item_id in overlay["itemIDs"]:
                photo_of.setdefault(item_id, photo["id"])
    table = {}
    for photo_id, item_ids in PHOTO_ITEMS.items():
        if photo_id not in by_photo:
            sys.exit(f"PHOTO_ITEMS: unknown photo {photo_id}")
        for item_id in item_ids.split():
            if item_id in table:
                sys.exit(f"PHOTO_ITEMS: {item_id} is listed twice")
            table[item_id] = photo_id
    for item_id, photo_id in table.items():
        photo_of.setdefault(item_id, photo_id)

    detail_templates = {columns[0]: "|".join(columns[1:]) for columns in read_lines(SOURCE / "details.txt")}
    bundled, us, british, canadian = comparisons(rows, overrides, detail_templates, photo_of)
    write_json(RESOURCES / "comparisons.json", bundled, compact=True)
    write_json(EN / "comparisons.json", comparison_strings(rows, us))
    write_json(content_lines.LINES / "en" / "comparisons.json", {
        row["id"]: {
            "_context": f"{row['place']}: {row['subject']}. {row['truth']}. "
                        f"Required: {'every language' if row['core'] == 'yes' else 'regions ' + (row['region'] or 'none')}.",
            **nested(us[row["id"]]),
        } for row in rows
    })
    write_json(content_lines.LINES / "en-GB" / "comparisons.json", variant_file(us, british))
    write_json(content_lines.LINES / "en-AU" / "comparisons.json", variant_file(us, british))
    write_json(content_lines.LINES / "en-CA" / "comparisons.json", variant_file(us, canadian))

    local, folders = local_lines(us)
    for folder, data in folders.items():
        write_json(content_lines.LINES / folder / "local-lines.json", data)
    write_json(RESOURCES / "local-lines.json", local, compact=True)
    write_json(RESOURCES / "recap-copy.json", recap_copy(), compact=True)

    feat_items, feat_us, feat_british = feats(rows, by_photo, photo_of)
    write_json(RESOURCES / "feats.json", feat_items, compact=True)
    write_json(EN / "feats.json", feat_strings(feat_us))
    variant = {
        f"feat.{feat_id}.{field}": value
        for feat_id, fields in feat_british.items() for field, value in fields.items()
        if value != feat_us[feat_id][field]
    }
    for language in ("en-GB", "en-AU", "en-CA"):
        write_json(content_lines.LINES / language / "feats.json", variant)

    item_ids = {item["id"] for item in bundled + feat_items}
    if unknown := sorted(set(table) - item_ids):
        sys.exit(f"PHOTO_ITEMS: unknown ids {unknown}")
    if missing := sorted({item["id"] for item in bundled + feat_items if item.get("photoID") not in by_photo}):
        sys.exit(f"no photo for {missing}")

    write_json(RESOURCES / "content-version.json", {"version": CONTENT_VERSION})
    PHOTOS_OUT.mkdir(parents=True, exist_ok=True)
    for photo in photos:
        shutil.copyfile(PHOTOS_IN / photo["file"], PHOTOS_OUT / photo["file"])
    write_json(RESOURCES / "photos.json", {"photos": photos, "roles": manifest["roles"]})

    facts = read_csv(ROOT / "brief" / "data" / "checked-facts.csv")
    write_json(ROOT / "Content" / "needs-legal-review.json", [
        {"row": index, "topic": facts[index]["topic"], "source": facts[index]["source"],
         "reason": "Names or depends on a living athlete. Not shipped."}
        for index in NEEDS_LEGAL_REVIEW
    ])
    lines_readme()
    content_gaps(feat_items)
    photo_list(photos)
    content_lines.write_line_languages(build_strings.LANGUAGES)
    print(f"{len(bundled)} comparisons, {len(feat_items)} feats, {len(local)} local lines, {len(photos)} photos")
    return 0


if __name__ == "__main__":
    sys.exit(main())
