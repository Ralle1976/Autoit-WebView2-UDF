#include "..\..\Include\WebView2_Native.au3"
#include "FakeInstanceKit.au3"
#include "SelfTestKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebMessageSelfTest
; Description ...: Self-test of the dispatch of a web message (Include/WebView2_WebMessage.au3) that needs no browser
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; The callback of a message gets the text and the source of the message: the address
; of the top-level document that raised the event. A callback with one parameter, from
; before the source existed, still runs.
;
; The messages come in through Invoke of the handler object the UDF registered on a
; fake instance (FakeInstanceKit.au3); its get_Source answers $g_sFakeSource. Which
; source the runtime really names is measured live by Examples/Example_WebMessage.au3
; /proof.
;
; Usage (exit code 0 when every check passes):
;     AutoIt3.exe /ErrorStdOut tests/au3/WebMessageSelfTest.au3
;     python scripts/run_checks.py --autoit3 <AutoIt3.exe>
; ===============================================================================================================================

; What the callbacks of the self-test saw
Global $g_iSeenWithSource = 0
Global $g_iSeenByReference = 0
Global $g_iSeenOptional = 0
Global $g_iSeenThree = 0
Global $g_sSeenMessage = ""
Global $g_sSeenSource = ""
Global $g_iSeenDepth = -1

; References to functions, registered as callbacks by the tests
Global $g_vSeesSourceRef = _SeesMessageAndSourceByReference

_FakeInstances()
_TestSourceIsTheSecondArgument()
_TestCallbackWithOneParameter()
_TestSourceUnknown()
_TestWithoutArguments()
_TestQueueAndDepth()
Exit _SelfTestDone("web-message-selftest")

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestSourceIsTheSecondArgument
; Description ...: A callback with two parameters gets the message and the source of the document that raised the event
; ===============================================================================================================================
Func _TestSourceIsTheSecondArgument()
    _SelfTestSame(_Outcome(_WebView2_SetMessageCallback($g_pFakeA, "_SeesMessageAndSource"), @error, @extended), "True|0/0", _
            "a callback with two parameters is accepted as the message callback")
    _SelfTestSame(_Outcome(_WebView2_SetMessageCallback($g_pFakeB, "_SeesMessageAndSource"), @error, @extended), "True|0/0", _
            "and the one of the second instance")

    _ResetSeenSource()
    $g_sFakePosted = "the message"
    $g_sFakeSource = "https://example.org/the-source.html"
    _MessagePostedA()
    _SelfTestCheck($g_iSeenWithSource = 1 And $g_sSeenMessage = "the message", _
            "the callback gets the message as its first argument")
    _SelfTestSame($g_sSeenSource, "https://example.org/the-source.html", _
            "and the address of the document that raised the event as its second argument")

    _ResetSeenSource()
    $g_sFakePosted = "from the second page"
    $g_sFakeSource = "https://example.org/second.html"
    _MessagePostedB()
    _SelfTestCheck($g_iSeenWithSource = 1 And $g_sSeenMessage = "from the second page" And $g_sSeenSource = "https://example.org/second.html", _
            "a message of the other instance names the source of that page")

    ; A JSON post has no plain text: the runtime answers the JSON form
    _ResetSeenSource()
    $g_iFakeTryString = -2147467259
    $g_sFakeJson = '{"type":"greeting"}'
    $g_sFakeSource = "https://example.org/json.html"
    _MessagePostedA()
    $g_iFakeTryString = 0
    _SelfTestCheck($g_iSeenWithSource = 1 And $g_sSeenMessage = '{"type":"greeting"}' And $g_sSeenSource = "https://example.org/json.html", _
            "a JSON post reaches the callback in its JSON form, with its source")

    ; A reference to a function is a callback too
    _SelfTestSame(_Outcome(_WebView2_SetMessageCallback($g_pFakeA, $g_vSeesSourceRef), @error, @extended), "True|0/0", _
            "a reference to a function with two parameters is accepted")
    _ResetSeenSource()
    _MessagePostedA()
    _SelfTestCheck($g_iSeenByReference = 1 And $g_iSeenWithSource = 0 And $g_sSeenSource = "https://example.org/json.html", _
            "and is called with the message and the source, in place of the callback it replaced")
