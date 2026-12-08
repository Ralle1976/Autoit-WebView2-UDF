#include-once

; #INDEX# =======================================================================================================================
; Title .........: FakeComKit
; Description ...: COM objects made of AutoIt callbacks, for self-tests of the event handlers that need no browser
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; The UDF knows a COM object as a pointer to a vtable, and a vtable as a table of
; function pointers. A fake is built the same way, with AutoIt callbacks for the
; functions, so a self-test can raise an event through the handler object the UDF
; registered and answer the questions the handler asks its arguments.
;
; AutoIt dies on a call to an address that is no code: a slot nothing calls stays 0
; and must stay 0.
; ===============================================================================================================================

Global $__g_iFakeComKept = 0
Global $__g_aFakeComKept[64]

; #FUNCTION# ====================================================================================================================
; Name ..........: _FakeComObject
; Description ...: An object whose vtable holds one callback per slot
; Syntax ........: _FakeComObject($aCallbacks)
; Parameters ....: $aCallbacks - Handles of DllCallbackRegister, one per slot from 0; 0 for a slot nothing calls
; Return values .: Pointer to the object, valid until the process ends
; Remarks .......: The table must have every slot the UDF reads, or the UDF reads past it.
; ===============================================================================================================================
Func _FakeComObject($aCallbacks)
    Local $iSlots = UBound($aCallbacks)
    Local $tVTable = DllStructCreate("ptr[" & $iSlots & "]")
    For $i = 0 To $iSlots - 1
        If $aCallbacks[$i] Then DllStructSetData($tVTable, 1, DllCallbackGetPtr($aCallbacks[$i]), $i + 1)
    Next

    Local $tObject = DllStructCreate("ptr")
    DllStructSetData($tObject, 1, DllStructGetPtr($tVTable))

    ; Both live as long as the process: the UDF keeps calling into them
    $__g_aFakeComKept[$__g_iFakeComKept] = $tVTable
    $__g_aFakeComKept[$__g_iFakeComKept + 1] = $tObject
    $__g_iFakeComKept += 2
    Return DllStructGetPtr($tObject)
EndFunc   ; ==> _FakeComObject

; #FUNCTION# ====================================================================================================================
; Name ..........: _FakeComRaise
; Description ...: Call Invoke on a handler the way the runtime does: through slot 3 of its vtable
; Syntax ........: _FakeComRaise($pHandler, $pSender, $pArgs)
; Return values .: What the handler returned
; ===============================================================================================================================
Func _FakeComRaise($pHandler, $pSender, $pArgs)
    Local $pVTable = DllStructGetData(DllStructCreate("ptr", $pHandler), 1)
    Local $tMethods = DllStructCreate("ptr[4]", $pVTable)
    Local $aResult = DllCallAddress("long", DllStructGetData($tMethods, 1, 4), "ptr", $pHandler, "ptr", $pSender, "ptr", $pArgs)
    Return $aResult[0]
EndFunc   ; ==> _FakeComRaise

; #FUNCTION# ====================================================================================================================
; Name ..........: _FakeComWideString
; Description ...: A UTF-16 text in memory the UDF may free with CoTaskMemFree, as the runtime hands strings out
; Syntax ........: _FakeComWideString($sText)
; Return values .: Pointer to the text
; ===============================================================================================================================
Func _FakeComWideString($sText)
    Local $iLength = StringLen($sText)
    Local $aMem = DllCall("ole32.dll", "ptr", "CoTaskMemAlloc", "uint", ($iLength + 1) * 2)

    ; Written code unit by code unit: the memory is new and nothing in it is zero yet
    Local $tText = DllStructCreate("ushort[" & ($iLength + 1) & "]", $aMem[0])
    For $i = 1 To $iLength
        DllStructSetData($tText, 1, AscW(StringMid($sText, $i, 1)), $i)
    Next
    DllStructSetData($tText, 1, 0, $iLength + 1)
    Return $aMem[0]
EndFunc   ; ==> _FakeComWideString

; ===============================================================================================================================
; End of FakeComKit.au3
; ===============================================================================================================================
