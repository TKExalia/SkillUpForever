# Fork changelog

## DE v10
- Imported original 1.22.3 distribution and cumulative DE v1–v10 modifications as separate commits.
- Expected disenchant value, highest-value resale selection, profit sorting and comparison displays.
- Recipe row valuation suffixes, profitable-only filter, optional skill-up percentage and suppression of 100% chance.
- Missing valuation display and profit-priority layout changes.

These describe the intended changes; in-game verification remains outstanding. Original upstream changelog is retained as UPSTREAM_CHANGELOG.md.

## Unreleased
- Refresh recipe valuations when asynchronous disenchant item data arrives, even if the vendor price is unchanged. Clear pending requests on completion so failed requests can be retried.

- Flatten repository for direct Git installation; retain the SkillUpForever/ directory inside packaged ZIPs.

## DE v11
- Show per-craft profit on supplemental unlearned recipe rows, prioritizing profit over learning-source text when space is limited.
- Add unlearned profit sort and bump displayed fork version.
- User verified unlearned profit display and sorting in-game.

## DE v12
- Add cheapest skill-up sorting for unlearned recipes and matching row valuation.

## DE v13
- Add highest vendor or disenchant valuation option, excluding direct auction resale.

## DE v14
- Add Show 100% skill-up chance checkbox, disabled by default.

## DE v15
- Prioritize full chance and profit text over long recipe names.

## DE v16
- Add profession window settings shortcut and Filter menu settings entry.

## DE v17
- Add hide unlearned recipes below current skill filter.

## DE v18
- Replace lower-skill unlearned filter with above-current-skill filter, per user clarification. New setting defaults off; unknown requirements retained. In-game verification pending.

## DE v19
- Fix detail profit formatting: RoundMoney expects nonnegative magnitude; preserve raw profit sign before rounding. Client verification pending.

## DE v20
- Supplemental unlearned recipes honor native Have Materials filter via reagent counts including bank; unknown schematics excluded when active. Existing search, skill-up and item-level filters retained. Client API and refresh verification pending.

## DE v21
- Add session-only passive protected-action event capture and copyable /skillup debug (alias /suf debug) report, with recent bank, bag and profession events. Event-handler stack is not necessarily original taint source. Client verification pending.

## DE v22
- Add opt-in native recipe list isolation mode (/suf banksafe on|off; reload after changing). Skips custom provider replacement while retaining row decoration and price calculations. Diagnostic report includes mode. This isolates the documented upstream ItemContextChanged taint path, not a confirmed fix. Client testing pending.

## DE v23
- Unlearned recipe preview offers Search recipe at the auction house when a source item ID is known. Uses existing Auctionator exact search or native search-box setter; never buys. Learned reagent search unchanged. In-game testing pending.

## DE v24
- Save SkillUp preferences, route targets and tracked professions per character using native character SavedVariables. Each character copies the old account preferences on first load; subsequent changes are isolated. Account observations, existing character-keyed recipe/route data and shared ForeverCore tracker layout remain intact. Fully restart the client after updating the TOC; in-game verification pending.

## DE v25
- Defer recipe provider replacement until after Blizzard's native reassignment/event stack unwinds, coalescing refreshes without disabling custom sorting, filters or supplemental recipes. Guard replacement against synchronous recursion and reset the guard on errors. Add a separate recipe-list activity history to /suf debug and report the actual TOC version. Candidate taint mitigation only; client verification pending.

## DE v26
- Reduce recipe list flicker on native refreshes (including vendor purchases): apply queued sorting in a one-shot addon-owned OnUpdate before UI rendering rather than a zero-delay timer. Keep the native provider when its row tree already matches the requested view, avoiding unnecessary selection resets; compare row depth as well as order. Custom sort and filters remain active. Mocked refresh tests pass; visual and taint behavior still require client verification.

## DE v27
- Port upstream 1.23.0+ native-row sorting beta from cjber/skillup-forever 1.24.0 (commit 3a495fa65288e8e0afd10a8734fd12f500bf61ba), enabled by default per character. Custom sorting and filtering reposition native recipe rows rather than replacing the shared ScrollBox provider. Preserve fork-only profit, material and skill filters, supplemental preview price/chance and recipe AH search. Expand categories for sorting; native-row layout has the upstream 999-row realization limit. Opt out through settings and reload if the beta has layout issues (legacy replacement can still taint bags). Full client restart required for the new TOC file. In-game verification pending.
- Local Lua checks: native row layout simulation (sorting by anchors with unchanged provider, restoration), shared plan and callback routing, character settings migration, and syntax checks pass. Client behavior remains unverified.

## DE v28
- Fix startup regression from DE v27: update the generated ForeverCore runner's expected chunk count to 56 after adding RecipeRows.lua. Add a manifest regression test so a TOC file addition cannot silently mark a complete installation incomplete. Keep the native-row layout and character-specific settings unchanged.

## DE v29
- Keep normal disenchant estimates and existing resale selections unchanged. Add an opt-in Salvager-only valuation and two highest-value selections that include Salvager DE (DS).
- Show a separate experimental Salvager estimate in recipe comparisons and Disenchant Buddy item tooltips. Apply +0.5 expected units to dust/essence outcomes only; shards/crystals unchanged, no Salvager cost deducted.
- Use SkillUpForever's existing net auction pricing for recipe resale and Buddy's gross material pricing for the item tooltip. Missing material prices remain unknown.

