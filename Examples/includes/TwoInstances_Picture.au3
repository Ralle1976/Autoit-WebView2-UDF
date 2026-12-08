#include-once
#include <GDIPlus.au3>
#include "..\..\Include\WebView2_Native.au3"

; #INDEX# =======================================================================================================================
; Title .........: TwoInstances_Picture (support file of Example_TwoInstances.au3)
; Description ...: The picture of the two-instance example: both instances, joined side by side
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. _WebView2_CapturePreview pictures one instance. The proof of
; the example needs both on one picture, with the hairline of the window between them.
; ===============================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _TwoInstances_Picture
; Description ...: Captures both instances and joins the two pictures side by side
; Syntax ........: _TwoInstances_Picture($aLeft, $aRight, $sDirectory)
; Parameters ....: $aLeft, $aRight - The two WebView2 arrays
;                  $sDirectory - Where the pictures go; twoinstances.png is the joined one
; Return values .: Success - True
;                  Failure - False and sets @error:
;                            1 - A capture failed (@extended: 1 left, 2 right)
;                            2 - The joined picture was not written
;                            3 - A capture could not be loaded
;                            4 - The picture for the join was not created
; Remarks .......: twoinstances-left.png and twoinstances-right.png stay next to the joined picture.
; ===============================================================================================================================
Func _TwoInstances_Picture($aLeft, $aRight, $sDirectory)
    Local $sLeft = $sDirectory & "\twoinstances-left.png"
    Local $sRight = $sDirectory & "\twoinstances-right.png"
    _WebView2_CapturePreview($aLeft, $sLeft, $COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG)
    If @error Then Return SetError(1, 1, False)
    _WebView2_CapturePreview($aRight, $sRight, $COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG)
    If @error Then Return SetError(1, 2, False)
    Local $bJoined = _TwoInstances_Join($sLeft, $sRight, $sDirectory & "\twoinstances.png")
    Return SetError(@error, 0, $bJoined)
EndFunc   ; ==> _TwoInstances_Picture

; #FUNCTION# ====================================================================================================================
; Name ..........: _TwoInstances_Join
; Description ...: Puts two pictures side by side on one new picture
; Syntax ........: _TwoInstances_Join($sLeft, $sRight, $sOut)
; Remarks .......: The gap between the pictures has the colour of the hairline of the
;                  example window. The new picture is as tall as the taller one.
; ===============================================================================================================================
Func _TwoInstances_Join($sLeft, $sRight, $sOut)
    _GDIPlus_Startup()
    Local $hLeft = _GDIPlus_ImageLoadFromFile($sLeft)
    Local $hRight = _GDIPlus_ImageLoadFromFile($sRight)
    Local $bSaved = False, $iError = 3
    If $hLeft <> 0 And $hRight <> 0 Then
        ; As wide as the hairline of the window the two were captured from
        Local Const $iGap = 1
        Local $iWidth = _GDIPlus_ImageGetWidth($hLeft) + $iGap + _GDIPlus_ImageGetWidth($hRight)
        Local $iHeight = _GDIPlus_ImageGetHeight($hLeft)
        If _GDIPlus_ImageGetHeight($hRight) > $iHeight Then $iHeight = _GDIPlus_ImageGetHeight($hRight)
        ; 24 bits per pixel: nothing here is transparent, and a PNG without an alpha channel is shown the same by every viewer
        Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iWidth, $iHeight, $GDIP_PXF24RGB)
        $iError = 4
        If $hBitmap <> 0 Then
            Local $hGraphics = _GDIPlus_ImageGetGraphicsContext($hBitmap)
            _GDIPlus_GraphicsClear($hGraphics, 0xFF2F4258)
            _GDIPlus_GraphicsDrawImage($hGraphics, $hLeft, 0, 0)
            _GDIPlus_GraphicsDrawImage($hGraphics, $hRight, _GDIPlus_ImageGetWidth($hLeft) + $iGap, 0)
            _GDIPlus_GraphicsDispose($hGraphics)
            $bSaved = _GDIPlus_ImageSaveToFile($hBitmap, $sOut)
            ; The codes above say where the join stopped; a saved picture has none
            $iError = ($bSaved ? 0 : 2)
            _GDIPlus_ImageDispose($hBitmap)
        EndIf
    EndIf
    If $hLeft <> 0 Then _GDIPlus_ImageDispose($hLeft)
    If $hRight <> 0 Then _GDIPlus_ImageDispose($hRight)
    _GDIPlus_Shutdown()
    Return SetError($iError, 0, $bSaved)
EndFunc   ; ==> _TwoInstances_Join

; ===============================================================================================================================
; End of TwoInstances_Picture.au3
; ===============================================================================================================================
