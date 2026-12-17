# Cursor keybindings

Emacs-style keys for Cursor, from `keybindings.json` next to this file (`install.sh --cursor` links it). The table was generated from that file on 2026-12-16; regenerate by hand if you change the bindings.


| Chord | Command | When |
|-------|---------|------|
| `Cmd+I` | `composerMode.agent` | — |
| `Shift+enter` | `workbench.action.terminal.sendSequence` | `terminalFocus` |
| `Ctrl+X M` | `workbench.action.toggleMaximizedPanel` | — |
| `Alt+Cmd+S` | `workbench.action.toggleUnifiedSidebarFromKeyboard` | `cursor.agentIdeUnification.enabled == true && !isAuxiliaryWindowFocusedContext` |
| `Ctrl+X Ctrl+C` | `workbench.action.terminal.new` | `terminalFocus` |
| `Ctrl+X Ctrl+K` | `workbench.action.terminal.kill` | `terminalFocus` |
| `Ctrl+X up` | `workbench.action.terminal.focusPrevious` | `terminalFocus` |
| `Ctrl+X down` | `workbench.action.terminal.focusNext` | `terminalFocus` |
| `Cmd+\` | `workbench.action.terminal.focus` | `editorTextFocus` |
| `Cmd+\` | `workbench.action.focusActiveEditorGroup` | `terminalFocus` |
| `Cmd+\` | `-workbench.action.terminal.split` | `terminalFocus` |
| `Cmd+\` | `workbench.action.focusActiveEditorGroup` | `explorerViewletFocus` |
| `Ctrl+X Ctrl+Z` | `workbench.action.toggleZenMode` | — |
| `Ctrl+X Ctrl+G` | `gitlens.showGraphView` | — |
| `Ctrl+X Ctrl+E` | `workbench.view.explorer` | — |
| `Ctrl+X Ctrl+T` | `workbench.action.terminal.toggleTerminal` | — |
| `Ctrl+X Ctrl+S` | `workbench.action.files.save` | `editorTextFocus` |
| `Ctrl+X S` | `workbench.action.findInFiles` | — |
| `Ctrl+X O` | `workbench.action.focusFirstEditorGroup` | `terminalFocus` |
| `Ctrl+X O` | `workbench.action.focusNextGroup` | `editorTextFocus && multipleEditorGroups && !activeEditorGroupLast` |
| `Ctrl+X O` | `workbench.action.terminal.focus` | `editorTextFocus` |
| `Ctrl+X O` | `workbench.action.focusActiveEditorGroup` | `explorerViewletFocus` |
| `Ctrl+X Ctrl+I` | `editor.action.indentLines` | `editorTextFocus && !editorReadonly` |
| `Alt+Shift+P` | `editor.action.moveLinesUpAction` | `editorTextFocus && !editorReadonly` |
| `Alt+Shift+N` | `editor.action.moveLinesDownAction` | `editorTextFocus && !editorReadonly` |
| `Ctrl+X Ctrl+P` | `test-navigator.jumpTest` | `editorTextFocus` |
| `Cmd+.` | `editor.action.revealDefinition` | `editorHasDefinitionProvider && editorTextFocus` |
| `Ctrl+X Ctrl+Shift+P` | `test-navigator.createTest` | `editorTextFocus` |
| `Cmd+,` | `-workbench.action.openSettings` | — |
| `Cmd+,` | `workbench.action.navigateBack` | — |
| `Cmd+/` | `editor.action.commentLine` | `editorTextFocus && !editorReadonly` |
| `Ctrl+M` | `-editor.action.toggleTabFocusMode` | — |
| `Cmd+J` | `workbench.action.togglePanel` | — |
| `Cmd+J` | `-workbench.action.chat.toggleAgentMode` | — |
| `escape` | `workbench.action.chat.stopInChatSession` | `inChat` |
| `Alt+Cmd+J` | `runCommands` | `editorTextFocus && (resourceExtname == .json \|\| resourceExtname == .jsonc)` |
| `Alt+Shift+Cmd+J` | `runCommands` | `editorTextFocus && (resourceExtname == .json \|\| resourceExtname == .jsonc)` |
| `Ctrl+X Ctrl+F` | `workbench.action.quickOpen` | — |
| `Ctrl+X B` | `workbench.action.showAllEditorsByMostRecentlyUsed` | — |
| `Ctrl+X K` | `workbench.action.closeActiveEditor` | `!terminalFocus` |
| `Ctrl+X 0` | `workbench.action.closeEditorsInGroup` | `!terminalFocus && !auxiliaryBarFocus` |
| `Ctrl+X 0` | `workbench.action.closeAuxiliaryBar` | `!terminalFocus && auxiliaryBarFocus` |
| `Ctrl+X 1` | `workbench.action.closeEditorsInOtherGroups` | `!terminalFocus` |
| `Ctrl+X 2` | `workbench.action.splitEditorDown` | `!terminalFocus` |
| `Ctrl+X 3` | `workbench.action.splitEditorRight` | `!terminalFocus` |
| `Ctrl+X 4` | `workbench.action.toggleEditorGroupLayout` | `!terminalFocus` |
| `Ctrl+X left` | `workbench.action.previousEditor` | `editorTextFocus` |
| `Ctrl+X right` | `workbench.action.nextEditor` | `editorTextFocus` |
| `Ctrl+X Ctrl+W` | `workbench.action.files.saveAs` | `!terminalFocus` |
| `` Ctrl+X ` `` | `editor.action.marker.next` | `editorTextFocus` |
| `Ctrl+A` | `cursorHome` | `editorTextFocus` |
| `Ctrl+E` | `cursorEnd` | `editorTextFocus` |
| `Ctrl+F` | `cursorRight` | `editorTextFocus` |
| `Ctrl+B` | `cursorLeft` | `editorTextFocus` |
| `Ctrl+N` | `cursorDown` | `editorTextFocus && !suggestWidgetVisible` |
| `Ctrl+P` | `cursorUp` | `editorTextFocus && !suggestWidgetVisible` |
| `Ctrl+D` | `deleteRight` | `editorTextFocus && !editorReadonly` |
| `Ctrl+H` | `deleteLeft` | `editorTextFocus && !editorReadonly` |
| `Ctrl+K` | `deleteAllRight` | `editorTextFocus && !editorReadonly` |
| `Ctrl+T` | `editor.action.transposeLetters` | `editorTextFocus && !editorReadonly` |
| `Ctrl+O` | `lineBreakInsert` | `editorTextFocus && !editorReadonly` |
| `Alt+F` | `cursorWordEndRight` | `editorTextFocus` |
| `Alt+B` | `cursorWordStartLeft` | `editorTextFocus` |
| `Alt+D` | `deleteWordRight` | `editorTextFocus && !editorReadonly` |
| `Alt+backspace` | `deleteWordLeft` | `editorTextFocus && !editorReadonly` |
| `Alt+M` | `cursorHome` | `editorTextFocus` |
| `Alt+Shift+6` | `editor.action.joinLines` | `editorTextFocus && !editorReadonly` |
| `Alt+U` | `editor.action.transformToUppercase` | `editorTextFocus && !editorReadonly` |
| `Alt+L` | `editor.action.transformToLowercase` | `editorTextFocus && !editorReadonly` |
| `Alt+C` | `editor.action.transformToTitlecase` | `editorTextFocus && !editorReadonly` |
| `Alt+Shift+,` | `cursorTop` | `editorTextFocus` |
| `Alt+Shift+.` | `cursorBottom` | `editorTextFocus` |
| `Ctrl+V` | `cursorPageDown` | `editorTextFocus` |
| `Alt+V` | `cursorPageUp` | `editorTextFocus` |
| `Alt+G G` | `workbench.action.gotoLine` | — |
| `Alt+.` | `editor.action.revealDefinition` | `editorHasDefinitionProvider && editorTextFocus` |
| `Ctrl+S` | `actions.find` | `editorFocus && !findWidgetVisible` |
| `Ctrl+S` | `editor.action.nextMatchFindAction` | `editorFocus && findWidgetVisible` |
| `Ctrl+R` | `actions.find` | `editorFocus && !findWidgetVisible` |
| `Ctrl+R` | `editor.action.previousMatchFindAction` | `editorFocus && findWidgetVisible` |
| `Alt+Shift+5` | `editor.action.startFindReplace` | `editorFocus` |
| `Ctrl+G` | `closeFindWidget` | `findWidgetVisible` |
| `Ctrl+G` | `removeSecondaryCursors` | `editorHasMultipleSelections && textInputFocus` |
| `Ctrl+G` | `cancelSelection` | `editorHasSelection && textInputFocus` |
| `Ctrl+G` | `workbench.action.closeQuickOpen` | `inQuickOpen` |
| `Ctrl+W` | `runCommands` | `editorTextFocus && editorHasSelection && !editorReadonly` |
| `Alt+W` | `runCommands` | `editorTextFocus && editorHasSelection` |
| `Ctrl+Y` | `editor.action.clipboardPasteAction` | `editorTextFocus && !editorReadonly` |
| `Ctrl+/` | `undo` | `editorTextFocus && !editorReadonly` |
| `Ctrl+X U` | `undo` | `editorTextFocus && !editorReadonly` |
| `Ctrl+X H` | `editor.action.selectAll` | `editorTextFocus` |
| `Ctrl+X Ctrl+U` | `editor.action.transformToUppercase` | `editorTextFocus && !editorReadonly` |
| `Ctrl+X Ctrl+L` | `editor.action.transformToLowercase` | `editorTextFocus && !editorReadonly` |
| `Ctrl+space` | `_setContext` | `editorTextFocus && !emacsMark` |
| `Ctrl+Shift+2` | `_setContext` | `editorTextFocus && !emacsMark` |
| `Ctrl+space` | `cancelSelection` | `editorTextFocus && emacsMark` |
| `Ctrl+Shift+2` | `cancelSelection` | `editorTextFocus && emacsMark` |
| `Ctrl+F` | `cursorRightSelect` | `editorTextFocus && emacsMark` |
| `Ctrl+B` | `cursorLeftSelect` | `editorTextFocus && emacsMark` |
| `Ctrl+N` | `cursorDownSelect` | `editorTextFocus && emacsMark` |
| `Ctrl+P` | `cursorUpSelect` | `editorTextFocus && emacsMark` |
| `Ctrl+A` | `cursorHomeSelect` | `editorTextFocus && emacsMark` |
| `Ctrl+E` | `cursorEndSelect` | `editorTextFocus && emacsMark` |
| `Alt+F` | `cursorWordEndRightSelect` | `editorTextFocus && emacsMark` |
| `Alt+B` | `cursorWordStartLeftSelect` | `editorTextFocus && emacsMark` |
| `Alt+Shift+,` | `cursorTopSelect` | `editorTextFocus && emacsMark` |
| `Alt+Shift+.` | `cursorBottomSelect` | `editorTextFocus && emacsMark` |
| `Ctrl+V` | `cursorPageDownSelect` | `editorTextFocus && emacsMark` |
| `Alt+V` | `cursorPageUpSelect` | `editorTextFocus && emacsMark` |
| `up` | `cursorUpSelect` | `editorTextFocus && emacsMark && !suggestWidgetVisible` |
| `down` | `cursorDownSelect` | `editorTextFocus && emacsMark && !suggestWidgetVisible` |
| `left` | `cursorLeftSelect` | `editorTextFocus && emacsMark` |
| `right` | `cursorRightSelect` | `editorTextFocus && emacsMark` |
| `Alt+left` | `cursorWordLeftSelect` | `editorTextFocus && emacsMark` |
| `Alt+right` | `cursorWordEndRightSelect` | `editorTextFocus && emacsMark` |
| `Cmd+left` | `cursorHomeSelect` | `editorTextFocus && emacsMark` |
| `Cmd+right` | `cursorEndSelect` | `editorTextFocus && emacsMark` |
| `Cmd+up` | `cursorTopSelect` | `editorTextFocus && emacsMark` |
| `Cmd+down` | `cursorBottomSelect` | `editorTextFocus && emacsMark` |
| `home` | `cursorHomeSelect` | `editorTextFocus && emacsMark` |
| `end` | `cursorEndSelect` | `editorTextFocus && emacsMark` |
| `pageup` | `cursorPageUpSelect` | `editorTextFocus && emacsMark && !suggestWidgetVisible` |
| `pagedown` | `cursorPageDownSelect` | `editorTextFocus && emacsMark && !suggestWidgetVisible` |
| `Ctrl+G` | `runCommands` | `textInputFocus && emacsMark` |
| `escape` | `runCommands` | `textInputFocus && emacsMark` |
