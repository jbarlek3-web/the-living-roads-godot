# test_runner.gd
extends SceneTree

func _init():
	print("Starting The Living Roads Headless Tests...")
	
	var tests = preload("res://tests/travel_simulation_tests.gd").new()
	var success = tests.run_tests()
	
	if success:
		print("ALL TESTS PASSED")
		quit(0)
	else:
		print("TEST SUITE FAILED")
		quit(1)
