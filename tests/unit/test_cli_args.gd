extends "res://tests/test_case.gd"

const CliArgs = preload("res://scripts/core/cli_args.gd")


func test_key_value() -> void:
	var args := CliArgs.parse(PackedStringArray(["--scene=res://a.tscn"]))
	assert_eq(args.get("scene"), "res://a.tscn")


func test_flag_without_value() -> void:
	var args := CliArgs.parse(PackedStringArray(["--verbose"]))
	assert_eq(args.get("verbose"), "true")


func test_value_may_contain_equals() -> void:
	var args := CliArgs.parse(PackedStringArray(["--expr=a=b"]))
	assert_eq(args.get("expr"), "a=b")


func test_ignores_non_flags_and_empty_keys() -> void:
	var args := CliArgs.parse(PackedStringArray(["scene.tscn", "-v", "--", "--=x"]))
	assert_eq(args.size(), 0)
