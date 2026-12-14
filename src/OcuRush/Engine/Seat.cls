/// The one seat and the first-in, first-out queue (AD-10), kept in <b>^OcuRush.Seat</b>, outside <b>OcuRush.Store.*</b>, so the
/// reset that every admission runs does not clear it. A visitor holds a token: 32 bytes from the system's cryptographic generator,
/// written as 43 characters of base64url without padding (<method>NewToken</method>, <method>Valid</method>). The class stores and
/// finds a token only by <method>Hash</method>, the SHA-256 of the token in hex, and no token or hash is written to a log, an error
/// text or a reply: the one place a token is ever given out is the answer of <b>POST /seat</b> (<method>OcuRush.Engine.Turn.Join</method>).
/// <p>Storage: <b>("seat")</b> holds <b>$ListBuild(hash, admittedAt, lastActive, lastAction, noticeAt)</b> (<b>lastAction</b> is the second of the holder's last game action, or of the last gated
/// request that found no place waiting, <b>noticeAt</b> the second at which the idle notice began, "" for none); <b>("queue", seq)</b> holds <b>$ListBuild(hash, joinedAt,
/// lastSeen)</b>, with <b>seq</b> from <b>("next")</b>; <b>("token", hash)</b> holds <b>"seat"</b> or the <b>seq</b> of the place; <b>("retry")</b> holds the second of
/// <method>Now</method> at which the last handover's reset failed (the stamp that makes <method>Gate</method> and <method>Handover</method> wait
/// <parameter>RETRYSECONDS</parameter> before they try again). Times are the seconds of <method>Now</method>, which reads <b>$ZHorolog</b>, the instance's elapsed-time counter (AD-19's
/// listed exception for the seat timeout). The counter starts again when the instance starts, so a stored time later than now counts as expired. Every change runs
/// under the world lock (<class>OcuRush.Engine.WorldLock</class>) and no product call runs under it. <method>Handover</method> runs with the turn held by its caller
/// and takes the world lock second, as the lock order says, and runs the reset outside the world lock.</p>
/// <p>The limits come from <class>OcuRush.Engine.Config</class>: <method>OcuRush.Engine.Config.QueueCap</method> (default 20),
/// <method>OcuRush.Engine.Config.SeatIdleWaiting</method> (180 seconds, while a live place waits), <method>OcuRush.Engine.Config.SeatIdleAlone</method>
/// (1800 seconds) and <method>OcuRush.Engine.Config.QueueIdle</method> (120 seconds). The idle rule for a holder who plays no game action (AD-10, DW-180): while a live place waits and the holder has made
/// no game action for <method>OcuRush.Engine.Config.SeatActionIdle</method> seconds (300), the holder's next request sets <b>noticeAt</b>, which <method>ViewOf</method> shows as <b>idleNotice</b>; any request ends the seat
/// <method>OcuRush.Engine.Config.SeatNotice</method> seconds (60) after <b>noticeAt</b> while a place still waits. A game action (<b>action</b> 1 of <method>Gate</method>) stamps <b>lastAction</b> and clears the notice;
/// a heartbeat or a state read never does. A gated request that finds no place waiting clears the notice and starts the game-action clock again (it stamps <b>lastAction</b>), so the 300
/// seconds count only while a place waits. The callers are the engine's routes
/// (<method>OcuRush.Engine.Turn.Route</method>), which run in the privileged routine application's role, and tests. <method>OcuRush.Engine.Restart</method> clears the seat at every production start.
/// <method>Age</method> is called by the unit classes, and by the contract and page specs
/// through an iris session on a throwaway stack; no route and no <b>Turn.Route</b> action reaches it. The class writes nothing to the current device
/// and no seat row to <class>OcuRush.Engine.Log</class>.</p>
Class OcuRush.Engine.Seat Extends %RegisteredObject
{

/// The characters of a token.
Parameter ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";

/// The length of a token: 32 bytes in base64url without padding.
Parameter TOKENLENGTH = 43;

/// The seconds a failed handover waits before it is tried again: while the stamp <b>("retry")</b> is no later than now and less than this old,
/// <method>Gate</method> says no handover is due and <method>Handover</method> runs no reset.
Parameter RETRYSECONDS = 30;

/// The seconds of the seat clock, an elapsed-time counter (the seat timeout, AD-19's listed exception).
ClassMethod Now() As %Numeric
{
    Return $ZHorolog
}

/// The reading of <method>Now</method> for the other members, by name: the seat's one clock (AD-19) is <method>Now</method> alone.
ClassMethod Clock() As %Numeric
{
    Return $ClassMethod("OcuRush.Engine.Seat", "Now")
}

/// A new token: 32 bytes of the system's cryptographic generator as 43 characters of base64url without padding.
ClassMethod NewToken() As %String
{
    Set tText = $System.Encryption.Base64Encode($System.Encryption.GenCryptRand(32), 1)
    Return $Translate($Translate(tText, "+/", "-_"), "=")
}

/// 1 when <var>token</var> is exactly 43 characters of the token alphabet. A header that is not such a string counts as no token and is never looked up.
ClassMethod Valid(token As %String) As %Boolean
{
    Return ($Length(token) = ..#TOKENLENGTH) && ($Translate(token, ..#ALPHABET) = "")
}

/// The SHA-256 of <var>token</var> in lowercase hex (64 characters); "" for a token that is not <method>Valid</method>.
ClassMethod Hash(token As %String) As %String
{
    If '..Valid(token) Return ""
    Set tRaw = $System.Encryption.SHAHash(256, token), tHex = ""
    For i = 1:1:$Length(tRaw) {
        Set tHex = tHex _ $Extract("0123456789abcdef", ($Ascii(tRaw, i) \ 16) + 1) _ $Extract("0123456789abcdef", ($Ascii(tRaw, i) # 16) + 1)
    }
    Return tHex
}

/// The view <b>{status, position}</b> of the token whose hash is <var>hash</var>: <b>seated</b> (position null, and <b>idleNotice</b>, <b>{passesIn}</b> with the whole seconds left until the
/// seat passes while the idle notice runs, else null), <b>queued</b> (the place, 1 is next) or
/// <b>none</b> (position null). Under the world lock the caller holds. Pure but for its read of the store.
ClassMethod ViewOf(hash As %String) As %DynamicObject
{
    Set tWhere = $Select(hash = "": "", 1: $Get(^OcuRush.Seat("token", hash)))
    If tWhere = "seat" {
        Set tNoticeAt = $ListGet($Get(^OcuRush.Seat("seat")), 5)
        If tNoticeAt = "" Return {"status": "seated", "position": null, "idleNotice": null}
        Set tLeft = tNoticeAt + ##class(OcuRush.Engine.Config).SeatNotice() - ..Clock()
        Return {"status": "seated", "position": null, "idleNotice": {"passesIn": ($Select(tLeft <= 0: 0, tLeft = (tLeft \ 1): tLeft, 1: (tLeft \ 1) + 1))}}
    }
    If tWhere = "" Return {"status": "none", "position": null}
    Set tPosition = 0, tSeq = ""
    For {
        Set tSeq = $Order(^OcuRush.Seat("queue", tSeq))
        Quit:tSeq=""
        Set tPosition = tPosition + 1
        If tSeq = tWhere Return {"status": "queued", "position": (tPosition)}
    }
    Return {"status": "none", "position": null}
}

/// The view (<method>ViewOf</method>) of <var>token</var>, read under the world lock and changing nothing; <b>none</b> for a token that is not <method>Valid</method>.
ClassMethod View(token As %String) As %DynamicObject
{
    Set tTaken = $$$ISOK(##class(OcuRush.Engine.WorldLock).Take())
    Set tView = ..ViewOf(..Hash(token))
    If tTaken Do ##class(OcuRush.Engine.WorldLock).Release()
    Return tView
}

/// 1 while the seat holds a player, 0 when it is empty. It reads the seat as it is and applies no rule: <method>Gate</method> applies the idle rule, so a caller
/// that needs the answer of a request runs <method>Gate</method> with no token first (the installer's reload does, so that a seat past its idle time does not refuse it).
ClassMethod Held() As %Boolean
{
    Return $Get(^OcuRush.Seat("seat")) '= ""
}

/// The step of every gated request, under the world lock (10 seconds): drops the places that have expired (no request that carried their token for more than
/// <method>OcuRush.Engine.Config.QueueIdle</method> seconds), then applies the seat's idle rule (it ends after more than <method>OcuRush.Engine.Config.SeatIdleWaiting</method>
/// seconds without activity while a live place waits, otherwise after more than <method>OcuRush.Engine.Config.SeatIdleAlone</method>), then the idle rule of the class description, then stamps the activity of <var>token</var> (a
/// <method>Valid</method> token that holds the seat or a place), so a refused or busy request counts too. <var>action</var> is 1 for a request that is a game action (a new game, an
/// advance or a choice, also when refused): a seated token's request then stamps its last game action and clears the idle notice. <var>view</var> returns the token's view
/// (<method>ViewOf</method>) after that and <var>handover</var> is 1 when the seat is empty, a place waits and no failed handover is waiting out its
/// <parameter>RETRYSECONDS</parameter> (<method>RetryWaiting</method>), so that a handover is due. Returns an error, changing
/// nothing, when the world lock was not taken.
ClassMethod Gate(token As %String, Output view As %DynamicObject, Output handover As %Boolean, action As %Boolean = 0) As %Status
{
    Set view = {"status": "none", "position": null}, handover = 0
    Set tSC = ##class(OcuRush.Engine.WorldLock).Take()
    If $$$ISERR(tSC) Return tSC
    Try {
        Set tNow = ..Clock()
        Do ..Expire(tNow)
        Set tSeat = $Get(^OcuRush.Seat("seat"))
        Set tWaiting = ($Order(^OcuRush.Seat("queue", "")) '= "")
        If tSeat '= "" {
            Set tLimit = $Select(tWaiting: ##class(OcuRush.Engine.Config).SeatIdleWaiting(), 1: ##class(OcuRush.Engine.Config).SeatIdleAlone())
            Set tNoticeAt = $ListGet(tSeat, 5)
            If ($List(tSeat, 3) > tNow) || ((tNow - $List(tSeat, 3)) > tLimit) {
                Do ..EndSeat()
            } ElseIf tWaiting && (tNoticeAt '= "") && ((tNow - tNoticeAt) >= ##class(OcuRush.Engine.Config).SeatNotice()) {
                Do ..EndSeat()
            }
        }
        Set tHash = ..Hash(token)
        If tHash '= "" {
            Set tWhere = $Get(^OcuRush.Seat("token", tHash))
            If tWhere = "seat" {
                Set tSeat = ^OcuRush.Seat("seat")
                Set tAction = $ListGet(tSeat, 4, $List(tSeat, 2)), tNoticeAt = $ListGet(tSeat, 5)
                If action Set tAction = tNow, tNoticeAt = ""
                If 'tWaiting {
                    Set tAction = tNow, tNoticeAt = ""
                } ElseIf (tNoticeAt = "") && ((tNow - tAction) >= ##class(OcuRush.Engine.Config).SeatActionIdle()) {
                    Set tNoticeAt = tNow
                }
                Set ^OcuRush.Seat("seat") = $ListBuild($List(tSeat, 1), $List(tSeat, 2), tNow, tAction, tNoticeAt)
            } ElseIf tWhere '= "" {
                Set tPlace = ^OcuRush.Seat("queue", tWhere)
                Set ^OcuRush.Seat("queue", tWhere) = $ListBuild($List(tPlace, 1), $List(tPlace, 2), tNow)
            }
        }
        If ($Get(^OcuRush.Seat("seat")) '= "") && 'tWaiting {
            Set tSeat = ^OcuRush.Seat("seat")
            Set ^OcuRush.Seat("seat") = $ListBuild($List(tSeat, 1), $List(tSeat, 2), $List(tSeat, 3), tNow, "")
        }
        Set view = ..ViewOf(tHash)
        Set handover = ($Get(^OcuRush.Seat("seat")) = "") && ($Order(^OcuRush.Seat("queue", "")) '= "") && '..RetryWaiting(tNow)
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ##class(OcuRush.Engine.WorldLock).Release()
    Return tSC
}

/// 1 while the stamp <b>("retry")</b> of a failed handover is no later than <var>now</var> and less than <parameter>RETRYSECONDS</parameter> old; 0 when there is no stamp, it is
/// that old or older, or it is later than <var>now</var> (the counter started again), which counts as expired like every other seat time. Under the world lock the caller holds.
ClassMethod RetryWaiting(now As %Numeric) As %Boolean [ Private ]
{
    Set tStamp = $Get(^OcuRush.Seat("retry"))
    If tStamp = "" Return 0
    Return (tStamp <= now) && ((now - tStamp) < ..#RETRYSECONDS)
}

/// Joins <var>token</var> (a <method>Valid</method> token that holds no seat or place) as a place at the end of the queue, under the world lock. <var>reply</var> is
/// <b>{refusal}</b>: <b>queue-full</b> and nothing stored when <method>OcuRush.Engine.Config.QueueCap</method> live places already wait (the expired
/// ones were dropped by <method>Gate</method>), else "". A token that already holds the seat or a place is left as it is. Returns an error, changing nothing, when the
/// token is not valid or the world lock was not taken.
ClassMethod Join(token As %String, Output reply As %DynamicObject) As %Status
{
    Set reply = {"refusal": ""}
    Set tHash = ..Hash(token)
    If tHash = "" Return $$$ERROR($$$GeneralError, "A seat is joined with a token of the right format.")
    Set tSC = ##class(OcuRush.Engine.WorldLock).Take()
    If $$$ISERR(tSC) Return tSC
    Try {
        If $Get(^OcuRush.Seat("token", tHash)) = "" {
            Set tNow = ..Clock()
            Do ..Expire(tNow)
            If ..Places() >= ##class(OcuRush.Engine.Config).QueueCap() {
                Set reply.refusal = "queue-full"
            } Else {
                Set tSeq = $Increment(^OcuRush.Seat("next"))
                Set ^OcuRush.Seat("queue", tSeq) = $ListBuild(tHash, tNow, tNow)
                Set ^OcuRush.Seat("token", tHash) = tSeq
            }
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ##class(OcuRush.Engine.WorldLock).Release()
    Return tSC
}

/// Ends the seat or the place of <var>token</var> under the world lock, and does nothing for a token that holds neither. Returns an error when the
/// world lock was not taken.
ClassMethod Leave(token As %String) As %Status
{
    Set tHash = ..Hash(token)
    If tHash = "" Return $$$OK
    Set tSC = ##class(OcuRush.Engine.WorldLock).Take()
    If $$$ISERR(tSC) Return tSC
    Try {
        Set tWhere = $Get(^OcuRush.Seat("token", tHash))
        If tWhere = "seat" {
            Do ..EndSeat()
        } ElseIf tWhere '= "" {
            Kill ^OcuRush.Seat("queue", tWhere), ^OcuRush.Seat("token", tHash)
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ##class(OcuRush.Engine.WorldLock).Release()
    Return tSC
}

/// The handover (AD-10), run by <method>OcuRush.Engine.Turn.HandOver</method> while it holds the turn (<class>OcuRush.Engine.TurnLock</class>, taken first, as the lock order says, and by
/// <class>OcuRush.Engine.Turn</class> only): under the world lock it checks again that the seat is empty and that a place waits; outside the world lock it runs
/// <method>OcuRush.Engine.Reset.NewGame</method>; then, under the world lock, it admits the head of the queue. <var>done</var> is 1 when a visitor was admitted.
/// The due check applies <method>Gate</method>'s rule again, including the wait after a failed reset (<method>RetryWaiting</method>), so a request that waited for the turn behind a
/// failed handover runs no second reset. When the reset fails, nobody is admitted, the stamp <b>("retry")</b> is written under the world lock, and the first request
/// at least <parameter>RETRYSECONDS</parameter> later tries again; <var>message</var> then holds the status text of the reset, which holds no token.
/// Returns OK for that and for a handover that was no longer due, and an error for a world lock that was not taken. The caller holds the engine role.
ClassMethod Handover(Output done As %Boolean, Output message As %String) As %Status
{
    Set done = 0, message = ""
    Set tSC = $$$OK
    Try {
        Set tDue = 0
        $$$ThrowOnError(##class(OcuRush.Engine.WorldLock).Take())
        Try {
            Set tNow = ..Clock()
            Do ..Expire(tNow)
            Set tDue = ($Get(^OcuRush.Seat("seat")) = "") && ($Order(^OcuRush.Seat("queue", "")) '= "") && '..RetryWaiting(tNow)
        } Catch exDue {
            Set tSC = exDue.AsStatus()
        }
        Do ##class(OcuRush.Engine.WorldLock).Release()
        $$$ThrowOnError(tSC)
        If tDue {
            Set tReset = ##class(OcuRush.Engine.Reset).NewGame()
            If $$$ISERR(tReset) {
                Set message = ##class(OcuRush.Engine.Log).StatusText(tReset)
                $$$ThrowOnError(##class(OcuRush.Engine.WorldLock).Take())
                Try {
                    Set ^OcuRush.Seat("retry") = ..Clock()
                } Catch exStamp {
                    Set tSC = exStamp.AsStatus()
                }
                Do ##class(OcuRush.Engine.WorldLock).Release()
            } Else {
                $$$ThrowOnError(##class(OcuRush.Engine.WorldLock).Take())
                Try {
                    Do ..Expire(..Clock())
                    Set done = ..Admit()
                } Catch exAdmit {
                    Set tSC = exAdmit.AsStatus()
                }
                Do ##class(OcuRush.Engine.WorldLock).Release()
            }
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Return tSC
}

/// Admits the head of the queue as the seat when the seat is empty, under the world lock the caller holds, and removes the stamp <b>("retry")</b> of a failed handover. Returns 1 when one was admitted.
ClassMethod Admit() As %Boolean
{
    If $Get(^OcuRush.Seat("seat")) '= "" Return 0
    Set tSeq = $Order(^OcuRush.Seat("queue", ""), 1, tPlace)
    If tSeq = "" Return 0
    Set tNow = ..Clock()
    Kill ^OcuRush.Seat("queue", tSeq)
    Set ^OcuRush.Seat("seat") = $ListBuild($List(tPlace, 1), tNow, tNow, tNow, "")
    Set ^OcuRush.Seat("token", $List(tPlace, 1)) = "seat"
    Kill ^OcuRush.Seat("retry")
    Return 1
}

/// The places that wait now, which the caller has just made live with <method>Expire</method>.
ClassMethod Places() As %Integer
{
    Set tCount = 0, tSeq = ""
    For {
        Set tSeq = $Order(^OcuRush.Seat("queue", tSeq))
        Quit:tSeq=""
        Set tCount = tCount + 1
    }
    Return tCount
}

/// Drops every place whose last request is more than <method>OcuRush.Engine.Config.QueueIdle</method> seconds before <var>now</var>, or later than <var>now</var>.
/// Under the world lock the caller holds.
ClassMethod Expire(now As %Numeric) [ Private ]
{
    Set tLimit = ##class(OcuRush.Engine.Config).QueueIdle(), tSeq = ""
    For {
        Set tSeq = $Order(^OcuRush.Seat("queue", tSeq), 1, tPlace)
        Quit:tSeq=""
        If ($List(tPlace, 3) > now) || ((now - $List(tPlace, 3)) > tLimit) {
            Kill ^OcuRush.Seat("token", $List(tPlace, 1)), ^OcuRush.Seat("queue", tSeq)
        }
    }
}

/// Ends the seat: removes it and its token entry. Under the world lock the caller holds.
ClassMethod EndSeat() [ Private ]
{
    Set tSeat = $Get(^OcuRush.Seat("seat"))
    If tSeat '= "" Kill ^OcuRush.Seat("token", $List(tSeat, 1))
    Kill ^OcuRush.Seat("seat")
}

/// The state a visitor without the seat reads (the phase <b>queue</b>): <b>{seat: <var>seat</var>, game: {season: the active season's id, day: 0, date: the season's day-0 date,
/// phase: "queue"}, scenes: [], board: null, result: null, weather: null, overnight: null, dashboard: null, teaser: <method>OcuRush.Engine.Config.TeaserLink</method> or null}</b>. It reads no game row and makes no product call, so it holds nothing of the game
/// being played. Returns an error when no season is active.
ClassMethod QueueView(seat As %DynamicObject, Output state As %DynamicObject) As %Status
{
    Set state = ""
    Set tSC = ##class(OcuRush.Season.Active).Copy(.tSeason)
    If $$$ISERR(tSC) Return tSC
    Set state = {"seat": (seat), "game": {"season": (##class(OcuRush.Season.Active).Id()), "day": 0, "date": (tSeason.dayZero), "phase": "queue"}, "scenes": [], "board": null, "result": null, "weather": null, "overnight": null, "dashboard": null, "teaser": null}
    If ##class(OcuRush.Engine.Config).TeaserLink() '= "" Set state.teaser = ##class(OcuRush.Engine.Config).TeaserLink()
    Return $$$OK
}

/// The seat's state for the health route: <b>{seat, queue}</b>, <b>seat</b> being <b>taken</b> while the seat holds a player that the idle rules (the activity limit and the notice's pass)
/// have not ended and <b>free</b> otherwise, and <b>queue</b> the places that have not expired. Reads the store and the clock only; it takes no lock, writes nothing and counts as no activity (AD-10).
ClassMethod Status() As %DynamicObject
{
    Set tNow = ..Clock(), tQueueIdle = ##class(OcuRush.Engine.Config).QueueIdle()
    Set tPlaces = 0, tSeq = ""
    For {
        Set tSeq = $Order(^OcuRush.Seat("queue", tSeq), 1, tPlace)
        Quit:tSeq=""
        If ($List(tPlace, 3) <= tNow) && ((tNow - $List(tPlace, 3)) <= tQueueIdle) Set tPlaces = tPlaces + 1
    }
    Set tSeat = $Get(^OcuRush.Seat("seat")), tTaken = 0
    If tSeat '= "" {
        Set tLimit = $Select(tPlaces > 0: ##class(OcuRush.Engine.Config).SeatIdleWaiting(), 1: ##class(OcuRush.Engine.Config).SeatIdleAlone())
        Set tNoticeAt = $ListGet(tSeat, 5)
        Set tTaken = ($List(tSeat, 3) <= tNow) && ((tNow - $List(tSeat, 3)) <= tLimit)
        If tTaken && (tPlaces > 0) && (tNoticeAt '= "") && ((tNow - tNoticeAt) >= ##class(OcuRush.Engine.Config).SeatNotice()) Set tTaken = 0
    }
    Return {"seat": ($Select(tTaken: "taken", 1: "free")), "queue": (tPlaces)}
}

/// Empties the seat, the queue, the token index and the stamp of a failed handover, under the world lock when it can be taken.
/// <method>OcuRush.Engine.Restart.Run</method> calls it at every production start; no route reaches it.
ClassMethod Clear()
{
    Set tTaken = $$$ISOK(##class(OcuRush.Engine.WorldLock).Take())
    Kill ^OcuRush.Seat
    If tTaken Do ##class(OcuRush.Engine.WorldLock).Release()
}

/// Test support, called by <b>OcuRush.Test.*</b> classes and by the contract and page specs through an iris session on a throwaway stack: moves the times of the seat, of every place
/// and the stamp of a failed handover back by <var>seconds</var>, as if that long had passed without a request. No route and no <b>Turn.Route</b> action reaches it.
ClassMethod Age(seconds As %Numeric)
{
    If $Get(^OcuRush.Seat("retry")) '= "" Set ^OcuRush.Seat("retry") = ^OcuRush.Seat("retry") - seconds
    If $Get(^OcuRush.Seat("seat")) '= "" {
        Set tSeat = ^OcuRush.Seat("seat")
        Set tAction = $ListGet(tSeat, 4, $List(tSeat, 2)), tNoticeAt = $ListGet(tSeat, 5)
        Set ^OcuRush.Seat("seat") = $ListBuild($List(tSeat, 1), $List(tSeat, 2) - seconds, $List(tSeat, 3) - seconds, tAction - seconds, $Select(tNoticeAt = "": "", 1: tNoticeAt - seconds))
    }
    Set tSeq = ""
    For {
        Set tSeq = $Order(^OcuRush.Seat("queue", tSeq), 1, tPlace)
        Quit:tSeq=""
        Set ^OcuRush.Seat("queue", tSeq) = $ListBuild($List(tPlace, 1), $List(tPlace, 2) - seconds, $List(tPlace, 3) - seconds)
    }
}

}
