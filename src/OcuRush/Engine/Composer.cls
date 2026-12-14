/// The composer (AD-6, AD-8): makes the view of one scene. <method>Compose</method> reads the scene's content from the active season,
/// resolves every slot of its event kind through the gateway (<class>OcuRush.Product.Dataset</class>), each call with the context
/// <b>{run, day, eventUid}</b> so that the call log holds the scene's calls, and fills the texts with
/// <method>Fill</method>, which is pure. The view is a dynamic object
/// <b>{sceneId, run, contentId, kind, art, mood, situation, stakes, recommendation, options, figures}</b>: <b>options</b> is
/// an array of <b>{id, letter, label, outcome}</b> in the content's order, with the letters A, B and C; <b>figures</b> is an array of
/// <b>{slot, label, value, text, source}</b>, one for each slot of the kind and <b>date</b>, plus <b>asOf</b> (the real date, <b>YYYY-MM-DD</b> in UTC) on a figure whose source is the value of a KPI that
/// <class>OcuRush.Install.KpiDefinitions</class> marks <b>realClock</b> (<method>Dated</method>); <b>label</b> is the figure's words in <method>Texts</method>. A source is <b>{method, path, field}</b> for a
/// value read from a record of the product, or <b>{rule, from}</b> for a value a game rule makes (<b>from</b> lists the paths the rule
/// reads). A slot's text is its value in one of three forms: whole numbers with commas (<b>1,804</b>), dollars (<b>$7,667.24</b>)
/// and dates (<b>January 3, 2027</b>). A scene that cannot be composed is an error that names it and writes nothing: a slot that is unknown
/// or has no figure, a text longer than the product's field for it, a part with no purchase order line, an expiry event whose part has no good lot, a humidity event with no lot. The kinds <b>expiry</b>, <b>supplier</b> and <b>humidity</b> have
/// figures (<method>ExpiryFigures</method>, <method>SupplierFigures</method>, <method>HumidityFigures</method>); the figures of an expiry scene include the lead part's next good
/// lot, those of a supplier scene quote the task-1 KPI for the late truck's supplier, and those of a humidity scene state the reading's forecast, fetch time and source and the lot at stake.
/// The view of a humidity scene also carries <b>weather</b>, the reading's <method>OcuRush.Engine.Humidity.Weather</method> block.
/// <method>LaterFigures</method> makes the figures of a later effect's overnight line (Story 3.4), which <method>Filled</method> fills like a scene's texts, up to <parameter>OVERNIGHTMAX</parameter> characters.
Class OcuRush.Engine.Composer Extends %RegisteredObject
{

/// The most characters of a scene's situation, as the product's analysis field <b>rootCauseAnalysis</b> keeps them.
Parameter SITUATIONMAX = 512;

/// The most characters of a scene's stakes (<b>impactAnalysis</b>).
Parameter STAKESMAX = 512;

/// The most characters of a scene's recommendation.
Parameter RECOMMENDATIONMAX = 128;

/// The most characters of an option's label (<b>optionName</b>).
Parameter LABELMAX = 64;

/// The most characters of an option's outcome (<b>description</b>).
Parameter OUTCOMEMAX = 512;

/// The most characters of a consequence's overnight line (Story 3.4): the figure of <parameter>OcuRush.Content.Effect.OVERNIGHTMAX</parameter>, which the loader checks on the template.
Parameter OVERNIGHTMAX As COSEXPRESSION = "##class(OcuRush.Content.Effect).#OVERNIGHTMAX";

/// The most characters of a game rule's text once its slots are filled.
Parameter RULEMAX = 256;

/// The names of the months, for the text of a date.
Parameter MONTHS = "January,February,March,April,May,June,July,August,September,October,November,December";

/// The words of the "What is real here" panel that the server owns: <b>labels</b>, the label of each figure's slot by event kind (<b>all</b> holds the slots every kind has), and <b>rules</b>, the game rules
/// each as <b>{id, kinds, text}</b>, whose slots in braces <method>Rules</method> fills from the season's rules and the engine's parameter. Public text: plain US English, no digit outside a slot.
XData Texts [ MimeType = application/json ]
{
{
  "labels": {
    "all": {"date": "Game date"},
    "expiry": {
      "item": "Product",
      "lot": "Lot",
      "units": "Units in the lot",
      "expiresOn": "Expires on",
      "daysLeft": "Days left",
      "value": "Value at cost",
      "nextLot": "Next good lot",
      "nextUnits": "Units in the next good lot",
      "nextExpiresOn": "Next good lot expires on",
      "nextDaysLeft": "Days left on the next good lot"
    },
    "supplier": {
      "supplier": "Supplier",
      "units": "Units on the truck",
      "worth": "Value at cost",
      "due": "Was due",
      "arrives": "Now arrives",
      "onTime": "Deliveries on time",
      "delivered": "Deliveries counted",
      "share": "On-time share in percent"
    },
    "humidity": {
      "peak": "Peak humidity",
      "threshold": "Damp-air line",
      "forecast": "Forecast used",
      "fetchedAt": "Forecast fetched at",
      "source": "Forecast address",
      "item": "Product",
      "lot": "Lot",
      "units": "Units in the lot",
      "value": "Value at cost",
      "expiresOn": "Expires on"
    }
  },
  "rules": [
    {"id": "good-stock", "kinds": ["expiry", "humidity"], "text": "A lot is good stock while it expires more than {days} days after the game date."},
    {"id": "expiring-lot", "kinds": ["expiry"], "text": "The scene is about the largest lot that stopped being good stock on this game day."},
    {"id": "late-truck", "kinds": ["supplier"], "text": "A truck the season marks as late slips when its supplier's on-time share is under {threshold}%. Days it slips: {days}."},
    {"id": "largest-truck", "kinds": ["supplier"], "text": "The scene is about the late truck with the most units."},
    {"id": "damp-day", "kinds": ["humidity"], "text": "A day is damp when its peak humidity is {threshold}% or more."},
    {"id": "damp-lot", "kinds": ["humidity"], "text": "The scene is about the largest good lot of the parts the season lists for damp air."}
  ]
}
}

/// The texts of the XData block <b>Texts</b> as a dynamic object <b>{labels, rules}</b>. Throws a status when the block is missing.
ClassMethod Texts() As %DynamicObject
{
    Set tXData = ##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME() _ "||Texts")
    If '$IsObject(tXData) $$$ThrowStatus($$$ERROR($$$GeneralError, "The texts XData is missing from " _ $CLASSNAME() _ "."))
    Return {}.%FromJSON(tXData.Data)
}

/// The label of the slot <var>slot</var> of an event of the kind <var>kind</var>: the kind's own words for it, else the words every kind shares. Throws a status that names the slot when there are none.
ClassMethod Label(kind As %String, slot As %String) As %String
{
    Set tLabels = ..Texts().labels
    Set tOwn = tLabels.%Get(kind)
    If $IsObject(tOwn) && tOwn.%IsDefined(slot) Return tOwn.%Get(slot)
    If tLabels.all.%IsDefined(slot) Return tLabels.all.%Get(slot)
    $$$ThrowStatus($$$ERROR($$$GeneralError, "The slot " _ slot _ " of the event kind " _ kind _ " has no label in " _ $CLASSNAME() _ "."))
}

/// The game rules of an event of the kind <var>kind</var> as an array of <b>{id, text}</b>, in the order of <method>Texts</method>, with the slots of each text filled: the days of good stock from
/// <parameter>OcuRush.Engine.Lots.MINDAYS</parameter>, the share and days of a slip from <var>rules</var>'s <b>slip</b> and the damp-air line from its <b>humidity</b> (<var>rules</var> is the season's
/// <class>OcuRush.Content.Rules</class>). A rule whose season rule is absent is left out; no number is typed into a text. Pure: it reads only its arguments and the texts.
ClassMethod Rules(kind As %String, rules) As %DynamicArray
{
    Set tList = []
    Set tIter = ..Texts().rules.%GetIterator()
    While tIter.%GetNext(, .tRule) {
        Set tHolds = 0, tKinds = tRule.kinds.%GetIterator()
        While tKinds.%GetNext(, .tKind) {
            If tKind = kind Set tHolds = 1
        }
        If 'tHolds Continue
        Kill tBy, tKnown
        If '..RuleSlots(tRule.id, rules, .tBy) Continue
        Set tSlot = ""
        For {
            Set tSlot = $Order(tBy(tSlot))
            Quit:tSlot=""
            Set tKnown(tSlot) = ""
        }
        Do tList.%Push({"id": (tRule.id), "text": (..Filled("the rule " _ tRule.id, "text", tRule.text, .tBy, .tKnown, ..#RULEMAX))})
    }
    Return tList
}

/// The values of the slots of the game rule <var>id</var> in <var>by</var>, by slot name, from <var>rules</var> and the engine's parameter. Returns 0 when the season's rule the game rule states is absent. Pure.
ClassMethod RuleSlots(id As %String, rules, Output by) As %Boolean [ Private ]
{
    Kill by
    If id = "good-stock" {
        Set by("days") = ##class(OcuRush.Engine.Lots).#MINDAYS
    } ElseIf id = "late-truck" {
        If '$IsObject(rules) || '$IsObject(rules.slip) Return 0
        Set by("threshold") = rules.slip.threshold, by("days") = rules.slip.days
    } ElseIf id = "damp-day" {
        If '$IsObject(rules) || '$IsObject(rules.humidity) Return 0
        Set by("threshold") = rules.humidity.threshold
    }
    Return 1
}

/// 1 when <var>path</var> is the path of a read of a KPI whose entry in <var>list</var> (<class>OcuRush.Install.KpiDefinitions</class>'s <method>OcuRush.Install.KpiDefinitions.List</method>, which is read when it is "") carries
/// <b>realClock</b> true: the value counts something the product works out from the real clock. The path is the KPI's values path, with or without a query. Pure for a given <var>list</var>.
ClassMethod ClockMarked(path As %String, list As %DynamicObject = "") As %Boolean
{
    If path = "" Return 0
    If '$IsObject(list) Set list = ##class(OcuRush.Install.KpiDefinitions).List()
    For tGroup = "kpis", "business" {
        If '$IsObject(list.%Get(tGroup)) Continue
        Set tIter = list.%Get(tGroup).%GetIterator()
        While tIter.%GetNext(, .tEntry) {
            If 'tEntry.%Get("realClock", 0) || '$IsObject(tEntry.%Get("definition")) Continue
            Set tBase = ##class(OcuRush.Product.Issues).KpiValuesPath(tEntry.definition.name)
            If (path = tBase) || ($Extract(path, 1, $Length(tBase) + 1) = (tBase _ "?")) Return 1
        }
    }
    Return 0
}

/// The real date, <b>YYYY-MM-DD</b> in UTC: the first ten characters of the store's provenance stamp (<method>OcuRush.Store.CallLog.Stamp</method>). It says when the product computed a value from its own clock, never a game date (AD-19).
ClassMethod RealDate() As %String
{
    Return $Extract(##class(OcuRush.Store.CallLog).Stamp(), 1, 10)
}

/// The figure <var>figure</var> with <b>asOf</b> set to <method>RealDate</method> when its source reads a KPI that <var>list</var> marks <b>realClock</b> (<method>ClockMarked</method>), else as it was. Returns the figure.
ClassMethod Dated(figure As %DynamicObject, list As %DynamicObject = "") As %DynamicObject
{
    If $IsObject(figure.source) && ..ClockMarked(figure.source.%Get("path"), list) Set figure.asOf = ..RealDate()
    Return figure
}

/// The view of <var>scene</var> (an <class>OcuRush.Store.Scene</class>) in <var>view</var>, a dynamic object described in the class
/// description. The content scene is the scene row's <b>ContentId</b>; the composer never chooses one. Returns an error that
/// names the scene, with <var>view</var> "", when it cannot be composed. Makes product calls through
/// <class>OcuRush.Product.Dataset</class> and takes no lock.
ClassMethod Compose(scene As OcuRush.Store.Scene, Output view As %DynamicObject) As %Status
{
    Set view = ""
    Try {
        $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
        Set tContent = ""
        For i = 1:1:tSeason.sceneObjects.Count() {
            If tSeason.sceneObjects.GetAt(i).id = scene.ContentId {
                Set tContent = tSeason.sceneObjects.GetAt(i)
                Quit
            }
        }
        If '$IsObject(tContent) {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "the active season holds no content scene " _ scene.ContentId))
        }
        Set tContext = {"run": (scene.Run), "day": (scene.Day), "eventUid": (scene.SceneId)}
        $$$ThrowOnError(..Figures(scene, tContent.trigger.kind, tContext, .tFigures, .tWeather))
        Set tHead = {"sceneId": (scene.SceneId), "run": (scene.Run)}
        If $IsObject(tWeather) Set tHead.weather = tWeather
        $$$ThrowOnError(..Fill(tContent, tFigures, .tView, tHead))
        Set view = tView
    } Catch ex {
        Set view = ""
        Return $$$ERROR($$$GeneralError, "The scene " _ scene.SceneId _ " was not composed: " _ $System.Status.GetOneStatusText(ex.AsStatus()))
    }
    Return $$$OK
}

/// The figures of <var>scene</var>, of the event kind <var>kind</var>, in <var>figures</var>: a dynamic array of
/// <b>{slot, label, value, text, source}</b> (and <b>asOf</b> where <method>Dated</method> sets it), one for each slot of <method>OcuRush.Content.Vocabulary.Slots</method> of the kind, in that order,
/// with <b>date</b> among them. <var>context</var> goes to every gateway call. <var>weather</var> is the reading's weather block for a humidity scene and "" for
/// any other kind. An error when there is no game date (checked before any
/// figure is read), the kind has no resolution here, or a slot of the vocabulary has no figure.
ClassMethod Figures(scene As OcuRush.Store.Scene, kind As %String, context As %DynamicObject, Output figures As %DynamicArray, Output weather As %DynamicObject) As %Status
{
    Set figures = "", weather = ""
    Try {
        Kill tBy
        Set tToday = ##class(OcuRush.Engine.Clock).Today()
        If tToday = "" $$$ThrowStatus($$$ERROR($$$GeneralError, "there is no game date"))
        If kind = "expiry" {
            $$$ThrowOnError(..ExpiryFigures(scene, context, .tBy))
        } ElseIf kind = "supplier" {
            $$$ThrowOnError(..SupplierFigures(scene, context, .tBy))
        } ElseIf kind = "humidity" {
            $$$ThrowOnError(..HumidityFigures(scene, context, .tBy, .tWeather))
            Set weather = tWeather
        } Else {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "the composer resolves no slots for the event kind " _ kind))
        }
        Set tBy("date") = ..Figure("date", tToday, ..FormatDate(tToday), {"rule": "the game date", "from": []})
        Set tList = [], tMarks = ##class(OcuRush.Install.KpiDefinitions).List()
        Set tSlots = ##class(OcuRush.Content.Vocabulary).Slots(kind).%GetIterator()
        While tSlots.%GetNext(, .tSlot) {
            If '$Data(tBy(tSlot)) {
                $$$ThrowStatus($$$ERROR($$$GeneralError, "the slot {" _ tSlot _ "} of the event kind " _ kind _ " has no figure"))
            }
            Set tFigure = tBy(tSlot)
            Set tFigure.label = ..Label(kind, tSlot)
            Do tList.%Push(..Dated(tFigure, tMarks))
        }
        Set figures = tList
    } Catch ex {
        Set figures = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The figures of an expiry scene by slot name in <var>by</var>, except <b>date</b>: reads the event row of the scene
/// (<b>rushevents/&lt;sceneId&gt;</b>) for its lead lot and part, the part (<b>products/&lt;item&gt;</b>), the lot
/// (<b>productinventories/&lt;lot&gt;</b>) and the part's purchase order lines (<b>purchaseorderlines</b>, one page of the lines of the part). The
/// unit cost is the sum of the lines' <b>value</b> over the sum of their <b>quantity</b>, for the lines whose quantity is above 0; the lot's
/// value is its units times that cost, rounded to cents. The event's <b>next</b> names the lead part's next good lot
/// (<method>OcuRush.Engine.Expiry.Detect</method>); its record is read too (<b>productinventories/&lt;lot&gt;</b>) and fills <b>nextLot</b>, <b>nextUnits</b>,
/// <b>nextExpiresOn</b> and <b>nextDaysLeft</b>. An event with no <b>next</b>, or a part with no cost, is an error.
ClassMethod ExpiryFigures(scene As OcuRush.Store.Scene, context As %DynamicObject, Output by) As %Status [ Private ]
{
    Kill by
    Set tApi = ##class(OcuRush.Product.Dataset).#DATAPATH
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).GetRecord("rushevents", scene.SceneId, .tEvent, context))
    Set tPayload = {}.%FromJSON(tEvent.payload)
    Set tItem = tPayload.item, tLot = tPayload.lot
    $$$ThrowOnError(..LotFigures(tItem, tLot, context, .by))
    Set tLotPath = tApi _ "productinventories/" _ tLot
    Set tToday = ##class(OcuRush.Engine.Clock).Today()
    Set tNext = tPayload.%Get("next")
    If '$IsObject(tNext) {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "the part " _ tItem _ " has no good lot on " _ tToday _ ", so the scene cannot name the next good lot"))
    }
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).GetRecord("productinventories", tNext.lot, .tNextLot, context))
    Set tNextPath = tApi _ "productinventories/" _ tNext.lot
    Set tNextUnits = +tNextLot.quantity
    Set tNextExpires = $Extract(tNextLot.expirationDate, 1, 10)
    Set tDays = ..DaysBetween(tToday, by("expiresOn").value)
    Set by("daysLeft") = ..Figure("daysLeft", tDays, ..FormatUnits(tDays), {"rule": "the whole days from the game date to the day the lot expires", "from": [(tLotPath)]}, "number")
    Set by("nextLot") = ..Figure("nextLot", tNextLot.uid, tNextLot.uid, {"rule": ("the part's next good lot on the game date, as GET /ocurush/api/lots/next/<itemId> answers it: of the part's lots with stock that expire more than " _ ##class(OcuRush.Engine.Lots).#MINDAYS _ " days after the game date, the one that expires first, then the lowest uid"), "from": [(tApi _ "productinventories?pageSize=1000"), (tNextPath)]})
    Set by("nextUnits") = ..Figure("nextUnits", tNextUnits, ..FormatUnits(tNextUnits), ..Record(tNextPath, "quantity"), "number")
    Set by("nextExpiresOn") = ..Figure("nextExpiresOn", tNextExpires, ..FormatDate(tNextExpires), ..Record(tNextPath, "expirationDate"))
    Set tNextDays = ..DaysBetween(tToday, tNextExpires)
    Set by("nextDaysLeft") = ..Figure("nextDaysLeft", tNextDays, ..FormatUnits(tNextDays), {"rule": "the whole days from the game date to the day the next good lot expires", "from": [(tNextPath)]}, "number")
    Return $$$OK
}

/// The figures of the lot <var>lot</var> of the part <var>item</var> by slot name in <var>by</var>: <b>item</b> (the part's name), <b>lot</b>, <b>units</b>, <b>expiresOn</b>
/// and <b>value</b>. Reads the part (<b>products/&lt;item&gt;</b>), the lot (<b>productinventories/&lt;lot&gt;</b>) and the part's purchase order lines
/// (<b>purchaseorderlines</b>, one page of the lines of the part), each with <var>context</var>. The
/// unit cost is the sum of the lines' <b>value</b> over the sum of their <b>quantity</b>, for the lines whose quantity is above 0; the lot's
/// value is its units times that cost, rounded to cents. A part with no cost is an error. The figures an expiry scene and a humidity scene share.
ClassMethod LotFigures(item As %String, lot As %String, context As %DynamicObject, Output by) As %Status [ Private ]
{
    Set tApi = ##class(OcuRush.Product.Dataset).#DATAPATH
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).GetRecord("products", item, .tProduct, context))
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).GetRecord("productinventories", lot, .tInventory, context))
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("purchaseorderlines", .tLines, 1000, context, {"productId": (item)}))
    Set tProductPath = tApi _ "products/" _ item
    Set tLotPath = tApi _ "productinventories/" _ lot
    Set tLinesPath = tApi _ "purchaseorderlines?pageSize=1000&productId=" _ item
    Set tUnits = +tInventory.quantity
    Set tExpires = $Extract(tInventory.expirationDate, 1, 10)
    If '..PartCost(tLines, .tQuantity, .tValue) {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "the part " _ item _ " has no purchase order line with a quantity above 0, so its unit cost is not known"))
    }
    Set by("item") = ..Figure("item", tProduct.name, tProduct.name, ..Record(tProductPath, "name"))
    Set by("lot") = ..Figure("lot", tInventory.uid, tInventory.uid, ..Record(tLotPath, "uid"))
    Set by("units") = ..Figure("units", tUnits, ..FormatUnits(tUnits), ..Record(tLotPath, "quantity"), "number")
    Set by("expiresOn") = ..Figure("expiresOn", tExpires, ..FormatDate(tExpires), ..Record(tLotPath, "expirationDate"))
    Set tDollars = $Number(tUnits * tValue / tQuantity, 2)
    Set by("value") = ..Figure("value", tDollars, ..FormatDollars(tDollars), {"rule": "the lot's units times the part's unit cost, which is the total value over the total quantity of the part's purchase order lines with a quantity above 0, rounded to cents", "from": [(tLotPath), (tLinesPath)]}, "number")
    Return $$$OK
}