EndFunc   ; ==> _TestSourceIsTheSecondArgument

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestCallbackWithOneParameter
; Description ...: A callback from before the source existed still runs, with the message alone
; ===============================================================================================================================
Func _TestCallbackWithOneParameter()
    _SelfTestSame(_Outcome(_WebView2_SetMessageCallback($g_pFakeA, "_SeenMessageA"), @error, @extended), "True|0/0", _
            "a callback with one parameter is accepted")
    _ResetSeenSource()
    _ResetSeen()
    $g_sFakePosted = "one parameter"
    _MessagePostedA()
    _SelfTestCheck($g_iMessageA = 1 And $g_sMessageSeen = "one parameter", "and still runs, with the message")

    _SelfTestSame(_Outcome(_WebView2_SetMessageCallback($g_pFakeA, $g_vMessageRef), @error, @extended), "True|0/0", _
            "a reference to a function with one parameter is accepted")
    _ResetSeenSource()
    _ResetSeen()
    _MessagePostedA()
    _SelfTestCheck($g_iMessageRef = 1 And $g_iMessageA = 0 And $g_sMessageSeen = "one parameter", "and runs with the message too")

    ; A second parameter that is optional takes what the handler gives
    _SelfTestSame(_Outcome(_WebView2_SetMessageCallback($g_pFakeA, "_SeesOptionalSource"), @error, @extended), "True|0/0", _
            "a callback whose second parameter is optional is accepted")
    _ResetSeenSource()
    $g_sFakeSource = "https://example.org/optional.html"
    _MessagePostedA()
    _SelfTestCheck($g_iSeenOptional = 1 And $g_sSeenSource = "https://example.org/optional.html", "and gets both arguments")
EndFunc   ; ==> _TestCallbackWithOneParameter

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestSourceUnknown
; Description ...: The runtime does not tell the source: the message still arrives, with an empty source
; ===============================================================================================================================
Func _TestSourceUnknown()
    _SelfTestSame(_Outcome(_WebView2_SetMessageCallback($g_pFakeA, "_SeesMessageAndSource"), @error, @extended), "True|0/0", _
            "the callback with two parameters is set again")
    _ResetSeenSource()
    $g_sFakePosted = "no source"
    $g_iFakeSource = -2147467259
    _MessagePostedA()
    $g_iFakeSource = 0
    _SelfTestCheck($g_iSeenWithSource = 1 And $g_sSeenMessage = "no source" And $g_sSeenSource = "", _
            "when get_Source fails the message arrives and the source is empty")
EndFunc   ; ==> _TestSourceUnknown

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestWithoutArguments
; Description ...: The event names no arguments, or a callback that fits neither form
; ===============================================================================================================================
Func _TestWithoutArguments()
    _DrainMessagesA()
    _ResetSeenSource()
    Local $iResult = __WV2CB_WebMessageReceived_Invoke(0, $g_pFakeA, 0)
    _SelfTestCheck($iResult = $WV2_S_OK, "the handler answers S_OK without event arguments")
    _SelfTestCheck($g_iSeenWithSource = 1 And $g_sSeenMessage = "" And $g_sSeenSource = "", _
            "and its callback gets an empty message and an empty source")
    _SelfTestSame(_Outcome(_WebView2_PollWebMessage($g_pFakeA), @error, @extended), "|0/0", _
            "the empty message is a message of the queue")

    ; Three parameters fit neither form: nothing runs, and the message is still queued
    _SelfTestSame(_Outcome(_WebView2_SetMessageCallback($g_pFakeA, "_SeesThree"), @error, @extended), "True|0/0", _
            "a callback with three parameters is accepted")
    _ResetSeenSource()
    $g_sFakePosted = "three"
    _MessagePostedA()
    _SelfTestCheck($g_iSeenThree = 0 And $g_iSeenWithSource = 0, "it is called with neither form")
    _SelfTestSame(_WebView2_PollWebMessage($g_pFakeA), "three", "and its message is still queued")
