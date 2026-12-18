# Cheat sheet

Everything about the language on one page.

## Values

| Write | Is |
|---|---|
| `42`, `3.5`, `-1` | numbers |
| `"text"` or `'text'` | text |
| `true`, `false` | yes / no |
| `null` | nothing |
| `[1, 2, 3]` | a list ([List](../objects/List.md)) |
| `{name: "Alpha", men: 30}` | an object you make |
| `pos(1200, 800)` | a map position ([Position](../objects/Position.md)) |

## Variables

| Write | Does |
|---|---|
| `let x = 5` | make a variable |
| `const X = 5` | make one that never changes |
| `x = 6` | change it |
| `x += 2`, `x -= 2`, `x *= 2`, `x /= 2` | change it by an amount |
| `x++`, `x--` | add or take one |

## Operators

| Write | Means |
|---|---|
| `+ - * / %` | add (or join text), subtract, multiply, divide, remainder |
| `**` | to the power: `2 ** 3` is 8 |
| `== !=` | same / different (`===` and `!==` mean the same) |
| `< > <= >=` | less / more / less or same / more or same |
| `&& \|\| !` | and / or / not |
| `a ? b : c` | b if a is true, c if not |
| `"key" in object` | true if the object (or list) has it |

## Blocks

```syntax
if (condition) { ... } else if (other) { ... } else { ... }
while (condition) { ... }
for (let i = 0; i < 10; i++) { ... }
for (let item of list) { ... }
for (let key in object) { ... }
break       continue
function name(a, b = 1) { ... return value }
```

## Comments

```
// to the end of the line
/* several
   lines */
```

## True and false

These count as false: `false`, `0`, `""` (empty text) and `null`. Everything else counts as
true, so `if (unit("ZULU"))` is a quick way to ask *does Zulu exist?*