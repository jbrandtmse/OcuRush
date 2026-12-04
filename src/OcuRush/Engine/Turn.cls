/// The engine's entry for a player request (Conventions, Concurrency and Player-request privileges; AD-13): a new game
/// (<method>NewGame</method>), an advance (<method>Advance</method>) and a read of the state (<method>State</method>) of one request,
/// each served one at a time by <method>Serve</method>. The class is the only one that the privileged routine application
/// <parameter>OcuRush.Product.Security.ENGINEAPP</parameter> lists, and <method>Serve</method> is the only code besides
/// the gateway's credential read that adds a role: it adds <parameter>OcuRush.Product.Security.ENGINEROLE</parameter> for
/// its own run only, so that the roles of the caller are the same after the call as before it, on every path.
/// <p>A reply is a dynamic object <b>{refusal, message, run, game, events, state}</b>. <b>refusal</b> is "" or the code of a refusal
/// (<b>busy</b>, <b>reset-in-progress</b>, <b>no-game</b> or a code of <method>OcuRush.Engine.Advance.Advance</method>) and
/// <b>message</b> its plain words. <b>run</b> is the run number, <b>game</b> is <b>{season, day, date}</b> read from the game
/// row while the role was held ("" when there is no game row), and <b>events</b> is an array of <b>{id, kind}</b> for the events
/// of the day the advance made. <b>state</b> is "" unless the action was <b>state</b>, and then the dynamic object that
/// <method>OcuRush.Engine.State.Read</method> built. A status that is an error and a <b>refusal</b> that is "" mean a failure that has no public
/// words. The class writes nothing to the current device and reads no clock.</p>
Class OcuRush.Engine.Turn Extends %RegisteredObject
{

/// The words of the refusal <b>busy</b>: another turn holds the turn lock.
Parameter BUSYTEXT = "Another change to the game is still running; try again in a moment.";

/// The words of the refusal <b>reset-in-progress</b>.
Parameter RESETTEXT = "The game is being reset; try again when the reset has finished.";

/// Starts a new game (<method>OcuRush.Engine.Reset.NewGame</method>), also while a reset is in progress, because a new game is
/// the way out of a reset that stopped. Returns what <method>Serve</method> returns; <var>reply</var> is described in the class
/// description.
ClassMethod NewGame(Output reply As %DynamicObject) As %Status
{
    Return ..Serve("newgame", .reply)
}

/// Moves the game to the next day (<method>OcuRush.Engine.Advance.Advance</method>), refused while a reset is in progress.
/// Returns what <method>Serve</method> returns; <var>reply</var> is described in the class description.
ClassMethod Advance(Output reply As %DynamicObject) As %Status
{
    Return ..Serve("advance", .reply)
}

/// Reads the state of the game (<method>OcuRush.Engine.State.Read</method>) after settling the day's scenes
/// (<method>OcuRush.Engine.Advance.Settle</method>), also while a reset is in progress. Returns what <method>Serve</method> returns;
/// <var>reply</var> is described in the class description.
ClassMethod State(Output reply As %DynamicObject) As %Status
{
    Return ..Serve("state", .reply)
}

/// Serves <var>action</var> (<b>newgame</b>, <b>advance</b> or <b>state</b>), in order: adds the engine role when the process cannot write the
/// product's database; takes the turn (<class>OcuRush.Engine.TurnLock</class>), and answers <b>busy</b> without running anything when it
/// is not taken in time; for every action but <b>newgame</b> and <b>state</b>, answers <b>reset-in-progress</b> while a reset is in progress; runs
/// the engine call, whose refusal code and status text become <b>refusal</b> and <b>message</b> (for <b>state</b>: settles the day, which does
/// nothing unless the day is open, then reads the state, and no scene's phase 2 is rerun); reads the run and the game row; and
/// gives the turn back on every path after it was taken. The added role ends when this method returns. Returns an error
/// for a refusal and for a failure.
ClassMethod Serve(action As %String, Output reply As %DynamicObject) As %Status [ Private ]
{
    Set reply = {"refusal": "", "message": "", "run": "", "game": "", "events": [], "state": ""}
    New $ROLES
    Set tTaken = 0, tSC = $$$OK
    Try {
        If '$System.Security.Check($Piece(##class(OcuRush.Product.Security).#ENGINERESOURCES, ":", 1), "WRITE") {
            $$$ThrowOnError($SYSTEM.Security.AddRoles(##class(OcuRush.Product.Security).#ENGINEAPP))
        }
        Set tSC = ##class(OcuRush.Engine.TurnLock).Take()
        If $$$ISERR(tSC) {
            Set reply.refusal = "busy", reply.message = ..#BUSYTEXT
        } Else {
            Set tTaken = 1
            If (action '= "newgame") && (action '= "state") && ##class(OcuRush.Engine.Reset).InProgress() {
                Set reply.refusal = "reset-in-progress", reply.message = ..#RESETTEXT
                Set tSC = $$$ERROR($$$GeneralError, ..#RESETTEXT)
            } ElseIf action = "newgame" {
                Set tSC = ##class(OcuRush.Engine.Reset).NewGame()
            } ElseIf action = "state" {
                Set tSC = ##class(OcuRush.Engine.Advance).Settle()
                If $$$ISOK(tSC) Set tSC = ##class(OcuRush.Engine.State).Read(.tState, .tCode, .tText)
                If $$$ISOK(tSC) {
                    If tCode '= "" {
                        Set reply.refusal = tCode, reply.message = tText
                        Set tSC = $$$ERROR($$$GeneralError, tText)
                    } Else {
                        Set reply.state = tState
                    }
                }
            } Else {
                Set tSC = ##class(OcuRush.Engine.Advance).Advance(.tSummary)
                If tSummary.refusal '= "" {
                    Set reply.refusal = tSummary.refusal, reply.message = $System.Status.GetOneStatusText(tSC)
                }
                Set tIter = tSummary.events.%GetIterator()
                While tIter.%GetNext(, .tEvent) {
                    Do reply.events.%Push({"id": (tEvent.uid), "kind": (tEvent.kind)})
                }
            }
            Set reply.run = ##class(OcuRush.Engine.Reset).Run()
            Set tGame = ##class(OcuRush.Store.Game).Current()
            If $IsObject(tGame) Set reply.game = {"season": (tGame.Season), "day": (tGame.Day), "date": (tGame.Date)}
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    If tTaken Do ##class(OcuRush.Engine.TurnLock).Release()
    Return tSC
}

}
