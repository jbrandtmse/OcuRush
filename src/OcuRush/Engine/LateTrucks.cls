/// The late-truck reads (AD-2, AD-16): the supplier detector and the facts of a late-truck event's lead truck. <method>Detect</method> is
/// pure and turns the day's slips (<method>OcuRush.Engine.World.Plan</method>'s <b>slips</b>) into one event. <method>Truck</method> reads
/// the event's lead truck from the product, for the composer (the scene's figures) and for the choice (the effects' facts), so that both
/// quote one set of figures. <method>Worth</method> is the one rule for what the truck's parts cost.
Class OcuRush.Engine.LateTrucks Extends %RegisteredObject
{

/// The facts of the day's late-truck event, or "" when no truck slipped. <var>slips</var> is a dynamic array of
/// <b>{uid, supplierId, supplier, eta, updatedEta, units, value, onTime, delivered}</b> as <method>OcuRush.Engine.World.Slips</method> makes
/// it. The result is a dynamic object <b>{truck, supplierId, supplier, eta, updatedEta, units, value, onTime, delivered, trucks}</b> whose
/// top-level facts are those of the lead truck, and whose <b>trucks</b> is a dynamic array of the same facts of every slipped truck, the lead
/// first: most <b>units</b>, then earliest <b>eta</b>, then lowest uid. <b>truck</b> is the shipment's uid; <b>value</b>, <b>onTime</b> and
/// <b>delivered</b> are the supplier's share that decided the slip. Pure: it reads only the values it is given and no clock.
ClassMethod Detect(slips As %DynamicArray) As %DynamicObject
{
    Kill tOrder
    Set tIter = slips.%GetIterator()
    While tIter.%GetNext(, .tSlip) {
        Set tOrder(-tSlip.units, tSlip.eta, "u" _ tSlip.uid) = {"truck": (tSlip.uid), "supplierId": (tSlip.supplierId), "supplier": (tSlip.supplier), "eta": (tSlip.eta), "updatedEta": (tSlip.updatedEta), "units": (tSlip.units), "value": (tSlip.value), "onTime": (tSlip.onTime), "delivered": (tSlip.delivered)}
    }
    Set tTrucks = []
    Set tUnits = ""
    For {
        Set tUnits = $Order(tOrder(tUnits))
        Quit:tUnits=""
        Set tEta = ""
        For {
            Set tEta = $Order(tOrder(tUnits, tEta))
            Quit:tEta=""
            Set tKey = ""
            For {
                Set tKey = $Order(tOrder(tUnits, tEta, tKey), 1, tTruck)
                Quit:tKey=""
                Do tTrucks.%Push(tTruck)
            }
        }
    }
    If tTrucks.%Size() = 0 Return ""
    Set tLead = {}.%FromJSON(tTrucks.%Get(0).%ToJSON())
    Set tLead.trucks = tTrucks
    Return tLead
}

/// What the lines of a truck cost at <var>percent</var> percent, in dollars to two decimals: the sum over <var>lines</var> (a dynamic array of
/// <b>{productId, units, value, linesQuantity}</b>) of <b>units</b> times <b>value</b> over <b>linesQuantity</b> (the part's unit cost, as
/// <method>OcuRush.Engine.Composer.PartCost</method> gives it), times <var>percent</var> over 100, rounded once. A line with no
/// <b>linesQuantity</b> counts for nothing. Pure.
ClassMethod Worth(lines As %DynamicArray, percent As %Integer = 100) As %Numeric
{
    Set tSum = 0
    Set tIter = lines.%GetIterator()
    While tIter.%GetNext(, .tLine) {
        If +tLine.linesQuantity '> 0 Continue
        Set tSum = tSum + (tLine.units * tLine.value / tLine.linesQuantity)
    }
    Return $Number(tSum * percent / 100, 2)
}

/// The facts of the lead truck of the late-truck event <var>sceneId</var>, read from the product with <var>context</var> on every call, in
/// <var>truck</var>: <b>{truck, supplierId, location, eta, updatedEta, lines, units, record, paths}</b>. The truck's uid is the <b>truck</b> of the event's payload
/// (<b>rushevents/&lt;sceneId&gt;</b>); the shipment (<b>supplyshipments/&lt;truck&gt;</b>) gives <b>supplierId</b>, <b>location</b> (its
/// <b>destinationLocationId</b>), <b>eta</b> (its <b>estimatedTimeOfArrival</b>) and <b>updatedEta</b> ("" when it has none). <b>lines</b> is a dynamic array of
/// <b>{productId, units, value, linesQuantity}</b>, one for each line of the shipment with <b>quantityShipped</b> above 0, the part's cost read from
/// its purchase order lines (<b>purchaseorderlines</b>, one page of the lines of the part, summed by <method>OcuRush.Engine.Composer.PartCost</method>); <b>units</b> is the sum of the lines' units. <b>paths</b> is
/// <b>{shipment, lines}</b>, the REST paths the figures were read from (<b>lines</b> is a dynamic array, one path for each distinct part, in line order). <b>record</b> is the shipment as the data API gave it. A part with no purchase order
/// line with a quantity above 0 is an error that names it, with <var>truck</var> "". Makes product reads and writes nothing.
ClassMethod Truck(sceneId As %String, context As %DynamicObject, Output truck As %DynamicObject) As %Status
{
    Set truck = ""
    Try {
        Set tApi = ##class(OcuRush.Product.Dataset).#DATAPATH
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).GetRecord("rushevents", sceneId, .tEvent, context))
        Set tUid = {}.%FromJSON(tEvent.payload).truck
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).GetRecord("supplyshipments", tUid, .tShipment, context))
        Set tLines = [], tPaths = [], tUnits = 0
        Kill tCost
        If $IsObject(tShipment.%Get("lineItems")) {
            Set tIter = tShipment.lineItems.%GetIterator()
            While tIter.%GetNext(, .tLine) {
                If +tLine.quantityShipped '> 0 Continue
                Set tPart = tLine.productId
                If '$Data(tCost(tPart)) {
                    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("purchaseorderlines", .tPoLines, 1000, context, {"productId": (tPart)}))
                    If '##class(OcuRush.Engine.Composer).PartCost(tPoLines, .tQuantity, .tValue) {
                        $$$ThrowStatus($$$ERROR($$$GeneralError, "the part " _ tPart _ " has no purchase order line with a quantity above 0, so the cost of the truck " _ tUid _ " is not known"))
                    }
                    Set tCost(tPart) = $ListBuild(tQuantity, tValue)
                    Do tPaths.%Push(tApi _ "purchaseorderlines?pageSize=1000&productId=" _ tPart)
                }
                Do tLines.%Push({"productId": (tPart), "units": (+tLine.quantityShipped), "value": ($List(tCost(tPart), 2)), "linesQuantity": ($List(tCost(tPart), 1))})
                Set tUnits = tUnits + tLine.quantityShipped
            }
        }
        Set truck = {"truck": (tUid), "supplierId": (tShipment.supplierId), "location": (tShipment.destinationLocationId), "eta": (tShipment.estimatedTimeOfArrival), "updatedEta": (tShipment.%Get("updatedEta")), "lines": (tLines), "units": (tUnits), "record": (tShipment), "paths": {"shipment": (tApi _ "supplyshipments/" _ tUid), "lines": (tPaths)}}
    } Catch ex {
        Set truck = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

}
