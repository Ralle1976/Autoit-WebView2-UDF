#include-once

; #INDEX# =======================================================================================================================
; Title .........: WebView2_UserDataFolder
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: The look at the user data folder that comes before a creation starts the runtime
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; The runtime starts a browser process for the user data folder of a creation. For
; a folder that is a file or lies below one it started that process all the same,
; and at times it never answered: the creation ended with a timeout and the
; process stayed. No folder can be a file or lie below one, so that is found out
; here, with Windows calls only, before anything is started.
;
; Nothing else is decided here. Windows names one reason for a folder it did not
; create, the same for a drive that is missing and for a path written with
; forward slashes, which the runtime may well take. So every folder without a
; file in the way goes to the runtime, which refuses one it cannot use with its
; HRESULT.
;
; ===============================================================================================================================

Global Const $WV2_ATTRIBUTE_DIRECTORY = 0x10   ; FILE_ATTRIBUTE_DIRECTORY

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2_FolderBelowFile
; Description ...: Is the user data folder a file, or does its path lead through one?
; Syntax ........: _WV2_FolderBelowFile($sUserDataFolder)
; Parameters ....: $sUserDataFolder - The path a creation would hand to the runtime
; Return values .: True  - The folder is a file or a file lies above it: no folder can be there
;                  False - Nothing found that forbids the folder, which is no proof
;                          that the runtime can use it
; Remarks .......: Windows is asked for the folder itself. Is it not there, the path
;                  is followed upwards to the next entry that is, which decides. A
;                  path on a network share is not followed: a share that cannot be
;                  reached takes long to ask, once for every part of the path.
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WV2_FolderBelowFile($sUserDataFolder)
    Local $iAttributes = __WV2_EntryAttributes($sUserDataFolder)
    If $iAttributes = -1 And StringLeft($sUserDataFolder, 2) <> "\\" Then
        Local $sAbove = StringRegExpReplace($sUserDataFolder, "[\\/]+$", "")
        While StringInStr($sAbove, "\") + StringInStr($sAbove, "/") > 0
            $sAbove = StringRegExpReplace($sAbove, "^(.*)[\\/][^\\/]*$", "$1")
            $iAttributes = __WV2_EntryAttributes($sAbove)
            If $iAttributes <> -1 Then ExitLoop
        WEnd
    EndIf
    Return $iAttributes <> -1 And BitAND($iAttributes, $WV2_ATTRIBUTE_DIRECTORY) = 0
EndFunc   ; ==> _WV2_FolderBelowFile

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2_EntryAttributes
; Description ...: The attributes Windows keeps for a file or folder; -1 when there is no such entry
; ===============================================================================================================================
Func __WV2_EntryAttributes($sPath)
    Local $aAttributes = DllCall("kernel32.dll", "long", "GetFileAttributesW", "wstr", $sPath)
    If @error Then Return -1
    Return $aAttributes[0]
EndFunc   ; ==> __WV2_EntryAttributes

; ===============================================================================================================================
; End of WebView2_UserDataFolder.au3
; ===============================================================================================================================
