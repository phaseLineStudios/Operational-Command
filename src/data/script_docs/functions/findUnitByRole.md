## What it does

Gives back the first of the player's units whose **role** matches, as a [[Unit]], or `null`
when the player has none. Handy when you do not know the callsign the player gave a unit, but
know what kind it is.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| role | text | the unit's role: `"INF"`, `"MECH"`, `"ARMOR"`, `"AT"`, `"ENG"`, `"RECON"`, `"MORTAR"`, `"LOGI"` or `"SUPPORT"` |

## Examples

### Example 1: the engineers speak

```
let engineers = findUnitByRole("ENG")
if (engineers != null) {
    engineers.say("Engineers here. The bridge will take ten minutes.")
}
```

## Notes

- Roles are written in capitals.
- Only the player's units are searched.

## See also

[[unit]], [[Unit]]
