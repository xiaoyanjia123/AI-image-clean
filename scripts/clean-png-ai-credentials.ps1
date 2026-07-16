param(
    [Parameter(Mandatory = $true)]
    [string]$InputPath,

    [Parameter(Mandatory = $false)]
    [string]$OutputPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Resolve-InputTarget {
    param([string]$PathValue, [string]$Name)

    if ([string]::IsNullOrWhiteSpace($PathValue)) {
        throw "$Name cannot be empty."
    }

    $resolved = Resolve-Path -LiteralPath $PathValue -ErrorAction Stop
    $item = Get-Item -LiteralPath $resolved.ProviderPath -ErrorAction Stop

    if ($item.PSIsContainer) {
        return [pscustomobject]@{
            Kind = 'Folder'
            InputRoot = $item.FullName
            DefaultOutputRoot = Join-Path $item.FullName 'cleaned'
            Files = @(Get-ChildItem -LiteralPath $item.FullName -File | Where-Object { $_.Extension -ieq '.png' } | Sort-Object Name)
        }
    }

    if ($item.Extension -ine '.png') {
        throw "$Name must be a folder or a .png file: $PathValue"
    }

    return [pscustomobject]@{
        Kind = 'File'
        InputRoot = $item.FullName
        DefaultOutputRoot = Join-Path $item.DirectoryName 'cleaned'
        Files = @($item)
    }
}

function Get-UniqueOutputPath {
    param(
        [string]$Directory,
        [string]$FileName
    )

    $baseName = [System.IO.Path]::GetFileNameWithoutExtension($FileName)
    $extension = [System.IO.Path]::GetExtension($FileName)
    $candidate = Join-Path $Directory $FileName
    $index = 1

    while (Test-Path -LiteralPath $candidate) {
        $candidateName = '{0}-cleaned-{1:000}{2}' -f $baseName, $index, $extension
        $candidate = Join-Path $Directory $candidateName
        $index++
    }

    return $candidate
}

function Save-CleanPng {
    param(
        [string]$SourcePath,
        [string]$DestinationPath
    )

    Add-Type -AssemblyName System.Drawing

    $source = $null
    $bitmap = $null
    $graphics = $null

    try {
        $source = [System.Drawing.Image]::FromFile($SourcePath)
        $bitmap = New-Object System.Drawing.Bitmap $source.Width, $source.Height, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
        $graphics.Clear([System.Drawing.Color]::Transparent)
        $graphics.DrawImage($source, 0, 0, $source.Width, $source.Height)
        $graphics.Dispose()
        $graphics = $null

        $bitmap.Save($DestinationPath, [System.Drawing.Imaging.ImageFormat]::Png)
    }
    finally {
        if ($graphics -ne $null) { $graphics.Dispose() }
        if ($bitmap -ne $null) { $bitmap.Dispose() }
        if ($source -ne $null) { $source.Dispose() }
    }
}

$target = Resolve-InputTarget -PathValue $InputPath -Name 'InputPath'

if ([string]::IsNullOrWhiteSpace($OutputPath)) {
    $outputFolder = $target.DefaultOutputRoot
}
else {
    $outputFolder = $OutputPath
}

if (-not (Test-Path -LiteralPath $outputFolder)) {
    New-Item -ItemType Directory -Path $outputFolder -Force | Out-Null
}
$outputFolder = (Get-Item -LiteralPath $outputFolder).FullName

$pngFiles = @($target.Files)
$alreadyCleanedCount = 0

if ($target.Kind -eq 'Folder') {
    $pendingFiles = @($pngFiles | Where-Object {
        $destination = Join-Path $outputFolder $_.Name
        if (Test-Path -LiteralPath $destination) {
            $alreadyCleanedCount++
            return $false
        }

        return $true
    })
}
else {
    $pendingFiles = $pngFiles
}

$cleanedCount = 0
$failures = New-Object System.Collections.Generic.List[object]

foreach ($file in $pendingFiles) {
    try {
        if ($target.Kind -eq 'Folder') {
            $destination = Join-Path $outputFolder $file.Name
        }
        else {
            $destination = Get-UniqueOutputPath -Directory $outputFolder -FileName $file.Name
        }

        Save-CleanPng -SourcePath $file.FullName -DestinationPath $destination
        $cleanedCount++
    }
    catch {
        $failures.Add([pscustomobject]@{
            file_name = $file.Name
            message = $_.Exception.Message
        }) | Out-Null
    }
}

[pscustomobject]@{
    input_path = $target.InputRoot
    input_kind = $target.Kind
    output_path = $outputFolder
    png_found = $pngFiles.Count
    already_cleaned = $alreadyCleanedCount
    pending = $pendingFiles.Count
    cleaned = $cleanedCount
    failed = $failures.Count
    failures = $failures.ToArray()
} | ConvertTo-Json

