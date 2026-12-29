extends RefCounted

const OFFLINE_REWARDS := true
const DEBUG_PANEL := true

static func enabled() -> bool:
	# Exported builds never have the editor feature, including debug exports.
	return OS.has_feature("editor") and OS.get_environment("DIVKUB_RELEASE_PREVIEW") != "1"
