/// Pins the timing test of AD-17 (Story 3.4b) on the busiest day of the fixture, with real HTTP as the unprivileged web user on an installed instance whose active season is <b>fixture-3day</b>:
/// day 2 after day 1's <b>whole-lot-keep</b> and <b>damp-air-dry</b> holds two scenes and both due consequences. The test asserts only the timing gate's limits, never the targets
/// (<class>OcuRush.Engine.PlayThrough</class>: a target times <parameter>LIMITFACTOR</parameter>): every scene ready within the advance limit of the advance, and each decision applied within the click limit
/// of its click, read through the elapsed-time counter. It prints nothing; the measured seconds are numbers in the assertions' words. It plays real days, so it runs only on a throwaway stack.
Class OcuRush.Test.BusiestDay Extends OcuRush.Test.SupplierSceneCase
{

/// The seconds since the counter value <var>start</var>, to the millisecond (the counter is <class>OcuRush.Engine.PlayThrough</class>'s, AD-19).
ClassMethod Seconds(start As %Numeric) As %Numeric
{
    Return +$FNumber($ClassMethod(##class(OcuRush.Engine.PlayThrough).#COUNTER, "Now") - start, "", 3)
}

/// The counter's reading now.
ClassMethod Tick() As %Numeric
{
    Return $ClassMethod(##class(OcuRush.Engine.PlayThrough).#COUNTER, "Now")
}

/// Reads the state every 0.05 second until the game's phase is not <b>dayStart</b> (at most 15 seconds); <var>state</var> returns the last answer.
Method ReadUntilOpen(Output state)
{
    For i = 1:1:300 {
        Do ..Get("/state", .state)
        If $IsObject(state) && $IsObject(state.%Get("game")) && (state.game.phase '= "dayStart") Quit
        Hang 0.05
    }
}

/// Chooses the option <var>optionId</var> of the scene <var>sceneId</var> and reads the state until its decision reads applied (at most 16 seconds); returns the seconds from the click to the read that
/// showed it applied, "" when it was not.
Method Click(sceneId As %String, optionId As %String) As %Numeric
{
    Set tBegun = ..Tick()
    Do $$$AssertEquals(..Choose(sceneId, optionId, .tBody), 202, "the scene " _ sceneId _ " is chosen")
    For i = 1:1:800 {
        Set tStatus = ..Get("/state", .tState)
        If (tStatus = 200) && $IsObject(tState.%Get("scenes")) {
            Set tIter = tState.scenes.%GetIterator()
            While tIter.%GetNext(, .tScene) {
                If (tScene.id = sceneId) && $IsObject(tScene.%Get("decision")) && (tScene.decision.%Get("status") = "applied") Return ..Seconds(tBegun)
            }
        }
        If ..Seconds(tBegun) > 16 Quit
        Hang 0.02
    }
    Return ""
}

/// AC 8: after day 1's <b>whole-lot-keep</b> and <b>damp-air-dry</b>, day 2 is advanced and read until it is open: every scene is ready within the advance limit (<b>ADVANCETARGET</b> times <b>LIMITFACTOR</b>, 4 s); the
/// day holds two scenes and both due consequences came back overnight; and each scene is then chosen, one after the other, and its decision reads applied within the click limit (<b>CLICKTARGET</b> times
/// <b>LIMITFACTOR</b>, 1 s, which is inside AD-17's 2 s). The seconds measured are in the assertions' words.
Method TestTheBusiestDayIsAnsweredWithinTheGateLimits()
{
    Set tAdvanceLimit = ##class(OcuRush.Engine.PlayThrough).#ADVANCETARGET * ##class(OcuRush.Engine.PlayThrough).#LIMITFACTOR
    Set tClickLimit = ##class(OcuRush.Engine.PlayThrough).#CLICKTARGET * ##class(OcuRush.Engine.PlayThrough).#LIMITFACTOR
    If '..Advance(.tOne) Return
    If '..ChooseDay(tOne, 0, "", 2, 1) Return
    Set tBegun = ..Tick()
    Do $$$AssertEquals(..AdvanceDay(.tAdvance), 200, "day 2 is advanced")
    Do ..ReadUntilOpen(.tTwo)
    Set tReady = ..Seconds(tBegun)
    If '$$$AssertTrue($IsObject(tTwo) && $IsObject(tTwo.%Get("game")), "day 2's state is read") Return
    Do $$$AssertEquals(tTwo.game.day _ "|" _ tTwo.game.phase, "2|scenes", "the day is open with its scenes")
    Set tNotReady = 0, tIter = tTwo.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        If tScene.status '= "ready" Set tNotReady = tNotReady + 1
    }
    Do $$$AssertEquals(tTwo.scenes.%Size() _ "|" _ tNotReady, "2|0", "the day holds two scenes, every one ready")
    Do $$$AssertEquals(tTwo.overnight.consequences.%Size(), 2, "both due consequences came back overnight")
    Do $$$AssertTrue(tReady <= tAdvanceLimit, "every scene is ready within " _ tAdvanceLimit _ " s of the advance: " _ tReady _ " s")
    Set tIter = tTwo.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        Set tSeconds = ..Click(tScene.id, tScene.options.%Get($Select(tScene.kind = "supplier": 1, 1: 0)).id)
        Do $$$AssertTrue((tSeconds '= "") && (tSeconds <= tClickLimit), "the decision of the " _ tScene.kind _ " scene is applied within " _ tClickLimit _ " s of its click: " _ tSeconds _ " s")
    }
}

}
