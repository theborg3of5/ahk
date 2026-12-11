#Include actionObjectCodeSearch.ahk
#Include actionObjectEMC2.ahk
#Include actionObjectEpicCode.ahk
#Include actionObjectSVNLog.ahk
#Include actionObjectTrackLab.ahk
#Include actionObjectPath.ahk
#Include actionObjectWebRecord.ahk
#Include actionObjectGroup.ahk

/* Class that takes some text representing an object, and allows the caller to do something with it. This class itself mostly redirects to the child ActionObject* classes, based on the input (and prompting the user).
	
	Example Usage
;		; Determine type based on input
;		ao := new ActionObject("DLG 123456") ; This will be an EMC2-type object, so ao is an ActionObjectEMC2 instance
;		ao.openWeb() ; Open the web version of the object
;		
;		; Will prompt user for both type and value with Selector popup because neither given
;		ao := new ActionObject()
;		ao.linkSelectedTextWeb() ; Links the selected text with a link built from the specific ActionObject* class in question
;		
;		; Multiple values - each space-separated value becomes its own object
;		ao := new ActionObject("I123456 I234567") ; User picks DLG, so ao is an ActionObjectGroup of 2 ActionObjectEMC2 instances
;		ao.openWeb() ; Opens both DLGs
	
*/

class ActionObject {
	;region ------------------------------ PUBLIC ------------------------------
	;---------
	; DESCRIPTION:    Determine the type of ActionObject class to use based on the type/value
	;                 and return a new instance of that class.
	; PARAMETERS:
	;  value (I,OPT) - Input value to evaluate.
	; RETURNS:        An instance of ActionObject* (Code, EMC2, etc.) for the chosen type. If there are
	;                 multiple space-separated values, an ActionObjectGroup of those instances instead.
	; NOTES:          This does NOT return an ActionObject instance.
	;---------
	__New(value := "") {
		value := value.firstLine().clean() ; Only first line, remove leading/trailing spaces and odd characters from value
		
		data := this.determineType(value)
		data := this.selectMissingInfo(data)
		
		objects := []
		For _, splitValue in this.splitValues(data["TYPE"], data["VALUE"]) {
			ao := this.getTypeSpecificObject(data["TYPE"], data["SUBTYPE"], splitValue)
			if(ao)
				objects.push(ao)
		}
		
		; Return a group wrapper if we split into multiple values
		if(objects.length() > 1)
			return new ActionObjectGroup(objects)
		
		return objects[1] ; Blank if nothing was determined
	}
	;endregion ------------------------------ PUBLIC ------------------------------
	
	;region ------------------------------ PRIVATE ------------------------------
	; Type constants
	static Type_CodeSearch := "CODESEARCH"
	static Type_EpicCode   := "EPICCODE"
	static Type_EMC2       := "EMC2"
	static Type_SVNLog     := "SVNLOG"
	static Type_TrackLab   := "TRACKLAB"
	static Type_Path       := "PATH"
	static Type_WebRecord  := "WEBRECORD"
	
	;---------
	; DESCRIPTION:    Try to determine the type of ActionObject that we'll need based on the input value.
	; PARAMETERS:
	;  value (I,REQ) - The input value.
	; RETURNS:        Data array {TYPE, SUBTYPE, VALUE}. If we couldn't determine the type, TYPE and
	;                 SUBTYPE are blank and VALUE is the input value.
	;---------
	determineType(value) {
		if(ActionObjectWebRecord.isThisType(value, subType, id))
			return {TYPE:this.Type_WebRecord, SUBTYPE:subType, VALUE:id}
		
		if(ActionObjectPath.isThisType(value, pathType))
			return {TYPE:this.Type_Path, SUBTYPE:pathType, VALUE:value}
		
		if(ActionObjectTrackLab.isThisType(value, subType, id))
			return {TYPE:this.Type_TrackLab, SUBTYPE:subType, VALUE:id}
		
		if(ActionObjectSVNLog.isThisType(value, filterType, filter))
			return {TYPE:this.Type_SVNLog, SUBTYPE:filterType, VALUE:filter}
		
		if(ActionObjectEMC2.isThisType(value, ini, id))
			return {TYPE:this.Type_EMC2, SUBTYPE:ini, VALUE:id}
		
		if(ActionObjectEpicCode.isThisType(value, descriptorType, id))
			return {TYPE:this.Type_EpicCode, SUBTYPE:descriptorType, VALUE:id}
		
		if(ActionObjectCodeSearch.isThisType(value, locationType))
			return {TYPE:this.Type_CodeSearch, SUBTYPE:locationType, VALUE:value}
		
		return {TYPE:"", SUBTYPE:"", VALUE:value}
	}
	
	;---------
	; DESCRIPTION:    Prompt the user for a value and/or type if those values are missing.
	; PARAMETERS:
	;  data (I,REQ) - Data array {TYPE, SUBTYPE, VALUE} from .determineType()
	; RETURNS:        Data array {TYPE, SUBTYPE, VALUE}, updated with the user's input (or as-is if
	;                 nothing was missing). Blank if the user cancelled the prompt.
	;---------
	selectMissingInfo(data) {
		; Nothing is missing
		if(data["VALUE"] != "" && data["TYPE"] != "")
			return data
		
		s := new Selector("actionObject.tls").setDefaultOverrides({"VALUE":data["VALUE"]})
		return s.prompt()
	}
	
	;---------
	; DESCRIPTION:    Split a value into multiple (space-separated) values.
	; PARAMETERS:
	;  type  (I,REQ) - The type, from .Type_* constants
	;  value (I,REQ) - The value to split
	; RETURNS:        Array of values. Paths and CodeSearch locations are left whole, as they may
	;                 legitimately contain spaces.
	;---------
	splitValues(type, value) {
		if(type.isAnyOf([this.Type_Path, this.Type_CodeSearch]))
			return [value]
		
		values := value.split(A_Space).removeEmpties()
		if(values.length() = 0) ; Keep a blank value so the type-specific class can still prompt for it
			values.push("")
		return values
	}
	
	;---------
	; DESCRIPTION:    Create a new ActionObject* instance matching the chosen type.
	; PARAMETERS:
	;  type    (I,REQ) - The type, from .Type_* constants
	;  subType (I,REQ) - The sub-type, specific to the type
	;  value   (I,REQ) - The value to create the instance for.
	; RETURNS:        New instance of an ActionObject* class
	;---------
	getTypeSpecificObject(type, subType, value) {
		Switch type {
			Case "":                   return "" ; No determined type, silent quit, return nothing
			Case this.Type_CodeSearch: return new ActionObjectCodeSearch(value, subType)
			Case this.Type_EpicCode:   return new ActionObjectEpicCode(  value, subType)
			Case this.Type_EMC2:       return new ActionObjectEMC2(      value, subType)
			Case this.Type_TrackLab:   return new ActionObjectTrackLab(  value, subType)
			Case this.Type_Path:       return new ActionObjectPath(      value, subType)
			Case this.Type_SVNLog:     return new ActionObjectSVNLog(    value, subType)
			Case this.Type_WebRecord:  return new ActionObjectWebRecord( value, subType)
		}
		
		Toast.ShowError("Unrecognized type", "ActionObject doesn't know what to do with this type: " type)
		return ""
	}
	;endregion ------------------------------ PRIVATE ------------------------------
}
