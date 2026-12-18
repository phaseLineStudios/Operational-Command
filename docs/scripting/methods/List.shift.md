# List.shift()

*[List](../objects/List.md) method*

Take the first item off.

## How to write it

```syntax
list.shift()
```

**Gives back:** the item, or null

## What it does

Takes the first item off the list and gives it back. On an empty list it gives back `null`. Good for working through a queue in order.

## Examples

### Example 1: messages one by one

```
let messages = ["Stand by.", "Shot, over.", "Splash, over."]
while (messages.length > 0) {
    radio(messages.shift())
    sleep(10)
}
```

- Each round takes the first message off the list and says it, until the list is empty.

## See also

[List.unshift()](../methods/List.unshift.md), [List.pop()](../methods/List.pop.md)