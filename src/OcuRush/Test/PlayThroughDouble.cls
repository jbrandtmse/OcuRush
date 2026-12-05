/// A double of <class>OcuRush.Engine.PlayThrough</class> that plays one game at most, so that a run cannot cover every option of the
/// fixture (the first game takes the first option of the scene that occurs once and both options of the scene that occurs twice, so two
/// options of the first scene are never taken). Every other step is the engine's own and runs for real, so a test
/// uses it only on a throwaway stack. This class has no tests of its own.
Class OcuRush.Test.PlayThroughDouble Extends OcuRush.Engine.PlayThrough
{

Parameter MAXGAMES = 1;

}
