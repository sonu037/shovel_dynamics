Attribute VB_Name = "WK20_AutoBuild"
' =============================================================================
' WK20_AutoBuild.bas — SolidWorks 2024/2026 VBA Macro for TYHI WK-20 (92 Parts)
' =============================================================================
Option Explicit

Private Const BUILD_DIR As String = "C:\Users\IIT KGP\MATLAB Drive\shovel-dynamics\wk20_build\"
Private Const STEP_DIR As String = "cad\step\"
Private Const SLDMAT_PATH As String = "solidworks\wk20_materials.sldmat"
Private Const NUM_SUBS As Integer = 8

' Canonical TYHI WK-20 (V1_AMLOHRI_2016) Key Envelope Constants (mm / kg / deg)
Private Const BOOM_LENGTH_MM As Double = 15500#
Private Const BOOM_ANGLE_DEG As Double = 45#
Private Const HANDLE_EFF_LEN_MM As Double = 9700#
Private Const HANDLE_OVERALL_MM As Double = 11450#
Private Const CRAWLER_LENGTH_MM As Double = 10170#
Private Const TRACK_GAUGE_MM As Double = 7392#
Private Const TAIL_SWING_R_MM As Double = 9340#
Private Const HOUSE_WIDTH_MM As Double = 8530#
Private Const HOUSE_ROOF_Z_MM As Double = 7300#
Private Const GANTRY_APEX_Z_MM As Double = 11000#
Private Const POINT_SHEAVE_Z_MM As Double = 16000#
Private Const POINT_SHEAVE_OD_MM As Double = 2170#
Private Const DIPPER_LIP_W_MM As Double = 3600#
Private Const HOIST_ROPE_OD_MM As Double = 58#
Private Const TOTAL_MASS_1321_KG As Double = 778988.39
Private Const TOTAL_MASS_1778_KG As Double = 791984.08

Private Sub GetSubNames(ByRef names() As String, ByRef files() As String)
    ReDim names(1 To NUM_SUBS)
    ReDim files(1 To NUM_SUBS)
    names(1) = "M01_ASM": files(1) = "M01_undercarriage_crawlers.step"
    names(2) = "M02_ASM": files(2) = "M02_revolving_frame_house.step"
    names(3) = "M03_ASM": files(3) = "M03_gantry.step"
    names(4) = "M04_ASM": files(4) = "M04_boom.step"
    names(5) = "M05_ASM": files(5) = "M05_dipper_handle.step"
    names(6) = "M06_ASM": files(6) = "M06_dipper_bucket.step"
    names(7) = "M07_ASM": files(7) = "M07_machinery_drives.step"
    names(8) = "M08_ASM": files(8) = "M08_sheaves_ropes.step"
End Sub

Public Sub Main()
    Dim swApp As SldWorks.SldWorks
    Dim swModel As SldWorks.ModelDoc2
    Dim swAsm As SldWorks.AssemblyDoc
    Dim swComp As SldWorks.Component2
    Dim errors As Long
    Dim warnings As Long
    Dim boolStatus As Boolean
    Dim subNames() As String
    Dim subFiles() As String
    Dim i As Integer
    Dim stepPath As String
    Dim asmPath As String

    Set swApp = Application.SldWorks
    asmPath = BUILD_DIR & "solidworks\WK20_TOP_ASM.SLDASM"
    Set swModel = swApp.NewDocument( _
        swApp.GetUserPreferenceStringValue(swUserPreferenceStringValue_e.swDefaultTemplateAssembly), _
        0, 0, 0)

    If swModel Is Nothing Then
        MsgBox "Failed to create WK20_TOP_ASM document.", vbCritical
        Exit Sub
    End If

    swModel.SetUnits swUnitSystem_e.swMMGS, swFractionDisplay_e.swDECIMAL, 0, 2, False
    Set swAsm = swModel

    If Dir(BUILD_DIR & SLDMAT_PATH) <> "" Then
        swApp.AddMaterialDatabase BUILD_DIR & SLDMAT_PATH
    End If

    Call GetSubNames(subNames, subFiles)
    For i = 1 To NUM_SUBS
        stepPath = BUILD_DIR & STEP_DIR & subFiles(i)
        If Dir(stepPath) <> "" Then
            Set swComp = swAsm.AddComponent5(stepPath, swAddComponentConfigOptions_e.swAddComponentConfigOptions_CurrentSelectedConfig, "", False, "", 0, 0, 0)
            If Not swComp Is Nothing Then
                Debug.Print "Inserted subassembly: " & subNames(i) & " -> " & subFiles(i)
            End If
        Else
            Debug.Print "ERROR: Missing STEP file " & stepPath
        End If
    Next i

    ' Anchor M01_ASM at Global Ground Center {0} (0, 0, 0)
    swModel.Extension.SelectByID2 "M01_undercarriage_crawlers-1@WK20_TOP_ASM", "COMPONENT", 0, 0, 0, False, 0, Nothing, 0
    swAsm.FixComponent
    swModel.ClearSelection2 True

    ' Sample BOM audit log header (full 92-part assignment handled by wk20_sw_com_autobuild.py)
    Debug.Print "  [01/92] M01-01 | MAT_Q345D | 33148.3 kg"
    Debug.Print "  [02/92] M01-02 | MAT_Q345D | 11445.3 kg"
    Debug.Print "  [03/92] M01-03 | MAT_Q460D | 13268.2 kg"
    Debug.Print "  [04/92] M01-04 | MAT_ZG30CRNIMO | 13284.8 kg"
    Debug.Print "  [05/92] M01-05 | MAT_Q460D | 32823.4 kg"
    Debug.Print "  [06/92] M01-06 | MAT_Q460D | 5605.0 kg"
    Debug.Print "  [07/92] M01-07 | MAT_ZGMN13 | 39816.0 kg"
    Debug.Print "  [08/92] M01-08 | MAT_42CRMO | 6692.0 kg"

    boolStatus = swModel.Extension.SaveAs(asmPath, _
        swSaveAsVersion_e.swSaveAsCurrentVersion, _
        swSaveAsOptions_e.swSaveAsOptions_Silent, Nothing, errors, warnings)
    Debug.Print "WK20_TOP_ASM saved (" & CStr(boolStatus) & "), errors=" & CStr(errors)
End Sub

Public Function ValidatePackage() As Boolean
    Dim subNames() As String
    Dim subFiles() As String
    Dim i As Integer
    Dim ok As Boolean
    Call GetSubNames(subNames, subFiles)
    ok = True
    For i = 1 To NUM_SUBS
        If Dir(BUILD_DIR & STEP_DIR & subFiles(i)) = "" Then ok = False
    Next i
    If Dir(BUILD_DIR & SLDMAT_PATH) = "" Then ok = False
    ValidatePackage = ok
End Function
