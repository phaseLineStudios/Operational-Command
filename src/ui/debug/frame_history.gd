class_name FrameHistory
extends RefCounted
## The last [constant SIZE] values of one frame measure (milliseconds or FPS), with their
## average, best and worst.

## Frames kept.
const SIZE := 150

## Oldest first.
var values: Array[float] = []


## Add this frame's [param value], dropping the oldest past [constant SIZE].
func push(value: float) -> void:
	values.append(value)
	if values.size() > SIZE:
		values.pop_front()


## The newest value; 0 when empty.
func last() -> float:
	return values[-1] if values else 0.0


## The average; 0 when empty.
func average() -> float:
	if values.is_empty():
		return 0.0
	var total := 0.0
	for v in values:
		total += v
	return total / values.size()


## The smallest value; 0 when empty.
func lowest() -> float:
	return values.min() if values else 0.0


## The largest value; 0 when empty.
func highest() -> float:
	return values.max() if values else 0.0
