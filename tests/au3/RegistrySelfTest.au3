#include "..\..\Include\WebView2_Events.au3"
#include "SelfTestKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: RegistrySelfTest
; Description ...: Self-test of the event table (Include/WebView2_Events.au3) that needs no browser
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; The table remembers which shared event handler is registered on which WebView2
; instance. Every _WebView2_WaitForNavigation and _WebView2_PollWebMessage call
; asks it, so it is measured here on its own, with made-up pointers.
;
; Usage (exit code 0 when every check passes):
;     AutoIt3.exe /ErrorStdOut tests/au3/RegistrySelfTest.au3
;     python scripts/run_checks.py --autoit3 <AutoIt3.exe>
; ===============================================================================================================================

_TestEmpty()
_TestOneInstance()
_TestTwoInstances()
_TestForget()
_TestReuse()
Exit _SelfTestDone("registry-selftest")

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestEmpty
; Description ...: Nothing is registered, and asking or forgetting keeps it that way
; ===============================================================================================================================
Func _TestEmpty()
    _SelfTestCheck($__g_iWV2EV_Count = 0, "the table starts empty")
    Local $pUnknown = Ptr(0xF000)
    _SelfTestCheck(Not _WV2EV_Has($pUnknown, $WV2_EVENT_NAVIGATION), _
            "an unknown instance has no navigation event")
    _SelfTestCheck(_WV2EV_Row($pUnknown) = -1, "an unknown instance has no row")
    _WV2EV_Forget($pUnknown)
    _SelfTestCheck($__g_iWV2EV_Count = 0, "forgetting an unknown instance changes nothing")
EndFunc   ; ==> _TestEmpty

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestOneInstance
; Description ...: One instance takes its events, and only those
; ===============================================================================================================================
Func _TestOneInstance()
    Local $pA = Ptr(0x1000)
    _WV2EV_Add($pA, $WV2_EVENT_NAVIGATION)
    _SelfTestCheck(_WV2EV_Has($pA, $WV2_EVENT_NAVIGATION), "the added event is registered on the instance")
    _SelfTestCheck(Not _WV2EV_Has($pA, $WV2_EVENT_MESSAGE), "the other event is not registered on the instance")
    _SelfTestCheck(Not _WV2EV_Has(Ptr(0x2000), $WV2_EVENT_NAVIGATION), _
            "the event is not registered on another instance")

    _WV2EV_Add($pA, $WV2_EVENT_NAVIGATION)
    _SelfTestCheck($__g_iWV2EV_Count = 1, "adding the same event again keeps one row (" & $__g_iWV2EV_Count & ")")
    _SelfTestCheck(_WV2EV_Row($pA) = 0, "the instance keeps its row")

    _WV2EV_Add($pA, $WV2_EVENT_MESSAGE)
    _SelfTestCheck($__g_iWV2EV_Count = 1, "a second event of the instance needs no second row")
    _SelfTestCheck(_WV2EV_Has($pA, $WV2_EVENT_NAVIGATION) And _WV2EV_Has($pA, $WV2_EVENT_MESSAGE), _
            "the instance carries both events")
    _SelfTestCheck(Not _WV2EV_Has($pA, $WV2_EVENT_DIALOG), "an event that was never added is not there")
EndFunc   ; ==> _TestOneInstance

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestTwoInstances
; Description ...: Every instance has its own row, and the table grows
; ===============================================================================================================================
Func _TestTwoInstances()
    Local $pA = Ptr(0x1000), $pB = Ptr(0x2000)
    _WV2EV_Add($pB, $WV2_EVENT_MESSAGE)
    _SelfTestCheck($__g_iWV2EV_Count = 2, "a second instance gets its own row (" & $__g_iWV2EV_Count & ")")
    _SelfTestCheck(_WV2EV_Has($pB, $WV2_EVENT_MESSAGE), "the second instance carries its event")
    _SelfTestCheck(Not _WV2EV_Has($pB, $WV2_EVENT_NAVIGATION), "the event of the first instance stays with it")
    _SelfTestCheck(_WV2EV_Has($pA, $WV2_EVENT_NAVIGATION), "the first instance is unchanged")

    ; More rows than the first array holds
    For $i = 3 To 6
        _WV2EV_Add(Ptr(0x1000 * $i), $WV2_EVENT_DIALOG)
    Next
    _SelfTestCheck($__g_iWV2EV_Count = 6, "the table grows with its instances (" & $__g_iWV2EV_Count & ")")
    _SelfTestCheck(_WV2EV_Has(Ptr(0x6000), $WV2_EVENT_DIALOG), "the last row is found")
    _SelfTestCheck(_WV2EV_Row($pB) = 1 And _WV2EV_Row(Ptr(0x3000)) = 2, "the rows keep their order")
EndFunc   ; ==> _TestTwoInstances

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestForget
; Description ...: Forgetting drops every event of one instance and leaves the others
; ===============================================================================================================================
Func _TestForget()
    Local $pA = Ptr(0x1000), $pB = Ptr(0x2000)
    _WV2EV_Forget($pA)
    _SelfTestCheck($__g_iWV2EV_Count = 5, "forgetting removes the row of the instance (" & $__g_iWV2EV_Count & ")")
    _SelfTestCheck(Not _WV2EV_Has($pA, $WV2_EVENT_NAVIGATION), "the navigation event of the instance is gone")
    _SelfTestCheck(Not _WV2EV_Has($pA, $WV2_EVENT_MESSAGE), "the message event of the instance is gone too")
    _SelfTestCheck(_WV2EV_Has($pB, $WV2_EVENT_MESSAGE), "the other instance keeps its event")
    _SelfTestCheck(_WV2EV_Row($pB) = 0 And _WV2EV_Row(Ptr(0x3000)) = 1, "the rows behind the removed one move up")

    _WV2EV_Forget(Ptr(0x6000))
    _SelfTestCheck($__g_iWV2EV_Count = 4 And _WV2EV_Row(Ptr(0x6000)) = -1, "the last row can be forgotten")
EndFunc   ; ==> _TestForget

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestReuse
; Description ...: A pointer the runtime hands out again starts without the old events
; ===============================================================================================================================
Func _TestReuse()
    Local $pA = Ptr(0x1000)
    _WV2EV_Add($pA, $WV2_EVENT_MESSAGE)
    _SelfTestCheck(Not _WV2EV_Has($pA, $WV2_EVENT_NAVIGATION), _
            "a pointer that comes back starts without the old events")
    _SelfTestCheck(_WV2EV_Has($pA, $WV2_EVENT_MESSAGE) And $__g_iWV2EV_Count = 5, _
            "and takes new events like any instance")
    _SelfTestCheck(UBound($__g_aWV2EV_Table, 2) = $WV2EV_COLUMNS, "every row has the columns of an instance")
    _SelfTestCheck($__g_iWV2EV_Count <= UBound($__g_aWV2EV_Table), "only rows the table holds are counted")
EndFunc   ; ==> _TestReuse

; ===============================================================================================================================
; End of RegistrySelfTest.au3
; ===============================================================================================================================
