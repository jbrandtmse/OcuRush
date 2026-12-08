/// The engine's entry for a player request (Conventions, Concurrency and Player-request privileges; AD-13): a new game
/// (<method>NewGame</method>), an advance (<method>Advance</method>), a read of the state (<method>State</method>) and the choice of an
/// option (<method>Choose</method>) of one request, each served one at a time by <method>Serve</method>, and the public read of the next
/// lot to pack (<method>NextLot</method>), which <method>Serve</method> serves without the turn. The class is the only one that the privileged routine application
/// <parameter>OcuRush.Product.Security.ENGINEAPP</parameter> lists, and <method>Serve</method> is the only code besides
/// the gateway's credential read that adds a role: it adds <parameter>OcuRush.Product.Security.ENGINEROLE</parameter> for
/// its own run only, so that the roles of the caller are the same after the call as before it, on every path.
/// <p>A reply is a dynamic object <b>{refusal, message, run, game, events, state, scene, decision, nextLot}</b>. <b>refusal</b> is "" or the code of a refusal
/// (<b>busy</b>, <b>reset-in-progress</b>, <b>no-game</b>, a code of <method>OcuRush.Engine.Advance.Advance</method> or a code of
/// <method>OcuRush.Engine.Choice.Verdict</method>) and
/// <b>message</b> its plain words. <b>run</b> is the run number, <b>game</b> is <b>{season, day, date}</b> read from the game
/// row while the role was held ("" when there is no game row), and <b>events</b> is an array of <b>{id, kind}</b> for the events
/// of the day the advance made. <b>state</b> is "" unless the action was <b>state</b>, and then the dynamic object that
/// <method>OcuRush.Engine.State.Read</method> built. <b>scene</b> and <b>decision</b> are "" unless the action was <b>choose</b>, and then
/// the scene's id and the decision as <method>OcuRush.Engine.Choice.Accept</method> returns it ("" for a refusal). <b>nextLot</b> is "" unless the action was
/// <b>nextlot</b>, and then the answer of <method>OcuRush.Engine.Lots.NextInStock</method>. A status that is an error and a <b>refusal</b> that is "" mean a failure that has no public
/// words; <method>Serve</method> records it in <class>OcuRush.Engine.Log</class> as a <b>failure</b> with the code <b>server-error</b>, the status text,
/// the run and the game row's day, while the engine role is held. A failure of a route outside <method>Serve</method> is recorded the same way
/// through <method>Failed</method> (the action <b>failed</b>). The class writes nothing to the current device and reads no clock.</p>
Class OcuRush.Engine.Turn Extends %RegisteredObject
{

/// The words of the refusal <b>busy</b>: another turn holds the turn lock.
Parameter BUSYTEXT = "Another change to the game is still running; try again in a moment.";

/// The <b>Source</b> of the engine log row <method>Failed</method> writes.
Parameter FAILEDSOURCE = "OcuRush.Engine.Turn:failed";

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

/// Reads the state of the game (<method>OcuRush.Engine.State.Read</method>), also while a reset is in progress, after settling the day's scenes
/// (<method>OcuRush.Engine.Advance.Settle</method>: it also fails a scene the product did not raise within the scene time, which needs no product call, and then opens the day) and, when the game
/// is open and every scene of the day is carried out or failed, making the day's board once (<method>OcuRush.Engine.Board.Close</method>, which returns OK for a board it could not make or keep, counts the failure and
/// leaves the state's board null, so the state is never a failure for that reason; it returns an error only of its reads of the game and the store, before the attempt and in the run check before the keep, or of the failure count). Returns what <method>Serve</method> returns;
/// <var>reply</var> is described in the class description.
ClassMethod State(Output reply As %DynamicObject) As %Status
{
    Return ..Serve("state", .reply)
}

/// Chooses the option <var>optionId</var> of the scene <var>sceneId</var> (<method>OcuRush.Engine.Choice.Accept</method>), refused while a
/// reset is in progress. Returns what <method>Serve</method> returns; <var>reply</var> is described in the class description.
ClassMethod Choose(sceneId As %String, optionId As %String, Output reply As %DynamicObject) As %Status
{
    Return ..Serve("choose", .reply, {"sceneId": (sceneId), "optionId": (optionId)})
}

/// Records that the route <var>route</var> (for example <b>POST /game</b>) failed with the status <var>status</var> outside
/// <method>Serve</method>'s own engine calls, as the action <b>failed</b>: one <b>failure</b> row of <class>OcuRush.Engine.Log</class>, code
/// <b>server-error</b>, source <b>OcuRush.Engine.Turn:failed</b>, with the status text, the run, the game row's day and the route as the
/// subject, written and flushed with the engine role held for that call only, like every action. It takes neither the turn lock nor the
/// reset check and changes nothing else. Returns the status of the log write; <var>reply</var> is described in the class description.
ClassMethod Failed(route As %String, status As %Status, Output reply As %DynamicObject) As %Status
{
    Return ..Serve("failed", .reply, {"route": (route), "text": (##class(OcuRush.Engine.Log).StatusText(status))})
}

/// Reads the lot of the part <var>itemId</var> that expires next (<method>OcuRush.Engine.Lots.NextInStock</method>; <var>asOf</var> and
/// <var>minDays</var> are "" for their defaults) as a public read that takes no turn, refused while a reset is in progress. The route
/// checks its arguments first. Returns what <method>Serve</method> returns; <var>reply</var> is described in the class description, and
/// its <b>nextLot</b> holds the answer.
ClassMethod NextLot(itemId As %String, asOf As %String, minDays As %String, Output reply As %DynamicObject) As %Status
{
    Return ..Serve("nextlot", .reply, {"itemId": (itemId), "asOf": (asOf), "minDays": (minDays)})
}

/// Serves <var>action</var> (<b>newgame</b>, <b>advance</b>, <b>state</b>, <b>choose</b>, <b>nextlot</b> or <b>failed</b>; <var>args</var> holds <b>{sceneId, optionId}</b> for
/// <b>choose</b>, <b>{itemId, asOf, minDays}</b> for <b>nextlot</b> and <b>{route, text}</b> for <b>failed</b>), in order: adds the engine role when the process cannot write the
/// product's database; takes the turn (<class>OcuRush.Engine.TurnLock</class>), and answers <b>busy</b> without running anything when it
/// is not taken in time (<b>nextlot</b> takes no turn, as <b>failed</b> takes none, and is never answered <b>busy</b>); for every action but <b>newgame</b> and <b>state</b>, answers <b>reset-in-progress</b> while a reset is in progress; runs
/// the engine call, whose refusal code and status text become <b>refusal</b> and <b>message</b> (for <b>state</b>: settles the day, which fails a
/// <b>raising</b> scene whose scene time has passed and opens the day with no product call, and otherwise does nothing unless the day is open; then makes the day's board when the day is settled, has none and has not failed to be made <parameter>OcuRush.Engine.Board.ATTEMPTS</parameter> times, and reads the state; no scene's phase 2 is rerun); reads the run and the game row; and
/// gives the turn back on every path after it was taken. The added role ends when this method returns. For <b>failed</b> it takes no
/// turn and runs no engine call: it only records the failure, also when reading the run or the game row failed. Every failure with no refusal (an error status of an engine call, or an
/// exception) is recorded in <class>OcuRush.Engine.Log</class> and the log flushed before the turn is given back, with the role still held; its subject is
/// the scene id for <b>choose</b>, the item id for <b>nextlot</b> and "" otherwise.
/// Returns an error for a refusal and for a failure; for <b>failed</b> the status of the log write.
ClassMethod Serve(action As %String, Output reply As %DynamicObject, args As %DynamicObject = "") As %Status [ Private ]
{
    Set reply = {"refusal": "", "message": "", "run": "", "game": "", "events": [], "state": "", "scene": "", "decision": "", "nextLot": ""}
    New $ROLES
    Set tTaken = 0, tSC = $$$OK
    Try {
        If '$System.Security.Check($Piece(##class(OcuRush.Product.Security).#ENGINERESOURCES, ":", 1), "WRITE") {
            $$$ThrowOnError($SYSTEM.Security.AddRoles(##class(OcuRush.Product.Security).#ENGINEAPP))
        }
        Set tNoTurn = (action = "failed") || (action = "nextlot")
        Set tSC = $Select(tNoTurn: $$$OK, 1: ##class(OcuRush.Engine.TurnLock).Take())
        If $$$ISERR(tSC) {
            Set reply.refusal = "busy", reply.message = ..#BUSYTEXT
        } Else {
            Set tTaken = 'tNoTurn
            If action = "failed" {
                Set tSC = $$$OK
            } ElseIf (action '= "newgame") && (action '= "state") && ##class(OcuRush.Engine.Reset).InProgress() {
                Set reply.refusal = "reset-in-progress", reply.message = ..#RESETTEXT
                Set tSC = $$$ERROR($$$GeneralError, ..#RESETTEXT)
            } ElseIf action = "newgame" {
                Set tSC = ##class(OcuRush.Engine.Reset).NewGame()
            } ElseIf action = "state" {
                Set tSC = ##class(OcuRush.Engine.Advance).Settle()
                If $$$ISOK(tSC) Set tSC = ##class(OcuRush.Engine.Board).Close()
                If $$$ISOK(tSC) Set tSC = ##class(OcuRush.Engine.State).Read(.tState, .tCode, .tText)
                If $$$ISOK(tSC) {
                    If tCode '= "" {
                        Set reply.refusal = tCode, reply.message = tText
                        Set tSC = $$$ERROR($$$GeneralError, tText)
                    } Else {
                        Set reply.state = tState
                    }
                }
            } ElseIf action = "nextlot" {
                Set tSC = ##class(OcuRush.Engine.Lots).NextInStock(args.itemId, args.asOf, args.minDays, .tAnswer, .tCode, .tText)
                If $$$ISOK(tSC) {
                    If tCode '= "" {
                        Set reply.refusal = tCode, reply.message = tText
                        Set tSC = $$$ERROR($$$GeneralError, tText)
                    } Else {
                        Set reply.nextLot = tAnswer
                    }
                }
            } ElseIf action = "choose" {
                Set tSC = ##class(OcuRush.Engine.Choice).Accept(args.sceneId, args.optionId, .tResult)
                If $$$ISOK(tSC) {
                    If tResult.refusal '= "" {
                        Set reply.refusal = tResult.refusal, reply.message = tResult.message
                        Set tSC = $$$ERROR($$$GeneralError, tResult.message)
                    } Else {
                        Set reply.scene = args.sceneId, reply.decision = tResult.decision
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
    If action = "failed" {
        Set tSC = ##class(OcuRush.Engine.Log).Failure(..#FAILEDSOURCE, "server-error", args.text, reply.run, $Select($IsObject(reply.game): reply.game.day, 1: ""), args.route)
    } ElseIf $$$ISERR(tSC) && (reply.refusal = "") {
        Do ##class(OcuRush.Engine.Log).Failure("OcuRush.Engine.Turn:" _ action, "server-error", ##class(OcuRush.Engine.Log).StatusText(tSC), reply.run, $Select($IsObject(reply.game): reply.game.day, 1: ""), $Select(action = "choose": args.sceneId, action = "nextlot": args.itemId, 1: ""))
    }
    Do ##class(OcuRush.Engine.Log).Flush()
    If tTaken Do ##class(OcuRush.Engine.TurnLock).Release()
    Return tSC
}

}
