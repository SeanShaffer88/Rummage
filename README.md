<p align="center"><img src="Rummage/Media/Logo.png" width="180" alt="Rummage logo"></p>

<h1 align="center">Rummage</h1>
<p align="center"><strong>Search and sort your bags and bank in one list for WoW: Forever.</strong></p>

<div align="center">

[English](README.md) · [Español](docs/i18n/README.es.md) · [Français](docs/i18n/README.fr.md) · [Deutsch](docs/i18n/README.de.md) · [Italiano](docs/i18n/README.it.md) · [Português (Brasil)](docs/i18n/README.pt-BR.md) · [Polski](docs/i18n/README.pl.md) · [日本語](docs/i18n/README.ja.md) · [简体中文](docs/i18n/README.zh-Hans.md)

[![Release](https://img.shields.io/github/v/release/SeanShaffer88/Rummage?label=release)](https://github.com/SeanShaffer88/Rummage/releases/tag/v1.30.4) · [![Checks](https://github.com/SeanShaffer88/Rummage/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/SeanShaffer88/Rummage/actions/workflows/ci.yml) · [![Game](https://img.shields.io/badge/WoW-Forever%201.60.1-blue)](Rummage/README.md) · [![License](https://img.shields.io/badge/license-GPL--3.0--or--later-blue)](LICENSE)

[Download ZIP](https://github.com/SeanShaffer88/Rummage/releases/download/v1.30.4/Rummage-1.30.4-forever.zip) · [Release notes](https://github.com/SeanShaffer88/Rummage/releases/tag/v1.30.4) · [SHA-256](https://github.com/SeanShaffer88/Rummage/releases/download/v1.30.4/SHA256SUMS.txt)

</div>

**Current release: 1.30.4.** Version 1.30.4 repairs damaged daily gold history and makes tooltip searches wait for text that has not loaded. Reviewed against Forever build 71427, interface 16001; this is not a claim of new live-client validation. Do not install beside SNRN’s same-folder Rummage (Smart Consumables). Use the Forever ZIP.

The localized quick guides are machine-assisted and await native-language review. They do not imply a localized addon interface. The English documentation remains the detailed reference.

Search and sort your bags and bank in a single list in WoW: Forever.

**On this page:** [Start here](#start-here) · [Guide](#help-and-reference)

## Start here

Download Malikor’s bags and bank add-on. Do not install it alongside SNRN’s Rummage (Smart Consumables): they use the same add-on folder.

[Downloads](https://github.com/SeanShaffer88/Rummage/releases)

## Install

- **CurseForge** (recommended): [Rummage on CurseForge](https://www.curseforge.com/wow/addons/rummage) — pick the file for game version 1.60.1 (WoW Forever), or install and update it with a manager such as Addons-Forever, instawow or LemonUp.
- **Manually from GitHub**: download the latest `Rummage-*-forever.zip` from
  [GitHub Releases](https://github.com/SeanShaffer88/Rummage/releases), extract
  the `Rummage` folder into the `Interface\AddOns\` directory of the WoW
  Forever client you actually launch, then `/reload`. The final path should
  contain `Interface\AddOns\Rummage\Rummage.toc`.

## Report a problem

Use the [private addon report form](https://docs.google.com/forms/d/e/1FAIpQLSfeHzK6NKPWhZCea_btH4C5gKUP1xcdn_A663bj12ypCH6cow/viewform).
Enter the addon name and describe what happened. No sign-in or email is required.
Do not include character names, chat or inventory lists.

## Help and reference

<details>
<summary>Usage and troubleshooting</summary>

## TL;DR

**Everything you own, in one sortable table — for WoW Forever.** By Malikor.
Bags, bank, guild bank and every alt's inventory in a single list view with a
real search language and one-click junk selling. Bagnon, BetterBags and
AdiBags show you a grid of icons; Rummage shows you your inventory.

## Why Rummage

- **One list, not a grid.** Every item in one sortable table: full name, item
  level, vendor and auction value, when you found it. Only Sorted offers a
  list view too — Rummage's search and junk tools go further.
- **Find anything instantly.** A query language with `ilvl>20`, `q>=uncommon`,
  `ah>50s`, `#fav`, AND / OR / NOT, plus custom categories you build from
  searches or by dropping items onto them.
- **Every character, one search.** Bags, bank, mail and gold of all your alts,
  cached and searchable from anywhere, with tooltips showing counts on every
  character.
- **Junk sells itself — safely.** Grey items plus your own rules, one click to
  sell, with confirmations, a sale log and one-click buyback.

## Also included

- Grid view, category sections and saved searches; controller (gamepad)
  navigation; upgrade popups with one-click equip.
- Profiles and one-string export/import of your whole setup.
- Optional integrations: Auctionator, TSM, Pawn, CanIMogIt, Scrap, Syndicator;
  themes for ElvUI, Tukui, NDui, GW2_UI and EllesmereUI.

The full feature list is in [Rummage/FEATURES.md](Rummage/FEATURES.md), the
player guide in [Rummage/README.md](Rummage/README.md), and what changed in
[Rummage/CHANGELOG.md](Rummage/CHANGELOG.md).

## Screenshots

Existing reference screenshots illustrate the themes and settings; they are not claimed as new v1.30.4 captures.

<table>
<tr><th>List view — Forever (Blizzard) theme</th><th>List view — ElvUI theme</th></tr>
<tr>
<td><img src="screenshots/list-view-items.jpg" alt="Rummage Bags window in the Forever theme" width="400"></td>
<td><img src="screenshots/list-view-blue-theme.jpg" alt="Rummage Bags window in the ElvUI theme" width="400"></td>
</tr>
<tr><th>List view — Midnight Bronze theme</th><th>List view — Parchment theme</th></tr>
<tr>
<td><img src="screenshots/list-view-midnight.jpg" alt="Rummage Bags window in the Midnight Bronze theme" width="400"></td>
<td><img src="screenshots/list-view-parchment.jpg" alt="Rummage Bags window in the Parchment theme" width="400"></td>
</tr>
<tr><th>Settings — General</th><th>Settings — Appearance</th></tr>
<tr>
<td><img src="screenshots/settings-general.jpg" alt="Rummage General settings" width="400"></td>
<td><img src="screenshots/settings-window.jpg" alt="Rummage Appearance settings" width="400"></td>
</tr>
<tr><th>Settings — Items &amp; Junk</th><th>Settings — Columns</th></tr>
<tr>
<td><img src="screenshots/settings-items.jpg" alt="Rummage Items and Junk settings" width="400"></td>
<td><img src="screenshots/settings-columns.jpg" alt="Rummage Columns settings" width="400"></td>
</tr>
</table>

## Layout

| Path | What it is |
| --- | --- |
| `Rummage/` | The addon: Lua sources, `Rummage.toc`, `Media/`, plus its README, FEATURES, DESCRIPTION and CHANGELOG |
| `screenshots/` | README gallery images, kept outside the addon package |

## License

Copyright © 2026 Malikor. Released under the GNU General Public
License v3.0 or later — see `LICENSE`.

</details>
