/// The day's world step (DW-1, DW-9), in two calls. <method>Plan</method> runs before the world lock is taken: it reads
/// the shipments still on the road, the demand plan, the bill of materials and the stock through the documented data
/// API, takes its dates and its slip rule from the active season's accepted copy, and works out which trucks slip, the day's new lots, the lots it takes
/// from and the trucks that land. When the season has a slip rule and a named late truck is due that day, <method>Plan</method> also reads
/// the task-1 KPI and the suppliers (<method>OcuRush.Engine.Suppliers.OnTimeById</method>); on any other day it makes no such read.
/// <method>Apply</method> runs under the world lock, inside the caller's transaction, and writes the
/// plan through the four world writes of <class>OcuRush.Product.World</class>. Neither takes or releases the lock, and the step writes
/// only <b>SC_Data.ProductInventory</b> and, for each landed truck, the <b>status</b> and <b>actualTimeOfArrival</b> and, for each slipped truck, the
/// <b>updatedEta</b> of <b>SC_Data.SupplyShipment</b>, which the reset registry lists. It reads no clock and draws no random number.
/// <p>Game day <i>d</i> covers every calendar date after day <i>d-1</i>'s date, up to and including day <i>d</i>'s date; for
/// day 1 the earlier date is the season's <b>dayZero</b>. In that window, in order:</p>
/// <ol>
/// <li>Slips (<method>Slips</method>): a truck the season's design names in <b>lateTrucks</b> that would land today (<method>Due</method>: <b>Shipped</b>,
/// no <b>updatedEta</b>) slips when its supplier's share of on-time deliveries, the value of the task-1 KPI read before the lock, is under
/// the season's <b>rules.slip.threshold</b>. It does not land. It is written <b>updatedEta</b>, the date of day <i>d</i> plus
/// <b>rules.slip.days</b> days at the time of day of its estimate (<method>OcuRush.Product.World.SlipShipment</method>), and it never slips twice. A
/// supplier with no share does not slip its trucks.</li>
/// <li>Arrivals: a shipment whose <b>status</b> is <b>Shipped</b> (any case) lands on the day whose window holds the date of
/// its due time (<method>Eta</method>: its <b>updatedEta</b> when it has one, else its <b>estimatedTimeOfArrival</b>); on day 1 also every shipment whose date is earlier. The lines landed at a location
/// for one part become one new lot, <b>OCR-&lt;run&gt;-D&lt;day&gt;-lot-&lt;n&gt;</b>, numbered from 1 in part and location order,
/// stored on the game date and expiring after the part's shelf life (<method>ShelfLife</method>). Each landed shipment is also
/// written <b>Delivered</b> with its arrival time (<method>Arrivals</method>).</li>
/// <li>Packing: the need of a part at a location (<method>Need</method>) is taken from its good lots,
/// <class>OcuRush.Engine.Lots</class>.<method>Good</method>, the new lots included, earliest expiry first
/// (<method>Draw</method>). What good stock cannot cover is the shortfall, reported in the plan and written nowhere.</li>
/// </ol>
/// The plan is a dynamic object that is also the step's summary: <b>run</b>, <b>day</b>, <b>date</b>, <b>covers</b> (the
/// covered ISO dates), <b>landed</b> (one <b>{uid, productId, siteLocationId, quantity, expirationDate}</b> per new lot, the
/// expiration an ISO date), <b>arrivals</b> (one <b>{uid, supplierId, arrivedAt}</b> per landed shipment, in uid order, the arrival time
/// ISO 8601 UTC), <b>slips</b> (one <b>{uid, supplierId, supplier, eta, updatedEta, units, value, onTime, delivered}</b> per slipped truck, in uid order;
/// <b>units</b> is the sum of the truck's lines' <b>quantityShipped</b>, 0 when it has none; the value
/// and counts are the supplier's share that decided it) and <b>packing</b> (one <b>{productId, siteLocationId, need, packed, shortfall, takes}</b> per part
/// and location with a need above 0, each take <b>{uid, before, after}</b>).
Class OcuRush.Engine.World Extends %RegisteredObject
{

/// The class whose methods write the plan; a test double may name another.
Parameter GATEWAY = "OcuRush.Product.World";

/// The separator of the part and the location in the keys of <method>Landings</method> and <method>Need</method>.
Parameter KEYSEP = "|";

/// Plans game day <var>day</var> (1 to the season's day count) into <var>plan</var>, reading the product through the data
/// API with <b>{run, day}</b> as the call context, and, when the season has a slip rule and a truck it names is due that day, the task-1 KPI and the
/// suppliers (<method>OcuRush.Engine.Suppliers.OnTimeById</method>) with the same context. <var>stock</var> returns the stock as <method>Apply</method> will leave it
/// (<method>After</method>): the lots read, the plan's new lots, and the quantity of each taken lot after its take. Returns an
/// error, and sends nothing, when this process holds the world lock or when <var>day</var> is outside the season; returns an error
/// that names the part when a part lands that no kit lot gives a shelf life, the product's error when a read fails or fills a
/// page, or the error of <method>OcuRush.Engine.Suppliers.OnTimeById</method> when a KPI entry names no supplier record or two. <var>plan</var> and <var>stock</var> are "" on an error. Writes nothing.
ClassMethod Plan(day As %Integer, Output plan As %DynamicObject, Output stock As %DynamicArray) As %Status
{
    Set plan = "", stock = ""
    Try {
        If ##class(OcuRush.Engine.WorldLock).Held() {
            Return $$$ERROR($$$GeneralError, "The world step plans before the world lock is taken, and this process holds it, so nothing was read.")
        }
        $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
        If (day '? 1.N) || (day '= +day) || (day < 1) || (day > tSeason.days.Count()) {
            Return $$$ERROR($$$GeneralError, "The day " _ day _ " is not a day of the season " _ tSeason.id _ ", which has days 1 to " _ tSeason.days.Count() _ ", so nothing was read.")
        }
        Set tAfter = $Select(day = 1: tSeason.dayZero, 1: tSeason.days.GetAt(day - 1).date)
        Set tDate = tSeason.days.GetAt(day).date
        Set tRun = ##class(OcuRush.Engine.Reset).Run()
        Set tContext = {"run": (tRun), "day": (day)}
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("supplyshipments", .tShipments, 1000, tContext, {"status": "Shipped"}))
        Set tSlip = ""
        If $IsObject(tSeason.rules.slip) && tSeason.design.lateTrucks.Count() {
            Set tTrucks = {}
            For tN = 1:1:tSeason.design.lateTrucks.Count() {
                Do tTrucks.%Set(tSeason.design.lateTrucks.GetAt(tN).shipment, 1)
            }
            If ..Due(tShipments, $Select(day = 1: "", 1: tAfter), tDate, tTrucks).%Size() {
                $$$ThrowOnError(##class(OcuRush.Engine.Suppliers).OnTimeById(.tShares, tContext))
                Set tSlip = {"threshold": (tSeason.rules.slip.threshold), "days": (tSeason.rules.slip.days), "trucks": (tTrucks), "shares": (tShares)}
            }
        }
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("demandplans", .tDemand, 1000, tContext))
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("billofmaterials", .tBom, 1000, tContext))
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tStock, 1000, tContext))
        Set plan = ..Build(tRun, day, tDate, tAfter, tSeason.dayZero, tShipments, tDemand, tBom, tStock, tSlip)
        Set stock = ..After(tStock, plan)
    } Catch ex {
        Set plan = "", stock = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// A copy of <var>stock</var> (a dynamic array of lots as the data API lists them, <b>Build</b>'s new lots among them) in which
/// each lot that <var>plan</var> takes from holds its take's <b>after</b> as its <b>quantity</b>. Changes neither argument and
/// reads nothing else.
ClassMethod After(stock As %DynamicArray, plan As %DynamicObject) As %DynamicArray
{
    Kill tAfter
    Set tPacks = plan.packing.%GetIterator()
    While tPacks.%GetNext(, .tPack) {
        Set tTakes = tPack.takes.%GetIterator()
        While tTakes.%GetNext(, .tTake) {
            Set tAfter(tTake.uid) = tTake.after
        }
    }
    Set tResult = []
    Set tIter = stock.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        Set tCopy = {}.%FromJSON(tLot.%ToJSON())
        If $Data(tAfter(tLot.uid)) Set tCopy.quantity = tAfter(tLot.uid)
        Do tResult.%Push(tCopy)
    }
    Return tResult
}

