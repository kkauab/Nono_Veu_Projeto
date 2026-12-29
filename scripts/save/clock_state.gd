extends RefCounted

## Campo opcional "clock" do salvamento: o dia e a hora da última torre
## (scripts/world/day_night.gd). Sozinho aqui para o salvamento não carregar o mundo.

const LAST_DAY := 99999
## Esperas seguidas na torre até a pedra precisar descansar.
const WAIT_LIMIT := 2


static func valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	for field in ["day", "hour"]:
		if not (value.get(field) is float or value.get(field) is int):
			return false
	var day := float(value["day"])
	var hour := float(value["hour"])
	# Opcional: [esperas seguidas, quando foi a última (hora do computador)].
	if value.has("waits"):
		var waits: Variant = value["waits"]
		if not (waits is Array and waits.size() == 2 and waits.all(func(part): return part is float or part is int)):
			return false
		if float(waits[0]) != floorf(float(waits[0])) or waits[0] < 0 or waits[0] > WAIT_LIMIT or waits[1] < 0:
			return false
	return day == floorf(day) and day >= 1 and day <= LAST_DAY and hour >= 0.0 and hour < 24.0
