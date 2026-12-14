/// Pins that a later effect is applied under the engine role for the one call of the advance only (Story 3.4, U-61; AD-2, AD-13), with real HTTP as the unprivileged web user on an installed
/// instance whose active season is <b>fixture-3day</b>: on day 1 the keep and the dry options (each with a later effect) are chosen over <b>/ocurush/api</b>, and day 2 is advanced through an
/// application set up exactly like <b>/ocurush/api</b> (<class>OcuRush.Test.PlayerProbe</class>), so that the request is the unprivileged one. The advance writes the two later ledger lines in phase 1 (which
/// the engine's <b>INSERT ON SC_Data.RushLedger</b> allows) and the lot, the request held the player role and not the engine role before the call, its roles after the call are the roles before, and it can neither write
/// the product's database nor read the credential database after. The two lines name the decisions that caused them, and <b>GET /state</b> lists the two consequences. It resets and starts games, so it runs only on a throwaway stack.
Class OcuRush.Test.LaterRoles Extends OcuRush.Test.SupplierSceneCase
{

/// The index of the fixture's <b>whole-lot-keep</b>, the option that writes half of the lot off the next day.
Parameter KEEP = 2;

/// The index of the fixture's <b>damp-air-dry</b>, the option that pays a later fee.
Parameter DRY = 1;

/// Day 1's keep and dry choices are applied over HTTP, then the advance to day 2 goes through <b>/engine/advance</b> of the probe application: it is answered 200 and done (day 2), with the roles after the call the roles before
/// (the player's, with no engine role), no write access to the product and no read access to the credential database after. The player role still holds exactly <b>%DB_SC:R</b>. The later ledger line of each
/// scene is in the product with its decision's scene, option and verb and the day-2 date, the kept lot holds 902 units, and the state lists the two consequences in the order of their scenes.
Method TestALaterEffectIsAppliedUnderTheEngineRoleForThatCallOnly()
{
    If '..Advance(.tOne) Return
    Set tKeep = ..SceneOf(tOne, "expiry"), tDry = ..SceneOf(tOne, "humidity")
    If '$$$AssertTrue($IsObject(tKeep) && $IsObject(tDry), "day 1 has the expiry and the humidity scene") Return
    Set tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tKeep.id)
    If '..ChooseDay(tOne, 0, "", ..#KEEP, ..#DRY) Return
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LedgerRows(tKeep.id).%Size(), 0, "the keep choice wrote no ledger line on day 1")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.PlayerProbe", .tChanged), "the probe application is made like /ocurush/api")
    Set tStatus = ..Request("GET", ..#PROBEAPP _ "/engine/advance", .tAnswer, , , 60)
    Do $$$AssertEquals(tStatus, 200, "the probe is answered 200")
    If '$IsObject(tAnswer) Return
    Do $$$AssertTrue(tAnswer.ok && (tAnswer.refusal = ""), "the day was advanced under the request: ok " _ tAnswer.ok _ ", refusal '" _ tAnswer.refusal _ "'")
    Do $$$AssertEquals(tAnswer.day, 2, "the game is at day 2")
    Do $$$AssertTrue((","_tAnswer.rolesBefore_",") [ ",OcuRushPlayer,", "the request held the player role: " _ tAnswer.rolesBefore)
    Do $$$AssertNotTrue((","_tAnswer.rolesBefore_",") [ (","_##class(OcuRush.Product.Security).#ENGINEROLE_","), "and not the engine role: " _ tAnswer.rolesBefore)
    Do $$$AssertEquals(tAnswer.rolesAfter, tAnswer.rolesBefore, "its roles after the call are the roles before")
    Do $$$AssertEquals(tAnswer.canWriteAfter, 0, "it cannot write the product's database after the call")
    Do $$$AssertEquals(tAnswer.credentialAfter, 0, "it cannot read the credential database after the call")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).RoleResources(##class(OcuRush.Product.Security).#PLAYERROLE), "%DB_SC:R", "the player role still holds exactly %DB_SC:R")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), 902, "the advance wrote the kept lot down to 902 units")
    Set tKeepRows = ##class(OcuRush.Test.ChoiceApplied).LedgerRows(tKeep.id), tDryRows = ##class(OcuRush.Test.ChoiceApplied).LedgerRows(tDry.id)
    Do $$$AssertEquals(tKeepRows.%Size() _ "|" _ tDryRows.%Size(), "1|2", "the keep scene holds its later line and the dry scene its fee and its later line")
    Set tRow = ##class(OcuRush.Test.LaterScene).LedgerRow(tKeep.id _ "-later1-L1")
    If $IsObject(tRow) Do $$$AssertEquals(tRow.day _ "|" _ $Extract(tRow.gameDate, 1, 10) _ "|" _ tRow.sceneId _ "|" _ tRow.optionId _ "|" _ tRow.verb, "2|2026-12-15|" _ tKeep.id _ "|whole-lot-keep|write-off-lot", "the write-off line names its decision")
    Do $$$AssertTrue($IsObject(tRow), "the write-off line is in the product")
    Set tRow = ##class(OcuRush.Test.LaterScene).LedgerRow(tDry.id _ "-later1-L1")
    If $IsObject(tRow) Do $$$AssertEquals(tRow.day _ "|" _ $Extract(tRow.gameDate, 1, 10) _ "|" _ tRow.sceneId _ "|" _ tRow.optionId _ "|" _ tRow.verb, "2|2026-12-15|" _ tDry.id _ "|damp-air-dry|dry-lot", "the fee line names its decision")
    Do $$$AssertTrue($IsObject(tRow), "the fee line is in the product")
    Do ..ReadUntilScenes(.tTwo)
    Do $$$AssertEquals(..Get("/state", .tState), 200, "the state is read")
    If '$IsObject(tState.%Get("overnight")) Do $$$AssertTrue(0, "the state has an overnight object") Return
    Do $$$AssertEquals(tState.overnight.day _ "|" _ tState.overnight.consequences.%Size(), "2|2", "day 2's overnight holds the two consequences")
    If tState.overnight.consequences.%Size() = 2 {
        Do $$$AssertEquals(tState.overnight.consequences.%Get(0).scene _ "|" _ tState.overnight.consequences.%Get(0).option _ "|" _ tState.overnight.consequences.%Get(1).scene _ "|" _ tState.overnight.consequences.%Get(1).option, tKeep.id _ "|whole-lot-keep|" _ tDry.id _ "|damp-air-dry", "they name their scenes and options, in the order of the scenes")
    }
}

}