/// The plan for game day <var>day</var> of run <var>run</var>, dated <var>date</var>, whose window starts after the date
/// <var>after</var>, from what <method>Plan</method> read: the shipments, demand plan, bill of materials and stock rows
/// (dynamic arrays of data API records) and the season's <var>dayZero</var>. Reads nothing. Adds each new lot to
/// <var>stock</var>, so that packing takes from it. A landing whose quantity is below 1 makes no lot. Throws an error
/// status that names a part that lands with no shelf life. <var>slip</var> is "" (no truck slips) or <b>{threshold, days, trucks,
/// shares}</b> as <method>Slips</method> reads it; the trucks it slips neither land nor arrive, and are the plan's <b>slips</b>.
ClassMethod Build(run As %Integer, day As %Integer, date As %String, after As %String, dayZero As %String, shipments As %DynamicArray, demand As %DynamicArray, bom As %DynamicArray, stock As %DynamicArray, slip As %DynamicObject = "") As %DynamicObject
{
    Set tBound = $Select(day = 1: "", 1: after)
    Set tSlips = ..Slips(shipments, tBound, date, slip)
    Set tLanding = ..Without(shipments, tSlips)
    Set tLanded = ..Landings(tLanding, tBound, date)
    Set tArrivals = ..Arrivals(tLanding, tBound, after, date)
    Set tLife = ..ShelfLife(stock, dayZero)
    Set tToday = $ZDateH(date, 3)
    Set tPlanLanded = [], tN = 0
    Set tKeys = ..Ordered(tLanded)
    Set tIter = tKeys.%GetIterator()
    While tIter.%GetNext(, .tKey) {
        Set tLand = tLanded.%Get(tKey)
        If +tLand.quantity < 1 Continue
        If 'tLife.%IsDefined(tLand.productId) {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "The part " _ tLand.productId _ " lands at " _ tLand.siteLocationId _ " on day " _ day _ ", and the starting stock holds no lot of it, so its shelf life is not known; nothing was planned."))
        }
        Set tN = tN + 1
        Set tExpires = $ZDate(tToday + tLife.%Get(tLand.productId), 3)
        Set tLot = {"uid": (##class(OcuRush.Engine.Snapshot).#GAMEPREFIX _ run _ "-D" _ day _ "-lot-" _ tN), "productId": (tLand.productId), "siteLocationId": (tLand.siteLocationId), "quantity": (tLand.quantity), "expirationDate": (tExpires)}
        Do tPlanLanded.%Push(tLot)
        Do stock.%Push({"uid": (tLot.uid), "productId": (tLot.productId), "siteLocationId": (tLot.siteLocationId), "quantity": (tLot.quantity), "expirationDate": (tExpires _ "T00:00:00Z")})
    }
    Set tPacking = []
    Set tNeed = ..Need(demand, bom, after, date)
    Set tIter = ..Ordered(tNeed).%GetIterator()
    While tIter.%GetNext(, .tKey) {
        Set tPart = $Piece(tKey, ..#KEYSEP, 1), tLocation = $Piece(tKey, ..#KEYSEP, 2, *)
        Set tWanted = tNeed.%Get(tKey)
        Set tShort = ..Draw(stock, tPart, tLocation, tWanted, date, .tTakes)
        Do tPacking.%Push({"productId": (tPart), "siteLocationId": (tLocation), "need": (tWanted), "packed": (tWanted - tShort), "shortfall": (tShort), "takes": (tTakes)})
    }
    Return {"run": (run), "day": (day), "date": (date), "covers": (..Covers(after, date)), "landed": (tPlanLanded), "arrivals": (tArrivals), "slips": (tSlips), "packing": (tPacking)}
}

/// Writes <var>plan</var> (<method>Plan</method>'s) through the world writes: each <b>landed</b> lot is inserted, then
/// each <b>arrivals</b> shipment is marked delivered (<method>OcuRush.Product.World.LandShipment</method>), then each <b>slips</b> shipment is given its
/// <b>updatedEta</b> (<method>OcuRush.Product.World.SlipShipment</method>; a plan with no <b>slips</b> key writes none), then each take's quantity is set from <b>before</b> to <b>after</b>, in plan order, inside this method's own transaction,
/// nested in the caller's. Returns an error, and writes nothing, unless this process holds the world lock and
/// <b>plan.run</b> is the current run. On a failed write it rolls back its own transaction level (<b>TROLLBACK 1</b>),
/// which undoes every write it made, and returns the write's error. A caller's open transaction is left open at its own
/// level, with the caller's own writes, for the caller to roll back. The refusal of a plan of another run is recorded in
/// <class>OcuRush.Engine.Log</class> (a <b>refusal</b>, code <b>stale-run</b>, with the plan's run and day and words naming both runs), held while the caller's transaction
/// is open, for the caller to flush. Makes no REST call and takes no lock.
ClassMethod Apply(plan As %DynamicObject) As %Status
{
    If '##class(OcuRush.Engine.WorldLock).Held() {
        Return $$$ERROR($$$GeneralError, "The world step applies its plan only under the world lock, and this process does not hold it, so nothing was written.")
    }
    If '$IsObject(plan) || 'plan.%IsA("%Library.DynamicObject") {
        Return $$$ERROR($$$GeneralError, "The world step applies a plan that Plan made, a dynamic object, so nothing was written.")
    }
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    If plan.run '= tRun {
        Set tText = "The plan is of run " _ plan.run _ " and the current run is " _ tRun _ ", so nothing was written."
        Do ##class(OcuRush.Engine.Log).Refusal("OcuRush.Engine.World:Apply", "stale-run", tText, plan.run, plan.day, "")
        Return $$$ERROR($$$GeneralError, tText)
    }
    Set tSC = $$$OK
    TStart
    Try {
        Set tIter = plan.landed.%GetIterator()
        While tIter.%GetNext(, .tLot) {
            $$$ThrowOnError($ClassMethod(..#GATEWAY, "InsertLot", tLot.uid, tLot.productId, tLot.siteLocationId, tLot.quantity, tLot.expirationDate, plan.date))
        }
        Set tIter = plan.arrivals.%GetIterator()
        While tIter.%GetNext(, .tArrival) {
            $$$ThrowOnError($ClassMethod(..#GATEWAY, "LandShipment", tArrival.uid, tArrival.arrivedAt))
        }
        If plan.%IsDefined("slips") {
            Set tIter = plan.slips.%GetIterator()
            While tIter.%GetNext(, .tSlipped) {
                $$$ThrowOnError($ClassMethod(..#GATEWAY, "SlipShipment", tSlipped.uid, tSlipped.updatedEta))
            }
        }
        Set tIter = plan.packing.%GetIterator()
        While tIter.%GetNext(, .tPack) {
            Set tTakes = tPack.takes.%GetIterator()
            While tTakes.%GetNext(, .tTake) {
                $$$ThrowOnError($ClassMethod(..#GATEWAY, "SetLotQuantity", tTake.uid, tTake.before, tTake.after))
            }
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    If $$$ISOK(tSC) {
        TCommit
    } Else {
        TRollback 1
    }
    Return tSC
}

/// The ISO dates after <var>after</var> up to and including <var>through</var>, as a dynamic array.
ClassMethod Covers(after As %String, through As %String) As %DynamicArray
{
    Set tDates = []
    For tDay = $ZDateH(after, 3) + 1:1:$ZDateH(through, 3) {
        Do tDates.%Push($ZDate(tDay, 3))
    }
    Return tDates
}

/// The lots that land in a window, by part and location: from <var>shipments</var> (data API records with their
/// <b>lineItems</b>) the shipments whose <b>status</b> is <b>Shipped</b> in any case and whose due time
/// (<method>Eta</method>; its date, the first ten characters) is on or before the ISO date <var>through</var> and after
/// <var>after</var> (no lower bound when <var>after</var> is ""). Returns a dynamic object keyed
/// <b>&lt;part&gt;|&lt;location&gt;</b>, each value <b>{productId, siteLocationId, quantity}</b>, where <b>quantity</b> is the sum
/// of the <b>quantityShipped</b> of the lines of that part in shipments to that <b>destinationLocationId</b>.
ClassMethod Landings(shipments As %DynamicArray, after As %String, through As %String) As %DynamicObject
{
    Set tLanded = {}
    Set tIter = shipments.%GetIterator()
    While tIter.%GetNext(, .tShipment) {
        If '..InWindow(tShipment, after, through) Continue
        If '$IsObject(tShipment.lineItems) Continue
        Set tLocation = tShipment.destinationLocationId
        Set tLines = tShipment.lineItems.%GetIterator()
        While tLines.%GetNext(, .tLine) {
            Set tKey = tLine.productId _ ..#KEYSEP _ tLocation
            Set tEntry = tLanded.%Get(tKey)
            If '$IsObject(tEntry) {
                Set tEntry = {"productId": (tLine.productId), "siteLocationId": (tLocation), "quantity": 0}
                Do tLanded.%Set(tKey, tEntry)
            }
            Set tEntry.quantity = tEntry.quantity + tLine.quantityShipped
        }
    }
    Return tLanded
}

/// 1 when <var>shipment</var> (a data API record) lands in a window: its <b>status</b> is <b>Shipped</b> in any case and the date
/// of its due time (<method>Eta</method>; the first ten characters) is on or before the ISO date <var>through</var> and after
/// <var>after</var> (no lower bound when <var>after</var> is ""). Reads nothing.
ClassMethod InWindow(shipment As %DynamicObject, after As %String, through As %String) As %Boolean [ Private ]
{
    If $ZConvert(shipment.status, "L") '= "shipped" Return 0
    Set tDate = $Extract(..Eta(shipment), 1, 10)
    If (tDate = "") || (tDate ] through) Return 0
    If (after '= "") && '(tDate ] after) Return 0
    Return 1
}

/// The time a shipment is due: its <b>updatedEta</b> when it has one, else its <b>estimatedTimeOfArrival</b>.
ClassMethod Eta(shipment As %DynamicObject) As %String [ Private ]
{
    Set tUpdated = shipment.%Get("updatedEta")
    Return $Select(tUpdated '= "": tUpdated, 1: shipment.%Get("estimatedTimeOfArrival"))
}

/// The shipments of <var>shipments</var> that can slip in a window: named in <var>trucks</var> (a dynamic object keyed by uid), with
/// no <b>updatedEta</b>, and landing in the window as <method>InWindow</method> says (<var>bound</var> and <var>through</var>
/// are its <var>after</var> and <var>through</var>). Returns them as a dynamic array, in the order given. Reads nothing.
ClassMethod Due(shipments As %DynamicArray, bound As %String, through As %String, trucks As %DynamicObject) As %DynamicArray
{
    Set tDue = []
    Set tIter = shipments.%GetIterator()
    While tIter.%GetNext(, .tShipment) {
        If 'trucks.%IsDefined(tShipment.uid) || (tShipment.%Get("updatedEta") '= "") Continue
        If ..InWindow(tShipment, bound, through) Do tDue.%Push(tShipment)
    }
    Return tDue
}

/// The trucks that slip on the game day dated <var>date</var>, as a dynamic array of <b>{uid, supplierId, supplier, eta, updatedEta,
/// units, value, onTime, delivered}</b> in uid order; <b>units</b> is the sum of the truck's lines' <b>quantityShipped</b>, 0 when it has none. <var>slip</var> is <b>{threshold, days, trucks, shares}</b>: <b>trucks</b> the
/// uids the design names, <b>shares</b> the answer of <method>OcuRush.Engine.Suppliers.OnTimeById</method>. A truck that
/// <method>Due</method> finds slips when its supplier has a share whose <b>value</b> is a number under <b>threshold</b>; its <b>updatedEta</b> is
/// <var>date</var> plus <b>days</b> days at the time of day of its <b>eta</b>. A truck whose supplier has no share, or a share whose value is not a number, does not slip. Returns
/// an empty array when <var>slip</var> is "". Reads no clock and draws no number.
ClassMethod Slips(shipments As %DynamicArray, bound As %String, date As %String, slip As %DynamicObject = "") As %DynamicArray
{
    Set tSlips = []
    If '$IsObject(slip) Return tSlips
    Kill tSorted
    Set tNew = $ZDate($ZDateH(date, 3) + slip.days, 3)
    Set tIter = ..Due(shipments, bound, date, slip.trucks).%GetIterator()
    While tIter.%GetNext(, .tShipment) {
        Set tShare = slip.shares.%Get(tShipment.supplierId)
        If '$IsObject(tShare) || '$IsValidNum(tShare.value) || '(tShare.value < slip.threshold) Continue
        Set tEta = tShipment.estimatedTimeOfArrival
        Set tSorted("u" _ tShipment.uid) = {"uid": (tShipment.uid), "supplierId": (tShipment.supplierId), "supplier": (tShare.name), "eta": (tEta), "updatedEta": (tNew _ $Extract(tEta, 11, *)), "units": (..TruckUnits(tShipment)), "value": (tShare.value), "onTime": (tShare.onTime), "delivered": (tShare.delivered)}
    }
    Set tKey = ""
    For {
        Set tKey = $Order(tSorted(tKey), 1, tSlip)
        Quit:tKey=""
        Do tSlips.%Push(tSlip)
    }
    Return tSlips
}

/// The units on the truck <var>shipment</var> (a data API record): the sum of the <b>quantityShipped</b> of its <b>lineItems</b>, 0 when it has none. Pure.
ClassMethod TruckUnits(shipment As %DynamicObject) As %Integer [ Private ]
{
    Set tUnits = 0
    If '$IsObject(shipment.%Get("lineItems")) Return 0
    Set tIter = shipment.lineItems.%GetIterator()
    While tIter.%GetNext(, .tLine) {
        Set tUnits = tUnits + tLine.quantityShipped
    }
    Return tUnits
}

/// The shipments of <var>shipments</var> whose uid is not that of an entry of <var>slips</var>, as a dynamic array in the order given.
ClassMethod Without(shipments As %DynamicArray, slips As %DynamicArray) As %DynamicArray [ Private ]
{
    If 'slips.%Size() Return shipments
    Kill tSlipped
    Set tIter = slips.%GetIterator()
    While tIter.%GetNext(, .tSlip) {
        Set tSlipped("u" _ tSlip.uid) = ""
    }
    Set tKept = []
    Set tIter = shipments.%GetIterator()
    While tIter.%GetNext(, .tShipment) {
        If '$Data(tSlipped("u" _ tShipment.uid)) Do tKept.%Push(tShipment)
    }
    Return tKept
}

/// The trucks that land in a window, as a dynamic array of <b>{uid, supplierId, arrivedAt}</b> in uid order: every shipment of
/// <var>shipments</var> that <method>InWindow</method> says lands, with the lower bound <var>bound</var> ("" on day 1, as for
/// <method>Landings</method>) and the upper bound <var>through</var>. <b>arrivedAt</b> is the shipment's due time (<method>Eta</method>) when its
/// date is after the ISO date <var>after</var>, the date before the window; a truck already overdue at <var>after</var>
/// arrives on the first date of the window, at the time of day of its due time. Reads no clock.
ClassMethod Arrivals(shipments As %DynamicArray, bound As %String, after As %String, through As %String) As %DynamicArray
{
    Kill tSorted
    Set tFirst = $ZDate($ZDateH(after, 3) + 1, 3), tN = 0
    Set tIter = shipments.%GetIterator()
    While tIter.%GetNext(, .tShipment) {
        If '..InWindow(tShipment, bound, through) Continue
        Set tEta = ..Eta(tShipment)
        Set tAt = $Select($Extract(tEta, 1, 10) ] after: tEta, 1: tFirst _ $Extract(tEta, 11, *))
        Set tSorted("u" _ tShipment.uid, $Increment(tN)) = {"uid": (tShipment.uid), "supplierId": (tShipment.supplierId), "arrivedAt": (tAt)}
    }
    Set tArrivals = [], tKey = ""
    For {
        Set tKey = $Order(tSorted(tKey))
        Quit:tKey=""
        Set tSeq = ""
        For {
            Set tSeq = $Order(tSorted(tKey, tSeq), 1, tArrival)
            Quit:tSeq=""
            Do tArrivals.%Push(tArrival)
        }
    }
    Return tArrivals
}

/// The shelf life of each part in days, as a dynamic object keyed by part: the whole days from the ISO date
/// <var>dayZero</var> to the date of the latest <b>expirationDate</b> among the part's lots in <var>lots</var> whose
/// <b>uid</b> does not start <b>OCR-</b> (the kit's lots). A part with no such lot has no entry.
ClassMethod ShelfLife(lots As %DynamicArray, dayZero As %String) As %DynamicObject
{
    Kill tLatest
    Set tPrefix = ##class(OcuRush.Engine.Snapshot).#GAMEPREFIX
    Set tIter = lots.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        If $Extract(tLot.uid, 1, $Length(tPrefix)) = tPrefix Continue
        Set tDate = $Extract(tLot.expirationDate, 1, 10)
        If tDate = "" Continue
        If '$Data(tLatest(tLot.productId)) || (tDate ] tLatest(tLot.productId)) Set tLatest(tLot.productId) = tDate
    }
    Set tLife = {}, tZero = $ZDateH(dayZero, 3)
    Set tPart = ""
    For {
        Set tPart = $Order(tLatest(tPart))
        Quit:tPart=""
        Do tLife.%Set(tPart, $ZDateH(tLatest(tPart), 3) - tZero)
    }
    Return tLife
}

/// The need of each part at each location over the dates after the ISO date <var>after</var> up to and including
/// <var>through</var> (one game day's window), as a dynamic object keyed <b>&lt;part&gt;|&lt;location&gt;</b> holding whole units, for
/// the keys whose need is above 0. A demand plan row of <var>demand</var> is active on a date when the date of its
/// <b>startDate</b> is on or before it and it is before that date plus <b>timeFrameDays</b>; on each such date it gives
/// <b>quantity</b> / <b>timeFrameDays</b> at its <b>locationId</b> for each part of its basket (<b>productId</b>) in <var>bom</var>,
/// times that line's <b>quantity</b>, counting only lines whose <b>isAlternate</b> is 0. The need of a part and location is the
/// sum over the window's dates and the active rows, rounded half up once: the numerators are added as exact fractions
/// (<method>Round</method>), so that a half is exact.
ClassMethod Need(demand As %DynamicArray, bom As %DynamicArray, after As %String, through As %String) As %DynamicObject
{
    Kill tLines
    Set tIter = bom.%GetIterator()
    While tIter.%GetNext(, .tLine) {
        If +tLine.isAlternate '= 0 Continue
        Set tLines(tLine.productId, tLine.itemId) = $Get(tLines(tLine.productId, tLine.itemId)) + tLine.quantity
    }
    Kill tTerms
    Set tFrom = $ZDateH(after, 3) + 1, tTo = $ZDateH(through, 3)
    Set tIter = demand.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tFrame = +tRow.timeFrameDays
        If (tFrame < 1) || '$Data(tLines(tRow.productId)) Continue
        Set tStart = $ZDateH($Extract(tRow.startDate, 1, 10), 3)
        Set tFirst = $Select(tStart > tFrom: tStart, 1: tFrom)
        Set tLast = $Select(tStart + tFrame - 1 < tTo: tStart + tFrame - 1, 1: tTo)
        Set tDays = tLast - tFirst + 1
        If tDays < 1 Continue
        Set tPart = ""
        For {
            Set tPart = $Order(tLines(tRow.productId, tPart), 1, tPerUnit)
            Quit:tPart=""
            Set tTerms(tPart, tRow.locationId, tFrame) = $Get(tTerms(tPart, tRow.locationId, tFrame)) + (tRow.quantity * tPerUnit * tDays)
        }
    }
    Set tNeed = {}
    Set tPart = ""
    For {
        Set tPart = $Order(tTerms(tPart))
        Quit:tPart=""
        Set tLocation = ""
        For {
            Set tLocation = $Order(tTerms(tPart, tLocation))
            Quit:tLocation=""
            Kill tFractions
            Merge tFractions = tTerms(tPart, tLocation)
            Set tUnits = ..Round(.tFractions)
            If tUnits > 0 Do tNeed.%Set(tPart _ ..#KEYSEP _ tLocation, tUnits)
        }
    }
    Return tNeed
}

/// The sum of the fractions <b>fractions(d) / d</b> (<var>fractions</var> is subscripted by the denominator d, a whole
/// number above 0, and holds the numerator), rounded half up to a whole number. The sum is made over the least common
/// multiple of the denominators, so a half is never lost to a repeating decimal.
ClassMethod Round(ByRef fractions) As %Integer [ Private ]
{
    Set tCommon = 1, tDenominator = ""
    For {
        Set tDenominator = $Order(fractions(tDenominator))
        Quit:tDenominator=""
        Set tCommon = ..LeastCommonMultiple(tCommon, tDenominator)
    }
    Set tSum = 0, tDenominator = ""
    For {
        Set tDenominator = $Order(fractions(tDenominator), 1, tNumerator)
        Quit:tDenominator=""
        Set tSum = tSum + (tNumerator * (tCommon \ tDenominator))
    }
    Return (2 * tSum + tCommon) \ (2 * tCommon)
}

/// The least common multiple of the whole numbers <var>a</var> and <var>b</var>, both above 0.
ClassMethod LeastCommonMultiple(a As %Integer, b As %Integer) As %Integer [ Private ]
{
    Set tX = a, tY = b
    While tY '= 0 {
        Set tT = tX # tY, tX = tY, tY = tT
    }
    Return (a \ tX) * b
}

/// Takes <var>need</var> units of the part <var>item</var> at <var>location</var> from the good lots of <var>lots</var>
/// on the ISO game date <var>asOf</var> (<class>OcuRush.Engine.Lots</class>.<method>Good</method>), in its order, each lot as
/// far as it goes, and returns the shortfall: the need that good stock does not cover. <var>takes</var> returns, as a
/// dynamic array, one <b>{uid, before, after}</b> for each lot taken from, in order. Changes no lot.
ClassMethod Draw(lots As %DynamicArray, item As %String, location As %String, need As %Integer, asOf As %String, Output takes As %DynamicArray) As %Integer
{
    Set takes = []
    Set tLeft = need
    Set tIter = ##class(OcuRush.Engine.Lots).Good(lots, item, asOf, , location).%GetIterator()
    While (tLeft > 0) && tIter.%GetNext(, .tLot) {
        Set tQuantity = +tLot.quantity
        Set tTake = $Select(tQuantity < tLeft: tQuantity, 1: tLeft)
        Do takes.%Push({"uid": (tLot.uid), "before": (tQuantity), "after": (tQuantity - tTake)})
        Set tLeft = tLeft - tTake
    }
    Return tLeft
}

/// The keys of <var>byKey</var> (a dynamic object keyed <b>&lt;part&gt;|&lt;location&gt;</b>) in part and then location order,
/// as a dynamic array.
ClassMethod Ordered(byKey As %DynamicObject) As %DynamicArray
{
    Kill tOrder
    Set tIter = byKey.%GetIterator()
    While tIter.%GetNext(.tKey) {
        Set tOrder($Piece(tKey, ..#KEYSEP, 1), $Piece(tKey, ..#KEYSEP, 2, *)) = tKey
    }
    Set tKeys = []
    Set tPart = ""
    For {
        Set tPart = $Order(tOrder(tPart))
        Quit:tPart=""
        Set tLocation = ""
        For {
            Set tLocation = $Order(tOrder(tPart, tLocation), 1, tKey)
            Quit:tLocation=""
            Do tKeys.%Push(tKey)
        }
    }
    Return tKeys
}

}
