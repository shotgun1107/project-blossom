extends GdUnitTestSuite


func test_main_scene_shows_title_after_five_frames() -> void:
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	var runner := scene_runner(main_scene)
	var first_frame := Engine.get_process_frames()
	await runner.simulate_frames(5)

	assert_int(Engine.get_process_frames() - first_frame).is_greater_equal(5)
	var title := runner.scene().get_node_or_null("Title") as Label
	assert_object(title).is_not_null()
	if title != null:
		assert_bool(title.is_visible_in_tree()).is_true()
		assert_str(title.text.strip_edges()).is_not_empty()


func test_title_menu_and_confirmations() -> void:
	var output: Array = []
	var code := (
		OS
		. execute(
			OS.get_executable_path(),
			[
				"--headless",
				"--path",
				ProjectSettings.globalize_path("res://"),
				"--script",
				"res://tests/title/title.gd",
			],
			output,
			true
		)
	)
	var log := str(output.front()) if not output.is_empty() else ""
	assert_int(code).override_failure_message(log).is_equal(0)
	assert_str(log).contains("Title menu and confirmation checks passed").not_contains("ERROR:")
