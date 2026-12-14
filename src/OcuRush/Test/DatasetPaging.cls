/// Pins how <method>OcuRush.Product.Dataset.ListAllRecords</method> pages and what <method>OcuRush.Product.Dataset.ListRecords</method> refuses (DW-185), over
/// <class>OcuRush.Test.DatasetPageDouble</class>, which answers each page from a script and sends nothing, so the pages and their order are exact on any instance and no test reads the real product's
/// rows: the page index of each request, a short page that ends the read, an empty page after a full one, the read error of a later page, the bound on the pages, the filter on every request, and
/// the refusal of a page above 1000 rows that sends no request. Each test sets its own script and removes it, so they run in any order.
Class OcuRush.Test.DatasetPaging Extends %UnitTest.TestCase
{

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// Forgets the script of the test.
Method OnAfterOneTest(testname As %String) As %Status
{
    Do ##class(OcuRush.Test.DatasetPageDouble).Clear()
    Return $$$OK
}

/// The number of different uids in <var>rows</var>, a dynamic array of <b>{"uid": n}</b>.
ClassMethod UniqueUids(rows As %DynamicArray) As %Integer
{
    Set tIter = rows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tUids(tRow.uid) = ""
    }
    Set tCount = 0, tUid = ""
    For {
        Set tUid = $Order(tUids(tUid))
        Quit:tUid=""
        Set tCount = tCount + 1
    }
    Return tCount
}

/// Two full pages and a short one are three requests, <b>pageIndex</b> 0, 1 and 2 of 1000 rows each, with the filter on every one, and the read holds the 2005 rows with 2005 different uids.
Method TestEveryPageIsReadUntilAShortOneWithTheFilterOnEach()
{
    Do ##class(OcuRush.Test.DatasetPageDouble).Script($ListBuild(1000, 1000, 5))
    Set tSC = ##class(OcuRush.Test.DatasetPageDouble).ListAllRecords("supplyshipments", .tRows, , {"status": "Delivered"})
    Do $$$AssertStatusOK(tSC, "the read succeeds")
    Do $$$AssertEquals(##class(OcuRush.Test.DatasetPageDouble).Calls(), 3, "it took three requests")
    For tPage = 0:1:2 {
        Do $$$AssertEquals(##class(OcuRush.Test.DatasetPageDouble).Path(tPage + 1), "GET /api/SC/scdata/v1/supplyshipments?pageSize=1000&pageIndex=" _ tPage _ "&status=Delivered", "request " _ (tPage + 1) _ " is page " _ tPage _ " of 1000 rows with the filter")
    }
    Do $$$AssertEquals(tRows.%Size(), 2005, "the read holds every row of the three pages")
    Do $$$AssertEquals(..UniqueUids(tRows), 2005, "no row is repeated or lost")
}

/// A read whose last full page is followed by an empty one ends there: 1000 rows from two requests.
Method TestAnEmptyPageAfterAFullOneEndsTheRead()
{
    Do ##class(OcuRush.Test.DatasetPageDouble).Script($ListBuild(1000, 0))
    Do $$$AssertStatusOK(##class(OcuRush.Test.DatasetPageDouble).ListAllRecords("supplyshipments", .tRows), "the read succeeds")
    Do $$$AssertEquals(##class(OcuRush.Test.DatasetPageDouble).Calls(), 2, "it took two requests")
    Do $$$AssertEquals(tRows.%Size(), 1000, "the read holds the full page")
    Do $$$AssertEquals(##class(OcuRush.Test.DatasetPageDouble).Path(1), "GET /api/SC/scdata/v1/supplyshipments?pageSize=1000&pageIndex=0", "the first request is page 0 and has no filter")
}

/// A table of fewer rows than a page is one request, and the page is not an error even at 999 rows.
Method TestAShortFirstPageIsTheWholeRead()
{
    Do ##class(OcuRush.Test.DatasetPageDouble).Script($ListBuild(999))
    Do $$$AssertStatusOK(##class(OcuRush.Test.DatasetPageDouble).ListAllRecords("supplyshipments", .tRows), "the read succeeds")
    Do $$$AssertEquals(##class(OcuRush.Test.DatasetPageDouble).Calls(), 1, "it took one request")
    Do $$$AssertEquals(tRows.%Size(), 999, "the read holds the page")
}

/// A read error of a later page is returned, no row is kept, and no later page is asked for.
Method TestAReadErrorOnALaterPageIsReturnedWithNoRows()
{
    Do ##class(OcuRush.Test.DatasetPageDouble).Script($ListBuild(1000, 1000, 5), 1)
    Set tSC = ##class(OcuRush.Test.DatasetPageDouble).ListAllRecords("supplyshipments", .tRows)
    Do $$$AssertStatusNotOK(tSC, "the read fails")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "page 1", "the error is the second page's own")
    Do $$$AssertEquals(tRows, "", "no row is returned")
    Do $$$AssertEquals(##class(OcuRush.Test.DatasetPageDouble).Calls(), 2, "the read stopped at the page that failed")
}

/// A table that is still on a full page after the pages the read may take is an error that returns no rows and asks for no more than that many pages.
Method TestAReadStillOnAFullPageAfterTheMostPagesIsAnError()
{
    Do ##class(OcuRush.Test.DatasetPageDouble).Script("", "", 1)
    Set tSC = ##class(OcuRush.Test.DatasetPageDouble).ListAllRecords("supplyshipments", .tRows, , , 3)
    Do $$$AssertStatusNotOK(tSC, "a read that is still on a full page after 3 pages fails")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "3 pages", "the error names the pages read")
    Do $$$AssertEquals(tRows, "", "no row is returned")
    Do $$$AssertEquals(##class(OcuRush.Test.DatasetPageDouble).Calls(), 3, "no more than 3 pages were asked for")
}

/// A page above 1000 rows is refused naming 1000, and nothing is sent for it; 1000 itself is sent, and a full page of it is still the error of a cut list.
Method TestAPageAbove1000IsRefusedWithNoRequest()
{
    Do ##class(OcuRush.Test.DatasetPageDouble).Script($ListBuild(1000))
    Set tSC = ##class(OcuRush.Test.DatasetPageDouble).ListRecords("supplyshipments", .tCut, 1001)
    Do $$$AssertStatusNotOK(tSC, "a page of 1001 rows is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "1000", "the refusal names the 1000-row page")
    Do $$$AssertEquals(tCut, "", "no rows are returned")
    Do $$$AssertEquals(##class(OcuRush.Test.DatasetPageDouble).Calls(), 0, "nothing was sent")
    Set tSC = ##class(OcuRush.Test.DatasetPageDouble).ListRecords("supplyshipments", .tFull, 1000)
    Do $$$AssertStatusNotOK(tSC, "a full page of 1000 rows is still the error of a list that may be cut")
    Do $$$AssertEquals(##class(OcuRush.Test.DatasetPageDouble).Calls(), 1, "the page of 1000 was sent")
}

}
