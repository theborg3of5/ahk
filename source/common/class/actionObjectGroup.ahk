#Include ..\base\actionObjectBase.ahk

/* Class for acting on multiple ActionObject* instances at once. ActionObject returns one of these (instead of a single
	type-specific instance) when it ends up with multiple values, so callers can use it exactly like any other ActionObject*.
	
	Example Usage
;		ao := new ActionObjectGroup([new ActionObjectEMC2(123456, "DLG"), new ActionObjectEMC2(234567, "DLG")])
;		ao.openWeb()     ; Opens both DLGs
;		ao.copyLinkWeb() ; Copies both links to the clipboard, one per line

*/

class ActionObjectGroup extends ActionObjectBase {
	;region ------------------------------ PUBLIC ------------------------------
	objects := [] ; The ActionObject* instances in this group
	
	;---------
	; DESCRIPTION:    Create a new group of ActionObject* instances.
	; PARAMETERS:
	;  objects (I,REQ) - Array of ActionObject* instances
	;---------
	__New(objects) {
		this.objects := objects
	}
	
	;---------
	; DESCRIPTION:    Get the links for all objects in the group.
	; RETURNS:        Links for all objects, one per line (skipping any blank ones).
	;---------
	getLink() {
		links := []
		For _, ao in this.objects
			links.push(ao.getLink())
		return links.removeEmpties().join("`n")
	}
	getLinkWeb() {
		links := []
		For _, ao in this.objects
			links.push(ao.getLinkWeb())
		return links.removeEmpties().join("`n")
	}
	getLinkEdit() {
		links := []
		For _, ao in this.objects
			links.push(ao.getLinkEdit())
		return links.removeEmpties().join("`n")
	}
	
	;---------
	; DESCRIPTION:    Open each object in the group.
	; PARAMETERS:
	;  params* (I,OPT) - Passed along to each object (for child-specific parameters, like ActionObjectEMC2's forceBasic).
	;---------
	open(params*) {
		For _, ao in this.objects
			ao.open(params*)
	}
	openWeb(params*) {
		For _, ao in this.objects
			ao.openWeb(params*)
	}
	openEdit(params*) {
		For _, ao in this.objects
			ao.openEdit(params*)
	}
	
	;---------
	; DESCRIPTION:    We can't hyperlink a single selection with multiple links, so just show an error.
	; PARAMETERS:
	;  problemMessage (I,OPT) - Problem message to show in the error toast.
	;---------
	linkSelectedText(problemMessage := "Failed to link selected text", link := "") {
		Toast.ShowError(problemMessage, "Can't link selected text to multiple objects")
	}
	;endregion ------------------------------ PUBLIC ------------------------------
}
