@tool
extends EditorScript

const WEIGHTS := "res://Assets/agents/racing_agent.bin"

func _bench(agent, obs: PackedFloat32Array, iterations: int) -> float:
	agent.reset_state()
	for i in 10:                      # warm-up
		agent.act_continuous(obs)
	var start := Time.get_ticks_usec()
	for i in iterations:
		agent.act_continuous(obs)
	var elapsed := Time.get_ticks_usec() - start
	return elapsed / float(iterations)   # us per step

func _run() -> void:
	var legacy := LSTMPolicyLegacy.new()
	var native := LSTMPolicy.new()
	if not legacy.load_weights(WEIGHTS) or not native.load_weights(WEIGHTS):
		return

	var obs := PackedFloat32Array()
	obs.resize(384)
	obs.fill(0.5)

	# --- Correctness: same obs sequence on both, compare raw outputs ---
	legacy.reset_state()
	native.reset_state()
	var max_diff := 0.0
	for t in 20:                      # several steps, so the LSTM state is tested too
		var a := legacy.step(obs)
		var b := native.step(obs)
		for i in a.size():
			max_diff = maxf(max_diff, absf(a[i] - b[i]))
	print("Max abs difference over 20 steps: ", max_diff)
	if max_diff > 1e-4:
		push_warning("Outputs differ more than expected, check the port!")

	# --- Speed ---
	var gd_us := _bench(legacy, obs, 100)
	var cpp_us := _bench(native, obs, 5000)

	print("GDScript: ", gd_us, " us/step")
	print("C++:      ", cpp_us, " us/step")
	print("Speedup:  x", gd_us / cpp_us)

	# --- Sanity check of the other methods ---
	native.reset_state()
	print(native.act_continuous(obs), native.act_from_obs(obs), native.sample_from_obs(obs))
