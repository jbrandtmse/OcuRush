/// The one rule for good stock (AD-14): a lot is <b>good</b> on a game date when it holds some quantity and does
/// not expire within the next <parameter>MINDAYS</parameter> days. Packing in <class>OcuRush.Engine.World</class> takes
/// from good lots in the order <method>Good</method> returns them, and any other reader of good stock uses this function
/// instead of a rule of its own. It is pure: it reads only the values it is given.
Class OcuRush.Engine.Lots Extends %RegisteredObject
{

/// The days before expiry from which a lot is no longer good stock (AD-14's default).
Parameter MINDAYS = 21;

/// The good lots of <var>lots</var> (a dynamic array of objects with <b>uid</b>, <b>productId</b>,
/// <b>siteLocationId</b>, <b>quantity</b> and <b>expirationDate</b>, an ISO date or date-time text) for the part
/// <var>item</var>, as a dynamic array of the same objects in packing order: earliest <b>expirationDate</b> text
/// first, then lowest <b>uid</b> text. A lot is good when its <b>productId</b> is <var>item</var>, its <b>quantity</b>
/// is above 0 and the date of its <b>expirationDate</b> (the first ten characters) is after <var>asOf</var> (an ISO date, the
/// game date) plus <var>minDays</var> days; a lot that expires on that date is not good. A non-empty
/// <var>location</var> keeps only the lots of that <b>siteLocationId</b>.
ClassMethod Good(lots As %DynamicArray, item As %String, asOf As %String, minDays As %Integer = {..#MINDAYS}, location As %String = "") As %DynamicArray
{
    Set tLimit = $ZDate($ZDateH($Extract(asOf, 1, 10), 3) + minDays, 3)
    Kill tOrder
    Set tN = 0
    Set tIter = lots.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        If tLot.productId '= item Continue
        If (location '= "") && (tLot.siteLocationId '= location) Continue
        If +tLot.quantity <= 0 Continue
        If '($Extract(tLot.expirationDate, 1, 10) ] tLimit) Continue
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

}
