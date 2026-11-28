# Save (R1)

`SaveService` owns the single save file of the game ([#111](https://github.com/Cruz1122/vibeliving/issues/111)). The public API, the file format and the rules for providers are in [`docs/contracts/core_save.md`](../../../docs/contracts/core_save.md).

It is a plain node that `game/app/` creates and wires. There is no autoload (ADR-0001), and the service knows no module, no clock and no menu.

## Use from composition

```gdscript
var save_service: SaveService = SaveService.new()
save_service.register_provider(&"clock", clock)
save_service.register_provider(&"company", company)

# After every listener that processes the day change.
clock.day_changed.connect(save_service.save_now.unbind(1))

if save_service.can_continue():
	save_service.load_game()
```

## Make a module savable

```gdscript
func to_save() -> Dictionary:
	return {"day": _day, "hour": _hour}


func from_save(data: Dictionary) -> bool:
	if not (data.get("day") is int and data.get("hour") is float):
		return false
	_day = data["day"]
	_hour = data["hour"]
	return true
```

`from_save()` receives the same values and types that `to_save()` returned. It replaces the state, replays nothing, and returns `true`. Returning anything else rejects the section and undoes the load.

## Tests

```bash
godot --headless --path . -s res://game/core/save/tests/test_save_service.gd
```

`tests/fixtures/save_v1.save` is a version 1 save committed to the repository. If a change makes the test stop reading or reproducing it, bump `SaveService.SAVE_VERSION` instead of replacing the file.
