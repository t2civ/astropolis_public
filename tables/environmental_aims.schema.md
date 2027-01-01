# Schema for environmental_aims.tsv

The most a government wants its own to give the strata of a resource in a year, less what they take back, as the game begins (`ENVIRONMENT_MODEL.md`, "What people do to it"). Its AI moves its environmental charge on the resource by how far they stand past the aim. A resource with no row here keeps the charge it began with, none.

## Fields

- name (1st column) — Aim name per data table instructions.
- player — Whose aim it is (`players.tsv`), a polity.
- resource — What it is about (`resources.tsv`).
- level — Where the aim starts, as a share of what its own gave off in the first year the government read. Below 0, they are to take back more than they give off.
- change — How much the aim falls a year, as a share of itself.
- worth — What the government would give to have it met, as a share of what its nation makes in a year (> 0). It bounds the charge.

## Notes

1. The rows are what each had pledged for its carbon dioxide by 2025 or 2030 as the game begins, from recall. China had pledged no fall, only that it would stop rising, and India none, so neither has a row for it.
2. Sulfur dioxide's are from recall too: every government is held to what its own gave off as the game began, and those whose laws were cutting it in 2015 to less each year.
