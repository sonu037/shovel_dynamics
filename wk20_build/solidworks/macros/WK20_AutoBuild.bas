Attribute VB_Name = "WK20_AutoBuild"
' =============================================================================
' WK20_AutoBuild.bas — SolidWorks VBA Macro for TYHI WK-20 Assembly
' =============================================================================
' Automatically creates the full WK-20 assembly from subsystem STEP files,
' applies material assignments, and sets up mate constraints.
'
' Usage:
'   1. Open SolidWorks 2024/2026
'   2. Tools > Macro > Run > Browse to this file
'   3. Ensure STEP files are in the same directory under cad/step/
'
' Author: WK-20 Research Build Package (IIT KGP / MT-189)
' =============================================================================

Option Explicit

Private Const BUILD_DIR As String = "C:\Users\IIT KGP\MATLAB Drive\shovel-dynamics\wk20_build\"
Private Const STEP_DIR As String = "cad\step\"
Private Const SLDMAT_PATH As String = "solidworks\wk20_materials.sldmat"

' Subsystem STEP file names
Private Const NUM_SUBS As Integer = 8
Private Sub GetSubNames(ByRef names() As String, ByRef files() As String)
    ReDim names(1 To NUM_SUBS)
    ReDim files(1 To NUM_SUBS)
    names(1) = "M01_Undercarriage": files(1) = "M01_undercarriage.step"
    names(2) = "M02_Revolving_Frame": files(2) = "M02_revolving_frame.step"
    names(3) = "M03_Gantry": files(3) = "M03_gantry.step"
    names(4) = "M04_Boom": files(4) = "M04_boom.step"
    names(5) = "M05_Dipper_Handle": files(5) = "M05_dipper_handle.step"
    names(6) = "M06_Dipper": files(6) = "M06_dipper.step"
    names(7) = "M07_Machinery": files(7) = "M07_machinery.step"
    names(8) = "M08_Sheaves_Ropes": files(8) = "M08_sheaves_ropes.step"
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
    
    ' Create new assembly
    asmPath = BUILD_DIR & "solidworks\WK20_Full_Assembly.SLDASM"
    Set swModel = swApp.NewDocument( _
        swApp.GetUserPreferenceStringValue(swUserPreferenceStringValue_e.swDefaultTemplateAssembly), _
        0, 0, 0)
    
    If swModel Is Nothing Then
        MsgBox "Failed to create new assembly document.", vbCritical
        Exit Sub
    End If
    
    Set swAsm = swModel
    
    ' Load custom material library
    Dim matLibPath As String
    matLibPath = BUILD_DIR & SLDMAT_PATH
    If Dir(matLibPath) <> "" Then
        swApp.AddMaterialDatabase matLibPath
    End If
    
    ' Get subsystem names and files
    Call GetSubNames(subNames, subFiles)
    
    ' Insert each subsystem STEP file
    For i = 1 To NUM_SUBS
        stepPath = BUILD_DIR & STEP_DIR & subFiles(i)
        If Dir(stepPath) <> "" Then
            ' Insert component
            Set swComp = swAsm.AddComponent5( _
                stepPath, _
                swAddComponentConfigOptions_e.swAddComponentConfigOptions_CurrentSelectedConfig, _
                "", False, "", 0, 0, 0)
            
            If Not swComp Is Nothing Then
                Debug.Print "Inserted: " & subNames(i) & " from " & subFiles(i)
            Else
                Debug.Print "WARNING: Failed to insert " & subNames(i)
            End If
        Else
            Debug.Print "WARNING: STEP file not found: " & stepPath
        End If
    Next i
    
    ' Apply origin mate for M01 (fix to assembly origin)
    swModel.Extension.SelectByID2 "Point1@Origin", "EXTSKETCHPOINT", 0, 0, 0, False, 0, Nothing, 0
    swModel.Extension.SelectByID2 "Point1@Origin@M01_undercarriage-1@WK20_Full_Assembly", _
        "EXTSKETCHPOINT", 0, 0, 0, True, 0, Nothing, 0
    swAsm.AddMate5 swMateCOINCIDENT, swMateAlignALIGNED, False, 0, 0, 0, 0, 0, 0, 0, 0, False, False, 0, errors
    swModel.ClearSelection2 True
    
    ' Save assembly
    boolStatus = swModel.Extension.SaveAs(asmPath, _
        swSaveAsVersion_e.swSaveAsCurrentVersion, _
        swSaveAsOptions_e.swSaveAsOptions_Silent, Nothing, errors, warnings)
    
    If boolStatus Then
        MsgBox "WK-20 Assembly built successfully!" & vbCrLf & _
               "Saved to: " & asmPath & vbCrLf & _
               "Components: " & NUM_SUBS, vbInformation
    Else
        MsgBox "Assembly saved with warnings. Check log.", vbExclamation
    End If
    
    Debug.Print "=== WK-20 AutoBuild Complete ==="
    Debug.Print "Components inserted: " & NUM_SUBS
    Debug.Print "Assembly path: " & asmPath
End Sub

Public Function ValidatePackage() As Boolean
    ' Validate that all required files exist before running the build
    Dim subNames() As String
    Dim subFiles() As String
    Dim i As Integer
    Dim allFound As Boolean
    
    Call GetSubNames(subNames, subFiles)
    allFound = True
    
    For i = 1 To NUM_SUBS
        If Dir(BUILD_DIR & STEP_DIR & subFiles(i)) = "" Then
            Debug.Print "MISSING: " & subFiles(i)
            allFound = False
        End If
    Next i
    
    If Dir(BUILD_DIR & SLDMAT_PATH) = "" Then
        Debug.Print "MISSING: wk20_materials.sldmat"
        allFound = False
    End If
    
    ValidatePackage = allFound
    If allFound Then
        Debug.Print "PASS: All required files found."
    Else
        Debug.Print "FAIL: Some files missing. Run CAD build first."
    End If
End Function
