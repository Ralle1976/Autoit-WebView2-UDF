#include-once
#include "WebView2_COM.au3"
#include "WebView2_Navigation.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_Frames
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: Registration and bookkeeping of the frames of an instance - the events,
;                  the interfaces, the console lines and the table of the instances.
;                  The plumbing of WebView2_FrameNavigation.au3, which owns the policy
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; A frame (an iframe) is covered by two events:
;   FrameNavigationStarting on the instance - "the wide event". It comes for every
;       frame, but hands over the instance and not the frame: it knows no name.
;   NavigationStarting on the frame itself. It comes for that frame alone, and the
;       sender is the frame, so the name can be read. It is registered the moment the
;       frame is created (FrameCreated on the instance, and on every frame again for
;       the frames nested in it).
;
; A frame with an event of its own decides alone. A frame without one - a runtime
; without ICoreWebView2Frame2, or a frame that existed before the policy was called -
; is decided by the wide event. A callback policy cannot decide it: it cancels the
; frame and writes one line per instance ($WV2FR_LINE_UNSEEN).
;
; How the wide event tells the two apart: both events name the same navigation id,
; the wide one first. The wide event remembers the id in the row of the instance, and
; the frame handler deletes it wherever it finds it. Is the id still there at the next
; wide event, no frame handler reported it: that frame had no event of its own.
;
; The order is the documented one: every FrameNavigationStarting handler runs before
; the NavigationStarting handlers of the frame, both get the same arguments object, and
; the handler that writes Cancel last decides. The two counts below let a proof read it
; back on a runtime: a frame navigation that comes before its wide event is asked
; without the mark.
;
; The table has one row per instance and no pointer to a frame. A frame is touched
; while it is created only, and the reference the runtime hands over is released right
; after - without that the host grows 180 KB per 200 cycles on x64, 128 KB on x86.
; _WebView2_Close forgets the row (WebView2_Native.au3).
;
; The interface identifiers are the ones WebView2.h declares (SDK 1.0.3650.58).
; ===============================================================================================================================

Global Const $sIID_ICoreWebView2_4 = "{20D02D59-6DF2-42DC-BD06-F98A694B1302}"
Global Const $sIID_ICoreWebView2Frame2 = "{7A6A5834-D185-4DBF-B63F-4A9BC43107D4}"
Global Const $sIID_ICoreWebView2Frame7 = "{3598CFA2-D85D-5A9F-9228-4DDE1F59EC64}"

; The table of the instances: one row per instance
Global Const $WV2FR_COL_WEBVIEW = 0        ; the instance
Global Const $WV2FR_COL_WIDE = 1           ; the wide event is registered
Global Const $WV2FR_COL_CREATED = 2        ; the creation of frames is registered
Global Const $WV2FR_COL_OWN_EVENT = 3      ; a frame of the instance got an event of its own
Global Const $WV2FR_COL_MARK = 4           ; the navigation id the wide event remembers, 0 for none
Global Const $WV2FR_COL_SAID = 5           ; the line of the unseen frame was written
Global Const $WV2FR_COL_TOLD = 6           ; the line of the three-parameter callback was written
Global Const $WV2FR_COLUMNS = 7
Global $__g_aWV2FR_Table[1][$WV2FR_COLUMNS]
Global $__g_iWV2FR_Count = 0

; The two console lines: they name no page content
Global Const $WV2FR_LINE_UNSEEN = "A frame was canceled because the frame policy cannot see it: call the policy before the first navigation, or reload the page."
Global Const $WV2FR_LINE_THREE = "[WebView2] The frame navigation callback has three parameters and is called without the frame name; a fourth parameter receives the name"
; What the checks read back: the lines, and the order of the two events. The two counts
; stay equal as long as every navigation a frame handler reported under a callback
; policy found the mark of the wide event.
Global $__g_iWV2FR_Lines = 0               ; how many of the two lines were written
Global $__g_sWV2FR_LastLine = ""
Global $__g_iWV2FR_Asked = 0               ; navigations a frame handler decided under a callback policy, or that carried a mark
Global $__g_iWV2FR_WideFirst = 0           ; frame navigations that found the mark of the wide event

