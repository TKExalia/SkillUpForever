# Development checkpoint

Baseline: upstream distribution 1.22.3 (`upstream-1.22.3`). Fork snapshot: `de-v10`. Preserve upstream credits, license, bundled libraries and data. Keep changes focused; update this checkpoint and fork changelog with each development batch.

Next: audit valuation consistency across recipe list, sorting, tooltips and crafting panel; verify missing prices, quantity handling, auction fees and Disenchant Buddy integration. Test profitable-only filter, source suffixes and skill-up visibility in-game. Do not claim runtime verification from static checks. Prefer autonomous work until a user decision or in-game test is required.

Upstream updates: import into a separate branch, compare against the baseline and merge selectively. Do not overwrite fork changes. Package tracked root files under a SkillUpForever/ ZIP prefix, excluding .github. The workflow produces a downloadable Actions artifact; it does not publish releases automatically.

## Latest checkpoint
- Initial packaging workflow succeeded (run 49092689722).
- Fixed a missing refresh on asynchronous DE item data in commit d2a250e. Runtime verification pending: open a profession with uncached equipment, check that DE values populate without reopening the window, and compare list, tooltip and detail pane. Remaining audit: price invalidation, sorting/filter consistency and automated tests.

- Repository flattened for direct cloning into AddOns; original README and changelog preserved under UPSTREAM_ names.

## Future enhancement
- Show estimated per-craft profit on unlearned recipe rows using the same valuation, sorting, profitable-only filtering and missing-price rules as learned recipes. Preserve learned/unlearned distinction; verify available schematic data and existing preview behavior before changing implementation.

## DE v11 verification
- User confirmed addon loads from Git clone and unlearned recipe profit display and profit sorting work in-game. Preview click and asynchronous DE refresh not explicitly verified.

## DE v12
- Add cheapest skill-up ordering for unlearned recipes using existing expected net cost per skill-up; display matching amount when selected. Missing estimates sort last. In-game test pending. DE v11 profit sorting verification withdrawn: user reported ordering did not appear to change; separate unlearned sort setting may explain it.

## DE v13
- Add noauction resale mode: highest known vendor or disenchant value, excluding direct auction sale of crafted output. Reagent and disenchant material pricing unchanged. Shared net-cost path applies to both sorting modes and filters. In-game verification pending.

## DE v14
- Add optional 100% skill-up row display, off by default, subordinate to showRowChance. Supplemental unlearned price rows also display chance when available. In-game verification pending.

## DE v15
- Reserve space for full row chance and profit before sizing recipe name; fall back to short value when fewer than 40 pixels remain for name. In-game truncation verification pending.

## DE v16
- Add addon-owned settings shortcut at crafting page top right and Filter menu fallback, using existing combat-aware OpenSettings. Placement, texture and click behavior require in-game verification.

## DE v17
- Optional filter hides unlearned recipes with known required skill strictly below current base profession skill. Unknown thresholds retained; learned rows unchanged. In-game verification pending.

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

## DE v29 — Arcane Salvager evidence and separate valuation
- Hypothesis, not a confirmed game rule: unchanged outcome probabilities, +0.5 expected units conditional on dust or essence, no change to shards or crystals. Do not change the normal DE baseline or silently fit the hypothesis from a small sample.
- Initial research snapshot (19 Dec 2026): LootTracker had 132 attributed disenchant observations, 124 boosted and 8 normal. Among boosted observations, 118 were dust/essence and 6 shards. Observed aggregate quantity 336 vs 265.5 expected using Buddy's normal conditional quantities for observed outcomes: excess 70.5 / 118 = +0.597 per eligible outcome. This is a rough conditional mean comparison, not proof of a 50% extra-item roll. It assumes the Buddy base quantities are correct.
- Future research: retain LootTracker's raw account-wide disenchant observations with source item ID, buff status, materials/quantity and timestamp. Use only confirmed boosted, correctly attributed samples for the boosted estimate; exclude unknown or ambiguous observations. Compare conditional means and distributions by material, item level and armor/weapon category, record sample size and uncertainty, and check that outcome probabilities remain compatible with Buddy's table. Separate material tiers and patches if appropriate. Use future SavedVariables exports cumulatively without counting repeated observations from overlapping exports. Normal samples are not required for this comparison. Do not factor the consumable's price into average disenchant value.
- Existing LootTracker event capture supplies the data; no LootTracker code change needed. The SkillUpForever model does not auto-adjust itself based on observed samples. Revisit the provisional +0.5 constant after sufficient additional evidence.
- In-game verification pending: confirm the ordinary Buddy average and separate gross Salvager line on eligible item tooltips, and verify normal/Salvager recipe selections, suffixes, craft totals, sorting and missing-price handling.

