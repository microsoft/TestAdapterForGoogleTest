param(
    [Parameter(Mandatory = $true)]
    [string]$VsixPath
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem

$archive = [System.IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $VsixPath).ProviderPath)
try {
    $manifestEntry = $archive.GetEntry('extension.vsixmanifest')
    if ($null -eq $manifestEntry) {
        throw "Missing extension.vsixmanifest in '$VsixPath'."
    }

    $stream = $manifestEntry.Open()
    try {
        $manifest = New-Object System.Xml.XmlDocument
        $manifest.Load($stream)
    }
    finally {
        $stream.Dispose()
    }

    $namespaces = New-Object System.Xml.XmlNamespaceManager($manifest.NameTable)
    $namespaces.AddNamespace('vsix', 'http://schemas.microsoft.com/developer/vsx-schema/2011')
    $assets = $manifest.SelectNodes('/vsix:PackageManifest/vsix:Assets/vsix:Asset[@Type="Microsoft.VisualStudio.VsPackage"]', $namespaces)
    if ($assets.Count -eq 0) {
        throw "No VsPackage asset in '$VsixPath'."
    }

    foreach ($asset in $assets) {
        $path = $asset.GetAttribute('Path').Replace('\', '/')
        if ($path.Contains('|') -or $path -notlike '*.pkgdef' -or $null -eq $archive.GetEntry($path)) {
            throw "VsPackage asset path '$path' does not reference a packaged .pkgdef in '$VsixPath'."
        }
    }
}
finally {
    $archive.Dispose()
}
