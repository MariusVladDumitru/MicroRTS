# Build the final MicroRTS.jar file
# Installs it to a known location
#
# Requirements: a JDK (javac and jar on PATH). JDK 9+ is needed for @argfile support.

# needed directories
# Repo dirs
$REPO_DIR         = Join-Path "W:\" "Projects\MicroRTS"
$REPO_DATA_DIR    = Join-Path $REPO_DIR "data"
$REPO_BIN_DIR     = Join-Path $REPO_DIR "bin"
$REPO_BIN_TMP_DIR = Join-Path $REPO_BIN_DIR "tmp"
$REPO_LIB_DIR     = Join-Path $REPO_BIN_DIR "lib"
$REPO_SRC_DIR     = Join-Path $REPO_DIR "code/game"
$BUILD_LOG        = Join-Path $REPO_BIN_DIR "build.log"

# Build directories
$BUILD_DIR      = Join-Path "W:\" "Builds/MicroRTS"
$BUILD_GAME_DIR = Join-Path $BUILD_DIR "game"

# Append text to the build log
function Write-Log {
    param([string]$Text)
    Add-Content -Path $BUILD_LOG -Value $Text
}

# Run a native command and append all of its output (stdout + stderr) to the build log
function Invoke-Logged {
    param([string]$Exe, [string[]]$Arguments)
    & $Exe @Arguments 2>&1 | ForEach-Object { "$_" } | Add-Content -Path $BUILD_LOG
}

# Build the final .jar file
function Build-Jar {
    if (-not (Test-Path $REPO_BIN_TMP_DIR -PathType Container)) {
        Write-Host "`nRunning command: mkdir $REPO_BIN_TMP_DIR`n"
        New-Item -ItemType Directory -Path $REPO_BIN_TMP_DIR | Out-Null
    }

    # i need to be in the root folder
    Push-Location

    # cd to $REPO_BIN_TMP_DIR
    Write-Host "`nRunning command: cd $REPO_BIN_TMP_DIR`n"
    try {
        Set-Location -Path $REPO_BIN_TMP_DIR -ErrorAction Stop
    }
    catch {
        Write-Host "`nFor some mysterious reason i cannot cd to $REPO_BIN_TMP_DIR. Exiting.`n"
        exit 1
    }

    # Remove the old bin/build.log
    Remove-Item -Path $BUILD_LOG -ErrorAction SilentlyContinue

    # Create an empty bin/build.log
    New-Item -ItemType File -Path $BUILD_LOG -Force | Out-Null

    Write-Log "[Compiling source files from code/game]`n"

    # compile source files from code/game folder
    # (the list of sources goes in an argument file to avoid command-line length limits)
    $srcList = Join-Path $REPO_BIN_TMP_DIR "sources.txt"
    Get-ChildItem -Path $REPO_SRC_DIR -Recurse -Filter "*.java" -File |
        ForEach-Object { '"' + ($_.FullName -replace '\\', '/') + '"' } |
        Out-File -FilePath $srcList -Encoding ascii

    # NOTE: the classpath separator on Windows is ';' (it is ':' on Linux/macOS)
    $classPath = ($REPO_LIB_DIR + "/*;" + $REPO_SRC_DIR) -replace '\\', '/'
    Invoke-Logged "javac" @("-cp", $classPath, "-d", ".", "-Xlint:all",
                            "-Xmaxwarns", "10000", "-Xmaxerrs", "10000", "@$srcList")
    Write-Log "`n"
    Remove-Item -Path $srcList -ErrorAction SilentlyContinue

    # Extract contents of the bin/lib files (.jar files) in bin/tmp
    Write-Log "`n[Extract the contents of all the .jar files from bin/lib into bin/tmp]`n"
    Get-ChildItem -Path $REPO_LIB_DIR -Recurse -Filter "*.jar" -File | ForEach-Object {
        Invoke-Logged "jar" @("xvf", $_.FullName)
    }
    Write-Log "`n"

    # Build the final MicroRTS.jar file
    Write-Log "`n[Build the final MicroRTS.jar file by combining all .class files.]`n"

    # combine all .class files resulting from compiling code/game and extracted from bin/lib
    $classList = Join-Path $REPO_BIN_DIR "classes.txt"
    Get-ChildItem -Path . -Recurse -Filter "*.class" -File |
        Resolve-Path -Relative |
        ForEach-Object { '"' + ($_ -replace '\\', '/') + '"' } |
        Out-File -FilePath $classList -Encoding ascii
    Invoke-Logged "jar" @("cvf", "MicroRTS.jar", "@$classList")
    Write-Log "`n"
    Remove-Item -Path $classList -ErrorAction SilentlyContinue

    # Move MicroRTS.jar outside of tmp
    # It should be in bin/MicroRTS.jar aka $REPO_BIN_DIR/MicroRTS.jar
    Write-Host "Running: mv MicroRTS.jar $REPO_BIN_DIR/"
    Move-Item -Path "MicroRTS.jar" -Destination $REPO_BIN_DIR -Force

    # clean $REPO_BIN_TMP_DIR folder
    Get-ChildItem -Path . -Force | Remove-Item -Recurse -Force

    # go back to where i was
    Pop-Location
}

# Create $BUILD_DIR if needed
if (-not (Test-Path $BUILD_DIR -PathType Container)) {
    Write-Host "`nRunning mkdir -p $BUILD_DIR`n"
    New-Item -ItemType Directory -Path $BUILD_DIR -Force | Out-Null
}

# remove the old $BUILD_GAME_DIR
# remove the old version of the game
Write-Host "`nRunning: rm -r $BUILD_GAME_DIR`n"
Remove-Item -Path $BUILD_GAME_DIR -Recurse -Force -ErrorAction SilentlyContinue

# Create the new folders
# Create $BUILD_GAME_DIR
Write-Host "`nRunning command: mkdir $BUILD_GAME_DIR"
New-Item -ItemType Directory -Path $BUILD_GAME_DIR | Out-Null

# Build MicroRTS.jar
Build-Jar

# Move MicroRTS.jar to $BUILD_GAME_DIR
Write-Host "`nRunning command: mv $REPO_BIN_DIR/MicroRTS.jar $BUILD_GAME_DIR/`n"
Move-Item -Path (Join-Path $REPO_BIN_DIR "MicroRTS.jar") -Destination $BUILD_GAME_DIR -Force

# Copy the data folder to $BUILD_GAME_DIR
Write-Host "`nRunning command: cp -r $REPO_DATA_DIR $BUILD_GAME_DIR/`n"
Copy-Item -Path $REPO_DATA_DIR -Destination $BUILD_GAME_DIR -Recurse -Force

Write-Host "Finished."
Write-Host "In $BUILD_GAME_DIR you should have MicroRTS.jar and a data folder."
