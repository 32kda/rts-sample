extends GutTest

func test_passes():
	# this test will pass because 1 does equal 1
	assert_eq(1, 1)

func test_importer():
	DirAccess.remove_absolute("res://test/resources/heavy_tank00/heavy_tank00.tscn")
	var importer = RTS_UnitImporterEngine.new()
	var result = importer.import_unit("res://test/resources/heavy_tank00/heavy_tank00.glb","res://test/resources/heavy_tank00/heavy_tank00.tscn")
	assert_eq("res://test/resources/heavy_tank00/heavy_tank00.tscn", result)
	# this test will fail because those strings are not equal