EndFunc   ; ==> _TestWithoutArguments

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestQueueAndDepth
; Description ...: A message that called the callback is queued for polling as before, and the callback runs inside the handler
; ===============================================================================================================================
Func _TestQueueAndDepth()
    _SelfTestSame(_Outcome(_WebView2_SetMessageCallback($g_pFakeA, "_SeesMessageAndSource"), @error, @extended), "True|0/0", _
            "the callback with two parameters is set")
    _DrainMessagesA()
    _ResetSeenSource()
    $g_sFakePosted = "queued as well"
    _MessagePostedA()
    _SelfTestCheck($g_iSeenWithSource = 1 And $g_iSeenDepth = 1, _
            "the callback runs inside the handler: the counter of the UDF stands at 1 there")
    _SelfTestCheck($__g_iWV2RE_Depth = 0, "and at 0 again after the handler")
    _SelfTestSame(_WebView2_PollWebMessage($g_pFakeA), "queued as well", "the message is queued for _WebView2_PollWebMessage as before")
    _SelfTestSame(_Outcome(_WebView2_PollWebMessage($g_pFakeA), @error, @extended), "|1/0", "once")
EndFunc   ; ==> _TestQueueAndDepth

; #FUNCTION# ====================================================================================================================
; Name ..........: _ResetSeenSource
; Description ...: Nothing was seen since the last event
; ===============================================================================================================================
Func _ResetSeenSource()
    $g_iSeenWithSource = 0
    $g_iSeenByReference = 0
    $g_iSeenOptional = 0
    $g_iSeenThree = 0
    $g_sSeenMessage = ""
    $g_sSeenSource = ""
    $g_iSeenDepth = -1
EndFunc   ; ==> _ResetSeenSource

; #FUNCTION# ====================================================================================================================
; Name ..........: _DrainMessagesA
; Description ...: Take every message out of the queue of the first instance, an empty one too, so that the next poll answers the next post
; ===============================================================================================================================
Func _DrainMessagesA()
    While $__g_aWV2EV_Table[_WV2EV_Row($g_pFakeA)][$WV2EV_COL_MESSAGE_COUNT] > 0
        _WebView2_PollWebMessage($g_pFakeA)
    WEnd
EndFunc   ; ==> _DrainMessagesA

; --- callbacks of the self-test (the handler of the UDF calls them) ----------------------------------------------------------

Func _SeesMessageAndSource($sMessage, $sSource)
    $g_iSeenWithSource += 1
    _KeepMessageAndSource($sMessage, $sSource)
EndFunc   ; ==> _SeesMessageAndSource

Func _SeesMessageAndSourceByReference($sMessage, $sSource)
    $g_iSeenByReference += 1
    _KeepMessageAndSource($sMessage, $sSource)
EndFunc   ; ==> _SeesMessageAndSourceByReference

Func _SeesOptionalSource($sMessage, $sSource = "not given")
    $g_iSeenOptional += 1
    _KeepMessageAndSource($sMessage, $sSource)
EndFunc   ; ==> _SeesOptionalSource

Func _SeesThree($sMessage, $sSource, $nobody)
    $g_iSeenThree += 1
EndFunc   ; ==> _SeesThree

Func _KeepMessageAndSource($sMessage, $sSource)
    $g_sSeenMessage = $sMessage
    $g_sSeenSource = $sSource
    $g_iSeenDepth = $__g_iWV2RE_Depth
EndFunc   ; ==> _KeepMessageAndSource

; ===============================================================================================================================
; End of WebMessageSelfTest.au3
; ===============================================================================================================================
