-- "Emacs in cmux": a tiny app that opens files in the Emacs of the focused cmux
-- workspace, through ~/.local/bin/e. cmux 2's Text Editor setting
-- (files.textEditor) takes only an app, not a command; naming this app there
-- (Settings > Code Editor > External Editor > Text editor) sends "Open in
-- Text Editor" and chat citations to Emacs in a cmux split.
-- install.sh builds it into ~/Applications with osacompile.

on open theItems
	set e to POSIX path of (path to home folder) & ".local/bin/e"
	repeat with f in theItems
		set p to POSIX path of f
		do shell script "PATH=/opt/homebrew/bin:/usr/local/bin:$PATH E_WORKSPACE=focused E_FOCUS=1 " & quoted form of e & " " & quoted form of p & " >/dev/null 2>&1"
	end repeat
end open

on run
	display dialog "Emacs in cmux opens files in the Emacs of the focused cmux workspace. Name this app in cmux Settings > Code Editor > External Editor > Text editor." buttons {"OK"} default button 1 with title "Emacs in cmux"
end run
