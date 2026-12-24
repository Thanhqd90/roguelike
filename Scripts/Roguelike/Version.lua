-- -----------------------------------------------------------------------
-- Roguelike: which build this is
--
-- Shown on run setup and written to the log at startup, so bug reports
-- say which build they came from. tools/release/make-release.ps1 names
-- the zip after it. Raise it for every build sent to testers.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

Roguelike.Version = {
	-- what players see
	name = "Beta 0.3",
	-- for file names: MAJOR.MINOR.PATCH
	number = "0.3.0",
}

return Roguelike.Version
