/// The one rule for good stock (AD-14): a lot is <b>good</b> on a game date when it holds some quantity and does
/// not expire within the next <parameter>MINDAYS</parameter> days. <method>Good</method> and <method>Next</method> are pure: they
/// read only the values they are given. Packing in <class>OcuRush.Engine.World</class> takes from good lots in the order
/// <method>Good</method> returns them, <method>Next</method> is the first of them, and any other reader of good stock uses these
/// functions instead of a rule of its own. The date test itself is <method>IsGood</method>, which every reader of the window uses, among them the
/// dashboard's expiring figure (<class>OcuRush.BI.Figures</class>). <method>NextInStock</method> reads the warehouse's stock through the product's data API
/// and answers with <method>Next</method>; it is the one function that <b>GET /lots/next/&lt;itemId&gt;</b> serves.
Class OcuRush.Engine.Lots Extends %RegisteredObject
{

/// The days before expiry from which a lot is no longer good stock (AD-14's default).
Parameter MINDAYS = 21;

/// The words of the refusal <b>not-found</b> of <method>NextInStock</method>: no lot of the item is good.
Parameter NOLOTTEXT = "No lot of this item in stock expires more than minDays days after the asOf date.";

/// 1 when a lot that expires at <var>expires</var> (an ISO date or date-time text; its first ten characters are the date) is good on the game date <var>asOf</var> (an ISO date),
/// that is, when that date is after <var>asOf</var> plus <var>minDays</var> days. A lot that expires on that date is not good. Pure: it reads only its arguments.
ClassMethod IsGood(expires As %String, asOf As %String, minDays As %Integer = {..#MINDAYS}) As %Boolean
{
    Set tLimit = $ZDate($ZDateH($Extract(asOf, 1, 10), 3) + minDays, 3)
    Return ''($Extract(expires, 1, 10) ] tLimit)
}

/// The good lots of <var>lots</var> (a dynamic array of objects with <b>uid</b>, <b>productId</b>,
/// <b>siteLocationId</b>, <b>quantity</b> and <b>expirationDate</b>, an ISO date or date-time text) for the part
/// <var>item</var>, as a dynamic array of the same objects in packing order: earliest <b>expirationDate</b> text
/// first, then lowest <b>uid</b> text. A lot is good when its <b>productId</b> is <var>item</var>, its <b>quantity</b>
/// is above 0 and the date of its <b>expirationDate</b> (the first ten characters) is after <var>asOf</var> (an ISO date, the
/// game date) plus <var>minDays</var> days; a lot that expires on that date is not good. A non-empty
/// <var>location</var> keeps only the lots of that <b>siteLocationId</b>.
ClassMethod Good(lots As %DynamicArray, item As %String, asOf As %String, minDays As %Integer = {..#MINDAYS}, location As %String = "") As %DynamicArray
{
    Kill tOrder
    Set tN = 0
    Set tIter = lots.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        If tLot.productId '= item Continue
        If (location '= "") && (tLot.siteLocationId '= location) Continue
        If +tLot.quantity <= 0 Continue
        If '..IsGood(tLot.expirationDate, asOf, minDays) Continue
        Set tN = tN + 1
        Set tOrder("d" _ tLot.expirationDate, "u" _ tLot.uid, tN) = tLot
    }
    Set tGood = []
    Set tDate = ""
    For {
        Set tDate = $Order(tOrder(tDate))
        Quit:tDate=""
        Set tUid = ""
        For {
            Set tUid = $Order(tOrder(tDate, tUid))
            Quit:tUid=""
            Set tK = ""
            For {
                Set tK = $Order(tOrder(tDate, tUid, tK), 1, tLot)
                Quit:tK=""
                Do tGood.%Push(tLot)
            }
        }
    }
    Return tGood
}

/// The lot to pack next: the first of <method>Good</method>'s lots (same arguments, no location), or "" when no lot is good.
/// It has no rule of its own.
ClassMethod Next(lots As %DynamicArray, item As %String, asOf As %String, minDays As %Integer = {..#MINDAYS}) As %DynamicObject
{
    Set tGood = ..Good(lots, item, asOf, minDays)
    Return $Select(tGood.%Size(): tGood.%Get(0), 1: "")
}

/// The lot of the part <var>itemId</var> that expires next, read from the warehouse's stock as the product holds it now
/// (<b>productinventories</b> of the data API, one page, with the run alone as the call context: no day and no event uid, so the read, like
/// the state's own reads, appears in neither call list of <class>OcuRush.Engine.State</class>'s <b>real</b> block). <var>asOf</var> is the
/// ISO date to apply the rule on: "" means the game date (<method>OcuRush.Engine.Clock.Today</method>), and with no game row the active
/// season's day-zero date. <var>minDays</var> is the days before expiry: "" means <parameter>MINDAYS</parameter>. The arguments are trusted;
/// the route checks them. On success <var>answer</var> is <b>{itemId, asOf, minDays, lot: {uid, productId, siteLocationId, quantity,
/// expirationDate, daysLeft}}</b>, where the lot is <method>Next</method>'s and <b>daysLeft</b> is the whole days from <var>asOf</var> to the date it
/// expires. When there is no date to use, <var>code</var> is <b>no-game</b> and nothing is read; when no lot is good, <var>code</var> is
/// <b>not-found</b>; <var>text</var> holds the words of either. A failed read is an error status, and <var>answer</var> and <var>code</var>
/// are then "". Writes only the call log row of the gateway's read, and only for the first <method>OcuRush.Engine.Config.PublicCallCap</method> reads of a run: the reads are counted in
/// <b>^OcuRush.PublicCalls(run)</b> (a new game forgets the count), and a read past the cap is answered and writes no row, while one <b>failure</b> row with the code <b>call-log-full</b> is written
/// to <class>OcuRush.Engine.Log</class> for the run.
ClassMethod NextInStock(itemId As %String, asOf As %String, minDays As %String, Output answer As %DynamicObject, Output code As %String, Output text As %String) As %Status
{
    Set answer = "", code = "", text = ""
    Try {
        Set tMinDays = $Select(minDays = "": ..#MINDAYS, 1: +minDays)
        Set tAsOf = asOf
        If tAsOf = "" Set tAsOf = ##class(OcuRush.Engine.Clock).Today()
        If tAsOf = "" {
            If ##class(OcuRush.Season.Active).Id() '= "" {
                $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
                Set tAsOf = tSeason.dayZero
            }
        }
        If tAsOf = "" {
            Set code = "no-game", text = ##class(OcuRush.Engine.State).#NOGAMETEXT
            Return $$$OK
        }
        Set tRun = ##class(OcuRush.Engine.Reset).Run()
        Set tCount = $Increment(^OcuRush.PublicCalls(tRun))
        Set tContext = {"run": (tRun)}
        If tCount > ##class(OcuRush.Engine.Config).PublicCallCap() {
            Do tContext.%Set("log", 0, "number")
            If tCount = (##class(OcuRush.Engine.Config).PublicCallCap() + 1) {
                Do ##class(OcuRush.Engine.Log).Failure("OcuRush.Engine.Lots:NextInStock", "call-log-full", "The public reads of the next lot to pack have filled their share of the call log (" _ ##class(OcuRush.Engine.Config).PublicCallCap() _ " rows for this run), so further reads are answered and write no call-log row.", tRun)
            }
        }
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tStock, 1000, tContext))
        Set tLot = ..Next(tStock, itemId, tAsOf, tMinDays)
        If '$IsObject(tLot) {
            Set code = "not-found", text = ..#NOLOTTEXT
            Return $$$OK
        }
        Set tDaysLeft = $ZDateH($Extract(tLot.expirationDate, 1, 10), 3) - $ZDateH(tAsOf, 3)
        Set answer = {"itemId": (itemId), "asOf": (tAsOf), "minDays": (+tMinDays), "lot": {"uid": (tLot.uid), "productId": (tLot.productId), "siteLocationId": (tLot.siteLocationId), "quantity": (+tLot.quantity), "expirationDate": (tLot.expirationDate), "daysLeft": (tDaysLeft)}}
    } Catch ex {
        Set answer = "", code = "", text = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

}
