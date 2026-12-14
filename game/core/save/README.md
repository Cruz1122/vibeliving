# Save (R1)

`SaveService` owns the single save file of the game ([#111](https://github.com/Cruz1122/vibeliving/issues/111)). The public API, the file format and the rules for providers are in [`docs/contracts/core_save.md`](../../../docs/contracts/core_save.md).

It is a plain node that `game/app/` creates and wires. There is no autoload (ADR-0001), and the service knows no module, no clock and no menu.

## Use from composition

`GameSession` (`game/app/session/game_session.gd`) creates the clock and the service, registers the clock, and saves on every day change. Other modules join through its `save_service`:

```gdscript
var session: GameSession = GameSession.new()
session.save_service.register_provider(&"company", company)
add_child(session)

if session.save_service.can_continue():
	session.save_service.load_game()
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

A save written before a provider existed has no section for it: that provider is not called and keeps its construction state. Sections no provider claims are ignored. See [section-set compatibility](../../../docs/contracts/core_save.md#section-set-compatibility).

## Tests

```bash
godot --headless --path . -s res://game/core/save/tests/test_save_service.gd
```

`tests/fixtures/save_v1.save` is a version 1 save committed to the repository. If a change makes the test stop reading or reproducing it, bump `SaveService.SAVE_VERSION` instead of replacing the file.
