/// The suppliers' on-time share (task 1, AD-14): what the business KPI <b>OcuRushSupplierOnTime</b>
/// (<class>OcuRush.Install.KpiDefinitions</class>, task <b>supplier-on-time</b>) answers for each supplier, read through the
/// documented REST call that <method>OcuRush.Product.Issues.KpiValues</method> makes. The KPI counts the delivered supply
/// shipments of a supplier (its delivered count) and those among them that arrived no more than 8 hours after the requested
/// time (its on-time count); the share is their ratio in whole percent. The reset fingerprint
/// (<method>OcuRush.Engine.Snapshot.Fingerprint</method>) reads it here. <method>OnTimeById</method> keys the same answer by the supplier's uid,
/// which is what a shipment's <b>supplierId</b> holds. <method>Overall</method> reads the same KPI unexpanded, over all suppliers, which the day's board and the season's result show (Story 3.4b).
Class OcuRush.Engine.Suppliers Extends %RegisteredObject
{

/// The task name of the KPI in <class>OcuRush.Install.KpiDefinitions</class>.
Parameter TASK = "supplier-on-time";

/// Reads the KPI by supplier: <var>shares</var> returns a dynamic object keyed by supplier name, in the product's order, each
/// value <b>{value, onTime, delivered}</b> (the share in whole percent, the on-time count, the delivered count). The KPI's name
/// and dimension come from <class>OcuRush.Install.KpiDefinitions</class>; <var>context</var> goes to the REST call unchanged. Returns an
/// error, and "" in <var>shares</var>, when the product answers with an error, when its answer holds no entry, when an entry is the
/// unexpanded <b>kpi</b> or lacks <b>details</b>, <b>rawValue</b> or <b>baseValue</b>. The definition's base counts delivered shipments
/// only, because the product computes the arrival category of a shipment still in transit from the real clock (AD-19); a base that counts
/// no shipment is a zero denominator, which the product answers with an error. Reads the product, writes nothing.
ClassMethod OnTime(Output shares As %DynamicObject, context As %DynamicObject = "") As %Status
{
    Set shares = ""
    Try {
        Set tDefinition = ##class(OcuRush.Install.KpiDefinitions).ForTask(..#TASK)
        If '$IsObject(tDefinition) {
            Return $$$ERROR($$$GeneralError, "OcuRush.Install.KpiDefinitions lists no business KPI for the task " _ ..#TASK _ ", so nothing was read.")
        }
        Set tDimension = tDefinition.deepseeKpiSpec.kpiDimensions.%Get(0).name
        $$$ThrowOnError(##class(OcuRush.Product.Issues).KpiValues(tDefinition.name, tDimension, .tValues, context))
        If '$IsObject(tValues) || 'tValues.%Size() {
            Return $$$ERROR($$$GeneralError, "The product's answer for " _ tDefinition.name _ " expanded by " _ tDimension _ " holds no entries.")
        }
        Set tShares = {}
        Set tIter = tValues.%GetIterator()
        While tIter.%GetNext(, .tEntry) {
            Set tLabel = $Select($IsObject(tEntry): tEntry.%Get("label"), 1: "")
            If (tLabel = "") || (tLabel = "kpi") {
                Return $$$ERROR($$$GeneralError, "The product's answer for " _ tDefinition.name _ " is not expanded by " _ tDimension _ ": an entry is labeled '" _ tLabel _ "'.")
            }
            Set tDetails = tEntry.%Get("details")
            If '$IsObject(tDetails) || 'tDetails.%IsDefined("rawValue") || 'tDetails.%IsDefined("baseValue") || 'tEntry.%IsDefined("value") {
                Return $$$ERROR($$$GeneralError, "The product's answer for " _ tDefinition.name _ " has no counts for the entry '" _ tLabel _ "'.")
            }
            Do tShares.%Set(tLabel, {"value": (tEntry.value), "onTime": (tDetails.rawValue), "delivered": (tDetails.baseValue)})
        }
        Set shares = tShares
    } Catch ex {
        Set shares = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The REST path of the call that <method>OnTime</method> makes (<method>OcuRush.Product.Issues.KpiValuesPath</method> for the task's KPI and its dimension): the source of the
/// figures a scene quotes from the KPI. Makes no call. An error is thrown when <class>OcuRush.Install.KpiDefinitions</class> lists no KPI for the task.
ClassMethod Path() As %String
{
    Set tDefinition = ##class(OcuRush.Install.KpiDefinitions).ForTask(..#TASK)
    If '$IsObject(tDefinition) {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "OcuRush.Install.KpiDefinitions lists no business KPI for the task " _ ..#TASK _ "."))
    }
    Return ##class(OcuRush.Product.Issues).KpiValuesPath(tDefinition.name, tDefinition.deepseeKpiSpec.kpiDimensions.%Get(0).name)
}

/// The KPI over all suppliers: <var>share</var> returns <b>{value, onTime, delivered}</b> (the share in whole percent, the on-time count, the delivered count) from the
/// entry the product labels <b>kpi</b> in its unexpanded answer (<b>value</b>, <b>details.rawValue</b> and <b>details.baseValue</b>). <var>context</var> goes to the REST call unchanged. Returns an
/// error, and "" in <var>share</var>, when the product answers with an error, when its answer holds no entry labeled <b>kpi</b>, or when that entry lacks
/// <b>details</b>, <b>rawValue</b>, <b>baseValue</b> or <b>value</b>. Reads the product, writes nothing.
ClassMethod Overall(Output share As %DynamicObject, context As %DynamicObject = "") As %Status
{
    Set share = ""
    Try {
        Set tDefinition = ##class(OcuRush.Install.KpiDefinitions).ForTask(..#TASK)
        If '$IsObject(tDefinition) {
            Return $$$ERROR($$$GeneralError, "OcuRush.Install.KpiDefinitions lists no business KPI for the task " _ ..#TASK _ ", so nothing was read.")
        }
        $$$ThrowOnError(##class(OcuRush.Product.Issues).KpiValues(tDefinition.name, "", .tValues, context))
        If '$IsObject(tValues) || 'tValues.%Size() {
            Return $$$ERROR($$$GeneralError, "The product's answer for " _ tDefinition.name _ " holds no entries.")
        }
        Set tEntry = ""
        Set tIter = tValues.%GetIterator()
        While tIter.%GetNext(, .tCandidate) {
            If $IsObject(tCandidate) && (tCandidate.%Get("label") = "kpi") {
                Set tEntry = tCandidate
                Quit
            }
        }
        If '$IsObject(tEntry) {
            Return $$$ERROR($$$GeneralError, "The product's answer for " _ tDefinition.name _ " is expanded: it has no entry labeled 'kpi'.")
        }
        Set tDetails = tEntry.%Get("details")
        If '$IsObject(tDetails) || 'tDetails.%IsDefined("rawValue") || 'tDetails.%IsDefined("baseValue") || 'tEntry.%IsDefined("value") {
            Return $$$ERROR($$$GeneralError, "The product's answer for " _ tDefinition.name _ " has no counts for the entry 'kpi'.")
        }
        Set share = {"value": (tEntry.value), "onTime": (tDetails.rawValue), "delivered": (tDetails.baseValue)}
    } Catch ex {
        Set share = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The REST path of the call that <method>Overall</method> makes (<method>OcuRush.Product.Issues.KpiValuesPath</method> for the task's KPI, unexpanded): the source of the figures a board
/// and a result quote from the KPI over all suppliers. Makes no call. An error is thrown when <class>OcuRush.Install.KpiDefinitions</class> lists no KPI for the task.
ClassMethod OverallPath() As %String
{
    Set tDefinition = ##class(OcuRush.Install.KpiDefinitions).ForTask(..#TASK)
    If '$IsObject(tDefinition) {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "OcuRush.Install.KpiDefinitions lists no business KPI for the task " _ ..#TASK _ "."))
    }
    Return ##class(OcuRush.Product.Issues).KpiValuesPath(tDefinition.name)
}

/// The same answer as <method>OnTime</method>, keyed by supplier uid: <var>shares</var> returns a dynamic object in uid order, each value
/// <b>{name, value, onTime, delivered}</b>. It reads <method>OnTime</method>, then the product's supplier records with
/// <method>OcuRush.Product.Dataset.ListRecords</method> (<b>suppliers</b>, <b>uid</b> and <b>name</b>), both with <var>context</var>, and keys them with
/// <method>KeyByUid</method>. Returns an error, and "" in <var>shares</var>, when either read fails or the keying fails. Reads the product, writes nothing.
ClassMethod OnTimeById(Output shares As %DynamicObject, context As %DynamicObject = "") As %Status
{
    Set shares = ""
    Try {
        $$$ThrowOnError(..OnTime(.tByName, context))
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("suppliers", .tSuppliers, 1000, context))
        $$$ThrowOnError(..KeyByUid(tByName, tSuppliers, .shares))
    } Catch ex {
        Set shares = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// Keys <var>byName</var> (the answer of <method>OnTime</method>) by supplier uid, with <var>suppliers</var> (a dynamic array of the product's supplier
/// records, each with <b>uid</b> and <b>name</b>): <var>shares</var> returns a dynamic object in uid order, each value <b>{name, value, onTime, delivered}</b>.
/// A supplier with no KPI entry has no key. Returns an error, and "" in <var>shares</var>, when a KPI label matches the name of no supplier or of two. Reads nothing.
ClassMethod KeyByUid(byName As %DynamicObject, suppliers As %DynamicArray, Output shares As %DynamicObject) As %Status
{
    Set shares = ""
    Try {
        Kill tNames, tUids, tById, tIds
        Set tIter = suppliers.%GetIterator()
        While tIter.%GetNext(, .tSupplier) {
            Set tNames("n" _ tSupplier.name) = $Get(tNames("n" _ tSupplier.name)) + 1
            Set tUids("n" _ tSupplier.name) = tSupplier.uid
        }
        Set tIter = byName.%GetIterator()
        While tIter.%GetNext(.tLabel, .tShare) {
            Set tCount = $Get(tNames("n" _ tLabel))
            If tCount '= 1 {
                $$$ThrowStatus($$$ERROR($$$GeneralError, "The KPI's entry '" _ tLabel _ "' matches " _ +tCount _ " supplier records by name, so its share cannot be keyed by supplier uid."))
            }
            Set tById("u" _ tUids("n" _ tLabel)) = {"name": (tLabel), "value": (tShare.value), "onTime": (tShare.onTime), "delivered": (tShare.delivered)}
            Set tIds("u" _ tUids("n" _ tLabel)) = tUids("n" _ tLabel)
        }
        Set tResult = {}, tKey = ""
        For {
            Set tKey = $Order(tById(tKey), 1, tEntry)
            Quit:tKey=""
            Do tResult.%Set(tIds(tKey), tEntry)
        }
        Set shares = tResult
    } Catch ex {
        Set shares = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

}