; The handler objects, the same for every instance
Global $__g_pWV2FR_CreatedHandler = 0
Global $__g_pWV2FR_FrameHandler = 0

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_Register
; Description ...: Internal: register the two events of the instance, once each
; Syntax ........: _WV2FR_Register($pWebView2, $pWideHandler, $pCreatedHandler, $pFrameHandler)
; Parameters ....: $pWideHandler    - handler object for FrameNavigationStarting of the instance
;                  $pCreatedHandler - handler object for FrameCreated, on the instance and on every frame
;                  $pFrameHandler   - handler object for NavigationStarting of a single frame
; Return values .: Success - True
;                  Failure - False and sets @error:
;                  |1 - @extended = 2: the runtime has no ICoreWebView2_4 - nothing is registered;
;                  |    @extended = 1: the runtime refused an event - what was taken stays registered
; Remarks .......: The capability is asked for first, so that an old runtime is left alone.
;                  A second call registers nothing again, and completes what a refused call left.
; ===============================================================================================================================
Func _WV2FR_Register($pWebView2, $pWideHandler, $pCreatedHandler, $pFrameHandler)
    Local $iRow = _WV2FR_Row($pWebView2)
    If $iRow >= 0 Then
        If $__g_aWV2FR_Table[$iRow][$WV2FR_COL_WIDE] And $__g_aWV2FR_Table[$iRow][$WV2FR_COL_CREATED] Then Return True
    EndIf

    Local $pView4 = _WV2FR_Query($pWebView2, $sIID_ICoreWebView2_4)
    If $pView4 = 0 Then Return SetError(1, 2, False)

    ; Before the first event can fire
    $__g_pWV2FR_CreatedHandler = $pCreatedHandler
    $__g_pWV2FR_FrameHandler = $pFrameHandler
    If $iRow < 0 Then $iRow = _WV2FR_RowOf($pWebView2)

    Local $bDone = True
    If Not $__g_aWV2FR_Table[$iRow][$WV2FR_COL_WIDE] Then
        If _WV2FR_AddWide($pWebView2, $pWideHandler) Then
            $__g_aWV2FR_Table[$iRow][$WV2FR_COL_WIDE] = True
        Else
            $bDone = False
        EndIf
    EndIf
    If $bDone And Not $__g_aWV2FR_Table[$iRow][$WV2FR_COL_CREATED] Then
        If _WV2FR_AddCreated($pView4, $pCreatedHandler) Then
            $__g_aWV2FR_Table[$iRow][$WV2FR_COL_CREATED] = True
        Else
            $bDone = False
        EndIf
    EndIf
    _WV2FR_Release($pView4)
    If Not $bDone Then Return SetError(1, 1, False)
    Return True
EndFunc   ; ==> _WV2FR_Register

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_GiveOwnEvent
; Description ...: Internal: register NavigationStarting on a frame, once it is created
; Return values .: Success - True
;                  Failure - False: the frame has no ICoreWebView2Frame2, or the runtime refused -
;                               the wide event decides the frame
; ===============================================================================================================================
Func _WV2FR_GiveOwnEvent($pFrame)
    Local $pFrame2 = _WV2FR_Query($pFrame, $sIID_ICoreWebView2Frame2)
    If $pFrame2 = 0 Then Return False
    Local $bTaken = _WV2FR_AddFrameNavigation($pFrame2, $__g_pWV2FR_FrameHandler)
    _WV2FR_Release($pFrame2)
    Return $bTaken
