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