## DE v30
- Change display-only resale suffixes from DS to S (Salvager) and S to R (regional sale). Preserve V/A/D and all valuation modes and settings. Verify the new markers on profession rows in-game.

## DE v31
- Normal DE wins an equal-copper tie with Salvager in all resale modes. Test shard-only, crystal-only, and rounded equal estimates alongside boosted outcomes; in-game verification pending. Vendor/auction tie priorities remain unchanged.

## DE v32
- Cheapest skill-up sort keeps recipes with a known expected cost per skill-up first, then orders recipes without a skill-up estimate by per-craft profitability (unknown prices last). At a profession cap this becomes profit order without changing the saved sort mode. Apply the same fallback to unlearned recipe price labels. In-game verification pending.

## DE v33
- Exclude Bind on Pickup output disenchant and Salvager resale values unless this character knows Disenchant (spell 13262). Tradeable output can still be valued for disenchanting on an alt. Exclude Auction House and regional sale estimates for BoP outputs, even if a price addon has stale quotes. Wait for binding data and reprice on item-data arrival; invalidate on changes to Disenchant knowledge. Suppress the fork's extra Salvager item-tooltip estimate for BoP items on non-enchanters. In-game verification pending.

## DE v34
- Keep the custom list enabled. Native-row initialization marks the frame dirty and the existing next-frame driver decorates its current node only after layout settles. Selection reveal and scrolling use that same driver rather than measuring/moving rows inside native callbacks. A failed plan preserves the requested sort; no automatic switch to Blizzard ordering. Existing diagnostic/legacy settings have not been changed.
- DE33 introduced an additional item-data dependency for output binding. Share the pending request with vendor sell-price discovery, and do not invalidate prices merely because a load event claims success if binding is still missing. Recheck on later valuation; missing data never assumes tradeability.
- All six regression scripts passed locally (LuaTeX's texlua runtime); CI now runs the suite under Lua 5.1 before packaging. New mocks cover deferred native initialization, recycled frame/node mapping, selection reveal, coalescing scroll and provider refresh, parked rows, unchanged sort preference on failure, shared item requests and incomplete binding notifications.
- Client verification is required before claiming taint or visual flicker fixed: update to DE34 and reload; keep Sort the game's own rows (beta) enabled and Native recipe list (taint diagnostic) disabled. Use Cheapest skill-up, toggle profitable-only and unlearned recipes, scroll and select recipes, buy reagents with the profession window open, then open/close the bank, learn a recipe and use an item. If blocked, copy /suf debug immediately before reloading. For remaining flicker report whether it happens idle, when buying, when accessing the bank or when changing the list. Verify DE33's BoP estimates on a non-enchanter and an enchanter as well.

## DE v35
- Attach a passive addon-owned hover tooltip to Create All. Forever's Blizzard_ProfessionsCrafting.lua calls the page's GetCraftableCount() for the Create All label and the count passed to CreateInternal; C_Spell.GetSpellInfo(recipeID).castTime gives milliseconds. Multiply count by the cast time, round the batch up to whole seconds and display hours/minutes/seconds, without assuming that missing/instant spell data or an unreadable count is a duration. Do not write to the native button or hook its click path. Skip disabled/hidden buttons and the unlearned preview.
- All seven regression scripts pass locally. The new test covers 40 x 45s, multi-hour batches, current count and selected recipe, fractional cast time, invalid/secret data, disabled/hidden buttons, preview, tooltip cleanup and duplicate attachment. In-game verification pending: hover Create All with materials available, compare the estimate to the actual batch (e.g. 40 crafts at 45s should show 30m 00s), and confirm it updates on a new hover after the count changes. The estimate excludes delays or interruptions; no countdown is started.

## DE v36
- The native Forever slot menu enumerates GetAllFilterableInventorySlotsCount(), GetFilterableInventorySlotName(index) and IsInventorySlotFiltered(index); the checkbox is checked when the latter is false. Supplemental recipes bypass the native provider, so mirror that state in the shared PlanRecipeList path without changing native filters or replacing the provider. Classify by the crafted item's GetItemInfoInstant equip location, falling back to GetItemInfo and deferred data loading. Unchecked-all excludes every supplemental recipe; checked-all needs no classification. Use localized global slot names and English aliases; generic one-hand weapons are eligible for either hand. Unclassifiable outputs (including recipes without item data) are excluded while a slot restriction is active. Exact native weapon/category grouping and localized labels require in-game verification.
- All seven regression scripts pass locally, including additional tests for head-only, multiple slots, unchecked/check all, robes, shields, weapon slots, created items, current locale names, combined search/skill filters and delayed item data. Verify Blacksmithing head only as reported, then other slots and Check All. Custom sorting and other filters remain intact.

## DE v37
- Reported: some unlearned recipes lack a source; item icons/links behave differently from learned recipes. The unlearned preview previously used a private tooltip, disabled its child icon's mouse handling, and offered no standard item-link click. It also ignored native source text whenever the bundle supplied a generic source.
- The preview stays separate from the native schematic transaction. It now preserves supplemental metadata, shares source display logic with row hover and uses actual native text, catalogue and bundled evidence. Detailed display is limited to five named vendor/quest/drop entries per recipe (plus world drop and trainer where applicable); no guessed location is supplied. Missing data may still limit source detail. Normal item hover and link clicks run only on addon-owned preview widgets, with the shared GameTooltip item pipeline and HandleModifiedItemClick; no craft or native selection hooks added.
- Test DE37 in-game: select a trainer recipe and a vendor/drop/quest recipe; compare detailed source to the row hover, including a narrow row with profit text; try shift-click into chat, Ctrl-click equipment and any item-addon's normal actions on both output/reagent icons and names. Switch between recipes and verify no stale tooltip. Search recipe in the AH if the pattern is known. Retest DE34 bank/taint and list flicker, DE35 Create All estimate, and DE36 slot filter. Report recipe names and affected addon/action if source or interop is still wrong; /suf debug immediately for protected-action errors.

## DE v38
- User requested use of the installed ForeverDB instead of the DE37 QuestieDB installation prompt. Verified the public ForeverDB API and raw schema at foreverfraddons/forever-db (current API.md and 2026.12.06.78, commit 78429bdf0cd2c5d45f2a1123318c4a9fa6cf197b). Add an optional adapter for the learning-source display only. New API maps spell IDs to pattern items and trainer NPCs; the pre-API build can resolve the source of an already-known pattern and names/map spots of bundled trainer IDs. The old build does not have the documented recipe API; update ForeverDB for the richer indexing and world-coordinate API. No data copied into the repo and no LootTracker changes.
- Verify with the installed ForeverDB: fully exit and restart the game after pulling (new TOC chunk), select unlearned trainer, vendor and drop recipes, and compare names/zone coordinates with the actual game. Check a pattern with no source in the bundle on a recent ForeverDB version. No dependency prompt should appear in the preview or row tooltip, even without ForeverDB. Locations and drop evidence are limited to database coverage, and current source display is not a replacement for route/navigation providers. Recheck bank taint and item-icon interactions.

## DE v39
- User preferred disabling Ellesmere's Profession Crafting customization rather than changing the native/custom list path for compatibility. Add two optional SkillUp visuals, both disabled by default per character: crafted-item rarity tint on recipe names (common retains original color) and a 14px crafted-item icon before the name. Share the output lookup and visual state across native and addon-owned unlearned rows; use the existing deferred decoration and coalesced item-data request/event pipeline, with no new secure action hooks or provider changes. No change to LootTracker or EllesmereUI.
- Verify in-game with Ellesmere Profession Crafting disabled: enable each setting separately and together from SkillUp Forever settings > Recipe rows. Test green/blue crafts and common or non-item recipes, learned and unlearned rows, long names, narrow rows, craftable counts, hover and scrolling/recycling. Confirm profit/counts do not overlap and disabling both restores the original row appearance. Check a second character retains the off defaults, and retest bank taint/flicker; no live-client verification has been performed.