EndFunc   ; ==> _WV2FR_GiveOwnEvent

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_GiveChildEvent
; Description ...: Internal: register FrameCreated on a frame, for the frames nested in it
; Return values .: Success - True
;                  Failure - False: the frame has no ICoreWebView2Frame7, or the runtime refused -
;                               the nested frames are decided by the wide event
; ===============================================================================================================================
Func _WV2FR_GiveChildEvent($pFrame)
    Local $pFrame7 = _WV2FR_Query($pFrame, $sIID_ICoreWebView2Frame7)
    If $pFrame7 = 0 Then Return False
    Local $bTaken = _WV2FR_AddChildFrames($pFrame7, $__g_pWV2FR_CreatedHandler)
    _WV2FR_Release($pFrame7)
    Return $bTaken
EndFunc   ; ==> _WV2FR_GiveChildEvent

; --- the table of the instances ------------------------------------------------------------------------------------------
; A lookup and its write are one function without a call in between: an event that
; interrupts the script never sees a half done row.

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_Row
; Description ...: Internal: the row of the instance, -1 when it has none
; ===============================================================================================================================
Func _WV2FR_Row($pWebView2)
    For $i = 0 To $__g_iWV2FR_Count - 1
        If $__g_aWV2FR_Table[$i][$WV2FR_COL_WEBVIEW] = $pWebView2 Then Return $i
    Next
    Return -1
EndFunc   ; ==> _WV2FR_Row

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_RowOf
; Description ...: Internal: the row of the instance, made when it has none
; ===============================================================================================================================
Func _WV2FR_RowOf($pWebView2)
    Local $iRow = _WV2FR_Row($pWebView2)
    If $iRow >= 0 Then Return $iRow
    $iRow = $__g_iWV2FR_Count
    If $iRow >= UBound($__g_aWV2FR_Table) Then ReDim $__g_aWV2FR_Table[$iRow + 1][$WV2FR_COLUMNS]
    $__g_aWV2FR_Table[$iRow][$WV2FR_COL_WEBVIEW] = $pWebView2
    $__g_aWV2FR_Table[$iRow][$WV2FR_COL_WIDE] = False
    $__g_aWV2FR_Table[$iRow][$WV2FR_COL_CREATED] = False
    $__g_aWV2FR_Table[$iRow][$WV2FR_COL_OWN_EVENT] = False
    $__g_aWV2FR_Table[$iRow][$WV2FR_COL_MARK] = 0
    $__g_aWV2FR_Table[$iRow][$WV2FR_COL_SAID] = False
    $__g_aWV2FR_Table[$iRow][$WV2FR_COL_TOLD] = False
    $__g_iWV2FR_Count += 1
    Return $iRow
EndFunc   ; ==> _WV2FR_RowOf

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_Read
; Description ...: Internal: a copy of the row of the instance, an empty array when it has none
; ===============================================================================================================================
Func _WV2FR_Read($pWebView2)
    Local $aNone[0]
    Local $iRow = _WV2FR_Row($pWebView2)
    If $iRow < 0 Then Return $aNone
    Local $aRow[$WV2FR_COLUMNS]
    For $j = 0 To $WV2FR_COLUMNS - 1
        $aRow[$j] = $__g_aWV2FR_Table[$iRow][$j]
    Next
    Return $aRow
EndFunc   ; ==> _WV2FR_Read

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_Set
; Description ...: Internal: write one column of the row of the instance
; Return values .: True, or False when the instance has no row
; ===============================================================================================================================
Func _WV2FR_Set($pWebView2, $iColumn, $vValue)
    For $i = 0 To $__g_iWV2FR_Count - 1
        If $__g_aWV2FR_Table[$i][$WV2FR_COL_WEBVIEW] = $pWebView2 Then
            $__g_aWV2FR_Table[$i][$iColumn] = $vValue
            Return True
        EndIf
    Next
    Return False
EndFunc   ; ==> _WV2FR_Set

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_Forget
; Description ...: Internal: the instance is closed, its row goes (_WebView2_Close)
; ===============================================================================================================================
Func _WV2FR_Forget($pWebView2)
    Local $iRow = _WV2FR_Row($pWebView2)
    If $iRow < 0 Then Return
    For $i = $iRow To $__g_iWV2FR_Count - 2
        For $j = 0 To $WV2FR_COLUMNS - 1
            $__g_aWV2FR_Table[$i][$j] = $__g_aWV2FR_Table[$i + 1][$j]
        Next
    Next
    $__g_iWV2FR_Count -= 1
