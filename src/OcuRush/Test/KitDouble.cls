/// A double for <class>OcuRush.Install.Kit</class> used by <class>OcuRush.Test.Kit</class>: its
/// Download never touches the network. It counts its calls in <b>^||OcuRush.Test.Downloads</b>,
/// records each URL in <b>^||OcuRush.Test.Url</b> and answers with the reason set in
/// <b>^||OcuRush.Test.Reason</b> for the first <b>^||OcuRush.Test.FailFirst</b> calls (every
/// call when that is not set). An empty reason is success: the file is written. This class has
/// no tests of its own.
Class OcuRush.Test.KitDouble Extends OcuRush.Install.Kit
{

ClassMethod Download(url As %String, path As %String, timeout As %Integer) As %String
{
    Set tCalls = $Increment(^||OcuRush.Test.Downloads)
    Set ^||OcuRush.Test.Url(tCalls) = url
    Set tReason = $Get(^||OcuRush.Test.Reason)
    If $Data(^||OcuRush.Test.FailFirst) && (tCalls > ^||OcuRush.Test.FailFirst) Set tReason = ""
    If tReason = "" {
        Set tStream = ##class(%Stream.FileCharacter).%New()
        Do tStream.LinkToFile(path)
        Do tStream.Write("x")
        Do tStream.%Save()
    }
    Return tReason
}

}
