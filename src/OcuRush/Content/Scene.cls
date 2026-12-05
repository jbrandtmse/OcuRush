/// A scene: the content of <b>scenes/&lt;id&gt;.json</b> (AD-6, AD-16). Its trigger is the <b>on</b> object. The
/// schema refuses unknown fields. The texts may hold <b>{slot}</b> names of the trigger's kind.
Class OcuRush.Content.Scene Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE = "situation,stakes,recommendation";

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 1;

/// The scene's id; it equals the name of the scene's file.
Property id As %String(MAXLEN = 64) [ Required ];

/// The event kind and conditions that make an event this scene (JSON key <b>on</b>).
Property trigger As OcuRush.Content.Trigger(%JSONFIELDNAME = "on") [ Required ];

/// The id of the scene's art, from the art id list.
Property art As %String(MAXLEN = 64) [ Required ];

/// The scene's mood, from the vocabulary.
Property mood As %String(MAXLEN = 64) [ Required ];

/// What is happening.
Property situation As %String(MAXLEN = 1000) [ Required ];

/// What is at stake.
Property stakes As %String(MAXLEN = 1000) [ Required ];

/// What the game recommends.
Property recommendation As %String(MAXLEN = 1000) [ Required ];

/// True when the narrative texts of the scene may hold digits.
Property literal As %Boolean;

/// The options: two or three.
Property options As list Of OcuRush.Content.Option [ Required ];

}