EndFunc   ; ==> _WV2FR_Forget

; --- the mark of the wide event ------------------------------------------------------------------------------------------

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_Remember
; Description ...: Internal: the wide event saw a navigation under a callback policy
; Syntax ........: _WV2FR_Remember($pWebView2, $iNavigationId)
; Remarks .......: Stands a number still, no frame handler reported the last navigation
;                  or the instance has no frame with an event of its own: the line comes
;                  now, once per instance. A frame handler that reports the new number
;                  deletes it again. An instance without a row is left alone.
; ===============================================================================================================================
Func _WV2FR_Remember($pWebView2, $iNavigationId)
    Local $aRow = _WV2FR_Read($pWebView2)
    If UBound($aRow) = 0 Then Return
    If $aRow[$WV2FR_COL_MARK] <> 0 Or Not $aRow[$WV2FR_COL_OWN_EVENT] Then
        _WV2FR_Tell($pWebView2, $WV2FR_COL_SAID, $WV2FR_LINE_UNSEEN)
    EndIf
    If $aRow[$WV2FR_COL_OWN_EVENT] And $iNavigationId <> 0 Then _WV2FR_Set($pWebView2, $WV2FR_COL_MARK, $iNavigationId)
EndFunc   ; ==> _WV2FR_Remember

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_TakeMark
; Description ...: Internal: a frame handler reports a navigation - the mark goes wherever it stands
; Syntax ........: _WV2FR_TakeMark($iNavigationId, ByRef $aOwners)
; Parameters ....: $aOwners - gets the instances the mark stood in; make it one element big
; Return values .: How many instances that were
; Remarks .......: The frame handler knows no instance, so it clears the number in all
;                  of them. That costs only when two instances with separate browser
;                  processes lead the same number: a line can stay away then.
; ===============================================================================================================================
Func _WV2FR_TakeMark($iNavigationId, ByRef $aOwners)
    Local $iOwners = 0
    ReDim $aOwners[$__g_iWV2FR_Count]
    If $iNavigationId = 0 Then Return 0
    For $i = 0 To $__g_iWV2FR_Count - 1
        If $__g_aWV2FR_Table[$i][$WV2FR_COL_MARK] = $iNavigationId Then
            $__g_aWV2FR_Table[$i][$WV2FR_COL_MARK] = 0
            $aOwners[$iOwners] = $__g_aWV2FR_Table[$i][$WV2FR_COL_WEBVIEW]
            $iOwners += 1
        EndIf
    Next
    Return $iOwners
EndFunc   ; ==> _WV2FR_TakeMark

; --- the console lines ------------------------------------------------------------------------------------------------------

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_Tell
; Description ...: Internal: write a line for the instance, once
; Syntax ........: _WV2FR_Tell($pWebView2, $iColumn, $sLine)
; Parameters ....: $iColumn - the column that remembers whether the line came
; Return values .: True when the line was written now; False when it came before or the instance has no row
; Remarks .......: The flag goes before the line: ConsoleWrite may let the script run on.
; ===============================================================================================================================
Func _WV2FR_Tell($pWebView2, $iColumn, $sLine)
    For $i = 0 To $__g_iWV2FR_Count - 1
        If $__g_aWV2FR_Table[$i][$WV2FR_COL_WEBVIEW] = $pWebView2 Then
            If $__g_aWV2FR_Table[$i][$iColumn] Then Return False
            $__g_aWV2FR_Table[$i][$iColumn] = True
            _WV2FR_Say($sLine)
            Return True
        EndIf
    Next
    Return False
EndFunc   ; ==> _WV2FR_Tell

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_Say
; Description ...: Internal: one line on the console, counted
; ===============================================================================================================================
Func _WV2FR_Say($sLine)
    $__g_iWV2FR_Lines += 1
    $__g_sWV2FR_LastLine = $sLine
    ConsoleWrite($sLine & @CRLF)
