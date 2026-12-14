/// A double of <class>OcuRush.Product.ServiceUser</class> whose write of the credential fails, so that a test can show the pair of the user and its credential keeps the password
/// it held. Every other step is the real one, so a test uses it only on a throwaway stack. This class has no tests of its own; <class>OcuRush.Test.ServiceUser</class> uses it.
Class OcuRush.Test.ServiceUserFailDouble Extends OcuRush.Product.ServiceUser
{

/// The words of the failure.
Parameter FAILURE = "the double refused to write the credential";

/// Fails, writing nothing.
ClassMethod WriteCredential(password As %String) As %Status [ Private ]
{
    Return $$$ERROR($$$GeneralError, ..#FAILURE)
}

}
