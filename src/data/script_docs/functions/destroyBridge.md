## What it does

Destroys the bridges near a position, as if they were blown: a road loses its stretch over the
water (the rest of the road stays), a bridge built by engineers goes whole. Units then have to
find another crossing, or engineers have to build one. The map on the table is redrawn.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| position | [[Position]] | a point on or near the bridge; bridges within 60 m of it go |

## Examples

### Example 1: the bridge is down when the lane starts

```
function onTriggerActivated(trigger) {
    if (trigger.id == "lane5") {
        destroyBridge(pos(1850, 1420))
        radio("Sabre 6, the Sinn bridge is down. Get FOXTROT to put a bridge across.")
    }
}
```

## Notes

- It gives back true if there was a bridge to destroy, false if there was none.
- Engineers can blow bridges too, when the player orders a demolition.

## See also

[[bridgesBuilt]], [[pos]]
