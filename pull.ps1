# ------------------ Relaunch as Administrator if needed ------------------ #
if (-not ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole] "Administrator")) {
    Write-Host "🔁 Relaunching as Administrator..."
    Start-Process powershell "-NoExit -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}

# ------------------ Set Basic Variables ------------------ #
# Get local IPv4 (excluding APIPA addresses starting with 169)
$ip = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike '169.*' } | Select-Object -First 1).IPAddress
$subnet = ($ip -split '\.')[0..2] -join '.'

# Example: Remote manager PC on same subnet ending with .250
$managerPC = "$subnet.250"

# Example UNC path to shared folder
$remoteShare = "\\$managerPC\C$"

# Example key for password decryption (replace with your own)
$key = @(1..16)

# Example encrypted password (replace with your own secure string)
$encrypted = "<ENCRYPTED_PASSWORD_STRING>"

# ------------------ Decrypt Password ------------------ #
try {
    $securePassword = ConvertTo-SecureString -String $encrypted -Key $key
    $plainPassword = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
        [Runtime.InteropServices.Marshal]::SecureStringToBSTR($securePassword)
    )
}
catch {
    Write-Error "❌ Failed to decrypt password: $_"
    pause
    exit 1
}

# Replace with your actual admin username
$username = "example_admin_user"
$password = $plainPassword

# ------------------ Map Share and Pull ZIP ------------------ #
Write-Host "📡 Mapping share $remoteShare ..."
cmd /c "net use $remoteShare $password /user:$username" | Out-Null

# Example remote update file path
$remoteFile = "$remoteShare\Example_Update_Folder\Update.zip"

# Example local folders
$localFolder = "C:\Example IT"
$zipPath = Join-Path $localFolder "Updater.zip"
$extractPath = Join-Path $localFolder "VersionUpdate"
$copyToCDrive = "C:\VersionUpdate"

# Example BAT file name
$batFile = "updater.bat"
$batPath = Join-Path $extractPath $batFile

Write-Host "📥 Pulling ZIP from $remoteFile..."
if (-not (Test-Path $localFolder)) {
    New-Item -Path $localFolder -ItemType Directory -Force | Out-Null
}

try {
    Copy-Item -Path $remoteFile -Destination $zipPath -Force -ErrorAction Stop
    Write-Host "✅ File pulled successfully from $managerPC" -ForegroundColor Green
}
catch {
    Write-Host "❌ Failed to pull file from $managerPC. Error: $($_.Exception.Message)" -ForegroundColor Red
    cmd /c "net use $remoteShare /delete /yes" | Out-Null
    pause
    exit 1
}

cmd /c "net use $remoteShare /delete /yes" | Out-Null

# ------------------ Extract and Copy to C:\VersionUpdate ------------------ #
Write-Host "📂 Extracting ZIP to $extractPath..."
try {
    if (Test-Path $extractPath) { Remove-Item $extractPath -Recurse -Force }
    New-Item -Path $extractPath -ItemType Directory -Force | Out-Null
    Expand-Archive -Path $zipPath -DestinationPath $extractPath -Force
    Write-Host "✔️ ZIP extracted to $extractPath"
}
catch {
    Write-Error "❌ Failed to extract ZIP: $_"
    pause
    exit 1
}

Write-Host "📁 Copying extracted VersionUpdate folder to C:\VersionUpdate ..."
try {
    if (Test-Path $copyToCDrive) { Remove-Item $copyToCDrive -Recurse -Force }
    Copy-Item -Path $extractPath -Destination $copyToCDrive -Recurse
    Write-Host "✅ Copied VersionUpdate folder to C:\VersionUpdate"
}
catch {
    Write-Error "Failed to copy VersionUpdate folder: $_"
    pause
    exit 1
}

# ------------------ Pre-BAT: Extract POS ZIP & Copy Files ------------------ #
$zipFile = "C:\Example IT\VersionUpdate\Example_POS.zip"
$posTargetPath = "C:\POS"

if (-not (Test-Path $zipFile)) {
    Write-Host "❌ POS ZIP file not found: $zipFile" -ForegroundColor Red
    pause
    exit 1
}

try {
    Expand-Archive -Path $zipFile -DestinationPath $extractPath -Force
    Write-Host "✔️ POS ZIP extracted to $extractPath" -ForegroundColor Green
}
catch {
    Write-Host "❌ Failed to extract POS ZIP: $_" -ForegroundColor Red
    pause
    exit 1
}

$libSource = Join-Path $extractPath "lib"
$exeSource = Join-Path $extractPath "pos_app.exe"

if (-not (Test-Path $libSource)) {
    Write-Host "❌ 'lib' folder not found at $libSource" -ForegroundColor Red
    pause
    exit 1
}
if (-not (Test-Path $exeSource)) {
    Write-Host "❌ POS executable not found at $exeSource" -ForegroundColor Red
    pause
    exit 1
}

if (-not (Test-Path $posTargetPath)) {
    New-Item -Path $posTargetPath -ItemType Directory | Out-Null
    Write-Host "📁 Created C:\POS folder"
}

try {
    Copy-Item -Path $libSource -Destination $posTargetPath -Recurse -Force
    Copy-Item -Path $exeSource -Destination $posTargetPath -Force
    Write-Host "✅ 'lib' and POS executable copied to C:\POS" -ForegroundColor Green
}
catch {
    Write-Host "❌ Failed to copy POS files: $_" -ForegroundColor Red
    pause
    exit 1
}

# ------------------ Run BAT File ------------------ #
if (-not (Test-Path $batPath)) {
    Write-Error "BAT file not found at: $batPath"
    pause
    exit 1
}
Write-Host "🚀 Running BAT file as Admin: $batPath"
try {
    Start-Process -FilePath $batPath -WorkingDirectory $extractPath -Verb RunAs -Wait
    Write-Host "✅ BAT file executed successfully."
}
catch {
    Write-Error "❌ Failed to run BAT file: $_"
    pause
    exit 1
}

# ------------------ Java Version Check ------------------ #
Write-Host "`n📦 Checking Java version..." -ForegroundColor Cyan
try {
    $javaOutput = & java -version 2>&1
    if ($javaOutput) {
        Write-Host "`n-------- Java Version Output --------" -ForegroundColor White
        $javaOutput | ForEach-Object { Write-Host $_ }
        Write-Host "--------------------------------------"
    }
    else {
        Write-Host "⚠️ Java did not return output." -ForegroundColor Yellow
    }
}
catch {
    Write-Host "⚠️ Failed to run 'java -version'. Java might not be installed or PATH is not set." -ForegroundColor Yellow
}

pause

# ------------------ Restart System ------------------ #
Write-Host "`n🔁 Restarting the system in 10 seconds..." -ForegroundColor Yellow
Start-Sleep -Seconds 10
Restart-Computer -Force
