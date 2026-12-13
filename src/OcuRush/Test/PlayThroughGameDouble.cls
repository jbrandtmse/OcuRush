/// A double of <class>OcuRush.Engine.PlayThrough</class> that makes one fault of <method>OcuRush.Engine.PlayThrough.Game</method> happen
/// for real, so that a test sees <b>Game</b> return an error and <b>Run</b> end <b>fail</b> (DW-98). It keeps the engine's
/// <parameter>MAXGAMES</parameter>, so a run that ends after one game ended because of its first fault. The fault is chosen by
/// <method>SetMode</method> (a process-private switch, so it never reaches another process or test) and is one of: <b>advance</b> (the advance
/// of day 1 is made twice, and the product refuses the second, <b>day-in-play</b>), <b>choose</b> (the pick is an option the scene does not
/// have, which <class>OcuRush.Engine.Turn</class> refuses), <b>failed-scene</b> and <b>pending-scene</b> (the state's scene reads
/// <b>failed</b> or <b>pending</b> instead of <b>ready</b>), <b>failed-decision</b> (the decision reads <b>failed</b> after the choice),
/// <b>action-error</b> (the product's confirmation of a decision ends <b>actionError</b>), <b>reraised</b> (the probe of day 1's advance counts one advance again, which fails a <b>Run</b> and no <b>Game</b>), <b>no-good-lot</b> (the store's expiry
/// scene of day 1 lists a part with no lot in stock, so the engine's own day check finds a part with a lot crossing the expiry line and no good lot left) and <b>quiet</b> (a decision still awaits the
/// product when the game ends, and the wait is one second), <b>not-raised-once</b> (the first game of the process, and only it, returns the fault of a scene the product did not raise for the scene time
/// (<parameter>OcuRush.Engine.Advance.NOISSUETEXT</parameter>) without playing, and the next game is the engine's own) and <b>not-raised</b> (every game returns that fault without playing; the fault names the game it
/// is, <b>double-1</b>, <b>double-2</b>) and <b>other-fault</b> (every game returns a fault that is not that one, a day that stayed at dayStart, which quotes that fault's words among its scenes' states as <method>OcuRush.Engine.PlayThrough.Ready</method> does, without playing, and counts the games it was asked for). With no mode it is the engine's own game. Everything else is the engine's own and
/// runs for real, so a test uses it only on a throwaway stack. This class has no tests of its own.
Class OcuRush.Test.PlayThroughGameDouble Extends OcuRush.Engine.PlayThrough
{

/// One second, so that the <b>quiet</b> mode ends the wait at once and a game that stopped early does not wait the engine's forty seconds; the
/// modes that play on wait for the product's work to finish first (<method>Settle</method>).
Parameter QUIETSECONDS = 1;

/// A part id that no stock holds: the part the <b>no-good-lot</b> mode adds to the day's expiring lots.
Parameter NOLOTPART = "OCR-NO-SUCH-PART";

/// The mode of this process: "" or one of the names in the class description.
ClassMethod Mode() As %String
{
    Return $Get(^||OcuRushPlayThroughMode)
}

/// Sets the mode of this process (<var>mode</var> "" turns it off).
ClassMethod SetMode(mode As %String = "")
{
    Kill ^||OcuRushPlayThroughMisses
    If mode = "" {
        Kill ^||OcuRushPlayThroughMode
    } Else {
        Set ^||OcuRushPlayThroughMode = mode
    }
}

/// <b>not-raised-once</b> and <b>not-raised</b>: the game returns the fault of a scene that was not raised for the scene time, as <method>OcuRush.Engine.PlayThrough.Game</method> words it; <b>other-fault</b>: the
/// fault of a day that stayed at dayStart, as <method>OcuRush.Engine.PlayThrough.Ready</method> words it, quoting those words among its scenes' states. The record holds no day.
ClassMethod Game(ByRef coverage As %DynamicObject, Output record As %DynamicObject, wanted As %DynamicObject = "") As %Status
{
    If ..Mode() = "other-fault" {
        Set ^||OcuRushPlayThroughMisses = $Get(^||OcuRushPlayThroughMisses) + 1
        Set record = {"days": [], "fault": ""}
        Return $$$ERROR($$$GeneralError, "Day 1 was still at dayStart after 15 s: double-1 failed (" _ ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#NOISSUETEXT) _ "); double-2 raised.")
    }
    If (..Mode() = "not-raised") || ((..Mode() = "not-raised-once") && '$Data(^||OcuRushPlayThroughMisses)) {
        Set ^||OcuRushPlayThroughMisses = $Get(^||OcuRushPlayThroughMisses) + 1
        Set record = {"days": [], "fault": ""}
        Return $$$ERROR($$$GeneralError, "The scene double-" _ ^||OcuRushPlayThroughMisses _ " (supplier, day 1) failed: " _ ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#NOISSUETEXT))
    }
    Return ##super(.coverage, .record, wanted)
}

/// <b>advance</b>: makes the advance of day 1 once before the game's own, which the product refuses while the day is in play.
ClassMethod PlayDay(day As %Integer, ByRef coverage As %DynamicObject, record As %DynamicObject) As %String [ Private ]
{
    If (..Mode() = "advance") && (day = 1) Do ##class(OcuRush.Engine.Turn).Advance()
    Return ##super(day, .coverage, record)
}

/// <b>no-good-lot</b>: on day 1, before the engine's own check of the day (<method>OcuRush.Engine.PlayThrough.DayFault</method>, which runs whole), the
/// store's <b>expiry</b> scene row of the game's run and day 1 gains a lot of the part <parameter>NOLOTPART</parameter> in its facts' <b>lots</b>.
ClassMethod DayFault(day As %Integer, record As %DynamicObject, reply As %DynamicObject) As %String [ Private ]
{
    If (..Mode() = "no-good-lot") && (day = 1) {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID FROM OcuRush_Store.Scene WHERE Run = ? AND Day = 1 AND Kind = 'expiry' ORDER BY SceneId", record.run)
        If tRS.%Next() {
            Set tScene = ##class(OcuRush.Store.Scene).%OpenId(tRS.%GetData(1))
            Set tFacts = $Select(tScene.Facts '= "": {}.%FromJSON(tScene.Facts), 1: {})
            If tFacts.%GetTypeOf("lots") '= "array" Set tFacts.lots = []
            Do tFacts.lots.%Push({"item": (..#NOLOTPART)})
            Set tScene.Facts = tFacts.%ToJSON()
            Do tScene.%Save()
        }
    }
    Return ##super(day, record, reply)
}

/// <b>failed-scene</b> and <b>pending-scene</b>: the scene reads as the mode says whatever the product holds.
ClassMethod PlayScene(scene As %DynamicObject, day As %Integer, ByRef coverage As %DynamicObject, record As %DynamicObject, dayRecord As %DynamicObject) As %String [ Private ]
{
    If ..Mode() = "failed-scene" Set scene.status = "failed", scene.message = "a double says so"
    If ..Mode() = "pending-scene" Set scene.status = "pending"
    Return ##super(scene, day, .coverage, record, dayRecord)
}

/// <b>reraised</b>: the wait for day 1 reports one advance again in its probe, as if phase 2 had left a scene <b>raising</b>.
ClassMethod Ready(day As %Integer, record As %DynamicObject, dayRecord As %DynamicObject, begun As %Numeric, mark As %Integer, call As %Numeric, Output reply As %DynamicObject) As %String
{
    Set tFault = ##super(day, record, dayRecord, begun, mark, call, .reply)
    If (tFault = "") && (..Mode() = "reraised") && (day = 1) Set dayRecord.probe.reraised = 1
    Return tFault
}

/// <b>choose</b>: the pick is an option no scene has.
ClassMethod Pick(optionIds As %DynamicArray, taken As %DynamicObject, wanted As %DynamicObject = "", used As %DynamicObject = "") As %String
{
    If ..Mode() = "choose" Return "no-such-option"
    Return ##super(optionIds, taken, wanted, used)
}

/// <b>failed-decision</b>: the decision reads <b>failed</b>.
ClassMethod DecisionStatus(state As %DynamicObject, sceneId As %String) As %String [ Private ]
{
    If ..Mode() = "failed-decision" Return "failed"
    Return ##super(state, sceneId)
}

/// Waits (a count of loops, no clock) until no decision of the run <var>run</var> awaits the product and no OcuRush process waits, so that
/// what a mode then writes to the store is not overwritten by the product's own late confirmation.
ClassMethod Settle(run As %Integer)
{
    For i = 1:1:240 {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE Run = ? AND ProductStatus = 'awaiting'", +run)
        Do tRS.%Next()
        If 'tRS.%GetData(1) && '##class(OcuRush.Product.Analysis).WaitingProcessCount() Quit
        Hang 0.25
    }
}

/// For <b>action-error</b> and <b>quiet</b>, lets the product finish its work (<method>Settle</method>) and then ends each decision of the run
/// <b>actionError</b> or makes each await the product again; for <b>reraised</b> and <b>not-raised-once</b> it only lets the product finish (the game plays on to its end); then the engine's own wait. Another mode leaves the wait as it is, one second
/// long, because a game that stopped at its first scene has a process waiting that only a reset removes.
ClassMethod Quiet(record As %DynamicObject) As %String [ Private ]
{
    If ..Mode() = "action-error" {
        Do ..Settle(record.run)
        Do ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Decision SET ProductStatus = 'actionError' WHERE Run = ?", +record.run)
    } ElseIf ..Mode() = "quiet" {
        Do ..Settle(record.run)
        Do ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Decision SET ProductStatus = 'awaiting' WHERE Run = ?", +record.run)
    } ElseIf (..Mode() = "reraised") || (..Mode() = "not-raised-once") {
        Do ..Settle(record.run)
    }
    Return ##super(record)
}

}