/// The figures of the overnight line of a later effect (Story 3.4), in <var>figures</var>: a dynamic array of <b>{slot, value, text, source}</b>, one for each slot of
/// <method>OcuRush.Content.Vocabulary.Later</method>, in that order. <b>item</b> and <b>lot</b> are the figures of <method>LotFigures</method> for the part
/// <var>item</var> and the lot <var>lot</var> (read through the gateway with <var>context</var>); <b>units</b> is the units the effect took off the lot,
/// <var>take</var>'s <b>before</b> less its <b>after</b> (0 when <var>take</var> is ""); <b>amount</b> is what the effect cost, minus the sum of the amounts of
/// <var>lines</var> (the effect's ledger lines, each with an <b>amount</b>), in dollars; and <b>date</b> is <var>date</var>, the game date of the night. <b>units</b> and
/// <b>amount</b> have the source of a game rule that names the paths it reads, and <b>date</b> that of the game-date rule, which reads none.
ClassMethod LaterFigures(item As %String, lot As %String, take, lines As %DynamicArray, date As %String, context As %DynamicObject, Output figures As %DynamicArray) As %Status
{
    Set figures = ""
    Try {
        Kill tBy
        $$$ThrowOnError(..LotFigures(item, lot, context, .tBy))
        Set tApi = ##class(OcuRush.Product.Dataset).#DATAPATH
        Set tLotPath = tApi _ "productinventories/" _ lot
        Set tLinesPath = tApi _ "purchaseorderlines?pageSize=1000&productId=" _ item
        Set tUnits = $Select($IsObject(take): take.before - take.after, 1: 0)
        Set tSum = 0
        Set tIter = lines.%GetIterator()
        While tIter.%GetNext(, .tLine) {
            Set tSum = tSum + tLine.amount
        }
        Set tAmount = $Number(-tSum, 2)
        Set tBy("units") = ..Figure("units", tUnits, ..FormatUnits(tUnits), {"rule": "the units the later effect took off the lot, from what the lot held after the day's world step", "from": [(tLotPath)]}, "number")
        Set tBy("amount") = ..Figure("amount", tAmount, ..FormatDollars(tAmount), {"rule": "what the later effect cost: minus the sum of its ledger lines, worked out from the lot's units and the part's unit cost", "from": [(tLotPath), (tLinesPath)]}, "number")
        Set tBy("date") = ..Figure("date", date, ..FormatDate(date), {"rule": "the game date", "from": []})
        Set tList = []
        Set tSlots = ##class(OcuRush.Content.Vocabulary).Later().slots.%GetIterator()
        While tSlots.%GetNext(, .tSlot) {
            If '$Data(tBy(tSlot)) {
                $$$ThrowStatus($$$ERROR($$$GeneralError, "the slot {" _ tSlot _ "} of a later effect has no figure"))
            }
            Do tList.%Push(tBy(tSlot))
        }
        Set figures = tList
    } Catch ex {
        Set figures = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The figures of a humidity scene by slot name in <var>by</var>, except <b>date</b>, and the reading's weather block in <var>weather</var>
/// (<method>OcuRush.Engine.Humidity.Weather</method>). The event's facts are the scene's stored <b>Facts</b> (<class>OcuRush.Store.Scene</class>); the reading is
/// the day's <b>humidityreadings/&lt;sceneId&gt;</b>, since the reading is the event. <b>peak</b>, <b>threshold</b>, <b>forecast</b>, <b>fetchedAt</b> and <b>source</b> are
/// <method>OcuRush.Engine.Humidity.Figures</method>; the lot at stake, with its part, units, expiry date and worth, is <method>LotFigures</method>. An event with no lot is an error.
ClassMethod HumidityFigures(scene As OcuRush.Store.Scene, context As %DynamicObject, Output by, Output weather As %DynamicObject) As %Status [ Private ]
{
    Kill by
    Set weather = ""
    Set tFacts = $Select(scene.Facts = "": {}, 1: {}.%FromJSON(scene.Facts))
    If tFacts.%Get("lot") = "" {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "no good lot of the damp-air rule's parts was in stock when the day began, so the scene cannot say what is at stake"))
    }
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).GetRecord("humidityreadings", scene.SceneId, .tReading, context))
    Do ##class(OcuRush.Engine.Humidity).Figures(tReading, tFacts.threshold, ##class(OcuRush.Product.Dataset).#DATAPATH _ "humidityreadings/" _ scene.SceneId, .by)
    $$$ThrowOnError(..LotFigures(tFacts.item, tFacts.lot, context, .by))
    Set weather = ##class(OcuRush.Engine.Humidity).Weather(tReading)
    Return $$$OK
}

