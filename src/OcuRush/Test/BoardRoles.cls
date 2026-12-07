/// Pins what the request is allowed to do when the day's board is made and when a new game clears it (Story 3.4b, QA; AD-5 step 4, AD-13, DW-107), with real HTTP as the unprivileged web user on an installed instance
/// whose active season is <b>fixture-3day</b>, in recorded weather mode: the board is made inside the turn under the engine role for that one call (the probe application is set up exactly like
/// <b>/ocurush/api</b>), and a new game over HTTP syncs the product's issue cube and leaves no board. It plays real days, so it runs only on a throwaway stack.
Class OcuRush.Test.BoardRoles Extends OcuRush.Test.SupplierSceneCase
{

/// Day 1 is played over HTTP (both scenes chosen and applied, so the board is kept), the kept board is deleted, and the state is then read through <b>/engine/state</b> of the probe application, whose request is the
/// unprivileged one: the read is answered 200 and made the board (one row again, day 1's), the phase is <b>outcome</b>, the request held the player role and not the engine role before the call, its roles after the
/// call are the roles before, it can neither write the product's database nor read the credential database after, and the player role still holds exactly <b>%DB_SC:R</b>.
Method TestTheBoardIsMadeUnderTheEngineRoleForThatCallOnly()
{
    If '..Advance(.tReady) Return
    If '..ChooseDay(tReady, 1, "", 0, 1) Return
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ..Read(.tSettled)
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board WHERE Run = ? AND Day = ?", tRun, 1), 1, "the state read that saw the day settled kept its board")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.Board WHERE Run = ?", tRun)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the kept board is deleted")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.PlayerProbe", .tChanged), "the probe application is made like /ocurush/api")
    Set tStatus = ..Request("GET", ..#PROBEAPP _ "/engine/state", .tAnswer, , , 60)
    Do $$$AssertEquals(tStatus, 200, "the probe is answered 200")
    If '$IsObject(tAnswer) Return
    Do $$$AssertTrue(tAnswer.ok && (tAnswer.refusal = ""), "the state was read under the request: ok " _ tAnswer.ok _ ", refusal '" _ tAnswer.refusal _ "'")
    Do $$$AssertEquals(tAnswer.phase, "outcome", "the day is settled")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board WHERE Run = ? AND Day = ?", tRun, 1), 1, "and that read made the board of day 1 again")
    Do $$$AssertTrue((","_tAnswer.rolesBefore_",") [ ",OcuRushPlayer,", "the request held the player role: " _ tAnswer.rolesBefore)
    Do $$$AssertNotTrue((","_tAnswer.rolesBefore_",") [ (","_##class(OcuRush.Product.Security).#ENGINEROLE_","), "and not the engine role: " _ tAnswer.rolesBefore)
    Do $$$AssertEquals(tAnswer.rolesAfter, tAnswer.rolesBefore, "its roles after the call are the roles before")
    Do $$$AssertEquals(tAnswer.canWriteAfter, 0, "it cannot write the product's database after the call")
    Do $$$AssertEquals(tAnswer.credentialAfter, 0, "it cannot read the credential database after the call")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).RoleResources(##class(OcuRush.Product.Security).#PLAYERROLE), "%DB_SC:R", "the player role still holds exactly %DB_SC:R")
}

/// Day 1 is played over HTTP and its board is kept; a new game over HTTP (<b>POST /game</b>) is answered 200, syncs the product's issue cube (the cube's latest <b>synch</b> row is newer than the one before the call, and its status
/// is OK, and the request's own user, <b>UnknownUser</b>, wrote a synch row of the cube, which the product's minute task does not), leaves no board row, and the state is day 0 with <b>board</b> and <b>result</b> null and the
/// starting fingerprint.
Method TestANewGameOverHttpSyncsTheIssueCubeAndLeavesNoBoard()
{
    If '..Advance(.tReady) Return
    If '..ChooseDay(tReady, 1, "", 0, 1) Return
    Do ..Read(.tSettled)
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board"), 1, "day 1's board is kept")
    Do ##class(OcuRush.Test.SupplierOnTimeGame).Settle()
    Set tBefore = ##class(OcuRush.Product.Cubes).LatestCubeBuild("ISSUECUBE", "synch")
    Set tBeforeId = $Select(tBefore.found: tBefore.id, 1: 0)
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200")
    Set tAfter = ##class(OcuRush.Product.Cubes).LatestCubeBuild("ISSUECUBE", "synch")
    Do $$$AssertTrue(tAfter.found, "the issue cube has a synch row after the new game")
    Do $$$AssertTrue(tAfter.found && (tAfter.id > tBeforeId), "it is newer than the one before the call: " _ tBeforeId _ " then " _ tAfter.id)
    Do $$$AssertTrue(tAfter.found && tAfter.ok, "its status is OK")
    Do $$$AssertTrue(..Count("SELECT COUNT(*) FROM %DeepSee_CubeManager.CubeEvent WHERE ID > ? AND CubeKey = 'ISSUECUBE' AND CubeEvent = 'synch' AND UserName = ?", tBeforeId, "UnknownUser") > 0, "a new synch row was written by the request's own user, not by the product's minute task")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board"), 0, "no board row is left")
    Do ..Read(.tState)
    Do $$$AssertEquals(tState.game.day _ "|" _ tState.%GetTypeOf("board") _ "|" _ tState.%GetTypeOf("result"), "0|null|null", "the new game is at day 0 with no board and no result")
    Do $$$AssertEquals(..Unclean(), "", "the start is the starting fingerprint")
}

}
