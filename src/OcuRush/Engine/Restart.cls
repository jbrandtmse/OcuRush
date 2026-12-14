/// The start duty (AD-18): what the engine does once for every start of the production, which an instance start also is. A game never survives a
/// start, so the duty gives the service user a new password (<method>OcuRush.Product.ServiceUser.EnsureServiceUser</method>), clears the seat and
/// the queue (<method>OcuRush.Engine.Seat.Clear</method>), starts a new game unless the game is at day 0 and not <b>resetting</b>
/// (<method>OcuRush.Engine.Reset.NewGame</method>) and purges the engine log (<method>OcuRush.Engine.Log.Purge</method>), then records the start as done and writes one
/// <b>restart</b> row of the engine log.
/// <p>The first pass of <b>OcuRush Entry</b> after a start runs it (<class>OcuRush.Production.DecisionAdapter</class>): <method>Due</method> compares
/// <b>^OcuRush.Start("done")</b>, the start the duty last finished for, with <method>OcuRush.Product.Production.ProductionStartedAt</method>, the start
/// now. The installer records the start that is current when it finishes (<method>OcuRush.Install.Installer.Run</method>) and removes the record when it begins, so
/// no duty runs during an install, and the duty runs at most once for a start. <method>Run</method> holds the turn (<method>OcuRush.Engine.Turn.Hold</method>); when
/// the turn is held it does nothing and the next pass tries again. A duty that fails writes a <b>restart-failed</b> failure row and stamps
/// <b>^OcuRush.Start("retry")</b> with the second of the seat clock (<method>OcuRush.Engine.Seat.Clock</method>); <method>Due</method> is 0 for
/// <parameter>RETRYSECONDS</parameter> after it, as for a failed handover. <method>Ready</method> says the duty has finished for the start now, which health reports.
/// The class takes no password and writes none.</p>
Class OcuRush.Engine.Restart Extends %RegisteredObject
{

/// The seconds a failed duty waits before it is tried again.
Parameter RETRYSECONDS = 30;

/// The <b>Source</b> of the engine log's rows of the duty.
Parameter SOURCE = "OcuRush.Engine.Restart:Run";

/// 1 when the duty is due: <b>^OcuRush.Start("done")</b> is defined, it differs from the start of the production now, the production has started, and no failure of the
/// duty happened less than <parameter>RETRYSECONDS</parameter> ago (a stamp later than now counts as expired, as every seat time does). Writes nothing.
ClassMethod Due() As %Boolean
{
    If '$Data(^OcuRush.Start("done")) Return 0
    Set tStart = ##class(OcuRush.Product.Production).ProductionStartedAt()
    If (tStart = "") || (tStart = $Get(^OcuRush.Start("done"))) Return 0
    Set tRetry = $Get(^OcuRush.Start("retry"))
    If tRetry '= "" {
        Set tNow = ##class(OcuRush.Engine.Seat).Clock()
        If (tRetry <= tNow) && ((tNow - tRetry) < ..#RETRYSECONDS) Return 0
    }
    Return 1
}

/// 1 when the duty has finished for the start of the production now.
ClassMethod Ready() As %Boolean
{
    Set tStart = ##class(OcuRush.Product.Production).ProductionStartedAt()
    Return (tStart '= "") && ($Get(^OcuRush.Start("done")) = tStart)
}

/// Runs the duty when it is <method>Due</method> (see the class description), checked again once the turn is held, so that two callers run it once between them. Does nothing, and returns OK, when it is not due or the turn is held. Returns the error that
/// stopped it, after the failure row and the retry stamp are written.
ClassMethod Run() As %Status
{
    If '..Due() Return $$$OK
    If $$$ISERR(##class(OcuRush.Engine.Turn).Hold()) Return $$$OK
    If '..Due() {
        Do ##class(OcuRush.Engine.Turn).Free()
        Return $$$OK
    }
    Set tSC = $$$OK
    Try {
        Set tStart = ##class(OcuRush.Product.Production).ProductionStartedAt()
        $$$ThrowOnError(##class(OcuRush.Product.ServiceUser).EnsureServiceUser())
        Do ##class(OcuRush.Engine.Seat).Clear()
        Set tGame = ##class(OcuRush.Store.Game).Current()
        If '$IsObject(tGame) || (tGame.Day '= 0) || (tGame.Status = "resetting") {
            $$$ThrowOnError(##class(OcuRush.Engine.Reset).NewGame())
        }
        $$$ThrowOnError(##class(OcuRush.Engine.Log).Purge(##class(OcuRush.Engine.Config).LogKeptDays()))
        Set ^OcuRush.Start("done") = tStart
        Kill ^OcuRush.Start("retry")
        Do ##class(OcuRush.Engine.Log).Notice(..#SOURCE, "restart", "The production started again: the service password, the seat, the queue and the game were set up anew.", ##class(OcuRush.Engine.Reset).Run())
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    If $$$ISERR(tSC) {
        Set ^OcuRush.Start("retry") = ##class(OcuRush.Engine.Seat).Clock()
        Do ##class(OcuRush.Engine.Log).Failure(..#SOURCE, "restart-failed", ##class(OcuRush.Engine.Log).StatusText(tSC), ##class(OcuRush.Engine.Reset).Run())
    }
    Do ##class(OcuRush.Engine.Turn).Free()
    Return tSC
}

}
