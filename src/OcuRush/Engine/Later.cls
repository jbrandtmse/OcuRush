/// Later effects (Story 3.4, U-61): the effects of an option that carry <b>after</b> and <b>overnight</b> in the season's content (AD-4, AD-6).
/// When a choice is carried out, <method>Split</method> keeps them apart from the effects that apply at once, and
/// <method>OcuRush.Engine.Choice.Carry</method> stores each as an <class>OcuRush.Store.Consequence</class> row, due on the decision's day plus <b>after</b>.
/// The advance that reaches the due day applies them in two steps, as the world step does (AD-2). <method>Work</method> runs
/// before the world lock, after the day's world step was planned: for each due row it reads the lot's facts
/// (<method>OcuRush.Engine.Choice.Facts</method>, the reads a choice makes for its effects of the day), sets the lot's quantity to what the world step leaves of it that
/// morning (chained across the entries that fall on one lot), works the effect out with <method>OcuRush.Engine.Choice.Effects</method> (<method>Resolve</method>:
/// pure), and composes the overnight entry (<method>OcuRush.Engine.Composer.LaterFigures</method>, <method>Fill</method>). <method>Apply</method> runs under
/// the caller's world lock and in its transaction, with no REST call: it writes the lot's quantity and the ledger lines through the gateway
/// (<parameter>GATEWAY</parameter>) and marks the rows <b>applied</b> with their entries. A later effect applies only a verb whose effect writes no product row
/// beyond the lot's quantity and the ledger: the loader admits only the verbs of the vocabulary's <b>later</b> entry, and <method>Resolve</method> refuses a verb
/// whose effect writes a product row with an error that names it.
/// A row whose work fails stops the advance that reaches its day (<method>Work</method> and <method>Apply</method> return the failing row's id in <var>failed</var>), and
/// <method>CountError</method> counts the failure for the row after the advance has rolled back: at <parameter>LATERATTEMPTS</parameter> failures the row is <b>failed</b>, one
/// <b>failure</b> row of the engine log says so (code <b>later-not-applied</b>), and the next advance goes on without it.
/// An entry that came to nothing (a lot with no units left, a fee of nothing) writes no line and has no overnight entry (its <b>view</b> is ""); its row is still marked <b>applied</b>.
/// <p>An <b>entry</b> of <method>Work</method> is <b>{id, sceneId, seq, optionId, take, lines, view}</b>: the row's id, the scene that caused it, the
/// effect's place, the option chosen, the lot's <b>{uid, before, after}</b> or "", the ledger lines <b>{uid, verb, account, amount, units, payload}</b> and the
/// overnight <b>view</b> <b>{scene, option, verb, decidedOn, text, figures, ledger}</b> ("" when there are no lines).</p>
Class OcuRush.Engine.Later Extends %RegisteredObject
{

/// The class whose methods write the lot's quantity and the ledger lines; a test double may name another.
Parameter GATEWAY = "OcuRush.Product.World";

/// The <b>Source</b> of the engine log's row of <method>CountError</method>.
Parameter LOGSOURCE = "OcuRush.Engine.Later:CountError";

/// The failures of the work on one consequence row after which the row is marked <b>failed</b> and the advance goes on without it: the first may be passing, and the
/// next advance is the second attempt (as <parameter>OcuRush.Engine.Choice.APPLYATTEMPTS</parameter> and <parameter>OcuRush.Engine.Advance.REPAIRATTEMPTS</parameter> are).
Parameter LATERATTEMPTS = 2;

/// The effects <var>effects</var> (a dynamic array of effects as <method>OcuRush.Engine.Choice.Seen</method> gives them) apart: <var>today</var> holds those
/// without <b>after</b> and <var>later</var> those with it, each in the order given. Pure.
ClassMethod Split(effects As %DynamicArray, Output today As %DynamicArray, Output later As %DynamicArray)
{
    Set today = [], later = []
    Set tIter = effects.%GetIterator()
    While tIter.%GetNext(, .tEffect) {
        If tEffect.%IsDefined("after") {
            Do later.%Push(tEffect)
        } Else {
            Do today.%Push(tEffect)
        }
    }
}

/// The uid of the ledger line number <var>n</var> of the later effect number <var>seq</var> of the scene <var>sceneId</var>:
/// <b>&lt;sceneId&gt;-later&lt;seq&gt;-L&lt;n&gt;</b>. Pure.
ClassMethod Uid(sceneId As %String, seq As %Integer, n As %Integer) As %String
{
    Return sceneId _ "-later" _ seq _ "-L" _ n
}

/// Works the due consequence <var>row</var> (an entry of <method>OcuRush.Store.Consequence.Due</method>) out for the lot as it stands that morning:
/// <var>facts</var> are the lot's facts (<method>OcuRush.Engine.Choice.Facts</method>) and <var>left</var> the lot's quantity after the day's world step and after the
/// consequences before this one. The effect, without <b>after</b> and <b>overnight</b>, is worked out by <method>OcuRush.Engine.Choice.Effects</method>; <var>take</var>
/// is its <b>{uid, before, after}</b> or "", <var>lines</var> its ledger lines, each <b>{uid, verb, account, amount, units, payload}</b> with the uid of
/// <method>Uid</method> and <b>decidedDay</b>, the row's day, added to its payload. An effect that writes a product row is an error that names its verb. Pure.
ClassMethod Resolve(row As %DynamicObject, facts As %DynamicObject, left As %Integer, Output take, Output lines As %DynamicArray) As %Status
{
    Set take = "", lines = []
    Try {
        Set tEffect = {}.%FromJSON(row.effect.%ToJSON())
        Do tEffect.%Remove("after")
        Do tEffect.%Remove("overnight")
        Set tFacts = {}.%FromJSON(facts.%ToJSON())
        Do tFacts.%Set("quantity", +left, "number")
        $$$ThrowOnError(##class(OcuRush.Engine.Choice).Effects([(tEffect)], tFacts, .tTake, .tLines, .tWrites))
        If tWrites.%Size() > 0 {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "The verb " _ tEffect.verb _ " writes product rows, and a later effect may not: the consequence " _ row.id _ " of the scene " _ row.sceneId _ " was not worked out."))
        }
        Set tN = 0
        Set tIter = tLines.%GetIterator()
        While tIter.%GetNext(, .tLine) {
            Set tN = tN + 1
            Do tLine.payload.%Set("decidedDay", row.day, "number")
            Do tLine.%Set("uid", ..Uid(row.sceneId, row.seq, tN))
            Do lines.%Push(tLine)
        }
        Set take = tTake
    } Catch ex {
        Set take = "", lines = []
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The overnight line <var>text</var> (the effect's <b>overnight</b>) with each <b>{slot}</b> replaced by the text of the figure of that slot in <var>figures</var>
/// (a dynamic array of <b>{slot, value, text, source}</b>), for the later effect of the consequence <var>row</var>. The slots allowed are the vocabulary's
/// <b>later</b> slots, and the line may be at most <parameter>OcuRush.Engine.Composer.OVERNIGHTMAX</parameter> characters. Throws a status that names the scene when a slot is
/// unknown or has no figure, or the line is too long. Pure.
ClassMethod Fill(sceneId As %String, text As %String, figures As %DynamicArray) As %String
{
    Kill tBy, tKnown
    Set tIter = figures.%GetIterator()
    While tIter.%GetNext(, .tFigure) {
        Set tBy(tFigure.slot) = tFigure.text
    }
    Set tSlots = ##class(OcuRush.Content.Vocabulary).Later().slots.%GetIterator()
    While tSlots.%GetNext(, .tSlot) {
        Set tKnown(tSlot) = ""
    }
    Return ##class(OcuRush.Engine.Composer).Filled(sceneId, "overnight line", text, .tBy, .tKnown, ##class(OcuRush.Engine.Composer).#OVERNIGHTMAX)
}

/// Works out the consequences due on day <var>day</var> (date <var>date</var>) of run <var>run</var>, before the world lock, in <var>entries</var>, a dynamic
/// array of the entries the class description names, in <b>SceneId</b> and <b>Seq</b> order. <var>stock</var> is the day's stock after the world step
/// (<method>OcuRush.Engine.World.Plan</method>); the quantity of each lot is the one it gives, chained across the entries on one lot, and <var>after</var> is
/// a copy of <var>stock</var> with each take applied, which the day's detectors read. Each due row is read again from the product, with the context
/// <b>{run, day, eventUid}</b> of the scene that caused it. Returns the first error (a read of the product, a verb that writes, a line too long) and then
/// leaves <var>entries</var> empty; nothing is written. <var>failed</var> is the id of the row whose work gave the error, "" when the error is none row's (the list of the due rows or
/// the season could not be read) and when there was no error. Makes product reads through the gateway and takes no lock.
ClassMethod Work(run As %Integer, day As %Integer, date As %String, stock As %DynamicArray, Output entries As %DynamicArray, Output after As %DynamicArray, Output failed As %String) As %Status
{
    Set entries = [], after = stock, failed = ""
    Try {
        Set tDue = ##class(OcuRush.Store.Consequence).Due(run, day)
        If 'tDue.%Size() Return $$$OK
        $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
        Set tAfter = [].%FromJSON(stock.%ToJSON())
        Kill tQuantity
        Set tIter = tAfter.%GetIterator()
        While tIter.%GetNext(, .tLot) {
            Set tQuantity(tLot.uid) = +tLot.quantity
        }
        Set tRows = tDue.%GetIterator()
        While tRows.%GetNext(, .tRow) {
            Set failed = tRow.id
            $$$ThrowOnError(##class(OcuRush.Engine.Choice).Facts(tRow.sceneId, run, {"kind": (tRow.kind), "day": (day)}, .tFacts))
            Set tLotId = tFacts.lot
            $$$ThrowOnError(..Resolve(tRow, tFacts, $Get(tQuantity(tLotId), 0), .tTake, .tLines))
            Set tView = ""
            If tLines.%Size() > 0 {
                Set tContext = {"run": (run), "day": (day), "eventUid": (tRow.sceneId)}
                $$$ThrowOnError(##class(OcuRush.Engine.Composer).LaterFigures(tFacts.item, tLotId, tTake, tLines, date, tContext, .tFigures))
                Set tUids = []
                Set tLineIter = tLines.%GetIterator()
                While tLineIter.%GetNext(, .tLine) {
                    Do tUids.%Push(tLine.uid)
                }
                Set tDecided = tSeason.days.GetAt(tRow.day).date
                Set tView = {"scene": (tRow.sceneId), "option": (tRow.optionId), "verb": (tRow.effect.verb), "decidedOn": (tDecided), "text": (..Fill(tRow.sceneId, tRow.effect.overnight, tFigures)), "figures": (tFigures), "ledger": (tUids)}
            }
            If tTake '= "" Set tQuantity(tLotId) = tTake.after
            Do entries.%Push({"id": (tRow.id), "sceneId": (tRow.sceneId), "seq": (tRow.seq), "optionId": (tRow.optionId), "take": (tTake), "lines": (tLines), "view": (tView)})
            Set failed = ""
        }
        Set tIter = tAfter.%GetIterator()
        While tIter.%GetNext(, .tLot) {
            Set tLot.quantity = tQuantity(tLot.uid)
        }
        Set after = tAfter
    } Catch ex {
        Set entries = [], after = stock
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// Applies the <var>entries</var> that <method>Work</method> made for day <var>day</var> (date <var>date</var>) of run <var>run</var>, under the caller's world lock and in
/// its transaction (<method>OcuRush.Engine.Advance.Commit</method>), after the day's world step. For each entry, in order: the lot's quantity
/// (<var>take</var>, through <b>SetLotQuantity</b>, which fails when the lot changed since it was read), each ledger line (<b>InsertLedger</b>: the line's uid, the run, the due
/// day, its date, the scene and option that caused it), then the consequence row <b>applied</b> with its entry
/// (<method>OcuRush.Store.Consequence.MarkApplied</method>, which fails unless the row is still <b>scheduled</b> and of the run). The writes go through
/// <parameter>GATEWAY</parameter>. No product, REST, cube or production call is made. The first error is returned and the caller's transaction undoes everything;
/// <var>failed</var> is the id of the entry whose write gave it, "" when there was no error.
ClassMethod Apply(run As %Integer, day As %Integer, date As %String, entries As %DynamicArray, Output failed As %String) As %Status
{
    Set failed = ""
    Try {
        Set tIter = entries.%GetIterator()
        While tIter.%GetNext(, .tEntry) {
            Set failed = tEntry.id
            If tEntry.take '= "" $$$ThrowOnError($ClassMethod(..#GATEWAY, "SetLotQuantity", tEntry.take.uid, tEntry.take.before, tEntry.take.after))
            Set tLines = tEntry.lines.%GetIterator()
            While tLines.%GetNext(, .tLine) {
                $$$ThrowOnError($ClassMethod(..#GATEWAY, "InsertLedger", tLine.uid, run, day, date, tEntry.sceneId, tEntry.optionId, tLine.verb, tLine.account, tLine.amount, tLine.%Get("units"), tLine.payload.%ToJSON()))
            }
            $$$ThrowOnError(##class(OcuRush.Store.Consequence).MarkApplied(tEntry.id, run, $Select($IsObject(tEntry.view): tEntry.view.%ToJSON(), 1: "")))
        }
        Set failed = ""
    } Catch ex {
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// Counts one failure of the work on the consequence row <var>id</var> of run <var>run</var> (<var>id</var> is what <method>Work</method> or <method>Apply</method> returned in <var>failed</var>),
/// under the world lock and in one transaction, only when no reset is under way and the current run is <var>run</var>
/// (<method>OcuRush.Store.Consequence.CountError</method>, which also counts only a row of the run that is still <b>scheduled</b>): the row's <b>Errors</b> rises by 1, and at
/// <parameter>LATERATTEMPTS</parameter> the row is marked <b>failed</b>, which is one <b>failure</b> row of the engine log, code <b>later-not-applied</b>, source <parameter>LOGSOURCE</parameter>,
/// with the run, the row's due day, the scene's id as subject and <var>text</var> (the error of the work) as words, written after the commit. A count that meets no condition changes
/// nothing. The lock is released on every path, and an error rolls the transaction back and is returned. Makes no product call. The caller holds no world lock.
ClassMethod CountError(id As %String, run As %Integer, text As %String = "") As %Status
{
    Set tSC = ##class(OcuRush.Engine.WorldLock).Take()
    If $$$ISERR(tSC) Return tSC
    Set tStarted = 0, tFailed = ""
    Try {
        TStart
        Set tStarted = 1
        If '##class(OcuRush.Engine.Reset).InProgress() && (##class(OcuRush.Engine.Reset).Run() = run) {
            $$$ThrowOnError(##class(OcuRush.Store.Consequence).CountError(id, run, ..#LATERATTEMPTS, .tFailed))
        }
        TCommit
        Set tStarted = 0
    } Catch ex {
        Set tSC = ex.AsStatus()
        Set tFailed = ""
        If tStarted TRollback 1
    }
    Do ##class(OcuRush.Engine.WorldLock).Release()
    If $IsObject(tFailed) Do ##class(OcuRush.Engine.Log).Failure(..#LOGSOURCE, "later-not-applied", text, run, tFailed.dueDay, tFailed.sceneId)
    Return tSC
}

}
