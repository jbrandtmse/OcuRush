/// The engine's entry for a player request (Conventions, Concurrency and Player-request privileges; AD-13): the seat's gate
/// (<method>Route</method>, <method>Join</method> and <method>Leave</method>, AD-10) and, for a visitor who holds the seat, a new game
/// (<method>NewGame</method>), an advance (<method>Advance</method>), a read of the state (<method>State</method>) and the choice of an
/// option (<method>Choose</method>) of one request, each served one at a time by <method>Serve</method>, and the public read of the next
/// lot to pack (<method>NextLot</method>), which <method>Serve</method> serves without the turn. The player routes call <method>Route</method>,
/// <method>Join</method> and <method>Leave</method>, which take the seat token of the request: under the engine role, before any turn, the gate
/// (<method>OcuRush.Engine.Seat.Gate</method>) drops expired places, applies the seat's idle rule, stamps the token's activity and, when the seat is empty and a place
/// waits, runs the handover (<method>OcuRush.Engine.Seat.Handover</method>: the turn, then the reset, then the admission; it does not wait for the turn: it is skipped when the turn is busy and tried again by the next
/// request, and after a reset that failed it is tried again by the first request at least <parameter>OcuRush.Engine.Seat.RETRYSECONDS</parameter> later, the requests in between being answered as the queue). Then a request that changes the game (<b>newgame</b>, <b>advance</b>, <b>choose</b>) of a token that does not hold the seat is refused <b>not-seated</b> with its place and takes no turn; a
/// <b>state</b> read of such a token is answered with the queue view (<method>OcuRush.Engine.Seat.QueueView</method>), takes no turn, calls no product and is never
/// <b>busy</b>; and the seated token is served as below. <b>NewGame</b>, <b>Advance</b>, <b>State</b> and <b>Choose</b> stay ungated for in-process callers. A token and its hash
/// never reach <class>OcuRush.Engine.Log</class> or an error text. The class is the only one that the privileged routine application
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
/// through <method>Failed</method> (the action <b>failed</b>). The class writes nothing to the current device and reads the elapsed-time counter only through <method>OcuRush.Engine.Advance.Now</method>, to time the three parts of a <b>state</b> read (<b>Settle</b>, <b>Board.Close</b>, <b>State.Read</b>), whose seconds, to three decimals, go to the process-private node <b>^||OcuRush.StateParts</b> as a <b>$List</b>, followed by the three counts of the board's cube synchronization (<b>synchAttempts</b>, <b>buildAttempts</b>, <b>lockRows</b>; a part that did not run or a board that was not made is "").</p>
Class OcuRush.Engine.Turn Extends %RegisteredObject
{

/// The class whose <b>Now</b> is the elapsed-time counter, which <method>Tick</method> reads by name (AD-19: a call timing).
Parameter COUNTER = "OcuRush.Engine.Advance";

/// The words of the refusal <b>busy</b>: another turn holds the turn lock.
Parameter BUSYTEXT = "Another change to the game is still running; try again in a moment.";

/// The <b>Source</b> of the engine log row <method>Failed</method> writes.
Parameter FAILEDSOURCE = "OcuRush.Engine.Turn:failed";

/// The words of the refusal <b>reset-in-progress</b>.
Parameter RESETTEXT = "The game is being reset; try again when the reset has finished.";

/// The words of the refusal <b>not-seated</b>: the request changes the game and its token does not hold the seat.
Parameter NOTSEATEDTEXT = "You do not have the seat. Join the game to play.";

/// The words of the refusal <b>queue-full</b>: <method>OcuRush.Engine.Config.QueueCap</method> places already wait.
Parameter QUEUEFULLTEXT = "The queue is full. Try again later.";

/// Starts a new game (<method>OcuRush.Engine.Reset.NewGame</method>), also while a reset is in progress, because a new game is
/// the way out of a reset that stopped. Returns what <method>Serve</method> returns; <var>reply</var> is described in the class
/// description.
ClassMethod NewGame(Output reply As %DynamicObject) As %Status
{
    Return ..Serve("newgame", .reply)
}

/// Takes the turn (<class>OcuRush.Engine.TurnLock</class>, the usual wait of 5 seconds) and keeps it until the matching <method>Free</method>, so that
/// the installer can run a reload or a reset with no player request between its steps (AD-15). The turn is taken here and in <method>Serve</method>
/// and <method>HandOver</method> only. A holder may call <method>Serve</method>'s actions (the lock is taken again and given back by each) and
/// takes the world lock second, never first. When the turn is not taken in time the status is an error whose text is <parameter>BUSYTEXT</parameter>,
/// and nothing is held.
ClassMethod Hold() As %Status
{
    If $$$ISERR(##class(OcuRush.Engine.TurnLock).Take()) Return $$$ERROR($$$GeneralError, ..#BUSYTEXT)
    Return $$$OK
}

/// Gives back one hold that <method>Hold</method> took.
ClassMethod Free()
{
    Do ##class(OcuRush.Engine.TurnLock).Release()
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

/// The gated entry of a player route: <var>action</var> is <b>newgame</b>, <b>advance</b>, <b>state</b> or <b>choose</b> (<var>args</var> as for <method>Serve</method>) and <var>token</var> the
/// seat token of the request ("" for none; a string that is not a <method>OcuRush.Engine.Seat.Valid</method> token counts as none). See the class description. Returns what <method>Serve</method> returns.
ClassMethod Route(action As %String, token As %String, Output reply As %DynamicObject, args As %DynamicObject = "") As %Status
{
    Return ..Serve(action, .reply, args, 1, token)
}

/// <b>POST /seat</b>: a visitor whose <var>token</var> holds the seat or a place gets that back in <b>reply.seat</b> and no new token; any other visitor gets a new token
/// (<b>reply.token</b>) and a place at the end of the queue, or the refusal <b>queue-full</b>; the handover runs when it is due, so a visitor who finds the seat free is seated before
/// the answer, after a new game. <b>reply.seat</b> is the visitor's <b>{status, position}</b> after that. When a step after the place was stored fails, the place is removed
/// again (<method>OcuRush.Engine.Seat.Leave</method> of the new token, so no token is left that no page holds) and the failure is returned and recorded with no token; if that
/// removal fails too, the place expires by its idle rule. Returns what <method>Serve</method> returns (an error for a refusal).
ClassMethod Join(token As %String, Output reply As %DynamicObject) As %Status
{
    Return ..Serve("join", .reply, "", 1, token)
}

/// <b>DELETE /seat</b>: ends the seat or the place that <var>token</var> holds, and does nothing for a token that holds neither (<b>reply.seat</b> is <b>none</b> either way); when the seat
/// ended and a place waits, the handover runs before the answer. Returns what <method>Serve</method> returns.
ClassMethod Leave(token As %String, Output reply As %DynamicObject) As %Status
{
    Return ..Serve("leave", .reply, "", 1, token)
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
/// With <var>gated</var> 1 (<method>Route</method>, <method>Join</method> and <method>Leave</method>; <var>token</var> is then the request's token and <var>action</var> may also be <b>join</b> or <b>leave</b>),
/// the seat's gate runs under the added role before anything else (a request of <b>newgame</b>, <b>advance</b> or <b>choose</b> is a game action for its idle rule, also when refused), and the actions the class description names are answered without the turn. A request of the seated token reads the seat again once it
/// holds the turn: when its seat ended while it waited, a request that changes the game is refused <b>not-seated</b> and a <b>state</b> read is answered with the queue view, so it
/// reads nothing of the next player's game.
/// Returns an error for a refusal and for a failure; for <b>failed</b> the status of the log write.
ClassMethod Serve(action As %String, Output reply As %DynamicObject, args As %DynamicObject = "", gated As %Boolean = 0, token As %String = "") As %Status [ Private ]
{
    Set reply = {"refusal": "", "message": "", "run": "", "game": "", "events": [], "state": "", "scene": "", "decision": "", "nextLot": "", "position": null, "seat": "", "token": ""}
    New $ROLES
    Set tTaken = 0, tSC = $$$OK, tSeatView = ""
    Try {
        If '$System.Security.Check($Piece(##class(OcuRush.Product.Security).#ENGINERESOURCES, ":", 1), "WRITE") {
            $$$ThrowOnError($SYSTEM.Security.AddRoles(##class(OcuRush.Product.Security).#ENGINEAPP))
        }
        Set tHandled = 0
        If gated {
            Set tHandled = ..Gated(action, token, .reply, .tSeatView, .tSC)
            If 'tHandled && (action = "state") Set args = {"seat": (tSeatView)}
        }
        Set tNoTurn = (action = "failed") || (action = "nextlot")
        If 'tHandled {
            Set tSC = $Select(tNoTurn: $$$OK, 1: ##class(OcuRush.Engine.TurnLock).Take())
            If $$$ISERR(tSC) {
                Set reply.refusal = "busy", reply.message = ..#BUSYTEXT
            } Else {
                Set tTaken = 'tNoTurn
                Set tHeld = $Select(gated && ((action = "newgame") || (action = "advance") || (action = "choose") || (action = "state")): ##class(OcuRush.Engine.Seat).View(token), 1: "")
                If $IsObject(tHeld) && (tHeld.status '= "seated") && (action = "state") {
                    Set tSC = ##class(OcuRush.Engine.Seat).QueueView(tHeld, .tQueue)
                    If $$$ISOK(tSC) Set reply.state = tQueue
                } ElseIf $IsObject(tHeld) && (tHeld.status '= "seated") {
                    Set tSC = ..NotSeated(tHeld, .reply)
                } ElseIf action = "failed" {
                    Set tSC = $$$OK
                } ElseIf (action '= "newgame") && (action '= "state") && ##class(OcuRush.Engine.Reset).InProgress() {
                    Set reply.refusal = "reset-in-progress", reply.message = ..#RESETTEXT
                    Set tSC = $$$ERROR($$$GeneralError, ..#RESETTEXT)
                } ElseIf action = "newgame" {
                    Set tSC = ##class(OcuRush.Engine.Reset).NewGame()
                } ElseIf action = "state" {
                    Set tPartSettle = "", tPartClose = "", tPartRead = "", tSync = ""
                    Set tPartBegun = ..Tick()
                    Set tSC = ##class(OcuRush.Engine.Advance).Settle()
                    Set tPartSettle = +$FNumber(..Tick() - tPartBegun, "", 3)
                    If $$$ISOK(tSC) {
                        Set tPartBegun = ..Tick()
                        Set tSC = ##class(OcuRush.Engine.Board).Close(.tSync)
                        Set tPartClose = +$FNumber(..Tick() - tPartBegun, "", 3)
                    }
                    If $$$ISOK(tSC) {
                        Set tPartBegun = ..Tick()
                        Set tSC = ##class(OcuRush.Engine.State).Read(.tState, .tCode, .tText, $Select($IsObject(args): args.%Get("seat"), 1: ""))
                        Set tPartRead = +$FNumber(..Tick() - tPartBegun, "", 3)
                    }
                    Set ^||OcuRush.StateParts = $ListBuild(tPartSettle, tPartClose, tPartRead, $Select($IsObject(tSync): tSync.synchAttempts, 1: ""), $Select($IsObject(tSync): tSync.buildAttempts, 1: ""), $Select($IsObject(tSync): tSync.lockRows, 1: ""))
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

/// The seat's part of a gated request, in the engine role and before any turn (see the class description): runs <method>OcuRush.Engine.Seat.Gate</method> and the handover when it is due,
/// then answers what needs no turn. Returns 1 when the request is answered: <b>join</b>, <b>leave</b>, a <b>not-seated</b> refusal of a request that changes the game, the <b>queue-full</b> refusal
/// and the queue view for a <b>state</b> read of a token that does not hold the seat; <var>status</var> is then the status to return, an error for a refusal. Returns 0 for a request of the seated token,
/// which the caller serves with the turn; <var>view</var> is the token's <b>{status, position}</b> in both cases. Throws a status when a lock was not taken or a read failed.
ClassMethod Gated(action As %String, token As %String, reply As %DynamicObject, ByRef view As %DynamicObject, ByRef status As %Status) As %Boolean [ Private ]
{
    If '##class(OcuRush.Engine.Seat).Valid(token) Set token = ""
    $$$ThrowOnError(##class(OcuRush.Engine.Seat).Gate(token, .view, .tDue, (action = "newgame") || (action = "advance") || (action = "choose")))
    If tDue Set view = ..HandOver(token)
    If action = "join" {
        Set status = $$$OK
        If view.status '= "none" {
            Set reply.seat = view
            Return 1
        }
        Set tNew = ##class(OcuRush.Engine.Seat).NewToken()
        $$$ThrowOnError(##class(OcuRush.Engine.Seat).Join(tNew, .tJoin))
        If tJoin.refusal '= "" {
            Set reply.refusal = tJoin.refusal, reply.message = ..#QUEUEFULLTEXT
            Set status = $$$ERROR($$$GeneralError, ..#QUEUEFULLTEXT)
            Return 1
        }
        Try {
            $$$ThrowOnError(##class(OcuRush.Engine.Seat).Gate(tNew, .tView, .tDue))
            If tDue Set tView = ..HandOver(tNew)
        } Catch exJoin {
            Do ##class(OcuRush.Engine.Seat).Leave(tNew)
            Throw exJoin
        }
        Set reply.token = tNew, reply.seat = tView
        Return 1
    }
    If action = "leave" {
        $$$ThrowOnError(##class(OcuRush.Engine.Seat).Leave(token))
        $$$ThrowOnError(##class(OcuRush.Engine.Seat).Gate("", .tNone, .tDue))
        If tDue Do ..HandOver("")
        Set reply.seat = {"status": "none", "position": null}, status = $$$OK
        Return 1
    }
    If view.status = "seated" Return 0
    If (action = "newgame") || (action = "advance") || (action = "choose") {
        Set status = ..NotSeated(view, .reply)
        Return 1
    }
    If action = "state" {
        $$$ThrowOnError(##class(OcuRush.Engine.Seat).QueueView(view, .tState))
        Set reply.state = tState, status = $$$OK
        Return 1
    }
    Return 0
}

/// The refusal <b>not-seated</b> of a request that changes the game: fills <var>reply</var> with the refusal, its words and the place of <var>view</var> (the token's <b>{status, position}</b>; null
/// unless it is a place in the queue) and returns the error status for it.
ClassMethod NotSeated(view As %DynamicObject, ByRef reply As %DynamicObject) As %Status [ Private ]
{
    Set reply.refusal = "not-seated", reply.message = ..#NOTSEATEDTEXT
    If view.status = "queued" {
        Set reply.position = view.position
    } Else {
        Do reply.%Set("position", "", "null")
    }
    Return $$$ERROR($$$GeneralError, ..#NOTSEATEDTEXT)
}

/// Tries the turn once, with no wait, runs the handover (<method>OcuRush.Engine.Seat.Handover</method>) with it held and gives it back, and returns the view of <var>token</var> after it. A
/// handover that finds the turn busy is skipped at once and without a row, and the next gated request tries again. A reset that failed is recorded as one <b>failure</b> row of
/// <class>OcuRush.Engine.Log</class> with the reset's status text (no token), and nobody is admitted; the handover is tried again by the first gated request at least
/// <parameter>OcuRush.Engine.Seat.RETRYSECONDS</parameter> later, and the requests in between run no reset and write no row.
ClassMethod HandOver(token As %String) As %DynamicObject [ Private ]
{
    If $$$ISOK(##class(OcuRush.Engine.TurnLock).Take(0)) {
        Try {
            Set tSC = ##class(OcuRush.Engine.Seat).Handover(.tDone, .tMessage)
            If (tMessage '= "") Do ##class(OcuRush.Engine.Log).Failure("OcuRush.Engine.Seat:Handover", "server-error", tMessage, ##class(OcuRush.Engine.Reset).Run())
        } Catch ex {
            Set tSC = ex.AsStatus()
        }
        Do ##class(OcuRush.Engine.TurnLock).Release()
        $$$ThrowOnError(tSC)
    }
    Return ##class(OcuRush.Engine.Seat).View(token)
}

/// The elapsed-time counter, read through <parameter>COUNTER</parameter> by name (AD-19: a call timing).
ClassMethod Tick() As %Numeric [ Private ]
{
    Return $ClassMethod(..#COUNTER, "Now")
}

}
