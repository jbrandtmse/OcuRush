/// Pins the member map of Story 2.0's split of the product gateway, with the members Story 2.4 put in the map (the
/// <class>OcuRush.Product.Issues</class> class, the synchronization check of the cubes, the KPI role of the security class), the
/// world writes of <class>OcuRush.Product.World</class> (the ledger line write of Story 2.6b among them) with the two parameters of its
/// lot writes, and the analysis start of
/// <class>OcuRush.Product.Issues</class>, and the members Story 2.5 put in the map (the <class>OcuRush.Product.Analysis</class> class, the option
/// count of <class>OcuRush.Product.Issues</class> and the scene item's drift of <class>OcuRush.Product.Production</class>), and the members Story 2.5b
/// put in the map (the KPI definition read and the KPI value read of <class>OcuRush.Product.Issues</class>), and the workflow completion Story 2.6 put in
/// the map (<method>OcuRush.Product.Issues.CompleteWorkflow</method>), and the action status report Story 2.6b put in the map
/// (<method>OcuRush.Product.Analysis.ReportAction</method>), and the game issue rule Story 2.7 put in the map
/// (<method>OcuRush.Product.Issues.IsGameIssue</method>), and the two test-support reads Story 3.0 put in the map
/// (<method>OcuRush.Product.Security.UnprivilegedCredentialRead</method> and <method>OcuRush.Product.Production.EventLogText</method>), and the two members Story 3.1 put in the map
/// (the shipment write <method>OcuRush.Product.World.LandShipment</method> and the KPI read by dimension <method>OcuRush.Product.Issues.KpiValues</method>), and the member Story 3.1b put in the map
/// (the slip write <method>OcuRush.Product.World.SlipShipment</method>), and the member Story 3.1c put in the map
/// (the cancel write <method>OcuRush.Product.World.CancelShipment</method>): every member the split moved lives in the
/// class the Code Map names, the concern classes extend <class>OcuRush.Product.Gateway</class>, and
/// <class>OcuRush.Product.ServiceUser</class> extends <class>OcuRush.Product.Security</class>.
/// <class>OcuRush.Test.Gateway</class> pins what the gateway keeps and that no name is defined twice;
/// this class pins where each moved member went, so a member left out of the split, or put in a neighboring
/// class, fails here even when no test calls it. It reads only the class dictionary, so it needs no
/// installed instance. A later story may add members to a concern class; this test does not forbid that.
Class OcuRush.Test.ProductMemberMap Extends %UnitTest.TestCase
{

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The members of the concern classes as the Code Map of Story 2.0 lists them: one list of
/// <i>class</i>|<i>kind</i>|<i>names</i> per entry, kind M for methods and P for parameters.
ClassMethod Map() As %List
{
    Return $ListBuild(
        "Dataset|M|KitTableCounts,LoadKit",
        "Dataset|P|LOADER",
        "World|M|CancelShipment,InsertEvent,InsertLedger,InsertLot,InsertReading,LandShipment,RestoreShipment,SetLotQuantity,SlipShipment",
        "World|P|LOTPREFIX,LOTUOM",
        "Cubes|M|BuildOwnCube,BuildOwnCubes,BuildProductCubes,CheckEventRows,LastCubeEventId,LatestCubeBuild,RebuildAllCubes,RetryOnLock,SynchAllCubes,SynchIssueCube",
        "Cubes|P|CUBETASK,ISSUESYNCHTASK,LOCKERROR,SYNCHTASK",
        "Analysis|M|ClearSceneWork,ReportAction,SceneRequestCount,StampAnalyses,TaskCount,Tasks,WaitingProcessCount,WriteScene",
        "Analysis|P|ITEMPREFIX,ROLE,STAMPTASK",
        "Issues|M|AnalysisCount,CompleteWorkflow,DeleteGameAnalyses,EnsureKpiDefinition,IsGameIssue,KpiDefinition,KpiValue,KpiValues,OptionCount,RaiseKpiIssues,StartAnalysis,UnsettledAnalysisCount",
        "Issues|P|BIPATH,GAMEPREFIX",
        "DataModel|M|AttributeText,CustomObjectPlan,EnsureCustomObjects,ProductAttribute",
        "DataModel|P|MODELPATH,PRODUCTATTRIBUTES",
        "Production|M|DriftQueueAnalysisInterval,DriftSceneItem,EnsureProductionItems,EventLogText,FindItem,HostJobs,NeedsUpdate,ProductionItems,ProductionStartedAt,RestartProduction,RunningSettled,SetItemSetting,WorkflowRoleExists",
        "Production|P|PRODUCTION,STATERUNNING",
        "Security|M|AccountFingerprint,DeleteTestApplication,DriftPlayerRole,DriftProductBI,DriftWebApplication,EnableProductBI,EnsureApplicationInSys,EnsureKpiListingAccess,EnsurePlayerRole,EnsureRoleInSys,EnsureWebApplication,KpiRoleState,ModifyInSys,PlayerRoleDiffers,RoleDiffers,RoleResources,UnprivilegedCredentialRead,WebApplication",
        "Security|P|APPNAMESPACE,BIAPP,KPIROLE,PLAYERRESOURCES,PLAYERROLE",
        "ServiceUser|M|CredentialAccessState,DriftCredentialAccess,DriftServiceUser,EnsureCredentialAccess,EnsureServiceUser,EnsureUserInSys,ServiceUserState",
        "ServiceUser|P|SERVICEROLES,SERVICEUSER")
}

/// The names the class defines itself (not inherited), comma-separated in name order.
ClassMethod OwnNames(class As %String, kind As %String) As %String
{
    Set tTable = $Select(kind = "M": "MethodDefinition", 1: "ParameterDefinition")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Name FROM %Dictionary." _ tTable _ " WHERE parent = ? ORDER BY Name", class)
    Set tList = ""
    While tRS.%Next() {
        Set tList = tList _ $Select(tList = "": "", 1: ",") _ tRS.%Get("Name")
    }
    Return tList
}

/// Every mapped member is defined by its mapped class. The two totals check this test's own map, not the
/// classes: it lists the 44 methods and 12 parameters the split moved, the 8 methods and 4 parameters Story 2.4 put in the map, the 5 methods and 2 parameters of the world
/// writes and the analysis start, the 7 methods and 3 parameters of the analysis class, the option count and the scene item's drift, and the
/// 2 methods of Story 2.5b (the KPI definition read and the KPI value read), the workflow completion of Story 2.6 and the action status report of Story 2.6b, so a name dropped from the map fails here instead of leaving its member unchecked.
Method TestEveryMovedMemberLivesInItsConcernClass()
{
    Set tMap = ..Map()
    Set tMethods = 0, tParams = 0
    For i = 1:1:$ListLength(tMap) {
        Set tEntry = $List(tMap, i)
        Set tClass = "OcuRush.Product." _ $Piece(tEntry, "|", 1), tKind = $Piece(tEntry, "|", 2), tNames = $Piece(tEntry, "|", 3)
        Set tOwn = "," _ ..OwnNames(tClass, tKind) _ ","
        Set tMissing = ""
        For j = 1:1:$Length(tNames, ",") {
            Set tName = $Piece(tNames, ",", j)
            If tOwn '[ ("," _ tName _ ",") Set tMissing = tMissing _ $Select(tMissing = "": "", 1: ",") _ tName
            If tKind = "M" {
                Set tMethods = tMethods + 1
            } Else {
                Set tParams = tParams + 1
            }
        }
        Do $$$AssertEquals(tMissing, "", tClass _ " defines every " _ $Select(tKind = "M": "method", 1: "parameter") _ " the Code Map gives it")
    }
    Do $$$AssertEquals(tMethods, 83, "this test's map lists the 83 methods of the split, of Story 2.4, of the world writes, of the analysis start, of the scene, of the state, of the choice, of the game issue rule, of Story 3.0's test support, of Story 3.1, of Story 3.1b, of Story 3.1c, of Story 3.3's reading write and of Story 3.4b's issue cube synchronization of the reset's shipment restore of the reset's wait for analyses, of the production's readiness wait and of its needs-update read (a check of the map itself)")
    Do $$$AssertEquals(tParams, 23, "this test's map lists the 23 parameters of the split, of Story 2.4, of the world writes, of the scene, of Story 3.4b's issue cube task and of the production's running state (a check of the map itself)")
}

/// The declared superclass of a class, "" when the class does not exist.
ClassMethod SuperOf(class As %String) As %String
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Super FROM %Dictionary.ClassDefinition WHERE Name = ?", class)
    If tRS.%Next() Return tRS.%Get("Super")
    Return ""
}

/// The concern classes, the world writes class among them, extend the gateway, and the service user class extends the security class.
Method TestTheConcernClassesExtendTheClassesTheCodeMapNames()
{
    For tClass = "Dataset", "Cubes", "DataModel", "Issues", "Analysis", "Production", "Security", "World" {
        Do $$$AssertEquals(..SuperOf("OcuRush.Product." _ tClass), "OcuRush.Product.Gateway", tClass _ " extends OcuRush.Product.Gateway")
    }
    Do $$$AssertEquals(..SuperOf("OcuRush.Product.ServiceUser"), "OcuRush.Product.Security", "ServiceUser extends OcuRush.Product.Security")
}

}
