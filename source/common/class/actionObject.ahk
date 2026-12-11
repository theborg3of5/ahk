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
;		
;		; Multiple types - user enters "d q" in the popup (with "123 456" as the value)
;		ao := new ActionObject("123 456") ; ao is an ActionObjectGroup of 4 instances: DLG 123, DLG 456, QAN 123, QAN 456
;		ao.openWeb() ; Opens all 4
	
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
		
		objects := []
		For _, data in this.getObjectsData(value) {
			ao := this.getTypeSpecificObject(data["TYPE"], data["SUBTYPE"], data["VALUE"])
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
	; DESCRIPTION:    Figure out the type/subType/value for each object we need to create, prompting
	;                 the user for any missing info.
	; PARAMETERS:
	;  value (I,REQ) - The (cleaned) input value.
	; RETURNS:        Array of data arrays, one per object: {TYPE, SUBTYPE, VALUE}. Space-separated
	;                 values are split into separate elements (see .canSplitValue()). Empty if the
	;                 user cancelled the prompt.
	;---------
	getObjectsData(value) {
		data := this.determineType(value)
		
		; Nothing missing - just split up the value.
		if(data["TYPE"] != "" && data["VALUE"] != "")
			return Selector.splitDataOnFields(data, ["VALUE"], ObjBindMethod(ActionObject, "canSplitValue"))
		
		; Otherwise prompt the user (Selector splits the value for us).
		s := new Selector("actionObject.tls")
		s.setDefaultOverrides({"VALUE":data["VALUE"]})
		s.setMultiOverrideFields(["VALUE"], ObjBindMethod(ActionObject, "canSplitValue"))
		return s.promptMulti() ; Blank if the user cancelled, which the caller loops over as nothing
	}
	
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
	; DESCRIPTION:    Whether we should split the value for the given data into multiple
	;                 (space-separated) values. Used as a Selector split filter (see
	;                 Selector.setMultiOverrideFields()).
	; PARAMETERS:
	;  data      (I,REQ) - Data array {TYPE, SUBTYPE, VALUE}
	;  fieldName (I,REQ) - The field being split (always VALUE for us)
	; RETURNS:        true to split. Paths and CodeSearch locations are left whole, as they may
	;                 legitimately contain spaces.
	;---------
	canSplitValue(data, fieldName) {
		return !data["TYPE"].isAnyOf([ActionObject.Type_Path, ActionObject.Type_CodeSearch])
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
