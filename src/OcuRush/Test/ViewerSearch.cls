/// The searcher of the viewer's fixed password, for the scan of OcuRush's globals (<method>OcuRush.Test.ServiceUser.GlobalsHoldPassword</method>) in
/// <class>OcuRush.Test.Viewer</class>. This class has no tests of its own.
Class OcuRush.Test.ViewerSearch Extends OcuRush.Test.NeedleSearch
{

/// 1 when <var>text</var> holds the viewer's password (<parameter>OcuRush.Product.Viewer.VIEWERPASSWORD</parameter>), else 0.
ClassMethod SecretIn(text As %String) As %Integer
{
    Return ''$Find(text, ##class(OcuRush.Product.Viewer).#VIEWERPASSWORD)
}

}
