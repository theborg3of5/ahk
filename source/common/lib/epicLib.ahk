; Various Epic utility functions.

class EpicLib {
	;region ------------------------------ PUBLIC ------------------------------
	;---------
	; DESCRIPTION:    Prompt the user to choose one or more internal environments using a Selector.
	; PARAMETERS:
	;  selectorTitle         (I,OPT) - The title for the Selector.
	;  selectorIcon          (I,OPT) - The icon to use for the Selector popup.
	;  selectorExtraFields   (I,OPT) - If you want to add extra fields to the Selector popup, pass
	;                                  an array of field names here.
	;  selectorDefaultValues (I,OPT) - If you want to default values into the Selector popup
	;                                  fields, pass an associative array {fieldName: defaultValue}
	;                                  of them here.
	; RETURNS:        Array of environment data arrays (or null if the user didn't accept)
	;---------
	selectEpicEnvironments(selectorTitle, selectorIcon := "", selectorExtraFields := "", selectorDefaultValues := "") {
		; Set up Selector
		s := new Selector("epicEnvironments.tls")
		if(selectorTitle != "")
			s.setTitle(selectorTitle)
		if(selectorIcon != "")
			s.setIcon(selectorIcon)
		if(selectorExtraFields != "")
			s.addOverrideFields(selectorExtraFields)
		if (selectorDefaultValues)
			s.setDefaultOverrides(selectorDefaultValues)
		s.setMultiOverrideFields(["PRESTO_NUM"]) ; Multiple space-separated Presto numbers => one environment each

		; Show the popup and get user input
		environments := s.promptMulti()
		if(!environments)
			return ""

		; Replace special tags found in some values.
		For _, env in environments {
			env["COMM_ID"]   := env["COMM_ID"].replaceTag(  "PRESTO_NUM", env["PRESTO_NUM"])
			env["ENV_ID"]    := env["ENV_ID"].replaceTag(   "PRESTO_NUM", env["PRESTO_NUM"])
			env["HSWEB_URL"] := env["HSWEB_URL"].replaceTag("PRESTO_NUM", env["PRESTO_NUM"])
		}

		return environments
	}
	
	;---------
	; DESCRIPTION:    Launch Hyperdrive for the given environment.
	; PARAMETERS:
	;  hswebURL (I,OPT) - The HSWeb URL for the environment. If not given we'll just launch Hyperdrive
	;                     (no specified environment or filters).
	;---------
	runHyperdrive(hswebURL := "") {
		url := Config.private["HYPERDRIVE_URL_BASE"].replaceTag("HSWEB_URL", hswebURL)
		
		Run(url)
	}
	
	;---------
	; DESCRIPTION:    Open a VDI matching the given ID.
	; PARAMETERS:
	;  vdiId (I,REQ) - The ID of the VDI to open.
	;---------
	runVDI(vdiId) {
		Run(Config.private["VDI_BASE"].replaceTag("VDI_ID", vdiId))
	}

	;---------
	; DESCRIPTION:    Launch an environment using Thunder.
	; PARAMETERS:
	;  environmentId (I,REQ) - Environment's DEN ID
	;---------
	runThunderForEnvironment(environmentId) {
		Run(Config.private["THUNDER_ENV_URL_BASE"].replaceTag("ENV_ID", environmentId))
	}
	
	;---------
	; DESCRIPTION:    Split the given server location into tag and routine.
	; PARAMETERS:
	;  serverLocation (I,REQ) - The location in server code to split.
	;  routine        (O,OPT) - The routine
	;  tag            (O,OPT) - The tag. May include offset, see notes below.
	; NOTES:          Any offset from a tag will be included in the tag return value (i.e.
	;                 TAG+3^ROUTINE splits into routine=ROUTINE and tag=TAG+3).
	;---------
	splitServerLocation(serverLocation, ByRef routine := "", ByRef tag := "") {
		serverLocation := serverLocation.clean(["$", "(", ")"])
		locationAry := serverLocation.split("^")
		
		maxIndex := locationAry.MaxIndex()
		if(maxIndex > 1)
			tag := locationAry[1]
		routine := locationAry[maxIndex] ; Always the last piece (works whether there was a tag before it or not)
	}
	
	;---------
	; DESCRIPTION:    Drop the offset ("+4" in "tag+4^routine", can also be negative) from the
	;                 given server (so we'd return "tag^routine").
	; PARAMETERS:
	;  serverLocation (I,REQ) - The server location to drop the offset from.
	; RETURNS:        The updated server code location.
	;---------
	dropOffsetFromServerLocation(serverLocation) {
		this.splitServerLocation(serverLocation, routine, tag)
		tag := tag.beforeString("+").beforeString("-")
		return tag.appendPiece("^", routine)
	}
	
	;---------
	; DESCRIPTION:    Given a file path, convert it to a "source-relative" path - that is, the relative path between the
	;                 source root folder (DLG-* or App *) and the given location.
	; PARAMETERS:
	;  path (I,REQ) - The path to convert.
	; RETURNS:        Relative path with leading backslash.
	;---------
	convertToSourceRelativePath(path) {
		path := FileLib.cleanupPath(path)
		
		sourceRoot := Config.path["EPIC_SOURCE_CURRENT"] "\"
		if(!path.startsWith(sourceRoot)) {
			ClipboardLib.setAndToastError(path, "path", "Could not copy source-relative path", "Path is not in source root")
			return ""
		}
		path := path.removeFromStart(sourceRoot)
		
		; Strip off one more parent - it's either one of the main folders (App *) or a DLG folder (DLG-*)
		path := "\" path.afterString("\") ; Keep the leading backslash
		
		return path
	}

	;---------
	; DESCRIPTION:    Check whether the given version is the latest one we have source for on this machine.
	; PARAMETERS:
	;  versionNum (I,REQ) - Version number (i.e. 12.1)
	; RETURNS:        true/false - is this the latest version?
	;---------
	isCurrentVersion(versionNum) {
		return (versionNum = this.findCurrentVersion())
	}

	;---------
	; DESCRIPTION:    Find the current source version, based on the source code found on this machine.
	; RETURNS:        Numeric version (like 12.1) for the latest version
	;---------
	findCurrentVersion() {
		latestPath := this.findCurrentVersionSourceFolder()
		return latestPath.afterString("C:\EpicSource\")
	}
	
	;---------
	; DESCRIPTION:    Find the source folder of the current version, by looking for the biggest version number we have a
	;                 folder for.
	; RETURNS:        Full path to the current version's source folder (no trailing backslash).
	;---------
	findCurrentVersionSourceFolder() {
		latestVersion := 0.0
		latestPath := ""
		
		Loop, Files, C:\EpicSource\*, D ; Don't try to use Config.path stuff here - we call this from inside.
		{
			; Only consider #[#].# folders
			if(!A_LoopFileName.matchesRegEx("\d{1,2}\.\d"))
				Continue
			
			if(A_LoopFileName > latestVersion) {
				latestVersion := A_LoopFileName
				latestPath := A_LoopFileLongPath
			}
		}
		
		return latestPath
	}
	
	;---------
	; DESCRIPTION:    Finds the current path to the latest installed version of EMC2.
	; RETURNS:        Full filepath (including the EpicD*.exe) for the latest installed version of EMC2.
	;---------
	findCurrentEMC2Path() {
		latestVersion := 0.0
		latestEMC2Folder := ""
		
		Loop, Files, C:\Program Files (x86)\Epic\v*.*, D
		{
			; Only consider versions where there's an EMC2 directory
			if(!FileLib.folderExists(A_LoopFileLongPath "\EMC2"))
				Continue
			
			version := A_LoopFileName.removeFromStart("v")
			if(version > latestVersion) {
				latestVersion := version
				latestEMC2Folder := A_LoopFileLongPath "\EMC2"
			}
		}
			
		return latestEMC2Folder "\Shared Files\EpicD" latestVersion.remove(".") ".exe"
	}

	;---------
	; DESCRIPTION:    Check whether the given string COULD be an EMC2 record ID - these are numeric except certain DLGs
	;                 that have prefixes (I, T, CS, R, etc).
	; PARAMETERS:
	;  id (I,REQ) - Possible ID to evaluate.
	; RETURNS:        true if possibly an ID, false otherwise.
	;---------
	couldBeEMC2ID(id) {
		; For special DLG IDs (SUs, TDE, searches, etc.), trim off leading letter so we recognize them as a numeric ID.
		if(id.startsWithAnyOf(["I", "T", "CS", "R"], letter))
			id := id.removeFromStart(letter)
		
		; IDs must be numeric (beyond the above special case).
		if(!id.isDigits())
			return false
		
		; No record ID is going to be 3 digits or less.
		return id >= 999
	}
	
	;---------
	; DESCRIPTION:    Checks whether the given INI and ID could plausibly be an EMC2 ID, based on whether we can map the
	;                 INI to one we know, and the ID's format.
	; PARAMETERS:
	;  ini (I,REQ) - INI to consider
	;  id  (I,REQ) - ID to consider
	; RETURNS:        true/false
	;---------
	couldBeEMC2Record(ini, id) { ; Checks whether this is PLAUSIBLY an EMC2 INI/ID, based on INI and ID format - no guarantee that it exists.
		; Need both INI and ID.
		if(ini = "" || id = "")
			return false
		
		; ID format check
		if(!this.couldBeEMC2ID(id))
			return false
		
		; INI check
		tempINI := this.convertToUsefulEMC2INI(ini)
		if(tempINI = "")
			return false
		
		return true
	}
	
	;---------
	; DESCRIPTION:    Convert the given "INI" into the useful version of itself.
	; PARAMETERS:
	;  ini (I,REQ) - The ini to convert, can be any of:
	;                 - Normal INI (DLG, zdq)
	;                 - Special INI that we want a different version of (ZQN => QAN)
	;                 - Word that describes an INI (Design, log, development log)
	; RETURNS:        The useful form of the INI, or "" if we couldn't match the input to one.
	;---------
	convertToUsefulEMC2INI(ini) {
		; Don't allow numeric "INIs" - they're just picking choices from the Selector, not converting a valid value.
		if(ini.isDigits())
			return ""
		
		s := this.getEMC2TypeSelector()
		return s.selectSilent(ini, "SUBTYPE") ; Silent selection - no popup.
	}

	;---------
	; DESCRIPTION:    Build my "standard" EMC2 object string with ini/id/title.
	; PARAMETERS:
	;  record         (I,REQ) - EpicRecord instance with ini/id/title populated as needed.
	;  startWithTitle (I,OPT) - Put the title at the start of the string instead of the end.
	;  doLink         (I,OPT) - Pass true to include a markdown-style link for the INI ID portion of the string.
	; RETURNS:        EMC2 object string
	;---------
	buildEMC2ObjectString(record, startWithTitle := false, doLink := false) {
		if(!record)
			return ""
		ini   := record.ini
		id    := record.id
		title := record.title

		iniID := ini " " id
		if (doLink) {
			url := new ActionObjectEMC2(id, ini).getLinkWeb()
			iniID := "[" iniID "](" url ")"
		}
		
		if(startWithTitle)
			return record.title.appendPiece(" - ", iniID)
		
		if(title = "")
			return iniID
		
		return iniID " - " title
	}

	;---------
	; DESCRIPTION:    Build my "standard" EMC2 object string, including a markdown-style link for the
	;                 INI ID bit.
	; PARAMETERS:
	;  record (I,REQ) - EpicRecord instance with ini/id/title populated as needed.
	; RETURNS:        EMC2 object string with markdown link
	;---------
	buildLinkedEMC2ObjectString(record) {
		return this.buildEMC2ObjectString(record, false, true)
	}
	
	;---------
	; DESCRIPTION:    Extract all EMC2 records from the given string and pick the "best" one (that is, the first exact match, then the first possible match).
	; PARAMETERS:
	;  text (I,REQ) - The string to pull EMC2 record references out of.
	; RETURNS:        EpicRecord representing the EMC2 record we picked, or "" if we couldn't find any.
	;---------
	getBestEMC2RecordFromText(text) {
		this.extractEMC2RecordsFromText(text, exacts, possibles)
		
		; Return the first exact match, then the first possible match.
		return DataLib.coalesce(exacts[1], possibles[1])
	}
	
	;---------
	; DESCRIPTION:    Extract all EMC2 records from the given string, prompt the user for which one to use, and put the resulting ID on the clipboard.
	; PARAMETERS:
	;  text (I,REQ) - The string to pull EMC2 record references out of.
	; NOTES:          If there is exactly 1 "exact" match (valid INI and ID), we'll always return it without a popup (even
	;                 if there are other potential matches with only a valid ID).
	;---------
	copyEMC2RecordIDFromText(text) {
		if(!text) {
			Toast.ShowError("Could not copy EMC2 record ID from string", "String is blank")
			return
		}
		
		record := this.selectEMC2RecordFromText(text)
		if(!record) {
			Toast.ShowError("Could not copy EMC2 record ID from string", "No potential EMC2 record IDs found in provided text: " text)
			return
		}
		
		ClipboardLib.setAndToast(record.id, "EMC2 " record.ini " ID")
	}
	
	;---------
	; DESCRIPTION:    Extract all EMC2 records from the given string and prompt the user if we find multiple, returning
	;                 the result.
	; PARAMETERS:
	;  text (I,REQ) - The string to pull EMC2 record references out of.
	; RETURNS:        "" if we didn't find any records or the user didn't pick one
	;                 EpicRecord instance representing their choice if they did pick one
	; NOTES:          If there is exactly 1 "exact" match (valid INI and ID), we'll always return it without a popup (even
	;                 if there are other potential matches with only a valid ID).
	;---------
	selectEMC2RecordFromText(text) {
		if(!this.extractEMC2RecordsFromText(text, exacts, possibles)) {
			; No matches at all
			Toast.ShowError("No potential EMC2 record IDs found in string: " text)
			return ""
		}
		; Debug.popup("text",text, "exacts",exacts, "possibles",possibles)
		
		; Only 1 exact match, just return it directly (ignoring any possibles).
		if(exacts.length() = 1) {
			exacts[1].ini := EpicLib.convertToUsefulEMC2INI(exacts[1].ini) ; Convert INI before we return.
			return exacts[1]
		}
		
		; Prompt the user (even if there's just 1 possible, this gives them the opportunity to enter the INI)
		data := this.selectFromEMC2RecordMatches(exacts, possibles)
		if(!data) ; User didn't pick an option
			return ""
		
		return new EpicRecord(data["INI"], data["ID"], data["TITLE"])
	}
	
	;---------
	; DESCRIPTION:    Check a set of titles (from a hard-coded set of windows) for EMC2 records and give the user the
	;                 option to pick between all of them.
	; PARAMETERS:
	;  ignoreIfNoTitle (I,OPT) - Set to true to only consider results that include a title.
	; RETURNS:        An EpicRecord instance describing the record the user picked, or "" if we couldn't find one or they
	;                 didn't select one.
	;---------
	selectEMC2RecordFromUsefulTitles(ignoreIfNoTitle := false) {
		windows := this.getUsefulEMC2RecordWindows()
		; Debug.popup("windows",windows)
		
		allExacts    := []
		allPossibles := []
		For _,window in windows {
			if(this.extractEMC2RecordsFromText(window.title, exacts, possibles, window.windowName)) {
				allExacts.appendArray(exacts)
				allPossibles.appendArray(possibles)
			}
		}
		; Debug.popup("allExacts",allExacts, "allPossibles",allPossibles)
		
		this.removeEMC2RecordDuplicates(allExacts, allPossibles)
		
		if(ignoreIfNoTitle) {
			tempAry := allExacts.clone()
			allExacts := []
			For _, record in tempAry {
				if(!StringLib.isNullOrWhitespace(record.title))
					allExacts.push(record)
			}
			tempAry := allPossibles.clone()
			allPossibles := []
			For _, record in tempAry {
				if(!StringLib.isNullOrWhitespace(record.title))
					allPossibles.push(record)
			}
		}

		; No exacts or possibles
		if(allExacts.length() + allPossibles.length() = 0) {
			Toast.ShowError("No potential EMC2 record IDs found.")
			return ""
		}
		
		; Only 1 exact match, just return it directly (ignoring any possibles).
		if(allExacts.length() = 1)
			return allExacts[1]
		
		; Prompt the user (even if there's just 1 possible, this gives them the opportunity to enter the INI)
		data := this.selectFromEMC2RecordMatches(allExacts, allPossibles)
		if(!data) ; User didn't pick an option
			return ""
		
		return new EpicRecord(data["INI"], data["ID"], data["TITLE"])
	}
	
	;---------
	; DESCRIPTION:    Ask the user to select from a list of DLG/branch folders.
	; PARAMETERS:
	;  title (I,REQ) - The title to use for the Selector popup.
	;  icon  (I,REQ) - The icon to use for the Selector popup.
	; RETURNS:        An array of paths for the chosen folders (one entry may be "LAUNCH" if that
	;                 choice is selected)
	;---------
	selectEpicSourceFolders(title, icon) {
		; Gather DLGs we already have nicer names for
		tl := new TableList("tlg.tls")
		tl.filterOutIfColumnBlank("RECORD")
		tl.filterOutIfColumnNoMatchRegEx("RECORD", "^\d+$") ; Numbers only (so current-version DLGs)
		knownDLGs := {} ; {dlgId: name}
		For recId, data in tl.getRowsByColumn("RECORD", "NAME")
			knownDLGs[recId] := { name:data["NAME_OUTPUT_PREFIX"] data["NAME"], abbrev:data["ABBREV"] }
		
		; Find all branch folders in the versioned EpicSource folders.
		folders := {} ; type => [ {name, path, abbrev} ]
		Loop, Files, C:\EpicSource\*, D
		{
			; Only consider #[#].# folders
			if (!A_LoopFileName.matchesRegEx("\d{1,2}\.\d"))
				Continue
			
			version := A_LoopFileLongPath.afterString("C:\EpicSource\")

			versionFolderPath := A_LoopFileLongPath
			Loop, Files, %versionFolderPath%\*, D
			{
				name := A_LoopFileName
				if (name.startsWith("App ") || name.endsWith(" Bin")) ; Ignore binary folders
					Continue

				; Categorize folders, add basic abbreviations (which may be overridden)
				if (name.startsWith("DLG-")) {
					dlgId := name.firstBetweenStrings("DLG-", "-")
					if (knownDLGs[dlgId]) {
						cat    := "Known DLGs"
						name   := "DLG " dlgId " - " knownDLGs[dlgId].name
						abbrev := knownDLGs[dlgId].abbrev
					} else if (name.startsWith("DLG-I")) {
						cat    := "SUs"
						name   := "DLG " dlgId
						abbrev := "s"
					} else {
						cat    := "Other Current DLGs"
						name   := "DLG " dlgId
						abbrev := "d"
					}
				} else if (name = "stage1") {
					cat := "Integration"
					if (this.isCurrentVersion(version)) {
						name   := "Stage 1 (Current)"
						abbrev := ["s1", "q"]
					} else {
						name   := "Stage 1 (" version ")"
						abbrev := "s" version.remove(".")
					}
				} else if (name = "final") {
					cat := "Integration"
					if (this.isCurrentVersion(version)) {
						name   := "Final (Current)"
						abbrev := "f"
					} else {
						name   := "Final (" version ")"
						abbrev := "f" version.remove(".")
					}
				} else {
					cat    := "User Branches"
					name   := name
					abbrev := [ name.remove("-").sub(1, 5), name ]
				}

				; Extra name cleanup
				if (A_LoopFileName.containsAnyOf(["-MFIN", "-MST2"])) ; Using original name since we're modifying the name var above
					name := name " (Merge)"

				if(!folders[cat])
					folders[cat] := []
				folders[cat].push({ name:name, path:A_LoopFileLongPath, abbrev:abbrev })
			}
		}

		; Also pull from the gitlab folder
		Loop, Files, C:\EpicSource\gitlab\*, D
		{
			cat := "GitLab"
			name := A_LoopFileName
			abbrev := this.buildAbbrevForRepoFolder(A_LoopFileName)

			if(!folders[cat])
				folders[cat] := []
			folders[cat].push({ name:name, path:A_LoopFileLongPath, abbrev:abbrev })
		}

		; Also pull from the cloudlab folder
		Loop, Files, C:\EpicSource\cloudlab\*, D
		{
			cat := "CloudLab"
			name := A_LoopFileName
			abbrev := this.buildAbbrevForRepoFolder(A_LoopFileName, ["ao-", "agent-orchestration-", "css-"])
			
			if(!folders[cat])
				folders[cat] := []
			folders[cat].push({ name:name, path:A_LoopFileLongPath, abbrev:abbrev })
		}

		; Also pull from the cloudlab folder in WSL (if it's installed - otherwise touching the path pops up an install prompt)
		if(MicrosoftLib.isWSLInstalled()) {
			wslRoot := Config.path["WSL_EPIC_SOURCE_ROOT"]
			Loop, Files, %wslRoot%\cloudlab\*, D
			{
				cat := "CloudLab WSL"
				name := A_LoopFileName
				abbrev := this.buildAbbrevForRepoFolder(A_LoopFileName, ["ao-", "agent-orchestration-", "css-"])
				
				if(!folders[cat])
					folders[cat] := []
				folders[cat].push({ name:name, path:A_LoopFileLongPath, abbrev:abbrev })
			}
		}

		; Reverse the order of the SUs and integration folders, so the more recent-version ones come first
		folders["SUs"]         := DataLib.reverseArray(folders["SUs"])
		folders["Integration"] := DataLib.reverseArray(folders["Integration"])

		s := new Selector().setTitle(title).setIcon(icon)
		this.addFolderChoicesForType(s, folders, "Known DLGs")
		this.addFolderChoicesForType(s, folders, "Other Current DLGs")
		this.addFolderChoicesForType(s, folders, "User Branches")
		this.addFolderChoicesForType(s, folders, "SUs", true)
		this.addFolderChoicesForType(s, folders, "Integration")
		
		s.addSectionHeader("Server")
		s.addChoice(new SelectorChoice({ NAME: "Server Top", ABBREV: "ess", PATH: "C:\EpicSource\Server" }))
		s.addChoice(new SelectorChoice({ NAME: "XGDB",       ABBREV: "x",   PATH: "C:\EpicSource\Server\XGDB" }))

		s.addSectionHeader("Other")
		s.addChoice(new SelectorChoice({ NAME: "XGDB Sync",  ABBREV: "xs",  PATH: "\\epic-nfs\nfs_ask\gborg\XGDB" }))
		s.addChoice(new SelectorChoice({ NAME: "Claude Top", ABBREV: "c",   PATH: "C:\EpicSource\claude" }))
		s.addChoice(new SelectorChoice({ NAME: "Dotfiles",   ABBREV: "dot", PATH: Config.path["USER_ROOT"] "\dotfiles" }))
		s.addChoice(new SelectorChoice({ NAME: "Launch",     ABBREV: "l",   PATH: "LAUNCH" }))
		
		this.addFolderChoicesForType(s, folders, "GitLab")
		
		this.addFolderChoicesForType(s, folders, "CloudLab", true)
		this.addFolderChoicesForType(s, folders, "CloudLab WSL")
		
		return s.promptMulti("PATH")
	}

	;---------
	; DESCRIPTION:    Find the base URL of the Primary Interconnect instance for the given environment, using the
	;                 locally checked-out InstanceSubscriptions.xml (see updateICInstanceSubscriptions.ahk).
	; PARAMETERS:
	;  denId (I,REQ) - The DEN ID of the environment.
	; RETURNS:        The base URL (i.e. https://vs-icx.epic.com/Interconnect-CDE), or "" if we couldn't find one
	;                 (or the user didn't pick one).
	; NOTES:          If any Primary instances are load-balanced, we only consider those - the single-server ones
	;                 next to them tend to be purpose-specific (Agents, PerimAuth, etc.). If that still leaves
	;                 multiple distinct URLs, the user picks one.
	;                 Prestos usually aren't in the file, so if we find nothing for a Presto DEN ID we fall back to
	;                 the standard Presto URL.
	;---------
	selectPrimaryInterconnectURL(denId) {
		if(denId = "" || !denId.isDigits()) { ; Blank check is needed because isDigits() is true for ""
			Toast.ShowError("Could not look up Interconnect URL", "DEN ID must be numeric, got: " denId)
			return ""
		}

		xmlPath := Config.buildPath("EPIC_INSTANCE_SUBSCRIPTIONS", "InstanceSubscriptions.xml")
		xml := ComObjCreate("Msxml2.DOMDocument.6.0")
		xml.async := false
		if(!xml.load(xmlPath)) {
			Toast.ShowError("Could not read Interconnect instance list", xml.parseError.reason, xmlPath)
			return ""
		}

		balancedURLs := []
		directURLs   := []
		For instance in xml.selectNodes("/Machines/Machine/Instances/Instance[DEN='" denId "' and InstanceType='Primary']") {
			name := instance.selectSingleNode("Name").text
			balancedHost := instance.selectSingleNode("LoadBalancedHost | loadBalancedHost") ; The file uses both casings
			if(balancedHost)
				balancedURLs.push(this.buildInterconnectURL(balancedHost.text, name))
			else
				directURLs.push(this.buildInterconnectURL(instance.selectSingleNode("../../Name").text, name)) ; Machine name
		}

		urls := balancedURLs.length() ? balancedURLs : directURLs
		urls.removeDuplicates() ; Load-balanced instances show up once per server behind the balancer

		if(urls.length() = 0) {
			; Prestos (5-digit DEN IDs starting with 3) usually aren't in the file, but follow a predictable pattern.
			if(denId.length() = 5 && denId.startsWith("3"))
				return Config.private["EPIC_PRESTO_IC_URL_BASE"].replaceTag("DEN_LAST_4", denId.sub(-3)) ; Last 4 digits

			Toast.ShowError("No Primary Interconnect instance found for DEN " denId, "", "The instance list only updates nightly, so new instances may be missing.")
			return ""
		}
		if(urls.length() = 1)
			return urls[1]

		s := new Selector().setTitle("Select Interconnect instance for DEN " denId ":")
		For i,url in urls
			s.addChoice(new SelectorChoice({ NAME:url, ABBREV:i, URL:url }))
		return s.prompt("URL")
	}
	;endregion ------------------------------ PUBLIC ------------------------------
	
	
	;region ------------------------------ PRIVATE ------------------------------
	;region EMC2 Record Extraction/Selection
	emc2TypeSelector := "" ; Selector instance (performance cache)
	
	;---------
	; DESCRIPTION:    Get a Selector instance you can use to map various INI-like strings to actual EMC2 INIs.
	; RETURNS:        Selector instance
	;---------
	getEMC2TypeSelector() {
		if(this.emc2TypeSelector)
			return this.emc2TypeSelector
		
		; Use ActionObject's TLS (filtered to EMC2-type types) for mapping INIs
		s := new Selector("actionObject.tls")
		s.dataTableList.filterOutIfColumnNoMatch("TYPE", ActionObject.Type_EMC2)
		
		this.emc2TypeSelector := s ; Cache for future use
		
		return s
	}
	
	;---------
	; DESCRIPTION:    Get an array of windows that are likely to contain useful EMC2 record IDs.
	; RETURNS:        Array of objects: {windowName: name of window from windows.tl, title: window's title}
	;---------
	getUsefulEMC2RecordWindows() {
		windows := [] ; [ {windowName, title} ]
		
		; Normal titles (none of these can have the record title in them, so don't include that bit)
		For _,windowName in ["EMC2", "Visual Studio", "Explorer"] {
			title := Config.windowInfo[windowName].getCurrTitle()
			title := title.removeFromEnd(windowName).clean("-") ; Trim the window name off the end - we're gonna show it at the start anyways.
			windows.push({windowName:windowName, title:title})
		}
		
		; Special "titles" that are further cleaned, or extracted from inside the window(s)
		For i,title in Chrome.getAllWindowTitles() ; Chrome window titles
			windows.push({windowName:"Chrome", title:title})
		For i,title in Outlook.getAllMessageTitles() ; Outlook message titles
			windows.push({windowName:"Outlook", title:title})
		
		return windows
	}
	
	;---------
	; DESCRIPTION:    Certain named windows will never have the EMC2 record title in them.
	; PARAMETERS:
	;  windowName (I,REQ) - The window name to check
	; RETURNS:        true/false - can this window's title contain the EMC2 record title?
	;---------
	canWindowIncludeEMC2RecordTitle(windowName) {
		; Not a named window - we don't know, so allow it.
		if(!windowName)
			return true
		
		; Certain windows will only ever include the INI/ID, never the record title.
		noTitleWindows := ["EMC2", "Visual Studio", "Explorer"]
		if(noTitleWindows.contains(windowName))
			return false
		
		; It could!
		return true
	}
	
	;---------
	; DESCRIPTION:    Given a string, pull all described EMC2 records out and return them.
	; PARAMETERS:
	;  text       (I,REQ) - The string to extract records from.
	;  exacts     (O,OPT) - "Exact" matches, where we have both a valid INI (or something representing an INI, like "design" or
	;                       "x") and ID (numeric or with a special DLG prefix like "I").
	;  possibles  (O,OPT) - Potential matches, where we only have a valid ID (user can enter the INI).
	;  windowName (I,OPT) - If provided, we'll stamp this window name on EpicRecord.label for all returned matches.
	;                       Can also affect whether we try to actually get the record title out of the given string.
	;---------
	extractEMC2RecordsFromText(text, ByRef exacts := "", ByRef possibles := "", windowName := "") {
		exacts    := []
		possibles := []
		
		; Make sure the text is in a decent state to be parsed.
		text := text.clean()
		
		; "Flatten" any dashed INIs (like PRJ-R) so that they don't get split up below.
		text := this.flattenDashedINIs(text)
		
		; First, give EpicRecord's more-stringent parsing logic a shot - since most titles are close to this format, it gives us the best chance at a nicer title.
		record := new EpicRecord().initFromRecordString(text)
		if(this.couldBeEMC2Record(record.ini, record.id)) {
			record.label := windowName
			record.title := this.cleanEMC2RecordTitle(record.title, record.ini, record.id)
			exacts.push(record)
		}
		
		; Split up the text and look for potential IDs.
		textBits := text.split([" ", ",", "-", "(", ")", "[", "]", "/", "\", ":", ".", "#", "`t"], " ").removeEmpties()
		For i,id in textBits {
			recordTitle := ""
			
			; Extract other potential info
			ini := textBits[i - 1] ; INI is assumed to be the piece just before the ID.
			if(this.canWindowIncludeEMC2RecordTitle(windowName)) ; Certain windows will never contain the record title - filter out the title here so it doesn't potentially "win" when there are duplicates.
				recordTitle := this.cleanEMC2RecordTitle(text, ini, id)
			
			; Match: Valid INI + ID.
			if(this.couldBeEMC2Record(ini, id)) {
				exacts.push(new EpicRecord(ini, id, recordTitle, windowName))
				Continue
			}
			
			; Possible: ID has potential, but no valid INI.
			if(this.couldBeEMC2ID(id))
				possibles.push(new EpicRecord("", id, recordTitle, windowName))
		}
		
		; Filter out duplicates.
		this.removeEMC2RecordDuplicates(exacts, possibles)
		
		; Convert all exact maches' INIs.
		For i,exact in exacts
			exacts[i].ini := EpicLib.convertToUsefulEMC2INI(exact.ini)
		
		; Debug.popup("textBits",textBits, "exacts",exacts, "possibles",possibles)
		return (exacts.length() + possibles.length()) > 0
	}
	
	;---------
	; DESCRIPTION:    Clean up and trim an EMC2 record's title.
	; PARAMETERS:
	;  title (I,REQ) - The title to clean.
	;  ini   (I,OPT) - INI of the record if we should remove it.
	;  id    (I,OPT) - ID  of the record if we should remove it.
	; RETURNS:        The title, but with extraneous bits (like the INI, ID, and "DBC" prefix) removed.
	;---------
	cleanEMC2RecordTitle(title, ini := "", id := "") {
		delims := ["-", "/", "\", ":"]
		
		; Take INI and ID (and anything in between) out if they're given.
		iniAndID := ini title.firstBetweenStrings(ini, id) id
		title := title.remove(iniAndID).clean(delims)

		; Reduce full DBC name
		title := title.replace("DIAGNOSE BEHANDEL COMBINATIE", "DBC")

		; Replace Spectre's severity + DBC (reduced above) with a simpler "security".
		if(title.startsWithAnyOf(["(High) DBC", "(Med) DBC"], prefix))
			title := title.replace(prefix, "DBC / Security")
		
		; The "DBC" prefix isn't helpful when most of my records have it.
		title := title.removeFromStart("DBC")
		
		return title.clean(delims)
	}
	
	;---------
	; DESCRIPTION:    "Flatten" (remove dash) any INIs that contain a dash, so that they don't get split up.
	; PARAMETERS:
	;  text (I,REQ) - The text to consider
	; RETURNS:        Same text, but with the dashes inside any known dashed INIs removed.
	; NOTES:          This is undone by convertToUsefulEMC2INI().
	;---------
	flattenDashedINIs(text) {
		text := text.replace("PRJ-R", "PRJR") ; Project Readiness
		text := text.replace("XDS-I", "XDSI") ; Design Issues
		text := text.replace("DLG-H", "DLGH") ; DLG History
		
		if(!text.afterString("DLG-I").firstChar().isNum()) { ; Make sure we're not mashing together DLG-I##### (SU DLG).
			text := text.replace("DLG-I", "DLGI") ; DLG Issues
		}
		
		return text
	}
	
	;---------
	; DESCRIPTION:    Remove duplicates from the given arrays - there should only contain 1 EpicRecord instance with any
	;                 given ID across both arrays, with exacts winning.
	; PARAMETERS:
	;  exacts    (IO,REQ) - Array of exact matches as EpicRecord instances, will be updated.
	;  possibles (IO,REQ) - Array of potential matches as EpicRecord instances, will be updated.
	; NOTES:          Titles are used to break ID ties - shorter title wins.
	;---------
	removeEMC2RecordDuplicates(ByRef exacts, ByRef possibles) {
		; Filter out duplicates inside exacts.
		exactsToKeep := {} ; {id: indexInExacts} ; We store the index so we can maintain the order (instead of sorting by ID)
		For exactLn,exact in exacts {
			id := exact.id
			
			; New ID, store it off.
			if(!exactsToKeep[id]) {
				exactsToKeep[id] := exactLn
				Continue
			}
			
			; ID already exists - decide whether to keep our stored index or replace it with the new one.
			; Note: we're assuming each ID only goes with 1 INI, chances of the same ID for multiple INIs in the
			; same string seem slim.
			storedExactLn := exactsToKeep[id] ; Line number in exacts[]
			storedExact := exacts[storedExactLn]
			storedTitle := storedExact.title

			; Either way, combine the two window names so we use both in any eventual popups.
			storedExact.label := this.combineWindowNames(storedExact.label, exact.label)
			
			; The new exact only wins if it has a shorter title (and actually has a title).
			title := exact.title
			if(!title)
				Continue
			if(storedTitle && title.length() >= storedTitle.length())
				Continue
			
			; New exact wins, overwrite the old one.
			exact.label := storedExact.label ; Pull the combined window names from the stored exact.
			exactsToKeep[id] := exactLn
		}
		
		; Put the results back into exacts, in the original order (not the ID order found in exactsToKeep).
		exactsTemp := {}
		For _,i in exactsToKeep
			exactsTemp[i] := exacts[i]
		exacts := exactsTemp.toValuesArray()
		
		; Filter out possibles for IDs we already have in exacts (we don't really see duplicates within possibles).
		possiblesTemp := []
		For _,possible in possibles {
			if(!exactsToKeep[possible.id])
				possiblesTemp.push(possible)
		}
		possibles := possiblesTemp
	}

	;---------
	; DESCRIPTION:    Combine two forward-slash-delimited lists of window names.
	; PARAMETERS:
	;  windowNames1 (I,REQ) - First set of window names
	;  windowNames2 (I,REQ) - Second set of window names
	; RETURNS:        Combined (with no duplicates) forward-slash-delimited list of window names.
	;---------
	combineWindowNames(windowNames1, windowNames2) {
		; Combine both into an array and drop duplicates.
		combinedNames := windowNames1.split("/").appendArray(windowNames2.split("/"))
		combinedNames.removeDuplicates()
		
		return combinedNames.join("/")
	}
	
	;---------
	; DESCRIPTION:    Build a Selector and ask the user to pick from the matches we found.
	; PARAMETERS:
	;  exacts    (I,REQ) - Array of confirmed EpicRecord objects, from extractEMC2RecordsFromText.
	;  possibles (I,REQ) - Array of potential EpicRecord objects, from extractEMC2RecordsFromText.
	; RETURNS:        Data array from Selector.prompt().
	;---------
	selectFromEMC2RecordMatches(exacts, possibles) {
		abbrevsCache := []
		s := new Selector().setTitle("Select EMC2 Object to use:").addOverrideFields(["INI"])
		
		s.addSectionHeader("Full matches")
		For _,record in exacts
			s.addChoice(this.buildChoiceFromEMC2Record(record, abbrevsCache))
		
		s.addSectionHeader("Potential IDs")
		For _,record in possibles
			s.addChoice(this.buildChoiceFromEMC2Record(record, abbrevsCache))
		
		data := s.prompt()
		if(data)
			data["INI"] := EpicLib.convertToUsefulEMC2INI(data["INI"]) ; Convert INI before we return.
		
		return data
	}
	
	;---------
	; DESCRIPTION:    Turn the provided EpicRecord object into a SelectorChoice to show to the user.
	; PARAMETERS:
	;  record        (I,REQ) - EpicRecord object to use.
	;  abbrevsCache (IO,REQ) - Array of all abbrevsCache so far, used to avoid duplicates. We'll add the one we generates from
	;                           this choice.
	; RETURNS:        SelectorChoice instance describing the provided record.
	;---------
	buildChoiceFromEMC2Record(record, ByRef abbrevsCache) {
		ini         := record.ini
		id          := record.id
		title       := record.title
		windowNames := record.label ; Can be a single name, or a /-delimited list.
		
		name := ""
		if(windowNames)
			name .= windowNames " - "
		if(ini)
			name .= ini " "
		name .= id
		if(title)
			name .= " - " title
		
		; Abbreviation comes from window name(s) or INI.
		if(windowNames) {
			abbrev := []
			For _, windowName in windowNames.split("/")
				abbrev.push(DataLib.forceUniqueValue(StringLower(windowName.sub(1, 2)), abbrevsCache))
		} else if(ini) {
			abbrev := DataLib.forceUniqueValue(StringLower(ini.charAt(1)), abbrevsCache)
		} else {
			abbrev := DataLib.forceUniqueValue("u", abbrevsCache)
		}
		
		return new SelectorChoice({NAME:name, ABBREV:abbrev, INI:ini, ID:id, TITLE:title})
	}
	;endregion EMC2 Record Extraction/Selection
	
	;---------
	; DESCRIPTION:    Build a useful abbreviation for the given folder name, trying to include each
	;                 hyphen-delimited piece.
	; PARAMETERS:
	;  folderName     (I,REQ) - The folder name to reduce
	;  ignorePrefixes (I,OPT) - If you want to ignore certain prefixes, pass them here as an array
	; RETURNS:        Abbreviation to use
	;---------
	buildAbbrevForRepoFolder(folderName, ignorePrefixes := "") {
		; Drop agent-orchestration stuff
		if(folderName.startsWithAnyOf(ignorePrefixes, prefix))
			folderName := folderName.removeFromStart(prefix)
		
		; Take the reduced bits of each remaining piece
		nameSplit := folderName.split("-")
		abbrev := ""
		For i, bit in nameSplit {
			if (i = nameSplit.Count())
				abbrev .= bit.sub(1, 4) ; Take a little more of the last bit since it's usually the most descriptive
			else	
				abbrev .= bit.sub(1, 1)
		}

		return abbrev
	}

	;---------
	; DESCRIPTION:    Add a set of DLG/branch folder choices to the given selector.
	; PARAMETERS:
	;  s              (I,REQ) - Selector instance
	;  folders        (I,REQ) - Folders array, type => [ {name, path, abbrev} ]
	;  type           (I,REQ) - The type to add choices for (index into folders object)
	;  forceNewColumn (I,OPT) - Pass true to force a new column of choices with this set's header.
	;---------
	addFolderChoicesForType(s, folders, type, forceNewColumn := false) {
		if (folders[type].length() <= 0)
			return

		if(forceNewColumn)
			s.addSectionHeader("! " type) ; Start a new column
		else
			s.addSectionHeader(type)

		For _, f in folders[type]
			s.addChoice(new SelectorChoice({ NAME: f.name, ABBREV: f.abbrev, PATH: f.path }))
	}
	
	;---------
	; DESCRIPTION:    Build the base URL for an Interconnect instance.
	; PARAMETERS:
	;  host         (I,REQ) - The server or load-balanced host. Short names (i.e. vs-icx) get .epic.com added.
	;  instanceName (I,REQ) - The instance name from InstanceSubscriptions.xml.
	; RETURNS:        The base URL
	; NOTES:          A few instance names are missing the Interconnect- prefix, but the URL still needs it.
	;---------
	buildInterconnectURL(host, instanceName) {
		if(!host.contains("."))
			host .= ".epic.com"

		return "https://" host "/" instanceName.prependIfMissing("Interconnect-")
	}
	;endregion ------------------------------ PRIVATE ------------------------------
}
