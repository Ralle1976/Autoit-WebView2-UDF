#include-once
#include "WebView2_COM.au3"
#include "WebView2_Callbacks.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_Capture
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: Rendered content capture (PNG/JPEG) for native Microsoft Edge WebView2
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; This file captures the currently rendered web content through ICoreWebView2::CapturePreview.
; The image is written into an in-memory IStream whose backing HGLOBAL is read through
; GlobalSize/GlobalLock after the capture completed. Requires the WebView2 Runtime;
; no helper DLL is needed.
;
; ===============================================================================================================================

; #CURRENT# =====================================================================================================================
; _WebView2_CapturePreview
; ===============================================================================================================================

; ===============================================================================================================================
; Image format constants (declared in WebView2_COM.au3):
;   $COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG  = 0
;   $COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_JPEG = 1
; ===============================================================================================================================

; ===============================================================================================================================
; _WebView2_CapturePreview($vWebView2, $sFilePath [, $iFormat [, $iTimeout]])
;
; Captures the currently rendered web content into an image file.
;
; $vWebView2 : The WebView2 as returned by _WebView2_Create (array) or the raw
;              ICoreWebView2 pointer.
; $sFilePath : Target image file (.png / .jpg as chosen by $iFormat).
; $iFormat   : $COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG (default) or
;              $COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_JPEG.
; $iTimeout  : Maximum time in ms to wait for the capture to complete (default 10000).
;
; Returns: True on success, otherwise False with @error:
;   1 - Invalid input (@extended: 1 unknown format, 2 empty path, 3 no WebView2 pointer)
;   2 - Capture handler could not be created
;   3 - COM/OLE call failed (@extended: 2 stream creation, 3 HGLOBAL lookup)
;   4 - Capture did not complete within $iTimeout
;   5 - Capture completed with an error HRESULT (@extended = HRESULT)
;   6 - Captured image data is empty or corrupt
;   7 - Target file could not be written
;
; Remarks: Only one capture can run at a time (the handler is a shared singleton).
;          The capture renders what the WebView2 currently shows; it requires the
;          window to exist but works while the script keeps pumping messages.
; ===============================================================================================================================
Func _WebView2_CapturePreview($vWebView2, $sFilePath, $iFormat = $COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG, $iTimeout = 10000)
    ; Accept both the _WebView2_Create array and a raw ICoreWebView2 pointer
    $vWebView2 = __WV2_ArrayElement($vWebView2, 2)
    If Not IsPtr($vWebView2) Or $vWebView2 = 0 Then Return SetError(1, 3, False)
    If $iFormat <> $COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG _
        And $iFormat <> $COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_JPEG Then Return SetError(1, 1, False)
    If $sFilePath = "" Then Return SetError(1, 2, False)

    ; Read the CapturePreview slot from the ICoreWebView2 vtable
    Local $tVTable = DllStructCreate("ptr", $vWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)
    ; CapturePreview is at index 30
    Local $pCapture = DllStructGetData($tMethods, 1, 31)

    ; In-memory stream, backed by an HGLOBAL we read through GlobalLock later
    ; (fDeleteOnRelease = False: we free the block ourselves after the capture)
    Local $aResult = DllCall("ole32.dll", "long", "CreateStreamOnHGlobal", "handle", 0, "bool", False, "ptr*", 0)
    If @error Or $aResult[0] <> $WV2_S_OK Then Return SetError(3, 2, False)
    Local $pStream = $aResult[3]

    Local $aGlobal = DllCall("ole32.dll", "long", "GetHGlobalFromStream", "ptr", $pStream, "handle*", 0)
    If @error Or $aGlobal[0] <> $WV2_S_OK Then Return SetError(3, 3, False)
    Local $hGlobal = $aGlobal[2]

    Local $pHandler = _WV2CB_CreateCapturePreviewHandler()
    If $pHandler = 0 Then
        __WV2_ReleaseCaptureStream($pStream, $hGlobal)
        Return SetError(2, 0, False)
    EndIf

    $__g_bWV2_CaptureComplete = False
    $__g_iWV2_CaptureResult = 0
    DllCallAddress("long", $pCapture, "ptr", $vWebView2, "int", $iFormat, "ptr", $pStream, "ptr", $pHandler)

    If Not _WV2CB_WaitForCapture($iTimeout) Then
        ; The capture may still be in flight, so the backing block must stay
        ; alive; only our own stream reference is released (small leak, once)
        __WV2_ReleaseCaptureStream($pStream)
        Return SetError(4, 0, False)
    EndIf
    If $__g_iWV2_CaptureResult <> $WV2_S_OK Then
        __WV2_ReleaseCaptureStream($pStream, $hGlobal)
        Return SetError(5, $__g_iWV2_CaptureResult, False)
    EndIf

    ; Read the captured bytes straight out of the backing memory block
    Local $aSize = DllCall("kernel32.dll", "ulong_ptr", "GlobalSize", "handle", $hGlobal)
    If $aSize[0] = 0 Then
        __WV2_ReleaseCaptureStream($pStream, $hGlobal)
        Return SetError(6, 1, False)
    EndIf

    Local $aLock = DllCall("kernel32.dll", "ptr", "GlobalLock", "handle", $hGlobal)
    If $aLock[0] = 0 Then
        __WV2_ReleaseCaptureStream($pStream, $hGlobal)
        Return SetError(6, 2, False)
    EndIf

    Local $tMem = DllStructCreate("byte[" & $aSize[0] & "]", $aLock[0])
    Local $bData = DllStructGetData($tMem, 1)
    DllCall("kernel32.dll", "bool", "GlobalUnlock", "handle", $hGlobal)
    __WV2_ReleaseCaptureStream($pStream, $hGlobal)

    ; The image must start with the expected format signature
    If $iFormat = $COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG Then
        If BinaryMid($bData, 1, 4) <> Binary("0x89504E47") Then Return SetError(6, 3, False)
    Else
        If BinaryMid($bData, 1, 3) <> Binary("0xFFD8FF") Then Return SetError(6, 3, False)
    EndIf

    ; The memory block may be larger than the image: trim to the exact end of
    ; the image data using the format's end marker
    Local $sHex = Hex($bData)
    Local $iEnd = 0
    If $iFormat = $COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG Then
        ; PNG ends with the fixed IEND chunk trailer (chunk name + CRC)
        Local $iPos = StringInStr($sHex, "49454E44AE426082", 0, -1)
        If $iPos > 0 Then $iEnd = Int(($iPos - 1) / 2) + 8
    Else
        ; JPEG ends with the EOI marker FFD9 (0xFF bytes are escaped inside the
        ; entropy coded data, so the last FFD9 is the real end marker)
        Local $iPos = StringInStr($sHex, "FFD9", 0, -1)
        If $iPos > 0 Then $iEnd = Int(($iPos - 1) / 2) + 2
    EndIf
    If $iEnd = 0 Or $iEnd > $aSize[0] Then Return SetError(6, 4, False)
    If $iEnd < $aSize[0] Then $bData = BinaryMid($bData, 1, $iEnd)

    ; Write the image file
    Local $hFile = FileOpen($sFilePath, 2 + 16)
    If $hFile = -1 Then Return SetError(7, 0, False)
    FileWrite($hFile, $bData)
    Local $iWriteErr = @error
    FileClose($hFile)
    If $iWriteErr Then Return SetError(7, 1, False)
    Return True
EndFunc

; ===============================================================================================================================
; Internal: release our stream reference and optionally free the backing block
; ===============================================================================================================================
Func __WV2_ReleaseCaptureStream($pStream, $hGlobal = 0)
    ; One Release for the reference CreateStreamOnHGlobal handed out, straight through
    ; the vtable. An ObjCreateInterface wrapper takes that reference over without AddRef
    ; and releases it when its variable goes out of scope, so the extra Release through
    ; the wrapper destroyed the stream twice.
    ; Release is at index 2
    Local $tVTable = DllStructCreate("ptr", $pStream)
    Local $tMethods = DllStructCreate("ptr[4]", DllStructGetData($tVTable, 1))
    DllCallAddress("ulong", DllStructGetData($tMethods, 1, 3), "ptr", $pStream)
    If $hGlobal <> 0 Then DllCall("kernel32.dll", "handle", "GlobalFree", "handle", $hGlobal)
EndFunc