/// The figures of a late-truck scene by slot name in <var>by</var>, except <b>date</b>. The truck is the event's lead truck, read by
/// <method>OcuRush.Engine.LateTrucks.Truck</method>; its supplier's share of on-time deliveries is the task-1 KPI as the product answers it now
/// (<method>OcuRush.Engine.Suppliers.OnTimeById</method>), so <b>share</b>, <b>onTime</b> and <b>delivered</b> are that KPI's value and counts for the truck's
/// supplier, and <b>supplier</b> is the supplier's name. <b>units</b> is the units on the truck, <b>worth</b> what its parts cost
/// (<method>OcuRush.Engine.LateTrucks.Worth</method>), <b>due</b> the date of the truck's <b>estimatedTimeOfArrival</b> and <b>arrives</b> the date of its
/// <b>updatedEta</b>. A supplier with no share, an unknown cost or a truck with no <b>updatedEta</b> is an error.
ClassMethod SupplierFigures(scene As OcuRush.Store.Scene, context As %DynamicObject, Output by) As %Status [ Private ]
{
    Kill by
    Set tApi = ##class(OcuRush.Product.Dataset).#DATAPATH
    $$$ThrowOnError(##class(OcuRush.Engine.LateTrucks).Truck(scene.SceneId, context, .tTruck))
    $$$ThrowOnError(##class(OcuRush.Engine.Suppliers).OnTimeById(.tShares, context))
    Set tShare = tShares.%Get(tTruck.supplierId)
    If '$IsObject(tShare) {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "the supplier " _ tTruck.supplierId _ " of the truck " _ tTruck.truck _ " has no on-time share, so the scene cannot quote it"))
    }
    If tTruck.updatedEta = "" {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "the truck " _ tTruck.truck _ " has no updated arrival time, so the scene cannot say when it arrives"))
    }
    Set tKpiPath = ##class(OcuRush.Engine.Suppliers).Path()
    Set tShipmentPath = tTruck.paths.shipment
    Set tFrom = [(tShipmentPath)]
    Set tIter = tTruck.paths.lines.%GetIterator()
    While tIter.%GetNext(, .tPath) {
        Do tFrom.%Push(tPath)
    }
    Set tDue = $Extract(tTruck.eta, 1, 10), tArrives = $Extract(tTruck.updatedEta, 1, 10)
    Set tWorth = ##class(OcuRush.Engine.LateTrucks).Worth(tTruck.lines)
    Set by("supplier") = ..Figure("supplier", tShare.name, tShare.name, ..Record(tApi _ "suppliers?pageSize=1000", "name"))
    Set by("units") = ..Figure("units", tTruck.units, ..FormatUnits(tTruck.units), {"rule": "the sum of the quantities shipped on the truck's lines", "from": [(tShipmentPath)]}, "number")
    Set by("worth") = ..Figure("worth", tWorth, ..FormatDollars(tWorth), {"rule": "the units of each line of the truck times the part's unit cost, which is the total value over the total quantity of the part's purchase order lines with a quantity above 0, summed and rounded to cents", "from": (tFrom)}, "number")
    Set by("due") = ..Figure("due", tDue, ..FormatDate(tDue), ..Record(tShipmentPath, "estimatedTimeOfArrival"))
    Set by("arrives") = ..Figure("arrives", tArrives, ..FormatDate(tArrives), ..Record(tShipmentPath, "updatedEta"))
    Set by("onTime") = ..Figure("onTime", tShare.onTime, ..FormatUnits(tShare.onTime), ..Record(tKpiPath, "details.rawValue"), "number")
    Set by("delivered") = ..Figure("delivered", tShare.delivered, ..FormatUnits(tShare.delivered), ..Record(tKpiPath, "details.baseValue"), "number")
    Set by("share") = ..Figure("share", tShare.value, ..FormatUnits(tShare.value), ..Record(tKpiPath, "value"), "number")
    Return $$$OK
}

