# Merge CLAVER_* / PIO_* / ARCHANGELS_* download URLs into Firestore (partial update OK).
# St. Andrew the Apostle, St. Ambrose, and Saint John of the Cross use the URLs in functions/scripts/feast_saint_media_urls.js.
# Patch only that document:
#   .\scripts\patch-feast-saint-urls.ps1 andrew-the-apostle
#   .\scripts\patch-feast-saint-urls.ps1 ambrose
#   .\scripts\patch-feast-saint-urls.ps1 john-of-the-cross
$ErrorActionPreference = "Stop"

if (-not $env:GOOGLE_APPLICATION_CREDENTIALS) {
  Write-Host @"

Set your real service account JSON (not the placeholder path):

  `$env:GOOGLE_APPLICATION_CREDENTIALS = "C:\path\to\wwjd-di-e36ce-firebase-adminsdk.json"

Download from:
  https://console.firebase.google.com/project/wwjd-di-e36ce/settings/serviceaccounts/adminsdk

Poster URLs must be FULL https links — copy from Firebase Console Storage (poster.jpg).
Do not use ... in the URL.

"@ -ForegroundColor Yellow
  exit 1
}

if (-not (Test-Path -LiteralPath $env:GOOGLE_APPLICATION_CREDENTIALS)) {
  Write-Error "Service account file not found: $($env:GOOGLE_APPLICATION_CREDENTIALS)"
}

$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Push-Location $root
try {
  node functions/scripts/patch_feast_saint_urls.js @args
  exit $LASTEXITCODE
} finally {
  Pop-Location
}
