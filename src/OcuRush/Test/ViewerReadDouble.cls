/// A double of <class>OcuRush.Product.Viewer</class> whose application namespace does not exist, so that
/// <method>OcuRush.Product.Viewer.ViewerState</method> fails to read and returns the error in its status. This class has no tests of its own.
Class OcuRush.Test.ViewerReadDouble Extends OcuRush.Product.Viewer
{

Parameter APPNAMESPACE = "OCURUSHNONAMESPACE";

}