EndFunc   ; ==> _WV2FR_Say

; --- the interfaces ---------------------------------------------------------------------------------------------------------

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_Query
; Description ...: Internal: QueryInterface for one interface
; Return values .: Success - the pointer, with one reference more
;                  Failure - 0 and sets @error = 1
; ===============================================================================================================================
Func _WV2FR_Query($pObject, $sIID)
    ; QueryInterface is at index 0
    Local $tMethods = DllStructCreate("ptr[4]", DllStructGetData(DllStructCreate("ptr", $pObject), 1))
    Local $pQuery = DllStructGetData($tMethods, 1, 1)

    Local $tIID = _WV2COM_StringToGUID($sIID)
    Local $tOut = DllStructCreate("ptr")
    Local $aResult = DllCallAddress("long", $pQuery, "ptr", $pObject, "struct*", $tIID, "struct*", $tOut)
    If @error Or $aResult[0] <> $WV2_S_OK Then Return SetError(1, 0, 0)
    Return DllStructGetData($tOut, 1)
EndFunc   ; ==> _WV2FR_Query

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_Release
; Description ...: Internal: give one reference back
; ===============================================================================================================================
Func _WV2FR_Release($pObject)
    If $pObject = 0 Then Return
    ; Release is at index 2
    Local $tMethods = DllStructCreate("ptr[4]", DllStructGetData(DllStructCreate("ptr", $pObject), 1))
    DllCallAddress("ulong", DllStructGetData($tMethods, 1, 3), "ptr", $pObject)
EndFunc   ; ==> _WV2FR_Release

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_Taken
; Description ...: Internal: call an add_ method with a handler object
; Return values .: True when the runtime took the handler
; ===============================================================================================================================
Func _WV2FR_Taken($pAddEvent, $pObject, $pHandler)
    Local $tToken = DllStructCreate("int64")
    Local $aResult = DllCallAddress("long", $pAddEvent, "ptr", $pObject, "ptr", $pHandler, "struct*", $tToken)
    Return (Not @error) And $aResult[0] = $WV2_S_OK
EndFunc   ; ==> _WV2FR_Taken

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_AddWide
; Description ...: Internal: ICoreWebView2::add_FrameNavigationStarting
; ===============================================================================================================================
Func _WV2FR_AddWide($pWebView2, $pHandler)
    ; add_FrameNavigationStarting is at index 17
    Local $tMethods = DllStructCreate("ptr[61]", DllStructGetData(DllStructCreate("ptr", $pWebView2), 1))
    Local $pAddEvent = DllStructGetData($tMethods, 1, 18)
    Return _WV2FR_Taken($pAddEvent, $pWebView2, $pHandler)
EndFunc   ; ==> _WV2FR_AddWide

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_AddCreated
; Description ...: Internal: ICoreWebView2_4::add_FrameCreated
; ===============================================================================================================================
Func _WV2FR_AddCreated($pView4, $pHandler)
    ; add_FrameCreated is at index 73
    Local $tMethods = DllStructCreate("ptr[77]", DllStructGetData(DllStructCreate("ptr", $pView4), 1))
    Local $pAddEvent = DllStructGetData($tMethods, 1, 74)
    Return _WV2FR_Taken($pAddEvent, $pView4, $pHandler)
EndFunc   ; ==> _WV2FR_AddCreated

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_AddFrameNavigation
; Description ...: Internal: ICoreWebView2Frame2::add_NavigationStarting
; ===============================================================================================================================
Func _WV2FR_AddFrameNavigation($pFrame2, $pHandler)
    ; add_NavigationStarting is at index 11
    Local $tMethods = DllStructCreate("ptr[24]", DllStructGetData(DllStructCreate("ptr", $pFrame2), 1))
    Local $pAddEvent = DllStructGetData($tMethods, 1, 12)
    Return _WV2FR_Taken($pAddEvent, $pFrame2, $pHandler)
