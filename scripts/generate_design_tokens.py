#!/usr/bin/env python3
"""Quick Suite Single-Source Design Token Validator & Platform Code Generator.

Zero-dependency Python 3 standard-library script shared identically across:
- quick-note       -> src/styles/generated-tokens.ts
- quick-extensions -> mac/FrostClick/Views/GeneratedQuickSuiteTokens.swift
- quick-zip        -> QuickZipApp/Views/GeneratedQuickSuiteTokens.swift

Usage:
    python3 scripts/generate_design_tokens.py          # validate & regenerate
    python3 scripts/generate_design_tokens.py --check  # validate & verify up-to-date
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path
from typing import Any


# ---------------------------------------------------------------------------
# Color Math & WCAG 2.1 Contrast Utilities
# ---------------------------------------------------------------------------

def parse_hex(hex_str: str) -> tuple[int, int, int]:
    cleaned = hex_str.strip()
    if not cleaned.startswith("#") or len(cleaned) != 7:
        raise ValueError(f"Expected #RRGGBB hex color, got: {hex_str!r}")
    r = int(cleaned[1:3], 16)
    g = int(cleaned[3:5], 16)
    b = int(cleaned[5:7], 16)
    return (r, g, b)


def hex_to_unit_rgb(hex_str: str) -> tuple[float, float, float]:
    r, g, b = parse_hex(hex_str)
    return (r / 255.0, g / 255.0, b / 255.0)


def hex_to_uint32_literal(hex_str: str) -> str:
    r, g, b = parse_hex(hex_str)
    return f"0x{r:02X}{g:02X}{b:02X}"


def hex_rgba(hex_str: str, alpha: float) -> str:
    r, g, b = parse_hex(hex_str)
    alpha_str = format_number(alpha)
    return f"rgba({r}, {g}, {b}, {alpha_str})"


def format_number(value: float) -> str:
    if abs(value - round(value)) < 1e-9:
        return str(int(round(value)))
    return f"{value:.4f}".rstrip("0").rstrip(".")


def relative_luminance(rgb: tuple[float, float, float]) -> float:
    def linearize(channel: float) -> float:
        return channel / 12.92 if channel <= 0.03928 else ((channel + 0.055) / 1.055) ** 2.4

    r, g, b = rgb
    return 0.2126 * linearize(r) + 0.7152 * linearize(g) + 0.0722 * linearize(b)


def contrast_ratio(
    a: str | tuple[float, float, float],
    b: str | tuple[float, float, float],
) -> float:
    rgb_a = hex_to_unit_rgb(a) if isinstance(a, str) else a
    rgb_b = hex_to_unit_rgb(b) if isinstance(b, str) else b
    la = relative_luminance(rgb_a)
    lb = relative_luminance(rgb_b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


def alpha_composite(fg_hex: str, bg_hex: str, alpha: float) -> tuple[float, float, float]:
    fg = hex_to_unit_rgb(fg_hex)
    bg = hex_to_unit_rgb(bg_hex)
    return (
        fg[0] * alpha + bg[0] * (1.0 - alpha),
        fg[1] * alpha + bg[1] * (1.0 - alpha),
        fg[2] * alpha + bg[2] * (1.0 - alpha),
    )


def mix_hex(hex_a: str, hex_b: str, ratio_b: float) -> str:
    ra, ga, ba = parse_hex(hex_a)
    rb, gb, bb = parse_hex(hex_b)
    r = round(ra * (1.0 - ratio_b) + rb * ratio_b)
    g = round(ga * (1.0 - ratio_b) + gb * ratio_b)
    b = round(ba * (1.0 - ratio_b) + bb * ratio_b)
    return f"#{r:02X}{g:02X}{b:02X}"


# ---------------------------------------------------------------------------
# Validation Suite (WCAG Contrast + Structural Contracts + Spring Math)
# ---------------------------------------------------------------------------

def validate_tokens(data: dict[str, Any]) -> tuple[list[str], dict[str, Any]]:
    errors: list[str] = []
    stats: dict[str, Any] = {
        "contrastChecks": 0,
        "minPrimaryTextContrast": 99.0,
        "minAccentContrast": 99.0,
        "minSemanticContrast": 99.0,
    }

    raw_json = json.dumps(data)
    if "#007aff" in raw_json.lower():
        errors.append("Forbidden macOS system blue #007AFF detected in design-tokens.json")

    palettes = data.get("palettes", [])
    preset_ids = [p["id"] for p in palettes]
    expected_presets = ["classic", "paper-basalt", "moss-pine", "glacier-tide"]
    if preset_ids != expected_presets:
        errors.append(f"Expected presets {expected_presets}, got {preset_ids}")

    selection = data.get("selection", {})
    sel_opacity = float(selection.get("backgroundOpacity", 0.0))
    if abs(sel_opacity - 0.12) > 1e-6:
        errors.append(f"selection.backgroundOpacity must be 0.12, got {sel_opacity}")
    if selection.get("indicatorWidth") != 3:
        errors.append(f"selection.indicatorWidth must be 3, got {selection.get('indicatorWidth')}")
    if not selection.get("accentText") or not selection.get("fullRowSolidFillForbidden"):
        errors.append("selection contract must require accentText=true and fullRowSolidFillForbidden=true")

    badge = data.get("badge", {})
    if not (
        badge.get("exceptionsOnly") is True
        and badge.get("forbiddenForNormalState") is True
        and badge.get("forbiddenForCounts") is True
    ):
        errors.append("badge contract must enforce exceptionsOnly, forbiddenForNormalState, forbiddenForCounts")

    # Typography contract
    tiers = data.get("typography", {}).get("tiers", {})
    expected_typo = {"caption": 11, "body": 13, "title": 15}
    for k, expected_size in expected_typo.items():
        actual = tiers.get(k, {}).get("size")
        if actual != expected_size:
            errors.append(f"typography.tiers.{k}.size must be {expected_size}, got {actual}")

    # Radii contract
    radii = data.get("radii", {})
    expected_radii = {"shell": 14, "panel": 12, "item": 8, "sm": 6, "pill": 999}
    for k, expected_r in expected_radii.items():
        if radii.get(k) != expected_r:
            errors.append(f"radii.{k} must be {expected_r}, got {radii.get(k)}")

    # Glass three-tier monotonicity contract
    glass = data.get("glass", {})
    if glass.get("tierOrder") != ["capsule", "sidebar", "popover"]:
        errors.append("glass.tierOrder must be ['capsule', 'sidebar', 'popover']")
    glass_tiers = glass.get("tiers", {})
    expected_blurs = {"capsule": 18, "sidebar": 26, "popover": 34}
    for tier_name, expected_blur in expected_blurs.items():
        tier = glass_tiers.get(tier_name)
        if not tier:
            errors.append(f"Missing glass tier {tier_name}")
            continue
        actual_blur = tier.get("css", {}).get("blurPx")
        if actual_blur != expected_blur:
            errors.append(f"glass.tiers.{tier_name}.css.blurPx must be {expected_blur}, got {actual_blur}")
        if tier.get("css", {}).get("innerBorderWidth") != 1:
            errors.append(f"glass.tiers.{tier_name}.css.innerBorderWidth must be 1")
        if tier.get("swiftui", {}).get("innerBorderWidth") != 1:
            errors.append(f"glass.tiers.{tier_name}.swiftui.innerBorderWidth must be 1")
        for mode_key in ("light", "dark"):
            m_css = tier.get("css", {}).get(mode_key, {})
            if float(m_css.get("rimHighlightOpacity", 0.0)) <= 0.0:
                errors.append(f"glass.tiers.{tier_name}.css.{mode_key}.rimHighlightOpacity must be > 0")
            if not (0.0 < float(m_css.get("highlightOpacity", 0.0)) <= 1.0):
                errors.append(f"glass.tiers.{tier_name}.css.{mode_key}.highlightOpacity must be in (0, 1]")
        sw = tier.get("swiftui", {})
        for key in ("topHighlightOpacityLight", "topHighlightOpacityDark", "rimHighlightOpacityLight", "rimHighlightOpacityDark"):
            if not (0.0 < float(sw.get(key, 0.0)) <= 1.0):
                errors.append(f"glass.tiers.{tier_name}.swiftui.{key} must be in (0, 1]")
        if "reducedTransparency" not in tier.get("css", {}):
            errors.append(f"glass.tiers.{tier_name}.css missing reducedTransparency fallback")
        if "reducedTransparency" not in tier.get("swiftui", {}):
            errors.append(f"glass.tiers.{tier_name}.swiftui missing reducedTransparency fallback")

    if all(t in glass_tiers for t in ("capsule", "sidebar", "popover")):
        for mode_key in ("light", "dark"):
            css_ops = [glass_tiers[t]["css"][mode_key]["tintOpacity"] for t in ("capsule", "sidebar", "popover")]
            if not (css_ops[0] < css_ops[1] < css_ops[2]):
                errors.append(f"CSS glass {mode_key} tintOpacity must strictly increase capsule < sidebar < popover: {css_ops}")
        sw_light = [glass_tiers[t]["swiftui"]["tintOpacityLight"] for t in ("capsule", "sidebar", "popover")]
        sw_dark = [glass_tiers[t]["swiftui"]["tintOpacityDark"] for t in ("capsule", "sidebar", "popover")]
        if not (sw_light[0] < sw_light[1] < sw_light[2]):
            errors.append(f"SwiftUI glass light tintOpacity must strictly increase: {sw_light}")
        if not (sw_dark[0] < sw_dark[1] < sw_dark[2]):
            errors.append(f"SwiftUI glass dark tintOpacity must strictly increase: {sw_dark}")

    # Spring physics formula cross-check: k = (2*pi/T)^2, c = 4*pi*(1-bounce)/T
    springs = data.get("springs", {})
    for spring_name in ("snappy", "gentle", "bouncy"):
        spec = springs.get(spring_name)
        if not spec:
            errors.append(f"Missing spring tier: {spring_name}")
            continue
        duration = float(spec["swiftui"]["duration"])
        bounce = float(spec["swiftui"]["bounce"])
        expected_k = round((2.0 * math.pi / duration) ** 2, 2)
        expected_c = round((4.0 * math.pi * (1.0 - bounce)) / duration, 2)
        actual_k = float(spec["web"]["stiffness"])
        actual_c = float(spec["web"]["damping"])
        if abs(actual_k - expected_k) > 0.02:
            errors.append(f"springs.{spring_name}.web.stiffness={actual_k} disagrees with (2π/T)^2={expected_k}")
        if abs(actual_c - expected_c) > 0.02:
            errors.append(f"springs.{spring_name}.web.damping={actual_c} disagrees with 4π(1-bounce)/T={expected_c}")

    # Per-palette structural + WCAG contrast checks
    semantic_signatures: dict[str, set[tuple[str, str, str]]] = {"light": set(), "dark": set()}
    moss_dark_sb_ratio: float | None = None
    classic_dark_sb_ratio: float | None = None
    for palette in palettes:
        pid = palette["id"]
        if pid == "classic":
            if palette["light"]["canvas"].upper() != "#F5F5F7":
                errors.append(f"classic.light.canvas must be #F5F5F7, got {palette['light']['canvas']}")
            if palette["light"]["elevated"].upper() != "#FFFFFF":
                errors.append(f"classic.light.elevated must be #FFFFFF, got {palette['light']['elevated']}")

        for mode in ("light", "dark"):
            p = palette[mode]
            # Validate dark-mode two-step elevation separation
            if mode == "dark":
                lum_canvas = relative_luminance(hex_to_unit_rgb(p["canvas"]))
                lum_surface = relative_luminance(hex_to_unit_rgb(p["surface"]))
                lum_elev = relative_luminance(hex_to_unit_rgb(p["elevated"]))
                if not (lum_canvas < lum_surface < lum_elev):
                    errors.append(f"{pid}.dark must have strictly increasing luminance canvas < surface < elevated")
                c_rgb = parse_hex(p["canvas"])
                s_rgb = parse_hex(p["surface"])
                e_rgb = parse_hex(p["elevated"])
                step1 = sum(s_rgb) / 3.0 - sum(c_rgb) / 3.0
                step2 = sum(e_rgb) / 3.0 - sum(s_rgb) / 3.0
                if step1 < 7.0 or step2 < 7.0:
                    errors.append(
                        f"{pid}.dark elevation steps too shallow (canvas->surface={step1:.1f}, surface->elevated={step2:.1f})"
                    )
                sb_ratio = contrast_ratio(p["sidebar"], p["canvas"])
                if pid == "moss-pine":
                    moss_dark_sb_ratio = sb_ratio
                elif pid == "classic":
                    classic_dark_sb_ratio = sb_ratio

            def check_pair(label: str, fg: Any, bg: Any, minimum: float, bucket: str) -> None:
                ratio = contrast_ratio(fg, bg)
                stats["contrastChecks"] += 1
                if bucket == "primary":
                    stats["minPrimaryTextContrast"] = min(stats["minPrimaryTextContrast"], ratio)
                elif bucket == "accent":
                    stats["minAccentContrast"] = min(stats["minAccentContrast"], ratio)
                elif bucket == "semantic":
                    stats["minSemanticContrast"] = min(stats["minSemanticContrast"], ratio)
                if ratio < minimum:
                    errors.append(f"WCAG FAIL {pid}.{mode} {label}: {ratio:.2f}:1 < {minimum:.1f}:1")

            # Primary text AAA >= 7.0 across canvas, sidebar, surface, elevated
            check_pair("text/canvas", p["text"], p["canvas"], 7.0, "primary")
            check_pair("text/sidebar", p["text"], p["sidebar"], 7.0, "primary")
            check_pair("text/surface", p["text"], p["surface"], 7.0, "primary")
            check_pair("text/elevated", p["text"], p["elevated"], 7.0, "primary")

            # Secondary & muted text AA >= 4.5
            check_pair("textSecondary/canvas", p["textSecondary"], p["canvas"], 4.5, "other")
            check_pair("textSecondary/elevated", p["textSecondary"], p["elevated"], 4.5, "other")
            check_pair("muted/canvas", p["muted"], p["canvas"], 4.5, "other")
            check_pair("muted/surface", p["muted"], p["surface"], 4.5, "other")

            # Accent & selection (12% over sidebar) & onAccent AA >= 4.5
            check_pair("accent/canvas", p["accent"], p["canvas"], 4.5, "accent")
            check_pair("accent/sidebar", p["accent"], p["sidebar"], 4.5, "accent")
            check_pair("accent/elevated", p["accent"], p["elevated"], 4.5, "accent")
            sel_bg_sidebar = alpha_composite(p["accent"], p["sidebar"], sel_opacity)
            check_pair("accent/selection12%@sidebar", p["accent"], sel_bg_sidebar, 4.5, "accent")
            check_pair("onAccent/accent", p["onAccent"], p["accent"], 4.5, "accent")

            # Island AAA >= 7.0
            check_pair("island.text/island.bg", p["island"]["text"], p["island"]["bg"], 7.0, "other")

            # Derived semantic colors AA >= 4.5 (direct + alpha-composited)
            sem = p["semantic"]
            semantic_signatures[mode].add((
                sem["success"]["fg"].upper(),
                sem["warning"]["fg"].upper(),
                sem["danger"]["fg"].upper(),
            ))
            for tone in ("success", "warning", "danger", "info"):
                tone_spec = sem[tone]
                fg = tone_spec["fg"]
                bg_alpha = float(tone_spec["bgOpacity"])
                check_pair(f"semantic.{tone}.fg/canvas", fg, p["canvas"], 4.5, "semantic")
                check_pair(f"semantic.{tone}.fg/elevated", fg, p["elevated"], 4.5, "semantic")
                check_pair(
                    f"semantic.{tone}.fg/bg@canvas",
                    fg,
                    alpha_composite(fg, p["canvas"], bg_alpha),
                    4.5,
                    "semantic",
                )
                check_pair(
                    f"semantic.{tone}.fg/bg@elevated",
                    fg,
                    alpha_composite(fg, p["elevated"], bg_alpha),
                    4.5,
                    "semantic",
                )

    if moss_dark_sb_ratio is not None and classic_dark_sb_ratio is not None:
        if classic_dark_sb_ratio < moss_dark_sb_ratio:
            errors.append(
                f"classic.dark sidebar/canvas separation ({classic_dark_sb_ratio:.4f}) must meet or exceed moss-pine.dark ({moss_dark_sb_ratio:.4f})"
            )

    for mode in ("light", "dark"):
        if len(semantic_signatures[mode]) < len(palettes):
            errors.append(f"Semantic colors in {mode} mode must be derived per palette, not hardcoded identically")

    return errors, stats


# ---------------------------------------------------------------------------
# TypeScript Generator (QuickNote)
# ---------------------------------------------------------------------------

def build_sheen_gradient(mode_spec: dict[str, Any], is_dark: bool, border_base: str) -> str:
    top_op = format_number(mode_spec["sheenTopOpacity"])
    mid_op = format_number(mode_spec["sheenMidOpacity"])
    bot_op = format_number(mode_spec["sheenBottomDarkOpacity"])
    bot_color = f"rgba(0, 0, 0, {bot_op})" if is_dark else hex_rgba(border_base, float(mode_spec["sheenBottomDarkOpacity"]))
    return (
        f"linear-gradient(160deg, rgba(255, 255, 255, {top_op}) 0%, "
        f"rgba(255, 255, 255, {mid_op}) 46%, {bot_color} 100%)"
    )


def generate_typescript(data: dict[str, Any]) -> str:
    glass_tiers = data["glass"]["tiers"]
    typo = data["typography"]
    radii = data["radii"]
    geom = data["geometry"]
    springs = data["springs"]
    motion = data["motion"]
    selection = data["selection"]
    badge = data["badge"]

    ts_presets: list[dict[str, Any]] = []
    for palette in data["palettes"]:
        entry: dict[str, Any] = {
            "id": palette["id"],
            "name": palette["name"],
            "englishName": palette["englishName"],
            "description": palette["description"],
        }
        for mode in ("light", "dark"):
            p = palette[mode]
            is_dark = mode == "dark"
            border_base = p["borderBase"]

            # Workspace backdrop with subtle palette-derived ambient glow ("可透之物")
            backdrop_start = mix_hex(p["canvas"], p["ambientPrimary"], 0.06 if not is_dark else 0.09)
            backdrop_mid = mix_hex(p["canvas"], p["ambientSecondary"], 0.045 if not is_dark else 0.06)
            backdrop_end = p["canvas"]
            workspace_backdrop = (
                f"radial-gradient(circle at 14% 12%, {hex_rgba(p['ambientPrimary'], p['ambientOpacityPrimary'])} 0%, transparent 48%), "
                f"radial-gradient(circle at 86% 84%, {hex_rgba(p['ambientSecondary'], p['ambientOpacitySecondary'])} 0%, transparent 52%), "
                f"linear-gradient(155deg, {backdrop_start} 0%, {backdrop_mid} 52%, {backdrop_end} 100%)"
            )

            sem_out: dict[str, Any] = {}
            for tone in ("success", "warning", "danger", "info"):
                t = p["semantic"][tone]
                sem_out[tone] = {
                    "fg": t["fg"],
                    "bg": hex_rgba(t["fg"], t["bgOpacity"]),
                    "bgOpacity": t["bgOpacity"],
                    "border": hex_rgba(t["fg"], t["borderOpacity"]),
                }

            glass_out: dict[str, Any] = {}
            for tier_name in ("capsule", "sidebar", "popover"):
                t_css = glass_tiers[tier_name]["css"]
                m_css = t_css[mode]
                rt_css = t_css["reducedTransparency"]
                tint_hex = p[m_css["tintRole"]]
                solid_hex = p[rt_css["darkBgRole" if is_dark else "lightBgRole"]]
                solid_border_op = rt_css["borderOpacityDark" if is_dark else "borderOpacityLight"]
                glass_out[tier_name] = {
                    "bg": hex_rgba(tint_hex, m_css["tintOpacity"]),
                    "solidBg": solid_hex,
                    "innerBorderWidth": t_css["innerBorderWidth"],
                    "border": hex_rgba(border_base, m_css["borderOpacity"]),
                    "solidBorder": hex_rgba(border_base, solid_border_op),
                    "highContrastBorder": hex_rgba(border_base, m_css["highContrastBorderOpacity"]),
                    "highlight": f"rgba(255, 255, 255, {format_number(m_css['highlightOpacity'])})",
                    "rimHighlight": f"rgba(255, 255, 255, {format_number(m_css['rimHighlightOpacity'])})",
                    "sheen": build_sheen_gradient(m_css, is_dark, border_base),
                    "shadow": m_css["shadow"],
                    "backdropFilter": f"blur({t_css['blurPx']}px) saturate({t_css['saturatePercent']}%)",
                }

            entry[mode] = {
                "canvas": p["canvas"],
                "surface": p["surface"],
                "elevated": p["elevated"],
                "sidebar": p["sidebar"],
                "titlebar": p["titlebar"],
                "statusbar": p["statusbar"],
                "control": p["control"],
                "accent": p["accent"],
                "accentHover": p["accentHover"],
                "onAccent": p["onAccent"],
                "text": p["text"],
                "textSecondary": p["textSecondary"],
                "muted": p["muted"],
                "ambientPrimary": p["ambientPrimary"],
                "ambientSecondary": p["ambientSecondary"],
                "ambientOpacityPrimary": p["ambientOpacityPrimary"],
                "ambientOpacitySecondary": p["ambientOpacitySecondary"],
                "workspaceBackdrop": workspace_backdrop,
                "borderHairline": hex_rgba(border_base, 0.08 if not is_dark else 0.085),
                "borderControl": hex_rgba(border_base, 0.145 if not is_dark else 0.155),
                "borderPopover": hex_rgba(border_base, 0.12 if not is_dark else 0.14),
                "hover": hex_rgba(border_base, 0.055 if not is_dark else 0.07),
                "selectedNeutral": hex_rgba(border_base, 0.085 if not is_dark else 0.11),
                "activeTab": hex_rgba(p["elevated"], 0.92) if not is_dark else hex_rgba("#FFFFFF", 0.11),
                "badgeNeutralBg": hex_rgba(border_base, 0.065 if not is_dark else 0.1),
                "selectionBg": hex_rgba(p["accent"], selection["backgroundOpacity"]),
                "selectionFg": p["accent"],
                "selectionIndicator": p["accent"],
                "scrollbarTrack": "transparent",
                "scrollbarThumb": hex_rgba(border_base, 0.16 if not is_dark else 0.18),
                "scrollbarThumbHover": hex_rgba(border_base, 0.28 if not is_dark else 0.32),
                "semantic": sem_out,
                "glass": glass_out,
                "island": {
                    "bg": hex_rgba(p["island"]["bg"], p["island"]["bgOpacity"]),
                    "solidBg": p["island"]["bg"],
                    "border": "rgba(255, 255, 255, 0.16)",
                    "highlight": "rgba(255, 255, 255, 0.22)" if not is_dark else "rgba(255, 255, 255, 0.24)",
                    "text": p["island"]["text"],
                    "shadow": (
                        "0 14px 36px rgba(15, 23, 42, 0.28), 0 3px 10px rgba(15, 23, 42, 0.16)"
                        if not is_dark
                        else "0 16px 42px rgba(0, 0, 0, 0.56), 0 3px 10px rgba(0, 0, 0, 0.34)"
                    ),
                },
                "shadow": {
                    "popover": (
                        "0 14px 36px rgba(15, 23, 42, 0.13), 0 2px 8px rgba(15, 23, 42, 0.06)"
                        if not is_dark
                        else "0 16px 40px rgba(0, 0, 0, 0.52), 0 3px 10px rgba(0, 0, 0, 0.3)"
                    ),
                    "dialog": (
                        "0 22px 54px rgba(15, 23, 42, 0.18), 0 4px 14px rgba(15, 23, 42, 0.08)"
                        if not is_dark
                        else "0 24px 60px rgba(0, 0, 0, 0.6), 0 4px 14px rgba(0, 0, 0, 0.36)"
                    ),
                },
            }
        ts_presets.append(entry)

    glass_meta = {
        tier_name: {
            "role": glass_tiers[tier_name]["role"],
            "blurPx": glass_tiers[tier_name]["css"]["blurPx"],
            "saturatePercent": glass_tiers[tier_name]["css"]["saturatePercent"],
            "innerBorderWidth": glass_tiers[tier_name]["css"]["innerBorderWidth"],
            "backdropFilter": (
                f"blur({glass_tiers[tier_name]['css']['blurPx']}px) "
                f"saturate({glass_tiers[tier_name]['css']['saturatePercent']}%)"
            ),
            "lightTintOpacity": glass_tiers[tier_name]["css"]["light"]["tintOpacity"],
            "darkTintOpacity": glass_tiers[tier_name]["css"]["dark"]["tintOpacity"],
            "lightRimHighlightOpacity": glass_tiers[tier_name]["css"]["light"]["rimHighlightOpacity"],
            "darkRimHighlightOpacity": glass_tiers[tier_name]["css"]["dark"]["rimHighlightOpacity"],
        }
        for tier_name in ("capsule", "sidebar", "popover")
    }

    springs_out = {
        name: {
            "usage": springs[name]["usage"],
            "duration": springs[name]["swiftui"]["duration"],
            "bounce": springs[name]["swiftui"]["bounce"],
            "stiffness": springs[name]["web"]["stiffness"],
            "damping": springs[name]["web"]["damping"],
            "mass": springs[name]["web"]["mass"],
        }
        for name in ("snappy", "gentle", "bouncy")
    }

    lines = [
        "// =============================================================================",
        "// AUTO-GENERATED FILE — DO NOT EDIT DIRECTLY",
        "// Source: design-tokens/design-tokens.json",
        "// Generator: python3 scripts/generate_design_tokens.py",
        "// =============================================================================",
        "",
        "export type GeneratedThemePresetId = 'classic' | 'paper-basalt' | 'moss-pine' | 'glacier-tide'",
        "export type GeneratedThemeMode = 'light' | 'dark'",
        "export type GeneratedGlassTier = 'capsule' | 'sidebar' | 'popover'",
        "export type GeneratedSpringPresetName = 'snappy' | 'gentle' | 'bouncy'",
        "export type GeneratedSemanticTone = 'success' | 'warning' | 'danger' | 'info'",
        "",
        "export interface GeneratedSemanticColor {",
        "  readonly fg: string",
        "  readonly bg: string",
        "  readonly bgOpacity: number",
        "  readonly border: string",
        "}",
        "",
        "export interface GeneratedSemanticPalette {",
        "  readonly success: GeneratedSemanticColor",
        "  readonly warning: GeneratedSemanticColor",
        "  readonly danger: GeneratedSemanticColor",
        "  readonly info: GeneratedSemanticColor",
        "}",
        "",
        "export interface GeneratedGlassSurfaceTokens {",
        "  readonly bg: string",
        "  readonly solidBg: string",
        "  readonly innerBorderWidth: number",
        "  readonly border: string",
        "  readonly solidBorder: string",
        "  readonly highContrastBorder: string",
        "  readonly highlight: string",
        "  readonly rimHighlight: string",
        "  readonly sheen: string",
        "  readonly shadow: string",
        "  readonly backdropFilter: string",
        "}",
        "",
        "export interface GeneratedGlassTriad {",
        "  readonly capsule: GeneratedGlassSurfaceTokens",
        "  readonly sidebar: GeneratedGlassSurfaceTokens",
        "  readonly popover: GeneratedGlassSurfaceTokens",
        "}",
        "",
        "export interface GeneratedIslandTokens {",
        "  readonly bg: string",
        "  readonly solidBg: string",
        "  readonly border: string",
        "  readonly highlight: string",
        "  readonly text: string",
        "  readonly shadow: string",
        "}",
        "",
        "export interface GeneratedModePalette {",
        "  readonly canvas: string",
        "  readonly surface: string",
        "  readonly elevated: string",
        "  readonly sidebar: string",
        "  readonly titlebar: string",
        "  readonly statusbar: string",
        "  readonly control: string",
        "  readonly accent: string",
        "  readonly accentHover: string",
        "  readonly onAccent: string",
        "  readonly text: string",
        "  readonly textSecondary: string",
        "  readonly muted: string",
        "  readonly ambientPrimary: string",
        "  readonly ambientSecondary: string",
        "  readonly ambientOpacityPrimary: number",
        "  readonly ambientOpacitySecondary: number",
        "  readonly workspaceBackdrop: string",
        "  readonly borderHairline: string",
        "  readonly borderControl: string",
        "  readonly borderPopover: string",
        "  readonly hover: string",
        "  readonly selectedNeutral: string",
        "  readonly activeTab: string",
        "  readonly badgeNeutralBg: string",
        "  readonly selectionBg: string",
        "  readonly selectionFg: string",
        "  readonly selectionIndicator: string",
        "  readonly scrollbarTrack: string",
        "  readonly scrollbarThumb: string",
        "  readonly scrollbarThumbHover: string",
        "  readonly semantic: GeneratedSemanticPalette",
        "  readonly glass: GeneratedGlassTriad",
        "  readonly island: GeneratedIslandTokens",
        "  readonly shadow: {",
        "    readonly popover: string",
        "    readonly dialog: string",
        "  }",
        "}",
        "",
        "export interface GeneratedThemePreset {",
        "  readonly id: GeneratedThemePresetId",
        "  readonly name: string",
        "  readonly englishName: string",
        "  readonly description: string",
        "  readonly light: GeneratedModePalette",
        "  readonly dark: GeneratedModePalette",
        "}",
        "",
        "export interface GeneratedGlassTierMeta {",
        "  readonly role: string",
        "  readonly blurPx: number",
        "  readonly saturatePercent: number",
        "  readonly innerBorderWidth: number",
        "  readonly backdropFilter: string",
        "  readonly lightTintOpacity: number",
        "  readonly darkTintOpacity: number",
        "  readonly lightRimHighlightOpacity: number",
        "  readonly darkRimHighlightOpacity: number",
        "}",
        "",
        "export interface GeneratedSpringPreset {",
        "  readonly usage: string",
        "  readonly duration: number",
        "  readonly bounce: number",
        "  readonly stiffness: number",
        "  readonly damping: number",
        "  readonly mass: number",
        "}",
        "",
        f"export const GENERATED_TOKEN_VERSION = {json.dumps(data['version'])} as const",
        f"export const GENERATED_DEFAULT_PRESET_ID: GeneratedThemePresetId = {json.dumps(data['defaultPreset'])}",
        "",
        f"export const GENERATED_THEME_PRESETS: readonly GeneratedThemePreset[] = {json.dumps(ts_presets, ensure_ascii=False, indent=2)} as const",
        "",
        f"export const GENERATED_GLASS_TIERS: Readonly<Record<GeneratedGlassTier, GeneratedGlassTierMeta>> = {json.dumps(glass_meta, ensure_ascii=False, indent=2)} as const",
        "",
        f"export const GENERATED_TYPOGRAPHY = {json.dumps(typo, ensure_ascii=False, indent=2)} as const",
        "",
        f"export const GENERATED_RADII = {json.dumps(radii, ensure_ascii=False, indent=2)} as const",
        "",
        f"export const GENERATED_GEOMETRY = {json.dumps(geom, ensure_ascii=False, indent=2)} as const",
        "",
        f"export const GENERATED_SPRINGS: Readonly<Record<GeneratedSpringPresetName, GeneratedSpringPreset>> = {json.dumps(springs_out, ensure_ascii=False, indent=2)} as const",
        "",
        f"export const GENERATED_MOTION = {json.dumps(motion, ensure_ascii=False, indent=2)} as const",
        "",
        f"export const GENERATED_SELECTION_CONTRACT = {json.dumps(selection, ensure_ascii=False, indent=2)} as const",
        "",
        f"export const GENERATED_BADGE_CONTRACT = {json.dumps(badge, ensure_ascii=False, indent=2)} as const",
        "",
        "const GENERATED_PRESET_MAP = new Map<string, GeneratedThemePreset>(",
        "  GENERATED_THEME_PRESETS.map((preset) => [preset.id, preset]),",
        ")",
        "",
        "export function getGeneratedThemePreset(id?: string | null): GeneratedThemePreset {",
        "  if (id && GENERATED_PRESET_MAP.has(id)) {",
        "    return GENERATED_PRESET_MAP.get(id)!",
        "  }",
        "  return GENERATED_THEME_PRESETS[0]",
        "}",
        "",
        "export function buildStaticCssVariables(): Record<string, string> {",
        "  return {",
        "    '--font-size-caption': `${GENERATED_TYPOGRAPHY.tiers.caption.size}px`,",
        "    '--font-size-body': `${GENERATED_TYPOGRAPHY.tiers.body.size}px`,",
        "    '--font-size-title': `${GENERATED_TYPOGRAPHY.tiers.title.size}px`,",
        "    '--font-size-page-title': `${GENERATED_TYPOGRAPHY.pageTitle.size}px`,",
        "    '--font-size-mono': `${GENERATED_TYPOGRAPHY.mono.size}px`,",
        "    '--line-height-caption': String(GENERATED_TYPOGRAPHY.tiers.caption.lineHeight),",
        "    '--line-height-body': String(GENERATED_TYPOGRAPHY.tiers.body.lineHeight),",
        "    '--line-height-title': String(GENERATED_TYPOGRAPHY.tiers.title.lineHeight),",
        "    '--line-height-page-title': String(GENERATED_TYPOGRAPHY.pageTitle.lineHeight),",
        "    '--line-height-mono': String(GENERATED_TYPOGRAPHY.mono.lineHeight),",
        "    '--radius-shell': `${GENERATED_RADII.shell}px`,",
        "    '--radius-panel': `${GENERATED_RADII.panel}px`,",
        "    '--radius-item': `${GENERATED_RADII.item}px`,",
        "    '--radius-sm': `${GENERATED_RADII.sm}px`,",
        "    '--radius-pill': `${GENERATED_RADII.pill}px`,",
        "    '--radius-md': `${GENERATED_RADII.panel}px`,",
        "    '--radius-lg': `${GENERATED_RADII.shell}px`,",
        "    '--titlebar-height': `${GENERATED_GEOMETRY.titlebarHeight}px`,",
        "    '--statusbar-height': `${GENERATED_GEOMETRY.statusbarHeight}px`,",
        "    '--sidebar-width': `${GENERATED_GEOMETRY.sidebarWidth}px`,",
        "    '--glass-capsule-blur': `${GENERATED_GLASS_TIERS.capsule.blurPx}px`,",
        "    '--glass-sidebar-blur': `${GENERATED_GLASS_TIERS.sidebar.blurPx}px`,",
        "    '--glass-popover-blur': `${GENERATED_GLASS_TIERS.popover.blurPx}px`,",
        "    '--glass-capsule-border-width': `${GENERATED_GLASS_TIERS.capsule.innerBorderWidth}px`,",
        "    '--glass-sidebar-border-width': `${GENERATED_GLASS_TIERS.sidebar.innerBorderWidth}px`,",
        "    '--glass-popover-border-width': `${GENERATED_GLASS_TIERS.popover.innerBorderWidth}px`,",
        "    '--glass-capsule-filter': GENERATED_GLASS_TIERS.capsule.backdropFilter,",
        "    '--glass-sidebar-filter': GENERATED_GLASS_TIERS.sidebar.backdropFilter,",
        "    '--glass-popover-filter': GENERATED_GLASS_TIERS.popover.backdropFilter,",
        "    '--glass-blur': `${GENERATED_GLASS_TIERS.sidebar.blurPx}px`,",
        "    '--glass-saturate': `${GENERATED_GLASS_TIERS.sidebar.saturatePercent}%`,",
        "    '--selection-indicator-width': `${GENERATED_SELECTION_CONTRACT.indicatorWidth}px`,",
        "    '--selection-indicator-radius': `${GENERATED_SELECTION_CONTRACT.indicatorRadius}px`,",
        "    '--selection-bg-opacity': String(GENERATED_SELECTION_CONTRACT.backgroundOpacity),",
        "    '--ease-apple-out': GENERATED_MOTION.easeAppleOut,",
        "    '--dur-open': `${GENERATED_MOTION.openMs}ms`,",
        "    '--dur-close': `${GENERATED_MOTION.closeMs}ms`,",
        "  }",
        "}",
        "",
        "export interface BuildThemeCssOptions {",
        "  reducedTransparency?: boolean",
        "}",
        "",
        "export function buildThemeCssVariables(",
        "  presetId: string | null | undefined,",
        "  mode: GeneratedThemeMode,",
        "  options: BuildThemeCssOptions = {},",
        "): Record<string, string> {",
        "  const preset = getGeneratedThemePreset(presetId)",
        "  const p = preset[mode]",
        "  const solid = options.reducedTransparency === true",
        "  const capsule = p.glass.capsule",
        "  const sidebar = p.glass.sidebar",
        "  const popover = p.glass.popover",
        "",
        "  return {",
        "    ...buildStaticCssVariables(),",
        "    '--accent': p.accent,",
        "    '--accent-hover': p.accentHover,",
        "    '--accent-soft': p.selectionBg,",
        "    '--success': p.semantic.success.fg,",
        "    '--success-soft': p.semantic.success.bg,",
        "    '--success-border': p.semantic.success.border,",
        "    '--warning': p.semantic.warning.fg,",
        "    '--warning-soft': p.semantic.warning.bg,",
        "    '--warning-border': p.semantic.warning.border,",
        "    '--danger': p.semantic.danger.fg,",
        "    '--danger-soft': p.semantic.danger.bg,",
        "    '--danger-border': p.semantic.danger.border,",
        "    '--info': p.semantic.info.fg,",
        "    '--info-soft': p.semantic.info.bg,",
        "    '--info-border': p.semantic.info.border,",
        "",
        "    '--bg-canvas': p.canvas,",
        "    '--bg-surface': p.surface,",
        "    '--bg-elevated': p.elevated,",
        "    '--bg-card': p.elevated,",
        "    '--bg-sidebar': p.sidebar,",
        "    '--bg-titlebar': p.titlebar,",
        "    '--bg-statusbar': p.statusbar,",
        "    '--bg-settings-sidebar': p.sidebar,",
        "    '--bg-settings-pane': p.canvas,",
        "    '--bg-control': p.control,",
        "    '--bg-popover': solid ? popover.solidBg : popover.bg,",
        "    '--bg-hover': p.hover,",
        "    '--bg-selected-neutral': p.selectedNeutral,",
        "    '--bg-active-tab': p.activeTab,",
        "    '--bg-badge': p.badgeNeutralBg,",
        "    '--bg-tree-selected': p.selectionBg,",
        "",
        "    '--selection-bg': p.selectionBg,",
        "    '--selection-fg': p.selectionFg,",
        "    '--selection-indicator': p.selectionIndicator,",
        "",
        "    '--text-primary': p.text,",
        "    '--text-secondary': p.textSecondary,",
        "    '--text-muted': p.muted,",
        "    '--text-on-accent': p.onAccent,",
        "",
        "    '--border-hairline': p.borderHairline,",
        "    '--border-control': p.borderControl,",
        "    '--border-popover': p.borderPopover,",
        "",
        "    '--scrollbar-track': p.scrollbarTrack,",
        "    '--scrollbar-thumb': p.scrollbarThumb,",
        "    '--scrollbar-thumb-hover': p.scrollbarThumbHover,",
        "",
        "    '--ambient-primary': p.ambientPrimary,",
        "    '--ambient-secondary': p.ambientSecondary,",
        "    '--workspace-backdrop': p.workspaceBackdrop,",
        "",
        "    '--glass-capsule-bg': solid ? capsule.solidBg : capsule.bg,",
        "    '--glass-capsule-solid': capsule.solidBg,",
        "    '--glass-capsule-border': solid ? capsule.solidBorder : capsule.border,",
        "    '--glass-capsule-highlight': solid ? 'transparent' : capsule.highlight,",
        "    '--glass-capsule-rim': solid ? 'transparent' : capsule.rimHighlight,",
        "    '--glass-capsule-sheen': solid ? 'none' : capsule.sheen,",
        "    '--glass-capsule-shadow': capsule.shadow,",
        "",
        "    '--glass-sidebar-bg': solid ? sidebar.solidBg : sidebar.bg,",
        "    '--glass-sidebar-solid': sidebar.solidBg,",
        "    '--glass-sidebar-border': solid ? sidebar.solidBorder : sidebar.border,",
        "    '--glass-sidebar-highlight': solid ? 'transparent' : sidebar.highlight,",
        "    '--glass-sidebar-rim': solid ? 'transparent' : sidebar.rimHighlight,",
        "    '--glass-sidebar-sheen': solid ? 'none' : sidebar.sheen,",
        "    '--glass-sidebar-shadow': sidebar.shadow,",
        "",
        "    '--glass-popover-bg': solid ? popover.solidBg : popover.bg,",
        "    '--glass-popover-solid': popover.solidBg,",
        "    '--glass-popover-border': solid ? popover.solidBorder : popover.border,",
        "    '--glass-popover-highlight': solid ? 'transparent' : popover.highlight,",
        "    '--glass-popover-rim': solid ? 'transparent' : popover.rimHighlight,",
        "    '--glass-popover-sheen': solid ? 'none' : popover.sheen,",
        "    '--glass-popover-shadow': popover.shadow,",
        "",
        "    '--glass-bg': solid ? sidebar.solidBg : sidebar.bg,",
        "    '--glass-bg-capsule': solid ? capsule.solidBg : capsule.bg,",
        "    '--glass-bg-sidebar': solid ? sidebar.solidBg : sidebar.bg,",
        "    '--glass-bg-elevated': solid ? popover.solidBg : popover.bg,",
        "    '--glass-border': solid ? sidebar.solidBorder : sidebar.border,",
        "    '--glass-highlight': solid ? 'transparent' : sidebar.highlight,",
        "    '--glass-rim': solid ? 'transparent' : sidebar.rimHighlight,",
        "    '--glass-sheen': solid ? 'none' : sidebar.sheen,",
        "    '--glass-shadow': sidebar.shadow,",
        "",
        "    '--island-bg': solid ? p.island.solidBg : p.island.bg,",
        "    '--island-solid-bg': p.island.solidBg,",
        "    '--island-border': p.island.border,",
        "    '--island-highlight': solid ? 'transparent' : p.island.highlight,",
        "    '--island-text': p.island.text,",
        "    '--island-shadow': p.island.shadow,",
        "",
        "    '--shadow-popover': p.shadow.popover,",
        "    '--shadow-dialog': p.shadow.dialog,",
        "  }",
        "}",
        "",
        "export function applyThemeCssVariables(",
        "  target: HTMLElement | CSSStyleDeclaration,",
        "  presetId: string | null | undefined,",
        "  mode: GeneratedThemeMode,",
        "  options: BuildThemeCssOptions = {},",
        "): Record<string, string> {",
        "  const vars = buildThemeCssVariables(presetId, mode, options)",
        "  const style = 'style' in target ? target.style : target",
        "  for (const [key, value] of Object.entries(vars)) {",
        "    style.setProperty(key, value)",
        "  }",
        "  return vars",
        "}",
        "",
    ]
    return "\n".join(lines)


# ---------------------------------------------------------------------------
# Swift Generator (QuickExtensions & QuickZip — identical API)
# ---------------------------------------------------------------------------

def swift_case_name(preset_id: str) -> str:
    parts = preset_id.split("-")
    return parts[0] + "".join(p.capitalize() for p in parts[1:])


def swift_string(value: str) -> str:
    return json.dumps(value, ensure_ascii=False)


def generate_swift(data: dict[str, Any]) -> str:
    palettes = data["palettes"]
    glass_tiers = data["glass"]["tiers"]
    typo = data["typography"]
    radii = data["radii"]
    geom = data["geometry"]
    springs = data["springs"]
    motion = data["motion"]
    selection = data["selection"]
    badge = data["badge"]

    lines: list[str] = [
        "// =============================================================================",
        "// AUTO-GENERATED FILE — DO NOT EDIT DIRECTLY",
        "// Source: design-tokens/design-tokens.json",
        "// Generator: python3 scripts/generate_design_tokens.py",
        "// =============================================================================",
        "",
        "import Foundation",
        "import SwiftUI",
        "",
        "/// Single-source Quick Suite Design Tokens (v2.0).",
        "/// Pure Foundation + SwiftUI constants — safe for host apps and unit tests.",
        "public enum QuickDesignTokens {",
        f"    public static let version: String = {swift_string(data['version'])}",
        f"    public static let defaultPresetID: PresetID = .{swift_case_name(data['defaultPreset'])}",
        "",
        "    // MARK: - Preset ID",
        "",
        "    public enum PresetID: String, CaseIterable, Identifiable, Codable, Sendable {",
    ]
    for p in palettes:
        case_name = swift_case_name(p["id"])
        if case_name == p["id"]:
            lines.append(f"        case {case_name}")
        else:
            lines.append(f"        case {case_name} = {swift_string(p['id'])}")
    lines += [
        "",
        "        public var id: String { rawValue }",
        "",
        "        public var displayName: String {",
        "            switch self {",
    ]
    for p in palettes:
        lines.append(f"            case .{swift_case_name(p['id'])}: return {swift_string(p['name'])}")
    lines += [
        "            }",
        "        }",
        "",
        "        public var englishName: String {",
        "            switch self {",
    ]
    for p in palettes:
        lines.append(f"            case .{swift_case_name(p['id'])}: return {swift_string(p['englishName'])}")
    lines += [
        "            }",
        "        }",
        "",
        "        public var subtitle: String {",
        "            switch self {",
    ]
    for p in palettes:
        lines.append(f"            case .{swift_case_name(p['id'])}: return {swift_string(p['description'])}")
    lines += [
        "            }",
        "        }",
        "",
        "        public func palette(isDark: Bool) -> Palette {",
        "            QuickDesignTokens.palette(for: self, isDark: isDark)",
        "        }",
        "",
        "        public func palette(for colorScheme: ColorScheme) -> Palette {",
        "            QuickDesignTokens.palette(for: self, isDark: colorScheme == .dark)",
        "        }",
        "    }",
        "",
        "    // MARK: - RGB Color Utility",
        "",
        "    public struct RGB: Equatable, Hashable, Sendable {",
        "        public let hex: String",
        "        public let hexValue: UInt32",
        "        public let red: Double",
        "        public let green: Double",
        "        public let blue: Double",
        "",
        "        public init(hex: String, hexValue: UInt32) {",
        "            self.hex = hex",
        "            self.hexValue = hexValue",
        "            self.red = Double((hexValue >> 16) & 0xFF) / 255.0",
        "            self.green = Double((hexValue >> 8) & 0xFF) / 255.0",
        "            self.blue = Double(hexValue & 0xFF) / 255.0",
        "        }",
        "",
        "        public var relativeLuminance: Double {",
        "            func linearize(_ c: Double) -> Double {",
        "                c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)",
        "            }",
        "            return 0.2126 * linearize(red) + 0.7152 * linearize(green) + 0.0722 * linearize(blue)",
        "        }",
        "",
        "        public func contrastRatio(with other: RGB) -> Double {",
        "            let hi = max(relativeLuminance, other.relativeLuminance)",
        "            let lo = min(relativeLuminance, other.relativeLuminance)",
        "            return (hi + 0.05) / (lo + 0.05)",
        "        }",
        "",
        "        public func color(opacity: Double = 1.0) -> Color {",
        "            Color(.sRGB, red: red, green: green, blue: blue, opacity: opacity)",
        "        }",
        "    }",
        "",
        "    // MARK: - Semantic Color Tokens",
        "",
        "    public struct SemanticColor: Equatable, Hashable, Sendable {",
        "        public let fgRGB: RGB",
        "        public let bgOpacity: Double",
        "        public let borderOpacity: Double",
        "",
        "        public var fgHex: String { fgRGB.hex }",
        "        public var fgHexValue: UInt32 { fgRGB.hexValue }",
        "        public var fg: Color { fgRGB.color() }",
        "        public var bg: Color { fgRGB.color(opacity: bgOpacity) }",
        "        public var border: Color { fgRGB.color(opacity: borderOpacity) }",
        "",
        "        public init(fgRGB: RGB, bgOpacity: Double, borderOpacity: Double) {",
        "            self.fgRGB = fgRGB",
        "            self.bgOpacity = bgOpacity",
        "            self.borderOpacity = borderOpacity",
        "        }",
        "    }",
        "",
        "    public struct SemanticColors: Equatable, Hashable, Sendable {",
        "        public let success: SemanticColor",
        "        public let warning: SemanticColor",
        "        public let danger: SemanticColor",
        "        public let info: SemanticColor",
        "",
        "        public init(success: SemanticColor, warning: SemanticColor, danger: SemanticColor, info: SemanticColor) {",
        "            self.success = success",
        "            self.warning = warning",
        "            self.danger = danger",
        "            self.info = info",
        "        }",
        "    }",
        "",
        "    // MARK: - Resolved Palette",
        "",
        "    public struct Palette: Equatable, Hashable, Sendable {",
        "        public let presetID: PresetID",
        "        public let isDark: Bool",
        "        public let canvasRGB: RGB",
        "        public let surfaceRGB: RGB",
        "        public let elevatedRGB: RGB",
        "        public let sidebarRGB: RGB",
        "        public let titlebarRGB: RGB",
        "        public let statusbarRGB: RGB",
        "        public let controlRGB: RGB",
        "        public let accentRGB: RGB",
        "        public let accentHoverRGB: RGB",
        "        public let onAccentRGB: RGB",
        "        public let textRGB: RGB",
        "        public let textSecondaryRGB: RGB",
        "        public let mutedRGB: RGB",
        "        public let borderBaseRGB: RGB",
        "        public let ambientPrimaryRGB: RGB",
        "        public let ambientSecondaryRGB: RGB",
        "        public let ambientOpacityPrimary: Double",
        "        public let ambientOpacitySecondary: Double",
        "        public let islandBgRGB: RGB",
        "        public let islandBgOpacity: Double",
        "        public let islandTextRGB: RGB",
        "        public let semantic: SemanticColors",
        "",
        "        public var canvasHex: String { canvasRGB.hex }",
        "        public var surfaceHex: String { surfaceRGB.hex }",
        "        public var elevatedHex: String { elevatedRGB.hex }",
        "        public var sidebarHex: String { sidebarRGB.hex }",
        "        public var titlebarHex: String { titlebarRGB.hex }",
        "        public var accentHex: String { accentRGB.hex }",
        "        public var accentHoverHex: String { accentHoverRGB.hex }",
        "        public var onAccentHex: String { onAccentRGB.hex }",
        "        public var textHex: String { textRGB.hex }",
        "        public var textSecondaryHex: String { textSecondaryRGB.hex }",
        "        public var mutedHex: String { mutedRGB.hex }",
        "",
        "        public var canvasHexValue: UInt32 { canvasRGB.hexValue }",
        "        public var surfaceHexValue: UInt32 { surfaceRGB.hexValue }",
        "        public var elevatedHexValue: UInt32 { elevatedRGB.hexValue }",
        "        public var sidebarHexValue: UInt32 { sidebarRGB.hexValue }",
        "        public var accentHexValue: UInt32 { accentRGB.hexValue }",
        "        public var textHexValue: UInt32 { textRGB.hexValue }",
        "",
        "        public var canvas: Color { canvasRGB.color() }",
        "        public var surface: Color { surfaceRGB.color() }",
        "        public var elevated: Color { elevatedRGB.color() }",
        "        public var sidebar: Color { sidebarRGB.color() }",
        "        public var titlebar: Color { titlebarRGB.color() }",
        "        public var statusbar: Color { statusbarRGB.color() }",
        "        public var control: Color { controlRGB.color() }",
        "        public var accent: Color { accentRGB.color() }",
        "        public var accentHover: Color { accentHoverRGB.color() }",
        "        public var onAccent: Color { onAccentRGB.color() }",
        "        public var text: Color { textRGB.color() }",
        "        public var textSecondary: Color { textSecondaryRGB.color() }",
        "        public var muted: Color { mutedRGB.color() }",
        "        public var ambientPrimary: Color { ambientPrimaryRGB.color() }",
        "        public var ambientSecondary: Color { ambientSecondaryRGB.color() }",
        "",
        "        public var selectionBg: Color { accentRGB.color(opacity: Selection.backgroundOpacity) }",
        "        public var selectionFg: Color { accentRGB.color() }",
        "        public var selectionIndicator: Color { accentRGB.color() }",
        "        public var borderHairline: Color { borderBaseRGB.color(opacity: isDark ? 0.085 : 0.08) }",
        "        public var borderControl: Color { borderBaseRGB.color(opacity: isDark ? 0.155 : 0.145) }",
        "        public var divider: Color { borderBaseRGB.color(opacity: isDark ? 0.10 : 0.085) }",
        "        public var subtleFill: Color { borderBaseRGB.color(opacity: isDark ? 0.065 : 0.042) }",
        "        public var hoverFill: Color { borderBaseRGB.color(opacity: isDark ? 0.10 : 0.065) }",
        "",
        "        public var islandBg: Color { islandBgRGB.color(opacity: islandBgOpacity) }",
        "        public var islandSolidBg: Color { islandBgRGB.color() }",
        "        public var islandBorder: Color { Color.white.opacity(0.16) }",
        "        public var islandHighlight: Color { Color.white.opacity(isDark ? 0.24 : 0.22) }",
        "        public var islandText: Color { islandTextRGB.color() }",
        "",
        "        public func tintColor(for role: SurfaceRole, opacity: Double = 1.0) -> Color {",
        "            switch role {",
        "            case .canvas: return canvasRGB.color(opacity: opacity)",
        "            case .surface: return surfaceRGB.color(opacity: opacity)",
        "            case .elevated: return elevatedRGB.color(opacity: opacity)",
        "            case .sidebar: return sidebarRGB.color(opacity: opacity)",
        "            }",
        "        }",
        "    }",
        "",
        "    public enum SurfaceRole: String, Sendable {",
        "        case canvas",
        "        case surface",
        "        case elevated",
        "        case sidebar",
        "    }",
        "",
        "    // MARK: - Three-Tier Liquid Glass Specification",
        "",
        "    public enum GlassTier: String, CaseIterable, Identifiable, Sendable {",
        "        case capsule",
        "        case sidebar",
        "        case popover",
        "",
        "        public var id: String { rawValue }",
        "",
        "        public var spec: GlassTierSpec {",
        "            Glass.spec(for: self)",
        "        }",
        "    }",
        "",
        "    public enum GlassMaterialKind: String, Sendable {",
        "        case ultraThinMaterial",
        "        case thinMaterial",
        "        case regularMaterial",
        "        case thickMaterial",
        "",
        "        public var material: Material {",
        "            switch self {",
        "            case .ultraThinMaterial: return .ultraThinMaterial",
        "            case .thinMaterial: return .thinMaterial",
        "            case .regularMaterial: return .regularMaterial",
        "            case .thickMaterial: return .thickMaterial",
        "            }",
        "        }",
        "    }",
        "",
        "    public struct GlassTierSpec: Equatable, Hashable, Sendable {",
        "        public let tier: GlassTier",
        "        public let cssBlurPx: CGFloat",
        "        public let innerBorderWidth: CGFloat",
        "        public let materialLight: GlassMaterialKind",
        "        public let materialDark: GlassMaterialKind",
        "        public let tintRole: SurfaceRole",
        "        public let tintOpacityLight: Double",
        "        public let tintOpacityDark: Double",
        "        public let borderOpacityLight: Double",
        "        public let borderOpacityDark: Double",
        "        public let highContrastBorderOpacity: Double",
        "        public let topHighlightOpacityLight: Double",
        "        public let topHighlightOpacityDark: Double",
        "        public let rimHighlightOpacityLight: Double",
        "        public let rimHighlightOpacityDark: Double",
        "        public let shadowRadius: CGFloat",
        "        public let shadowY: CGFloat",
        "        public let shadowOpacityLight: Double",
        "        public let shadowOpacityDark: Double",
        "        public let macOS26GlassEffect: String",
        "        public let macOS26Interactive: Bool",
        "        public let reducedTransparencyLightRole: SurfaceRole",
        "        public let reducedTransparencyDarkRole: SurfaceRole",
        "        public let reducedTransparencyBorderOpacityLight: Double",
        "        public let reducedTransparencyBorderOpacityDark: Double",
        "",
        "        public func material(isDark: Bool) -> Material {",
        "            (isDark ? materialDark : materialLight).material",
        "        }",
        "",
        "        public func tintOpacity(isDark: Bool) -> Double {",
        "            isDark ? tintOpacityDark : tintOpacityLight",
        "        }",
        "",
        "        public func borderOpacity(isDark: Bool, highContrast: Bool = false, reducedTransparency: Bool = false) -> Double {",
        "            if highContrast { return highContrastBorderOpacity }",
        "            if reducedTransparency {",
        "                return isDark ? reducedTransparencyBorderOpacityDark : reducedTransparencyBorderOpacityLight",
        "            }",
        "            return isDark ? borderOpacityDark : borderOpacityLight",
        "        }",
        "",
        "        public func topHighlightOpacity(isDark: Bool, reducedTransparency: Bool = false) -> Double {",
        "            if reducedTransparency { return 0 }",
        "            return isDark ? topHighlightOpacityDark : topHighlightOpacityLight",
        "        }",
        "",
        "        public func rimHighlightOpacity(isDark: Bool, reducedTransparency: Bool = false) -> Double {",
        "            if reducedTransparency { return 0 }",
        "            return isDark ? rimHighlightOpacityDark : rimHighlightOpacityLight",
        "        }",
        "",
        "        public func shadowOpacity(isDark: Bool) -> Double {",
        "            isDark ? shadowOpacityDark : shadowOpacityLight",
        "        }",
        "",
        "        public func reducedTransparencyFill(palette: Palette) -> Color {",
        "            palette.tintColor(for: palette.isDark ? reducedTransparencyDarkRole : reducedTransparencyLightRole)",
        "        }",
        "    }",
        "",
        "    public enum Glass {",
    ]
    for tier_name in ("capsule", "sidebar", "popover"):
        t = glass_tiers[tier_name]
        sw = t["swiftui"]
        rt = sw["reducedTransparency"]
        lines += [
            f"        public static let {tier_name} = GlassTierSpec(",
            f"            tier: .{tier_name},",
            f"            cssBlurPx: {format_number(t['css']['blurPx'])},",
            f"            innerBorderWidth: {format_number(sw['innerBorderWidth'])},",
            f"            materialLight: .{sw['materialLight']},",
            f"            materialDark: .{sw['materialDark']},",
            f"            tintRole: .{sw['tintRole']},",
            f"            tintOpacityLight: {format_number(sw['tintOpacityLight'])},",
            f"            tintOpacityDark: {format_number(sw['tintOpacityDark'])},",
            f"            borderOpacityLight: {format_number(sw['borderOpacityLight'])},",
            f"            borderOpacityDark: {format_number(sw['borderOpacityDark'])},",
            f"            highContrastBorderOpacity: {format_number(sw['highContrastBorderOpacity'])},",
            f"            topHighlightOpacityLight: {format_number(sw['topHighlightOpacityLight'])},",
            f"            topHighlightOpacityDark: {format_number(sw['topHighlightOpacityDark'])},",
            f"            rimHighlightOpacityLight: {format_number(sw['rimHighlightOpacityLight'])},",
            f"            rimHighlightOpacityDark: {format_number(sw['rimHighlightOpacityDark'])},",
            f"            shadowRadius: {format_number(sw['shadowRadius'])},",
            f"            shadowY: {format_number(sw['shadowY'])},",
            f"            shadowOpacityLight: {format_number(sw['shadowOpacityLight'])},",
            f"            shadowOpacityDark: {format_number(sw['shadowOpacityDark'])},",
            f"            macOS26GlassEffect: {swift_string(sw['macOS26GlassEffect'])},",
            f"            macOS26Interactive: {'true' if sw['macOS26Interactive'] else 'false'},",
            f"            reducedTransparencyLightRole: .{rt['lightBgRole']},",
            f"            reducedTransparencyDarkRole: .{rt['darkBgRole']},",
            f"            reducedTransparencyBorderOpacityLight: {format_number(rt['borderOpacityLight'])},",
            f"            reducedTransparencyBorderOpacityDark: {format_number(rt['borderOpacityDark'])}",
            "        )",
            "",
        ]
    lines += [
        "        public static func spec(for tier: GlassTier) -> GlassTierSpec {",
        "            switch tier {",
        "            case .capsule: return capsule",
        "            case .sidebar: return sidebar",
        "            case .popover: return popover",
        "            }",
        "        }",
        "    }",
        "",
        "    // MARK: - Typography Three Tiers",
        "",
        "    public enum Typography {",
        f"        public static let caption: CGFloat = {format_number(typo['tiers']['caption']['size'])}",
        f"        public static let body: CGFloat = {format_number(typo['tiers']['body']['size'])}",
        f"        public static let title: CGFloat = {format_number(typo['tiers']['title']['size'])}",
        f"        public static let pageTitle: CGFloat = {format_number(typo['pageTitle']['size'])}",
        f"        public static let mono: CGFloat = {format_number(typo['mono']['size'])}",
        "",
        f"        public static let captionLineHeight: CGFloat = {format_number(typo['tiers']['caption']['lineHeight'])}",
        f"        public static let bodyLineHeight: CGFloat = {format_number(typo['tiers']['body']['lineHeight'])}",
        f"        public static let titleLineHeight: CGFloat = {format_number(typo['tiers']['title']['lineHeight'])}",
        f"        public static let pageTitleLineHeight: CGFloat = {format_number(typo['pageTitle']['lineHeight'])}",
        "",
        "        public static var captionFont: Font { .system(size: caption, weight: .medium) }",
        "        public static var bodyFont: Font { .system(size: body, weight: .regular) }",
        "        public static var bodyMediumFont: Font { .system(size: body, weight: .medium) }",
        "        public static var titleFont: Font { .system(size: title, weight: .semibold) }",
        "        public static var pageTitleFont: Font { .system(size: pageTitle, weight: .semibold) }",
        "        public static var monoFont: Font { .system(size: mono, weight: .regular, design: .monospaced) }",
        "    }",
        "",
        "    // MARK: - Concentric Radii Ladder",
        "",
        "    public enum Radii {",
        f"        public static let shell: CGFloat = {format_number(radii['shell'])}",
        f"        public static let panel: CGFloat = {format_number(radii['panel'])}",
        f"        public static let item: CGFloat = {format_number(radii['item'])}",
        f"        public static let sm: CGFloat = {format_number(radii['sm'])}",
        f"        public static let pill: CGFloat = {format_number(radii['pill'])}",
        "    }",
        "",
        "    // MARK: - Window & Control Geometry",
        "",
        "    public enum Geometry {",
        f"        public static let titlebarHeight: CGFloat = {format_number(geom['titlebarHeight'])}",
        f"        public static let trafficLightCenterY: CGFloat = {format_number(geom['trafficLightCenterY'])}",
        f"        public static let trafficLightSafeLeading: CGFloat = {format_number(geom['trafficLightSafeLeading'])}",
        f"        public static let capsuleHeight: CGFloat = {format_number(geom['capsuleHeight'])}",
        f"        public static let capsuleButtonSize: CGFloat = {format_number(geom['capsuleButtonSize'])}",
        f"        public static let sidebarInset: CGFloat = {format_number(geom['sidebarInset'])}",
        f"        public static let formLabelWidth: CGFloat = {format_number(geom['formLabelWidth'])}",
        f"        public static let formControlHeight: CGFloat = {format_number(geom['formControlHeight'])}",
        "    }",
        "",
        "    // MARK: - Three-Tier Physics Springs",
        "",
        "    public struct SpringPreset: Equatable, Hashable, Sendable {",
        "        public let duration: Double",
        "        public let bounce: Double",
        "        public let stiffness: Double",
        "        public let damping: Double",
        "",
        "        public var animation: Animation {",
        "            .spring(duration: duration, bounce: bounce)",
        "        }",
        "",
        "        public func animation(reduceMotion: Bool) -> Animation? {",
        "            reduceMotion ? nil : animation",
        "        }",
        "    }",
        "",
        "    public enum Springs {",
    ]
    for name in ("snappy", "gentle", "bouncy"):
        s = springs[name]
        lines += [
            f"        public static let {name} = SpringPreset(",
            f"            duration: {format_number(s['swiftui']['duration'])},",
            f"            bounce: {format_number(s['swiftui']['bounce'])},",
            f"            stiffness: {format_number(s['web']['stiffness'])},",
            f"            damping: {format_number(s['web']['damping'])}",
            "        )",
        ]
    lines += [
        "    }",
        "",
        "    public enum Motion {",
        f"        public static let openDuration: Double = {format_number(motion['openMs'] / 1000.0)}",
        f"        public static let closeDuration: Double = {format_number(motion['closeMs'] / 1000.0)}",
        f"        public static let pressScale: CGFloat = {format_number(motion['pressScale'])}",
        f"        public static let errorShakeOffset: CGFloat = {format_number(motion['errorShakePx'])}",
        f"        public static let errorShakeCount: Int = {int(motion['errorShakeCount'])}",
        "    }",
        "",
        "    // MARK: - Selection & Badge Contracts",
        "",
        "    public enum Selection {",
        f"        public static let backgroundOpacity: Double = {format_number(selection['backgroundOpacity'])}",
        f"        public static let accentText: Bool = {'true' if selection['accentText'] else 'false'}",
        f"        public static let indicatorWidth: CGFloat = {format_number(selection['indicatorWidth'])}",
        f"        public static let indicatorCornerRadius: CGFloat = {format_number(selection['indicatorRadius'])}",
        f"        public static let indicatorVerticalInset: CGFloat = {format_number(selection['indicatorVerticalInset'])}",
        f"        public static let fullRowSolidFillForbidden: Bool = {'true' if selection['fullRowSolidFillForbidden'] else 'false'}",
        "    }",
        "",
        "    public enum Badge {",
        f"        public static let exceptionsOnly: Bool = {'true' if badge['exceptionsOnly'] else 'false'}",
        f"        public static let forbiddenForNormalState: Bool = {'true' if badge['forbiddenForNormalState'] else 'false'}",
        f"        public static let forbiddenForCounts: Bool = {'true' if badge['forbiddenForCounts'] else 'false'}",
        "    }",
        "",
        "    // MARK: - Palette Lookup",
        "",
        "    public static func palette(rawPresetID: String, isDark: Bool) -> Palette {",
        "        let preset = PresetID(rawValue: rawPresetID) ?? defaultPresetID",
        "        return palette(for: preset, isDark: isDark)",
        "    }",
        "",
        "    public static func palette(for presetID: PresetID, isDark: Bool) -> Palette {",
        "        switch (presetID, isDark) {",
    ]

    def rgb_ctor(hex_str: str) -> str:
        return f"RGB(hex: {swift_string(hex_str)}, hexValue: {hex_to_uint32_literal(hex_str)})"

    for palette in palettes:
        case_name = swift_case_name(palette["id"])
        for mode in ("light", "dark"):
            is_dark_lit = "true" if mode == "dark" else "false"
            p = palette[mode]
            sem = p["semantic"]
            lines += [
                f"        case (.{case_name}, {is_dark_lit}):",
                "            return Palette(",
                f"                presetID: .{case_name},",
                f"                isDark: {is_dark_lit},",
                f"                canvasRGB: {rgb_ctor(p['canvas'])},",
                f"                surfaceRGB: {rgb_ctor(p['surface'])},",
                f"                elevatedRGB: {rgb_ctor(p['elevated'])},",
                f"                sidebarRGB: {rgb_ctor(p['sidebar'])},",
                f"                titlebarRGB: {rgb_ctor(p['titlebar'])},",
                f"                statusbarRGB: {rgb_ctor(p['statusbar'])},",
                f"                controlRGB: {rgb_ctor(p['control'])},",
                f"                accentRGB: {rgb_ctor(p['accent'])},",
                f"                accentHoverRGB: {rgb_ctor(p['accentHover'])},",
                f"                onAccentRGB: {rgb_ctor(p['onAccent'])},",
                f"                textRGB: {rgb_ctor(p['text'])},",
                f"                textSecondaryRGB: {rgb_ctor(p['textSecondary'])},",
                f"                mutedRGB: {rgb_ctor(p['muted'])},",
                f"                borderBaseRGB: {rgb_ctor(p['borderBase'])},",
                f"                ambientPrimaryRGB: {rgb_ctor(p['ambientPrimary'])},",
                f"                ambientSecondaryRGB: {rgb_ctor(p['ambientSecondary'])},",
                f"                ambientOpacityPrimary: {format_number(p['ambientOpacityPrimary'])},",
                f"                ambientOpacitySecondary: {format_number(p['ambientOpacitySecondary'])},",
                f"                islandBgRGB: {rgb_ctor(p['island']['bg'])},",
                f"                islandBgOpacity: {format_number(p['island']['bgOpacity'])},",
                f"                islandTextRGB: {rgb_ctor(p['island']['text'])},",
                "                semantic: SemanticColors(",
                f"                    success: SemanticColor(fgRGB: {rgb_ctor(sem['success']['fg'])}, bgOpacity: {format_number(sem['success']['bgOpacity'])}, borderOpacity: {format_number(sem['success']['borderOpacity'])}),",
                f"                    warning: SemanticColor(fgRGB: {rgb_ctor(sem['warning']['fg'])}, bgOpacity: {format_number(sem['warning']['bgOpacity'])}, borderOpacity: {format_number(sem['warning']['borderOpacity'])}),",
                f"                    danger: SemanticColor(fgRGB: {rgb_ctor(sem['danger']['fg'])}, bgOpacity: {format_number(sem['danger']['bgOpacity'])}, borderOpacity: {format_number(sem['danger']['borderOpacity'])}),",
                f"                    info: SemanticColor(fgRGB: {rgb_ctor(sem['info']['fg'])}, bgOpacity: {format_number(sem['info']['bgOpacity'])}, borderOpacity: {format_number(sem['info']['borderOpacity'])})",
                "                )",
                "            )",
            ]
    lines += [
        "        }",
        "    }",
        "}",
        "",
    ]
    return "\n".join(lines)


# ---------------------------------------------------------------------------
# Repo Target Auto-Detection & CLI
# ---------------------------------------------------------------------------

def detect_target(repo_root: Path) -> tuple[str, Path]:
    if (repo_root / "src" / "styles").is_dir():
        return ("quick-note", repo_root / "src" / "styles" / "generated-tokens.ts")
    if (repo_root / "mac" / "FrostClick" / "Views").is_dir():
        return ("quick-extensions", repo_root / "mac" / "FrostClick" / "Views" / "GeneratedQuickSuiteTokens.swift")
    if (repo_root / "QuickZipApp" / "Views").is_dir():
        return ("quick-zip", repo_root / "QuickZipApp" / "Views" / "GeneratedQuickSuiteTokens.swift")
    raise RuntimeError(f"Could not detect Quick Suite repository layout under {repo_root}")


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Validate Quick Suite design tokens (WCAG + physics) and generate platform files."
    )
    parser.add_argument(
        "--check",
        action="store_true",
        help="Validate design-tokens.json and verify generated file matches disk without writing.",
    )
    parser.add_argument(
        "--repo-root",
        type=Path,
        default=None,
        help="Override repository root directory (defaults to parent of scripts/).",
    )
    args = parser.parse_args()

    repo_root = (args.repo_root or Path(__file__).resolve().parent.parent).resolve()
    tokens_path = repo_root / "design-tokens" / "design-tokens.json"
    if not tokens_path.is_file():
        print(f"ERROR: Missing single-source token file: {tokens_path}", file=sys.stderr)
        return 1

    with tokens_path.open("r", encoding="utf-8") as fh:
        data = json.load(fh)

    errors, stats = validate_tokens(data)
    if errors:
        print("DESIGN TOKEN VALIDATION FAILED:", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    target_name, out_path = detect_target(repo_root)
    rendered = generate_typescript(data) if target_name == "quick-note" else generate_swift(data)

    if args.check:
        if not out_path.is_file():
            print(f"CHECK FAILED: Generated file missing: {out_path}", file=sys.stderr)
            return 1
        existing = out_path.read_text(encoding="utf-8")
        if existing != rendered:
            print(
                f"CHECK FAILED: {out_path} is out of sync with {tokens_path}. "
                "Run `python3 scripts/generate_design_tokens.py` to update.",
                file=sys.stderr,
            )
            return 1
        print(
            f"OK [{target_name}] {stats['contrastChecks']} WCAG checks passed "
            f"(min primary={stats['minPrimaryTextContrast']:.2f}:1 AAA, "
            f"min accent={stats['minAccentContrast']:.2f}:1 AA, "
            f"min semantic={stats['minSemanticContrast']:.2f}:1 AA); "
            f"{out_path.relative_to(repo_root)} is up to date."
        )
        return 0

    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(rendered, encoding="utf-8")
    print(
        f"GENERATED [{target_name}] {out_path.relative_to(repo_root)} "
        f"({stats['contrastChecks']} WCAG checks passed: "
        f"min primary={stats['minPrimaryTextContrast']:.2f}:1, "
        f"min accent={stats['minAccentContrast']:.2f}:1, "
        f"min semantic={stats['minSemanticContrast']:.2f}:1)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