## DE v30
- Use one-character resale markers: S for disenchant with Salvager, R for regional sale average. Normal disenchant remains D. Valuation logic and stored settings are unchanged.

## DE v31
- Prefer the normal disenchant source (D) when normal and Salvager estimated values tie, including the Salvager-only selection. S marks only a higher estimated value. No formula or settings changes.

## DE v32
- Cheapest skill-up sort keeps recipes with a known expected cost per skill-up first, then orders recipes without a skill-up estimate by per-craft profitability (unknown prices last). At a profession cap this becomes profit order without changing the saved sort mode. Apply the same fallback to unlearned recipe price labels. In-game verification pending.

## DE v33
- Exclude Bind on Pickup output disenchant and Salvager resale values unless this character knows Disenchant (spell 13262). Tradeable output can still be valued for disenchanting on an alt. Exclude Auction House and regional sale estimates for BoP outputs, even if a price addon has stale quotes. Wait for binding data and reprice on item-data arrival; invalidate on changes to Disenchant knowledge. Suppress the fork's extra Salvager item-tooltip estimate for BoP items on non-enchanters. In-game verification pending.

## DE v34
- Defer native-row initialization decoration, selection reveal and scroll layout to the coalesced addon-owned next-frame pass. Resolve recycled rows against their current native nodes and defer parked-row decoration until visible; retain the native provider and custom sorting/filter settings.
- Keep the selected custom sort on a failed list build and record the error in the diagnostics instead of switching the saved sort to Blizzard order.
- Coalesce output binding and vendor-price item requests; a successful item-data notification only invalidates binding-dependent resale values once binding data is readable.
- Repair the Salvager test fixture for DE33's binding-aware valuation, expand native layout and item-data regression coverage, and run the Lua regression suite before packaging on CI. Candidate taint/flicker mitigation; in-game verification pending.

## DE v35
- Hover over Create All to see its estimated total crafting time and the number of crafts. Use the native page's craftable count and the recipe spell's cast time, not the number of items produced. The tooltip reads on hover and leaves the native craft action and error tooltip untouched. Times exclude delays and interruptions; in-game verification pending.

## DE v36
- Apply the native Slots filter to supplemental unlearned recipes as well as native recipe rows. Match the crafted output's equipment location against the checked slot names, including common multi-slot/alternate equipment types and non-equippable created items. Unknown output slots are excluded while filtered and retried when item data arrives; Check All restores the unrestricted list. In-game verification pending.

## DE v37
- Preserve supplemental recipe source metadata when opening the read-only preview. Show bundled requirements and actual native source text together, with known catalogue trainer/vendor names and locations, quests and drops; use bundled pattern/merchant/world-drop evidence when the catalogue is not available. Show unknown explicitly and provider guidance when applicable. Use the same source details on unlearned row hover, while retaining the compact profit-priority list labels. Search recipe at the auction house also accepts a catalogue-only recipe item ID.
- Restore standard item-tooltip and modified-item-click interoperability on addon-owned output/reagent icons and names. Expose real item IDs and cached hyperlinks, use GameTooltip with item-ID fallback while uncached, refresh the owned tooltip on data arrival or item change, and clear reused row metadata. Delegate clicks with a real link to HandleModifiedItemClick as the native profession output does; no native recipe selection, allocation, craft or item-use action is added.
- All eight Lua regression scripts pass locally, including source fallback, delayed names/links, tooltip ownership, reused item rows and click dispatch. In-game testing remains required for addon-specific hooks and taint, and available source locations depend on the client/bundled data and installed catalogue providers.

## DE v38
- Use optional ForeverDB for unlearned recipe source details (the same database used by LootTracker), preferring its documented schema-1 API for recipe, pattern, trainer, vendor, quest, NPC, object and item-drop data. Also support the documented pre-API 2026.12.06.78 raw tables for sources of an already-known pattern and names/locations of bundled trainers. Use map coordinates where supplied; with the current API, convert world positions where the client supports them. Never bundle or modify the database; load on demand once, outside combat, if needed.
- Keep existing native, bundled and QuestieDB/AtlasLoot evidence as fallback; remove the Install QuestieDB/AtlasLoot prompt from the unlearned preview and row tooltip. Source-only integration: neither LootTracker nor SkillUpForever profitability, routing, filters, or sorting rules are changed. Older database releases without the recipe index cannot discover a new pattern-to-spell relation on their own.
- All nine Lua regression scripts pass locally, including current/legacy ForeverDB, known patterns, faction-aware trainer naming, vendor/quest/NPC/object/container sources, map conversion, missing/unsupported databases and deferred loading. Added one TOC chunk and updated the runner count; fully restart the client after pulling. In-game validation pending.

## DE v39
- Add independent, per-character options in SkillUp Forever settings > Recipe rows: “Color recipe names by item rarity” and “Show crafted item icons on recipe rows”. Both default off. Use the actual crafted output, not the recipe scroll or spell icon; common items keep their normal learned/unlearned text color.
- Share the visual treatment between native learned rows and supplemental unlearned rows. Keep the existing skill arrows, craftable count, profit/chance text and custom list behavior; the optional 14px icon plus 4px gap reduces the space available to the name. Restore native label anchoring and color when disabled or when a recycled row has no matching data. Refresh on requested item-data arrival; unknown outputs retain normal appearance.
- All ten regression scripts pass locally, including settings isolation, independent toggles, native hover, recycled rows, delayed item data, and native/supplemental name fitting. In-game verification pending.
