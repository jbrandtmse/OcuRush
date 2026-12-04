/// The expiry detector (AD-2, AD-16): a first version of the next-good-lot rule, built on
/// <class>OcuRush.Engine.Lots</class>.<method>Good</method>, the one rule for good stock. It is pure: it reads only the values it
/// is given and no clock.
Class OcuRush.Engine.Expiry Extends %RegisteredObject
{

/// The facts of the day's expiry event, or "" when no lot crosses the line. <var>stock</var> is the stock as the day's world
/// step leaves it (a dynamic array of lots as the data API lists them), <var>previous</var> the ISO date of the day before
/// (the season's <b>dayZero</b> for day 1) and <var>date</var> the ISO date of the day. A lot <b>crosses the line</b> when
/// <method>OcuRush.Engine.Lots.Good</method> counts it good on <var>previous</var> and not good on <var>date</var>. The result is a
/// dynamic object <b>{item, lot, location, units, expiresOn, daysLeft, lots}</b> whose top-level facts are those of the lead lot, and
/// whose <b>lots</b> is a dynamic array of <b>{lot, item, location, units, expiresOn, daysLeft}</b>, one for every crossing lot, the
/// lead first: most <b>units</b>, then earliest <b>expiresOn</b>, then lowest <b>lot</b>. <b>daysLeft</b> is the whole days from
/// <var>date</var> to <b>expiresOn</b>.
ClassMethod Detect(stock As %DynamicArray, previous As %String, date As %String) As %DynamicObject
{
    Kill tItems, tOrder
    Set tIter = stock.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        Set tItems(tLot.productId) = ""
    }
    Set tToday = $ZDateH(date, 3)
    Set tItem = ""
    For {
        Set tItem = $Order(tItems(tItem))
        Quit:tItem=""
        Kill tNow
        Set tGood = ##class(OcuRush.Engine.Lots).Good(stock, tItem, date).%GetIterator()
        While tGood.%GetNext(, .tLot) {
            Set tNow(tLot.uid) = ""
        }
        Set tGood = ##class(OcuRush.Engine.Lots).Good(stock, tItem, previous).%GetIterator()
        While tGood.%GetNext(, .tLot) {
            If $Data(tNow(tLot.uid)) Continue
            Set tExpires = $Extract(tLot.expirationDate, 1, 10)
            Set tUnits = +tLot.quantity
            Set tOrder(-tUnits, tExpires, "u" _ tLot.uid) = {"lot": (tLot.uid), "item": (tItem), "location": (tLot.siteLocationId), "units": (tUnits), "expiresOn": (tExpires), "daysLeft": ($ZDateH(tExpires, 3) - tToday)}
        }
    }
    Set tLots = []
    Set tUnits = ""
    For {
        Set tUnits = $Order(tOrder(tUnits))
        Quit:tUnits=""
        Set tExpires = ""
        For {
            Set tExpires = $Order(tOrder(tUnits, tExpires))
            Quit:tExpires=""
            Set tKey = ""
            For {
                Set tKey = $Order(tOrder(tUnits, tExpires, tKey), 1, tCrossing)
                Quit:tKey=""
                Do tLots.%Push(tCrossing)
            }
        }
    }
    If tLots.%Size() = 0 Return ""
    Set tLead = tLots.%Get(0)
    Return {"item": (tLead.item), "lot": (tLead.lot), "location": (tLead.location), "units": (tLead.units), "expiresOn": (tLead.expiresOn), "daysLeft": (tLead.daysLeft), "lots": (tLots)}
}

}
