extends RefCounted

const OFFLINE_REWARDS := true
const DEBUG_PANEL := true

static func enabled() -> bool:
	# A test preset must never fall back to production when exported in release mode.
	return OS.has_feature("divkub_test") or (
		OS.has_feature("editor") and OS.get_environment("DIVKUB_RELEASE_PREVIEW") != "1"
	)