/// The cost of a part from its purchase order lines <var>lines</var> (a dynamic array of records with <b>quantity</b> and <b>value</b>):
/// <var>quantity</var> is the sum of the quantities and <var>value</var> the sum of the values of the lines whose quantity is above 0, so
/// that the part's unit cost is <var>value</var> over <var>quantity</var>. Returns 1 when <var>quantity</var> is above 0, that is, when a unit
/// cost is known, else 0. Pure.
ClassMethod PartCost(lines As %DynamicArray, Output quantity, Output value) As %Boolean
{
    Set quantity = 0, value = 0
    Set tIter = lines.%GetIterator()
    While tIter.%GetNext(, .tLine) {
        If +tLine.quantity > 0 {
            Set quantity = quantity + tLine.quantity, value = value + tLine.value
        }
    }
    Return (quantity > 0)
}

/// A figure <b>{slot, value, text, source}</b>: <var>value</var> is a JSON value of the JSON type <var>type</var>, <b>string</b> or <b>number</b>.
ClassMethod Figure(slot As %String, value, text As %String, source As %DynamicObject, type As %String = "string") As %DynamicObject
{
    Set tFigure = {"slot": (slot)}
    Do tFigure.%Set("value", value, type)
    Set tFigure.text = text
    Set tFigure.source = source
    Return tFigure
}

