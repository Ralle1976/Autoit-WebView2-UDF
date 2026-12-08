#include "..\..\Include\WebView2_Capture.au3"
#include "SelfTestKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: CaptureSelfTest
; Description ...: Self-test of the stream release of a capture (Include/WebView2_Capture.au3) that needs no browser
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; _WebView2_CapturePreview reads the image out of a stream on a memory block and then
; gives the stream and the block back through __WV2_ReleaseCaptureStream. The stream
; carries one reference, so it must be released exactly once: a second Release hands the
; runtime freed memory, and the process crashed on x86 in about one capture out of five.
; The count is measured on a made-up stream whose Release counts its calls.
;
; Usage (exit code 0 when every check passes):
;     AutoIt3.exe /ErrorStdOut tests/au3/CaptureSelfTest.au3
;     python scripts/run_checks.py --autoit3 <AutoIt3.exe>
; ===============================================================================================================================

Global $g_iFakeReferences = 0
Global $g_iFakeReleases = 0
Global $g_hFakeQueryInterface = 0
Global $g_hFakeAddRef = 0
Global $g_hFakeRelease = 0
Global $g_tFakeVTable = 0
Global $g_tFakeStream = 0

_TestOneRelease()
_TestRealStream()
Exit _SelfTestDone("capture-selftest")

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestOneRelease
; Description ...: Giving the stream back releases it once and takes no reference
; ===============================================================================================================================
Func _TestOneRelease()
    Local $pStream = _FakeStream()
    __WV2_ReleaseCaptureStream($pStream)
    _SelfTestCheck($g_iFakeReleases = 1, "our stream reference is released once (" & $g_iFakeReleases & ")")
    _SelfTestCheck($g_iFakeReferences = 0, "the release takes no reference of its own (" & $g_iFakeReferences & ")")
EndFunc   ; ==> _TestOneRelease

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestRealStream
; Description ...: A real stream on a memory block is released and the block is freed
; ===============================================================================================================================
Func _TestRealStream()
    ; The capture hands out a block that already holds the image, so the test allocates one
    Local $aAlloc = DllCall("kernel32.dll", "handle", "GlobalAlloc", "uint", 0x0002, "ulong_ptr", 4096)
    Local $hGlobal = $aAlloc[0]
    Local $aSize = DllCall("kernel32.dll", "ulong_ptr", "GlobalSize", "handle", $hGlobal)
    _SelfTestCheck($aSize[0] = 4096, "the block is allocated before the capture (" & $aSize[0] & ")")
    Local $aStream = DllCall("ole32.dll", "long", "CreateStreamOnHGlobal", "handle", $hGlobal, "bool", False, "ptr*", 0)
    _SelfTestCheck($aStream[0] = $WV2_S_OK, "the stream is created on the block")

    __WV2_ReleaseCaptureStream($aStream[3], $hGlobal)
    $aSize = DllCall("kernel32.dll", "ulong_ptr", "GlobalSize", "handle", $hGlobal)
    _SelfTestCheck($aSize[0] = 0, "the block is freed after the release (" & $aSize[0] & ")")
EndFunc   ; ==> _TestRealStream

; #FUNCTION# ====================================================================================================================
; Name ..........: _FakeStream
; Description ...: A made-up IUnknown whose Release counts its calls
; ===============================================================================================================================
Func _FakeStream()
    $g_hFakeQueryInterface = DllCallbackRegister("__FakeStream_QueryInterface", "long", "ptr;ptr;ptr*")
    $g_hFakeAddRef = DllCallbackRegister("__FakeStream_AddRef", "ulong", "ptr")
    $g_hFakeRelease = DllCallbackRegister("__FakeStream_Release", "ulong", "ptr")
    $g_tFakeVTable = DllStructCreate("ptr[4]")
    DllStructSetData($g_tFakeVTable, 1, DllCallbackGetPtr($g_hFakeQueryInterface), 1)
    DllStructSetData($g_tFakeVTable, 1, DllCallbackGetPtr($g_hFakeAddRef), 2)
    DllStructSetData($g_tFakeVTable, 1, DllCallbackGetPtr($g_hFakeRelease), 3)
    $g_tFakeStream = DllStructCreate("ptr")
    DllStructSetData($g_tFakeStream, 1, DllStructGetPtr($g_tFakeVTable))
    Return DllStructGetPtr($g_tFakeStream)
EndFunc   ; ==> _FakeStream

Func __FakeStream_QueryInterface($pSelf, $pRIID, $ppvObject)
    ; Answers every interface with itself and holds that reference, as COM rules demand
    Local $tOut = DllStructCreate("ptr", $ppvObject)
    DllStructSetData($tOut, 1, $pSelf)
    __FakeStream_AddRef($pSelf)
    Return $WV2_S_OK
EndFunc   ; ==> __FakeStream_QueryInterface

Func __FakeStream_AddRef($pSelf)
    $g_iFakeReferences += 1
    Return $g_iFakeReferences
EndFunc   ; ==> __FakeStream_AddRef

Func __FakeStream_Release($pSelf)
    $g_iFakeReleases += 1
    Return 0
EndFunc   ; ==> __FakeStream_Release

; ===============================================================================================================================
; End of CaptureSelfTest.au3
; ===============================================================================================================================
