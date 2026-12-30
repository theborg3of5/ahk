; Hotkeys to run/activate various programs.

!`::    Config.runProgram("Process Explorer")
#b::    Config.runProgram("Beeper")
#e::    Config.activateProgram("Explorer", Explorer.ThisPCFolderUUID) ; Start up at "This PC" folder if we have to run it.
#s::    Config.activateProgram("Slack")
#p::    Config.activateProgram("MTPutty")
^!+a::  VSCode.activateCode("AHK", Config.path["AHK_ROOT"] "\admin\ahk.code-workspace")
^!+g::  Config.activateProgram("Chrome")
^!+n::  Config.activateProgram("Notepad++")
^!#b::  BeyondCompare.compareStrings() ; Empty strings to open two empty files
^!#t::  Config.runProgram("Teams")
^!#v::  Config.runProgram("VSCode", "--profile Default")
^!#/::  Config.activateProgram("AutoHotkey WinSpy")
~^!#+t::Config.activateProgram("TickTick") ; ~ to avoid copilot launch

; Some programs are work-specific
#If Config.contextIsWork
	#c::   Config.runProgram("Claude")
	^!+c:: Config.runProgram("Windows Terminal", "-p ""Git Bash"" -d C:\EpicSource\claude -- " Config.getProgramPath("Claude Code"))
	^!+e:: Config.activateProgram("EMC2", "EMC2Update") ; EMC2 needs this parameter to start up correctly.
	^!+s:: VSCode.activateCode("EpicCode", Config.path["USER_ROOT"] "\EpicCode\EpicCode.code-workspace")
	^!+t:: Config.activateProgram("T3 Code")
	^!+u:: Config.activateProgram("Thunder")
	^!+x:: VSCode.launchCode("EpicCode", "--folder-uri file:///" Config.path["EPIC_SOURCE_SERVER"] "\XGDB")
	^!+.:: VSCode.activateCode("Bash", "--folder-uri file:///" Config.path["USER_ROOT"] "\dotfiles")
	^!#+v::Config.runProgram("Visual Studio")
#If

; Some programs are only available on specific machines
#If Config.machineIsHomeDesktop
	^!#f::
		; Safety check for VPN
		if(Config.doesWindowExist("Cisco VPN")) {
			MsgBox, VPN running!
			return
		}
		Config.runProgram("Firefox Portable")
	return
#If Config.machineIsHomeDesktop || Config.machineIsWorkDesktop || Config.machineIsHomeLaptop
	#f::  Config.activateProgram("Everything")
	#t::  Config.activateProgram("Telegram")
	^!+o::Config.activateProgram("OneNote")
	^!#g::Config.activateProgram("GitHub Desktop")
#If Config.machineIsWorkDesktop
	^!#e::Config.activateProgram("Outlook")
#If

; Open up a temporary file in Notepad++ as a scratchpad.
^!#n::NotepadPlusPlus.openTempText("") ; Blank to clear it out
