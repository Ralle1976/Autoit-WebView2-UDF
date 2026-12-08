#include "..\..\Include\WebView2_Native.au3"
#include "FakeInstanceKit.au3"
#include "SelfTestKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: MessageQueueSelfTest
; Description ...: Self-test of the message queue per WebView2 instance (Include/WebView2_Events.au3) that needs no browser
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; The messages come in through Invoke of the handler object the UDF registered on a
; fake instance (FakeInstanceKit.au3). That the runtime posts on the thread of the
; script, so that _WebView2_PollWebMessage() sees the messages without a fake, is
; covered live by Examples/Example_WebMessage.au3.
;
; Usage (exit code 0 when every check passes):
;     AutoIt3.exe /ErrorStdOut tests/au3/MessageQueueSelfTest.au3
;     python scripts/run_checks.py --autoit3 <AutoIt3.exe>
; ===============================================================================================================================

_FakeInstances()
_TestQueuePerInstance()
_TestQueueBounded()
_TestQueueOfClosedInstance()
Exit _SelfTestDone("message-queue-selftest")

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestQueuePerInstance
; Description ...: Every instance has its own queue, oldest message first, and polling drains only that one
; ===============================================================================================================================
Func _TestQueuePerInstance()
    _WebView2_SetMessageCallback($g_pFakeA, False)
    _WebView2_SetMessageCallback($g_pFakeB, False)

    $g_sFakePosted = "first#1"
    _MessagePostedA()
    $g_sFakePosted = "second#1"
    _MessagePostedB()
    $g_sFakePosted = "first#2"
    _MessagePostedA()

    _SelfTestCheck($g_iMessageA = 0 And $g_iMessageB = 0, "a message calls no callback when none is set")
    _SelfTestSame(_WebView2_PollWebMessage($g_pFakeA), "first#1", "the oldest message of the instance comes first")
    _SelfTestSame(_WebView2_PollWebMessage($g_pFakeA), "first#2", "then the next one of the same instance")
    _SelfTestSame(_Outcome(_WebView2_PollWebMessage($g_pFakeA), @error, @extended), "|1/0", "an empty queue answers error 1")
    _SelfTestSame(_WebView2_PollWebMessage($g_pFakeB), "second#1", "the queue of the other instance kept its own message")

    ; The array of _WebView2_Create names the instance too
    Local $aA[3] = [0, 0, $g_pFakeA]
    $g_sFakePosted = "by array"
    _MessagePostedA()
    _SelfTestSame(_WebView2_PollWebMessage($aA), "by array", "polling takes the _WebView2_Create array")

    ; A JSON post has no plain text: the runtime answers the JSON form
    $g_iFakeTryString = -2147467259
    $g_sFakeJson = '{"count":2}'
    _MessagePostedA()
    $g_iFakeTryString = 0
    _SelfTestSame(_WebView2_PollWebMessage($g_pFakeA), '{"count":2}', "a JSON post is polled in its JSON form")

    _SelfTestSame(_Outcome(_WebView2_PollWebMessage(0), @error, @extended), "|1/0", "no WebView2 gives error 1")
EndFunc   ; ==> _TestQueuePerInstance

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestQueueBounded
; Description ...: A page that posts faster than it is polled loses its oldest messages, not the memory of the process
; ===============================================================================================================================
Func _TestQueueBounded()
    For $i = 1 To $WV2EV_MESSAGE_SLOTS + 2
        $g_sFakePosted = "burst#" & $i
        _MessagePostedA()
    Next
    _SelfTestSame(_WebView2_PollWebMessage($g_pFakeA), "burst#3", "a queue that is full has dropped its oldest messages")
    _SelfTestSame($__g_aWV2EV_Table[_WV2EV_Row($g_pFakeA)][$WV2EV_COL_MESSAGE_COUNT], $WV2EV_MESSAGE_SLOTS - 1, _
            "and holds the newest messages only")
EndFunc   ; ==> _TestQueueBounded

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestQueueOfClosedInstance
; Description ...: A message that arrives after the instance closed finds no queue and is dropped
; ===============================================================================================================================
Func _TestQueueOfClosedInstance()
    $g_sFakePosted = "too late"
    _WV2EV_Forget($g_pFakeA)
    _MessagePostedA()
    _SelfTestSame(_Outcome(_WebView2_PollWebMessage($g_pFakeA), @error, @extended), "|1/0", _
            "the message of a closed instance is dropped")
EndFunc   ; ==> _TestQueueOfClosedInstance

; ===============================================================================================================================
; End of MessageQueueSelfTest.au3
; ===============================================================================================================================