/// The source of a value read from the field <var>field</var> of the record at <var>path</var>:
/// <b>{method: "GET", path, field}</b>.
ClassMethod Record(path As %String, field As %String) As %DynamicObject
{
    Return {"method": "GET", "path": (path), "field": (field)}
}

/// The view of <var>contentScene</var> (an <class>OcuRush.Content.Scene</class>) with each <b>{slot}</b> of its texts replaced by the text of
/// the figure of that slot, in <var>view</var>: the members of <var>head</var> (a dynamic object; none when "") and then
/// <b>{contentId, kind, art, mood, situation, stakes, recommendation, options, figures}</b>,
/// where <b>figures</b> is <var>figures</var> as given (a dynamic array of <b>{slot, value, text, source}</b>). Pure: it reads only its
/// arguments and the closed vocabulary. An error names the content scene and the text, with <var>view</var> "", when a text holds a slot that
/// the vocabulary does not list for the scene's kind, or one with no figure or a figure whose text is empty, and when a filled text is longer
/// than the product's field for it (<parameter>SITUATIONMAX</parameter> and its siblings); a text is never cut short.
ClassMethod Fill(contentScene As OcuRush.Content.Scene, figures As %DynamicArray, Output view As %DynamicObject, head As %DynamicObject = "") As %Status
{
    Set view = ""
    Try {
        Kill tText, tKnown
        Set tIter = figures.%GetIterator()
        While tIter.%GetNext(, .tFigure) {
            Set tText(tFigure.slot) = tFigure.text
        }
        Set tSlots = ##class(OcuRush.Content.Vocabulary).Slots(contentScene.trigger.kind).%GetIterator()
        While tSlots.%GetNext(, .tSlot) {
            Set tKnown(tSlot) = ""
        }
        Set tName = contentScene.id
        Set tNew = $Select($IsObject(head): head, 1: {})
        Set tNew.contentId = tName, tNew.kind = contentScene.trigger.kind, tNew.art = contentScene.art, tNew.mood = contentScene.mood
        Set tNew.situation = ..Filled(tName, "situation", contentScene.situation, .tText, .tKnown, ..#SITUATIONMAX)
        Set tNew.stakes = ..Filled(tName, "stakes", contentScene.stakes, .tText, .tKnown, ..#STAKESMAX)
        Set tNew.recommendation = ..Filled(tName, "recommendation", contentScene.recommendation, .tText, .tKnown, ..#RECOMMENDATIONMAX)
        Set tOptions = []
        For i = 1:1:contentScene.options.Count() {
            Set tOption = contentScene.options.GetAt(i)
            Set tField = "option " _ tOption.id
            Do tOptions.%Push({"id": (tOption.id), "letter": ($Char(64 + i)), "label": (..Filled(tName, tField _ " label", tOption.label, .tText, .tKnown, ..#LABELMAX)), "outcome": (..Filled(tName, tField _ " outcome", tOption.outcome, .tText, .tKnown, ..#OUTCOMEMAX))})
        }
        Set tNew.options = tOptions
        Set tNew.figures = figures
        Set view = tNew
    } Catch ex {
        Set view = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The text <var>text</var> of the field <var>field</var> of the content scene <var>scene</var> with each <b>{slot}</b> replaced by
/// <var>by</var>(slot) (the text of that slot's figure). Throws a status that names the scene and the field when a slot is not in
/// <var>known</var> (the slots of the scene's kind), when it has no text in <var>by</var>, or when the result is longer than <var>max</var>
/// characters. Pure.
ClassMethod Filled(scene As %String, field As %String, text As %String, ByRef by, ByRef known, max As %Integer) As %String
{
    Set tOut = "", tPos = 1
    Set tMatcher = ##class(%Regex.Matcher).%New("\{([A-Za-z][A-Za-z0-9]*)\}", text)
    While tMatcher.Locate() {
        Set tSlot = tMatcher.Group(1)
        If '$Data(known(tSlot)) {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "the scene " _ scene _ " uses the slot {" _ tSlot _ "} in its " _ field _ ", and the vocabulary does not list that slot for its event kind"))
        }
        If $Get(by(tSlot)) = "" {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "the scene " _ scene _ " uses the slot {" _ tSlot _ "} in its " _ field _ ", and no figure fills it"))
        }
        Set tOut = tOut _ $Extract(text, tPos, tMatcher.Start - 1) _ by(tSlot)
        Set tPos = tMatcher.End
    }
    Set tOut = tOut _ $Extract(text, tPos, *)
    If $Length(tOut) > max {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "the " _ field _ " of the scene " _ scene _ " is " _ $Length(tOut) _ " characters when filled, and the product's field for it keeps " _ max))
    }
    Return tOut
}

/// The whole number <var>number</var> in text, with commas between the thousands: 1804 is <b>1,804</b>.
ClassMethod FormatUnits(number As %Integer) As %String
{
    Return $FNumber(number, ",", 0)
}

/// The dollar amount <var>amount</var> in text, with commas and two decimals: 7667.24 is <b>$7,667.24</b>. A negative amount has its minus sign
/// before the dollar sign: -9922 is <b>-$9,922.00</b>. An amount that rounds to zero is <b>$0.00</b>.
ClassMethod FormatDollars(amount As %Numeric) As %String
{
    Set tText = $FNumber(amount, ",", 2)
    If $Extract(tText) '= "-" Return "$" _ tText
    If +$Translate(tText, "-,", "") = 0 Return "$" _ $Extract(tText, 2, *)
    Return "-$" _ $Extract(tText, 2, *)
}

/// The score <var>score</var> in text, with commas between the thousands and no currency sign: 100000 is <b>100,000</b>, and a score with cents keeps
/// them: 99123.45 is <b>99,123.45</b> and 99123.5 is <b>99,123.50</b>. A negative score has its minus sign first.
ClassMethod FormatScore(score As %Numeric) As %String
{
    Set tScore = $Number(score, 2)
    Return $FNumber(tScore, ",", $Select(tScore = (tScore \ 1): 0, 1: 2))
}

/// The whole percent <var>number</var> in text: 93 is <b>93%</b>.
ClassMethod FormatPercent(number As %Integer) As %String
{
    Return number _ "%"
}

/// The UTC time <var>iso</var> (<b>YYYY-MM-DDTHH:MM:SSZ</b>, as a reading keeps its fetch time) in text: 2026-12-06T10:57:29Z is <b>December 6, 2026 at 10:57 UTC</b>.
/// Throws a status for any other text.
ClassMethod FormatTime(iso As %String) As %String
{
    If iso '? 4N1"-"2N1"-"2N1"T"2N1":"2N1":"2N1"Z" {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "A time is written YYYY-MM-DDTHH:MM:SSZ; '" _ iso _ "' is not."))
    }
    Return ..FormatDate($Piece(iso, "T", 1)) _ " at " _ $Extract(iso, 12, 16) _ " UTC"
}

/// The ISO date <var>date</var> (<b>YYYY-MM-DD</b>) in text: 2027-01-03 is <b>January 3, 2027</b>. Throws a status for any other text.
ClassMethod FormatDate(date As %String) As %String
{
    If date '? 4N1"-"2N1"-"2N {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "A date is written YYYY-MM-DD; '" _ date _ "' is not."))
    }
    Set tMonth = +$Piece(date, "-", 2)
    If (tMonth < 1) || (tMonth > 12) {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "A date's month is 01 to 12; '" _ date _ "' is not."))
    }
    Return $Piece(..#MONTHS, ",", tMonth) _ " " _ +$Piece(date, "-", 3) _ ", " _ $Piece(date, "-", 1)
}

/// The whole days from the ISO date <var>from</var> to the ISO date <var>to</var> (negative when <var>to</var> is earlier).
ClassMethod DaysBetween(from As %String, to As %String) As %Integer
{
    Return $ZDateH(to, 3) - $ZDateH(from, 3)
}

}