EndFunc   ; ==> _WV2FR_AddFrameNavigation

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_AddChildFrames
; Description ...: Internal: ICoreWebView2Frame7::add_FrameCreated
; ===============================================================================================================================
Func _WV2FR_AddChildFrames($pFrame7, $pHandler)
    ; add_FrameCreated is at index 30
    Local $tMethods = DllStructCreate("ptr[32]", DllStructGetData(DllStructCreate("ptr", $pFrame7), 1))
    Local $pAddEvent = DllStructGetData($tMethods, 1, 31)
    Return _WV2FR_Taken($pAddEvent, $pFrame7, $pHandler)
EndFunc   ; ==> _WV2FR_AddChildFrames

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_Name
; Description ...: Internal: the name of a frame, read from the frame at every navigation
; Return values .: The name, "" for a frame without one
; Remarks .......: The name is page content. It goes to the callback and nowhere else.
; ===============================================================================================================================
Func _WV2FR_Name($pFrame)
    ; get_Name is at index 3
    Local $tMethods = DllStructCreate("ptr[11]", DllStructGetData(DllStructCreate("ptr", $pFrame), 1))
    Local $pGetName = DllStructGetData($tMethods, 1, 4)
    Return _WV2NAV_StringArg($pGetName, $pFrame)
EndFunc   ; ==> _WV2FR_Name

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_NavigationId
; Description ...: Internal: the id a navigation event names - the same one in both events
; Return values .: The id, 0 when the runtime named none
; ===============================================================================================================================
Func _WV2FR_NavigationId($pArgs)
    ; get_NavigationId is at index 9
    Local $tMethods = DllStructCreate("ptr[10]", DllStructGetData(DllStructCreate("ptr", $pArgs), 1))
    Local $pGetNavigationId = DllStructGetData($tMethods, 1, 10)
    Local $tId = DllStructCreate("uint64")
    Local $aResult = DllCallAddress("long", $pGetNavigationId, "ptr", $pArgs, "struct*", $tId)
    If @error Or $aResult[0] <> $WV2_S_OK Then Return 0
    Return DllStructGetData($tId, 1)
EndFunc   ; ==> _WV2FR_NavigationId

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_PutCancel
; Description ...: Internal: ICoreWebView2NavigationStartingEventArgs::put_Cancel
; Remarks .......: The frame handler writes its decision, whatever it is: what it leaves
;                  unwritten stays as the wide event set it.
; ===============================================================================================================================
Func _WV2FR_PutCancel($pArgs, $bCancel)
    ; put_Cancel is at index 8
    Local $tMethods = DllStructCreate("ptr[10]", DllStructGetData(DllStructCreate("ptr", $pArgs), 1))
    Local $pPutCancel = DllStructGetData($tMethods, 1, 9)
    Local $aResult = DllCallAddress("long", $pPutCancel, "ptr", $pArgs, "bool", $bCancel)
    Return (Not @error) And $aResult[0] = $WV2_S_OK
EndFunc   ; ==> _WV2FR_PutCancel

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FR_CreatedFrame
; Description ...: Internal: ICoreWebView2FrameCreatedEventArgs::get_Frame
; Return values .: The frame, with one reference more - give it back with _WV2FR_Release
; ===============================================================================================================================
Func _WV2FR_CreatedFrame($pArgs)
    ; get_Frame is at index 3
    Local $tMethods = DllStructCreate("ptr[4]", DllStructGetData(DllStructCreate("ptr", $pArgs), 1))
    Local $pGetFrame = DllStructGetData($tMethods, 1, 4)
    Local $tFrame = DllStructCreate("ptr")
    Local $aResult = DllCallAddress("long", $pGetFrame, "ptr", $pArgs, "struct*", $tFrame)
    If @error Or $aResult[0] <> $WV2_S_OK Then Return 0
    Return DllStructGetData($tFrame, 1)
EndFunc   ; ==> _WV2FR_CreatedFrame

; ===============================================================================================================================
; End of WebView2_Frames.au3
; ===============================================================================================================================
